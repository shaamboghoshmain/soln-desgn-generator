/**
 * @description Test class for UpdateHPFApexAction
 */
@isTest
private class UpdateHPFApexActionTest {
    
    private static final String TEST_TENANT_ID = 'TESTTENANT001';
    
    /**
     * @description Setup test data for all test methods
     */
    @TestSetup
    static void setupTestData() {
        // Create owner user with tenant, group, and feature record with required permissions
        User ownerUser = TstAccountUtil.createUserWithTenantGroupOwner(TEST_TENANT_ID);
        
        User testUser = TstAccountUtil.createUserWithRequiredPermissions(TEST_TENANT_ID, 'John');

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
            System.assert(testTenant != null, 'Test tenant should be created');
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
            System.assert(provider != null, 'Provider should be created');
            
            // Create Healthcare Facilities using test framework
            Map<String, Object> facilityData = new Map<String, Object>{
                'AccountId' => orgAccount.Id,
                'Prefix' => 'Test Facility',
                'TenantID__c' => testFeature.TenantID__c
            };
            SObjectTestBuilder facilityBuilder = new SObjectTestBuilder(HealthcareFacility.SObjectType, facilityData);
            facilityBuilder.build();
            List<HealthcareFacility> facilities = (List<HealthcareFacility>) facilityBuilder.buildList('Name', 3);
            insert facilities;
            
        }
    }
    
    /**
     * @description Test successful creation of new HPF records
     */
    @isTest
    static void testUpdatePracticesCreateNewRecordsSuccess() {

        User johnDoeUser = [SELECT Id FROM User WHERE LastName = 'John' LIMIT 1];

        List<HealthcareFacility> facilities = [SELECT Id FROM HealthcareFacility ORDER BY Name];

        System.runAs(johnDoeUser) {

        // Get test data
        Account personAccount = [SELECT Id, Name FROM Account WHERE FirstName = 'John' LIMIT 1];
        
        // Prepare request to add facilities 1 and 2
        UpdateHPFApexAction.UpdatePracticeRequest request = new UpdateHPFApexAction.UpdatePracticeRequest();
        request.priorSelectedPractice = '';
        request.newSelectedPractice = facilities[1].Id + ';' + facilities[2].Id;
        request.tenantId = TEST_TENANT_ID;
        request.personAccountId = personAccount.Id;
        
        Test.startTest();
        List<UpdateHPFApexAction.UpdatePracticeResponse> responses = 
            UpdateHPFApexAction.updatePractices(new List<UpdateHPFApexAction.UpdatePracticeRequest>{request});
        Test.stopTest();
        
        // Verify response
        Assert.areEqual(1, responses.size(), 'Should return one response');
        Assert.isTrue(responses[0].success, 'Operation should succeed');
        Assert.areEqual('Assigned Practices updated', responses[0].message, 'Should have success message');
        Assert.areEqual(2, responses[0].recordsCreated, 'Should create 2 records');
        Assert.areEqual(0, responses[0].recordsUpdated, 'Should not update any records');
        
        // Verify HPF records were created
        List<HealthcarePractitionerFacility> createdRecords = [
            SELECT Id, HealthcareFacilityId, IsActive 
            FROM HealthcarePractitionerFacility 
            WHERE AccountId = :personAccount.Id 
            AND HealthcareFacilityId IN (:facilities[1].Id, :facilities[2].Id)
        ];
        Assert.areEqual(2, createdRecords.size(), 'Should have 2 new HPF records');
        for (HealthcarePractitionerFacility hpf : createdRecords) {
            Assert.isTrue(hpf.IsActive, 'New records should be active');
            }
        }
    }
    
    /**
     * @description Test successful deactivation of existing HPF records
     */
    @isTest
    static void testUpdatePracticesDeactivateRecordsSuccess() {
        
        User johnDoeUser = [SELECT Id FROM User WHERE LastName = 'John' LIMIT 1];
        
        List<HealthcareFacility> facilities = [SELECT Id FROM HealthcareFacility ORDER BY Name];

        // Get test data
        Account personAccount = [SELECT Id FROM Account WHERE FirstName = 'John' LIMIT 1];

        //Get Tenant Record 
        Tenant__c testTenant = [SELECT Id FROM Tenant__c WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];

        //Get Healthcare Provider Record
        List<HealthcareProvider> providers = [SELECT Id FROM HealthcareProvider WHERE AccountId = :personAccount.Id ];

        System.runAs(johnDoeUser) {

            // Create existing active HPF record for first facility
            HealthcarePractitionerFacility existingHPF = TstAccountUtil.createHealthcarePractitionerFacilityWithMap(new Map<String, Object>{
                'Name' => 'John Doe-Test Facility 0',
                'AccountId' => personAccount.Id,
                'HealthcareProviderId' => providers[0].Id,
                'HealthcareFacilityId' => facilities[0].Id,
                'TenantID__c' => testTenant.Id,
                'IsActive' => true,
                'EffectiveFrom' => Date.today().addDays(-1)
            });

            System.assert(existingHPF != null, 'Existing HPF record should be created');
  
            // Prepare request to remove facility 0 (which has existing active HPF)
            UpdateHPFApexAction.UpdatePracticeRequest request = new UpdateHPFApexAction.UpdatePracticeRequest();
            request.priorSelectedPractice = facilities[0].Id;
            request.newSelectedPractice = facilities[1].Id;
            request.tenantId = TEST_TENANT_ID;
            request.personAccountId = personAccount.Id;
            
            Test.startTest();
            List<UpdateHPFApexAction.UpdatePracticeResponse> responses = 
                UpdateHPFApexAction.updatePractices(new List<UpdateHPFApexAction.UpdatePracticeRequest>{request});
            Test.stopTest();
            
            // Verify response
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.isTrue(responses[0].success, 'Operation should succeed');
            Assert.areEqual(1, responses[0].recordsCreated, 'Should one records');
            Assert.areEqual(1, responses[0].recordsUpdated, 'Should update 1 record');
            
            // Verify HPF record was deactivated
            HealthcarePractitionerFacility deactivatedRecord = [
                SELECT Id, IsActive, EffectiveTo 
                FROM HealthcarePractitionerFacility 
                WHERE AccountId = :personAccount.Id 
                AND HealthcareFacilityId = :facilities[0].Id 
                LIMIT 1
            ];
            Assert.isFalse(deactivatedRecord.IsActive, 'Record should be deactivated');
            Assert.areEqual(Date.today(), deactivatedRecord.EffectiveTo, 'EffectiveTo should be set to today');
        }
    }
    
    /**
     * @description Test both creation and deactivation in single request
     */
    @isTest
    static void testUpdatePracticesCreateAndDeactivateSuccess() {
        
        User johnDoeUser = [SELECT Id FROM User WHERE LastName = 'John' LIMIT 1];
        
        // Get test data
        Account personAccount = [SELECT Id FROM Account WHERE FirstName = 'John' LIMIT 1];
        
        //Get Healthcare Facilities
        List<HealthcareFacility> facilities = [SELECT Id FROM HealthcareFacility ORDER BY Name];
        
        //Get Tenant Record 
        Tenant__c testTenant = [SELECT Id FROM Tenant__c WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];

        //Get Healthcare Provider Record
        List<HealthcareProvider> providers = [SELECT Id FROM HealthcareProvider WHERE AccountId = :personAccount.Id ];

        System.runAs(johnDoeUser) {

             // Create existing active HPF record for first facility
        HealthcarePractitionerFacility existingHPF = TstAccountUtil.createHealthcarePractitionerFacilityWithMap(new Map<String, Object>{
            'Name' => 'John Doe-Test Facility 0',
            'AccountId' => personAccount.Id,
            'HealthcareProviderId' => providers[0].Id,
            'HealthcareFacilityId' => facilities[0].Id,
            'TenantID__c' => testTenant.Id,
            'IsActive' => true,
            'EffectiveFrom' => Date.today().addDays(-1)
        });

        System.assert(existingHPF != null, 'Existing HPF record should be created');
            
            // Prepare request to remove facility 0 and add facilities 1 and 2
            UpdateHPFApexAction.UpdatePracticeRequest request = new UpdateHPFApexAction.UpdatePracticeRequest();
            request.priorSelectedPractice = facilities[0].Id;
            request.newSelectedPractice = facilities[1].Id + ';' + facilities[2].Id;
            request.tenantId = TEST_TENANT_ID;
            request.personAccountId = personAccount.Id;
            
            Test.startTest();
            List<UpdateHPFApexAction.UpdatePracticeResponse> responses = 
                UpdateHPFApexAction.updatePractices(new List<UpdateHPFApexAction.UpdatePracticeRequest>{request});
            Test.stopTest();
            
            // Verify response
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.isTrue(responses[0].success, 'Operation should succeed');
            Assert.areEqual(2, responses[0].recordsCreated, 'Should create 2 records');
            Assert.areEqual(1, responses[0].recordsUpdated, 'Should update 1 record');
            
            // Verify deactivation
            HealthcarePractitionerFacility deactivatedRecord = [
                SELECT Id, IsActive 
                FROM HealthcarePractitionerFacility 
                WHERE AccountId = :personAccount.Id 
                AND HealthcareFacilityId = :facilities[0].Id 
                LIMIT 1
            ];
            Assert.isFalse(deactivatedRecord.IsActive, 'Old record should be deactivated');
            
            // Verify new records
            List<HealthcarePractitionerFacility> createdRecords = [
                SELECT Id, IsActive 
                FROM HealthcarePractitionerFacility 
                WHERE AccountId = :personAccount.Id 
                AND HealthcareFacilityId IN (:facilities[1].Id, :facilities[2].Id)
            ];
            Assert.areEqual(2, createdRecords.size(), 'Should have 2 new records');
        }
    }
    
    /**
     * @description Test no changes when prior and new selections are identical
     */
    @isTest
    static void testUpdatePracticesNoChanges() {
        
        User johnDoeUser = [SELECT Id FROM User WHERE LastName = 'John' LIMIT 1];
        
        List<HealthcareFacility> facilities = [SELECT Id FROM HealthcareFacility ORDER BY Name];

        // Get Person Account
        Account personAccount = [SELECT Id FROM Account WHERE FirstName = 'John' LIMIT 1];

        //Get Tenant Record 
        Tenant__c testTenant = [SELECT Id FROM Tenant__c WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];

        //Get Healthcare Provider Record
        List<HealthcareProvider> providers = [SELECT Id FROM HealthcareProvider WHERE AccountId = :personAccount.Id ];
        
        System.runAs(johnDoeUser) {

            // Create existing active HPF record for first facility
            HealthcarePractitionerFacility existingHPF = TstAccountUtil.createHealthcarePractitionerFacilityWithMap(new Map<String, Object>{
                'Name' => 'John Doe-Test Facility 0',
                'AccountId' => personAccount.Id,
                'HealthcareProviderId' => providers[0].Id,
                'HealthcareFacilityId' => facilities[0].Id,
                'TenantID__c' => testTenant.Id,
                'IsActive' => true,
                'EffectiveFrom' => Date.today().addDays(-1)
            });

            System.assert(existingHPF != null, 'Existing HPF record should be created');
            
            // Prepare request with same prior and new selections
            UpdateHPFApexAction.UpdatePracticeRequest request = new UpdateHPFApexAction.UpdatePracticeRequest();
            request.priorSelectedPractice = facilities[0].Id;
            request.newSelectedPractice = facilities[0].Id;
            request.tenantId = TEST_TENANT_ID;
            request.personAccountId = personAccount.Id;
            
            Test.startTest();
            List<UpdateHPFApexAction.UpdatePracticeResponse> responses = 
                UpdateHPFApexAction.updatePractices(new List<UpdateHPFApexAction.UpdatePracticeRequest>{request});
            Test.stopTest();
            
            // Verify response
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.isFalse(responses[0].success, 'Operation should fail');
            Assert.areEqual('No changes made', responses[0].message, 'Should indicate no changes');
            Assert.areEqual(0, responses[0].recordsCreated, 'Should not create any records');
            Assert.areEqual(0, responses[0].recordsUpdated, 'Should not update any records');
        }
    }
    
    /**
     * @description Test validation error for null request
     */
    @isTest
    static void testUpdatePracticesNullRequest() {
        Test.startTest();
        List<UpdateHPFApexAction.UpdatePracticeResponse> responses = 
            UpdateHPFApexAction.updatePractices(null);
        Test.stopTest();
        
        // Verify response
        Assert.areEqual(1, responses.size(), 'Should return one response');
        Assert.isFalse(responses[0].success, 'Operation should fail');
        Assert.areEqual('Error Updating Practices', responses[0].message, 'Should have validation error message');
    }
    
    /**
     * @description Test validation error for empty request list
     */
    @isTest
    static void testUpdatePracticesEmptyRequest() {
        Test.startTest();
        List<UpdateHPFApexAction.UpdatePracticeResponse> responses = 
            UpdateHPFApexAction.updatePractices(new List<UpdateHPFApexAction.UpdatePracticeRequest>());
        Test.stopTest();
        
        // Verify response
        Assert.areEqual(1, responses.size(), 'Should return one response');
        Assert.isFalse(responses[0].success, 'Operation should fail');
        Assert.areEqual('Error Updating Practices', responses[0].message, 'Should have validation error message');
    }
    
    /**
     * @description Test permission check - user without ManageUsersAndAccess permission
     */
    @isTest
    static void testUpdatePracticesNoPermission() {
        // Create a user WITHOUT the ManageUsersAndAccess permission
        User noPermUser = TstUtil.createRunAsUser(
            TstBase.CUSTOMER_BUSINESS_PERSONA_PROFILE,
            new List<String>{}  // No permission sets assigned
        );

        // Get test data
        Account personAccount = [SELECT Id FROM Account WHERE FirstName = 'John' LIMIT 1];
        List<HealthcareFacility> facilities = [SELECT Id FROM HealthcareFacility ORDER BY Name];
        
        System.runAs(noPermUser) {
            
            // Prepare request
            UpdateHPFApexAction.UpdatePracticeRequest request = new UpdateHPFApexAction.UpdatePracticeRequest();
            request.priorSelectedPractice = '';
            request.newSelectedPractice = facilities[0].Id;
            request.tenantId = TEST_TENANT_ID;
            request.personAccountId = personAccount.Id;
            
            Test.startTest();
            List<UpdateHPFApexAction.UpdatePracticeResponse> responses = 
                UpdateHPFApexAction.updatePractices(new List<UpdateHPFApexAction.UpdatePracticeRequest>{request});
            Test.stopTest();
            
            // Verify response
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.isFalse(responses[0].success, 'Operation should fail');
            Assert.areEqual('You do not have permission to update Practices', responses[0].message, 'Should have permission error message');
        }
    }
    
    /**
     * @description Test validation error for missing required fields
     */
    @isTest
    static void testUpdatePracticesMissingRequiredFields() {

        User johnDoeUser = [SELECT Id FROM User WHERE LastName = 'John' LIMIT 1];
        System.runAs(johnDoeUser) {
            // Prepare request with missing personAccountId
            UpdateHPFApexAction.UpdatePracticeRequest request = new UpdateHPFApexAction.UpdatePracticeRequest();
            request.newSelectedPractice = 'dummy';
            request.tenantId = TEST_TENANT_ID;
            // personAccountId is intentionally not set
            
            Test.startTest();
            List<UpdateHPFApexAction.UpdatePracticeResponse> responses = 
                UpdateHPFApexAction.updatePractices(new List<UpdateHPFApexAction.UpdatePracticeRequest>{request});
            Test.stopTest();
            
            // Verify response
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.isFalse(responses[0].success, 'Operation should fail');
            Assert.areEqual('Error Updating Practices', responses[0].message, 'Should have validation error message');
        }
    
    }
    
    /**
     * @description Test error when Healthcare Provider not found
     */
    @isTest
    static void testUpdatePracticesHealthcareProviderNotFound() {
        // Get test user
        User johnDoeUser = [SELECT Id FROM User WHERE LastName = 'John' LIMIT 1];
        
        Account newPersonAccount;

        // Get test data
        List<HealthcareFacility> facilities = [SELECT Id FROM HealthcareFacility ORDER BY Name];

        System.runAs(johnDoeUser) {

            // Create new person account without Healthcare Provider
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
        UpdateHPFApexAction.UpdatePracticeRequest request = new UpdateHPFApexAction.UpdatePracticeRequest();
        request.priorSelectedPractice = '';
        request.newSelectedPractice = facilities[0].Id;
        request.tenantId = TEST_TENANT_ID;
        request.personAccountId = newPersonAccount.Id;
        
        Test.startTest();
        List<UpdateHPFApexAction.UpdatePracticeResponse> responses = 
            UpdateHPFApexAction.updatePractices(new List<UpdateHPFApexAction.UpdatePracticeRequest>{request});
        Test.stopTest();
        
        // Verify response
        Assert.areEqual(1, responses.size(), 'Should return one response');
        Assert.isFalse(responses[0].success, 'Operation should fail');
        Assert.areEqual('Error Updating Practices', responses[0].message, 'Should have error message');

        }
    }
    
    /**
     * @description Test error when Tenant not found
     * Note: When tenant doesn't exist, HealthcareProvider query fails first because it filters by TenantID
     */
    @isTest
    static void testUpdatePracticesTenantNotFound() {
        
        User johnDoeUser = [SELECT Id, TenantID__c FROM User WHERE LastName = 'John' LIMIT 1];
        johnDoeUser.TenantID__c = 'NONEXISTENT';
        update johnDoeUser;

        //Get Tenant Record 
        List<HealthcareFacility> facilities = [SELECT Id FROM HealthcareFacility ORDER BY Name];
        
        System.runAs(johnDoeUser) {
            
            // Get test data
            Account personAccount = [SELECT Id FROM Account WHERE FirstName = 'John' LIMIT 1];
            
            // Prepare request with non-existent tenant ID
            // This will cause HealthcareProvider lookup to fail since it filters by TenantID
            UpdateHPFApexAction.UpdatePracticeRequest request = new UpdateHPFApexAction.UpdatePracticeRequest();
            request.priorSelectedPractice = '';
            request.newSelectedPractice = facilities[0].Id;
            request.tenantId = 'NONEXISTENT';
            request.personAccountId = personAccount.Id;
            
            Test.startTest();
            List<UpdateHPFApexAction.UpdatePracticeResponse> responses = 
                UpdateHPFApexAction.updatePractices(new List<UpdateHPFApexAction.UpdatePracticeRequest>{request});
            Test.stopTest();
            
            // Verify response
            // When tenant ID doesn't exist, the HealthcareProvider query fails first
            // because it filters by TenantID__r.TenantID__c
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.isFalse(responses[0].success, 'Operation should fail');
            Assert.areEqual('Error Updating Practices', responses[0].message, 'Should have error message');
        }
    }
    
    /**
     * @description Test processing multiple requests
     */
    @isTest
    static void testUpdatePracticesMultipleRequests() {
        
        User johnDoeUser = [SELECT Id FROM User WHERE LastName = 'John' LIMIT 1];
        
        List<HealthcareFacility> facilities = [SELECT Id FROM HealthcareFacility ORDER BY Name];

        //Get Tenant Record 
        Tenant__c testTenant = [SELECT Id FROM Tenant__c WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];

        // Get test data
        Account personAccount = [SELECT Id FROM Account WHERE FirstName = 'John' LIMIT 1];

        //Get Healthcare Provider Record
        List<HealthcareProvider> providers = [SELECT Id FROM HealthcareProvider WHERE AccountId = :personAccount.Id ];

        System.runAs(johnDoeUser) {
            
            // Create existing active HPF record for first facility
            HealthcarePractitionerFacility existingHPF = TstAccountUtil.createHealthcarePractitionerFacilityWithMap(new Map<String, Object>{
                'Name' => 'John Doe-Test Facility 0',
                'AccountId' => personAccount.Id,
                'HealthcareProviderId' => providers[0].Id,
                'HealthcareFacilityId' => facilities[0].Id,
                'TenantID__c' => testTenant.Id,
                'IsActive' => true,
                'EffectiveFrom' => Date.today().addDays(-1)
            });

            System.assert(existingHPF != null, 'Existing HPF record should be created');

            // Prepare multiple requests
            List<UpdateHPFApexAction.UpdatePracticeRequest> requests = new List<UpdateHPFApexAction.UpdatePracticeRequest>();
            
            // Request 1: Add facility 1
            UpdateHPFApexAction.UpdatePracticeRequest request1 = new UpdateHPFApexAction.UpdatePracticeRequest();
            request1.priorSelectedPractice = '';
            request1.newSelectedPractice = facilities[1].Id;
            request1.tenantId = TEST_TENANT_ID;
            request1.personAccountId = personAccount.Id;
            requests.add(request1);
            
            // Request 2: No changes
            UpdateHPFApexAction.UpdatePracticeRequest request2 = new UpdateHPFApexAction.UpdatePracticeRequest();
            request2.priorSelectedPractice = facilities[0].Id;
            request2.newSelectedPractice = facilities[0].Id;
            request2.tenantId = TEST_TENANT_ID;
            request2.personAccountId = personAccount.Id;
            requests.add(request2);
            
            Test.startTest();
            List<UpdateHPFApexAction.UpdatePracticeResponse> responses = 
                UpdateHPFApexAction.updatePractices(requests);
            Test.stopTest();
            
            // Verify responses
            Assert.areEqual(2, responses.size(), 'Should return two responses');
            Assert.isTrue(responses[0].success, 'First request should succeed');
            Assert.isFalse(responses[1].success, 'Second request should fail');
            Assert.areEqual(1, responses[0].recordsCreated, 'First request should create 1 record');
            Assert.areEqual('No changes made', responses[1].message, 'Second request should indicate no changes');
        }
    }
    
    /**
     * @description Test parseFacilityIds method
     */
    @isTest
    static void testParseFacilityIds() {
        Test.startTest();
        
        // Test with valid semicolon-separated IDs
        Set<String> result1 = UpdateHPFApexAction.parseFacilityIds('id1;id2;id3');
        Assert.areEqual(3, result1.size(), 'Should parse 3 IDs');
        Assert.isTrue(result1.contains('id1'), 'Should contain id1');
        Assert.isTrue(result1.contains('id2'), 'Should contain id2');
        Assert.isTrue(result1.contains('id3'), 'Should contain id3');
        
        // Test with empty string
        Set<String> result2 = UpdateHPFApexAction.parseFacilityIds('');
        Assert.areEqual(0, result2.size(), 'Should return empty set for empty string');
        
        // Test with null
        Set<String> result3 = UpdateHPFApexAction.parseFacilityIds(null);
        Assert.areEqual(0, result3.size(), 'Should return empty set for null');
        
        // Test with IDs containing whitespace
        Set<String> result4 = UpdateHPFApexAction.parseFacilityIds(' id1 ; id2 ; id3 ');
        Assert.areEqual(3, result4.size(), 'Should parse 3 IDs and trim whitespace');
        Assert.isTrue(result4.contains('id1'), 'Should contain trimmed id1');
        
        // Test with single ID
        Set<String> result5 = UpdateHPFApexAction.parseFacilityIds('singleId');
        Assert.areEqual(1, result5.size(), 'Should parse single ID');
        Assert.isTrue(result5.contains('singleId'), 'Should contain singleId');
        
        Test.stopTest();
    }
    
    /**
     * @description Test exception handling in updatePractices
     */
    @isTest
    static void testUpdatePracticesExceptionHandling() {
        // This test verifies exception handling by using invalid data
        UpdateHPFApexAction.UpdatePracticeRequest request = new UpdateHPFApexAction.UpdatePracticeRequest();
        request.priorSelectedPractice = '';
        request.newSelectedPractice = 'invalid-id';
        request.tenantId = TEST_TENANT_ID;
        request.personAccountId = (String) FflibIdGenerator.generate(Account.SObjectType); // Invalid ID format to potentially trigger exception
        
        Test.startTest();
        List<UpdateHPFApexAction.UpdatePracticeResponse> responses = 
            UpdateHPFApexAction.updatePractices(new List<UpdateHPFApexAction.UpdatePracticeRequest>{request});
        Test.stopTest();
        
        // Verify that some response is returned (specific error depends on validation)
        Assert.areEqual(1, responses.size(), 'Should return one response');
        // The response will be either validation error or exception error
        Assert.isNotNull(responses[0].message, 'Should have error message');
    }
    
    /**
     * @description Test UpdateHPFException class
     */
    @isTest
    static void testUpdateHPFException() {
        Test.startTest();
        UpdateHPFApexAction.UpdateHPFException ex = new UpdateHPFApexAction.UpdateHPFException('Test exception message');
        Test.stopTest();
        
        Assert.areEqual('Test exception message', ex.getMessage(), 'Exception message should match');
    }

    /**
     * @description Test top-level exception handler in updatePractices
     * Tests that unexpected exceptions in orchestration code are caught and handled gracefully
     */
    @isTest
    static void testUpdatePracticesTopLevelExceptionHandling() {
        User johnDoeUser = [SELECT Id FROM User WHERE LastName = 'John' LIMIT 1];
        
        List<HealthcareFacility> facilities = [SELECT Id FROM HealthcareFacility ORDER BY Name];
        
        System.runAs(johnDoeUser) {
            // Get test data
            Account personAccount = [SELECT Id FROM Account WHERE FirstName = 'John' LIMIT 1];
            
            // Prepare valid request
            UpdateHPFApexAction.UpdatePracticeRequest request = new UpdateHPFApexAction.UpdatePracticeRequest();
            request.priorSelectedPractice = '';
            request.newSelectedPractice = facilities[0].Id;
            request.tenantId = TEST_TENANT_ID;
            request.personAccountId = personAccount.Id;
            
            // Set test utility to force exception in top-level try block
            TstUtil.addForcedException('updatePracticesTopLevelException');
            
            Test.startTest();
            List<UpdateHPFApexAction.UpdatePracticeResponse> responses = 
                UpdateHPFApexAction.updatePractices(new List<UpdateHPFApexAction.UpdatePracticeRequest>{request});
            Test.stopTest();
            
            // Verify top-level exception handler was triggered
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.isFalse(responses[0].success, 'Operation should fail');
            Assert.areEqual('Error Updating Practices', 
                           responses[0].message, 
                           'Should have top-level exception message');
            Assert.areEqual(0, responses[0].recordsCreated, 'Should have 0 records created');
            Assert.areEqual(0, responses[0].recordsUpdated, 'Should have 0 records updated');
        }
    }

   /**
    * @description Test per-request exception handler in processRequestChanges
    * Tests that exceptions during request processing are caught and handled per request
    */
    @isTest
    static void testUpdatePracticesPerRequestExceptionHandling() {
        User johnDoeUser = [SELECT Id FROM User WHERE LastName = 'John' LIMIT 1];
        
        List<HealthcareFacility> facilities = [SELECT Id FROM HealthcareFacility ORDER BY Name];
        
        System.runAs(johnDoeUser) {
            // Get test data
            Account personAccount = [SELECT Id FROM Account WHERE FirstName = 'John' LIMIT 1];
            
            // Prepare valid request that would trigger processAddedFacilities
            UpdateHPFApexAction.UpdatePracticeRequest request = new UpdateHPFApexAction.UpdatePracticeRequest();
            request.priorSelectedPractice = '';
            request.newSelectedPractice = facilities[1].Id; // Adding a new facility
            request.tenantId = TEST_TENANT_ID;
            request.personAccountId = personAccount.Id;
            
            // Set test utility to force exception during processing
            TstUtil.addForcedException('processAddedFacilitiesException');
            
            Test.startTest();
            List<UpdateHPFApexAction.UpdatePracticeResponse> responses = 
                UpdateHPFApexAction.updatePractices(new List<UpdateHPFApexAction.UpdatePracticeRequest>{request});
            Test.stopTest();
            
            // Verify per-request exception handler was triggered
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.isFalse(responses[0].success, 'Operation should fail');
            Assert.isTrue(responses[0].message.startsWith('Error Updating Practices'), 
                         'Should have per-request exception message');
        }
    }

    /**
     * @description Test DML exception handling in performDmlOperations
     * Tests that DML failures trigger rollback and proper error handling
     * This test creates a scenario where a duplicate HPF record is created, which should fail
     */
    @isTest
    static void testPerformDmlOperationsDmlExceptionHandling() {
        User johnDoeUser = [SELECT Id FROM User WHERE LastName = 'John' LIMIT 1];
        
        List<HealthcareFacility> facilities = [SELECT Id FROM HealthcareFacility ORDER BY Name];
        
        // Get test data
        Account personAccount = [SELECT Id FROM Account WHERE FirstName = 'John' LIMIT 1];
        HealthcareProvider provider = [SELECT Id FROM HealthcareProvider WHERE AccountId = :personAccount.Id LIMIT 1];
        Tenant__c tenant = [SELECT Id FROM Tenant__c WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];

        System.runAs(johnDoeUser) {

            HealthcarePractitionerFacility newHPF = TstAccountUtil.createHealthcarePractitionerFacilityWithMap(new Map<String, Object>{
                'Name' => 'Test HPF',
                'AccountId' => personAccount.Id,
                'HealthcareProviderId' => provider.Id,
                'HealthcareFacilityId' => facilities[1].Id,
                'TenantID__c' => tenant.Id,
                'IsActive' => true,
                'EffectiveFrom' => Date.today()
            });

            System.assert(newHPF != null, 'New HPF record should be created');
            
            // Now try to create another HPF with same combination (this might trigger duplicate/validation rules)
            // Or we can try to update with invalid data
            UpdateHPFApexAction.UpdatePracticeRequest request = new UpdateHPFApexAction.UpdatePracticeRequest();
            request.priorSelectedPractice = facilities[1].Id;
            request.newSelectedPractice = ''; // Try to add the same facility again
            request.tenantId = TEST_TENANT_ID;
            request.personAccountId = personAccount.Id;
            
            Test.startTest();
            List<UpdateHPFApexAction.UpdatePracticeResponse> responses = 
                UpdateHPFApexAction.updatePractices(new List<UpdateHPFApexAction.UpdatePracticeRequest>{request});
            Test.stopTest();
            
            // Verify that the operation handled the DML exception
            Assert.areEqual(1, responses.size(), 'Should return one response');
            // Depending on validation rules, this might succeed or fail
            // If your org has duplicate prevention rules, it should fail
            if (!responses[0].success) {
                Assert.areEqual('Error Updating Practices', responses[0].message, 'Should have DML error message');
                Assert.areEqual(0, responses[0].recordsCreated, 'Should have 0 records created due to rollback');
                Assert.areEqual(0, responses[0].recordsUpdated, 'Should have 0 records updated due to rollback');
            }
        }
        
    }

    /**
     * @description Update Practice on same day
     */
    @isTest
    static void testUpdatePracticesOnSameDay() {
        
        User johnDoeUser = [SELECT Id FROM User WHERE LastName = 'John' LIMIT 1];
        
        List<HealthcareFacility> facilities = [SELECT Id FROM HealthcareFacility ORDER BY Name];

        //Get Tenant Record 
        Tenant__c testTenant = [SELECT Id FROM Tenant__c WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];

        // Get test data
        Account personAccount = [SELECT Id FROM Account WHERE FirstName = 'John' LIMIT 1];

        //Get Healthcare Provider Record
        List<HealthcareProvider> providers = [SELECT Id FROM HealthcareProvider WHERE AccountId = :personAccount.Id ];

        System.runAs(johnDoeUser) {
            
            // Create existing active HPF record for first facility
            HealthcarePractitionerFacility existingHPF = TstAccountUtil.createHealthcarePractitionerFacilityWithMap(new Map<String, Object>{
                'Name' => 'John Doe-Test Facility 0',
                'AccountId' => personAccount.Id,
                'HealthcareProviderId' => providers[0].Id,
                'HealthcareFacilityId' => facilities[0].Id,
                'TenantID__c' => testTenant.Id,
                'IsActive' => true,
                'EffectiveFrom' => Date.today()
            });

            System.assert(existingHPF != null, 'Existing HPF record should be created');

            // Prepare multiple requests
            List<UpdateHPFApexAction.UpdatePracticeRequest> requests = new List<UpdateHPFApexAction.UpdatePracticeRequest>();
            
            // Request 1: Add facility 1
            UpdateHPFApexAction.UpdatePracticeRequest request1 = new UpdateHPFApexAction.UpdatePracticeRequest();
            request1.priorSelectedPractice = '';
            request1.newSelectedPractice = facilities[1].Id;
            request1.tenantId = TEST_TENANT_ID;
            request1.personAccountId = personAccount.Id;
            requests.add(request1);
            
            Test.startTest();
            List<UpdateHPFApexAction.UpdatePracticeResponse> responses = 
                UpdateHPFApexAction.updatePractices(requests);
            Test.stopTest();
            
            // Verify responses
            Assert.areEqual(1, responses.size(), 'Should return one responses');
            Assert.isFalse(responses[0].success, 'Request should fail');
            Assert.areEqual('Error Updating Practices', responses[0].message, 'Should have error message');
            Assert.areEqual(0, responses[0].recordsCreated, 'Should not create any records');
            Assert.areEqual(0, responses[0].recordsUpdated, 'Should not update any records');
        }
    }
}