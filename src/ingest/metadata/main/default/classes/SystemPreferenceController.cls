/**
 * @description Controller to fetch system preference data (Time Zone, Gender Identity) for a specific Person Account. 
 *              Used by Lightning Components.
 * @see HZCM-730
 */
@NamespaceAccessible
public without sharing class SystemPreferenceController {
    
    /**
     * @description Wrapper class for Account Preference Details
     */
    @NamespaceAccessible
    public class AccountPreferenceDetailsWrapper {
        @AuraEnabled
        public String genderIdentity { get; set; }
        
        @AuraEnabled
        public String genderIdentityName { get; set; }
        
        @AuraEnabled
        public String timeZoneSidKey { get; set; }
        
        @AuraEnabled
        public String errorMessage { get; set; }
    }
    
    /**
     * @description Retrieves the global list of all available TimeZoneSidKey values
     * and their corresponding display labels from Salesforce metadata.
     * @return A list of objects containing label and value strings for a combobox.
     */
    @AuraEnabled(cacheable=true)
    public static List<Object> getGlobalTimeZoneOptions() {
        List<Object> options = new List<Object>();
        
        // Use Schema Describe to get picklist values for the User.TimeZoneSidKey field
        Schema.DescribeFieldResult fieldResult = User.TimeZoneSidKey.getDescribe();
        List<Schema.PicklistEntry> picklistEntries = fieldResult.getPicklistValues();
        
        for (Schema.PicklistEntry p : picklistEntries) {
            options.add(new Map<String, String>{
                'label' => p.getLabel(),
                'value' => p.getValue()
            });
        }
        
        return options;
    }
    /**
     * @description Fetches Account Preference Details (Gender Identity, TimeZone, etc.) for the Person Account.
     *              Queries in User Mode to respect security and field-level access.
     *              Returns a wrapper object to easily extend with additional fields in the future.
     * @param personAccountId The ID of the Person Account record being viewed
     * @return AccountPreferenceDetailsWrapper containing the preference details
     */
    @AuraEnabled(cacheable=true)
    public static AccountPreferenceDetailsWrapper getAccountPreferenceDetails(Id personAccountId) {
        AccountPreferenceDetailsWrapper wrapper = new AccountPreferenceDetailsWrapper();
        
        try {
            if (!hasCustomPermission('th_dev__ManageUsersAndAccess')) {
                wrapper.errorMessage=System.Label.ViewPreferencesError;
                return wrapper;
            }
            
            // Fetch Account details (Gender Identity ID and Name)
            Account personAccount = [SELECT GenderIdentity__pc, GenderIdentity__pr.Name FROM Account WHERE Id = :personAccountId WITH USER_MODE LIMIT 1];
            
            if (personAccount.GenderIdentity__pc != null) {
                wrapper.genderIdentity = personAccount.GenderIdentity__pc; // Store ID for terminology selector
                wrapper.genderIdentityName = personAccount.GenderIdentity__pr != null ? personAccount.GenderIdentity__pr.Name : '';
            }
            
            // Fetch User TimeZone
            List<User> userList = [
                SELECT TimeZoneSidKey 
                FROM User 
                WHERE PersonAccountId__c = :personAccountId 
                WITH SYSTEM_MODE
                LIMIT 1
            ];
            
            if (!userList.isEmpty()) {
                wrapper.timeZoneSidKey = userList[0].TimeZoneSidKey;
            } 
            return wrapper;
        } catch (Exception e) {
            Nebula.Logger.error('Error querying Person Account for preference details')
                .setExceptionDetails(e)
                .addTag('SystemPreference')
                .addTag('AccountPreferenceDetailsNotFound');
            Nebula.Logger.saveLog();
            return wrapper;
        }
    }

    /**
     * @description Generic method to update Account Preference Details (Gender Identity, Timezone, etc.).
     *              Validates permission and updates specified Account and User fields.
     *              Designed to be reusable and scalable for future preference updates.
     * @param personAccountId The ID of the Person Account to update
     * @param genderIdentityId The ID of the Gender Identity (CodeSetBundle record ID) - can be null
     * @param newTimeZoneKey The new TimeZoneSidKey for the associated User - can be null
     * @return Boolean indicating success or failure
     */
    @AuraEnabled
    public static Boolean updateAccountPreferenceDetails(Id personAccountId, String genderIdentityId, String newTimeZoneKey) {
        try {
            if (!hasCustomPermission('th_dev__ManageUsersAndAccess')) {
                throw new FlowException(System.Label.PreferencesError);
            }
            // --- Update Account (Gender Identity) ---
            Boolean hasAccountUpdates = false;
            Account accountToUpdate = new Account(Id = personAccountId);
            
            // Handle Gender Identity update
            if (genderIdentityId != null) {
                if (String.isBlank(genderIdentityId)) {
                    // Clear the field if empty string passed
                    accountToUpdate.GenderIdentity__pc = null;
                    hasAccountUpdates = true;
                } else {
                    // Validate the CodeSetBundle record exists
                    List<CodeSetBundle> codeSetBundleList = [
                        SELECT Id, Name 
                        FROM CodeSetBundle 
                        WHERE Id = :genderIdentityId 
                        WITH SYSTEM_MODE
                        LIMIT 1
                    ];
                    
                    if (codeSetBundleList.isEmpty()) {
                        Nebula.Logger.error('CodeSetBundle not found for Gender Identity ID: ' + genderIdentityId)
                            .addTag('SystemPreference')
                            .addTag('UpdateAccountPreferenceDetails');
                        Nebula.Logger.saveLog();
                        return false;
                    }
                    
                    // Set the Gender Identity lookup
                    accountToUpdate.GenderIdentity__pc = codeSetBundleList[0].Id;
                    hasAccountUpdates = true;
                }
            }
            
            // Perform Account update if there are changes
            if (hasAccountUpdates) {
                TstUtil.forceException('updateAccountPreferenceDetailsDMLException');
                Database.update(accountToUpdate, true, AccessLevel.USER_MODE);
            }
        
            // --- Update User (TimeZone) ---
            // Only update timezone if newTimeZoneKey is provided
            if (newTimeZoneKey != null && String.isNotBlank(newTimeZoneKey)) {
                List<User> userList = [
                    SELECT Id, TimeZoneSidKey 
                    FROM User 
                    WHERE PersonAccountId__c = :personAccountId 
                    WITH SYSTEM_MODE
                    LIMIT 1
                ];
                if (!userList.isEmpty()) {
                    User userToUpdate = userList[0];
                    userToUpdate.TimeZoneSidKey = newTimeZoneKey;
                    TstUtil.forceException('updateUserTimeZoneDMLException');
                    Database.update(userToUpdate, true, AccessLevel.SYSTEM_MODE);
                }
            }
            return true;
        } catch (Exception e) {
            Nebula.Logger.error('Error updating Account Preference Details: ' + e.getMessage())
                .setExceptionDetails(e)
                .addTag('SystemPreference')
                .addTag('UpdateAccountPreferenceDetails');
            Nebula.Logger.saveLog();
            return false;
        }
    }

private static Boolean hasCustomPermission(String customPermissionApiName) {
    // Use FeatureManagement.checkPermission to check if the current user has the specified custom permission
    return FeatureManagement.checkPermission(customPermissionApiName);
}
}