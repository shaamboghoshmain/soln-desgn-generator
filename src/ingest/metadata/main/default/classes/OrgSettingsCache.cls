/**
 * @description Utility class for caching and retrieving organization-level settings from the OrgSetting__c custom setting.
 *              This class provides a centralized way to access org settings with built-in caching(only transaction cache) to improve performance
 *              and reduce SOQL queries.
 * @author Salesforce Development Team
 * @date 2025
 */
public with sharing class OrgSettingsCache {
    
    /**
     * @description In-memory cache for storing org setting values to avoid repeated queries.
     *              Key: Setting field name, Value: Boolean setting value
     */
    private static Map<String, Boolean> orgSettingsMap = new Map<String, Boolean>();

    /**
     * @description Checks if a specific org setting is enabled for the current user. Results are cached in memory
     *              to optimize performance on subsequent calls.
     * @param settingName The API name of the field in OrgSetting__c custom setting (e.g., 'SkipUserManagementAPI__c')
     * @return Boolean value indicating whether the setting is enabled (true) or disabled (false)
     */
    @TestVisible
    private static Boolean isSettingEnabled(String settingName) {
        Nebula.Logger.debug('Checking if setting is enabled: ' + settingName)
            .addTag('OrgSettingsCache');
        if(orgSettingsMap.containsKey(settingName)) {
            return orgSettingsMap.get(settingName);
        }
        OrgSetting__c orgSetting = OrgSetting__c.getInstance(UserInfo.getUserId());
        Nebula.Logger.debug('Org setting found for user: ' + UserInfo.getUserId() + ' with value: ' + orgSetting.get(settingName))
            .addTag('OrgSettingsCache');
        Boolean settingValue = (Boolean)orgSetting.get(settingName);
        orgSettingsMap.put(settingName, settingValue);
        return settingValue;    
    }

    /**
     * @description Checks if User Management API functionality is enabled for the current user.
     *              This method returns the inverse of the SkipUserManagementAPI__c setting,
     *              meaning it returns true when the API should be used. Results are cached
     *              to optimize performance on subsequent calls.
     * @return Boolean value indicating whether User Management API is enabled (true) or disabled (false)
     * @example
     * if (OrgSettingsCache.isUserManagementAPIEnabled()) {
     *     // Perform User Management API operations
     * }
     */
    public static Boolean isUserManagementAPIEnabled() {
        Nebula.Logger.debug('Checking if User Management API is enabled')
            .addTag('OrgSettingsCache');
        return !isSettingEnabled('SkipUserManagementAPI__c');
    }

}