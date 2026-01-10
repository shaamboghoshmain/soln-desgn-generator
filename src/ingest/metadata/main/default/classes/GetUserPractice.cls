/**
 * @description GetUserPractice class - Retrieves practice information for users
 * Provides methods to query and retrieve user practice data
 * 
 * SECURITY MODEL:
 * - Uses 'without sharing' because users do not have direct access to HealthcareFacility records
 * - Uses 'WITH SYSTEM_MODE' because users do not have access to TenantID__c field
 * - Security is enforced through:
 *   1. ManageUsersAndAccess custom permission check 
 *   2. Account TenantID validation - ensures requested tenantId matches Account's actual TenantID
 *   3. Cross-tenant access prevention - rejects requests with mismatched tenant IDs 
 *   4. Tenant isolation via TenantID filtering in queries 
 *   5. IsActive filtering for HealthcarePractitionerFacility 
 * 
 */
public without sharing class GetUserPractice {
    
    private static final String ERROR_MESSAGE_UPDATE_PRACTICES =  System.Label.UpdatePracticeFlowError;
    /**
     * @description Input parameters for the invocable method
     */
     public class Request {
        @InvocableVariable(label='Person Account ID' description='The Person Account ID to query' required=true)
        public String personAccountId;

        @InvocableVariable(label='Tenant ID' description='The Tenant ID' required=false)
        public String tenantId;
    }
    
    /**
     * @description Output parameters for the invocable method
     */
    public class Response {
        @InvocableVariable(label='Selected Facilities' description='List of selected HealthcareFacility records')
        public String selectedFacilities;
        
        @InvocableVariable(label='All Facilities' description='List of all HealthcareFacility records')
        public List<HealthcareFacility> allFacilities;
        
        @InvocableVariable(label='Success' description='Whether the operation succeeded')
        public Boolean success;
        
        @InvocableVariable(label='Error Message' description='Error message if operation failed')
        public String errorMessage;
    }

    @InvocableMethod(
        label='Get Practices' 
        description='Retrieves Healthcare Facilities Records by Tenant ID'
        category='Healthcare'
    )
    public static List<Response> getPractices(List<Request> requests) {
        List<Response> responses = new List<Response>();
        
        // Validate requests
        if (requests == null || requests.isEmpty()) {
            responses.add(createErrorResponse('Request cannot be null or empty'));
            return responses;
        }
        
        // Check permission ONCE (not per record)
        if (!hasManageUsersAndAccessPermission()) {
            responses.add(createErrorResponse(System.Label.UpdatePracticePermission));
            return responses;
        }
        
        // Separate valid and invalid requests
        List<Request> validRequests = new List<Request>();
        Set<String> allPersonAccountIds = new Set<String>();
        Set<String> allTenantIds = new Set<String>();
        // NEW: Validate Account TenantIDs match requested TenantIDs
        Map<String, String> accountToTenantMap;

        try {
            //Get the tenant sharing cache record
            String cacheKey = 'CurrentContextUserTenantSharingCache' + UserInfo.getUserId().right(8);
            TenantSharingCacheWrapper tenantSharingCacheRecord = RecordSharingUtility.getCurrentUserSessionCache(cacheKey);
            String currentTenantId = tenantSharingCacheRecord.getTenantId();
            allTenantIds.add(currentTenantId);
            
            for (Request req : requests) {
                if (req == null) {
                    responses.add(createErrorResponse('Request cannot be null'));
                    continue;
                }
                // Validate each request
                if (String.isBlank(req.personAccountId)) {
                    responses.add(createErrorResponse('Person Account ID cannot be null or empty'));
                    continue;
                }
                
                // Request is valid - add to collections
                req.tenantId = currentTenantId;
                validRequests.add(req);
                allPersonAccountIds.add(req.personAccountId);
            }
            
            // Only proceed if there are valid requests
            if (validRequests.isEmpty()) {
                Nebula.Logger.warn('All requests failed validation')
                    .addTag('GetUserPractice')
                    .addTag('Validation');
                Nebula.Logger.saveLog();
                return responses;
            }
            
            accountToTenantMap = validateAndGetAccountTenants(allPersonAccountIds);
        } catch (Exception e) {
            Nebula.Logger.error('Failed to validate account tenants: ' + e.getMessage() + 
                ' Stack Trace: ' + e.getStackTraceString())
                .addTag('GetUserPractice')
                .addTag('Tenant Validation Error')
                .setExceptionDetails(e);
            Nebula.Logger.saveLog();
            
            for (Request req : validRequests) {
                responses.add(createErrorResponse(ERROR_MESSAGE_UPDATE_PRACTICES));
            }
            return responses;
        }

        // NEW: Filter requests that pass tenant validation
        List<Request> tenantValidatedRequests = validateRequestTenants(
            validRequests, 
            accountToTenantMap,
            responses
        );

        // Only proceed if there are tenant-validated requests
        if (tenantValidatedRequests.isEmpty()) {
            Nebula.Logger.warn('All requests failed tenant validation')
                .addTag('GetUserPractice')
                .addTag('Tenant Validation');
            Nebula.Logger.saveLog();
            return responses;
        }

        // Rebuild the sets with only validated requests
        Set<String> validatedAccountIds = new Set<String>();
        Set<String> validatedTenantIds = new Set<String>();
        for (Request req : tenantValidatedRequests) {
            validatedAccountIds.add(req.personAccountId);
            validatedTenantIds.add(req.tenantId);
        }

        // Bulk query ALL selected facilities for validated accounts and tenants only
        Map<String, List<HealthcarePractitionerFacility>> facilitiesByAccount;
        Map<String, List<HealthcareFacility>> allFacilitiesByTenant;
        
        try {
            facilitiesByAccount = getActivePractitionerFacilitiesByAccount(validatedAccountIds, validatedTenantIds);
            allFacilitiesByTenant = getHealthcareFacilitiesByTenant(validatedTenantIds);
        } catch (Exception e) {
            // If bulk queries fail, all requests fail since they depend on this data
            Nebula.Logger.error('Bulk query failed: ' + e.getMessage() + ' Stack Trace: ' + e.getStackTraceString())
                .addTag('GetUserPractice')
                .addTag('Bulk Query Failure')
                .setExceptionDetails(e);
            Nebula.Logger.saveLog();
            
            // Return error response for all tenant-validated requests
            for (Request req : tenantValidatedRequests) {
                responses.add(createErrorResponse('Failed to query practice data: ' + e.getMessage()));
            }
            return responses;
        }
        
        // Process ONLY tenant-validated requests
        for (Request req : tenantValidatedRequests) {
            Response res = new Response();
            
            try {
                List<HealthcarePractitionerFacility> selectedFacilities = 
                    facilitiesByAccount.get(req.personAccountId);
                
                // Build semicolon-separated string
                Set<Id> selectedFacilityIds = new Set<Id>();
                if (selectedFacilities != null) {
                     // Test hook to force exception during individual request processing
                    TstUtil.forceException('individualRequestProcessingException');
        
                    for (HealthcarePractitionerFacility facility : selectedFacilities) {
                        selectedFacilityIds.add(facility.HealthcareFacilityId);
                    }
                }
                
                String semicolonSeparated = String.join(new List<Id>(selectedFacilityIds), ';');
                
                res.selectedFacilities = semicolonSeparated;
                // Get facilities for this tenant, default to empty list if not found
                res.allFacilities = allFacilitiesByTenant.get(req.tenantId);
                if (res.allFacilities == null) {
                    res.allFacilities = new List<HealthcareFacility>();
                    res.success = false;
                    res.errorMessage = ERROR_MESSAGE_UPDATE_PRACTICES;
                    responses.add(res);
                    //Add Nebula Logger error
                    Nebula.Logger.error('No healthcare facilities found for tenant: ' + req.tenantId)
                        .addTag('GetUserPractice')
                        .addTag('No Healthcare Facilities');
                    Nebula.Logger.saveLog();
                    continue;
                }
                res.success = true;
                
            } catch (Exception e) {
                res.success = false;
                res.errorMessage = 'Error: ' + e.getMessage();
                
                // Log exception with stack trace
                Nebula.Logger.error('Exception during practice retrieval: ' + e.getMessage()+' Stack Trace: ' + e.getStackTraceString())
                    .addTag('GetUserPractice')
                    .addTag('Exception')
                    .setExceptionDetails(e);
                Nebula.Logger.saveLog();
            }
            
            responses.add(res);
        }
        
        Nebula.Logger.info('GetUserPractice completed')
            .addTag('GetUserPractice');
        Nebula.Logger.saveLog();
        
        return responses;
    }
    
    // New bulk query methods needed:
    private static Map<String, List<HealthcarePractitionerFacility>> getActivePractitionerFacilitiesByAccount(
        Set<String> personAccountIds, Set<String> tenantIds) {

        // Test hook to force exception
        TstUtil.forceException('getActivePractitionerFacilitiesByAccountException');
    
        
        Map<String, List<HealthcarePractitionerFacility>> resultMap = 
            new Map<String, List<HealthcarePractitionerFacility>>();
        
        // Single query for all accounts
        List<HealthcarePractitionerFacility> allFacilities = [
            SELECT Id, HealthcareFacilityId, IsActive, TenantID__c, AccountId
            FROM HealthcarePractitionerFacility
            WHERE IsActive = true
            AND TenantID__r.TenantID__c IN :tenantIds
            AND AccountId IN :personAccountIds
            WITH SYSTEM_MODE
        ];
        
        // Group by AccountId
        for (HealthcarePractitionerFacility facility : allFacilities) {
            if (!resultMap.containsKey(facility.AccountId)) {
                resultMap.put(facility.AccountId, new List<HealthcarePractitionerFacility>());
            }
            resultMap.get(facility.AccountId).add(facility);
        }
        
        return resultMap;
    }
    
    /**
    * @description Bulk query all healthcare facilities by tenant
    * @param tenantIds Set of tenant IDs
    * @return Map<String, List<HealthcareFacility>> Map of tenant ID to list of healthcare facilities
    */
    private static Map<String, List<HealthcareFacility>> getHealthcareFacilitiesByTenant(Set<String> tenantIds) {
        Map<String, List<HealthcareFacility>> resultMap = new Map<String, List<HealthcareFacility>>();
        
        // Single query for all tenants
        List<HealthcareFacility> allFacilities = [
            SELECT Id, Name, AccountId, TenantID__c, TenantID__r.TenantID__c
            FROM HealthcareFacility
            WHERE TenantID__r.TenantID__c IN :tenantIds
            WITH SYSTEM_MODE
            ORDER BY Name ASC
        ];
        
        // Group by TenantID
        for (HealthcareFacility facility : allFacilities) {
            String tenantIdValue = facility.TenantID__r.TenantID__c;
            if (!resultMap.containsKey(tenantIdValue)) {
                resultMap.put(tenantIdValue, new List<HealthcareFacility>());
            }
            resultMap.get(tenantIdValue).add(facility);
        }
        
        return resultMap;
    }

    /**
     * @description Validates that each Account's TenantID matches the requested TenantID
     * @param personAccountIds Set of Account IDs to validate
     * @return Map<String, String> Map of AccountId to its TenantID__c value
     * @throws SecurityException if any account validation fails
     */
    private static Map<String, String> validateAndGetAccountTenants(Set<String> personAccountIds) {
        Map<String, String> accountToTenantMap = new Map<String, String>();
        
        // Query all accounts with their tenant IDs
        List<Account> accounts = [
            SELECT Id, TenantID__r.TenantID__c
            FROM Account
            WHERE Id IN :personAccountIds
            WITH SYSTEM_MODE
        ];
        
        // Build map
        for (Account acc : accounts) {
            if (acc.TenantID__r.TenantID__c != null) {
                accountToTenantMap.put(acc.Id, acc.TenantID__r.TenantID__c);
            }
        }
        
        // Check if all accounts were found
        if (accounts.size() != personAccountIds.size()) {
            Set<String> foundIds = new Set<String>();
            for (Account acc : accounts) {
                foundIds.add(acc.Id);
            }
            Set<String> missingIds = personAccountIds.clone();
            missingIds.removeAll(foundIds);
            
            Nebula.Logger.error('Account(s) not found: ' + String.join(new List<String>(missingIds), ', '))
                .addTag('GetUserPractice')
                .addTag('Account Validation');
            Nebula.Logger.saveLog();
        }
        
        return accountToTenantMap;
    }

    /**
     * @description Validates each request's tenantId matches the Account's actual TenantID
     * @param requests List of validated requests
     * @param accountToTenantMap Map of AccountId to TenantID
     * @param responses List to add error responses to
     * @return List<Request> Filtered list of requests that pass tenant validation
     */
    private static List<Request> validateRequestTenants(
        List<Request> requests, 
        Map<String, String> accountToTenantMap,
        List<Response> responses
    ) {
        List<Request> tenantValidatedRequests = new List<Request>();
        
        for (Request req : requests) {
            String accountTenantId = accountToTenantMap.get(req.personAccountId);
            
            // Check if account was found
            if (accountTenantId == null) {
                Nebula.Logger.error('Account not found or has no TenantID: ' + req.personAccountId)
                    .addTag('GetUserPractice')
                    .addTag('Account Validation');
                Nebula.Logger.saveLog();
                responses.add(createErrorResponse(
                    ERROR_MESSAGE_UPDATE_PRACTICES
                ));
                continue;
            }
            
            // CRITICAL: Validate that requested tenantId matches Account's actual tenantId
            if (accountTenantId != req.tenantId) {
                String errorMsg = 'Security violation: Requested TenantID (' + req.tenantId + 
                    ') does not match Account\'s TenantID (' + accountTenantId + ') for Account: ' + 
                    req.personAccountId;
                
                Nebula.Logger.error(errorMsg)
                    .addTag('GetUserPractice')
                    .addTag('Tenant Validation Failed')
                    .addTag('Security');
                Nebula.Logger.saveLog();
                
                responses.add(createErrorResponse(ERROR_MESSAGE_UPDATE_PRACTICES));
                continue;
            }
            
            // Request passed tenant validation
            tenantValidatedRequests.add(req);
        }
        
        return tenantValidatedRequests;
    }

    /**
    * @description Helper method to create error response objects
    * @param errorMessage The error message to include in the response
    * @return Response Error response object with success=false
    */
    @TestVisible
    private static Response createErrorResponse(String errorMessage) {
        Response errorResponse = new Response();
        errorResponse.success = false;
        errorResponse.errorMessage = errorMessage;
        Nebula.Logger.error(errorMessage)
            .addTag('GetUserPractice')
            .addTag('Validation Error');
        Nebula.Logger.saveLog();
        return errorResponse;
    }

    /**
    * @description Checks if user has ManageUsersAndAccess custom permission
    * @return Boolean True if user has permission
    */
    @TestVisible
    private static Boolean hasManageUsersAndAccessPermission() {
        try {
            TstUtil.forceException('hasManageUsersAndAccessPermissionException');
            return FeatureManagement.checkPermission('th_dev__ManageUsersAndAccess');
        } catch (Exception e) {
            Nebula.Logger.error('Error checking ManageUsersAndAccess permission: ' + e.getMessage()+' Stack Trace: ' + e.getStackTraceString())
                .addTag('GetUserPractice')
                .addTag('Permission Check Error')
                .setExceptionDetails(e);
            Nebula.Logger.saveLog();
            return false;
        }
    }
   
}