/**
 * @description Test class for TenantUserSetupHelper using Salesforce Test Data Factory Framework
 * Tests the helper functionality for tenant user setup operations.
 * @group Test Classes
 * @see TenantUserSetupHelper
 * @see TestDataFactoryBase
 */
@isTest
private class TenantUserSetupHelperTest {
    
    private static final User TEST_USER_ADMIN = TstUtil.createRunAsUser(TstUtil.ADMINISTRATOR_PROFILE);
    
    /**
     * @description Test data setup method using TestDataFactoryBase
     */
    @TestSetup
    static void setupTestData() {
        System.runAs(TEST_USER_ADMIN) {
            
            // Create Tenant
            SObjectTestBuilder tenantBuilder = new SObjectTestBuilder(Tenant__c.SObjectType);
            Tenant__c testTenant = (Tenant__c) tenantBuilder.build().getRecord();
            testTenant.Name = 'Test Tenant';
            testTenant.TenantID__c = 'TESTHELPER001';
            testTenant.MarketSegment__c = 'Primary Care';
            insert testTenant;
            
            // Create Persona Templates
            SObjectTestBuilder personaBuilder = new SObjectTestBuilder(Persona__c.SObjectType);
            Persona__c testPersona = (Persona__c) personaBuilder.build().getRecord();
            testPersona.Name = 'Test Persona';
            testPersona.PersonaAPIName__c = 'TestPersona1';
            testPersona.PermissionSetGroupApiName__c = 'TestPermSet1';
            testPersona.IsTemplate__c = FALSE;
            testPersona.TenantID__c = testTenant.Id;
            insert testPersona;
            
            // Create Feature with Public Group
            SObjectTestBuilder featureBuilder = new SObjectTestBuilder(Feature__c.SObjectType);
            Feature__c testFeature = (Feature__c) featureBuilder.build().getRecord();
            testFeature.Name = 'Test Feature';
            testFeature.FeatureAPIName__c = 'TestFeature1';
            testFeature.IsPublicGroupFeature__c = TRUE;
            testFeature.IsTemplate__c = FALSE;
            testFeature.TenantID__c = testTenant.Id;
            insert testFeature;
            
            // Create Public Group
            Group testGroup = TstBase.createRegularPublicGroup('TESTHELPER001TestFeature1');
            
            // Update feature with public group ID
            testFeature.PublicGroupID__c = testGroup.Id;
            update testFeature;
        }
    }
    
    /**
     * @description Test prepareUserRecord method for admin user
     */
    @isTest
    static void testPrepareAdminUserRecord() {
        System.runAs(TEST_USER_ADMIN) {
            String tenantId = 'TESTHELPER001';
            TenantUserSetupHelper.UserSetupInput adminInput = createAdminInput();
            
            Test.startTest();
            User result = TenantUserSetupHelper.prepareUserRecord(tenantId, adminInput);
            Test.stopTest();
            
            // Validate result (record not inserted)
            System.assertNotEquals(null, result, 'Admin user should be prepared');
            System.assertEquals(adminInput.email, result.Email, 'Email should match');
            System.assertEquals(tenantId, result.TenantID__c, 'Tenant ID should match');
            System.assertEquals(null, result.Id, 'Record should not be inserted yet');
        }
    }
    
    /**
     * @description Test prepareUserRecord method for owner user
     */
    @isTest
    static void testPrepareOwnerUserRecord() {
        System.runAs(TEST_USER_ADMIN) {
            String tenantId = 'TESTHELPER001';
            TenantUserSetupHelper.UserSetupInput ownerInput = createOwnerInput();
            ownerInput.lastName = 'Owner' + tenantId;
            
            Test.startTest();
            User result = TenantUserSetupHelper.prepareUserRecord(tenantId, ownerInput);
            Test.stopTest();
            
            // Validate result (record not inserted)
            System.assertNotEquals(null, result, 'Owner user should be prepared');
            System.assertEquals(ownerInput.email, result.Email, 'Email should match');
            System.assertEquals(tenantId, result.TenantID__c, 'Tenant ID should match');
            System.assertEquals(null, result.Id, 'Record should not be inserted yet');
        }
    }
    
    /**
     * @description Test getPermissionSetGroupNamesFromPersonas method
     */
    @isTest
    static void testGetPermissionSetGroupNamesFromPersonas() {
        System.runAs(TEST_USER_ADMIN) {
            String tenantId = 'TESTHELPER001';
            List<String> personaApiNames = new List<String>{'TestPersona1'};
            
            Test.startTest();
            List<String> result = TenantUserSetupHelper.getPermissionSetGroupNamesFromPersonas(tenantId, personaApiNames);
            Test.stopTest();
            
            // Validate result
            System.assertEquals(1, result.size(), 'Should return 1 permission set group name');
            System.assertEquals('TestPermSet1', result[0], 'Permission set group name should match');
        }
    }
    
    /**
     * @description Test prepareGroupMemberships method
     */
    @isTest
    static void testPrepareGroupMemberships() {
        System.runAs(TEST_USER_ADMIN) {
            String tenantId = 'TESTHELPER001';
            Id testUserId = UserInfo.getUserId();
            
            Test.startTest();
            List<GroupMember> result = TenantUserSetupHelper.prepareGroupMemberships(testUserId, tenantId);
            Test.stopTest();
            
            // Validate result (records not inserted)
            System.assertEquals(1, result.size(), 'Should prepare 1 group membership');
            System.assertEquals(testUserId, result[0].UserOrGroupId, 'User ID should match');
            System.assertEquals(null, result[0].Id, 'Record should not be inserted yet');
        }
    }
    
    /**
     * @description Test prepareUserPersonasForUser method
     */
    @isTest
    static void testPrepareUserPersonasForUser() {
        System.runAs(TEST_USER_ADMIN) {
            String tenantId = 'TESTHELPER001';
            TenantUserSetupHelper.UserSetupInput adminInput = createAdminInput();
            
            // Create admin user first to satisfy validation
            User adminUser = TenantUserSetupHelper.prepareUserRecord(tenantId, adminInput);
            insert adminUser;
            Account personAccount ;
            System.runAs(adminUser) {
                personAccount =TstAccountUtil.createTestAccounts(1)[0];
            }
            Test.startTest();
            List<UserPersona__c> result = TenantUserSetupHelper.prepareUserPersonasForUser(tenantId, adminInput,personAccount);
            Test.stopTest();
            
            // Validate result (records not inserted)
            System.assertEquals(1, result.size(), 'Should prepare 1 UserPersona record');
            System.assertEquals(adminUser.Id, result[0].User__c, 'User ID should match');
            System.assertEquals(null, result[0].Id, 'Record should not be inserted yet');
        }
    }
    
    /**
     * @description Test userExists method
     */
    @isTest
    static void testUserExists() {
        System.runAs(TEST_USER_ADMIN) {
            String tenantId = 'TESTHELPER001';
            TenantUserSetupHelper.UserSetupInput adminInput = createAdminInput();
            
            // Create user first
            User adminUser = TenantUserSetupHelper.prepareUserRecord(tenantId, adminInput);
            insert adminUser;
            
            Test.startTest();
            Boolean existsResult = TenantUserSetupHelper.userExists(adminInput.externalId);
            Boolean notExistsResult = TenantUserSetupHelper.userExists('NonExistentUser');
            Test.stopTest();
            
            // Validate results
            System.assertEquals(true, existsResult, 'Should return true for existing user');
            System.assertEquals(false, notExistsResult, 'Should return false for non-existent user');
        }
    }
    
    /**
     * @description Test preparePermissionSetAssignments method : permission set group does not exists
     */
    @isTest
    static void testPreparePermissionSetAssignments() {
        System.runAs(TEST_USER_ADMIN) {
            Id testUserId = UserInfo.getUserId();
            List<String> permissionSetGroupNames = new List<String>{'TestPermSet1'};
            
            Test.startTest();
            List<PermissionSetAssignment> result = TenantUserSetupHelper.preparePermissionSetAssignments(testUserId, permissionSetGroupNames);
            Test.stopTest();
            
            // Validate result (records not inserted)
            System.assertEquals(0, result.size(), 'Should prepare 0 assignments (permission set group does not exist)');
        }
    }
    
    /**
     * @description Test with null/empty data
     */
    @isTest
    static void testWithNullEmptyData() {
        System.runAs(TEST_USER_ADMIN) {
            Test.startTest();
            
            // Test null persona names
            List<String> result1 = TenantUserSetupHelper.getPermissionSetGroupNamesFromPersonas('TESTHELPER001', null);
            System.assertEquals(0, result1.size(), 'Should return empty list for null personas');
            
            // Test empty persona names
            List<String> result2 = TenantUserSetupHelper.getPermissionSetGroupNamesFromPersonas('TESTHELPER001', new List<String>());
            System.assertEquals(0, result2.size(), 'Should return empty list for empty personas');
            
            // Test null permission set group names
            List<PermissionSetAssignment> result3 = TenantUserSetupHelper.preparePermissionSetAssignments(UserInfo.getUserId(), null);
            System.assertEquals(0, result3.size(), 'Should return empty list for null permission set groups');
            
            // Test empty permission set group names
            List<PermissionSetAssignment> result4 = TenantUserSetupHelper.preparePermissionSetAssignments(UserInfo.getUserId(), new List<String>());
            System.assertEquals(0, result4.size(), 'Should return empty list for empty permission set groups');
            
            Test.stopTest();
        }
    }
    
    /**
     * @description Helper method to create admin input
     * @return UserSetupInput Admin input data
     */
    private static TenantUserSetupHelper.UserSetupInput createAdminInput() {
        TenantUserSetupHelper.UserSetupInput adminInput = new TenantUserSetupHelper.UserSetupInput();
        adminInput.externalId = 'TestAdmin123';
        adminInput.firstName = 'Test';
        adminInput.lastName = 'Admin';
        adminInput.email = 'test.admin@example.com';
        adminInput.profileName = 'System Administrator';
        adminInput.timezoneSidKey = 'Australia/Sydney';
        adminInput.localeSidKey = 'en_AU';
        adminInput.emailEncodingKey = 'UTF-8';
        adminInput.languageLocaleKey = 'en_US';
        adminInput.isActive = true;
        adminInput.personaApiNames = new List<String>{'TestPersona1'};
        return adminInput;
    }
    
    /**
     * @description Helper method to create owner input
     * @return UserSetupInput Owner input data
     */
    private static TenantUserSetupHelper.UserSetupInput createOwnerInput() {
        TenantUserSetupHelper.UserSetupInput ownerInput = new TenantUserSetupHelper.UserSetupInput();
        ownerInput.externalId = 'TestOwner123';
        ownerInput.firstName = null; // Owner doesn't have first name
        ownerInput.lastName = null; // Will be generated in prepareUserRecord
        ownerInput.email = 'test.owner@example.com';
        ownerInput.profileName = 'System Administrator';
        ownerInput.timezoneSidKey = 'Australia/Sydney';
        ownerInput.localeSidKey = 'en_AU';
        ownerInput.emailEncodingKey = 'UTF-8';
        ownerInput.languageLocaleKey = 'en_US';
        ownerInput.isActive = true;
        ownerInput.personaApiNames = null; // Owner doesn't have personas
        return ownerInput;
    }
}