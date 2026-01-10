/**
 * @description Comprehensive test class for UpdateUserPSG
 * Tests all invocable methods including edge cases and private helper methods
 * @group Test Classes
 * @see UpdateUserPSG
 */
@isTest
private class UpdateUserPSGTest {
    
    // Test data constants
    private static final String TEST_TENANT_ID = 'TEST_TENANT_001';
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
     * @description UPDATE USER PSG TESTS - Success Scenarios
    ***********************************************************************************/
    
    /**
     * @description Test updateUserPermissionSetGroup with valid parameters
     * Verifies that the method successfully removes old assignment and creates new one
     */
    @isTest
    static void testUpdateUserPermissionSetGroupSuccess() {
        User testOrgAdminUser = getTestOrgAdminUser();
        
        Test.startTest();
        System.runAs(testOrgAdminUser) {
            UpdateUserPSG.Request request = new UpdateUserPSG.Request();
            request.newPermissionSetGroupApiName = PSG_CLINICIAN;
            request.oldPermissionSetGroupApiName = PSG_ORG_ADMIN;
            request.userId = testOrgAdminUser.Id;
            
            List<UpdateUserPSG.Response> responses = 
                UpdateUserPSG.updateUserPermissionSetGroup(new List<UpdateUserPSG.Request>{ request });
            
            Test.stopTest();
            
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.areEqual(true, responses[0].success, 'Success should be true');
            Assert.isNotNull(responses[0].newPermissionSetAssignmentId, 'New assignment ID should be populated');
            Assert.isNull(responses[0].errorMessage, 'Error message should be null on success');
        }
    }
    
    /**********************************************************************************
     * @description UPDATE USER PSG TESTS - Validation and Error Scenarios
    ***********************************************************************************/
    
    /**
     * @description Test updateUserPermissionSetGroup with null request
     * Verifies that the method handles null request gracefully
     */
    @isTest
    static void testUpdateUserPermissionSetGroupWithNullRequest() {
        User testOrgAdminUser = getTestOrgAdminUser();
        
        Test.startTest();
        System.runAs(testOrgAdminUser) {
            List<UpdateUserPSG.Response> responses = 
                UpdateUserPSG.updateUserPermissionSetGroup(new List<UpdateUserPSG.Request>{ null });
            
            Test.stopTest();
            
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.areEqual(false, responses[0].success, 'Success should be false');
            Assert.isNotNull(responses[0].errorMessage, 'Error message should be populated');
        }
    }
    
    /**
     * @description Test updateUserPermissionSetGroup with blank old PSG API name
     * Verifies that the method validates old PSG API name parameter
     */
    @isTest
    static void testUpdateUserPermissionSetGroupWithBlankOldPSG() {
        User testOrgAdminUser = getTestOrgAdminUser();
        
        Test.startTest();
        System.runAs(testOrgAdminUser) {
            UpdateUserPSG.Request request = new UpdateUserPSG.Request();
            request.newPermissionSetGroupApiName = PSG_CLINICIAN;
            request.oldPermissionSetGroupApiName = '';
            request.userId = testOrgAdminUser.Id;
            
            List<UpdateUserPSG.Response> responses = 
                UpdateUserPSG.updateUserPermissionSetGroup(new List<UpdateUserPSG.Request>{ request });
            
            Test.stopTest();
            
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.areEqual(false, responses[0].success, 'Success should be false');
            Assert.isNotNull(responses[0].errorMessage, 'Error message should be populated');
        }
    }
    
    /**
     * @description Test updateUserPermissionSetGroup with blank new PSG API name
     * Verifies that the method validates new PSG API name parameter
     */
    @isTest
    static void testUpdateUserPermissionSetGroupWithBlankNewPSG() {
        User testOrgAdminUser = getTestOrgAdminUser();
        
        Test.startTest();
        System.runAs(testOrgAdminUser) {
            UpdateUserPSG.Request request = new UpdateUserPSG.Request();
            request.newPermissionSetGroupApiName = '';
            request.oldPermissionSetGroupApiName = PSG_ORG_ADMIN;
            request.userId = testOrgAdminUser.Id;
            
            List<UpdateUserPSG.Response> responses = 
                UpdateUserPSG.updateUserPermissionSetGroup(new List<UpdateUserPSG.Request>{ request });
            
            Test.stopTest();
            
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.areEqual(false, responses[0].success, 'Success should be false');
            Assert.isNotNull(responses[0].errorMessage, 'Error message should be populated');
        }
    }
    
    /**
     * @description Test updateUserPermissionSetGroup with blank user ID
     * Verifies that the method validates user ID parameter
     */
    @isTest
    static void testUpdateUserPermissionSetGroupWithBlankUserId() {
        User testOrgAdminUser = getTestOrgAdminUser();
        
        Test.startTest();
        System.runAs(testOrgAdminUser) {
            UpdateUserPSG.Request request = new UpdateUserPSG.Request();
            request.newPermissionSetGroupApiName = PSG_CLINICIAN;
            request.oldPermissionSetGroupApiName = PSG_ORG_ADMIN;
            request.userId = '';
            
            List<UpdateUserPSG.Response> responses = 
                UpdateUserPSG.updateUserPermissionSetGroup(new List<UpdateUserPSG.Request>{ request });
            
            Test.stopTest();
            
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.areEqual(false, responses[0].success, 'Success should be false');
            Assert.isNotNull(responses[0].errorMessage, 'Error message should be populated');
        }
    }
    
    /**
     * @description Test updateUserPermissionSetGroup with invalid user ID
     * Verifies that the method handles non-existent users appropriately
     */
    @isTest
    static void testUpdateUserPermissionSetGroupWithInvalidUserId() {
        User testOrgAdminUser = getTestOrgAdminUser();
        Id fakeUserId = FflibIdGenerator.generate(User.SObjectType);
        
        Test.startTest();
        System.runAs(testOrgAdminUser) {
            UpdateUserPSG.Request request = new UpdateUserPSG.Request();
            request.newPermissionSetGroupApiName = PSG_CLINICIAN;
            request.oldPermissionSetGroupApiName = PSG_ORG_ADMIN;
            request.userId = fakeUserId;
            
            List<UpdateUserPSG.Response> responses = 
                UpdateUserPSG.updateUserPermissionSetGroup(new List<UpdateUserPSG.Request>{ request });
            
            Test.stopTest();
            
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.areEqual(false, responses[0].success, 'Success should be false');
            Assert.isNull(responses[0].newPermissionSetAssignmentId, 'New assignment ID should be null');
            Assert.isNotNull(responses[0].errorMessage, 'Error message should be populated');
        }
    }
    
    /**
     * @description Test updateUserPermissionSetGroup with invalid new PSG
     * Verifies that the method handles non-existent permission set groups
     */
    @isTest
    static void testUpdateUserPermissionSetGroupWithInvalidNewPSG() {
        User testOrgAdminUser = getTestOrgAdminUser();
        
        Test.startTest();
        System.runAs(testOrgAdminUser) {
            UpdateUserPSG.Request request = new UpdateUserPSG.Request();
            request.newPermissionSetGroupApiName = 'NonExistentPSG';
            request.oldPermissionSetGroupApiName = PSG_ORG_ADMIN;
            request.userId = testOrgAdminUser.Id;
            
            List<UpdateUserPSG.Response> responses = 
                UpdateUserPSG.updateUserPermissionSetGroup(new List<UpdateUserPSG.Request>{ request });
            
            Test.stopTest();
            
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.areEqual(false, responses[0].success, 'Success should be false');
            Assert.isTrue(responses[0].errorMessage.contains('Error Updating Role'), 
                'Error message should indicate PSG not found');
        }
    }
    
    /**
     * @description Test updateUserPermissionSetGroup with invalid old PSG
     * Verifies that the method handles non-existent old permission set groups
     */
    @isTest
    static void testUpdateUserPermissionSetGroupWithInvalidOldPSG() {
        User testOrgAdminUser = getTestOrgAdminUser();
        
        Test.startTest();
        System.runAs(testOrgAdminUser) {
            UpdateUserPSG.Request request = new UpdateUserPSG.Request();
            request.newPermissionSetGroupApiName = PSG_CLINICIAN;
            request.oldPermissionSetGroupApiName = 'NonExistentPSG';
            request.userId = testOrgAdminUser.Id;
            
            List<UpdateUserPSG.Response> responses = 
                UpdateUserPSG.updateUserPermissionSetGroup(new List<UpdateUserPSG.Request>{ request });
            
            Test.stopTest();
            
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.areEqual(false, responses[0].success, 'Success should be false');
            Assert.isTrue(responses[0].errorMessage.contains('Error Updating Role'), 
                'Error message should indicate old PSG not found');
        }
    }
    
    /**
     * @description Test updateUserPermissionSetGroup with missing required parameters
     * Verifies that the method validates all required parameters before proceeding
     */
    @isTest
    static void testUpdateUserPermissionSetGroupWithMissingParams() {
        Test.startTest();
        
        UpdateUserPSG.Request request = new UpdateUserPSG.Request();
        // Intentionally leave out required parameters
        
        List<UpdateUserPSG.Response> responses = 
            UpdateUserPSG.updateUserPermissionSetGroup(new List<UpdateUserPSG.Request>{ request });
        
        Test.stopTest();
        
        Assert.areEqual(1, responses.size(), 'Should return one response');
        Assert.areEqual(false, responses[0].success, 'Success should be false');
        Assert.isTrue(responses[0].errorMessage.contains('Error Updating Role'), 
            'Error message should indicate missing parameters');
    }
    
    /**
     * @description Test updateUserPermissionSetGroup without existing assignment
     * Verifies that the method handles cases where old assignment doesn't exist
     */
    @isTest
    static void testUpdateUserPermissionSetGroupWithoutExistingAssignment() {
        User newUser = createOrgAdminTestUser(TEST_TENANT_ID, 'NewOrgAdmin', 'AdminConsoleOrganisationSetupAccess');
        
        Test.startTest();
        System.runAs(newUser) {
            UpdateUserPSG.Request request = new UpdateUserPSG.Request();
            request.newPermissionSetGroupApiName = PSG_CLINICIAN;
            request.oldPermissionSetGroupApiName = PSG_ORG_ADMIN;
            request.userId = newUser.Id;
            
            List<UpdateUserPSG.Response> responses = 
                UpdateUserPSG.updateUserPermissionSetGroup(new List<UpdateUserPSG.Request>{ request });
            
            Test.stopTest();
            
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.areEqual(false, responses[0].success, 'Success should be false without old assignment');
            Assert.isNull(responses[0].newPermissionSetAssignmentId, 'New assignment should be null');
            Assert.isNotNull(responses[0].errorMessage, 'Error message should be populated');
        }
    }
    
    /**********************************************************************************
     * @description UPDATE USER PSG TESTS - Bulk Operations
    ***********************************************************************************/
    
    /**
     * @description Test updateUserPermissionSetGroup with multiple requests
     * Verifies that the method handles bulk operations correctly
     */
    @isTest
    static void testUpdateUserPermissionSetGroupBulkOperations() {
        User testOrgAdminUser = getTestOrgAdminUser();
        User testClinicianUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID 
                AND LastName = :TEST_ACCOUNT_CLINICIAN_LASTNAME LIMIT 1];
        
        Test.startTest();
        System.runAs(testOrgAdminUser) {
            List<UpdateUserPSG.Request> requests = new List<UpdateUserPSG.Request>();
            
            // Request 1: Valid request (org admin to clinician)
            UpdateUserPSG.Request request1 = new UpdateUserPSG.Request();
            request1.newPermissionSetGroupApiName = PSG_CLINICIAN;
            request1.oldPermissionSetGroupApiName = PSG_ORG_ADMIN;
            request1.userId = testOrgAdminUser.Id;
            requests.add(request1);
            
            // Request 2: Valid request (clinician to org admin)
            UpdateUserPSG.Request request2 = new UpdateUserPSG.Request();
            request2.newPermissionSetGroupApiName = PSG_ORG_ADMIN;
            request2.oldPermissionSetGroupApiName = PSG_CLINICIAN;
            request2.userId = testClinicianUser.Id;
            requests.add(request2);
            
            List<UpdateUserPSG.Response> responses = 
                UpdateUserPSG.updateUserPermissionSetGroup(requests);
            
            Test.stopTest();
            
            Assert.areEqual(2, responses.size(), 'Should return two responses');
            Assert.areEqual(true, responses[0].success, 'First response should be successful');
            Assert.areEqual(true, responses[1].success, 'Second response should be successful');
        }
    }
    
    /**
     * @description Test updateUserPermissionSetGroup with mixed valid and invalid requests
     * Verifies that the method processes each request independently
     */
    @isTest
    static void testUpdateUserPermissionSetGroupMixedBulkOperations() {
        User testOrgAdminUser = getTestOrgAdminUser();
        Id fakeUserId = FflibIdGenerator.generate(User.SObjectType);
        
        Test.startTest();
        System.runAs(testOrgAdminUser) {
            List<UpdateUserPSG.Request> requests = new List<UpdateUserPSG.Request>();
            
            // Request 1: Valid request
            UpdateUserPSG.Request request1 = new UpdateUserPSG.Request();
            request1.newPermissionSetGroupApiName = PSG_CLINICIAN;
            request1.oldPermissionSetGroupApiName = PSG_ORG_ADMIN;
            request1.userId = testOrgAdminUser.Id;
            requests.add(request1);
            
            // Request 2: Invalid request (invalid user ID)
            UpdateUserPSG.Request request2 = new UpdateUserPSG.Request();
            request2.newPermissionSetGroupApiName = PSG_ORG_ADMIN;
            request2.oldPermissionSetGroupApiName = PSG_CLINICIAN;
            request2.userId = fakeUserId;
            requests.add(request2);
            
            List<UpdateUserPSG.Response> responses = 
                UpdateUserPSG.updateUserPermissionSetGroup(requests);
            
            Test.stopTest();
            
            Assert.areEqual(2, responses.size(), 'Should return two responses');
            Assert.areEqual(true, responses[0].success, 'First response should be successful');
            Assert.areEqual(false, responses[1].success, 'Second response should fail');
        }
    }
    
    /**********************************************************************************
     * @description UPDATE USER PSG TESTS - Exception Handling & Private Method Coverage
    ***********************************************************************************/
    
    /**
     * @description Test updateUserPermissionSetGroup exception handling
     * Verifies that all exception types are properly handled
     */
    @isTest
    static void testUpdateUserPermissionSetGroupExceptionHandling() {
        User testOrgAdminUser = getTestOrgAdminUser();
        
        Test.startTest();
        System.runAs(testOrgAdminUser) {
            UpdateUserPSG.Request request = new UpdateUserPSG.Request();
            request.newPermissionSetGroupApiName = null;
            request.oldPermissionSetGroupApiName = null;
            request.userId = null;
            
            List<UpdateUserPSG.Response> responses = 
                UpdateUserPSG.updateUserPermissionSetGroup(new List<UpdateUserPSG.Request>{ request });
            
            Test.stopTest();
            
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.areEqual(false, responses[0].success, 'Success should be false');
            Assert.isNotNull(responses[0].errorMessage, 'Error message should be populated');
            Assert.areEqual('Error Updating Role', responses[0].errorMessage, 'Should have generic error message');
        }
    }
    
    /**
     * @description Test deletePermissionSetAssignment with invalid ID to cover catch block
     * Verifies that the method handles DML exceptions appropriately
     */
    @isTest
    static void testDeletePermissionSetAssignmentCatchBlock() {
        User testOrgAdminUser = getTestOrgAdminUser();
        Id fakeAssignmentId = FflibIdGenerator.generate(PermissionSetAssignment.SObjectType);
        
        Test.startTest();
        System.runAs(testOrgAdminUser) {
            try {
                // Passing fake ID will cause delete to fail and hit the catch block
                UpdateUserPSG.deletePermissionSetAssignment(fakeAssignmentId, testOrgAdminUser.Id);
                Assert.fail('Should have thrown UpdateUserPSGException');
            } catch (UpdateUserPSG.UpdateUserPSGException e) {
                Assert.isTrue(e.getMessage().contains('Error deleting Permission Set Assignment'), 
                    'Exception message should indicate delete error');
            }
        }
        
        Test.stopTest();
    }
    
    /**
     * @description Test createPermissionSetAssignment with invalid parameters to cover catch block
     * Verifies that the method handles DML exceptions appropriately
     */
    @isTest
    static void testCreatePermissionSetAssignmentCatchBlock() {
        User testOrgAdminUser = getTestOrgAdminUser();
        Id fakePermissionSetGroupId = FflibIdGenerator.generate(PermissionSetGroup.SObjectType);
        
        Test.startTest();
        System.runAs(testOrgAdminUser) {
            try {
                // Passing fake PSG ID will cause insert to fail and hit the catch block
                String result = UpdateUserPSG.createPermissionSetAssignment(fakePermissionSetGroupId, testOrgAdminUser.Id);
                Assert.fail('Should have thrown UpdateUserPSGException'+ result);
            } catch (UpdateUserPSG.UpdateUserPSGException e) {
                Assert.isTrue(e.getMessage().contains('Error creating Permission Set Assignment'), 
                    'Exception message should indicate insert error');
            }
        }
        
        Test.stopTest();
    }
    
    /**
     * @description Test validateRequest with null request to cover catch block
     * Verifies that validation throws appropriate exception
     */
    @isTest
    static void testHandleExceptionMethod() {
        Test.startTest();
        
        UpdateUserPSG.Response response = new UpdateUserPSG.Response();
        Exception testException = new UpdateUserPSG.UpdateUserPSGException('Test exception message');
        
        UpdateUserPSG.handleException(response, testException, 'Test context');
        
        Assert.areEqual(false, response.success, 'Success should be false after exception handling');
        Assert.areEqual('Error Updating Role', response.errorMessage, 'Error message should be set');
        
        Test.stopTest();
    }
}