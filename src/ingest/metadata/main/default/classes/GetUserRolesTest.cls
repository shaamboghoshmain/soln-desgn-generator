/**
 * @description Comprehensive test class for GetUserRoles
 * Tests all invocable methods including edge cases and private helper methods
 * @group Test Classes
 * @see GetUserRoles
 */
@isTest(isParallel=False)
private class GetUserRolesTest {
    
    // Test data constants
    private static final String TEST_TENANT_ID = 'TEST_TENANT_001';
    private static final String TEST_TENANT_ID_2 = 'TEST_TENANT_002';
    private static final String TEST_ACCOUNT_ORG_ADMIN_LASTNAME = 'Tenant1_OrgAdmin';
    private static final String TEST_ACCOUNT_CLINICIAN_LASTNAME = 'Tenant1_Clinician';
    
    // Permission Set Group and Persona constants
    private static final String PSG_ORG_ADMIN = 'OrganisationAdministrator';
    private static final String PSG_CLINICIAN = 'Clinician';
    private static final String PERSONA_ORG_ADMIN = 'Organisation Administrator';
    private static final String PERSONA_CLINICIAN = 'Clinician';
    private static final String USER_ACCOUNT_RECORD_TYPE = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('User').getRecordTypeId();
     
    /**********************************************************************************
     * @description HELPER METHODS FOR TEST DATA QUERIES (DRY Principle)
    ***********************************************************************************/
    
    /**
     * @description Get test org admin user
     * @return Test org admin user
     */
    private static User getTestOrgAdminUser() {
        return [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID 
                AND LastName = :TEST_ACCOUNT_ORG_ADMIN_LASTNAME LIMIT 1];
    }

    /**
     * @description Get test account for org admin
     * @return Test account record
     */
    private static Account getTestOrgAdminAccount() {
        return [SELECT Id FROM Account WHERE LastName = :TEST_ACCOUNT_ORG_ADMIN_LASTNAME LIMIT 1];
    }

    /**
     * @description Get test account with additional details
     * @return Test account record with Name field
     */
    private static Account getTestOrgAdminAccountWithDetails() {
        return [SELECT Id, Name FROM Account WHERE LastName = :TEST_ACCOUNT_ORG_ADMIN_LASTNAME LIMIT 1];
    }

    /**
     * @description Get test tenant
     * @return Test tenant record
     */
    private static Tenant__c getTestTenant() {
        return [SELECT Id, TenantID__c FROM Tenant__c WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
    }

    /**
     * @description Get persona by API name
     * @param personaApiName The API name of the persona
     * @return Persona record
     */
    private static Persona__c getPersona(String personaApiName) {
        return [SELECT Id FROM Persona__c WHERE PersonaAPIName__c = :personaApiName LIMIT 1];
    }

    /**********************************************************************************
     * @description TEST DATA CREATION METHODS
    ***********************************************************************************/
    
    /**
     * @description Create Org Admin Test User
     * @param tenantId The tenant ID
     * @param lastName The last name of the org admin
     * @param permissionSetName The name of the permission set
     * @return The org admin test user
     */
    private static User createOrgAdminTestUser(String tenantId, String lastName, String permissionSetName){
            
            Map<String,Object> orgAdminTestUserCustomData = new Map<String,Object>();

            if(tenantId != null){
                orgAdminTestUserCustomData.put('th_dev__TenantID__c', tenantId);
            }

            orgAdminTestUserCustomData.put('LastName', lastName);
            orgAdminTestUserCustomData.put('IsActive', true);
            
            User orgAdminTestUser = TstUtil.createRunAsUser(
                TstBase.CUSTOMER_BUSINESS_PERSONA_PROFILE, new List<String>{permissionSetName}, orgAdminTestUserCustomData);
        
            return orgAdminTestUser;
       
    }

    /**
     * @description Create Clinician Test User
     * @param tenantId The tenant ID
     * @param lastName The last name of the clinician
     * @return The clinician test user
     */
    private static User createClinicianTestUser(String tenantId, String lastName){
       
            Map<String,Object> clinicianTestUserCustomData = new Map<String,Object>();
            
            if(tenantId != null){
                clinicianTestUserCustomData.put('th_dev__TenantID__c', tenantId);
            }

            clinicianTestUserCustomData.put('LastName', lastName);
            clinicianTestUserCustomData.put('IsActive', true);
            
            User clinicianTestUser = TstUtil.createRunAsUser(
            TstBase.CUSTOMER_BUSINESS_PERSONA_PROFILE, null, clinicianTestUserCustomData);
        
            return clinicianTestUser;
            
    }

    /**
     * @description Create multiple PermissionSetGroups in a single query operation
     * @param psgDetailsMap Map of developer name to label
     * @return Map of developer name to PermissionSetGroup record
     */
    private static Map<String, PermissionSetGroup> createPermissionSetGroups(Map<String, String> psgDetailsMap) {
        Map<String, PermissionSetGroup> resultMap = new Map<String, PermissionSetGroup>();
        
        // Query all PSGs in a single query
        List<PermissionSetGroup> existingPSGs = [
            SELECT Id, DeveloperName 
            FROM PermissionSetGroup 
            WHERE DeveloperName IN :psgDetailsMap.keySet()
        ];
        
        // Add existing PSGs to result map
        for (PermissionSetGroup psg : existingPSGs) {
            resultMap.put(psg.DeveloperName, psg);
        }
        
        // Create missing PSGs
        List<PermissionSetGroup> newPSGs = new List<PermissionSetGroup>();
        for (String devName : psgDetailsMap.keySet()) {
            if (!resultMap.containsKey(devName)) {
                newPSGs.add(new PermissionSetGroup(
                    DeveloperName = devName,
                    MasterLabel = psgDetailsMap.get(devName)
                ));
            }
        }
        
        if (!newPSGs.isEmpty()) {
            insert newPSGs;
            for (PermissionSetGroup psg : newPSGs) {
                resultMap.put(psg.DeveloperName, psg);
            }
        }
        
        return resultMap;
    }
    
    /**
     * @description Test setup method to create test data using framework patterns
     */
    @TestSetup
    static void setupTestData() {
        //Create test Org Admin user (required for database operations)
        User TEST_USER_ORG_ADMIN = createOrgAdminTestUser(TEST_TENANT_ID, TEST_ACCOUNT_ORG_ADMIN_LASTNAME, 'AdminConsoleOrganisationSetupAccess');
            
        //Create test Clinician user (required for database operations)
        User TEST_CLINICIAN_USER = createClinicianTestUser(TEST_TENANT_ID, TEST_ACCOUNT_CLINICIAN_LASTNAME);

        // Create org-level record owner user (required for database operations)
        TstAccountUtil.createOrgLevelRecordOwner();

        // Create Permission Set Groups for testing

        // Create Public Group
        Group TEST_PUBLIC_GROUP = TstBase.createRegularPublicGroup('Tenant1_publicGroup', 'Test public group for tenant 1');    

        //Add User to Public Group
        TstAccountUtil.addUserToGroup(TEST_USER_ORG_ADMIN.Id, TEST_PUBLIC_GROUP.Id);
        
        // Create Permission Set Groups for testing using optimized batch method
        Map<String, String> psgDetailsMap = new Map<String, String>{
            PSG_ORG_ADMIN => 'Organisation Administrator PSG',
            PSG_CLINICIAN => 'Clinician PSG'
        };
        Map<String, PermissionSetGroup> psgMap = createPermissionSetGroups(psgDetailsMap);
        PermissionSetGroup psgOrgAdmin = psgMap.get(PSG_ORG_ADMIN);
        PermissionSetGroup psgClinician = psgMap.get(PSG_CLINICIAN);

        // Assign Permission Set Group to User
        List<PermissionSetAssignment> psaList = new List<PermissionSetAssignment>();
        PermissionSetAssignment psaOrgAdmin = new PermissionSetAssignment(
            PermissionSetGroupId = psgOrgAdmin.Id,
            AssigneeId = TEST_USER_ORG_ADMIN.Id
        );
        psaList.add(psaOrgAdmin);

        PermissionSetAssignment psaClinician = new PermissionSetAssignment(
            PermissionSetGroupId = psgClinician.Id,
            AssigneeId = TEST_CLINICIAN_USER.Id
        );
        psaList.add(psaClinician);
        insert psaList;
        
        System.runAs(TEST_USER_ORG_ADMIN) {
            // Create Tenant using framework
            Map<String, Object> tenantData = new Map<String, Object>{
                'Name' => 'Test Healthcare Tenant',
                'TenantID__c' => TEST_TENANT_ID
            };
            SObjectTestBuilder tenantBuilder = new SObjectTestBuilder(Tenant__c.SObjectType, tenantData);
            Tenant__c testTenant = (Tenant__c) tenantBuilder.build().getRecord();
            insert testTenant;
            
            // Create test feature with public group
            Map<String, Object> featureData = new Map<String, Object>{
                'FeatureAPIName__c' => 'DefaultTenantLevel',
                'TenantID__c' => testTenant.Id,
                'PublicGroupID__c' => TEST_PUBLIC_GROUP.Id
            };
            SObjectTestBuilder featureBuilder = new SObjectTestBuilder(Feature__c.SObjectType, featureData);
            Feature__c testFeature = (Feature__c) featureBuilder.build().getRecord();
            testFeature.IsPublicGroupFeature__c = true;
            testFeature.IsTemplate__c = false;
            insert testFeature;
            
            // Create Person Account using TstAccountUtil
            List<Account> testAccounts = TstAccountUtil.createTestAccounts(2);
            Account testAccount = testAccounts[0];
            testAccount.FirstName = 'John';
            testAccount.LastName = TEST_ACCOUNT_ORG_ADMIN_LASTNAME;
            testAccount.RecordTypeId = USER_ACCOUNT_RECORD_TYPE;
            testAccount.PersonEmail = 'testuser@example.com.invalid';

            Account testAccountClinician = testAccounts[1];
            testAccountClinician.FirstName = 'Robert';
            testAccountClinician.LastName = TEST_ACCOUNT_CLINICIAN_LASTNAME;
            testAccountClinician.RecordTypeId = USER_ACCOUNT_RECORD_TYPE;
            testAccountClinician.PersonEmail = 'testuser@example.com.invalid';

            insert new List<Account>{ testAccount, testAccountClinician };
            
            // Reload account to get IsPersonAccount field populated
            testAccount = [SELECT Id, Name, IsPersonAccount, PersonContactId FROM Account WHERE Id = :testAccount.Id LIMIT 1];
            
            // Create Personas using framework
            Map<String, Object> personaOrgAdminData = new Map<String, Object>{
                'Name' => PERSONA_ORG_ADMIN,
                'PersonaAPIName__c' => 'OrganisationAdministrator',
                'TenantID__c' => testTenant.Id,
                'PermissionSetGroupApiName__c' => PSG_ORG_ADMIN,
                'IsTemplate__c' => false
            };
            SObjectTestBuilder personaOrgAdminBuilder = new SObjectTestBuilder(Persona__c.SObjectType, personaOrgAdminData);
            Persona__c personaOrgAdmin = (Persona__c) personaOrgAdminBuilder.build().getRecord();
            
            Map<String, Object> personaClinicianData = new Map<String, Object>{
                'Name' => PERSONA_CLINICIAN,
                'PersonaAPIName__c' => 'Clinician',
                'TenantID__c' => testTenant.Id,
                'PermissionSetGroupApiName__c' => PSG_CLINICIAN,
                'IsTemplate__c' => false
            };
            SObjectTestBuilder personaClinicianBuilder = new SObjectTestBuilder(Persona__c.SObjectType, personaClinicianData);
            Persona__c personaClinician = (Persona__c) personaClinicianBuilder.build().getRecord();
            
            insert new List<Persona__c>{ personaOrgAdmin, personaClinician };
            
            List<UserPersona__c> userPersonaList = new List<UserPersona__c>();
            // Create UserPersona using framework
            Map<String, Object> userPersonaOrgAdminData = new Map<String, Object>{
                'Name' => 'Test Org Admin User Persona',
                'User__c' => TEST_USER_ORG_ADMIN.Id,
                'Persona__c' => personaOrgAdmin.Id,
                'PersonAccount__c' => testAccount.Id,
                'TenantID__c' => testTenant.Id,
                'Status__c' => 'Completed',
                'PersonaName__c' => personaOrgAdmin.Name,
                'StartDate__c' => Date.today(),
                'EndDate__c' => null
            };
            SObjectTestBuilder userPersonaOrgAdminBuilder = new SObjectTestBuilder(UserPersona__c.SObjectType, userPersonaOrgAdminData);
            UserPersona__c userPersonaOrgAdmin = (UserPersona__c) userPersonaOrgAdminBuilder.build().getRecord();
            userPersonaOrgAdmin.StartDate__c = Datetime.now();
            userPersonaOrgAdmin.EndDate__c = null;
            userPersonaList.add(userPersonaOrgAdmin);
            
            // Create second UserPersona 
            Map<String, Object> userPersonaClinicianData = new Map<String, Object>{
                'Name' => 'Test Clinician User Persona',
                'User__c' => TEST_CLINICIAN_USER.Id,
                'Persona__c' => personaClinician.Id,
                'PersonAccount__c' => testAccountClinician.Id,
                'TenantID__c' => testTenant.Id,
                'Status__c' => 'Completed',
                'PersonaName__c' => personaClinician.Name,
                'StartDate__c' => Date.today(),
                'EndDate__c' => null
            };
            SObjectTestBuilder userPersonaClinicianBuilder = new SObjectTestBuilder(UserPersona__c.SObjectType, userPersonaClinicianData);
            UserPersona__c userPersonaClinician = (UserPersona__c) userPersonaClinicianBuilder.build().getRecord();
            userPersonaClinician.StartDate__c = Datetime.now();
            userPersonaClinician.EndDate__c = null;
            userPersonaList.add(userPersonaClinician);

            insert userPersonaList;
        }
    }
    
    /**********************************************************************************
     * @description GET USER ROLES (getAccountAndRelatedData) TESTS
    ***********************************************************************************/
    
    /**
     * @description Test getAccountAndRelatedData with valid account ID
     * Verifies that the method retrieves all required data successfully
     */
    @isTest
    static void testGetAccountAndRelatedDataSuccess() {
        Account testAccount = getTestOrgAdminAccount();
        User testOrgAdminUser = getTestOrgAdminUser();
        
        Test.startTest();
        System.runAs(testOrgAdminUser) {
            GetUserRoles.Request request = new GetUserRoles.Request();
            request.accountId = testAccount.Id;
            
            List<GetUserRoles.Response> responses = 
                GetUserRoles.getAccountAndRelatedData(new List<GetUserRoles.Request>{ request });
            
            Test.stopTest();
            
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.areEqual(true, responses[0].success, 'Success should be true');
            Assert.isNotNull(responses[0].userPersonaRecord, 'UserPersona record should be populated');
            Assert.isNotNull(responses[0].availableRoles, 'Available roles should be populated');
            Assert.areEqual(2, responses[0].availableRoles.size(), 'Should have 2 available roles');
            Assert.isNotNull(responses[0].tenantId, 'Tenant ID should be populated');
        }
    }
    
    /**
     * @description Test getAccountAndRelatedData with null request
     * Verifies that the method handles null request gracefully
     */
    @isTest
    static void testGetAccountAndRelatedDataWithNullRequest() {
        User testOrgAdminUser = getTestOrgAdminUser();
        
        Test.startTest();
        System.runAs(testOrgAdminUser) {
            List<GetUserRoles.Response> responses = 
                GetUserRoles.getAccountAndRelatedData(new List<GetUserRoles.Request>{ null });
            
            Test.stopTest();
            
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.areEqual(false, responses[0].success, 'Success should be false');
            Assert.isNotNull(responses[0].errorMessage, 'Error message should be populated');
        }
    }
    
    /**
     * @description Test getAccountAndRelatedData with null accountId
     * Verifies that the method validates account ID
     */
    @isTest
    static void testGetAccountAndRelatedDataWithNullAccountId() {
        User testOrgAdminUser = getTestOrgAdminUser();
        
        Test.startTest();
        System.runAs(testOrgAdminUser) {
            GetUserRoles.Request request = new GetUserRoles.Request();
            request.accountId = null;
            
            List<GetUserRoles.Response> responses = 
                GetUserRoles.getAccountAndRelatedData(new List<GetUserRoles.Request>{ request });
            
            Test.stopTest();
            
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.areEqual(false, responses[0].success, 'Success should be false');
            Assert.isNotNull(responses[0].errorMessage, 'Error message should be populated');
        }
    }
    
    /**
     * @description Test getAccountAndRelatedData with invalid accountId
     * Verifies that the method handles non-existent account IDs gracefully
     */
    @isTest
    static void testGetAccountAndRelatedDataWithInvalidAccountId() {
        User testOrgAdminUser = getTestOrgAdminUser();
        Id fakeAccountId = FflibIdGenerator.generate(Account.SObjectType);
        
        Test.startTest();
        System.runAs(testOrgAdminUser) {
            GetUserRoles.Request request = new GetUserRoles.Request();
            request.accountId = fakeAccountId;
            
            List<GetUserRoles.Response> responses = 
                GetUserRoles.getAccountAndRelatedData(new List<GetUserRoles.Request>{ request });
            
            Test.stopTest();
            
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.areEqual(false, responses[0].success, 'Success should be false');
            Assert.isNotNull(responses[0].errorMessage, 'Error message should be populated');
        }
    }
    
    /**
     * @description Test getAccountAndRelatedData when user has no tenant
     * Verifies that the method handles users without tenant ID
     */
    @isTest
    static void testGetAccountAndRelatedDataUserWithoutTenant() {
        // Create a user without TenantID (not the org-level owner, just a test user with no tenant)
        Map<String,Object> userWithoutTenantData = new Map<String,Object>{
            'LastName' => 'UserWithoutTenant',
            'IsActive' => true
        };
        User userWithoutTenant = TstUtil.createRunAsUser(
            TstBase.CUSTOMER_BUSINESS_PERSONA_PROFILE, 
            new List<String>{'HealthCloudFoundation','Base'}, 
            userWithoutTenantData
        );
        
        // Use existing account from setup data
        Account existingAccount = getTestOrgAdminAccount();
        
        Test.startTest();
        System.runAs(userWithoutTenant) {
            GetUserRoles.Request request = new GetUserRoles.Request();
            request.accountId = existingAccount.Id;
            
            List<GetUserRoles.Response> responses = 
                GetUserRoles.getAccountAndRelatedData(new List<GetUserRoles.Request>{ request });
            
            Test.stopTest();
            
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.areEqual(false, responses[0].success, 'Success should be false');
            Assert.isNotNull(responses[0].errorMessage, 'Error message should be populated');
        }
    }
    
    /**
     * @description Test getAccountAndRelatedData when user persona not found
     * Verifies that the method handles accounts without user personas
     */
    @isTest
    static void testGetAccountAndRelatedDataUserPersonaNotFound() {
        User testOrgAdminUser = getTestOrgAdminUser();
        
        Test.startTest();
        System.runAs(testOrgAdminUser) {
            // Create new account without any user persona
            List<Account> newAccounts = TstAccountUtil.createTestAccounts(1);
            Account newAccount = newAccounts[0];
            newAccount.FirstName = 'NoPersona';
            newAccount.LastName = 'TestUser';
            newAccount.PersonEmail = 'nopersona@example.com.invalid';
            newAccount.RecordTypeId = USER_ACCOUNT_RECORD_TYPE;
            insert newAccount;
            
            GetUserRoles.Request request = new GetUserRoles.Request();
            request.accountId = newAccount.Id;
            
            List<GetUserRoles.Response> responses = 
                GetUserRoles.getAccountAndRelatedData(new List<GetUserRoles.Request>{ request });
            
            Test.stopTest();
            
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.areEqual(false, responses[0].success, 'Success should be false');
            Assert.isNotNull(responses[0].errorMessage, 'Error message should be populated');
        }
    }
    
    /**
     * @description Test getAccountAndRelatedData when no available roles found
     * Verifies that the method handles tenants without personas configured
     */
    @isTest
    static void testGetAccountAndRelatedDataNoRolesFound() {
        // Create Public Group
        Group TEST_PUBLIC_GROUP2 = TstBase.createRegularPublicGroup('TenantWithoutRoles_publicGroup', 'Test public group for tenant 2');

        //Create test Org Admin user (required for database operations)
        User testOrgAdminUser = createOrgAdminTestUser(TEST_TENANT_ID_2, 'TestUserWithoutRoles', 'AdminConsoleOrganisationSetupAccess');

        // Org-level record owner already created in test setup, no need to create per-tenant owner
        
        Test.startTest();
        System.runAs(testOrgAdminUser) {
            // Create Tenant using framework
            Map<String, Object> tenantData = new Map<String, Object>{
                'Name' => 'Tenant Without Roles',
                'TenantID__c' => TEST_TENANT_ID_2
            };
            SObjectTestBuilder tenantBuilder = new SObjectTestBuilder(Tenant__c.SObjectType, tenantData);
            Tenant__c newTenant = (Tenant__c) tenantBuilder.build().getRecord();
            insert newTenant;
            
            // Create test feature with public group
            Map<String, Object> featureData = new Map<String, Object>{
                'FeatureAPIName__c' => 'DefaultTenantLevel',
                'TenantID__c' => newTenant.Id,
                'PublicGroupID__c' => TEST_PUBLIC_GROUP2.Id
            };
            SObjectTestBuilder featureBuilder = new SObjectTestBuilder(Feature__c.SObjectType, featureData);
            Feature__c newFeature = (Feature__c) featureBuilder.build().getRecord();
            newFeature.IsPublicGroupFeature__c = true;
            newFeature.IsTemplate__c = false;
            insert newFeature;

            // Create new account
            List<Account> newAccounts = TstAccountUtil.createTestAccounts(1);
            Account newAccount = newAccounts[0];
            newAccount.FirstName = 'NoRoles';
            newAccount.LastName = 'TestAccount';
            newAccount.PersonEmail = 'noroles@example.com.invalid';
            newAccount.RecordTypeId = USER_ACCOUNT_RECORD_TYPE;
            insert newAccount;

            GetUserRoles.Request request = new GetUserRoles.Request();
            request.accountId = newAccount.Id;
            
            List<GetUserRoles.Response> responses = 
                GetUserRoles.getAccountAndRelatedData(new List<GetUserRoles.Request>{ request });
            
            Test.stopTest();
            
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.areEqual(false, responses[0].success, 'Success should be false');
            Assert.isNotNull(responses[0].errorMessage, 'Error message should be populated');
        }
    }
    
    /**
     * @description Test getAccountAndRelatedData with user persona having null User field
     * Verifies that user personas without User__c are correctly filtered out
     */
    @isTest
    static void testGetAccountAndRelatedDataUserPersonaWithNullUser() {
        User testOrgAdminUser = getTestOrgAdminUser();
        Tenant__c testTenant = getTestTenant();
        Persona__c testPersona = getPersona('OrganisationAdministrator');
        
        Test.startTest();
        System.runAs(testOrgAdminUser) {
            // Create account and user persona without User__c field
            List<Account> newAccounts = TstAccountUtil.createTestAccounts(1);
            Account newAccount = newAccounts[0];
            newAccount.FirstName = 'NullUser';
            newAccount.LastName = 'TestAccount';
            newAccount.PersonEmail = 'nulluser@example.com.invalid';
            newAccount.RecordTypeId = USER_ACCOUNT_RECORD_TYPE;
            insert newAccount;
            
            // Create UserPersona without User__c (will be filtered by query)
            UserPersona__c upWithoutUser = new UserPersona__c(
                PersonAccount__c = newAccount.Id,
                Persona__c = testPersona.Id,
                TenantID__c = testTenant.Id,
                Status__c = 'Completed',
                StartDate__c = DateTime.now(),
                EndDate__c = null,
                User__c = null
            );
            insert upWithoutUser;
            
            GetUserRoles.Request request = new GetUserRoles.Request();
            request.accountId = newAccount.Id;
            
            List<GetUserRoles.Response> responses = 
                GetUserRoles.getAccountAndRelatedData(new List<GetUserRoles.Request>{ request });
            
            Test.stopTest();
            
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.areEqual(false, responses[0].success, 'Success should be false');
            Assert.isNotNull(responses[0].errorMessage, 'Error message should be populated');
        }
    }
    
    /**
     * @description Test getAccountAndRelatedData with multiple requests (bulk)
     * Verifies that the method handles bulk operations correctly
     */
    @isTest
    static void testGetAccountAndRelatedDataBulkOperations() {
        Account testAccount = getTestOrgAdminAccount();
        User testOrgAdminUser = getTestOrgAdminUser();
        
        Test.startTest();
        System.runAs(testOrgAdminUser) {
            List<GetUserRoles.Request> requests = new List<GetUserRoles.Request>();
            
            // Request 1: Valid account
            GetUserRoles.Request request1 = new GetUserRoles.Request();
            request1.accountId = testAccount.Id;
            requests.add(request1);
            
            // Request 2: Invalid account
            GetUserRoles.Request request2 = new GetUserRoles.Request();
            request2.accountId = FflibIdGenerator.generate(Account.SObjectType);
            requests.add(request2);
            
            List<GetUserRoles.Response> responses = 
                GetUserRoles.getAccountAndRelatedData(requests);
            
            Test.stopTest();
            
            Assert.areEqual(2, responses.size(), 'Should return two responses');
            Assert.areEqual(true, responses[0].success, 'First response should be successful');
            Assert.areEqual(false, responses[1].success, 'Second response should fail');
        }
    }
    
    /**
     * @description Test exception handling in getAccountAndRelatedData
     * Verifies that all exception types are properly handled
     */
    @isTest
    static void testGetAccountAndRelatedDataExceptionHandling() {
        User testOrgAdminUser = getTestOrgAdminUser();
        
        Test.startTest();
        System.runAs(testOrgAdminUser) {
            GetUserRoles.Request request = new GetUserRoles.Request();
            request.accountId = '';
            
            List<GetUserRoles.Response> responses = 
                GetUserRoles.getAccountAndRelatedData(new List<GetUserRoles.Request>{ request });
            
            Test.stopTest();
            
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.areEqual(false, responses[0].success, 'Success should be false');
            Assert.isNotNull(responses[0].errorMessage, 'Error message should be populated');
            Assert.areEqual('Error Updating Role', responses[0].errorMessage, 'Should have generic error message');
        }
    }
    
    /**********************************************************************************
     * @description PRIVATE HELPER METHOD TESTS - Direct Coverage
    ***********************************************************************************/
    
    /**
     * @description Test retrieveUserPersonaRecord with blank accountId
     * Covers validation exception for blank parameters
     */
    @isTest
    static void testRetrieveUserPersonaRecordWithBlankAccountId() {
        User testOrgAdminUser = getTestOrgAdminUser();
        
        Test.startTest();
        System.runAs(testOrgAdminUser) {
            try {
                UserPersona__c result = GetUserRoles.retrieveUserPersonaRecord('', TEST_TENANT_ID);
                Assert.fail('Should have thrown GetUserRolesException'+ result);
            } catch (GetUserRoles.GetUserRolesException e) {
                Assert.isTrue(e.getMessage().contains('Account ID and Tenant ID are required'), 
                    'Exception message should indicate missing parameters');
            }
        }
        
        Test.stopTest();
    }
    
    /**
     * @description Test retrieveUserPersonaRecord with blank tenantId
     * Covers validation exception for blank tenant ID
     */
    @isTest
    static void testRetrieveUserPersonaRecordWithBlankTenantId() {
        Account testAccount = getTestOrgAdminAccount();
        User testOrgAdminUser = getTestOrgAdminUser();
        
        Test.startTest();
        System.runAs(testOrgAdminUser) {
            try {
                UserPersona__c result = GetUserRoles.retrieveUserPersonaRecord(testAccount.Id, '');
                Assert.fail('Should have thrown GetUserRolesException'+ result);
            } catch (GetUserRoles.GetUserRolesException e) {
                Assert.isTrue(e.getMessage().contains('Account ID and Tenant ID are required'), 
                    'Exception message should indicate missing parameters');
            }
        }
        
        Test.stopTest();
    }
    
    /**
     * @description Test retrieveAvailableRoles with blank tenantId
     * Covers validation exception for blank tenant ID parameter
     */
    @isTest
    static void testRetrieveAvailableRolesWithBlankTenantId() {
        User testOrgAdminUser = getTestOrgAdminUser();
        
        Test.startTest();
        System.runAs(testOrgAdminUser) {
            try {
                List<Persona__c> result = GetUserRoles.retrieveAvailableRoles('');
                Assert.fail('Should have thrown GetUserRolesException'+ result);
            } catch (GetUserRoles.GetUserRolesException e) {
                Assert.isTrue(e.getMessage().contains('Tenant ID is required'), 
                    'Exception message should indicate tenant ID required');
            }
        }
        
        Test.stopTest();
    }
    
    /**
     * @description Test retrieveAvailableRoles with fake/non-existent tenantId
     * Covers the exception when no roles are found for the tenant
     */
    @isTest
    static void testRetrieveAvailableRolesWithFakeTenantId() {
        User testOrgAdminUser = getTestOrgAdminUser();
        String fakeTenantId = FflibIdGenerator.generate(Tenant__c.SObjectType);
        
        Test.startTest();
        System.runAs(testOrgAdminUser) {
            try {
                List<Persona__c> result = GetUserRoles.retrieveAvailableRoles(fakeTenantId);
                Assert.fail('Should have thrown GetUserRolesException'+ result);
            } catch (GetUserRoles.GetUserRolesException e) {
                Assert.isTrue(e.getMessage().contains('No available roles found for Tenant ID'), 
                    'Exception message should indicate no roles found');
            }
        }
        
        Test.stopTest();
    }

    /**
     * @description Test handleException method directly
     * Covers the exception handler logic
     */
    @isTest
    static void testHandleExceptionMethod() {
        Test.startTest();
        
        GetUserRoles.Response response = new GetUserRoles.Response();
        Exception testException = new GetUserRoles.GetUserRolesException('Test exception message');
        
        GetUserRoles.handleException(response, testException, 'Test context');
        
        Assert.areEqual(false, response.success, 'Success should be false after exception handling');
        Assert.areEqual('Error Updating Role', response.errorMessage, 'Error message should be set');
        Assert.isNotNull(response.availableRoles, 'Available roles should be initialized');
        Assert.areEqual(0, response.availableRoles.size(), 'Available roles should be empty list');
        
        Test.stopTest();
    }

    /**
     * @description Test validateRequest method directly with null request
     * Covers lines 131-135 in GetUserRoles.cls
     */
    @isTest
    static void testValidateRequestWithNullRequest() {
        User testOrgAdminUser = getTestOrgAdminUser();
        
        Test.startTest();
        System.runAs(testOrgAdminUser) {
            try {
                GetUserRoles.validateRequest(null);
                Assert.fail('Should have thrown GetUserRolesException');
            } catch (GetUserRoles.GetUserRolesException e) {
                Assert.areEqual('Request cannot be null', e.getMessage(), 
                    'Exception message should indicate request is null');
            }
        }
        Test.stopTest();
    }

    /**
     * @description Test retrieveAvailableRoles method directly with tenant having no roles
     * Covers lines 251-254 in GetUserRoles.cls
     */
    @isTest
    static void testRetrieveAvailableRolesNoRolesFound() {
        User testOrgAdminUser3 = getTestOrgAdminUser();
        String fakeTenantId = FflibIdGenerator.generate(Tenant__c.SObjectType);
        Test.startTest();
        System.runAs(testOrgAdminUser3) {
            try {
                List<Persona__c> result = GetUserRoles.retrieveAvailableRoles(fakeTenantId);
                Assert.fail('Should have thrown GetUserRolesException'+ result);
            } catch (GetUserRoles.GetUserRolesException e) {
                Assert.isTrue(e.getMessage().contains('No available roles found for Tenant ID'), 
                    'Exception message should indicate no roles found');
            }
        Test.stopTest();
        }
    }
}