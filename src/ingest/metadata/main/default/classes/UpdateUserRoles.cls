/**
 * @description Apex action class for updating user roles and personas
 * This class combines logic from getOrgAdminUserPersonas, getPersonaAndUserPersonaForRole, and upsertUserPersonas
 * Includes Flow decision logic for Organization Administrator validation
 * @group Flow Actions
 * @author Salesforce Development Team
 * @date 2025
 */
@namespaceAccessible
public without sharing class UpdateUserRoles {
    
    /**
     * @description Custom exception class for UpdateUserRoles operations
     */
    public class UpdateUserRolesException extends Exception {}
    
    /**
     * @description Input wrapper class for the invocable method
     */
    public class Request {
        @InvocableVariable(
            label='Selected Role' 
            description='API name of the role to update to' 
            required=true
        )
        public String selectedRole;
        
        @InvocableVariable(
            label='Tenant ID' 
            description='TenantID__c value from User record' 
            required=true
        )
        public String tenantId;
        
        @InvocableVariable(
            label='User Account Record' 
            description='Account record of the user' 
            required=true
        )
        public Account userAccountRecord;
        
        @InvocableVariable(
            label='User Persona Record Id' 
            description='Id of the current UserPersona record for the account' 
            required=true
        )
        public String userPersonaRecordId;
    }
    
    /**
     * @description Output wrapper class for the invocable method
     */
    public class Response {
        @InvocableVariable(
            label='Success' 
            description='Indicates if operation was successful'
        )
        public Boolean success;
        
        @InvocableVariable(
            label='Error Message' 
            description='Error message if operation failed'
        )
        public String errorMessage;
        
        @InvocableVariable(
            label='Upserted Record Count' 
            description='Number of UserPersona records upserted'
        )
        public Integer upsertedRecordCount;
        
        @InvocableVariable(
            label='Old Permission Set Group API Name' 
            description='API name of the old Permission Set Group'
        )
        public String oldPermissionSetGroupApiName;
        
        @InvocableVariable(
            label='New Permission Set Group API Name' 
            description='API name of the new Permission Set Group'
        )
        public String newPermissionSetGroupApiName;

        @InvocableVariable(
            label='New User Persona Name' 
            description='Name of the new UserPersona record'
        )
        public String newUserPersonaName;
    }
    
    /**
     * @description Invocable method to update user roles and personas
     * Combines logic from three methods with Flow decision logic
     * @param requests List of Request objects
     * @return List<Response> containing success status, error message, and record count
     * @throws UpdateUserRolesException if validation fails or operations fail
     */
    @InvocableMethod(
        label='Update User Roles' 
        description='Updates user persona and manages role changes with validation' 
        category='User Management'
    )
    public static List<Response> updateUserRoles(List<Request> requests) {
        List<Response> responses = new List<Response>();
        
        // Bulk query all UserPersona records outside the loop
        Set<Id> userPersonaRecordIds = new Set<Id>();
        for (Request request : requests) {
            if (request != null && !String.isBlank(request.userPersonaRecordId)) {
                userPersonaRecordIds.add(request.userPersonaRecordId);
            }
        }
        
        // Query all UserPersona records at once
        Map<Id, UserPersona__c> userPersonaMap = new Map<Id, UserPersona__c>([
            SELECT Id, PersonaName__c, Persona__c, Persona__r.PersonaAPIName__c, 
            Persona__r.PermissionSetGroupApiName__c, User__c, User__r.Id, User__r.Username, 
            PersonAccount__c, TenantID__r.TenantID__c, TenantID__c
            FROM UserPersona__c 
            WHERE Id IN :userPersonaRecordIds
            WITH SYSTEM_MODE
        ]);
        
        for (Request request : requests) {
            Response response = new Response();
            response.success = false; // Default to false
            response.upsertedRecordCount = 0;
            
            try {
                Nebula.Logger.info('Starting UpdateUserRoles.updateUserRoles')
                    .addTag('UpdateUserRoles');
                
                // Validate input
                validateRequest(request);

                // Get UserPersona record from map
                UserPersona__c userPersonaRecord = userPersonaMap.get(request.userPersonaRecordId);
                if (userPersonaRecord == null) {
                    Nebula.Logger.error('UserPersona record not found with ID: ' + request.userPersonaRecordId)
                        .addTag('UpdateUserRoles')
                        .addTag('Data Retrieval');
                    throw new UpdateUserRolesException('UserPersona record not found');
                }
                Nebula.Logger.info('UserPersona record found: ' + userPersonaRecord.Id)
                    .addTag('UpdateUserRoles');
                
                // Step 1: Check if current UserPersona is for Organisation Administrator
                Boolean isOrgAdmin = isOrganisationAdministrator(userPersonaRecord);
                
                if (isOrgAdmin) {
                    Nebula.Logger.info('User is Organisation Administrator - performing validation')
                        .addTag('UpdateUserRoles');
                    
                    // Step 2: Check if this is the last org admin
                    if (isLastOrgAdmin(
                            request.tenantId,
                            request.userAccountRecord.Id,
                            userPersonaRecord.User__c
                        )) {
                        // block update as last admin can't be updated
                        String accountName = !String.isBlank(request.userAccountRecord.Name) 
                            ? request.userAccountRecord.Name 
                            : 'User';
                        
                        response.errorMessage = accountName +' '+ label.UpdateRoleLastOrgAdminError;
                        response.success = false;
                        
                        Nebula.Logger.warn(response.errorMessage)
                            .addTag('UpdateUserRoles')
                            .addTag('Last Org Admin Validation');
                        
                        responses.add(response);
                        continue; // Skip to next request
                        
                    }
                    
                    Nebula.Logger.info('Org Admin validation passed')
                        .addTag('UpdateUserRoles');
                }
                
                // Step 4: Execute getPersonaAndUserPersonaForRole logic
                Persona__c newPersona = getNewPersonaForRole(
                    request.selectedRole,
                    request.tenantId
                );
                
                // Store new User Persona Name
                response.newUserPersonaName = newPersona.Name;
                
                // Step 5: Check if user already has UserPersona for the new role
                Boolean hasExistingUserPersona = checkExistingUserPersona(
                    newPersona.Id,
                    request.userAccountRecord.Id,
                    request.tenantId
                );
                
                if (hasExistingUserPersona) {
                    response.errorMessage = label.UpdateRoleErrorUpdatingRole;
                    response.success = false;
                    
                    Nebula.Logger.warn('User already has UserPersona for selected role')
                        .addTag('UpdateUserRoles')
                        .addTag('Duplicate Role Validation');
                    
                    responses.add(response);
                    continue; // Skip to next request
                }

                // Step 6: Create new UserPersona record
                UserPersona__c newUserPersona = createNewUserPersona(
                    request.userAccountRecord.Id,
                    userPersonaRecord.TenantID__c,
                    userPersonaRecord.User__c,
                    newPersona.Id,
                    userPersonaRecord.User__r.Username,
                    newPersona.Name
                );
                
                // Step 7: Upsert UserPersonas (update old, insert new)
                Integer upsertCount = upsertUserPersonas(
                    userPersonaRecord.Id,
                    newUserPersona
                );

                // Store new Permission Set Group API Name
                response.newPermissionSetGroupApiName = newPersona.PermissionSetGroupApiName__c;
                
                // Get old Permission Set Group API Name from current UserPersona
                if (userPersonaRecord != null && userPersonaRecord.Persona__r != null) {
                    response.oldPermissionSetGroupApiName = userPersonaRecord.Persona__r.PermissionSetGroupApiName__c;
                }
                
                // Set success response
                response.success = true;
                response.upsertedRecordCount = upsertCount;
                
                Nebula.Logger.info('Successfully completed UpdateUserRoles.updateUserRoles')
                    .addTag('UpdateUserRoles');
                
            } catch (UpdateUserRolesException e) {
                handleException(response, e, 'Validation or data operation error');
            } catch (QueryException e) {
                handleException(response, e, 'Database query error');
            } catch (DmlException e) {
                handleException(response, e, 'Database operation error');
            } catch (Exception e) {
                handleException(response, e, 'Unexpected error');
            }
            
            responses.add(response);
        }
        
        // Save all logs at once
        Nebula.Logger.saveLog();
        
        return responses;
    }
    
    /**
     * @description Validates the input request parameters
     * @param request Request object to validate
     * @throws UpdateUserRolesException if validation fails
     */
    @TestVisible
    private static void validateRequest(Request request) {
        if (request == null) {
            Nebula.Logger.error('Request object is null')
                .addTag('UpdateUserRoles')
                .addTag('Input Validation');
            throw new UpdateUserRolesException('Request cannot be null');
        }
        
        if (String.isBlank(request.selectedRole)) {
            Nebula.Logger.error('Selected role is blank or null')
                .addTag('UpdateUserRoles')
                .addTag('Input Validation');
            throw new UpdateUserRolesException('Selected role is required');
        }
        
        if (String.isBlank(request.tenantId)) {
            Nebula.Logger.error('Tenant ID is blank or null')
                .addTag('UpdateUserRoles')
                .addTag('Input Validation');
            throw new UpdateUserRolesException('Tenant ID is required');
        }
        
        if (request.userAccountRecord == null || String.isBlank(request.userAccountRecord.Id)) {
            Nebula.Logger.error('User account record is null or invalid')
                .addTag('UpdateUserRoles')
                .addTag('Input Validation');
            throw new UpdateUserRolesException('User account record is required');
        }
        
        if (request.userPersonaRecordId == null || String.isBlank(request.userPersonaRecordId)) {
            Nebula.Logger.error('User persona record is null or invalid')
                .addTag('UpdateUserRoles')
                .addTag('Input Validation');
            throw new UpdateUserRolesException('User persona record is required');
        }
    }
    
    /**
     * @description Checks if the current UserPersona is for Organisation Administrator
     * @param userPersona Current UserPersona record
     * @return True if Organisation Administrator, False otherwise
     */
    @TestVisible
    private static Boolean isOrganisationAdministrator(UserPersona__c userPersona) {
        return userPersona.PersonaName__c == 'Organisation Administrator';
    }
    
    /**
     * @description Validates if the user being updated is the last org admin
     * @param tenantId TenantID__c value from User record
     * @param accountId Account record ID
     * @param userId User record ID
     * @return True if user is last org admin, False otherwise
     * @throws UpdateUserRolesException if query fails
     */
    @TestVisible
    private static Boolean isLastOrgAdmin(String tenantId, String accountId, String userId) {
        List<UserPersona__c> lastOrgAdmin = [
            SELECT Id, PersonAccount__c, User__c
            FROM UserPersona__c
            WHERE PersonaName__c = 'Organisation Administrator'
                AND StartDate__c <= TODAY
                AND TenantID__r.TenantID__c = :tenantId
                AND (EndDate__c > TODAY OR EndDate__c = null)
                AND User__r.IsActive=true
                AND User__c NOT IN (SELECT userId FROM UserLogin WHERE IsFrozen = TRUE)
            WITH SYSTEM_MODE
        ];
        
        if (lastOrgAdmin.size()==1) {
            Boolean isLastAdmin = (lastOrgAdmin[0].PersonAccount__c == accountId && 
                                    lastOrgAdmin[0].User__c == userId);
            
            Nebula.Logger.debug('Last org admin check: ' + isLastAdmin 
                                + ' for user: ' + lastOrgAdmin[0].User__c 
                                + ' and account: ' + lastOrgAdmin[0].PersonAccount__c)
                .addTag('UpdateUserRoles');
            
            return isLastAdmin;
        }
        
        return false;
    }
    
    /**
     * @description Gets new Persona for the selected role
     * @param selectedRole API name of the role
     * @param tenantId TenantID__c value from User record
     * @return Persona record for the selected role
     * @throws UpdateUserRolesException if Persona not found
     */
    @TestVisible
    private static Persona__c getNewPersonaForRole(String selectedRole, String tenantId) {
        List<Persona__c> personas = [
            SELECT Id, Name, PermissionSetGroupApiName__c
            FROM Persona__c
            WHERE PersonaAPIName__c = :selectedRole
                AND TenantID__r.TenantID__c = :tenantId
            WITH SYSTEM_MODE
            LIMIT 1
        ];
        
        if (personas.isEmpty()) {
            Nebula.Logger.error('Persona not found for role: ' + selectedRole)
                .addTag('UpdateUserRoles');
            throw new UpdateUserRolesException('Persona not found for role: ' + selectedRole);
        }
        
        Nebula.Logger.info('Found Persona for role: ' + selectedRole)
            .addTag('UpdateUserRoles');
        
        return personas[0];
    }
    
    /**
     * @description Checks if user already has UserPersona for the new role
     * @param personaId Persona record ID
     * @param accountId Account record ID
     * @param tenantId TenantID__c value from User record
     * @return True if UserPersona exists, False otherwise
     * @throws UpdateUserRolesException if query fails
     */
    @TestVisible
    private static Boolean checkExistingUserPersona(String personaId, String accountId, String tenantId) {
        List<UserPersona__c> existingUserPersonas = [
            SELECT Id
            FROM UserPersona__c
            WHERE Persona__c = :personaId
                AND PersonAccount__c = :accountId
                AND Status__c = 'Completed'
                AND TenantID__r.TenantID__c = :tenantId
                AND (EndDate__c > TODAY OR EndDate__c = null)
            WITH SYSTEM_MODE
            LIMIT 1
        ];
        
        Boolean exists = !existingUserPersonas.isEmpty();
        
        Nebula.Logger.info('Existing UserPersona check: ' + exists)
            .addTag('UpdateUserRoles');
        
        return exists;
    }
    
    /**
     * @description Creates new UserPersona record with all required fields
     * @param accountId Account record ID
     * @param tenantId Salesforce Tenant record ID
     * @param userId User record ID
     * @param personaId Persona record ID
     * @param username Username for naming convention
     * @param personaName Persona name for naming convention
     * @return New UserPersona record (not yet inserted)
     */
    @TestVisible
    private static UserPersona__c createNewUserPersona(
        String accountId, 
        String tenantId, 
        String userId, 
        String personaId,
        String username,
        String personaName
    ) {
        UserPersona__c newUserPersona = new UserPersona__c(
            StartDate__c = DateTime.now(),
            PersonAccount__c = accountId,
            Status__c = 'Completed',
            TenantID__c = tenantId,
            User__c = userId,
            Persona__c = personaId,
            Name = username +' ' + personaName
        );
        
        Nebula.Logger.info('Created new UserPersona record structure')
            .addTag('UpdateUserRoles');
        
        return newUserPersona;
    }
    
    /**
     * @description Upserts UserPersona records (updates old with EndDate, inserts new)
     * @param oldUserPersonaId ID of existing UserPersona to end-date
     * @param newUserPersona New UserPersona record to insert
     * @return Number of records upserted
     * @throws UpdateUserRolesException if upsert operations fail
     */
    @TestVisible
    private static Integer upsertUserPersonas(String oldUserPersonaId, UserPersona__c newUserPersona) {
        Integer recordCount = 0;
        
        try {
            // Step 1: Update old UserPersona with EndDate
            if (!String.isBlank(oldUserPersonaId)) {
                List<UserPersona__c> oldRecords = [
                    SELECT Id
                    FROM UserPersona__c 
                    WHERE Id = :oldUserPersonaId
                    WITH SYSTEM_MODE
                    LIMIT 1
                ];
                
                if (oldRecords.isEmpty()) {
                    Nebula.Logger.error('Old UserPersona record not found with ID: ' + oldUserPersonaId)
                        .addTag('UpdateUserRoles');
                    throw new UpdateUserRolesException('Old UserPersona record not found with ID: ' + oldUserPersonaId);
                }
                
                UserPersona__c oldRecord = new UserPersona__c(
                    Id = oldRecords[0].Id,
                    EndDate__c = DateTime.now()
                );
                
                Database.update(oldRecord, AccessLevel.SYSTEM_MODE);
                recordCount++;
                
                Nebula.Logger.info('Successfully updated old UserPersona with end date')
                    .addTag('UpdateUserRoles');
            }
            
            // Step 2: Insert new UserPersona
            if (newUserPersona != null) {
                Database.insert(newUserPersona, AccessLevel.SYSTEM_MODE);
                recordCount++;
                
                Nebula.Logger.info('Successfully inserted new UserPersona record')
                    .addTag('UpdateUserRoles');
            }
            
            Nebula.Logger.info('Successfully processed ' + recordCount + ' UserPersona records')
                .addTag('UpdateUserRoles');
            
            return recordCount;
            
        } catch (Exception e) {
            Nebula.Logger.error('Error in upsertUserPersonas: ' + e.getMessage())
                .setExceptionDetails(e)
                .addTag('UpdateUserRoles');
            throw new UpdateUserRolesException('Error upserting UserPersona records: ' + e.getMessage());
        }
    }
    
    /**
     * @description Handles exceptions and populates response with error details
     * @param response Response object to populate with error information
     * @param e Exception that was thrown
     * @param context Context description for the error
     */
    @TestVisible
    private static void handleException(Response response, Exception e, String context) {
        response.success = false;
        response.errorMessage = label.UpdateRoleErrorUpdatingRole;
        response.upsertedRecordCount = 0;
        
        Nebula.Logger.error(context + ': ' + e.getMessage())
            .setExceptionDetails(e)
            .addTag('UpdateUserRoles')
            .addTag('Error Handling');
    }
}