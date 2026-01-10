/**
 * @description Apex class for creating Medicare Provider Number identifiers via Flow/Process
 * Handles creation of new Identifier records with proper validation and error handling
 * 
 *  * SECURITY MODEL:
 * - Entry point protected by 'ManageUsersAndAccess' custom permission
 * - SYSTEM_MODE used for tenant isolation validation (HealthcarePractitionerFacility) to verify that 
 *   the healthcare practitioner facility belongs to the same tenant
 * - USER_MODE used for user-specific data access (Identifier)
 * - Multi-tenant security enforced through TenantId__c validation
 * - All operations logged via Nebula Logger for audit trail  
 * 
 * @author Salesforce Development Team
 * @date 2025-01-14
 * 
 * @example
 * CreateMedicareProviderNumber.Request req = new CreateMedicareProviderNumber.Request();
 * req.identifierValue = '123456A';
 * req.relatedPracticeId = healthcareFacilityId;
 * req.accountId = userAccountId;
 * List<CreateMedicareProviderNumber.Response> responses = CreateMedicareProviderNumber.createMedicareProviderNumber(new List<CreateMedicareProviderNumber.Request>{ req });
 */
public with sharing class CreateMedicareProviderNumber {
    
    // Constants
    private static final String CUSTOM_PERMISSION_API_NAME = 'th_dev__ManageUsersAndAccess';
    private static final String RECORD_TYPE_GENERAL = 'General';
    private static final String STATUS_ACTIVE = 'Active';
    private static final String STATUS_INACTIVE = 'Inactive';
    
    // General RecordType ID to avoid repeated schema lookups
    private static Id generalRecordTypeId = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName().get(RECORD_TYPE_GENERAL).getRecordTypeId();
    
    /**
     * @description Wrapper class for input parameters
     */
    public class Request {

        /**
         * @description Medicare Provider Number value
         */
        @InvocableVariable(label='Identifier Value' description='Medicare Provider Number value' required=true)
        public String identifierValue;
        
        /**
         * @description Healthcare Facility Id
         */
        @InvocableVariable(label='Related Practice Id' description='Healthcare Facility Id' required=true)
        public Id relatedPracticeId;
        
        /**
         * @description User Account Id
         */
        @InvocableVariable(label='Account Id' description='User Account Id' required=true)
        public Id accountId;
    }
    
    /**
     * @description Wrapper class for output results
     */
    public class Response {
        @InvocableVariable(label='Success' description='Indicates if operation was successful')
        public Boolean success;
        
        @InvocableVariable(label='Error Message' description='Error message if operation failed')
        public String errorMessage;
    }
    
    /**
     * @description Custom exception class for business logic errors
     */
    public class MedicareProviderNumberException extends Exception {}
    
    /**
     * @description Invocable method to create Medicare Provider Number
     * @param requests List of Request objects containing identifier details
     * @return List<Response> List of Response objects with operation results
     */
    @InvocableMethod(
        label='Create Medicare Provider Number'
        description='Creates a new Medicare Provider Number identifier for a healthcare practitioner'
        category='Identifier Management'
    )
    public static List<Response> createMedicareProviderNumber(List<Request> requests) {
        List<Response> responses = new List<Response>();
        
        // Validate input
        if (requests == null || requests.isEmpty()) {
            Response resp = new Response();
            resp.success = false;
            resp.errorMessage = 'No request data provided';
            responses.add(resp);
            return responses;
        }
        
        // Check custom permission
        if (!hasCustomPermission(CUSTOM_PERMISSION_API_NAME)) {
            Response resp = new Response();
            resp.success = false;
            resp.errorMessage = System.Label.CreateMedicareProviderNumber;
            responses.add(resp);
            
            Nebula.Logger.warn('User lacks permission: ' + CUSTOM_PERMISSION_API_NAME)
                .addTag('Permission Denied')
                .addTag('Medicare Provider Number');
            Nebula.Logger.saveLog();
            
            return responses;
        }

        // Get Current User Tenant Id 
        User currentUser = [ SELECT Id, TenantID__c FROM User WHERE Id = :UserInfo.getUserId() WITH SYSTEM_MODE LIMIT 1 ];
        
        // Process each request
        for (Request req : requests) {
            Response resp = processMedicareProviderNumberRequest(req, currentUser.TenantID__c);
            responses.add(resp);
        }
        
        return responses;
    }
    
    /**
     * @description Process individual request to create Medicare Provider Number
     * @param req Request object with identifier details
     * @param tenantId Tenant Id of the current user
     * @return Response object with operation result
     */
    private static Response processMedicareProviderNumberRequest(Request req, String tenantId) {
        Response resp = new Response();
        resp.success = false;
        
        Savepoint sp = Database.setSavepoint();
        
        try {
            // Validate required fields
            validateRequest(req);
            
            // Get Healthcare Practitioner Facility record
            HealthcarePractitionerFacility hpfRecord = getHealthcarePractitionerFacility(
                req.accountId,
                req.relatedPracticeId,
                tenantId
            );
            if (hpfRecord == null) {
                Nebula.Logger.error('Healthcare Practitioner Facility record not found: ' + req.accountId + ' and ' + req.relatedPracticeId)
                    .addTag('Healthcare Practitioner Facility Not Found')
                    .addTag('Medicare Provider Number');
                throw new MedicareProviderNumberException(System.Label.GenericRequiredRecordError);
            }
            
            // Get Identifier Configuration
            IdentifierConfiguration__c idConfig = IdentifierService.getMedicareProviderNumberIdConfig();
            if (idConfig == null) {
                Nebula.Logger.error('Identifier Configuration record not found')
                    .addTag('Identifier Configuration Not Found')
                    .addTag('Medicare Provider Number');
                throw new MedicareProviderNumberException(System.Label.GenericRequiredRecordError);
            }
            
            // Handle existing identifier (update to inactive)
            updateExistingIdentifier(idConfig.IdTypeCode__c, hpfRecord.Id);
            
            // Create new identifier
            Identifier newIdentifier = new Identifier();
            newIdentifier.IdValue = req.identifierValue;
            newIdentifier.ParentRecordId = hpfRecord.Id;
            newIdentifier.RecordTypeId = generalRecordTypeId;
            newIdentifier.EffectiveDate = System.now();
            newIdentifier.IdTypeId = idConfig.IdTypeCode__c;
            newIdentifier.Status__c = STATUS_ACTIVE;

            Database.insert(newIdentifier, true, AccessLevel.USER_MODE);
            
            resp.success = true;
            
            Nebula.Logger.info('Medicare Provider Number created successfully')
                .addTag('Success')
                .addTag('Medicare Provider Number');
            
        } catch (MedicareProviderNumberException ex) {
            Database.rollback(sp);
            resp.success = false;
            resp.errorMessage = ex.getMessage();
            
            Nebula.Logger.error('Business logic error: ' + ex.getMessage())
                .addTag('Business Error')
                .addTag('Medicare Provider Number')
                .setExceptionDetails(ex);
                
        } catch (Exception ex) {
            Database.rollback(sp);
            resp.success = false;

            // Check for specific errors
            if (ex.getMessage().containsIgnoreCase(System.Label.ValidateMedicareProviderNumberError) || 
                ex.getMessage().containsIgnoreCase('INVALID_FIELD_FOR_INSERT_UPDATE')) {
                resp.errorMessage = System.Label.ValidateMedicareProviderNumberError;
            } else if (ex.getMessage().containsIgnoreCase(System.Label.MedicareProviderNumberAlreadyExistsForThisUser)) {
                resp.errorMessage = System.Label.MedicareProviderNumberAlreadyExistsForThisUser;
            } else if (ex.getMessage().containsIgnoreCase(System.Label.MedicareProviderNumberAlreadyExistsForDifferentUser)) {
                // Extract error message with account name
                // Expected format: "...FIELD_CUSTOM_VALIDATION_EXCEPTION, <label> <account name>: []"
                resp.errorMessage = extractAccountNameFromError(
                    ex.getMessage(), 
                    System.Label.MedicareProviderNumberAlreadyExistsForDifferentUser
                );
            } else {
                resp.errorMessage = System.Label.MedicareProviderNumberUpsertFailed;
            }
            
            Nebula.Logger.error('Unexpected error: ' + ex.getMessage())
                .addTag('Unexpected Error')
                .addTag('Medicare Provider Number')
                .setExceptionDetails(ex);

        } finally {
            Nebula.Logger.saveLog();
        }
        
        return resp;
    }
    
    /**
     * @description Validate request parameters
     * @param req Request object to validate
     * @throws MedicareProviderNumberException if validation fails
     */
    private static void validateRequest(Request req) {
        if (String.isBlank(req.identifierValue)) {
            throw new MedicareProviderNumberException('Identifier Value is required');
        }
        if (req.relatedPracticeId == null) {
            throw new MedicareProviderNumberException('Related Practice Id is required');
        }
        if (req.accountId == null) {
            throw new MedicareProviderNumberException('Account Id is required');
        }
    }
    
    /**
     * @description Get Healthcare Practitioner Facility record
     * @param accountId Account Id
     * @param facilityId Healthcare Facility Id
     * @param tenantId Tenant Id of the current user
     * @return HealthcarePractitionerFacility record or null if not found
     */
    private static HealthcarePractitionerFacility getHealthcarePractitionerFacility(Id accountId, Id facilityId, String tenantId) {
       
            List<HealthcarePractitionerFacility> hpfRecords = [
                SELECT Id
                FROM HealthcarePractitionerFacility
                WHERE AccountId = :accountId
                AND HealthcareFacilityId = :facilityId
                AND IsActive = true
                AND TenantId__r.TenantID__c = :tenantId
                WITH SYSTEM_MODE
                LIMIT 1
            ];
            return hpfRecords.isEmpty() ? null : hpfRecords[0];
       
    }
    
    /**
     * @description Update existing active identifier to inactive and set End Date to today
     * @param idTypeCode Id of code set bundle
     * @param parentRecordId Id of Healthcare Practitioner Facility
     */
    private static void updateExistingIdentifier(Id idTypeCode, Id parentRecordId) {
        try {
            List<Identifier> existingIdentifiers = [
                SELECT Id, Status__c, EndDate
                FROM Identifier
                WHERE IdTypeId = :idTypeCode
                AND Status__c = :STATUS_ACTIVE
                AND RecordTypeId = :generalRecordTypeId
                AND ParentRecordId = :parentRecordId
                WITH USER_MODE
                LIMIT 1
            ];

            // Test utility exception hook
            TstUtil.forceException('UpdateExistingIdentifierException');
            
            if (!existingIdentifiers.isEmpty()) {
                Identifier existingId = existingIdentifiers[0];
                existingId.Status__c = STATUS_INACTIVE;
                existingId.EndDate = Date.today();
                
                Database.update(existingId, true, AccessLevel.USER_MODE);
                
                Nebula.Logger.debug('Existing identifier updated to inactive: ' + existingId.Id)
                    .addTag('Identifier Update');
            }
        } catch (Exception ex) {
            // Log error but don't stop the process
            Nebula.Logger.error('Error updating existing identifier: ' + ex.getMessage())
                .addTag('Update Error')
                .setExceptionDetails(ex);
            throw new MedicareProviderNumberException('Failed to update existing identifier: ' + ex.getMessage());
        }
    }
    
    /**
     * @description Safely extracts error message containing account name from DML exception
     * Handles Salesforce DML exception format: "...FIELD_CUSTOM_VALIDATION_EXCEPTION, <label> <account name>: []"
     * @param fullMessage The complete exception message
     * @param labelPrefix The label prefix to search for
     * @return Extracted error message with account name or default label
     */
    private static String extractAccountNameFromError(String fullMessage, String labelPrefix) {
        
        Integer startIdx = fullMessage.indexOf(labelPrefix);
        
        // Look for the trailing ": []" pattern added by Salesforce DML exception
        Integer endIdx = fullMessage.indexOf(': []', startIdx);
        
        if (endIdx != -1) {
            // Extract label + account name, excluding the ": []" suffix
            return fullMessage.substring(startIdx, endIdx).trim();
        }
        
        // Fallback: ": []" pattern not found, use entire message from label onwards
        return fullMessage.substring(startIdx).trim();
    }
    
    /**
     * @description Check if current user has specified custom permission
     * @param customPermissionApiName Custom permission API name
     * @return Boolean indicating if user has the permission
     */
    private static Boolean hasCustomPermission(String customPermissionApiName) {
        // Use FeatureManagement.checkPermission for runtime
        return FeatureManagement.checkPermission(customPermissionApiName);
    }

}