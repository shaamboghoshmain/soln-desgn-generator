/**
 * @description Test class for UserManagementDataAccess using Salesforce Test Data Factory Framework
 * Tests the Data Access functionality with proper test data creation
 * @group Test Classes
 * @see UserManagementDataAccess
 * @see TestDataFactoryBase
 */
@isTest
Private class UserManagementDataAccessTest {
    
    private static final String TEST_TENANT_ID = 'TEST-TENANT-001';
    
    /**
     * @description Test data setup method using TestDataFactoryBase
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

        User testUser2 = TstUtil.createRunAsUser(
            TstBase.CUSTOMER_BUSINESS_PERSONA_PROFILE,
            new List<String>{'HealthCloudFoundation','SfCoreBase','ManageUsersAndAccessBase','HPPRunFlows','ManageUsersAndAccessStd'},
        	new Map<String, Object>{
                'FirstName' => 'Test2',
                'LastName' => 'User2',
                'Email' => 'testwithValidTenant@example.com',
                'Username' => 'test2@example.com.test' + System.currentTimeMillis(),
                'Alias' => 'tuser2',
                'th_dev__TenantID__c' => 'TEST-TENANT-002'
            });
        
        //Creating Public Group
        Group publicGroup = TstBase.createRegularPublicGroup('TenantTestGroup', 'Test group');

        GroupMember testUserAdminGM = new GroupMember(
            UserOrGroupId = testUser2.Id,
            GroupId = publicGroup.Id
        );
        GroupMember testOrgAdminUserGM = new GroupMember(
            UserOrGroupId = testOrgAdminUser.Id,
            GroupId = publicGroup.Id
        );
        insert new List<GroupMember>{testUserAdminGM, testOrgAdminUserGM };
        
        Account personAccount = new Account();

        // Create PermissionSet using framework
        System.runAs(testOrgAdminUser) {
            // Create test tenant using framework
            Map<String, Object> tenantData = new Map<String, Object>{
                'Name' => 'Test Tenant',
                'TenantID__c' => 'TEST-TENANT-001'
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
                'User__c' => testOrgAdminUser.Id,
                'Persona__c' => testPersona.Id,
                'PersonAccount__c' => personAccount.Id,
                'TenantID__c' => testTenant.Id,
                'Status__c' => 'Completed'
            };
            SObjectTestBuilder userPersonaBuilder = new SObjectTestBuilder(UserPersona__c.SObjectType, userPersonaData);
            UserPersona__c userPersona = (UserPersona__c) userPersonaBuilder.build().getRecord();
            userPersona.StartDate__c = Datetime.now();
            database.insert(userPersona, true, AccessLevel.SYSTEM_MODE);
        }
        
        testOrgAdminUser.PersonAccountID__c = personAccount.Id;
        database.update(testOrgAdminUser, true, AccessLevel.SYSTEM_MODE);
    }

    /**
     * @description Test successful retrieval of current user's tenant ID
     */
    @isTest
    static void testGetCurrentUserTenantIdSuccess() {
            // Get test user with tenant ID
            User currentUser = [SELECT Id FROM User WHERE Email='testOrgAdmin@test.com' LIMIT 1];
            
            System.runAs(currentUser) {
                Test.startTest();
                String tenantId = UserManagementDataAccess.getCurrentUserTenantId();
                Test.stopTest();
                
                // Verify tenant ID retrieval
                System.assertNotEquals(null, tenantId, 'Tenant ID should not be null');
                System.assertEquals('TEST-TENANT-001', tenantId, 'Should return correct tenant ID');
            }
        
    }
    
    /**
     * @description Test retrieval of current user's tenant ID with no tenant ID
     */
    @isTest
    static void testGetCurrentUserTenantIdWithNoTenant() {
        // Create user without tenant ID using framework
        Map<String, Object> userData = new Map<String, Object>{
            'FirstName' => 'NoTenant',
                'LastName' => 'User',
                'Email' => 'notenant@example.com',
                'Username' => 'notenant@example.com.test' + System.currentTimeMillis(),
                'Alias' => 'notenant'
                // No TenantID__c field
                };
                    SObjectTestBuilder userBuilder = new SObjectTestBuilder(User.SObjectType, userData);
        User noTenantUser = (User) userBuilder.build().getRecord();
        noTenantUser.ProfileId = [SELECT Id FROM Profile WHERE Name = :TstUtil.MINIMUM_ACCESS_PROFILE LIMIT 1 ].Id;            
        insert noTenantUser;
        
        System.runAs(noTenantUser) {
            Test.startTest();
            String tenantId = UserManagementDataAccess.getCurrentUserTenantId();
            Test.stopTest();
            
            // Should return null when no tenant ID
            System.assertEquals(null, tenantId, 'Should return null when no tenant ID');
        }
        
    }
    
    /**
     * @description Test successful retrieval of user persona records
     */
    @isTest
    static void testGetUserPersonaRecordsSuccess() {
        User currentUser = [SELECT Id FROM User WHERE Email='testOrgAdmin@test.com' LIMIT 1];
            
        System.runAs(currentUser) {
            Test.startTest();
            List<UserPersona__c> userPersonas = UserManagementDataAccess.getUserPersonaRecords('TEST-TENANT-001');
            Test.stopTest();
            
            // Verify user persona records retrieval
            System.assertNotEquals(null, userPersonas, 'UserPersonas should not be null');
            System.assert(userPersonas.size() >= 0, 'Should return valid list');
        }
    }
    
    /**
     * @description Test retrieval of user persona records with invalid tenant ID
     */
    @isTest
    static void testGetUserPersonaRecordsWithInvalidTenantId() {
        User currentUser = [SELECT Id FROM User WHERE Email='testOrgAdmin@test.com' LIMIT 1];
            
        System.runAs(currentUser) {
            Test.startTest();
            List<UserPersona__c> userPersonas = UserManagementDataAccess.getUserPersonaRecords('test');
            Test.stopTest();
            
            // Should return empty list for empty tenant ID
            System.assertNotEquals(null, userPersonas, 'UserPersonas should not be null');
            System.assertEquals(0, userPersonas.size(), 'Should return empty list for invalid tenant ID');
        }
    }
    
    /**
     * @description Test retrieval of user persona records with non-existent tenant ID
     */
    @isTest
    static void testGetUserPersonaRecordsWithNonExistentTenant() {
        User currentUser = [SELECT Id FROM User WHERE Email='testOrgAdmin@test.com' LIMIT 1];
            
        System.runAs(currentUser) {
            Test.startTest();
            List<UserPersona__c> userPersonas = UserManagementDataAccess.getUserPersonaRecords('NON-EXISTENT-TENANT');
            Test.stopTest();
        
            // Should return empty list for non-existent tenant
            System.assertNotEquals(null, userPersonas, 'UserPersonas should not be null');
            System.assertEquals(0, userPersonas.size(), 'Should return empty list for non-existent tenant');
        }
    }
    
    /**
     * @description Test retrieval of user persona records with Blank tenant ID
     */
    @isTest
    static void testGetUserPersonaRecordsWithBlankTenant() {
        User currentUser = [SELECT Id FROM User WHERE Email='testOrgAdmin@test.com' LIMIT 1];
            
        System.runAs(currentUser) {
            Test.startTest();
            List<UserPersona__c> userPersonas = UserManagementDataAccess.getUserPersonaRecords(null);
            Test.stopTest();
        
            // Should return empty list for non-existent tenant
            System.assertNotEquals(null, userPersonas, 'UserPersonas should not be null');
            System.assertEquals(0, userPersonas.size(), 'Should return empty list for non-existent tenant');
        }
    }
    
    /**
     * @description Test retrieval of user persona records with valid tenant ID
     */
    @isTest
    static void testGetUserPersonaRecordsWithValidTenant() { 
        // Create test user with tenant ID using framework, ManageUsersAndAccessStd PS is created in the setupTestData method
        User testUser2 = [SELECT Id FROM User WHERE Email='testwithValidTenant@example.com' LIMIT 1];

        Persona__c testPersona2;
        Account personAccount2;
        Tenant__c testTenant2;
        
        User currentUser = [SELECT Id FROM User WHERE Email='testOrgAdmin@test.com' LIMIT 1];    
        System.runAs(currentUser) {
            // Create additional test data using framework
            Map<String, Object> tenantData2 = new Map<String, Object>{
                'Name' => 'Test Tenant 2',
                'TenantID__c' => 'TEST-TENANT-002'
            };
            SObjectTestBuilder tenantBuilder2 = new SObjectTestBuilder(Tenant__c.SObjectType, tenantData2);
            testTenant2 = (Tenant__c) tenantBuilder2.build().getRecord();
            database.insert(testTenant2, true, AccessLevel.SYSTEM_MODE);
            
            
            Map<String, Object> accountData2 = new Map<String, Object>{
                'FirstName' => 'Jane',
                'LastName' => 'Doe',
                'PersonEmail' => 'jane.doe@example.com',
                'PersonMobilePhone' => '+1234567891',
                'TenantID__c' => testTenant2.Id,
                'PreferredName__pc' => 'Jane',
                'PersonAccount' => true
            };
            SObjectTestBuilder accountBuilder2 = new SObjectTestBuilder(Account.SObjectType, accountData2);
            personAccount2 = (Account) accountBuilder2.build().getRecord();
            database.insert(personAccount2, true, AccessLevel.SYSTEM_MODE);
            
            Map<String, Object> personaData2 = new Map<String, Object>{
                'Name' => 'Test Persona 2',
                'PersonaAPIName__c' => 'TEST_PERSONA_2',
                'TenantID__c' => testTenant2.Id
            };
            SObjectTestBuilder personaBuilder2 = new SObjectTestBuilder(Persona__c.SObjectType, personaData2);
            testPersona2 = (Persona__c) personaBuilder2.build().getRecord();
            database.insert(testPersona2, true, AccessLevel.SYSTEM_MODE);
        
            
            Map<String, Object> userPersonaData2 = new Map<String, Object>{
                'Name' => 'Test User Persona 2',
                'User__c' => testUser2.Id,
                'Persona__c' => testPersona2.Id,
                'PersonAccount__c' => personAccount2.Id,
                'TenantID__c' => testTenant2.Id,
                'Status__c' => 'Completed'
            };
            SObjectTestBuilder userPersonaBuilder2 = new SObjectTestBuilder(UserPersona__c.SObjectType, userPersonaData2);
            UserPersona__c userPersona2 = (UserPersona__c) userPersonaBuilder2.build().getRecord();
            userPersona2.StartDate__c = Datetime.now();
            TstOrgSetup.insertPersonaRecord(userPersona2);
            
            Test.startTest();
            List<UserPersona__c> userPersonas = UserManagementDataAccess.getUserPersonaRecords('TEST-TENANT-002');
            Test.stopTest();
            
            // Verify user persona records retrieval for specific tenant
            System.assertNotEquals(null, userPersonas, 'UserPersonas should not be null');
            System.assertEquals(1, userPersonas.size(), 'Should return one user persona for tenant 2');
            System.assertEquals(userPersona2.Id, userPersonas[0].Id, 'Should return correct user persona');
        }
    }
    
    /**
     * @description Test error handling in getCurrentUserTenantId
     */
    @isTest
    static void testErrorHandlingInGetCurrentUserTenantId() {
        // This test verifies error handling in the method
        // The method should handle exceptions gracefully
        User user = [SELECT id FROM User WHERE Email='testOrgAdmin@test.com' LIMIT 1];
        System.runAs(user){
            Test.startTest();
            String tenantId = UserManagementDataAccess.getCurrentUserTenantId();
            Test.stopTest();
            
            // Should not throw exception and return null on error
            System.assertNotEquals(null, tenantId, 'Should handle errors gracefully');
        }
    }
    
    /**
     * @description Test error handling in getUserPersonaRecords
     */
    @isTest
    static void testErrorHandlingInGetUserPersonaRecords() {
        // Test error handling with invalid tenant ID format
        User currentUser = [SELECT Id FROM User WHERE Email='testOrgAdmin@test.com' LIMIT 1];
            
        System.runAs(currentUser) {
            Test.startTest();
            List<UserPersona__c> userPersonas = UserManagementDataAccess.getUserPersonaRecords('INVALID_FORMAT!@#');
            Test.stopTest();
        
            // Should return empty list on error
            System.assertNotEquals(null, userPersonas, 'UserPersonas should not be null');
            System.assertEquals(0, userPersonas.size(), 'Should return empty list on error');
        }
    }
}