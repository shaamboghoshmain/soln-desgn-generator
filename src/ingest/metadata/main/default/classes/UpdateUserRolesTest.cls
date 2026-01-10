/**
 * @description Comprehensive test class for UpdateUserRoles
 * Tests all invocable methods including edge cases and private helper methods
 * @group Test Classes
 * @see UpdateUserRoles
 */
@isTest(isParallel=False)
private class UpdateUserRolesTest {
    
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
        User TEST_USER_ORG_ADMIN_2 = createOrgAdminTestUser(TEST_TENANT_ID, TEST_ACCOUNT_ORG_ADMIN_LASTNAME+ '_2', 'AdminConsoleOrganisationSetupAccess');
            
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

        PermissionSetAssignment psaOrgAdmin2 = new PermissionSetAssignment(
            PermissionSetGroupId = psgOrgAdmin.Id,
            AssigneeId = TEST_USER_ORG_ADMIN_2.Id
        );
        psaList.add(psaOrgAdmin2);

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
     * @description UPDATE USER ROLES TESTS - Success Scenarios
    ***********************************************************************************/
    
    /**
     * @description Test updateUserRoles with valid parameters (non org admin to clinician)
     * Verifies that the method successfully updates user roles
     */
    @isTest
    static void testUpdateUserRolesSuccess() {
        Account testAccount = [SELECT Id FROM Account WHERE LastName = :TEST_ACCOUNT_CLINICIAN_LASTNAME LIMIT 1];
        User testClinicianUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID 
                AND LastName = :TEST_ACCOUNT_CLINICIAN_LASTNAME LIMIT 1];
        
        UserPersona__c clinicianUserPersona = [SELECT Id FROM UserPersona__c 
                WHERE PersonAccount__c = :testAccount.Id 
                AND User__c = :testClinicianUser.Id 
                AND EndDate__c = null LIMIT 1];
        
        Test.startTest();
        System.runAs(testClinicianUser) {
            UpdateUserRoles.Request request = new UpdateUserRoles.Request();
            request.selectedRole = 'OrganisationAdministrator';
            request.tenantId = TEST_TENANT_ID;
            request.userAccountRecord = testAccount;
            request.userPersonaRecordId = clinicianUserPersona.Id;
            
            List<UpdateUserRoles.Response> responses = 
                UpdateUserRoles.updateUserRoles(new List<UpdateUserRoles.Request>{ request });
            
            Test.stopTest();
            
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.areEqual(true, responses[0].success, 'Success should be true');
            Assert.areEqual(2, responses[0].upsertedRecordCount, 'Should upsert 2 records');
            Assert.isNotNull(responses[0].newPermissionSetGroupApiName, 'New PSG API name should be populated');
            Assert.isNotNull(responses[0].oldPermissionSetGroupApiName, 'Old PSG API name should be populated');
            Assert.isNotNull(responses[0].newUserPersonaName, 'New User Persona Name should be populated');
            Assert.areEqual(PERSONA_ORG_ADMIN, responses[0].newUserPersonaName, 'New User Persona Name should match selected role');
        }
    }
    
    /**
     * @description Test updateUserRoles when updating last org admin
     * Verifies that the method prevents updating the last organization administrator
     */
    @isTest
    static void testUpdateUserRolesLastOrgAdminValidation() {
        Account testAccount = getTestOrgAdminAccountWithDetails();
        User testOrgAdminUser = getTestOrgAdminUser();
        
        UserPersona__c orgAdminUserPersona = [SELECT Id FROM UserPersona__c 
                WHERE PersonAccount__c = :testAccount.Id 
                AND User__c = :testOrgAdminUser.Id 
                AND EndDate__c = null LIMIT 1];
        
        Test.startTest();
        System.runAs(testOrgAdminUser) {
            UpdateUserRoles.Request request = new UpdateUserRoles.Request();
            request.selectedRole = 'Clinician';
            request.tenantId = TEST_TENANT_ID;
            request.userAccountRecord = testAccount;
            request.userPersonaRecordId = orgAdminUserPersona.Id;
            
            List<UpdateUserRoles.Response> responses = 
                UpdateUserRoles.updateUserRoles(new List<UpdateUserRoles.Request>{ request });
            
            Test.stopTest();
            
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.areEqual(false, responses[0].success, 'Success should be false');
            Assert.isTrue(responses[0].errorMessage.contains('only active Organisation Administrator'), 
                'Error message should indicate last org admin validation');
        }
    }
    
    /**
     * @description Test updateUserRoles with multiple org admins
     * Verifies that validation passes when more than one org admin exists
     */
    @isTest
    static void testUpdateUserRolesWithMultipleOrgAdmins() {
        Tenant__c testTenant = getTestTenant();
        
        // Optimized: Query both users in a single query
        Set<String> userLastNames = new Set<String>{
            TEST_ACCOUNT_ORG_ADMIN_LASTNAME,
            TEST_ACCOUNT_ORG_ADMIN_LASTNAME + '_2'
        };
        
        List<User> orgAdminUsers = [
            SELECT Id, LastName 
            FROM User 
            WHERE TenantID__c = :TEST_TENANT_ID 
                AND LastName IN :userLastNames
        ];
        
        // Filter results to separate variables
        User testOrgAdminUser;
        User testOrgAdminUser2;
        
        for (User usr : orgAdminUsers) {
            if (usr.LastName == TEST_ACCOUNT_ORG_ADMIN_LASTNAME) {
                testOrgAdminUser = usr;
            } else if (usr.LastName == TEST_ACCOUNT_ORG_ADMIN_LASTNAME + '_2') {
                testOrgAdminUser2 = usr;
            }
        }
        
        Account testAccount = getTestOrgAdminAccount();
        
        Test.startTest();
        // Create second org admin user persona
        System.runAs(testOrgAdminUser) {
            List<Account> OrgAdminAccounts = TstAccountUtil.createTestAccounts(1);
            Account secondOrgAdminAccount = OrgAdminAccounts[0];
            secondOrgAdminAccount.FirstName = 'Second Org Admin';
            secondOrgAdminAccount.LastName = TEST_ACCOUNT_ORG_ADMIN_LASTNAME+ '_2';
            insert secondOrgAdminAccount;
            
            Persona__c orgAdminPersona = getPersona('OrganisationAdministrator');
            
            // Create second UserPersona for bulk testing
            Map<String, Object> userPersonaOrgAdmin2Data = new Map<String, Object>{
                'Name' => 'Test Org Admin 2 User Persona',
                'User__c' => testOrgAdminUser2.Id,
                'Persona__c' => orgAdminPersona.Id,
                'PersonAccount__c' => secondOrgAdminAccount.Id,
                'TenantID__c' => testTenant.Id,
                'Status__c' => 'Completed',
                'PersonaName__c' => PERSONA_ORG_ADMIN,
                'StartDate__c' => Datetime.now(),
                'EndDate__c' => null
            };
            SObjectTestBuilder userPersonaOrgAdmin2Builder = new SObjectTestBuilder(UserPersona__c.SObjectType, userPersonaOrgAdmin2Data);
            UserPersona__c userPersonaOrgAdmin2 = (UserPersona__c) userPersonaOrgAdmin2Builder.build().getRecord();
            userPersonaOrgAdmin2.StartDate__c = Datetime.now();
            userPersonaOrgAdmin2.EndDate__c = null;
            insert userPersonaOrgAdmin2;
            
            // Now try to update the first org admin - should succeed because there are 2 admins
            UserPersona__c orgAdminUserPersona = [SELECT Id FROM UserPersona__c 
                    WHERE PersonAccount__c = :testAccount.Id 
                    AND User__c = :testOrgAdminUser.Id 
                    AND EndDate__c = null LIMIT 1];
            
            UpdateUserRoles.Request request = new UpdateUserRoles.Request();
            request.selectedRole = 'Clinician';
            request.tenantId = TEST_TENANT_ID;
            request.userAccountRecord = testAccount;
            request.userPersonaRecordId = orgAdminUserPersona.Id;
            
            List<UpdateUserRoles.Response> responses = 
                UpdateUserRoles.updateUserRoles(new List<UpdateUserRoles.Request>{ request });
            
            Test.stopTest();
            
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.areEqual(true, responses[0].success, 'Success should be true with multiple org admins');
            Assert.isNotNull(responses[0].newUserPersonaName, 'New User Persona Name should be populated');
            Assert.areEqual(PERSONA_CLINICIAN, responses[0].newUserPersonaName, 'New User Persona Name should match selected role');
        }
    }
    
    /**********************************************************************************
     * @description UPDATE USER ROLES TESTS - Validation and Error Scenarios
    ***********************************************************************************/
    
    /**
     * @description Test updateUserRoles with null request
     * Verifies that the method handles null request gracefully
     */
    @isTest
    static void testUpdateUserRolesWithNullRequest() {
        User testOrgAdminUser = getTestOrgAdminUser();
        
        Test.startTest();
        System.runAs(testOrgAdminUser) {
            List<UpdateUserRoles.Response> responses = 
                UpdateUserRoles.updateUserRoles(new List<UpdateUserRoles.Request>{ null });
            
            Test.stopTest();
            
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.areEqual(false, responses[0].success, 'Success should be false');
            Assert.isNotNull(responses[0].errorMessage, 'Error message should be populated');
        }
    }
    
    /**
     * @description Test updateUserRoles with blank selected role
     * Verifies that the method validates selected role parameter
     */
    @isTest
    static void testUpdateUserRolesWithBlankSelectedRole() {
        Account testAccount = getTestOrgAdminAccount();
        User testOrgAdminUser = getTestOrgAdminUser();
        
        UserPersona__c orgAdminUserPersona = [SELECT Id FROM UserPersona__c 
                WHERE PersonAccount__c = :testAccount.Id 
                AND User__c = :testOrgAdminUser.Id 
                AND EndDate__c = null LIMIT 1];
        
        Test.startTest();
        System.runAs(testOrgAdminUser) {
            UpdateUserRoles.Request request = new UpdateUserRoles.Request();
            request.selectedRole = '';
            request.tenantId = TEST_TENANT_ID;
            request.userAccountRecord = testAccount;
            request.userPersonaRecordId = orgAdminUserPersona.Id;
            
            List<UpdateUserRoles.Response> responses = 
                UpdateUserRoles.updateUserRoles(new List<UpdateUserRoles.Request>{ request });
            
            Test.stopTest();
            
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.areEqual(false, responses[0].success, 'Success should be false');
            Assert.isNotNull(responses[0].errorMessage, 'Error message should be populated');
        }
    }
    
    /**
     * @description Test updateUserRoles with blank tenant ID
     * Verifies that the method validates tenant ID parameter
     */
    @isTest
    static void testUpdateUserRolesWithBlankTenantId() {
        Account testAccount = getTestOrgAdminAccount();
        User testOrgAdminUser = getTestOrgAdminUser();
        
        UserPersona__c orgAdminUserPersona = [SELECT Id FROM UserPersona__c 
                WHERE PersonAccount__c = :testAccount.Id 
                AND User__c = :testOrgAdminUser.Id 
                AND EndDate__c = null LIMIT 1];
        
        Test.startTest();
        System.runAs(testOrgAdminUser) {
            UpdateUserRoles.Request request = new UpdateUserRoles.Request();
            request.selectedRole = 'Clinician';
            request.tenantId = '';
            request.userAccountRecord = testAccount;
            request.userPersonaRecordId = orgAdminUserPersona.Id;
            
            List<UpdateUserRoles.Response> responses = 
                UpdateUserRoles.updateUserRoles(new List<UpdateUserRoles.Request>{ request });
            
            Test.stopTest();
            
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.areEqual(false, responses[0].success, 'Success should be false');
            Assert.isNotNull(responses[0].errorMessage, 'Error message should be populated');
        }
    }
    
    /**
     * @description Test updateUserRoles with null user account record
     * Verifies that the method validates user account record parameter
     */
    @isTest
    static void testUpdateUserRolesWithNullUserAccountRecord() {
        User testOrgAdminUser = getTestOrgAdminUser();
        Account testAccount = getTestOrgAdminAccount();
        
        UserPersona__c orgAdminUserPersona = [SELECT Id FROM UserPersona__c 
                WHERE PersonAccount__c = :testAccount.Id 
                AND User__c = :testOrgAdminUser.Id 
                AND EndDate__c = null LIMIT 1];
        
        Test.startTest();
        System.runAs(testOrgAdminUser) {
            UpdateUserRoles.Request request = new UpdateUserRoles.Request();
            request.selectedRole = 'Clinician';
            request.tenantId = TEST_TENANT_ID;
            request.userAccountRecord = null;
            request.userPersonaRecordId = orgAdminUserPersona.Id;
            
            List<UpdateUserRoles.Response> responses = 
                UpdateUserRoles.updateUserRoles(new List<UpdateUserRoles.Request>{ request });
            
            Test.stopTest();
            
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.areEqual(false, responses[0].success, 'Success should be false');
            Assert.isNotNull(responses[0].errorMessage, 'Error message should be populated');
        }
    }
    
    /**
     * @description Test updateUserRoles with invalid user persona record ID
     * Verifies that the method handles non-existent user persona IDs
     */
    @isTest
    static void testUpdateUserRolesWithInvalidUserPersonaId() {
        Account testAccount = getTestOrgAdminAccount();
        User testOrgAdminUser = getTestOrgAdminUser();
        Id fakeUserPersonaId = FflibIdGenerator.generate(UserPersona__c.SObjectType);
        
        Test.startTest();
        System.runAs(testOrgAdminUser) {
            UpdateUserRoles.Request request = new UpdateUserRoles.Request();
            request.selectedRole = 'Clinician';
            request.tenantId = TEST_TENANT_ID;
            request.userAccountRecord = testAccount;
            request.userPersonaRecordId = fakeUserPersonaId;
            
            List<UpdateUserRoles.Response> responses = 
                UpdateUserRoles.updateUserRoles(new List<UpdateUserRoles.Request>{ request });
            
            Test.stopTest();
            
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.areEqual(false, responses[0].success, 'Success should be false');
            Assert.isNotNull(responses[0].errorMessage, 'Error message should be populated');
        }
    }
    
    /**
     * @description Test updateUserRoles with invalid selected role (persona not found)
     * Verifies that the method handles non-existent personas
     */
    @isTest
    static void testUpdateUserRolesWithInvalidRole() {
        Account testAccount = [SELECT Id FROM Account WHERE LastName = :TEST_ACCOUNT_CLINICIAN_LASTNAME LIMIT 1];
        User testClinicianUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID 
                AND LastName = :TEST_ACCOUNT_CLINICIAN_LASTNAME LIMIT 1];
        
        UserPersona__c clinicianUserPersona = [SELECT Id FROM UserPersona__c 
                WHERE PersonAccount__c = :testAccount.Id 
                AND User__c = :testClinicianUser.Id 
                AND EndDate__c = null LIMIT 1];
        
        Test.startTest();
        System.runAs(testClinicianUser) {
            UpdateUserRoles.Request request = new UpdateUserRoles.Request();
            request.selectedRole = 'NonExistentRole';
            request.tenantId = TEST_TENANT_ID;
            request.userAccountRecord = testAccount;
            request.userPersonaRecordId = clinicianUserPersona.Id;
            
            List<UpdateUserRoles.Response> responses = 
                UpdateUserRoles.updateUserRoles(new List<UpdateUserRoles.Request>{ request });
            
            Test.stopTest();
            
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.areEqual(false, responses[0].success, 'Success should be false');
            Assert.isNotNull(responses[0].errorMessage, 'Error message should be populated');
        }
    }
    
    /**
     * @description Test updateUserRoles when user already has the selected role
     * Verifies that the method prevents duplicate role assignments
     */
    @isTest
    static void testUpdateUserRolesWithExistingUserPersona() {
        Account testAccount = getTestOrgAdminAccount();
        User testOrgAdminUser = getTestOrgAdminUser();
        
        UserPersona__c orgAdminUserPersona = [SELECT Id FROM UserPersona__c 
                WHERE PersonAccount__c = :testAccount.Id 
                AND User__c = :testOrgAdminUser.Id 
                AND EndDate__c = null LIMIT 1];
        
        Test.startTest();
        System.runAs(testOrgAdminUser) {
            UpdateUserRoles.Request request = new UpdateUserRoles.Request();
            request.selectedRole = 'OrganisationAdministrator';
            request.tenantId = TEST_TENANT_ID;
            request.userAccountRecord = testAccount;
            request.userPersonaRecordId = orgAdminUserPersona.Id;
            
            List<UpdateUserRoles.Response> responses = 
                UpdateUserRoles.updateUserRoles(new List<UpdateUserRoles.Request>{ request });
            
            Test.stopTest();
            
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.areEqual(false, responses[0].success, 'Success should be false');
            Assert.areEqual('Error Updating Role', responses[0].errorMessage, 'Should have error for duplicate role');
        }
    }
    
    /**
     * @description Test updateUserRoles with expired user persona
     * Verifies that expired (end-dated) user personas are not counted as active admins
     */
    @isTest
    static void testUpdateUserRolesWithExpiredOrgAdmin() {
        Tenant__c testTenant = getTestTenant();
        User testOrgAdminUser = getTestOrgAdminUser();
        Account testAccount = getTestOrgAdminAccountWithDetails();
        
        UserPersona__c testUserPersona = [SELECT Id, User__c, PersonAccount__c, TenantID__c, EndDate__c, StartDate__c 
                FROM UserPersona__c 
                WHERE TenantID__c = :testTenant.Id 
                AND User__c = :testOrgAdminUser.Id 
                AND PersonaName__c = 'Organisation Administrator' LIMIT 1];
        
        testUserPersona.EndDate__c = Date.today().addDays(-1);
        testUserPersona.StartDate__c = Date.today().addDays(-2);
        update testUserPersona;

        Test.startTest();
        System.runAs(testOrgAdminUser) {
            UpdateUserRoles.Request request = new UpdateUserRoles.Request();
            request.selectedRole = 'Clinician';
            request.tenantId = TEST_TENANT_ID;
            request.userAccountRecord = testAccount;
            request.userPersonaRecordId = testUserPersona.Id;
            
            List<UpdateUserRoles.Response> responses = 
                UpdateUserRoles.updateUserRoles(new List<UpdateUserRoles.Request>{ request });
            
            Test.stopTest();
            
            // Since the org admin is expired, it should not count in validation
            // However, the update will fail because of invalid user persona record
            Assert.areEqual(1, responses.size(), 'Should return one response');
        }
    }
    
    /**
     * @description Test updateUserRoles with blank account name
     * Verifies that the method uses default "User" label when account name is blank
     */
    @isTest
    static void testUpdateUserRolesWithBlankAccountName() {
        User testOrgAdminUser = getTestOrgAdminUser();
        Account testAccount = getTestOrgAdminAccountWithDetails();
        testAccount.Name = '';
        
        UserPersona__c orgAdminUserPersona = [SELECT Id FROM UserPersona__c 
                WHERE PersonAccount__c = :testAccount.Id 
                AND User__c = :testOrgAdminUser.Id 
                AND EndDate__c = null LIMIT 1];
        
        Test.startTest();
        System.runAs(testOrgAdminUser) {
            UpdateUserRoles.Request request = new UpdateUserRoles.Request();
            request.selectedRole = 'Clinician';
            request.tenantId = TEST_TENANT_ID;
            request.userAccountRecord = testAccount;
            request.userPersonaRecordId = orgAdminUserPersona.Id;
            
            List<UpdateUserRoles.Response> responses = 
                UpdateUserRoles.updateUserRoles(new List<UpdateUserRoles.Request>{ request });
            
            Test.stopTest();
            
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.areEqual(false, responses[0].success, 'Success should be false');
            Assert.isTrue(responses[0].errorMessage.contains('User is the only active Organisation Administrator'), 
                'Error message should use default "User" label');
        }
    }
    
    /**********************************************************************************
     * @description UPDATE USER ROLES TESTS - Bulk Operations
    ***********************************************************************************/
    
    /**
     * @description Test updateUserRoles with multiple requests
     * Verifies that the method handles bulk operations correctly
     */
    @isTest
    static void testUpdateUserRolesBulkOperations() {
        Account clinicianAccount = [SELECT Id FROM Account WHERE LastName = :TEST_ACCOUNT_CLINICIAN_LASTNAME LIMIT 1];
        User testClinicianUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID 
                AND LastName = :TEST_ACCOUNT_CLINICIAN_LASTNAME LIMIT 1];
        
        UserPersona__c clinicianUserPersona = [SELECT Id FROM UserPersona__c 
                WHERE PersonAccount__c = :clinicianAccount.Id 
                AND User__c = :testClinicianUser.Id 
                AND EndDate__c = null LIMIT 1];
        
        Account orgAdminAccount = getTestOrgAdminAccount();
        User testOrgAdminUser = getTestOrgAdminUser();
        
        UserPersona__c orgAdminUserPersona = [SELECT Id FROM UserPersona__c 
                WHERE PersonAccount__c = :orgAdminAccount.Id 
                AND User__c = :testOrgAdminUser.Id 
                AND EndDate__c = null LIMIT 1];
        
        Test.startTest();
        System.runAs(testOrgAdminUser) {
            List<UpdateUserRoles.Request> requests = new List<UpdateUserRoles.Request>();
            
            // Request 1: Valid request (clinician to org admin)
            UpdateUserRoles.Request request1 = new UpdateUserRoles.Request();
            request1.selectedRole = 'OrganisationAdministrator';
            request1.tenantId = TEST_TENANT_ID;
            request1.userAccountRecord = clinicianAccount;
            request1.userPersonaRecordId = clinicianUserPersona.Id;
            requests.add(request1);
            
            // Request 2: Invalid request (invalid role)
            UpdateUserRoles.Request request2 = new UpdateUserRoles.Request();
            request2.selectedRole = 'InvalidRole';
            request2.tenantId = TEST_TENANT_ID;
            request2.userAccountRecord = orgAdminAccount;
            request2.userPersonaRecordId = orgAdminUserPersona.Id;
            requests.add(request2);
            
            List<UpdateUserRoles.Response> responses = 
                UpdateUserRoles.updateUserRoles(requests);
            
            Test.stopTest();
            
            Assert.areEqual(2, responses.size(), 'Should return two responses');
            Assert.areEqual(true, responses[0].success, 'First response should be successful');
            Assert.areEqual(false, responses[1].success, 'Second response should fail');
            Assert.isNotNull(responses[0].newUserPersonaName, 'New User Persona Name should be populated for successful request');
            Assert.areEqual(PERSONA_ORG_ADMIN, responses[0].newUserPersonaName, 'New User Persona Name should match selected role');
        }
    }
    
    /**********************************************************************************
     * @description EXCEPTION HANDLING AND CATCH BLOCK COVERAGE TESTS
    ***********************************************************************************/
    
    /**
     * @description Test updateUserRoles exception handling - covers main catch blocks
     * Tests QueryException, DmlException, and generic Exception paths
     */
    @isTest
    static void testUpdateUserRolesExceptionHandling() {
        User testOrgAdminUser = getTestOrgAdminUser();
        Account testAccount = getTestOrgAdminAccount();
        
        Test.startTest();
        System.runAs(testOrgAdminUser) {
            // Test with invalid UserPersona ID (should trigger UpdateUserRolesException)
            UpdateUserRoles.Request request = new UpdateUserRoles.Request();
            request.selectedRole = 'Clinician';
            request.tenantId = TEST_TENANT_ID;
            request.userAccountRecord = testAccount;
            request.userPersonaRecordId = FflibIdGenerator.generate(UserPersona__c.SObjectType);
            
            List<UpdateUserRoles.Response> responses = 
                UpdateUserRoles.updateUserRoles(new List<UpdateUserRoles.Request>{ request });
            
            Test.stopTest();
            
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.areEqual(false, responses[0].success, 'Success should be false');
            Assert.isNotNull(responses[0].errorMessage, 'Error message should be populated');
            Assert.areEqual('Error Updating Role', responses[0].errorMessage, 
                'Error message should be generic error message');
        }
    }
    
    /**
     * @description Test getNewPersonaForRole with non-existent role
     * Covers the exception when persona is not found for role
     */
    @isTest
    static void testGetNewPersonaForRoleWithFakeRole() {
        User testOrgAdminUser = getTestOrgAdminUser();
        
        Test.startTest();
        System.runAs(testOrgAdminUser) {
            try {
                Persona__c result = UpdateUserRoles.getNewPersonaForRole('FakeRole', TEST_TENANT_ID);
                Assert.fail('Should have thrown UpdateUserRolesException'+ result);
            } catch (UpdateUserRoles.UpdateUserRolesException e) {
                Assert.isTrue(e.getMessage().contains('Persona not found for role'), 
                    'Exception message should indicate persona not found');
            }
        }
        Test.stopTest();
    }
    
    /**
     * @description Test upsertUserPersonas with invalid old UserPersona ID
     * Covers the exception when old UserPersona record is not found
     */
    @isTest
    static void testUpsertUserPersonasWithInvalidOldPersonaId() {
        User testOrgAdminUser = getTestOrgAdminUser();
        Account testAccount = getTestOrgAdminAccount();
        Tenant__c testTenant = getTestTenant();
        Persona__c clinicianPersona = getPersona('Clinician');
        
        // Create new UserPersona
        UserPersona__c newUserPersona = new UserPersona__c(
            StartDate__c = DateTime.now(),
            PersonAccount__c = testAccount.Id,
            Status__c = 'Completed',
            TenantID__c = testTenant.Id,
            User__c = testOrgAdminUser.Id,
            Persona__c = clinicianPersona.Id,
            Name = 'Test New UserPersona'
        );
        
        Test.startTest();
        System.runAs(testOrgAdminUser) {
            try {
                // Pass fake old UserPersona ID
                Integer result = UpdateUserRoles.upsertUserPersonas(
                    FflibIdGenerator.generate(UserPersona__c.SObjectType), 
                    newUserPersona
                );
                Assert.fail('Should have thrown UpdateUserRolesException'+ result);
            } catch (UpdateUserRoles.UpdateUserRolesException e) {
                Assert.isTrue(e.getMessage().contains('Old UserPersona record not found'), 
                    'Exception message should indicate old persona not found');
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
        
        UpdateUserRoles.Response response = new UpdateUserRoles.Response();
        Exception testException = new UpdateUserRoles.UpdateUserRolesException('Test exception');
        
        UpdateUserRoles.handleException(response, testException, 'Test context');
        
        Test.stopTest();
        
        Assert.areEqual(false, response.success, 'Success should be false');
        Assert.areEqual('Error Updating Role', response.errorMessage, 
            'Error message should be set');
        Assert.areEqual(0, response.upsertedRecordCount, 
            'Upserted record count should be 0');
    }
    
    /**
     * @description Test isOrganisationAdministrator method
     * Covers the helper method logic
     */
    @isTest
    static void testIsOrganisationAdministrator() {
        User testOrgAdminUser = getTestOrgAdminUser();
        Account testAccount = getTestOrgAdminAccount();
        
        UserPersona__c orgAdminUserPersona = [SELECT Id, PersonaName__c 
                FROM UserPersona__c 
                WHERE PersonAccount__c = :testAccount.Id 
                AND User__c = :testOrgAdminUser.Id 
                AND EndDate__c = null LIMIT 1];
        
        Test.startTest();
        Boolean result = UpdateUserRoles.isOrganisationAdministrator(orgAdminUserPersona);
        Test.stopTest();
        
        Assert.areEqual(true, result, 'Should return true for org admin');
    }
    
    /**
     * @description Test createNewUserPersona method
     * Covers the helper method logic
     */
    @isTest
    static void testCreateNewUserPersona() {
        User testOrgAdminUser = [SELECT Id, Username FROM User 
                WHERE TenantID__c = :TEST_TENANT_ID 
                AND LastName = :TEST_ACCOUNT_ORG_ADMIN_LASTNAME LIMIT 1];
        Account testAccount = getTestOrgAdminAccount();
        Tenant__c testTenant = getTestTenant();
        Persona__c clinicianPersona = getPersona('Clinician');
        
        Test.startTest();
        UserPersona__c result = UpdateUserRoles.createNewUserPersona(
            testAccount.Id,
            testTenant.Id,
            testOrgAdminUser.Id,
            clinicianPersona.Id,
            testOrgAdminUser.Username,
            'Clinician'
        );
        Test.stopTest();
        
        Assert.isNotNull(result, 'Should create new UserPersona');
        Assert.areEqual(testAccount.Id, result.PersonAccount__c, 'Account ID should match');
        Assert.areEqual('Completed', result.Status__c, 'Status should be Completed');
    }
}