/**
 * @description UpdateHPFApexAction class - Handles Healthcare Practitioner Facility operations
 * Provides invocable methods for Flow to manage healthcare facility assignments for practitioners
 * 
 * SECURITY MODEL:
 * - without sharing: Required because users with ManageUsersAndAccess permission need to 
 *   create/update HealthcarePractitionerFacility records that reference HealthcareFacility 
 *   records they don't directly own or have access to. This enables administrative practice 
 *   assignment workflows where authorized admins manage facility relationships on behalf of practitioners.
 * 
 * - WITH SYSTEM_MODE: Required to ensure DML operations succeed for HealthcarePractitionerFacility
 *   records regardless of the user's object-level permissions or field level security (TenantID__c). 
    Combined with the custom permission check, this provides a secure administrative interface.
 * 
 * - Custom Permission: ManageUsersAndAccess - Only users with this permission can execute this action.
 *
 * - Tenant Isolation: All operations are filtered by TenantID to ensure multi-tenant data isolation.
 *   Users can only manage facilities within their assigned tenant.
 * 
 */
public without sharing class UpdateHPFApexAction {

    private static final String ERROR_MESSAGE_UPDATE_PRACTICES =  System.Label.UpdatePracticeFlowError;
   
    
    /**
     * @description Custom exception for this class
     */
    public class UpdateHPFException extends Exception {}
    
    
    /**
     * @description Input parameters for the update practice invocable method
     */
    public class UpdatePracticeRequest {
        @InvocableVariable(label='Prior Selected Practice' description='Semicolon-separated HealthcareFacility IDs previously selected' required=false)
        public String priorSelectedPractice;
        
        @InvocableVariable(label='New Selected Practice' description='Semicolon-separated HealthcareFacility IDs newly selected' required=true)
        public String newSelectedPractice;
        
        @InvocableVariable(label='Tenant ID' description='The Tenant ID' required=false)
        public String tenantId;
        
        @InvocableVariable(label='Person Account ID' description='The Person Account ID' required=true)
        public String personAccountId;
    }
    
    /**
     * @description Output parameters for the update practice invocable method
     */
    public class UpdatePracticeResponse {
        @InvocableVariable(label='Success' description='Whether the operation succeeded')
        public Boolean success;
        
        @InvocableVariable(label='Message' description='Success or error message')
        public String message;
        
        @InvocableVariable(label='Records Created' description='Number of records created')
        public Integer recordsCreated;
        
        @InvocableVariable(label='Records Updated' description='Number of records updated')
        public Integer recordsUpdated;
    }
    
    /**
     * @description Updates Healthcare Practitioner Facility records based on practice selection changes
     * Handles both deactivation of removed facilities and creation of new facility associations
     * @param requests List of UpdatePracticeRequest objects containing practice change details
     * @return List<UpdatePracticeResponse> List of responses with operation results
     */
    @InvocableMethod(
        label='Update Practices' 
        description='Updates Healthcare Practitioner Facility records based on practice selection changes'
        category='Healthcare'
    )
    public static List<UpdatePracticeResponse> updatePractices(List<UpdatePracticeRequest> requests) {
        List<UpdatePracticeResponse> responses = new List<UpdatePracticeResponse>();
        
        try {
            // Validate input
            if (requests == null || requests.isEmpty()) {
                return handleEmptyRequest();
            }
            
            // Check permission - user must have ManageUsersAndAccess custom permission
            if (!hasManageUsersAndAccessPermission()) {
                UpdatePracticeResponse errorResponse = createErrorResponse(System.Label.UpdatePracticePermission);
                logError('User does not have ManageUsersAndAccess permission', null);
                responses.add(errorResponse);
                return responses;
            }

            // Test utility hook - allows test to simulate unexpected exception
            TstUtil.forceException('updatePracticesTopLevelException');
            
            // Bulk DML lists for all requests
            List<HealthcarePractitionerFacility> hpfsToUpdate = new List<HealthcarePractitionerFacility>();
            List<HealthcarePractitionerFacility> hpfsToCreate = new List<HealthcarePractitionerFacility>();
            
            // Process each request individually
            for (UpdatePracticeRequest req : requests) {
                UpdatePracticeResponse response = processRequest(req, hpfsToUpdate, hpfsToCreate);
                responses.add(response);
            }
            
            // Perform DML operations if any changes were made
            performDmlOperations(hpfsToUpdate, hpfsToCreate, responses);
            
            return responses;
            
        } catch (Exception e) {
            // Top-level exception handler for unexpected errors
            UpdatePracticeResponse errorResponse = createErrorResponse(ERROR_MESSAGE_UPDATE_PRACTICES);
            responses.add(errorResponse);
            logError('Unexpected error in updatePractices: ' + e.getMessage(), e);
            
            return responses;
        }
    }
    
    /**
     * @description Process a single request with validation and security checks
     * @param req The request to process
     * @param hpfsToUpdate List to collect HPF records to update
     * @param hpfsToCreate List to collect HPF records to create
     * @return UpdatePracticeResponse Response for this request
     */
    @TestVisible
    private static UpdatePracticeResponse processRequest(
        UpdatePracticeRequest req,
        List<HealthcarePractitionerFacility> hpfsToUpdate,
        List<HealthcarePractitionerFacility> hpfsToCreate
    ) {
        UpdatePracticeResponse response = new UpdatePracticeResponse();
        response.recordsCreated = 0;
        response.recordsUpdated = 0;
        
        try {
            // Step 1: Validate request parameters are not blank
            if (String.isBlank(req.personAccountId)) {
                throw new UpdateHPFException('Person Account ID is required');
            }
            if (String.isBlank(req.tenantId)) {
                throw new UpdateHPFException('Tenant ID is required');
            }
            if (String.isBlank(req.newSelectedPractice)) {
                throw new UpdateHPFException('New Selected Practice is required');
            }

            //Get the tenant sharing cache record
            String cacheKey = 'CurrentContextUserTenantSharingCache' + UserInfo.getUserId().right(8);
            TenantSharingCacheWrapper tenantSharingCacheRecord = RecordSharingUtility.getCurrentUserSessionCache(cacheKey);
            req.tenantId = tenantSharingCacheRecord.getTenantId();

            // Step 2: Auto-populate priorSelectedPractice
            req.priorSelectedPractice = getActiveFacilityIds(req.personAccountId, req.tenantId);

            // Step 3: Parse facility IDs
            Set<String> priorSet = parseFacilityIds(req.priorSelectedPractice);
            Set<String> newSet = parseFacilityIds(req.newSelectedPractice);
            
            // Step 4: Compare prior and new practice selections - check for changes
            if (priorSet.equals(newSet)) {
                response.success = false;
                response.message = 'No changes made';
                Nebula.Logger.info('No changes detected for practice update')
                    .addTag('UpdateHPFApexAction')
                    .addTag('No Changes');
                return response;
            }
            
            // Step 5: Get required data for processing (includes account-tenant validation)
            RequestProcessingData processingData = getProcessingData(req.personAccountId, req.tenantId);
            
            // Step 6: Validate facilities belong to the same tenant
            validateFacilityTenantConsistency(req.tenantId, priorSet, newSet);
            
            // Step 7: Find removed and added facilities
            Set<String> removedFacilities = new Set<String>(priorSet);
            removedFacilities.removeAll(newSet);
            
            Set<String> addedFacilities = new Set<String>(newSet);
            addedFacilities.removeAll(priorSet);
            
            // Step 8: Build facility processing context
            FacilityProcessingContext facilityContext = new FacilityProcessingContext();
            facilityContext.accountId = req.personAccountId;
            facilityContext.tenantId = req.tenantId;
            facilityContext.processingData = processingData;
            facilityContext.hpfsToUpdate = hpfsToUpdate;
            facilityContext.hpfsToCreate = hpfsToCreate;
            
            // Step 9: Process removed facilities (deactivate HPF records)
            if (!removedFacilities.isEmpty()) {
                response.recordsUpdated = processRemovedFacilities(removedFacilities, facilityContext);
            }
            
            // Step 10: Process added facilities (create new HPF records)
            if (!addedFacilities.isEmpty()) {
                response.recordsCreated = processAddedFacilities(addedFacilities, facilityContext);
            }
            
            response.success = true;
            response.message = 'Assigned Practices updated';
            return response;
            
        } catch (Exception e) {
            response.success = false;
            response.message = ERROR_MESSAGE_UPDATE_PRACTICES;
            logError('Error processing request: ' + e.getMessage(), e);
            return response;
        }
    }
    
    /**
     * @description Gets active HealthcarePractitionerFacility IDs for a given account and tenant
     * This is used to auto-populate priorSelectedPractice if not provided
     * @param accountId The person account ID
     * @param tenantId The tenant ID
     * @return String Semicolon-separated list of active facility IDs (or empty string if none)
     */
    @TestVisible
    private static String getActiveFacilityIds(String accountId, String tenantId) {
        List<String> facilityIds = new List<String>();
        
        // Query active HPF records for this account and tenant
        List<HealthcarePractitionerFacility> activeHPFs = [
            SELECT HealthcareFacilityId
            FROM HealthcarePractitionerFacility
            WHERE AccountId = :accountId
            AND TenantID__r.TenantID__c = :tenantId
            AND IsActive = true
            WITH SYSTEM_MODE
            ORDER BY HealthcareFacilityId
        ];
        
        // Collect facility IDs
        for (HealthcarePractitionerFacility hpf : activeHPFs) {
            facilityIds.add(hpf.HealthcareFacilityId);
        }
        
        // Return semicolon-separated string
        return facilityIds.isEmpty() ? '' : String.join(facilityIds, ';');
    }
    
    /**
     * @description Validates that all facilities belong to the specified tenant
     * @param tenantId The tenant ID to validate against
     * @param priorFacilityIds Set of prior facility IDs
     * @param newFacilityIds Set of new facility IDs
     * @throws UpdateHPFException if tenant validation fails
     */
    @TestVisible
    private static void validateFacilityTenantConsistency(
        String tenantId,
        Set<String> priorFacilityIds,
        Set<String> newFacilityIds
    ) {
        // Combine all facility IDs for validation
        Set<String> allFacilityIds = new Set<String>();
        allFacilityIds.addAll(priorFacilityIds);
        allFacilityIds.addAll(newFacilityIds);
        
        if (allFacilityIds.isEmpty()) {
            return; // No facilities to validate
        }
        
        // Validate all facilities belong to the specified tenant
        List<HealthcareFacility> facilities = [
            SELECT Id, TenantID__r.TenantID__c
            FROM HealthcareFacility
            WHERE Id IN :allFacilityIds
            AND TenantID__r.TenantID__c = :tenantId
            WITH SYSTEM_MODE
        ];
        
        // If any facility belongs to a different tenant, throw exception
        if (facilities.size() != allFacilityIds.size()) {
            Set<String> foundIds = new Set<String>();
            for (HealthcareFacility facility : facilities) {
                foundIds.add(facility.Id);
            }
            Set<String> missingIds = new Set<String>(allFacilityIds);
            missingIds.removeAll(foundIds);
            
            throw new UpdateHPFException('Security violation: The following facilities do not belong to tenant ' + 
                tenantId + ': ' + String.join(new List<String>(missingIds), ', '));
        }
    }
    
    /**
     * @description Gets required data for processing the request
     * Also validates that the account belongs to the specified tenant
     * @param accountId The person account ID
     * @param tenantId The tenant ID
     * @return RequestProcessingData Data needed for processing
     * @throws UpdateHPFException if account doesn't belong to tenant or HealthcareProvider not found
     */
    @TestVisible
    private static RequestProcessingData getProcessingData(String accountId, String tenantId) {
        RequestProcessingData data = new RequestProcessingData();
        
        // Get HealthcareProvider, Account name, and Tenant lookup in one query
        // This also validates that the account belongs to the specified tenant
        List<HealthcareProvider> providers = [
            SELECT Id, Account.Name, Account.PersonContactId, TenantID__r.Id, TenantID__r.TenantID__c
            FROM HealthcareProvider
            WHERE AccountId = :accountId
            AND TenantID__r.TenantID__c = :tenantId
            WITH SYSTEM_MODE
            LIMIT 1
        ];
        
        if (providers.isEmpty()) {
            throw new UpdateHPFException('Security violation: Account ' + accountId + 
                ' does not belong to tenant ' + tenantId + ' or HealthcareProvider not found');
        }
        
        HealthcareProvider provider = providers[0];
        data.healthcareProviderId = provider.Id;
        data.accountName = provider.Account.Name;
        data.tenantLookupId = provider.TenantID__r.Id;
        data.practitionerId = provider.Account.PersonContactId;
        
        return data;
    }
    
    /**
     * @description Process removed facilities by deactivating HPF records
     * @param removedFacilityIds Set of facility IDs that were removed
     * @param context Facility processing context containing all required data
     * @return Integer Number of records to be updated
     */
    @TestVisible
    private static Integer processRemovedFacilities(
        Set<String> removedFacilityIds,
        FacilityProcessingContext context
    ) {
        // Query existing active HPFs for these facilities
        List<HealthcarePractitionerFacility> existingHPFs = [
            SELECT Id
            FROM HealthcarePractitionerFacility
            WHERE AccountId = :context.accountId
            AND TenantID__r.TenantID__c = :context.tenantId
            AND HealthcareFacilityId IN :removedFacilityIds
            AND IsActive = true
            WITH SYSTEM_MODE
        ];
        
        // Deactivate them
        for (HealthcarePractitionerFacility hpf : existingHPFs) {
            hpf.IsActive = false;
            hpf.EffectiveTo = Date.today();
            context.hpfsToUpdate.add(hpf);
        }
        
        return existingHPFs.size();
    }
    
    /**
     * @description Process added facilities by creating new HPF records
     * @param addedFacilityIds Set of facility IDs that were added
     * @param context Facility processing context containing all required data
     * @return Integer Number of records to be created
     */
    @TestVisible
    private static Integer processAddedFacilities(
        Set<String> addedFacilityIds,
        FacilityProcessingContext context
    ) {
        // Test utility hook
        TstUtil.forceException('processAddedFacilitiesException');
        
        // Get facility names
        Map<Id, String> facilityNames = new Map<Id, String>();
        for (HealthcareFacility facility : [
            SELECT Id, Name
            FROM HealthcareFacility
            WHERE Id IN :addedFacilityIds
            WITH SYSTEM_MODE
        ]) {
            facilityNames.put(facility.Id, facility.Name);
        }
        
        Integer count = 0;
        for (String facilityId : addedFacilityIds) {
            String facilityName = facilityNames.get(facilityId);
            
            if (String.isNotBlank(context.processingData.accountName) && String.isNotBlank(facilityName)) {
                HealthcarePractitionerFacility newHPF = new HealthcarePractitionerFacility();
                newHPF.Name = context.processingData.accountName + '-' + facilityName;
                newHPF.EffectiveFrom = Date.today();
                newHPF.HealthcareProviderId = context.processingData.healthcareProviderId;
                newHPF.HealthcareFacilityId = facilityId;
                newHPF.AccountId = context.accountId;
                newHPF.IsActive = true;
                newHPF.TenantID__c = context.processingData.tenantLookupId;
                newHPF.PractitionerId = context.processingData.practitionerId;
                
                context.hpfsToCreate.add(newHPF);
                count++;
            } else {
                Nebula.Logger.warn('Missing account or facility name for facilityId: ' + facilityId)
                    .addTag('UpdateHPFApexAction')
                    .addTag('Missing Data');
            }
        }
        
        return count;
    }
    
    /**
     * @description Handles empty or null request list
     * @return List<UpdatePracticeResponse> Single error response
     */
    @TestVisible
    private static List<UpdatePracticeResponse> handleEmptyRequest() {
        List<UpdatePracticeResponse> responses = new List<UpdatePracticeResponse>();
        UpdatePracticeResponse errorResponse = createErrorResponse(ERROR_MESSAGE_UPDATE_PRACTICES);
        responses.add(errorResponse);
        logError('Request cannot be null or empty', null);
        return responses;
    }
    
    /**
     * @description Performs DML operations for updates and inserts with rollback on failure
     * @param hpfsToUpdate List of HPF records to update
     * @param hpfsToCreate List of HPF records to create
     * @param responses List of responses to update on failure
     */
    @TestVisible
    private static void performDmlOperations(
        List<HealthcarePractitionerFacility> hpfsToUpdate,
        List<HealthcarePractitionerFacility> hpfsToCreate,
        List<UpdatePracticeResponse> responses
    ) {
        // Skip if no changes
        if (hpfsToUpdate.isEmpty() && hpfsToCreate.isEmpty()) {
            return;
        }
        
        // Create savepoint for rollback capability
        Savepoint sp = Database.setSavepoint();
        
        try {
            if (!hpfsToUpdate.isEmpty()) {
                update as system hpfsToUpdate;
                Nebula.Logger.info('Updated ' + hpfsToUpdate.size() + ' HealthcarePractitionerFacility records')
                    .addTag('UpdateHPFApexAction')
                    .addTag('DML Success');
            }
            
            if (!hpfsToCreate.isEmpty()) {
                insert as system hpfsToCreate;
                Nebula.Logger.info('Created ' + hpfsToCreate.size() + ' HealthcarePractitionerFacility records')
                    .addTag('UpdateHPFApexAction')
                    .addTag('DML Success');
            }
            
            Nebula.Logger.saveLog();
            
        } catch (DmlException e) {
            // Rollback all changes
            Database.rollback(sp);
            
            // Update all successful responses to indicate DML failure
            for (UpdatePracticeResponse resp : responses) {
                if (resp.success) {
                    resp.success = false;
                    resp.message = ERROR_MESSAGE_UPDATE_PRACTICES;
                    resp.recordsCreated = 0;
                    resp.recordsUpdated = 0;
                }
            }
            
            logError('DML Error in updatePractices - All changes rolled back: ' + e.getMessage(), e);
        }
    }
    
    /**
     * @description Parses semicolon-separated facility IDs and returns a Set
     * @param facilityIdsString Semicolon-separated IDs
     * @return Set<String> Set of facility IDs
     */
    @TestVisible
    private static Set<String> parseFacilityIds(String facilityIdsString) {
        Set<String> facilityIds = new Set<String>();
        if (String.isNotBlank(facilityIdsString)) {
            List<String> splitIds = facilityIdsString.split(';');
            for (String id : splitIds) {
                if (String.isNotBlank(id)) {
                    facilityIds.add(id.trim());
                }
            }
        }
        return facilityIds;
    }
    
    /**
     * @description Checks if the current user has the ManageUsersAndAccess custom permission
     * @return Boolean True if user has permission, false otherwise
     */
    @TestVisible
    private static Boolean hasManageUsersAndAccessPermission() {
        try {
            TstUtil.forceException('hasManageUsersAndAccessPermissionException');
            return FeatureManagement.checkPermission('th_dev__ManageUsersAndAccess');
        } catch (Exception e) {
            logError('Error checking ManageUsersAndAccess permission: ' + e.getMessage(), e);
            return false;
        }
    }

    /**
     * @description Creates an error response object
     * @param errorMessage The error message to include in the response
     * @return UpdatePracticeResponse Error response object with success=false
     */
    @TestVisible
    private static UpdatePracticeResponse createErrorResponse(String errorMessage) {
        UpdatePracticeResponse errorResponse = new UpdatePracticeResponse();
        errorResponse.success = false;
        errorResponse.message = errorMessage;
        errorResponse.recordsCreated = 0;
        errorResponse.recordsUpdated = 0;
        return errorResponse;
    }

    /**
     * @description Logs an error to Nebula Logger
     * @param errorMessage The error message to log
     * @param e The exception to log
     */
    @TestVisible
    private static void logError(String errorMessage, Exception e)
    {
        Nebula.Logger.error(errorMessage)
            .setExceptionDetails(e)
            .addTag('UpdateHPFApexAction');
        Nebula.Logger.saveLog();
    }
    
    /**
     * @description Wrapper class to hold data needed for processing a request
     */
    private class RequestProcessingData {
        Id healthcareProviderId;
        Id tenantLookupId;
        String accountName;
        Id practitionerId;
    }
    
    /**
     * @description Wrapper class to hold context for processing facility changes
     */
    private class FacilityProcessingContext {
        String accountId;
        String tenantId;
        RequestProcessingData processingData;
        List<HealthcarePractitionerFacility> hpfsToUpdate;
        List<HealthcarePractitionerFacility> hpfsToCreate;
    }

}