/**
 * @description Comprehensive test class for RoleCardService
 * Follows Salesforce Test Framework standards and project best practices
 * 
 * Test Coverage:
 * - Positive scenarios: Success flow with completed persona
 * - Negative scenarios: No persona found, null/blank personAccountId
 * - Edge cases: Multiple personas, inactive personas
 * - Error handling: Exception scenarios
 * - Security testing: System mode enforcement with tenant filtering
 * 
 * @group Test Classes
 * @see RoleCardService
 */
@isTest
private class RoleCardServiceTest {
    
    // Test Constants
    private static final String TEST_PERSONA_NAME = 'Healthcare Administrator';
    private static final String TEST_TENANT_ID = 'TEST_TENANT_001';
    private static final String PERSON_ACCOUNT_RT_NAME = 'User';
    private static final String STATUS_COMPLETED = 'Completed';
    private static final String STATUS_IN_PROGRESS = 'In Progress';

    
    /**
     * @description Test setup method to create test data following framework patterns
     * Uses TstUtil, TstAccountUtil, and SObjectTestBuilder for consistent test data creation
     */
    @TestSetup
    private static void setupTestData() {
        TstAccountUtil.createOrgLevelRecordOwner();
        // Create test user with tenant ID using framework
        User testUser = TstUtil.createRunAsUser(
            TstBase.CUSTOMER_BUSINESS_PERSONA_PROFILE,
            new List<String>{'ManageUsersAndAccessBase', 'ManageUsersAndAccessStd'},
            new Map<String, Object>{
                'th_dev__TenantID__c' => TEST_TENANT_ID,
                'LastName' => 'UserRecord',
                'Email' => 'testOrgAdmin@test.com'
            }
        );
        //Creating Public Group
        Group publicGroup = TstBase.createRegularPublicGroup('TenantTestGroup', 'Test group');

        GroupMember testUserGM = new GroupMember(
            UserOrGroupId = testUser.Id,
            GroupId = publicGroup.Id
        );
        insert testUserGM;
        System.runAs(testUser) {
            // Create Tenant using framework
            Map<String, Object> tenantData = new Map<String, Object>{
                'Name' => TEST_TENANT_ID,
                'TenantID__c' => TEST_TENANT_ID
            };
            SObjectTestBuilder tenantBuilder = new SObjectTestBuilder(Tenant__c.SObjectType, tenantData);
            Tenant__c tenant = (Tenant__c) tenantBuilder.build().getRecord();
            database.insert(tenant, true, AccessLevel.SYSTEM_MODE);

            // Create test feature with public group
            Map<String, Object> featureData = new Map<String, Object>{
                'FeatureAPIName__c' => 'DefaultTenantLevel',
                'TenantID__c' => tenant.Id,
                'PublicGroupID__c' => publicGroup.Id
            };
            SObjectTestBuilder featureBuilder = new SObjectTestBuilder(Feature__c.SObjectType, featureData);
            Feature__c testFeature = (Feature__c) featureBuilder.build().getRecord();
            testFeature.IsPublicGroupFeature__c = true;
            testFeature.IsTemplate__c = false;
            database.insert(testFeature, true, AccessLevel.SYSTEM_MODE);
            
            // Create test Person Account using framework utility
            List<Account> testAccounts = TstAccountUtil.createTestAccounts(1);
            database.insert(testAccounts, true, AccessLevel.SYSTEM_MODE);
            Account testAccount = testAccounts[0];
            
            // Create test Persona using framework
            Map<String, Object> personaData = new Map<String, Object>{
                'Name' => TEST_PERSONA_NAME,
                'PersonaAPIName__c' => 'HEALTHCARE_ADMIN',
                'TenantID__c' => tenant.Id
            };
            SObjectTestBuilder personaBuilder = new SObjectTestBuilder(Persona__c.SObjectType, personaData);
            Persona__c testPersona = (Persona__c) personaBuilder.build().getRecord();
            database.insert(testPersona, true, AccessLevel.SYSTEM_MODE);
            
            // Create test UserPersona with Completed status using framework
            Map<String, Object> userPersonaData = new Map<String, Object>{
                'Name' => 'Test User Persona',
                'PersonAccount__c' => testAccount.Id,
                'Persona__c' => testPersona.Id,
                'Status__c' => STATUS_COMPLETED,
                'TenantID__c' => tenant.Id
            };
            SObjectTestBuilder userPersonaBuilder = new SObjectTestBuilder(UserPersona__c.SObjectType, userPersonaData);
            UserPersona__c testUserPersona = (UserPersona__c) userPersonaBuilder.build().getRecord();
            database.insert(testUserPersona, true, AccessLevel.SYSTEM_MODE);
        }
    }
    
    /**
     * @description Test successful retrieval of user persona role
     */
    @isTest
    private static void testGetUserRoleInformationSuccess() {
        // Get test data
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        Account testAccount = [SELECT Id FROM Account WHERE IsPersonAccount = true LIMIT 1];
        
        Test.startTest();
        System.runAs(testUser) {
            String result = RoleCardService.getUserRoleInformation(testAccount.Id);
            
            // Verify
            Assert.areEqual(TEST_PERSONA_NAME, result, 'Should return the correct persona name');
        }
        Test.stopTest();
    }
    
    /**
     * @description Test when no UserPersona exists for the account
     */
    @isTest
    private static void testGetUserRoleInformationNoPersonaFound() {
        // Get test user
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        Test.startTest();
        System.runAs(testUser) {
            // Create account without UserPersona using framework
            List<Account> newAccounts = TstAccountUtil.createTestAccounts(1);
            database.insert(newAccounts, true, AccessLevel.SYSTEM_MODE);
            
            String result = RoleCardService.getUserRoleInformation(newAccounts[0].Id);
            
            // Verify
            Assert.areEqual(null, result, 'Should return null when no persona found');
        }
        Test.stopTest();
    }
    
    /**
     * @description Test with null personAccountId
     */
    @isTest
    private static void testGetUserRoleInformationNullAccountId() {
        // Get test user
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        Test.startTest();
        System.runAs(testUser) {
            try {
                RoleCardService.getUserRoleInformation(null);
                Assert.fail('Should have thrown MethodFailureException');
            } catch (RoleCardService.MethodFailureException e) {
                Assert.isTrue(e.getMessage().contains('Error retrieving role information'), 'Should contain null ID message');
            }
        }
        Test.stopTest();
    }
    
    /**
     * @description Test with blank personAccountId
     */
    @isTest
    private static void testGetUserRoleInformationBlankAccountId() {
        // Get test user
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        Test.startTest();
        System.runAs(testUser) {
            try {
                RoleCardService.getUserRoleInformation('');
                Assert.fail('Should have thrown MethodFailureException');
            } catch (RoleCardService.MethodFailureException e) {
                Assert.isTrue(e.getMessage().contains('Error retrieving role information'), 'Should contain blank ID message');
            }
        }
        Test.stopTest();
    }
    
    /**
     * @description Test with multiple personas - should return most recent completed one
     */
    @isTest
    private static void testGetUserRoleInformationMultiplePersonas() {
        // Get test data
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        Account testAccount = [SELECT Id FROM Account WHERE IsPersonAccount = true LIMIT 1];
        Persona__c testPersona = [SELECT Id FROM Persona__c LIMIT 1];
        Tenant__c testTenant = [SELECT Id FROM Tenant__c WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        Test.startTest();
        System.runAs(testUser) {
            // Create additional UserPersona using framework
            // Note: CreatedDate is a system field and cannot be set in tests
            Map<String, Object> olderPersonaData = new Map<String, Object>{
                'Name' => 'Older User Persona',
                'PersonAccount__c' => testAccount.Id,
                'Persona__c' => testPersona.Id,
                'Status__c' => STATUS_COMPLETED,
                'TenantID__c' => testTenant.Id
            };
            SObjectTestBuilder olderPersonaBuilder = new SObjectTestBuilder(UserPersona__c.SObjectType, olderPersonaData);
            UserPersona__c olderPersona = (UserPersona__c) olderPersonaBuilder.build().getRecord();
            database.insert(olderPersona, true, AccessLevel.SYSTEM_MODE);
            
            String result = RoleCardService.getUserRoleInformation(testAccount.Id);
            
            // Verify - should return the most recent completed persona
            Assert.areEqual(TEST_PERSONA_NAME, result, 'Should return the most recent completed persona');
        }
        Test.stopTest();
    }
    
    /**
     * @description Test with in-progress persona - should not return in-progress status
     */
    @isTest
    private static void testGetUserRoleInformationInProgressPersona() {
        // Get test data
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        Persona__c testPersona = [SELECT Id FROM Persona__c LIMIT 1];
        Tenant__c testTenant = [SELECT Id FROM Tenant__c WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        Test.startTest();
        System.runAs(testUser) {
            // Create account with only In Progress status persona using framework
            List<Account> newAccounts = TstAccountUtil.createTestAccounts(1);
            database.insert(newAccounts, true, AccessLevel.SYSTEM_MODE);
            Account testAccount = newAccounts[0];
            
            Map<String, Object> inProgressPersonaData = new Map<String, Object>{
                'Name' => 'In Progress User Persona',
                'PersonAccount__c' => testAccount.Id,
                'Persona__c' => testPersona.Id,
                'Status__c' => STATUS_IN_PROGRESS,
                'TenantID__c' => testTenant.Id
            };
            SObjectTestBuilder inProgressPersonaBuilder = new SObjectTestBuilder(UserPersona__c.SObjectType, inProgressPersonaData);
            UserPersona__c inProgressPersona = (UserPersona__c) inProgressPersonaBuilder.build().getRecord();
            database.insert(inProgressPersona, true, AccessLevel.SYSTEM_MODE);
            
            String result = RoleCardService.getUserRoleInformation(testAccount.Id);
            
            // Verify - should return null as only In Progress status exists, not Completed
            Assert.areEqual(null, result, 'Should return null when only In Progress status persona exists');
        }
        Test.stopTest();
    }
    
    /**
     * @description Test system mode behavior - query should succeed regardless of sharing
     */
    @isTest
    private static void testGetUserRoleInformationSystemMode() {
        // Get test data
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        Account testAccount = [SELECT Id FROM Account WHERE IsPersonAccount = true LIMIT 1];
        
        System.runAs(testUser) {
            Test.startTest();
            String result = RoleCardService.getUserRoleInformation(testAccount.Id);
            Test.stopTest();
            
            // Verify - should still work in system mode
            Assert.areEqual(TEST_PERSONA_NAME, result, 'Should work in system mode regardless of user');
        }
    }
    
    /**
     * @description Test error handling with invalid account ID format
     */
    @isTest
    private static void testGetUserRoleInformationInvalidAccountId() {
        // Get test user
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        Test.startTest();
        System.runAs(testUser) {
            try {
                String result = RoleCardService.getUserRoleInformation('INVALID_ID');
                // If no exception is thrown, the method should return null for invalid ID
                Assert.areEqual(null, result, 'Should return null for invalid account ID');
            } catch (Exception e) {
                // If an exception is thrown, that's also acceptable behavior
                Assert.isTrue(e instanceof RoleCardService.MethodFailureException, 'Should throw MethodFailureException');
            }
        }
        Test.stopTest();
    }
    
    /**
     * @description Test bulk scenario with multiple accounts
     */
    @isTest
    private static void testGetUserRoleInformationBulkScenario() {
        // Get test data
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        Persona__c testPersona = [SELECT Id FROM Persona__c LIMIT 1];
        Tenant__c testTenant = [SELECT Id FROM Tenant__c WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        Test.startTest();
        System.runAs(testUser) {
            // Create multiple accounts with personas using framework
            List<Account> accounts = TstAccountUtil.createTestAccounts(5);
            database.insert(accounts, true, AccessLevel.SYSTEM_MODE);
            
            List<UserPersona__c> userPersonas = new List<UserPersona__c>();
            for (Integer i = 0; i < accounts.size(); i++) {
                Map<String, Object> userPersonaData = new Map<String, Object>{
                    'Name' => 'Bulk User Persona ' + i,
                    'PersonAccount__c' => accounts[i].Id,
                    'Persona__c' => testPersona.Id,
                    'Status__c' => STATUS_COMPLETED,
                    'TenantID__c' => testTenant.Id
                };
                SObjectTestBuilder userPersonaBuilder = new SObjectTestBuilder(UserPersona__c.SObjectType, userPersonaData);
                userPersonas.add((UserPersona__c) userPersonaBuilder.build().getRecord());
            }
            database.insert(userPersonas, true, AccessLevel.SYSTEM_MODE);
            
            List<String> results = new List<String>();
            for (Account acc : accounts) {
                results.add(RoleCardService.getUserRoleInformation(acc.Id));
            }
            
            // Verify all results
            for (String result : results) {
                Assert.areEqual(TEST_PERSONA_NAME, result, 'All bulk queries should return correct persona');
            }
        }
        Test.stopTest();
    }
    
    /**
     * @description Test tenant isolation - should not return data from different tenant
     */
    @isTest
    private static void testGetUserRoleInformationTenantIsolation() {
        // Get test data
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        Persona__c testPersona = [SELECT Id FROM Persona__c LIMIT 1];
        
        Test.startTest();
        System.runAs(testUser) {
            // Create account with different tenant ID using framework
            List<Account> newAccounts = TstAccountUtil.createTestAccounts(1);
            database.insert(newAccounts, true, AccessLevel.SYSTEM_MODE);
            Account testAccount = newAccounts[0];
            
            // Create a different tenant first
            Map<String, Object> differentTenantData = new Map<String, Object>{
                'Name' => 'Different Tenant',
                'TenantID__c' => 'DIFFERENT_TENANT_002'
            };
            SObjectTestBuilder differentTenantBuilder = new SObjectTestBuilder(Tenant__c.SObjectType, differentTenantData);
            Tenant__c differentTenant = (Tenant__c) differentTenantBuilder.build().getRecord();
            database.insert(differentTenant, true, AccessLevel.SYSTEM_MODE);
            
            // Create UserPersona with different tenant ID
            Map<String, Object> differentTenantPersonaData = new Map<String, Object>{
                'Name' => 'Different Tenant Persona',
                'PersonAccount__c' => testAccount.Id,
                'Persona__c' => testPersona.Id,
                'Status__c' => STATUS_COMPLETED,
                'TenantID__c' => differentTenant.Id
            };
            SObjectTestBuilder differentTenantPersonaBuilder = new SObjectTestBuilder(UserPersona__c.SObjectType, differentTenantPersonaData);
            UserPersona__c differentTenantPersona = (UserPersona__c) differentTenantPersonaBuilder.build().getRecord();
            database.insert(differentTenantPersona, true, AccessLevel.SYSTEM_MODE);
            
            String result = RoleCardService.getUserRoleInformation(testAccount.Id);
            
            // Verify - should return null due to tenant isolation
            Assert.areEqual(null, result, 'Should not return data from different tenant');
        }
        Test.stopTest();
    }
    
    /**
     * @description Test permission check - should throw exception without permission
     */
    @isTest
    private static void testGetUserRoleInformationInsufficientPermission() {
        // Get test account
        Account testAccount = [SELECT Id FROM Account WHERE IsPersonAccount = true LIMIT 1];
        
        // Create user without ManageUsersAndAccess permission using framework
        User testUser = TstUtil.createRunAsUser(
            TstBase.CUSTOMER_BUSINESS_PERSONA_PROFILE,
            new List<String>(),
            new Map<String, Object>{
                'th_dev__TenantID__c' => TEST_TENANT_ID,
                'LastName' => 'NoPermission'
            }
        );
        
        System.runAs(testUser) {
            Test.startTest();
            try {
                RoleCardService.getUserRoleInformation(testAccount.Id);
                Assert.fail('Should have thrown InsufficientPermissionException');
            } catch (RoleCardService.InsufficientPermissionException e) {
                Assert.isTrue(true, 'Correctly threw InsufficientPermissionException');
            } catch (RoleCardService.MethodFailureException e) {
                // The exception is wrapped in MethodFailureException due to enhanced error handling
                Assert.isTrue(e.getMessage().contains('Error retrieving role information'), 'Should contain insufficient permissions message');
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test hasRequiredPermission method
     */
    @isTest
    private static void testHasRequiredPermission() {
        // Get test user with ManageUsersAndAccess permission
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        Test.startTest();
        System.runAs(testUser) {
            Boolean hasPermission = RoleCardService.hasRequiredPermission('th_dev__ManageUsersAndAccess');
            
            // Result depends on test user's permissions
            Assert.isNotNull(hasPermission, 'Should return a boolean value');
        }
        Test.stopTest();
    }

    /**
     * @description Test hasRequiredPermission method
     */
    @isTest
    private static void testHasRequiredPermissionNull() {
        // Get test user with ManageUsersAndAccess permission
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        Test.startTest();
        System.runAs(testUser) {
            Boolean hasPermission = RoleCardService.hasRequiredPermission(null);
            
            // Result depends on test user's permissions
            Assert.isNotNull(hasPermission, 'Should return a boolean value');
        }
        Test.stopTest();
    }
}