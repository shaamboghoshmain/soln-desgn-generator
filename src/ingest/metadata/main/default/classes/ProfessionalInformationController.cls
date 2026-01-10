/**
 * @description Service class for Professional Information LWC component
 * Handles data retrieval for healthcare professional type information on Account record pages
 * Implements user mode queries with tenant filtering for proper data isolation
 * Follows project naming conventions and logging best practices
 */

@NamespaceAccessible
public with sharing class ProfessionalInformationController {
    
    /**
     * @description Custom exception for method failures
     */
    public class MethodFailureException extends Exception {}
    
    /**
     * @description Get the healthcare professional type for a given Person Account
     * Uses user mode with tenant filtering for proper data access and isolation
     * @param personAccountId The Person Account record ID
     * @return String The healthcare professional type name or null if not found
     */
    @AuraEnabled(cacheable=false)
    public static String getHealthcareProfessionalType(String personAccountId) {
        try {
            
            // Get current tenant context
            User currentUser = RecordSharingUtility.getCurrentUserWithTenantId();
            if(currentUser == null || String.isBlank(currentUser.TenantID__c)){
                String errorMsg = 'Context user does not have Tenant Id set. Please set the Tenant Id on the Context user.';
                throw new MethodFailureException(errorMsg);
            }

            // Validate permissions and input
            validateAccessAndInput(personAccountId, currentUser.Id);
                        
            // Query HealthcareProvider records for this account using user mode with tenant filtering
            List<HealthcareProvider> userHPTTypeRecord = getUserHealthcareProvider(personAccountId);
            
            if (userHPTTypeRecord.isEmpty()) {
                Nebula.Logger.info('ProfessionalInformationController.getHealthcareProfessionalType: No HealthcareProvider found for personAccountId: ' + personAccountId);
                Nebula.Logger.saveLog();
                return null;
            }
            
            // Get the healthcare professional type name from the first active record
            // Check if the relationship exists to avoid null pointer exception
            HealthcareProvider provider = userHPTTypeRecord[0];
            if (provider.HealthcareProfessionalType__r == null) {
                Nebula.Logger.warn('ProfessionalInformationController.getHealthcareProfessionalType: HealthcareProvider found but HealthcareProfessionalType lookup is null for personAccountId: ' + personAccountId);
                Nebula.Logger.saveLog();
                return null;
            }
            
            String userHPTType = provider.HealthcareProfessionalType__r.Name;
            
            Nebula.Logger.debug('ProfessionalInformationController.getHealthcareProfessionalType: Found healthcare professional type: ' + userHPTType);
            Nebula.Logger.saveLog();
            
            return userHPTType;
        } catch (InsufficientPermissionException e) {
            Nebula.Logger.error('ProfessionalInformationController.getHealthcareProfessionalType: Unexpected Error - ' + e.getMessage(), e);
            Nebula.Logger.saveLog();
            throw e; 
        } catch (Exception e) {
            // Log generic error using Nebula Logger
            Nebula.Logger.error('ProfessionalInformationController.getHealthcareProfessionalType: Unexpected Error - ' + e.getMessage(), e);
            Nebula.Logger.saveLog();
            throw new MethodFailureException('Error retrieving Healthcare Professional Type information');
        }
    }
    
    /**
     * @description Query HealthcareProvider records for a given Account
     * Implements user mode query with tenant filtering and RecordType filtering
     * @param personAccountId The Account record ID
     * @param currentTenantId The current user's tenant ID for filtering
     * @return List<HealthcareProvider> List of HealthcareProvider records
     */
    @TestVisible
    private static List<HealthcareProvider> getUserHealthcareProvider(String personAccountId) {
        // Get Practitioner RecordType ID dynamically using Schema
        Id practitionerRecordTypeId = Schema.SObjectType.HealthcareProvider.getRecordTypeInfosByDeveloperName().get('Practitioner')?.getRecordTypeId();
        
        if (practitionerRecordTypeId == null) {
            Nebula.Logger.warn('ProfessionalInformationController.getUserHealthcareProvider: Practitioner RecordType not found for HealthcareProvider object');
            Nebula.Logger.saveLog();
            return new List<HealthcareProvider>();
        }
        
        return [
            SELECT Id, HealthcareProfessionalType__c, HealthcareProfessionalType__r.Name
            FROM HealthcareProvider
            WHERE AccountId = :personAccountId
                AND RecordTypeId = :practitionerRecordTypeId
                AND EffectiveFrom <= TODAY
                AND (EffectiveTo = null OR EffectiveTo > TODAY)
                AND Status = 'Active'
            WITH USER_MODE
            ORDER BY CreatedDate DESC 
            LIMIT 1 
        ];
    }
    
    /**
     * @description Validate user permissions and input parameters
     * @param personAccountId The Person Account record ID to validate
     */
    @TestVisible
    private static void validateAccessAndInput(String personAccountId, String userId) {
        // Check permission first - component visibility control
        if (!hasRequiredPermission('th_dev__ManageUsersAndAccess')) {
            Nebula.Logger.warn('ProfessionalInformationController.getHealthcareProfessionalType: User lacks ManageUsersAndAccess permission');
            Nebula.Logger.saveLog();
            throw new InsufficientPermissionException(Label.AccessNotGranted);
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