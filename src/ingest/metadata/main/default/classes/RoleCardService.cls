/**
 * @description Service class for Role Card LWC component
 * Handles data retrieval for user persona/role information on Account record pages
 * Implements system mode queries with tenant filtering for proper data isolation
 * Follows project naming conventions and logging best practices
 */
@NamespaceAccessible
public without sharing class RoleCardService {
    
    /**
     * @description Custom exception for method failures
     */
    public class MethodFailureException extends Exception {}
    
    /**
     * @description Get the active user persona role for a given Person Account
     * Uses system mode with tenant filtering for proper data access and isolation
     * @param personAccountId The Person Account record ID
     * @return String The persona name (role) or null if not found
     */
    @AuraEnabled(cacheable=false)
    public static String getUserRoleInformation(String personAccountId) {
        try {
            // Validate permissions and input
            validateAccessAndInput(personAccountId);
            
            // Get current tenant context
            User currentUser = RecordSharingUtility.getCurrentUserWithTenantId();
            if(currentUser == null || String.isBlank(currentUser.TenantID__c)){
                String errorMsg = 'Context user does not have Tenant Id set. Please set the Tenant Id on the Context user.';
                throw new MethodFailureException(errorMsg);
            }
            String currentTenantId = currentUser.TenantID__c;
            
            Nebula.Logger.debug('RoleCardService.getUserRoleInformation: Fetching role for personAccountId: ' + personAccountId + ', TenantID: ' + currentTenantId);
            
            // Query UserPersona records for this account using system mode with tenant filtering
            List<UserPersona__c> userPersonas = queryUserPersonaByAccount(personAccountId, currentTenantId);
            
            if (userPersonas.isEmpty()) {
                Nebula.Logger.info('RoleCardService.getUserRoleInformation: No UserPersona found for personAccountId: ' + personAccountId);
                Nebula.Logger.saveLog();
                return null;
            }
            
            // Get the first completed persona (there should typically be one completed persona per user)
            String personaName = userPersonas[0].PersonaName__c;
            
            Nebula.Logger.debug('RoleCardService.getUserRoleInformation: Found persona: ' + personaName);
            Nebula.Logger.saveLog();
            
            return personaName;
        } catch (Exception e) {
            // Log generic error using Nebula Logger
            Nebula.Logger.error('RoleCardService.getUserRoleInformation: Unexpected Error - ' + e.getMessage(), e);
            Nebula.Logger.saveLog();
            throw new MethodFailureException('Error retrieving role information');
        }
    }
    
    /**
     * @description Query UserPersona records for a given Account
     * Implements system mode query with tenant filtering
     * @param personAccountId The Account record ID
     * @param currentTenantId The current user's tenant ID for filtering
     * @return List<UserPersona__c> List of UserPersona records
     */
    @TestVisible
    private static List<UserPersona__c> queryUserPersonaByAccount(String personAccountId, String currentTenantId) {
        return [
            SELECT Id, PersonaName__c, Status__c, PersonAccount__c, TenantID__c
            FROM UserPersona__c
            WHERE PersonAccount__c = :personAccountId
            AND Status__c = 'Completed'
            AND TenantID__r.TenantID__c = :currentTenantId WITH SYSTEM_MODE
            ORDER BY CreatedDate DESC 
            LIMIT 1 
        ];
    }
    
    /**
     * @description Validate user permissions and input parameters
     * @param personAccountId The Person Account record ID to validate
     */
    @TestVisible
    private static void validateAccessAndInput(String personAccountId) {
        // Check permission first - component visibility control
        if (!hasRequiredPermission('th_dev__ManageUsersAndAccess')) {
            Nebula.Logger.warn('RoleCardService.getUserRoleInformation: User lacks ManageUsersAndAccess permission');
            Nebula.Logger.saveLog();
            throw new InsufficientPermissionException('Insufficient permissions to access user role information');
        }
        
        // Validate input
        if (String.isBlank(personAccountId)) {
            Nebula.Logger.warn('RoleCardService.getUserRoleInformation: personAccountId is null or empty');
            Nebula.Logger.saveLog();
            throw new MethodFailureException('Person Account ID cannot be null or empty');
        }
    }
    
    /**
     * @description Check if current user has required custom permission
     * @param permissionName Permission name to check
     * @return Boolean True if user has permission, false otherwise
     */
    @TestVisible
    private static Boolean hasRequiredPermission(String permissionName) {
        if (String.isBlank(permissionName)) {
            return false;
        }
        return FeatureManagement.checkPermission(permissionName);
    }
    
    /**
     * @description Custom exception for insufficient permissions
     */
    public class InsufficientPermissionException extends Exception {}
}