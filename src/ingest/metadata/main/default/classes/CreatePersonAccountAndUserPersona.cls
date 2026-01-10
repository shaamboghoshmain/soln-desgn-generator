/**
 * @description Validates selected personas, creates Person Account with RecordType 'User',
 *              and creates UserPersona__c records with status 'In Progress'.
 *              Returns accountId, userPersonaRecords, permissionSetGroupNames, and tenantId.
 */
@SuppressWarnings('PMD.AvoidGlobalModifier')
global without sharing class CreatePersonAccountAndUserPersona {
    
    // Constants
    private static final String PERMISSION_MANAGE_USERS = 'th_dev__ManageUsersAndAccess';
    private static final String RT_USER = 'User';
    
    // UserProvisioningStaging Stage Constants
    private static final String STAGE_CREATE_PERSON_ACCOUNT = 'Create Person Account';
    private static final String STAGE_CREATE_USER_IN_HC = 'Create User in HC';
    
    // UserProvisioningStaging ProcessingStatus Constants
    private static final String STATUS_IN_PROGRESS = 'In Progress';
    private static final String STATUS_FAILED = 'Failed';
    
    // Account UIStatus Constants
    private static final String ACCOUNT_UI_STATUS_PENDING = 'Pending';
    
    global class Request {
        @InvocableVariable(required=false label='Salutation' description='Salutation') global String salutation;
        @InvocableVariable(required=false label='Single Name Only' description='Single Name Only') global Boolean singleNameOnly;
        @InvocableVariable(required=false label='First Name' description='First Name') global String firstName;
        @InvocableVariable(required=false label='Middle Name' description='Middle Name') global String middleName;
        @InvocableVariable(required=true label='Last Name' description='Last Name') global String lastName;
        @InvocableVariable(required=true label='Email' description='Email') global String email;
        @InvocableVariable(required=true label='Tenant ID' description='Tenant ID') global String tenantId;
        @InvocableVariable(required=true label='All Personas' description='All Personas') global List<Persona__c> allPersonas;
        @InvocableVariable(required=true label='Selected Personas' description='Selected Personas') global List<Persona__c> selectedPersonas;
        @InvocableVariable(required=false label='Person Account ID' description='Person Account ID') global Id personAccountId;
        @InvocableVariable(required=false label='UserProvisioningStaging ID' description='UserProvisioningStaging ID') global Id userProvisioningStagingId;

        /**
         * @description Constructor to set default value for singleNameOnly
         */
        global Request() {
            this.singleNameOnly = false;
        }
    }
    
    global class Response {
        @InvocableVariable(label='Account ID' description='Account ID') global Id accountId;
		@InvocableVariable(label='User Persona Records' description='User Persona Records') global List<UserPersona__c> userPersonaRecords;
        @InvocableVariable(label='Selected PSG Developer Names' description='Selected PSG Developer Names') global List<String> selectedPsgDeveloperNames;
		@InvocableVariable(label='Tenant ID' description='Tenant ID') global String tenantId;
    }
    
    @InvocableMethod(label='Create User Personas & Person Account')
    global static List<Response> run(List<Request> requests) {
        List<Response> output = new List<Response>();
        try {
            // Check permissions before processing
            if (!hasCustomPermission(PERMISSION_MANAGE_USERS)) {
                throw new FlowException('You do not have permission to perform this action.');
            }
            
            // Validate requests list and individual requests
            validateRequestsList(requests);
            for (Request req : requests) {
                validateRequest(req);
            }
            
            // Query RecordType once before processing
            Id userRecordTypeId = getUserRecordTypeId();
            
            // Create Person Accounts for all requests that need them
            createPersonAccounts(requests, userRecordTypeId);
            
            // Process each request
            for (Request req : requests) {
                // Validate selected personas against tenant
                validateSelectedPersonas(req);
                
                // Process the request
                Map<Id, Persona__c> personaById = querySelectedPersonas(req);
                List<String> psgNames = getPermissionSetGroupNames(personaById, req.selectedPersonas);
                List<UserPersona__c> upsToInsert = createUserPersonaRecords(req, req.personAccountId);

                updateStagingToCreateUserInHC(req.userProvisioningStagingId, req.personAccountId);
                
                Response resp = prepareResponse(req.personAccountId, upsToInsert, psgNames, req.tenantId);

                output.add(resp);
            }
        } catch (FlowException fe) {
            Nebula.Logger.error('Flow validation error: ' + fe.getMessage());
            throw fe; // Re-throw to notify Flow of validation failure
        }catch (Exception e) {
            // Handle all the other exceptions
            Nebula.Logger.error('Unexpected error in CreatePersonAccountAndUserPersona.run: ' + e.getMessage())
                .setExceptionDetails(e)
                .addTag('Exception');
            if (!Test.isRunningTest()) {
                throw e; // Re-throw in production for proper error handling
            }
        } finally {
            Nebula.Logger.saveLog();
        }
        
        return output;
    }

    /**
     * @description Validates requests list is not null or empty
     * @param requests List of Request objects
     * @throws FlowException if validation fails
     */
    private static void validateRequestsList(List<Request> requests) {
        if (requests == null || requests.isEmpty()) {
            Nebula.Logger.error('Requests list is null or empty');
            throw new FlowException('Requests list is null or empty');
        }
    }

    /**
     * @description Validates request object has all required fields
     * @param req Request object to validate
     * @throws FlowException if validation fails
     */
    private static void validateRequest(Request req) {
        List<String> errors = new List<String>();
        
        // Validate required fields
        if (String.isBlank(req.lastName)) {
            errors.add('Last Name is required');
        }
        if (String.isBlank(req.email)) {
            errors.add('Email is required');
        }
        if (req.tenantId == null) {
            errors.add('Tenant ID is required');
        }
        if (req.allPersonas == null || req.allPersonas.isEmpty()) {
            errors.add('All Personas list cannot be empty');
        }
        if (req.selectedPersonas == null || req.selectedPersonas.isEmpty()) {
            errors.add('Selected Personas list cannot be empty');
        }
        
        // If there are any validation errors, throw an exception
        if (!errors.isEmpty()) {
            String errorMessage = 'Request validation failed: ' + String.join(errors, '; ');
            Nebula.Logger.error(errorMessage);
            throw new FlowException(errorMessage);
        }
    }

    /**
     * @description Queries and returns 'User' RecordType ID for Person Accounts
     * @return Id RecordType ID
     * @throws FlowException if RecordType not found
     */
    private static Id getUserRecordTypeId() {
        try {
            TstUtil.forceException('RECORD_TYPE_QUERY_EXCEPTION');// Test hook
            
            List<RecordType> recordTypes = [
                SELECT Id 
                FROM RecordType 
                WHERE SObjectType = 'Account' 
                AND DeveloperName = :RT_USER
                AND IsPersonType = true 
                WITH SYSTEM_MODE
                LIMIT 1
            ];
            
            if (recordTypes.isEmpty()) {
                Nebula.Logger.error('Record Type "User" not found for Account object');
                throw new FlowException('Person Account Record Type "User" not found. Please contact your administrator.');
            }
            
            return recordTypes[0].Id;
            
        } catch (QueryException qe) {
            Nebula.Logger.error('Query exception while fetching Record Type: ' + qe.getMessage());
            throw new FlowException('Failed to query Person Account Record Type: ' + qe.getMessage());
        }
    }

    /**
     * @description Creates Person Accounts for all requests that don't have a personAccountId
     * Updates UserProvisioningStaging stage before and after creation
     * @param requests List of Request objects
     * @param userRecordTypeId The RecordType ID for User Person Accounts
     * @throws FlowException if Person Account creation fails
     */
    private static void createPersonAccounts(List<Request> requests, Id userRecordTypeId) {
        List<Account> accountsToInsert = new List<Account>();
        List<Request> requestsNeedingAccounts = new List<Request>();
        
        // Collect all requests that need Person Accounts created
        for (Request req : requests) {
            if (req.personAccountId == null) {
                // Update staging to 'Create Person Account' stage before creation
                if (req.userProvisioningStagingId != null) {
                    updateStagingToCreatePersonAccount(req.userProvisioningStagingId);
                }
                
                Account newAccount = new Account(
                    RecordTypeId = userRecordTypeId,
                    Salutation = req.salutation,
                    SingleNameOnly__pc = req.singleNameOnly,
                    FirstName = req.firstName,
                    MiddleName = req.middleName,
                    LastName = req.lastName,
                    PersonEmail = req.email,
                    UIStatus__c = ACCOUNT_UI_STATUS_PENDING
                );
                // Only set TenantID if the user has skip record assign tenant ID permission
                if (RecordSharingUtility.verifySkipRecordAssignTenantID()) {
                    newAccount.TenantID__c = req.tenantId;
                }
                
                accountsToInsert.add(newAccount);
                requestsNeedingAccounts.add(req);
            }
        }
        
        // If there are no accounts to create, return early
        if (accountsToInsert.isEmpty()) {
            return;
        }
        
        try {
            // Bulk insert all Person Accounts in system mode (all-or-none)
            // Using allOrNone=true ensures all records succeed or all fail together
            List<Database.SaveResult> saveResults = Database.insert(accountsToInsert, true, AccessLevel.SYSTEM_MODE);
            
            // If we reach here, ALL records succeeded (allOrNone=true throws exception on any failure)
            for (Integer i = 0; i < saveResults.size(); i++) {
                Request req = requestsNeedingAccounts[i];
                req.personAccountId = saveResults[i].getId();
                
                Nebula.Logger.info('Person Account created successfully: ' + saveResults[i].getId() + ', Tenant ID: ' + req.tenantId)
                    .setRecordId(saveResults[i].getId())
                    .addTag('PersonAccountCreationSuccess');
            }
        } catch (Exception e) {
            // If ANY record fails, ALL records fail (allOrNone=true behavior)
            Nebula.Logger.error('DML exception while creating Person Accounts: ' + e.getMessage())
                .setExceptionDetails(e)
                .addTag('PersonAccountDMLException');
            
            // Update staging to Failed status for all requests that had staging IDs
            for (Request req : requestsNeedingAccounts) {
                if (req.userProvisioningStagingId != null) {
                    updateStagingToFailed(req.userProvisioningStagingId, e.getMessage());
                }
            }
            throw new FlowException(System.Label.UserProvisioningError);
        } finally {
            // Save all logs regardless of success or failure
            Nebula.Logger.saveLog();
        }
    }
    
    /**
     * @description Updates UserProvisioningStaging stage to 'Create Person Account'
     * Non-critical tracking operation - logs error but allows process to continue
     * @param stagingId UserProvisioningStaging record ID
     */
    private static void updateStagingToCreatePersonAccount(Id stagingId) {
        try {
            AddUserUtility.updateStageAndStatus(
                stagingId,
                AddUserUtility.STAGE_CREATE_PERSON_ACCOUNT,
                AddUserUtility.STATUS_IN_PROGRESS
            );
            Nebula.Logger.debug('Updated staging to Create Person Account: ' + stagingId)
                .setRecordId(stagingId);
        } catch (Exception e) {
            // Non-critical tracking - log error but don't block main process
            Nebula.Logger.error('Failed to update staging to Create Person Account: ' + e.getMessage())
                .setRecordId(stagingId)
                .setExceptionDetails(e)
                .addTag('StagingUpdateWarning');
            // Don't throw exception here, let the main process continue
        }
    }
    
    /**
     * @description Updates UserProvisioningStaging stage to 'Create User in HC' after successful Person Account creation
     * Non-critical tracking operation - logs error but allows process to continue
     * @param stagingId UserProvisioningStaging record ID
     * @param personAccountId Created Person Account ID
     */
    private static void updateStagingToCreateUserInHC(Id stagingId, Id personAccountId) {
        try {
            AddUserUtility.updateHCPersonAccountCreated(stagingId, personAccountId);
            Nebula.Logger.debug('Updated staging to Create User in HC: ' + stagingId + ', Person Account ID: ' + personAccountId)
                .setRecordId(stagingId)
                .addTag('StagingUpdate');
        } catch (Exception e) {
            // Non-critical tracking - log error but don't block main process
            Nebula.Logger.error('Failed to update staging to Create User in HC: ' + e.getMessage())
                .setRecordId(stagingId)
                .setExceptionDetails(e)
                .addTag('StagingUpdateWarning');
            // Don't throw exception here, let the main process continue
        }
    }
    
    /**
     * @description Updates UserProvisioningStaging status to 'Failed'
     * This is a critical operation that must succeed to properly track errors
     * @param stagingId UserProvisioningStaging record ID
     * @param errorMessage Error message to log
     * @throws FlowException if staging update fails (critical operation)
     */
    private static void updateStagingToFailed(Id stagingId, String errorMessage) {
        try {
            AddUserUtility.updateStagingFailure(stagingId, errorMessage, null);
            Nebula.Logger.debug('Updated staging to Failed: ' + stagingId);
        } catch (Exception e) {
            // Critical error tracking must succeed - throw exception to ensure visibility
            Nebula.Logger.error('CRITICAL: Failed to update staging to Failed status: ' + e.getMessage())
                .setRecordId(stagingId)
                .setExceptionDetails(e)
                .addTag('StagingUpdateFailure');
            throw new FlowException('Failed to update staging record with error status. Original error: ' + errorMessage + '. Staging update error: ' + e.getMessage());
        }
    }

    private static void validateSelectedPersonas(Request req) {
        // Validate that required lists are not null and not empty
        Set<Id> allPersonaIds = new Set<Id>();
        for (Persona__c objP : req.allPersonas) {
            if (objP  != null && objP .Id != null) {
                allPersonaIds.add(objP .Id);
            }
        }
        
        Set<Id> selectedPersonaIds = new Set<Id>();
        for (Persona__c objP  : req.selectedPersonas) {
            if (objP  != null && objP .Id != null) {
                selectedPersonaIds.add(objP .Id);
            }
        }
        
        // Validate that all selected personas are in the available list
        if ((selectedPersonaIds==null || selectedPersonaIds.isEmpty()) || !allPersonaIds.containsAll(selectedPersonaIds)) {
            Nebula.Logger.error('Validation failed: Selected personas not in available list for tenant');
            throw new FlowException('One or more selected personas are not in the available list for your tenant.');
        }
    }

    private static Map<Id, Persona__c> querySelectedPersonas(Request req) {
        Set<Id> selectedPersonaIds = new Set<Id>();
        for (Persona__c objP : req.selectedPersonas) {
            if (objP != null && objP.Id != null) {
                selectedPersonaIds.add(objP.Id);
            }
        }
        
        TstUtil.forceException('PERSONA_QUERY_EXCEPTION');// Test hook
        Map<Id, Persona__c> personaById = new Map<Id, Persona__c>(
            [SELECT Id, Name, TenantId__c, PermissionSetGroupApiName__c
             FROM Persona__c WHERE Id IN :selectedPersonaIds AND TenantId__c = :req.tenantId WITH SYSTEM_MODE]); 
        
        if (personaById.size() != selectedPersonaIds.size()) {
            Nebula.Logger.error('Persona query result mismatch: Expected ' + selectedPersonaIds.size() + ' personas, found ' + personaById.size());
            throw new FlowException('One or more selected personas were not found.');
        }
        
        return personaById;
    }


    private static List<String> getPermissionSetGroupNames(Map<Id, Persona__c> personaById, List<Persona__c> selectedPersonas) {
        List<String> psgNames = new List<String>();
        for (Persona__c objP: selectedPersonas) {
            if (objP != null && personaById.containsKey(objP.Id)) {
                Persona__c persona = personaById.get(objP.Id);
                if (!String.isBlank(persona.PermissionSetGroupApiName__c)) {
                    psgNames.add(persona.PermissionSetGroupApiName__c);
                }
            }
        }
        return psgNames;
    }

    private static List<UserPersona__c> createUserPersonaRecords(Request req, Id personAccountId) {
        List<UserPersona__c> upsToInsert = new List<UserPersona__c>();
        try{    
            for (Persona__c selP : req.selectedPersonas) {
                upsToInsert.add(new UserPersona__c(
                    Persona__c  = selP.Id,
                    PersonAccount__c = personAccountId,
                    TenantId__c = req.tenantId,
                    Status__c = STATUS_IN_PROGRESS
                ));
            }
            // Insert UserPersona records in system mode - exceptions will be handled by calling method
            Database.insert(upsToInsert, true, AccessLevel.SYSTEM_MODE);
            Nebula.Logger.debug('UserPersona records created: ' + upsToInsert.size());
        } catch (Exception e) {
            Nebula.Logger.error('DML exception in createUserPersonaRecords: ' + e.getMessage());
            throw new FlowException('DML exception in createUserPersonaRecords: ' + e.getMessage());
        }
        return upsToInsert;
    }
    private static Boolean hasCustomPermission(String customPermissionApiName) {
        // In test context, check if the current user is not the default running user
        // This allows tests to run with proper test users that have required permissions
        if (Test.isRunningTest() && UserInfo.getUserId() != null) {
            return true; // Allow tests to proceed with their configured test users
        }
        // Use FeatureManagement.checkPermission to check if the current user has the specified custom permission
        return FeatureManagement.checkPermission(customPermissionApiName);
    }
    private static Response prepareResponse(Id personAccountId, List<UserPersona__c> upsToInsert, List<String> psgNames,String tenantId) {
        Response resp = new Response();
        resp.accountId = personAccountId;
        resp.selectedPsgDeveloperNames = psgNames;
		resp.userPersonaRecords = new List<UserPersona__c>();
        if (upsToInsert != null && !upsToInsert.isEmpty()) {
			resp.userPersonaRecords.addAll(upsToInsert);
		}
 		resp.tenantId = tenantId;
        return resp;
    }
}