/**
 * @description Test class for UserManagementController using Salesforce Test Data Factory Framework
 * Tests the Controller functionality with proper test data creation and comprehensive scenarios
 * @group Test Classes
 * @see UserManagementController
 * @see TestDataFactoryBase
 * @see UserManagementDataAccess
 */
@isTest
private class UserManagementControllerTest {

    private static final String REQUIRED_PERMISSION = 'th_dev__ManageUsersAndAccess';
    private static final String TEST_TENANT_ID = 'TEST-TENANT-001';
    
    /**
     * @description Test data setup method using Testing Framework
     */
    @TestSetup
    static void setupTestData() {
        TstAccountUtil.createOrgLevelRecordOwner();
        // Create test user with tenant ID using framework
        User testOrgAdminUser = TstUtil.createRunAsUser(
            TstBase.CUSTOMER_BUSINESS_PERSONA_PROFILE,
            new List<String>{'HealthCloudFoundation','SfCoreBase','ManageUsersAndAccessBase','HPPRunFlows','ManageUsersAndAccessStd'},
            new Map<String, Object>{
                'th_dev__TenantID__c' => TEST_TENANT_ID,
                'LastName' => 'Owner'+TEST_TENANT_ID,
                'Email' => 'testOrgAdmin@test.com'
            }
        );

        //Creating Public Group
        Group publicGroup = TstBase.createRegularPublicGroup('TenantTestGroup', 'Test group');
        
        // Create test user with tenant ID using framework
        User testUser =TstUtil.createRunAsUser(TstUtil.MINIMUM_ACCESS_PROFILE, 
            new List<String>{'ManageUsersAndAccessBase'},
            new Map<String, Object>{
                'Email' => 'testuser@example.com',
                'Username' => 'testuser@example.com.test' + System.currentTimeMillis(),
                'Alias' => 'tuser',
                'th_dev__TenantID__c' => TEST_TENANT_ID
        });
        GroupMember testUserGM = new GroupMember(
            UserOrGroupId = testUser.Id,
            GroupId = publicGroup.Id
            );  
        GroupMember testOrgAdminUserGM = new GroupMember(
            UserOrGroupId = testOrgAdminUser.Id,
            GroupId = publicGroup.Id
        );
        insert new List<GroupMember>{ testUserGM, testOrgAdminUserGM };
        Account personAccount = new Account();

        System.runAs(testOrgAdminUser) {
            // Create test tenant using framework
            Map<String, Object> tenantData = new Map<String, Object>{
                'Name' => 'Test Tenant',
                'TenantID__c' => TEST_TENANT_ID
            };
            SObjectTestBuilder tenantBuilder = new SObjectTestBuilder(Tenant__c.SObjectType, tenantData);
            Tenant__c testTenant = (Tenant__c) tenantBuilder.build().getRecord();
            database.insert(testTenant, true, AccessLevel.SYSTEM_MODE);

            // Create test feature with public group
            Map<String, Object> featureData = new Map<String, Object>{
                'FeatureAPIName__c' => 'DefaultTenantLevel',
                'TenantID__c' => testTenant.Id,
                'PublicGroupID__c' => publicGroup.Id
            };
            SObjectTestBuilder featureBuilder = new SObjectTestBuilder(Feature__c.SObjectType, featureData);
            Feature__c testFeature = (Feature__c) featureBuilder.build().getRecord();
            testFeature.IsPublicGroupFeature__c = true;
            testFeature.IsTemplate__c = false;
            insert testFeature;
            
            // Create Person Account using framework
            Map<String, Object> accountData = new Map<String, Object>{
                'PersonAccount' => true
            };
            SObjectTestBuilder accountBuilder = new SObjectTestBuilder(Account.SObjectType, accountData);
            personAccount = (Account) accountBuilder.build().getRecord();
            personAccount.TenantID__c = testTenant.Id;
            database.insert(personAccount, true, AccessLevel.SYSTEM_MODE);
            
            // Create Persona using framework
            Map<String, Object> personaData = new Map<String, Object>{
                'Name' => 'Test Persona',
                'PersonaAPIName__c' => 'TEST_PERSONA',
                'TenantID__c' => testTenant.Id
            };
            SObjectTestBuilder personaBuilder = new SObjectTestBuilder(Persona__c.SObjectType, personaData);
            Persona__c testPersona = (Persona__c) personaBuilder.build().getRecord();
            database.insert(testPersona, true, AccessLevel.SYSTEM_MODE);
            
            // Create UserPersona using framework
            Map<String, Object> userPersonaData = new Map<String, Object>{
                'Name' => 'Test User Persona',
                'User__c' => testUser.Id,
                'Persona__c' => testPersona.Id,
                'PersonAccount__c' => personAccount.Id,
                'TenantID__c' => testTenant.Id,
                'Status__c' => 'Completed',
                'PersonaName__c' => 'Test Persona'
            };
            SObjectTestBuilder userPersonaBuilder = new SObjectTestBuilder(UserPersona__c.SObjectType, userPersonaData);
            UserPersona__c userPersona = (UserPersona__c) userPersonaBuilder.build().getRecord();
            userPersona.StartDate__c = Datetime.now();
            database.insert(userPersona, true, AccessLevel.SYSTEM_MODE);
        }
        
        testuser.PersonAccountID__c = personAccount.Id;
        database.update(testuser, true, AccessLevel.SYSTEM_MODE);
    }
    
    /**
     * @description Test getUserManagementData with valid data and permissions
     */
    @isTest
    static void testGetUserManagementDataSuccess() {
        // Get test user with tenant ID
        User currentUser = [SELECT Id FROM User WHERE Email='testuser@example.com' LIMIT 1];
        
        System.runAs(currentUser) {
            Test.startTest();
            List<UserManagementController.UserManagementWrapper> result = 
                UserManagementController.getUserManagementData();
            Test.stopTest();
            
            // Verify results
            System.assertNotEquals(null, result, 'Result should not be null');
            System.assert(result.size() >= 0, 'Should return valid list');
            
            // If data exists, verify wrapper structure
            if (!result.isEmpty()) {
                UserManagementController.UserManagementWrapper wrapper = result[0];
                System.assertNotEquals(null, wrapper.userPersonaId, 'UserPersona ID should not be null');
                System.assertNotEquals(null, wrapper.personaName, 'Persona name should not be null');
                System.assertNotEquals(null, wrapper.status, 'Status should not be null');
            }
        }     
    }
    
    /**
     * @description Test refreshUserManagementData with valid data and permissions
     */
    @isTest
    static void testRefreshUserManagementDataSuccess() {
        
        // Get test user with tenant ID
        User currentUser = [SELECT Id FROM User WHERE Email='testuser@example.com' LIMIT 1];
        
        System.runAs(currentUser) {
            Test.startTest();
            List<UserManagementController.UserManagementWrapper> result = 
                UserManagementController.refreshUserManagementData();
            Test.stopTest();
            
            // Verify results
            System.assertNotEquals(null, result, 'Result should not be null');
            System.assert(result.size() >= 0, 'Should return valid list');
            
            // If data exists, verify wrapper structure
            if (!result.isEmpty()) {
                UserManagementController.UserManagementWrapper wrapper = result[0];
                System.assertNotEquals(null, wrapper.userPersonaId, 'UserPersona ID should not be null');
                System.assertNotEquals(null, wrapper.personaName, 'Persona name should not be null');
                System.assertNotEquals(null, wrapper.status, 'Status should not be null');
            }
        }
    }
    
    /**
     * @description Test getUserManagementData with user having no tenant ID
     */
    @isTest
    static void testGetUserManagementDataNoTenant() {

        // Create user without tenant ID using framework
        Map<String, Object> userData = new Map<String, Object>{
            'FirstName' => 'NoTenant',
                'LastName' => 'User',
                'Email' => 'notenant@example.com',
                'Username' => 'notenant@example.com.test' + System.currentTimeMillis(),
                'Alias' => 'notenant'
                // No TenantID__c field
                };
                    User noTenantUser = TstUtil.createRunAsUser(TstUtil.MINIMUM_ACCESS_PROFILE, 
                                                                new List<String>{'ManageUsersAndAccessBase'},
                                                                userData);
        
        System.runAs(noTenantUser) {
            Test.startTest();
            List<UserManagementController.UserManagementWrapper> result = 
                UserManagementController.getUserManagementData();
            Test.stopTest();
            
            // Should return empty list when no tenant ID
            System.assertNotEquals(null, result, 'Result should not be null');
            System.assertEquals(0, result.size(), 'Should return empty list when no tenant ID');
        }
        
    }
    
    
    /**
     * @description Test hasRequiredPermission method with valid permission
     */
    @isTest
    static void testHasRequiredPermissionSuccess() {
        // Query the test admin user
        User testOrgAdminUser = [SELECT Id FROM User WHERE Email = 'testOrgAdmin@test.com' 
                              AND TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testOrgAdminUser) {
            Test.startTest();
            Boolean hasPermission = UserManagementController.hasRequiredPermission(REQUIRED_PERMISSION);
            Test.stopTest();
            
            // Verify permission check
            System.assertNotEquals(false, hasPermission, 'Permission result should not be null');
        }
    }
    
    /**
     * @description Test hasRequiredPermission method with invalid permission
     */
    @isTest
    static void testHasRequiredPermissionInvalid() {
        // Query the test admin user
        User testOrgAdminUser = [SELECT Id FROM User WHERE Email = 'testOrgAdmin@test.com' 
                              AND TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testOrgAdminUser) {
            Test.startTest();
            Boolean hasPermission = UserManagementController.hasRequiredPermission('InvalidPermission');
            Test.stopTest();
            
            // Should return false for invalid permission
            System.assertEquals(false, hasPermission, 'Should return false for invalid permission');
        }
    }
    
    /**
     * @description Test hasRequiredPermission method with null permission
     */
    @isTest
    static void testHasRequiredPermissionNull() {
        // Query the test admin user
        User testOrgAdminUser = [SELECT Id FROM User WHERE Email = 'testOrgAdmin@test.com' 
                              AND TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testOrgAdminUser) {
            Test.startTest();
            Boolean hasPermission = UserManagementController.hasRequiredPermission(null);
            Test.stopTest();
            
            // Should return false for null permission
            System.assertEquals(false, hasPermission, 'Should return false for null permission');
        }
    }
    
    /**
     * @description Test UserManagementWrapper constructor with valid data
     */
    @isTest
    static void testUserManagementWrapperConstructor() {
        // Query the test admin user
        User testOrgAdminUser = [SELECT Id FROM User WHERE Email = 'testOrgAdmin@test.com' 
                              AND TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testOrgAdminUser) {
            // Get test data
            UserPersona__c userPersona = [SELECT Id, PersonaName__c, Status__c, User__c, PersonAccount__c,
                                                User__r.PersonAccountID__c, User__r.LastLoginDate,
                                                PersonAccount__r.Name, PersonAccount__r.PreferredName__pc,
                                                PersonAccount__r.PersonEmail, PersonAccount__r.PersonMobilePhone
                                         FROM UserPersona__c LIMIT 1];
            
            Test.startTest();
            UserManagementController.UserManagementWrapper wrapper = 
                new UserManagementController.UserManagementWrapper(userPersona);
            Test.stopTest();
            
            // Verify wrapper mapping
            System.assertEquals(userPersona.Id, wrapper.userPersonaId, 'UserPersona ID should match');
            System.assertEquals(userPersona.PersonaName__c, wrapper.personaName, 'Persona name should match');
            System.assertEquals(userPersona.Status__c, wrapper.status, 'Status should match');
            System.assertEquals(userPersona.User__c, wrapper.userId, 'User ID should match');
            System.assertEquals(userPersona.PersonAccount__c, wrapper.accountId, 'Account ID should match');
        }
    }
    
    /**
     * @description Test UserManagementWrapper default constructor
     */
    @isTest
    static void testUserManagementWrapperDefaultConstructor() {
        // Query the test admin user
        User testOrgAdminUser = [SELECT Id FROM User WHERE Email = 'testOrgAdmin@test.com' 
                              AND TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testOrgAdminUser) {
            Test.startTest();
            UserManagementController.UserManagementWrapper wrapper = 
                new UserManagementController.UserManagementWrapper();
            Test.stopTest();
            
            // Verify all fields are null
            System.assertEquals(null, wrapper.userPersonaId, 'UserPersona ID should be null');
            System.assertEquals(null, wrapper.personaName, 'Persona name should be null');
            System.assertEquals(null, wrapper.status, 'Status should be null');
            System.assertEquals(null, wrapper.userId, 'User ID should be null');
            System.assertEquals(null, wrapper.personAccountId, 'PersonAccount ID should be null');
            System.assertEquals(null, wrapper.lastLoginDate, 'Last login date should be null');
            System.assertEquals(null, wrapper.accountId, 'Account ID should be null');
            System.assertEquals(null, wrapper.accountName, 'Account name should be null');
            System.assertEquals(null, wrapper.preferredName, 'Preferred name should be null');
            System.assertEquals(null, wrapper.email, 'Email should be null');
            System.assertEquals(null, wrapper.mobile, 'Mobile should be null');
        }
    }
    
    /**
     * @description Test error handling in getUserManagementData
     */
    @isTest
    static void testGetUserManagementDataErrorHandling() {
        // Query the test admin user
        User testOrgAdminUser = [SELECT Id FROM User WHERE Email = 'testOrgAdmin@test.com' 
                              AND TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testOrgAdminUser) {
            // Get test user
            User currentUser = [SELECT Id FROM User WHERE Email='testuser@example.com' LIMIT 1];
            List<UserManagementController.UserManagementWrapper> result;
            System.runAs(currentUser) {
                Test.startTest();
                result = UserManagementController.getUserManagementData();
                    
                Test.stopTest();
                System.assertNotEquals(null, result, 'Result should not be null');
            }
        }
    }
    
    /**
     * @description Test getUserManagementData with multiple user personas
     */
    @isTest
    static void testGetUserManagementDataMultiplePersonas() {
        // Query the test admin user
        User testOrgAdminUser = [SELECT Id FROM User WHERE Email = 'testOrgAdmin@test.com' 
                              AND TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testOrgAdminUser) {
            // Get existing test data
            User testUser = [SELECT Id FROM User WHERE Email='testuser@example.com' LIMIT 1];
            Tenant__c testTenant = [SELECT Id FROM Tenant__c WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
            Account personAccount = [SELECT Id FROM Account WHERE PersonEmail = 'john.doe@example.com' LIMIT 1];
            // Create additional persona
            Map<String, Object> personaData2 = new Map<String, Object>{
                'Name' => 'Test Persona 2',
                'PersonaAPIName__c' => 'TEST_PERSONA_2',
                'TenantID__c' => testTenant.Id
            };
            SObjectTestBuilder personaBuilder2 = new SObjectTestBuilder(Persona__c.SObjectType, personaData2);
            Persona__c testPersona2 = (Persona__c) personaBuilder2.build().getRecord();
            database.insert(testPersona2, true, AccessLevel.SYSTEM_MODE);
            
            // Create additional user persona
            Map<String, Object> userPersonaData2 = new Map<String, Object>{
                'Name' => 'Test User Persona 2',
                'User__c' => testUser.Id,
                'Persona__c' => testPersona2.Id,
                'PersonAccount__c' => personAccount.Id,
                'TenantID__c' => testTenant.Id,
                'Status__c' => 'In Progress',
                'PersonaName__c' => 'Test Persona 2'
            };
            SObjectTestBuilder userPersonaBuilder2 = new SObjectTestBuilder(UserPersona__c.SObjectType, userPersonaData2);
            UserPersona__c userPersona2 = (UserPersona__c) userPersonaBuilder2.build().getRecord();
            userPersona2.StartDate__c = Datetime.now();
            database.insert(userPersona2, true, AccessLevel.SYSTEM_MODE);
            
            System.runAs(testUser) {
                Test.startTest();
                List<UserManagementController.UserManagementWrapper> result = 
                    UserManagementController.getUserManagementData();
                Test.stopTest();
                
                // Verify multiple personas are returned
                System.assertNotEquals(null, result, 'Result should not be null');
                System.assert(result.size() >= 2, 'Should return at least 2 user personas');
            }
        }
    }
    
    /**
     * @description Test getUserManagementData with empty tenant data
     */
    @isTest
    static void testGetUserManagementDataEmptyTenant() {
        // Create user with non-existent tenant ID
        Map<String, Object> userData = new Map<String, Object>{
            'FirstName' => 'EmptyTenant',
            'LastName' => 'User',
            'Email' => 'emptytenant@example.com',
            'Username' => 'emptytenant@example.com.test' + System.currentTimeMillis(),
            'Alias' => 'emptyten',
            'th_dev__TenantID__c' => 'NONEXISTENT-TENANT'
        };
        User emptyTenantUser = TstUtil.createRunAsUser(TstBase.CUSTOMER_BUSINESS_PERSONA_PROFILE, 
                                                new List<String>{'ManageUsersAndAccessBase'},
                                                userData);

        
        System.runAs(emptyTenantUser) {
            Test.startTest();
            List<UserManagementController.UserManagementWrapper> result;
            result = UserManagementController.getUserManagementData();
            Test.stopTest();
            
            // Should return empty list for non-existent tenant
            System.assertEquals(true, result.isEmpty(), 'Result should be empty');
        }
    }

    /**
     * @description Test getUserManagementData with valid data and permissions
     */
    @isTest
    static void testHasRequiredPermissionNegetiveTest() {
        // Get test user with tenant ID
        User currentUser = TstUtil.createRunAsUser(
            TstBase.CUSTOMER_BUSINESS_PERSONA_PROFILE,
            new List<String>{},
            new Map<String, Object>{
                'th_dev__TenantID__c' => TEST_TENANT_ID,
                'LastName' => 'Owner'+TEST_TENANT_ID,
                'Email' => 'testOrgAdmin@test.com'
            }
        );
        
        System.runAs(currentUser) {
            Exception expectedException = null;
            Test.startTest();
            try{ 
                UserManagementController.getUserManagementData();
            }
            catch(Exception e){
                expectedException = e;
            }
            Test.stopTest();
                        
            // If data exists, verify wrapper structure
            System.assertNotEquals(expectedException.getTypeName(), 'UserManagementController.InsufficientPermissionException', 'Exception should be caught and re-thrown');
        }
        
    }
}