/**
 * @description Controller class for User Management component
 * Handles data retrieval and processing for user management functionality
 * Uses UserManagementDataAccess for data operations
 */
@NamespaceAccessible
public without sharing class UserManagementController {
    // Permission constant
    private static final String PERMISSION_FOR_USER = 'th_dev__ManageUsersAndAccess';
    
    /**
     * @description Custom exception for Insufficient Access.
     */
    public class InsufficientPermissionException extends Exception {}
    
    /**
     * @description Custom exception for Insufficient Access.
     */
    public class MethodFailureException extends Exception {}

    /**
     * @description Wrapper class for User Management component
     * Contains individual fields from UserPersona and Account for display in LWC datatable
     */
    public class UserManagementWrapper {
        /**
         * @description UserPersona ID
         */
        @AuraEnabled
        public Id userPersonaId { get; set; } 
        /**
         * @description Persona Name
         */
        @AuraEnabled
        public String personaName { get; set; }
        /**
         * @description Status
         */
        @AuraEnabled
        public String status { get; set; }
        /**
         * @description User ID
         */
        @AuraEnabled
        public Id userId { get; set; }
        /**
         * @description Person Account ID
         */
        @AuraEnabled
        public Id personAccountId { get; set; }
        /**
         * @description Last Login Date
         */
        @AuraEnabled
        public DateTime lastLoginDate { get; set; }
        /**
         * @description Account ID
         */
        @AuraEnabled
        public Id accountId { get; set; }
        /**
         * @description Account Name
         */
        @AuraEnabled
        public String accountName { get; set; }
        /**
         * @description Preferred Name
         */
        @AuraEnabled
        public String preferredName { get; set; }
        /**
         * @description Email
         */
        @AuraEnabled
        public String email { get; set; }
        /**
         * @description Mobile
         */
        @AuraEnabled
        public String mobile { get; set; } 
        
        /**
         * @description Constructor for UserManagementWrapper
         * @param userPersona UserPersona record
         */
        public UserManagementWrapper(UserPersona__c userPersona) {
            // Map UserPersona fields
            this.userPersonaId = userPersona.Id;
            this.personaName = userPersona.PersonaName__c;
            this.status = userPersona.Status__c;
            this.userId = userPersona.User__c;
            this.personAccountId = userPersona.User__r.PersonAccountID__c;
            this.lastLoginDate = userPersona.User__r.LastLoginDate;
            this.accountId = userPersona.PersonAccount__c;
            this.accountName = userPersona.PersonAccount__r.Name;
            this.preferredName = userPersona.PersonAccount__r.PreferredName__pc;
            this.email = userPersona.PersonAccount__r.PersonEmail;
            this.mobile = userPersona.PersonAccount__r.PersonMobilePhone;
        }
        
        /**
         * @description Default constructor
         */
        public UserManagementWrapper() {
            this.userPersonaId = null;
            this.personaName = null;
            this.status = null;
            this.userId = null;
            this.personAccountId = null;
            this.lastLoginDate = null;
            this.accountId = null;
            this.accountName = null;
            this.preferredName = null;
            this.email = null;
            this.mobile = null;
        }
    }
    
    /**
     * @description Get user management data for LWC component
     * @return List<UserManagementWrapper> List of wrapper objects containing user data
     */
    @AuraEnabled(cacheable=true)
    public static List<UserManagementWrapper> getUserManagementData() {
        return fetchUserManagementData();
    }

    /**
     * @description Get user management data for LWC component without cache
     * @return List<UserManagementWrapper> List of wrapper objects containing user data
     */
    @AuraEnabled(cacheable=false)
    public static List<UserManagementWrapper> refreshUserManagementData() {
        return fetchUserManagementData();
    }

    /**
     * @description Fetch user management data
     * @return List<UserManagementWrapper> List of wrapper objects containing user data
     */
    private static List<UserManagementWrapper> fetchUserManagementData() {
        try {
            // Check if user has required permission
            if (!hasRequiredPermission(PERMISSION_FOR_USER)) {
                throw new InsufficientPermissionException('Insufficient permissions to access user management data');
            }
            
            String currentUserTenantId = UserManagementDataAccess.getCurrentUserTenantId();
            
            if (String.isBlank(currentUserTenantId)) {
                return new List<UserManagementWrapper>();
            }
            
            // Get user persona records using UserManagementDataAccess
            List<UserPersona__c> userPersonas = UserManagementDataAccess.getUserPersonaRecords(currentUserTenantId);
            
            // Generate wrapper list
            return generateWrapperList(userPersonas);
            
        } catch (Exception e) {
            // Log error using Nebula Logger
            Nebula.Logger.error('UserManagementController.fetchUserManagementData: '+e.getMessage(),e);
            Nebula.Logger.saveLog();
            throw new MethodFailureException('Error retrieving user management data: ' + e.getMessage());
        }
    }

    /**
     * @description Check if current user has required custom permission
     * @param permissionName Permission name to check
     * @return Boolean True if user has permission, false otherwise
     */
    @AuraEnabled(cacheable=false)
    public static Boolean hasRequiredPermission(String permissionName) {
        if(String.isBlank(permissionName)) {
            return false;
        }
    	return (FeatureManagement.checkPermission(permissionName)==true);
    }
    
    
    /**
     * @description Generate wrapper list from UserPersona and Account data
     * @param userPersonas List of UserPersona records
     * @return List<UserManagementWrapper> Generated wrapper list
     */
    private static List<UserManagementWrapper> generateWrapperList(List<UserPersona__c> userPersonas) {         
        List<UserManagementWrapper> wrapperList = new List<UserManagementWrapper>();
        
        for (UserPersona__c userPersona : userPersonas) {
            // Create wrapper instance (constructor maps UserPersona fields directly)
            UserManagementWrapper wrapper = new UserManagementWrapper(userPersona);
            
            wrapperList.add(wrapper);
        }
        
        return wrapperList;
    }
    
}