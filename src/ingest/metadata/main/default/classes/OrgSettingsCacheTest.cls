/**
 * @description Comprehensive test class for OrgSettingsCache using Salesforce Test Data Factory Framework.
 *              Tests caching behavior, exception handling, and org setting retrieval functionality.
 * @group Test Classes
 * @see OrgSettingsCache
 * @see TstUtil
 */
@isTest
@testVisible
private class OrgSettingsCacheTest {
    
    /**
     * @description Test data setup method creating test users for different scenarios
     */
    @TestSetup
    static void setupTestData() {
        // Create test user with standard profile
        TstUtil.createRunAsUser(
            TstUtil.STANDARD_USER_PROFILE,
            new List<String>{},
            new Map<String, Object>{
                'Email' => 'orgsettingstest@test.com',
                'LastName' => 'OrgSettingsTest'
            }
        );
    }
    
    /**
     * @description Helper method to get the test user created in @TestSetup
     * @return User test user
     */
    private static User getTestUser() {
        return [SELECT Id FROM User WHERE Email = 'orgsettingstest@test.com' LIMIT 1];
    }
    
    /**
     * @description Test isUserManagementAPIEnabled returns true when SkipUserManagementAPI__c is false
     */
    @isTest
    static void testUserManagementAPIEnabled() {
        User testUser = getTestUser();
        
        System.runAs(testUser) {
            // Create org setting with SkipUserManagementAPI__c = false (API enabled)
            OrgSetting__c orgSetting = new OrgSetting__c(
                SetupOwnerId = testUser.Id,
                SkipUserManagementAPI__c = false
            );
            insert orgSetting;
            
            Test.startTest();
            
            Boolean isEnabled = OrgSettingsCache.isUserManagementAPIEnabled();

            Test.stopTest();
            
            // Verify User Management API is enabled (inverted value)
            System.Assert.isTrue(isEnabled, 'User Management API should be enabled when SkipUserManagementAPI__c is false');
        }
    }
    
    /**
     * @description Test isUserManagementAPIEnabled returns false when SkipUserManagementAPI__c is true
     */
    @isTest
    static void testUserManagementAPIDisabled() {
        User testUser = getTestUser();
        
        System.runAs(testUser) {
            // Create org setting with SkipUserManagementAPI__c = true (API disabled)
            OrgSetting__c orgSetting = new OrgSetting__c(
                SetupOwnerId = testUser.Id,
                SkipUserManagementAPI__c = true
            );
            insert orgSetting;
            
            Test.startTest();
            
            Boolean isEnabled = OrgSettingsCache.isUserManagementAPIEnabled();
            
            Test.stopTest();
            
            // Verify User Management API is disabled (inverted value)
            System.Assert.isFalse(isEnabled, 'User Management API should be disabled when SkipUserManagementAPI__c is true');
        }
    }
    
    /**
     * @description Test with hierarchy custom setting at organization level
     */
    @isTest
    static void testOrganizationLevelSetting() {
        User testUser = getTestUser();
        
        // Create organization-level org setting (default for all users)
        OrgSetting__c orgSetting = new OrgSetting__c(
            SetupOwnerId = UserInfo.getOrganizationId(),
            SkipUserManagementAPI__c = false
        );
        insert orgSetting;
        
        System.runAs(testUser) {
            Test.startTest();
            
            Boolean isEnabled = OrgSettingsCache.isUserManagementAPIEnabled();
            
            Test.stopTest();
            
            // Verify organization-level setting is used
            System.Assert.isTrue(isEnabled, 'User Management API should be enabled using organization-level setting');
        }
    }
    
    /**
     * @description Test that user-level setting overrides organization-level setting
     */
    @isTest
    static void testUserLevelOverridesOrganizationLevel() {
        User testUser = getTestUser();
        
        // Create organization-level setting (API enabled)
        OrgSetting__c orgLevelSetting = new OrgSetting__c(
            SetupOwnerId = UserInfo.getOrganizationId(),
            SkipUserManagementAPI__c = false
        );

        // Create user-level setting (API disabled) - should override org level
        OrgSetting__c userLevelSetting = new OrgSetting__c(
            SetupOwnerId = testUser.Id,
            SkipUserManagementAPI__c = true
        );
        insert new List<OrgSetting__c>{orgLevelSetting, userLevelSetting};
        
        System.runAs(testUser) {
            
            
            Test.startTest();
            
            Boolean isEnabled = OrgSettingsCache.isUserManagementAPIEnabled();
            
            Test.stopTest();
            
            // Verify user-level setting overrides organization-level setting
            System.Assert.isFalse( isEnabled, 'User-level setting should override organization-level setting');
        }
    }

    /**HZCM-1289: Add Org wide default for custom setting OrgSetting__c
     * @description Create organization-level setting. Needs to be future to avoid mixed dml in tes setup.
     * @param skipUserManagementAPI Boolean value indicating whether to skip User Management API
     */
     @future
     @testVisible
     private static void createOrganizationLevelSetting(Boolean skipUserManagementAPI) {
         OrgSetting__c orgLevelSetting = new OrgSetting__c(
             SetupOwnerId = UserInfo.getOrganizationId(),
             SkipUserManagementAPI__c = skipUserManagementAPI
         );
         insert orgLevelSetting;
     }
}