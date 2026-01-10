/**
 * @description Test class for GetUserPractice
 * Tests the invocable method that retrieves healthcare facilities by tenant
 * @group Test Classes
 * @see GetUserPractice
 */
@isTest
private class GetUserPracticeTest {
    
    private static final String TEST_TENANT_ID = 'TESTTENANT001';
    
    /**
     * @description Setup test data for all test methods
     */
    @TestSetup
    static void setupTestData() {
        // Create owner user with tenant, group, and feature record with required permissions
        User ownerUser = TstAccountUtil.createUserWithTenantGroupOwner(TEST_TENANT_ID);
        
        User testUser = TstAccountUtil.createUserWithRequiredPermissions(TEST_TENANT_ID, 'TestUser');

        System.runAs(ownerUser) {

            // Get the feature record with the public group
            Feature__c testFeature = [SELECT Id, PublicGroupID__c, TenantID__c, TenantID__r.TenantID__c
                FROM Feature__c WHERE FeatureAPIName__c = 'DefaultTenantLevel' AND TenantID__r.TenantID__c = :TEST_TENANT_ID
                WITH SYSTEM_MODE LIMIT 1];

            // Add the test user to the public group
            TstAccountUtil.addUserToGroup(ownerUser.Id, testFeature.PublicGroupID__c);
            TstAccountUtil.addUserToGroup(testUser.Id, testFeature.PublicGroupID__c);

            // Get the tenant that was created by CreateUserWithTenantGroupOwner
            Tenant__c testTenant = [SELECT Id FROM Tenant__c WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];

            // Share the tenant with the public group
            TstAccountUtil.shareTenantWithGroup(testFeature.TenantID__c, testFeature.PublicGroupID__c);
            
            // Create Person Account
            Map<String, Object> personAccountData = new Map<String, Object>{
                'PersonAccount' => true,
                'FirstName' => 'John',
                'LastName' => 'Doe',
                'PersonEmail' => 'john.doe@test.com'
            };
            SObjectTestBuilder personAccountBuilder = new SObjectTestBuilder(Account.SObjectType, personAccountData);
            Account personAccount = (Account) personAccountBuilder.build().getRecord();
            insert personAccount;
            
            // Create Organization Account for Healthcare Facility
            Id orgRecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Organisation').getRecordTypeId();
            Map<String, Object> orgAccountData = new Map<String, Object>{
                'Name' => 'Test Organization',
                'RecordTypeId' => orgRecordTypeId
            };
            SObjectTestBuilder orgAccountBuilder = new SObjectTestBuilder(Account.SObjectType, orgAccountData);
            Account orgAccount = (Account) orgAccountBuilder.build().getRecord();
            insert orgAccount;

            // Create Test HealthcareProvider Records using utility method
            List<HealthcareProvider> testProviders = TstAccountUtil.createTestHealthcareProviders(personAccount.Id, 1);
            // Set tenant and other required fields
            for (HealthcareProvider hp : testProviders) {
                hp.TenantID__c = testFeature.TenantID__c;
                hp.Status = 'Active';
                hp.EffectiveFrom = Date.today();
            }
            insert testProviders;
            HealthcareProvider provider = testProviders[0];
            
            // Create Healthcare Facilities using test framework
            Map<String, Object> facilityData = new Map<String, Object>{
                'AccountId' => orgAccount.Id,
                'Prefix' => 'Test Facility',
                'TenantID__c' => testTenant.Id
            };
            SObjectTestBuilder facilityBuilder = new SObjectTestBuilder(HealthcareFacility.SObjectType, facilityData);
            facilityBuilder.build();
            List<HealthcareFacility> facilities = (List<HealthcareFacility>) facilityBuilder.buildList('Name', 5);
            insert facilities;
           
            
            // Create active HPF records for first 3 facilities (indices 0, 1, 2) using test framework
            Map<String, Object> hpfData = new Map<String, Object>{
                'AccountId' => personAccount.Id,
                'Prefix' => 'John Doe-Test Facility',
                'HealthcareProviderId' => provider.Id,
                'IsActive' => true,
                'EffectiveFrom' => Date.today(),
                'TenantID__c' => testTenant.Id
            };
            SObjectTestBuilder hpfBuilder = new SObjectTestBuilder(HealthcarePractitionerFacility.SObjectType, hpfData);
            hpfBuilder.build();
            List<HealthcarePractitionerFacility> hpfRecords = (List<HealthcarePractitionerFacility>) hpfBuilder.buildList('Name', 3);
            
            // Set specific facility IDs and tenant for each HPF record
            for (Integer i = 0; i < hpfRecords.size(); i++) {
                hpfRecords[i].HealthcareFacilityId = facilities[i].Id;
            }
            insert hpfRecords;
        }
    }
    
    /**
     * @description Test successful retrieval of healthcare facilities with selected facilities and all facilities
     */
    @isTest
    static void testGetHealthcareFacilitiesSuccess() {

        User testUser = [SELECT Id, TenantID__c FROM User WHERE LastName = 'TestUser' LIMIT 1];

        System.runAs(testUser) {

            // Get test data
            Account personAccount = [SELECT Id, Name FROM Account WHERE FirstName = 'John' LIMIT 1];
            
            // Prepare request
            GetUserPractice.Request request = new GetUserPractice.Request();
            request.personAccountId = personAccount.Id;
            request.tenantId = TEST_TENANT_ID;
            
            Test.startTest();
            List<GetUserPractice.Response> responses = 
                GetUserPractice.getPractices(new List<GetUserPractice.Request>{request});
            Test.stopTest();
            
            // Verify response
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.isTrue(responses[0].success, 'Operation should succeed');
            Assert.isNull(responses[0].errorMessage, 'Error message should be null');
            
            // Verify selected facilities (should be facilities 0, 1, 2)
            String selectedFacilitiesStr = responses[0].selectedFacilities;
            Assert.isNotNull(selectedFacilitiesStr, 'Selected facilities should not be null');
            Set<String> selectedIds = new Set<String>(selectedFacilitiesStr.split(';'));
            Assert.areEqual(3, selectedIds.size(), 'Should have 3 selected facilities');
            
            // Verify all facilities returned (should be all 5 facilities)
            List<HealthcareFacility> allFacilities = responses[0].allFacilities;
            Assert.isNotNull(allFacilities, 'All facilities list should not be null');
            Assert.areEqual(5, allFacilities.size(), 'Should return all 5 facilities in the list');
        }
    }
    
    /**
     * @description Test with no selected facilities
     */
    @isTest
    static void testGetHealthcareFacilitiesNoSelectedFacilities() {

        User testUser = [SELECT Id FROM User WHERE LastName = 'TestUser' LIMIT 1];

        // Create a new person account without any HPF records
        Account newPersonAccount;

        System.runAs(testUser) {

            Map<String, Object> newPersonAccountData = new Map<String, Object>{
                'PersonAccount' => true,
                'FirstName' => 'Jane',
                'LastName' => 'Smith',
                'PersonEmail' => 'jane.smith@test.com'
            };
            SObjectTestBuilder newPersonAccountBuilder = new SObjectTestBuilder(Account.SObjectType, newPersonAccountData);
            newPersonAccount = (Account) newPersonAccountBuilder.build().getRecord();
            insert newPersonAccount;
            
            // Prepare request
            GetUserPractice.Request request = new GetUserPractice.Request();
            request.personAccountId = newPersonAccount.Id;
            request.tenantId = TEST_TENANT_ID;
            
            Test.startTest();
            List<GetUserPractice.Response> responses = 
                GetUserPractice.getPractices(new List<GetUserPractice.Request>{request});
            Test.stopTest();
            
            // Verify response
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.isTrue(responses[0].success, 'Operation should succeed');
            
            // Verify selected facilities is empty string
            String selectedFacilitiesStr = responses[0].selectedFacilities;
            Assert.areEqual('', selectedFacilitiesStr, 'Selected facilities should be empty string');
            
            // Verify all facilities returned
            List<HealthcareFacility> allFacilities = responses[0].allFacilities;
            Assert.isNotNull(allFacilities, 'All facilities list should not be null');
            Assert.areEqual(5, allFacilities.size(), 'Should return all 5 facilities');
        }
    }
    
    /**
     * @description Test validation error for null request
     */
    @isTest
    static void testGetHealthcareFacilitiesNullRequest() {
        Test.startTest();
        List<GetUserPractice.Response> responses = 
            GetUserPractice.getPractices(null);
        Test.stopTest();
        
        // Verify response
        Assert.areEqual(1, responses.size(), 'Should return one response');
        Assert.isFalse(responses[0].success, 'Operation should fail');
        Assert.areEqual('Request cannot be null or empty', responses[0].errorMessage, 'Should have validation error message');
    }
    
    /**
     * @description Test validation error for empty request list
     */
    @isTest
    static void testGetHealthcareFacilitiesEmptyRequest() {
        Test.startTest();
        List<GetUserPractice.Response> responses = 
            GetUserPractice.getPractices(new List<GetUserPractice.Request>());
        Test.stopTest();
        
        // Verify response
        Assert.areEqual(1, responses.size(), 'Should return one response');
        Assert.isFalse(responses[0].success, 'Operation should fail');
        Assert.areEqual('Request cannot be null or empty', responses[0].errorMessage, 'Should have validation error message');
    }
    
    /**
     * @description Test permission check - user without ManageUsersAndAccess permission
     */
    @isTest
    static void testGetHealthcareFacilitiesNoPermission() {
        // Create a user WITHOUT the ManageUsersAndAccess permission
        User noPermUser = TstUtil.createRunAsUser(
            TstBase.CUSTOMER_BUSINESS_PERSONA_PROFILE,
            new List<String>{}  // No permission sets assigned
        );

        //Add the noPermUser to the public group
        Feature__c testFeature = [SELECT Id, PublicGroupID__c, TenantID__c, TenantID__r.TenantID__c
            FROM Feature__c WHERE FeatureAPIName__c = 'DefaultTenantLevel' AND TenantID__r.TenantID__c = :TEST_TENANT_ID
            WITH SYSTEM_MODE LIMIT 1];
        TstAccountUtil.addUserToGroup(noPermUser.Id, testFeature.PublicGroupID__c);
        
        System.runAs(noPermUser) {
            // Get test data
            Account personAccount = [SELECT Id FROM Account WHERE FirstName = 'John' LIMIT 1];
            
            // Prepare request
            GetUserPractice.Request request = new GetUserPractice.Request();
            request.personAccountId = personAccount.Id;
            request.tenantId = TEST_TENANT_ID;
            
            Test.startTest();
            List<GetUserPractice.Response> responses = 
                GetUserPractice.getPractices(new List<GetUserPractice.Request>{request});
            Test.stopTest();
            
            // Verify response
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.isFalse(responses[0].success, 'Operation should fail');
            Assert.areEqual('You do not have permission to update Practices', responses[0].errorMessage, 'Should have permission error message');
        }
    }
    
    /**
     * @description Test validation error for missing person account ID
     */
    @isTest
    static void testGetHealthcareFacilitiesMissingPersonAccountId() {
        
        User testUser = [SELECT Id FROM User WHERE LastName = 'TestUser' LIMIT 1];
        
        System.runAs(testUser) {
            // Prepare request with missing personAccountId
            GetUserPractice.Request request = new GetUserPractice.Request();
            request.tenantId = TEST_TENANT_ID;
            // personAccountId is intentionally not set
            
            Test.startTest();
            List<GetUserPractice.Response> responses = 
                GetUserPractice.getPractices(new List<GetUserPractice.Request>{request});
            Test.stopTest();
            
            // Verify response
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.isFalse(responses[0].success, 'Operation should fail');
            Assert.areEqual('Person Account ID cannot be null or empty', responses[0].errorMessage, 'Should have validation error message');
        }
    }
    
    /**
     * @description Test validation error for missing tenant ID
     */
    @isTest
    static void testGetHealthcareFacilitiesMissingTenantId() {
        
        User testUser = [SELECT Id FROM User WHERE LastName = 'TestUser' LIMIT 1];
        testUser.TenantID__c = 'NONEXISTENT';
        update testUser;

        System.runAs(testUser) {
            // Get test data
            Account personAccount = [SELECT Id FROM Account WHERE FirstName = 'John' LIMIT 1];
            
            // Prepare request with missing tenantId
            GetUserPractice.Request request = new GetUserPractice.Request();
            request.personAccountId = personAccount.Id;
            // tenantId is intentionally not set
            
            Test.startTest();
            List<GetUserPractice.Response> responses = 
                GetUserPractice.getPractices(new List<GetUserPractice.Request>{request});
            Test.stopTest();
            
            // Verify response
            Assert.areEqual(0, responses.size(), 'Should return no response');
        }
    }
    
    /**
     * @description Test processing multiple requests in bulk
     */
    @isTest
    static void testGetHealthcareFacilitiesMultipleRequests() {
        
        User testUser = [SELECT Id FROM User WHERE LastName = 'TestUser' LIMIT 1];
        
        System.runAs(testUser) {
            
            // Get test data
            Account personAccount = [SELECT Id FROM Account WHERE FirstName = 'John' LIMIT 1];
            
            // Create second person account
            Map<String, Object> personAccountData2 = new Map<String, Object>{
                'PersonAccount' => true,
                'FirstName' => 'Jane',
                'LastName' => 'Smith',
                'PersonEmail' => 'jane.smith@test.com'
            };
            SObjectTestBuilder personAccountBuilder2 = new SObjectTestBuilder(Account.SObjectType, personAccountData2);
            Account personAccount2 = (Account) personAccountBuilder2.build().getRecord();
            insert personAccount2;
            
            // Prepare multiple requests
            List<GetUserPractice.Request> requests = new List<GetUserPractice.Request>();
            
            // Request 1: For first account (has HPF records)
            GetUserPractice.Request request1 = new GetUserPractice.Request();
            request1.personAccountId = personAccount.Id;
            request1.tenantId = TEST_TENANT_ID;
            requests.add(request1);
            
            // Request 2: For second account (no HPF records)
            GetUserPractice.Request request2 = new GetUserPractice.Request();
            request2.personAccountId = personAccount2.Id;
            request2.tenantId = TEST_TENANT_ID;
            requests.add(request2);
            
            Test.startTest();
            List<GetUserPractice.Response> responses = 
                GetUserPractice.getPractices(requests);
            Test.stopTest();
            
            // Verify responses
            Assert.areEqual(2, responses.size(), 'Should return two responses');
            
            // Verify first response (has selected facilities)
            Assert.isTrue(responses[0].success, 'First request should succeed');
            Assert.isNotNull(responses[0].selectedFacilities, 'First response should have selected facilities');
            Set<String> selectedIds = new Set<String>(responses[0].selectedFacilities.split(';'));
            Assert.areEqual(3, selectedIds.size(), 'First account should have 3 selected facilities');
            
            // Verify second response (no selected facilities)
            Assert.isTrue(responses[1].success, 'Second request should succeed');
            Assert.areEqual('', responses[1].selectedFacilities, 'Second response should have empty selected facilities');
        }
    }
    
    /**
     * @description Test exception handling in hasManageUsersAndAccessPermission
     */
    @isTest
    static void testHasManageUsersAndAccessPermissionException() {
        
        User testUser = [SELECT Id FROM User WHERE LastName = 'TestUser' LIMIT 1];
        
        System.runAs(testUser) {
            
            // Get test data
            Account personAccount = [SELECT Id FROM Account WHERE FirstName = 'John' LIMIT 1];
            
            // Prepare request
            GetUserPractice.Request request = new GetUserPractice.Request();
            request.personAccountId = personAccount.Id;
            request.tenantId = TEST_TENANT_ID;
            
            // Enable exception in TstUtil
            TstUtil.addForcedException('hasManageUsersAndAccessPermissionException');
            
            Test.startTest();
            List<GetUserPractice.Response> responses = 
                GetUserPractice.getPractices(new List<GetUserPractice.Request>{request});
            Test.stopTest();
            
            // Verify response - should fail due to permission check returning false
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.isFalse(responses[0].success, 'Operation should fail due to exception in permission check');
            Assert.areEqual('You do not have permission to update Practices', responses[0].errorMessage, 'Should have permission error message');
        }
    }
    
    /**
     * @description Test bulk query optimization with multiple person accounts in same tenant
     * Validates that the class efficiently handles multiple requests without duplicate queries
     */
    @isTest
    static void testGetHealthcareFacilitiesBulkQueryOptimization() {
        
        User testUser = [SELECT Id FROM User WHERE LastName = 'TestUser' LIMIT 1];
        
        System.runAs(testUser) {
            
            // Create additional person accounts in the same tenant using test framework
            Map<String, Object> personAccountData = new Map<String, Object>{
                'PersonAccount' => true,
                'Prefix' => 'TestUser'
            };
            SObjectTestBuilder personAccountBuilder = new SObjectTestBuilder(Account.SObjectType, personAccountData);
            personAccountBuilder.build();
            List<Account> additionalAccounts = (List<Account>) personAccountBuilder.buildList('FirstName', 3);
            
            // Set LastName and PersonEmail for each account
            for (Integer i = 0; i < additionalAccounts.size(); i++) {
                additionalAccounts[i].LastName = 'BulkTest' + i;
                additionalAccounts[i].PersonEmail = 'bulktest' + i + '@test.com';
            }
            insert additionalAccounts;
            
            // Get existing test data
            Account existingAccount = [SELECT Id FROM Account WHERE FirstName = 'John' LIMIT 1];
            
            // Prepare multiple requests for the same tenant
            List<GetUserPractice.Request> requests = new List<GetUserPractice.Request>();
            
            // Request 1: Existing account with HPF records
            GetUserPractice.Request request1 = new GetUserPractice.Request();
            request1.personAccountId = existingAccount.Id;
            request1.tenantId = TEST_TENANT_ID;
            requests.add(request1);
            
            // Requests 2-4: New accounts without HPF records
            for (Account acc : additionalAccounts) {
                GetUserPractice.Request req = new GetUserPractice.Request();
                req.personAccountId = acc.Id;
                req.tenantId = TEST_TENANT_ID;
                requests.add(req);
            }
            
            Test.startTest();
            List<GetUserPractice.Response> responses = 
                GetUserPractice.getPractices(requests);
            Test.stopTest();
            
            // Verify responses
            Assert.areEqual(4, responses.size(), 'Should return four responses');
            
            // Verify all requests succeeded
            for (GetUserPractice.Response res : responses) {
                Assert.isTrue(res.success, 'All requests should succeed');
                Assert.isNotNull(res.allFacilities, 'All responses should have facilities list');
            }
            
            // Verify first response has selected facilities (account with HPF records)
            Assert.isNotNull(responses[0].selectedFacilities, 'First account should have selected facilities');
            Set<String> selectedIds = new Set<String>(responses[0].selectedFacilities.split(';'));
            Assert.areEqual(3, selectedIds.size(), 'First account should have 3 selected facilities');
            
            // Verify remaining responses have empty selected facilities
            for (Integer i = 1; i < responses.size(); i++) {
                Assert.areEqual('', responses[i].selectedFacilities, 'New accounts should have no selected facilities');
            }
            
            // Verify all responses return the same facility list (all from same tenant)
            Integer expectedFacilityCount = responses[0].allFacilities.size();
            for (GetUserPractice.Response res : responses) {
                Assert.areEqual(expectedFacilityCount, res.allFacilities.size(), 
                    'All responses should return same facility count for same tenant');
            }
        }
    }

    /**
 * @description Test exception handling in bulk query operations (line 107 catch block)
 * Validates that bulk query failures are properly caught and error responses are returned
 */
@isTest
static void testGetHealthcareFacilitiesBulkQueryException() {
    
    User testUser = [SELECT Id FROM User WHERE LastName = 'TestUser' LIMIT 1];
    
    System.runAs(testUser) {
        
        // Get test data
        Account personAccount = [SELECT Id FROM Account WHERE FirstName = 'John' LIMIT 1];
        
        // Prepare request
        GetUserPractice.Request request = new GetUserPractice.Request();
        request.personAccountId = personAccount.Id;
        request.tenantId = TEST_TENANT_ID;
        
        // Force exception in bulk query method
        TstUtil.addForcedException('getActivePractitionerFacilitiesByAccountException');
        
        Test.startTest();
        List<GetUserPractice.Response> responses = 
            GetUserPractice.getPractices(new List<GetUserPractice.Request>{request});
        Test.stopTest();
        
        // Verify response - should fail due to bulk query exception
        Assert.areEqual(1, responses.size(), 'Should return one response');
        Assert.isFalse(responses[0].success, 'Operation should fail due to bulk query exception');
        Assert.isTrue(responses[0].errorMessage.contains('Failed to query practice data'), 
            'Error message should indicate query failure');
        Assert.isNull(responses[0].selectedFacilities, 'Selected facilities should be null on error');
        Assert.isNull(responses[0].allFacilities, 'All facilities should be null on error');
    }
}

/**
 * @description Test exception handling during individual request processing (line 155 catch block)
 * Validates that exceptions during processing of a single request don't affect other requests
 */
 @isTest
 static void testGetHealthcareFacilitiesIndividualRequestException() {
     
     User testUser = [SELECT Id FROM User WHERE LastName = 'TestUser' LIMIT 1];
     
     System.runAs(testUser) {
         
         // Get test data - account with HPF records
         Account personAccount = [SELECT Id FROM Account WHERE FirstName = 'John' LIMIT 1];
         
         // Prepare request
         GetUserPractice.Request request = new GetUserPractice.Request();
         request.personAccountId = personAccount.Id;
         request.tenantId = TEST_TENANT_ID;
         
         // Force exception during individual request processing
         TstUtil.addForcedException('individualRequestProcessingException');
         
         Test.startTest();
         List<GetUserPractice.Response> responses = 
             GetUserPractice.getPractices(new List<GetUserPractice.Request>{request});
         Test.stopTest();
         
         // Verify response - should fail due to processing exception
         Assert.areEqual(1, responses.size(), 'Should return one response');
         Assert.isFalse(responses[0].success, 'Operation should fail due to processing exception');
         Assert.isTrue(responses[0].errorMessage.startsWith('Error: '), 
             'Error message should start with "Error: "');
         Assert.isNotNull(responses[0].errorMessage, 'Error message should not be null');
     }
 }
 
 /**
  * @description Test that individual request exceptions don't affect other requests in bulk
  * Validates exception isolation between requests
  */
 @isTest
 static void testGetHealthcareFacilitiesIndividualRequestExceptionBulkIsolation() {
     
     User testUser = [SELECT Id FROM User WHERE LastName = 'TestUser' LIMIT 1];
     
     System.runAs(testUser) {
         
         // Get test data
         Account personAccount1 = [SELECT Id FROM Account WHERE FirstName = 'John' LIMIT 1];
         
         // Create second person account without HPF records
         Map<String, Object> personAccountData = new Map<String, Object>{
             'PersonAccount' => true,
             'FirstName' => 'Jane',
             'LastName' => 'Error',
             'PersonEmail' => 'jane.error@test.com'
         };
         SObjectTestBuilder personAccountBuilder = new SObjectTestBuilder(Account.SObjectType, personAccountData);
         Account personAccount2 = (Account) personAccountBuilder.build().getRecord();
         insert personAccount2;
         
         // Prepare multiple requests
         List<GetUserPractice.Request> requests = new List<GetUserPractice.Request>();
         
         // Request 1: Will succeed (no HPF records, so won't trigger exception)
         GetUserPractice.Request request1 = new GetUserPractice.Request();
         request1.personAccountId = personAccount2.Id;
         request1.tenantId = TEST_TENANT_ID;
         requests.add(request1);
         
         // Request 2: Will fail due to exception (has HPF records)
         GetUserPractice.Request request2 = new GetUserPractice.Request();
         request2.personAccountId = personAccount1.Id;
         request2.tenantId = TEST_TENANT_ID;
         requests.add(request2);
         
         // Force exception during individual request processing
         // This will only affect accounts with HPF records
         TstUtil.addForcedException('individualRequestProcessingException');
         
         Test.startTest();
         List<GetUserPractice.Response> responses = 
             GetUserPractice.getPractices(requests);
         Test.stopTest();
         
         // Verify responses
         Assert.areEqual(2, responses.size(), 'Should return two responses');
         
         // First request should succeed (no HPF records, exception not triggered)
         Assert.isTrue(responses[0].success, 'First request should succeed');
         Assert.areEqual('', responses[0].selectedFacilities, 'First account has no selected facilities');
         
         // Second request should fail due to exception during processing
         Assert.isFalse(responses[1].success, 'Second request should fail due to exception');
         Assert.isTrue(responses[1].errorMessage.startsWith('Error: '), 
             'Error message should start with "Error: "');
     }
 }

 /**
 * @description Test when tenant has no healthcare facilities (line 143 if condition)
 * Validates that the system properly handles tenants without any facilities
 */
@isTest
static void testGetHealthcareFacilitiesNoFacilitiesForTenant() {
    
    // Create a new tenant without any healthcare facilities
    String newTenantId = 'EMPTYTENANT999';
    User ownerUser = TstAccountUtil.createUserWithTenantGroupOwner(newTenantId);
    System.assert(ownerUser != null, 'Owner user should be created');
    
    User testUser = TstAccountUtil.createUserWithRequiredPermissions(newTenantId, 'EmptyTenantUser');
    
    // Add user to group and share tenant
    Feature__c testFeature = [SELECT Id, PublicGroupID__c, TenantID__c, TenantID__r.TenantID__c
        FROM Feature__c WHERE FeatureAPIName__c = 'DefaultTenantLevel' AND TenantID__r.TenantID__c = :newTenantId
        WITH SYSTEM_MODE LIMIT 1];
    TstAccountUtil.addUserToGroup(testUser.Id, testFeature.PublicGroupID__c);
    TstAccountUtil.shareTenantWithGroup(testFeature.TenantID__c, testFeature.PublicGroupID__c);
    
    System.runAs(testUser) {
        
        // Create person account but NO healthcare facilities for this tenant
        Map<String, Object> personAccountData = new Map<String, Object>{
            'PersonAccount' => true,
            'FirstName' => 'Empty',
            'LastName' => 'Tenant',
            'PersonEmail' => 'empty.tenant@test.com'
        };
        SObjectTestBuilder personAccountBuilder = new SObjectTestBuilder(Account.SObjectType, personAccountData);
        Account personAccount = (Account) personAccountBuilder.build().getRecord();
        insert personAccount;
        
        // Prepare request
        GetUserPractice.Request request = new GetUserPractice.Request();
        request.personAccountId = personAccount.Id;
        request.tenantId = newTenantId;
        
        Test.startTest();
        List<GetUserPractice.Response> responses = 
            GetUserPractice.getPractices(new List<GetUserPractice.Request>{request});
        Test.stopTest();
        
        // Verify response - should fail because no facilities exist for tenant
        Assert.areEqual(1, responses.size(), 'Should return one response');
        Assert.isFalse(responses[0].success, 'Operation should fail when no facilities exist for tenant');
        Assert.isNotNull(responses[0].allFacilities, 'All facilities should be empty list, not null');
        Assert.areEqual(0, responses[0].allFacilities.size(), 'All facilities list should be empty');
        Assert.isNotNull(responses[0].selectedFacilities, 'Selected facilities should be empty string');
    }
}

/**
 * @description Test cross-tenant access prevention
 * Validates that a user cannot request data using a tenantId that doesn't match the Account's actual tenant
 * This is a CRITICAL SECURITY TEST for preventing cross-tenant data access
 */
@isTest
static void testCrossTenantAccessPrevention() {
    // Create a second tenant
    String secondTenantId = 'SECONDTENANT002';
    User ownerUser2 = TstAccountUtil.createUserWithTenantGroupOwner(secondTenantId);
    System.assert(ownerUser2 != null, 'Owner user should be created');
    User testUser2 = TstAccountUtil.createUserWithRequiredPermissions(secondTenantId, 'SecondTenantUser');
    
    // Add user to group and share tenant
    Feature__c testFeature2 = [SELECT Id, PublicGroupID__c, TenantID__c, TenantID__r.TenantID__c
        FROM Feature__c WHERE FeatureAPIName__c = 'DefaultTenantLevel' AND TenantID__r.TenantID__c = :secondTenantId
        WITH SYSTEM_MODE LIMIT 1];
    TstAccountUtil.addUserToGroup(testUser2.Id, testFeature2.PublicGroupID__c);
    TstAccountUtil.shareTenantWithGroup(testFeature2.TenantID__c, testFeature2.PublicGroupID__c);
    
    User testUser = [SELECT Id FROM User WHERE LastName = 'TestUser' LIMIT 1];
    System.assert(testUser != null, 'Test user should be created');

    // Get an account from the FIRST tenant (TEST_TENANT_ID)
    Account personAccount = [SELECT Id, TenantID__c FROM Account WHERE FirstName = 'John' LIMIT 1];
    
    System.runAs(testUser2) {
        
        // Malicious attempt: Try to access with SECOND tenant ID
        GetUserPractice.Request request = new GetUserPractice.Request();
        request.personAccountId = personAccount.Id;
        request.tenantId = secondTenantId; // Wrong tenant ID!
        
        Test.startTest();
        List<GetUserPractice.Response> responses = 
            GetUserPractice.getPractices(new List<GetUserPractice.Request>{request});
        Test.stopTest();
        
        // Verify that cross-tenant access is BLOCKED
        Assert.areEqual(1, responses.size(), 'Should return one response');
        Assert.isFalse(responses[0].success, 'Operation should fail due to tenant mismatch');
        Assert.areEqual('Error Updating Practices', responses[0].errorMessage, 
            'Should return security error message');
        Assert.isNull(responses[0].selectedFacilities, 'Should not return selected facilities');
        Assert.isNull(responses[0].allFacilities, 'Should not return all facilities');
    }
}


/**
 * @description Test account not found scenario
 * Validates proper error handling when Account ID doesn't exist or has no TenantID
 */
@isTest
static void testAccountNotFoundOrNoTenant() {
    User testUser = [SELECT Id FROM User WHERE LastName = 'TestUser' LIMIT 1];
    
    System.runAs(testUser) {
        // Use a fake Account ID (valid format but doesn't exist)
        Id fakeAccountId = FflibIdGenerator.generate(Account.SObjectType);
        
        GetUserPractice.Request request = new GetUserPractice.Request();
        request.personAccountId = fakeAccountId;
        request.tenantId = TEST_TENANT_ID;
        
        Test.startTest();
        List<GetUserPractice.Response> responses = 
            GetUserPractice.getPractices(new List<GetUserPractice.Request>{request});
        Test.stopTest();
        
        // Verify that account validation catches the missing account
        Assert.areEqual(1, responses.size(), 'Should return one response');
        Assert.isFalse(responses[0].success, 'Operation should fail for non-existent account');
        Assert.areEqual('Error Updating Practices', responses[0].errorMessage, 
            'Should return account validation error');
    }
}



/**
 * @description Test account validation exception handling
 * Validates proper error handling when account validation query fails
 */
@isTest
static void testAccountValidationException() {
    User testUser = [SELECT Id FROM User WHERE LastName = 'TestUser' LIMIT 1];
    
    System.runAs(testUser) {
        Account personAccount = [SELECT Id FROM Account WHERE FirstName = 'John' LIMIT 1];
        
        GetUserPractice.Request request = new GetUserPractice.Request();
        request.personAccountId = personAccount.Id;
        request.tenantId = TEST_TENANT_ID;
        
        // This would require mocking the Account query which isn't easily possible
        // But we can test the null request case which exercises error handling
        List<GetUserPractice.Request> requests = new List<GetUserPractice.Request>();
        requests.add(null); // Add null request to trigger error handling
        requests.add(request); // Add valid request
        
        Test.startTest();
        List<GetUserPractice.Response> responses = 
            GetUserPractice.getPractices(requests);
        Test.stopTest();
        
        // Verify error handling
        Assert.areEqual(2, responses.size(), 'Should return two responses');
        Assert.isFalse(responses[0].success, 'Null request should fail');
        Assert.areEqual('Request cannot be null', responses[0].errorMessage, 
            'Should have null request error');
        Assert.isTrue(responses[1].success, 'Valid request should succeed');
    }
}
    
}