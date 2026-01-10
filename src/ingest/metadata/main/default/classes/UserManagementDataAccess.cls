/**
 * @description Data Access class for User Management operations
 */
public without sharing class UserManagementDataAccess { 
    
    /**
     * @description Utility method to get current user's tenant ID
     * @return String Current user's tenant ID
     */
    public static String getCurrentUserTenantId() {
        User currentUser = [
            SELECT TenantID__c 
            FROM User 
            WHERE Id = :UserInfo.getUserId() 
            WITH SYSTEM_MODE
            LIMIT 1
        ];
        return currentUser.TenantID__c;
    }
    
    /**
     * @description Get UserPersona records based on Tenant ID using system mode
     *              We are fetching all the user personas for the tenant regardless of status,
     *              Since, We want user to verify incomplete user creations as well
     * @param tenantId Tenant ID to match against
     * @return List<UserPersona__c> List of UserPersona records
     */
    public static List<UserPersona__c> getUserPersonaRecords(String tenantId) {
        if(String.isBlank(tenantId)) {
            return new List<UserPersona__c>();
        }
        return [
            SELECT Id, PersonaName__c, Status__c, User__c, 
            User__r.PersonAccountID__c, User__r.LastLoginDate,
            PersonAccount__c, PersonAccount__r.Name, PersonAccount__r.PreferredName__pc, 
            PersonAccount__r.PersonEmail, PersonAccount__r.PersonMobilePhone, 
            TenantID__r.TenantID__c
            FROM UserPersona__c 
            WHERE TenantID__r.TenantID__c = :tenantId AND 
            StartDate__c <= TODAY AND 
            (EndDate__c = null OR EndDate__c > TODAY)
            WITH SYSTEM_MODE
            ORDER BY User__r.LastLoginDate DESC NULLS LAST
        ];
    }
}