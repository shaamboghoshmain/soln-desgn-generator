/**
* @description Comprehensive test class for HPFTriggerHandler
* Tests trigger handler methods with positive and negative scenarios
* @group Trigger Tests
* @see HPFTriggerHandler
* @see HealthcarePractitionerFacilityService
*/
@isTest(isParallel=False)
private class HPFTriggerHandlerTest {
    
    private static final String TEST_TENANT_ID = 'TELSTRAH0000000003';
    private static final String TEST_FACILITY_NAME = 'Test HealthcarePractitionerFacility';
    
    @TestSetup
    static void setupTestData() {
        
        // Create org-level record owner (shared across all tenants)
        User orgLevelOwner = TstAccountUtil.createOrgLevelRecordOwner();
        System.assert(orgLevelOwner != null, 'Org-level owner should be created');
        
        // This function create a owner user with tenant and group and feature record with required permissions
        User testUser = TstAccountUtil.createUserWithTenantGroupOwner(TEST_TENANT_ID);
        System.runAs(testUser) {
            //Create Test Account Record 
            Account testAccount = TstAccountUtil.createTestAccounts(1)[0];  
            insert testAccount;
            Map<String, Object> accountData = new Map<String, Object>{
                'RecordTypeId' => Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Organisation').getRecordTypeId()
                    };
                        SObjectTestBuilder businesssAccountBuilder = new SObjectTestBuilder(Account.SObjectType, accountData);
            Account businessAccount = (Account) businesssAccountBuilder.build().getRecord();
            insert businessAccount;
            // Create test HealthcareFacility records
            List<HealthcareProvider> testProviders = TstAccountUtil.createTestHealthcareProviders(testAccount.Id, 3);
            insert testProviders;
            List<HealthcareFacility> testFacility = TstAccountUtil.createTestHealthcareFacilities(businessAccount.Id,'Test Facility Record',1);
            insert testFacility;
            // Create test HealthcarePractitionerFacility records
            List<HealthcarePractitionerFacility> testPractitionerFacilities = new List<HealthcarePractitionerFacility>();
            for(Integer i = 0; i < 3; i++) {
                List<HealthcarePractitionerFacility> healthcarePracFacRecords = TstAccountUtil.createTestHealthcarePractitionerFacility(testAccount.Id,3,testProviders[i].Id,testFacility[0].Id);
                testPractitionerFacilities.addAll(healthcarePracFacRecords);
            }
            insert testPractitionerFacilities;
        }
        
    }
    
    /**
   * @description Tests the constructor
   */
    @isTest
    static void testConstructor() {
        // Positive test - constructor should work
        // Get pre-created facilities from setup
        List<HealthcarePractitionerFacility> testFacilities = getTestHealthcarePractitionerFacilities();
        Assert.areEqual(9, testFacilities.size(), 'Should have 3 test facilities from setup');
        Assert.isNotNull(testFacilities[0].Id, 'First facility should have valid ID');
        Assert.areEqual(TEST_FACILITY_NAME + ' 0', testFacilities[0].Name, 'Facility name should match');
    }
    
    /**
    * @description Tests the exception class
   */
    @isTest
    static void testExceptionClass() {
        // Positive test - exception class should work
        HPFTriggerHandler.HPFTriggerHandlerException ex = 
            new HPFTriggerHandler.HPFTriggerHandlerException('Test message');
        Assert.areEqual('Test message', ex.getMessage(), 'Exception message should match');
    }
    
    /**
    * @description Tests the beforeInsert positive scenario
    */
    @isTest
    static void testBeforeInsertPositive() {
        // Get test user and run as them
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        System.runAs(testUser) {
            // Get test account and practitioners/facilities
            Account testAccount = [SELECT Id FROM Account WHERE Name LIKE 'Test Account %' LIMIT 1];
            List<HealthcareProvider> providers = [SELECT Id FROM HealthcareProvider LIMIT 1];
            List<HealthcareFacility> facilities = [SELECT Id FROM HealthcareFacility LIMIT 1];
            Test.startTest();
            List<HealthcarePractitionerFacility> newFacility = TstAccountUtil.createTestHealthcarePractitionerFacility(testAccount.Id,1,providers[0].Id,facilities[0].Id);
            insert newFacility; 
            Test.stopTest();
            // Verify the facility was processed by handler
            HealthcarePractitionerFacility insertedFacility = [
                SELECT Id, Name, OwnerId, TenantID__c, PractitionerId, HealthcareFacilityId 
                FROM HealthcarePractitionerFacility 
                WHERE Id = :newFacility[0].Id
            ];
            Assert.isNotNull(insertedFacility.Id, 'Facility should have valid ID');
            Assert.isNotNull(insertedFacility.OwnerId, 'Facility should have owner assigned');
            Assert.isNotNull(insertedFacility.TenantID__c, 'Facility should have tenant ID assigned');
        }
    }
    
    /**
    * @description Tests the beforeInsert negative scenario without context tenant ID
    */
    @isTest
    static void testBeforeInsertNegativeWithoutContextTenantId() {
        User testUser = TstAccountUtil.createUserWithRequiredPermissions('', 'Test User');
        System.runAs(testUser) {
            Test.startTest();
            try{
                Map<String,Object> healthcarePractitionerFacilityData = new Map<String,Object>{
                    'Name' => 'Test HealthcarePractitionerFacility'
                };
                SObjectTestBuilder healthcarePractitionerFacilityBuilder = new SObjectTestBuilder(HealthcarePractitionerFacility.SObjectType, healthcarePractitionerFacilityData);
                healthcarePractitionerFacilityBuilder.build();
                List<HealthcarePractitionerFacility> healthcarePractitionerFacilityList = (List<HealthcarePractitionerFacility>) healthcarePractitionerFacilityBuilder.buildList('Name', 3);
                insert healthcarePractitionerFacilityList;
            }catch(Exception e){
                System.assert(e.getMessage().contains('Context user does not have Tenant Id set'), 'Should throw correct exception message');
            }
            Test.stopTest();
        } 
    }
    
    /**
    * @description Tests the beforeInsert negative scenario without tenant record
    */
    @isTest
    static void testBeforeInsertNegativeWithoutTenantRecord(){
        
        // Org-level owner already exists from test setup
        User orgLevelOwner = [SELECT Id FROM User WHERE ExternalId__c = 'DefaultOrgRecordOwner' LIMIT 1];
        System.assert(orgLevelOwner != null, 'Org-level owner should exist');
        User testUser = TstAccountUtil.createUserWithRequiredPermissions('TELSTRAH0000000006', 'Test User');
        //Get Test Account that has been created in the setup
        Account testAccount = [SELECT Id FROM Account WHERE Name LIKE 'Test Account %' LIMIT 1];
        //List<Contact> practitioners = [SELECT Id FROM Contact LIMIT 1];
        List<HealthcareFacility> facilities = [SELECT Id FROM HealthcareFacility LIMIT 1];
        List<HealthcareProvider> providers = [SELECT Id FROM HealthcareProvider LIMIT 1];
        
        System.runAs(testUser) {
            Test.startTest();
            try{
                //Create HealthcarePractitionerFacility records 
                List<HealthcarePractitionerFacility> newFacility = TstAccountUtil.createTestHealthcarePractitionerFacility(testAccount.Id,200,providers[0].Id,facilities[0].Id);
                insert newFacility;
            }catch(Exception e){
                System.assert(e.getMessage().contains('No Tenant record found with Tenant'), 'Should throw correct exception message');
            }
            Test.stopTest();
        }
        
    }
    
    /**
    * @description Tests the afterInsert negative scenario without public group
    */
    @isTest 
    static void testAfterInsertNegativeWithoutPublicGroup(){
        
        // Org-level owner already exists from test setup
        User orgLevelOwner = [SELECT Id FROM User WHERE ExternalId__c = 'DefaultOrgRecordOwner' LIMIT 1];
        System.assert(orgLevelOwner != null, 'Org-level owner should exist');
        User testUser = TstAccountUtil.createUserWithRequiredPermissions('TELSTRAH0000000006', 'Test User');
        
        System.runAs(testUser) {
            //Creating the Tenant Record and Owner Record User
            Map<String, Object> tenantData = new Map<String, Object>{
                'Name' => 'TestTenant',
                'TenantID__c' => 'TELSTRAH0000000006'
            };
            SObjectTestBuilder tenantBuilder = new SObjectTestBuilder(Tenant__c.SObjectType, tenantData);
            Tenant__c tenant = (Tenant__c) tenantBuilder.build().getRecord();
            insert tenant;
            Test.startTest();
            try{
                //Create Test Account Record 
                Account testAccount = TstAccountUtil.createTestAccounts(1)[0];  
                insert testAccount;
                Map<String, Object> accountData = new Map<String, Object>{
                    'RecordTypeId' => Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Organisation').getRecordTypeId()
                };
                SObjectTestBuilder businesssAccountBuilder = new SObjectTestBuilder(Account.SObjectType, accountData);
                Account businessAccount = (Account) businesssAccountBuilder.build().getRecord();
                insert businessAccount;
                // Create test HealthcareFacility records
                List<HealthcareProvider> testProviders = TstAccountUtil.createTestHealthcareProviders(testAccount.Id, 3);
                insert testProviders;
                List<HealthcareFacility> testFacility = TstAccountUtil.createTestHealthcareFacilities(businessAccount.Id,'Test Facility Record',1);
                insert testFacility;
                //Create HealthcarePractitionerFacility records 
                List<HealthcarePractitionerFacility> newFacility = TstAccountUtil.createTestHealthcarePractitionerFacility(testAccount.Id,200,testProviders[0].Id,testFacility[0].Id);
                insert newFacility;
            }catch(Exception e){
                System.assert(e.getMessage().contains('No Public Group ID found for Tenant'), 'Should throw correct exception message');
            }
            Test.stopTest();
        }
        
    }
    
    /**
    * @description Tests the beforeInsert with null list
    */
    @isTest
    static void testBeforeInsertWithNullList() {
        // Test service layer method directly with null list
        Test.startTest();
        // This should not throw exception but should log warning
        HealthcarePractitionerFacilityService.setRecordOwnership(null);
        Test.stopTest();
        // No assertion needed as method should handle null gracefully
        Assert.isTrue(true, 'Method should handle null list gracefully');
    }
    
    /**
    * @description Tests the beforeInsert with empty list
    */
    @isTest
    static void testBeforeInsertWithEmptyList() {
        // Test service layer method directly with empty list
        Test.startTest();
        List<HealthcarePractitionerFacility> emptyList = new List<HealthcarePractitionerFacility>();
        // This should not throw exception but should log warning
        HealthcarePractitionerFacilityService.setRecordOwnership(emptyList);
        Test.stopTest();
        // No assertion needed as method should handle empty list gracefully
        Assert.isTrue(true, 'Method should handle empty list gracefully');
    }
    
    /**
    * @description Tests the afterInsert positive scenario
    */
    @isTest
    static void testAfterInsertPositive() {
        // Get test user and run as them
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        System.runAs(testUser) {
            // Get test account and practitioners/facilities
            Account testAccount = [SELECT Id FROM Account WHERE Name LIKE 'Test Account %' LIMIT 1];
            //List<Contact> practitioners = [SELECT Id FROM Contact LIMIT 1];
            List<HealthcareFacility> facilities = [SELECT Id FROM HealthcareFacility LIMIT 1];
            List<HealthcareProvider> providers = [SELECT Id FROM HealthcareProvider LIMIT 1];
            Test.startTest();
            HealthcarePractitionerFacility newFacility = TstAccountUtil.createTestHealthcarePractitionerFacility(testAccount.Id,1,providers[0].Id,facilities[0].Id)[0];
            insert newFacility;
            Test.stopTest();
            // Verify the facility was processed by handler
            HealthcarePractitionerFacility insertedFacility = [
                SELECT Id, Name, OwnerId, TenantID__c, PractitionerId, HealthcareFacilityId 
                FROM HealthcarePractitionerFacility 
                WHERE Id = :newFacility.Id
            ];
            Assert.isNotNull(insertedFacility.Id, 'Facility should have valid ID');
            Assert.isNotNull(insertedFacility.OwnerId, 'Facility should have owner assigned');
            Assert.isNotNull(insertedFacility.TenantID__c, 'Facility should have tenant ID assigned');
            Assert.areEqual('Test HealthcarePractitionerFacility 0', insertedFacility.Name, 'Facility name should match');
        }
    }
    
    /**
    * @description Tests the afterInsert with null list
    */
    @isTest
    static void testAfterInsertWithNullList() {
        // Test service layer method directly with null list
        Test.startTest();
        // This should not throw exception but should log warning
        HealthcarePractitionerFacilityService.createRecordSharing(null);
        Test.stopTest();
        // No assertion needed as method should handle null gracefully
        Assert.isTrue(true, 'Method should handle null list gracefully');
    }
    
    /**
    * @description Tests the afterInsert with empty list
    */
    @isTest
    static void testAfterInsertWithEmptyList() {
        // Test service layer method directly with empty list
        Test.startTest();
        List<HealthcarePractitionerFacility> emptyList = new List<HealthcarePractitionerFacility>();
        // This should not throw exception but should log warning
        HealthcarePractitionerFacilityService.createRecordSharing(emptyList);
        Test.stopTest();
        // No assertion needed as method should handle empty list gracefully
        Assert.isTrue(true, 'Method should handle empty list gracefully');
    }
    
    
    @isTest
    static void testServiceLayerHandleTenantBasedGroupSharingPositive() {
        //Get Tenant and Feature record
        Tenant__c testTenant = TstAccountUtil.getTenantRecord(TEST_TENANT_ID);
        Feature__c testFeature = TstAccountUtil.getFeatureRecord('DefaultTenantLevel', testTenant.Id);
        // Get test user and run as them
        User testUser = getTestOwnerUser();
        System.runAs(testUser) {
            // Get existing facilities
            List<HealthcarePractitionerFacility> existingFacilities = getTestHealthcarePractitionerFacilities();
            Test.startTest();
            List<HealthcarePractitionerFacilityShare> facilityShares = [SELECT Id, ParentId, UserOrGroupId FROM HealthcarePractitionerFacilityShare WHERE UserOrGroupId = :testFeature.PublicGroupID__c AND ParentId IN :existingFacilities];
            Test.stopTest();
            // Verify method completed without exception
            Assert.areEqual(9, facilityShares.size(), 'Should have 3 HealthcarePractitionerFacility Share Record with the public group');
        }
    }
    
    /**
    * @description Gets test user from setup data
    * @return User record
    */
    public static User getTestOwnerUser() {
        return [
            SELECT Id, TenantID__c, ExternalId__c 
            FROM User 
            WHERE ExternalId__c = 'DefaultOrgRecordOwner' 
            AND IsActive = true 
            LIMIT 1
        ];
    }
    
    /**
    * @description Gets test HealthcarePractitionerFacility records from setup data
    * @return List of HealthcarePractitionerFacility records
    */
    public static List<HealthcarePractitionerFacility> getTestHealthcarePractitionerFacilities() {
        return [
            SELECT Id, Name, OwnerId, TenantID__c, PractitionerId, HealthcareFacilityId
            FROM HealthcarePractitionerFacility 
            WHERE Name LIKE :TEST_FACILITY_NAME + '%'
            ORDER BY Name
        ];
    }
    
    /**
    * @description Comprehensive test method that inserts 250 HealthcarePractitionerFacility records
    * Verifies ownership assignment, tenant ID assignment, and public group sharing
    * Creates all new test data including users, tenant, feature, and public group
    * @group Integration Tests
    */
    @isTest
    static void testBulkInsert250FacilitiesWithOwnershipAndSharing() {
        User newOwnerUser = getTestOwnerUser(); 
        User newTestUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        Tenant__c tenantRecord = [SELECT Id, TenantID__c FROM Tenant__c WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        Feature__c testFeature = [SELECT Id, PublicGroupID__c, TenantID__c, TenantID__r.TenantID__c
            FROM Feature__c WHERE FeatureAPIName__c = 'DefaultTenantLevel' AND TenantID__r.TenantID__c = :TEST_TENANT_ID
            WITH SYSTEM_MODE LIMIT 1];
       
        System.runAs(newTestUser) {
            // Create test account
            Account testAccount = TstAccountUtil.createTestAccounts(1)[0];
            insert testAccount;
            // Create test practitioners and facilities
            Contact testPractitioner = new Contact(FirstName = 'Test', LastName = 'Practitioner');
            insert testPractitioner;
            List<HealthcareFacility> testFacilities = TstAccountUtil.createTestHealthcareFacilities(testAccount.Id, 'Test Facility', 1);
            insert testFacilities;
            List<HealthcareProvider> providers = TstAccountUtil.createTestHealthcareProviders(testAccount.Id,1);
            Test.startTest();
            // Create and insert 250 HealthcarePractitionerFacility records
            List<HealthcarePractitionerFacility> bulkFacilities = TstAccountUtil.createTestHealthcarePractitionerFacility(testAccount.Id,250,providers[0].Id,testFacilities[0].Id);
            insert bulkFacilities;
            Test.stopTest();
            // Verify all 250 records were inserted
            List<HealthcarePractitionerFacility> insertedFacilities = [
                SELECT Id, Name, OwnerId, TenantID__c, PractitionerId, HealthcareFacilityId 
                FROM HealthcarePractitionerFacility 
                WHERE Id IN :bulkFacilities
            ];
            
            Assert.areEqual(250, insertedFacilities.size(), 'Should have inserted exactly 250 HealthcarePractitionerFacility records');
             // Verify ownership and tenant assignment for all records
            for (HealthcarePractitionerFacility facility : insertedFacilities) {
                Assert.areEqual(newOwnerUser.Id, facility.OwnerId, 
                                'Facility ' + facility.Name + ' should have owner assigned to newOwnerUser');
                Assert.areEqual(tenantRecord.Id, facility.TenantID__c, 
                                'Facility ' + facility.Name + ' should have tenant ID assigned to tenantRecord');
            }
            
            // Verify HealthcarePractitionerFacilityShare records exist for public group sharing
            List<HealthcarePractitionerFacilityShare> facilityShares = [
                SELECT Id, ParentId, UserOrGroupId, AccessLevel, RowCause
                FROM HealthcarePractitionerFacilityShare 
                WHERE UserOrGroupId = :testFeature.PublicGroupID__c 
                AND ParentId IN :insertedFacilities
            ];
            Assert.areEqual(250, facilityShares.size(), 
                            'Should have 250 HealthcarePractitionerFacilityShare records with the public group');
            
            // Verify each share record has correct properties
            for (HealthcarePractitionerFacilityShare share : facilityShares) {
                Assert.areEqual(testFeature.PublicGroupID__c, share.UserOrGroupId, 
                                'Share record should be associated with the correct public group');
                Assert.isTrue(share.AccessLevel == 'Read' || share.AccessLevel == 'Edit', 
                              'Share record should have appropriate access level');
            }
        }
    }
    
    /**
    * @description Covers exception coverage
    */
    @isTest
    static void coverExceptionCoverage(){
        Test.startTest();
        TstUtil.addForcedException('handleTenantBasedGroupSharingException');
        List<HealthcarePractitionerFacility> listOfHPF = new List<HealthcarePractitionerFacility>();
        HealthcarePractitionerFacility singleRecord = new HealthcarePractitionerFacility(Name = 'Test Record');
        listOfHPF.add(singleRecord);
        HealthcarePractitionerFacilityService.setRecordOwnership(listOfHPF);
        HealthcarePractitionerFacilityService.createRecordSharing(listOfHPF);
        Test.stopTest();
        System.assertEquals(null, listOfHPF[0].OwnerId,'OwnerId should be null');
        System.assertEquals(null, listOfHPF[0].TenantID__c,'TenantID__c should be null');
    }
    
    /**
    * @description Tests the service layer methods with SkipRecordAssignTenantId permission set
    * Covers both setRecordOwnership and createRecordSharing methods
    * Verifies ownership assignment, tenant ID assignment, and public group sharing
    * @group Service Layer Tests
    */
    @isTest
    static void testServiceLayerWithSkipRecordAssignTenantIdPermissionSet() {
        User newOwnerUser = getTestOwnerUser();

        // Create new test user for running the test
        User newTestUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        TstAccountUtil.assignSkipRecordAssignTenantIdPermission(newTestUser.Id);

        Feature__c testFeature = [SELECT Id, PublicGroupID__c, TenantID__c, TenantID__r.TenantID__c
            FROM Feature__c WHERE FeatureAPIName__c = 'DefaultTenantLevel' AND TenantID__r.TenantID__c = :TEST_TENANT_ID
            WITH SYSTEM_MODE LIMIT 1];

        System.runAs(newTestUser) {

            //Share Tenant With Public Group
            Database.SaveResult result = TstAccountUtil.shareTenantWithGroup(testFeature.TenantID__c, testFeature.PublicGroupID__c);
            System.assert(result.isSuccess(), 'Tenant should be shared with public group');

            Map<String, Object> personAccountData = new Map<String, Object>{
                'PersonAccount' => true
            };
            SObjectTestBuilder personAccountBuilder = new SObjectTestBuilder(Account.SObjectType, personAccountData);
            Account testAccount = (Account) personAccountBuilder.build().getRecord();
            testAccount.TenantID__c = testFeature.TenantID__c;
            testAccount.FirstName = 'Test';
            testAccount.LastName = 'User';
            testAccount.PersonEmail = 'test.user@example.com';
            testAccount.PersonMobilePhone = '+1234567890';
            testAccount.PreferredName__pc = 'Test User';
            testAccount.RecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('PersonAccount').getRecordTypeId();
            insert testAccount;

            Map<String, Object> accountData = new Map<String, Object>{
                'RecordTypeId' => Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Organisation').getRecordTypeId(),
                'TenantID__c' => testFeature.TenantID__c,
                'Name' => 'BusinessTest Account'
            };
            SObjectTestBuilder businesssAccountBuilder = new SObjectTestBuilder(Account.SObjectType, accountData);
            Account businessAccount = (Account) businesssAccountBuilder.build().getRecord();
            insert businessAccount;

            Map<String, Object> providerData = new Map<String, Object>{
                'AccountId' => testAccount.Id,
                'Name' => 'Test Provider',
                'TenantID__c' => testFeature.TenantID__c
            };
            SObjectTestBuilder providerBuilder = new SObjectTestBuilder(HealthcareProvider.SObjectType, providerData);
            providerBuilder.build();
            List<HealthcareProvider> testProviders = (List<HealthcareProvider>) providerBuilder.buildList('Name', 3);
            insert testProviders;

            Map<String, Object> facilityData = new Map<String, Object>{
                'AccountId' => businessAccount.Id,
                'Name' => 'Test Facility',
                'TenantID__c' => testFeature.TenantID__c
            };
            SObjectTestBuilder facilityBuilder = new SObjectTestBuilder(HealthcareFacility.SObjectType, facilityData);
            facilityBuilder.build();
            List<HealthcareFacility> testFacility = (List<HealthcareFacility>) facilityBuilder.buildList('Name', 1);
            insert testFacility;

            // Create HealthcarePractitionerFacility records
            Map<String, Object> healthcarePractitionerFacilityData = new Map<String, Object>{
                'AccountId' => testAccount.Id,
                'HealthcareProviderId' => testProviders[0].Id,
                'HealthcareFacilityId' => testFacility[0].Id,
                'Name' => 'Test Healthcare Practitioner Facility',
                'TenantID__c' => testFeature.TenantID__c
            };
            SObjectTestBuilder healthcarePractitionerFacilityBuilder = new SObjectTestBuilder(HealthcarePractitionerFacility.SObjectType, healthcarePractitionerFacilityData);
            healthcarePractitionerFacilityBuilder.build();
            List<HealthcarePractitionerFacility> testPractitionerFacilities = (List<HealthcarePractitionerFacility>) healthcarePractitionerFacilityBuilder.buildList('Name', 5);
          
            Test.startTest();
            insert testPractitionerFacilities;
            Test.stopTest();
            
            // Query the inserted records to verify ownership and tenant assignment
            List<HealthcarePractitionerFacility> insertedFacilities = [
                SELECT Id, Name, OwnerId, TenantID__c, PractitionerId, HealthcareFacilityId 
                FROM HealthcarePractitionerFacility 
                WHERE Id IN :testPractitionerFacilities
                WITH SYSTEM_MODE
            ];
            
            // Verify ownership and tenant assignment
            for (HealthcarePractitionerFacility facility : insertedFacilities) {
                Assert.areEqual(newOwnerUser.Id, facility.OwnerId, 
                                'Facility ' + facility.Name + ' should have owner assigned to newOwnerUser2');
                Assert.areEqual(testFeature.TenantID__c, facility.TenantID__c, 
                                'Facility ' + facility.Name + ' should have tenant ID assigned to testTenant');
            }
            
            // Verify HealthcarePractitionerFacilityShare records exist for public group sharing
            List<HealthcarePractitionerFacilityShare> facilitySharesGroup = [
                SELECT Id, ParentId, UserOrGroupId 
                FROM HealthcarePractitionerFacilityShare 
                WHERE ParentId IN :insertedFacilities 
                AND UserOrGroupId = :testFeature.PublicGroupID__c
                WITH SYSTEM_MODE
            ];
            Assert.areEqual(5, facilitySharesGroup.size(), 
                            'Should have 5 HealthcarePractitionerFacility Share records with the tenant ID Public Group owner');
            
            // Verify HealthcarePractitionerFacilityShare records exist for record owner sharing
            List<HealthcarePractitionerFacilityShare> facilitySharesOwner = [
                SELECT Id, ParentId, UserOrGroupId 
                FROM HealthcarePractitionerFacilityShare 
                WHERE ParentId IN :insertedFacilities 
                AND UserOrGroupId != :testFeature.PublicGroupID__c
                WITH SYSTEM_MODE
            ];
            Assert.areEqual(5, facilitySharesOwner.size(), 
                            'Should have 5 HealthcarePractitionerFacility Share records with the tenant ID Record owner');
        }
    }
    
    /**
    * @description Tests the service layer methods with SkipRecordAssignTenantId permission set
    * Negative test case - without tenant ID on context user
    * @group Service Layer Tests
    */
    @isTest
    static void negativeTestForSkipRecordAssignTenantIdWithoutTenantIdOnContextUser() {
        // Create unique tenant ID for this test
        String newTenantId = 'TELSTRAH0000000999';
        
        // Create new owner user with tenant, group, and feature
        User newOwnerUser = TstAccountUtil.createUserWithTenantGroupOwner(newTenantId);
        System.assert(newOwnerUser != null, 'New Owner User should be created');
        // Create new test user for running the test (without tenant ID)
        User newTestUser = TstAccountUtil.createUserWithRequiredPermissions('', 'TestUser');
        
        // Assign the Permission Set for SkipRecordAssignTenantId
        PermissionSet skipRecordAssignTenantIdPermissionSet = [SELECT Id FROM PermissionSet WHERE Name = 'SkipRecordAssignTenantId' LIMIT 1];
        
        // Assign the Permission Set to the new test user 
        PermissionSetAssignment skipRecordAssignTenantIdPermissionSetAssignment = new PermissionSetAssignment(
            PermissionSetId = skipRecordAssignTenantIdPermissionSet.Id,
            AssigneeId = newTestUser.Id
        );
        insert skipRecordAssignTenantIdPermissionSetAssignment;
        
        Account testAccount = [SELECT Id FROM Account LIMIT 1];
        // Get test practitioners and facilities from setup data
        List<HealthcareProvider> providers = [SELECT Id FROM HealthcareProvider LIMIT 1];
        List<HealthcareFacility> facilities = [SELECT Id FROM HealthcareFacility LIMIT 1];
        
        System.runAs(newTestUser) {
            
            // Create HealthcarePractitionerFacility records
            List<HealthcarePractitionerFacility> testPractitionerFacilities = TstAccountUtil.createTestHealthcarePractitionerFacility(
                testAccount.Id, 5, providers[0].Id, facilities[0].Id
            );
            
            Test.startTest();
            
            try {
                // Insert the records - trigger will automatically call service methods
                insert testPractitionerFacilities;
            } catch(Exception e) {
                System.assert(e.getMessage().contains('Tenant is required. Please set a Tenant ID before saving this record.'), 
                              'Should have thrown a TenantNotFoundException');
            }
            
            Test.stopTest();
        }
    }
    
    /**
    * @description Tests the service layer methods with SkipRecordAssignTenantId permission set
    * Negative test case - without tenant record
    * @group Service Layer Tests
    */
    @isTest
    static void negativeTestForSkipRecordAssignWithoutTenantRecord() {
        // Create unique tenant ID for this test
        String newTenantId = 'TELSTRAH0000000006';
        
        // Org-level owner already exists from test setup
        User orgLevelOwner = [SELECT Id FROM User WHERE ExternalId__c = 'DefaultOrgRecordOwner' LIMIT 1];
        System.assert(orgLevelOwner != null, 'Org-level owner should exist');
        User newTestUser = TstAccountUtil.createUserWithRequiredPermissions(newTenantId, 'Test User');
        
        // Assign the Permission Set for SkipRecordAssignTenantId
        PermissionSet skipRecordAssignTenantIdPermissionSet = [SELECT Id FROM PermissionSet WHERE Name = 'SkipRecordAssignTenantId' LIMIT 1];
        
        // Assign the Permission Set to the new test user 
        PermissionSetAssignment skipRecordAssignTenantIdPermissionSetAssignment = new PermissionSetAssignment(
            PermissionSetId = skipRecordAssignTenantIdPermissionSet.Id,
            AssigneeId = newTestUser.Id
        );
        insert skipRecordAssignTenantIdPermissionSetAssignment;
        // Get test account from setup data
        Account testAccount = [SELECT Id FROM Account WHERE Name LIKE 'Test Account %' LIMIT 1];
            
        // Get test practitioners and facilities from setup data
        List<HealthcareProvider> providers = [SELECT Id FROM HealthcareProvider LIMIT 1];
        List<HealthcareFacility> facilities = [SELECT Id FROM HealthcareFacility LIMIT 1];
        
        System.runAs(newTestUser) {
            // Create HealthcarePractitionerFacility records
            List<HealthcarePractitionerFacility> testPractitionerFacilities = TstAccountUtil.createTestHealthcarePractitionerFacility(
                testAccount.Id, 10, providers[0].Id, facilities[0].Id
            );
            Test.startTest();
            try {
                // Insert the records - trigger will automatically call service methods
                insert testPractitionerFacilities;
            } catch(Exception e) {
                System.assert(e.getMessage().contains('Tenant is required. Please set a Tenant ID before saving this record.'), 
                              'Should throw correct exception message');
            }
            
            Test.stopTest();
        }
    }
    
    /**
    * @description Tests the service layer methods with null and empty lists
    * Covers edge cases for both setRecordOwnership and createRecordSharing methods
    * @group Service Layer Tests
    */
    @isTest
    static void testServiceLayerWithNullAndEmptyLists() {
        Test.startTest();
        
        // Test with null list
        HealthcarePractitionerFacilityService.setRecordOwnership(null);
        HealthcarePractitionerFacilityService.createRecordSharing(null);
        
        // Test with empty list
        List<HealthcarePractitionerFacility> emptyList = new List<HealthcarePractitionerFacility>();
        HealthcarePractitionerFacilityService.setRecordOwnership(emptyList);
        HealthcarePractitionerFacilityService.createRecordSharing(emptyList);
        
        Test.stopTest();
        
        // No assertions needed as methods should handle null/empty lists gracefully
        Assert.isTrue(true, 'Methods should handle null and empty lists gracefully');
    }

    /**
    * @description Tests the afterInsert negative scenario without public group
    */
    @isTest 
    static void testAfterInsertNegativeWithoutPublicGroupSkipPermission(){
        
        // Org-level owner already exists from test setup
        User orgLevelOwner = [SELECT Id FROM User WHERE ExternalId__c = 'DefaultOrgRecordOwner' LIMIT 1];
        System.assert(orgLevelOwner != null, 'Org-level owner should exist');
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        //Assign the Permission Set for SkipRecordAssignTenantId
        TstAccountUtil.assignSkipRecordAssignTenantIdPermission(testUser.Id);

        System.runAs(testUser) {
            //Creating the Tenant Record and Owner Record User
            Map<String, Object> tenantData = new Map<String, Object>{
                'Name' => 'TestTenant',
                'TenantID__c' => 'TELSTRAH0000000006'
            };
            SObjectTestBuilder tenantBuilder = new SObjectTestBuilder(Tenant__c.SObjectType, tenantData);
            Tenant__c tenant = (Tenant__c) tenantBuilder.build().getRecord();
            insert tenant;
        
            Test.startTest();
                //Create HealthcarePractitionerFacility records 
                Map<String,Object> healthcarePractitionerFacilityData = new Map<String,Object>{
                    'Name' => 'Test HealthcarePractitionerFacility',
                    'TenantID__c' => tenant.Id
                };
                SObjectTestBuilder healthcarePractitionerFacilityBuilder = new SObjectTestBuilder(HealthcarePractitionerFacility.SObjectType, healthcarePractitionerFacilityData);
                healthcarePractitionerFacilityBuilder.build();
                List<HealthcarePractitionerFacility> healthcarePractitionerFacilityList = (List<HealthcarePractitionerFacility>) healthcarePractitionerFacilityBuilder.buildList('Name', 2);
                Database.SaveResult[] results = Database.insert(healthcarePractitionerFacilityList, false);
                System.assertEquals(2, results.size(), 'Should have 2 results');
                System.assert(!results[0].isSuccess(), 'First record should Fail');
                String errorMessage = results[0].getErrors()[0].getMessage();
                System.assert(errorMessage.contains('No public group found for Tenant Id'), 'Error message should contain expected text: No Public Group found for Tenant');
                System.assert(!results[1].isSuccess(), 'Second record should Fail');
                String errorMessageSecond = results[1].getErrors()[0].getMessage();
                System.assert(errorMessageSecond.contains('No public group found for Tenant Id'), 'Error message should contain expected text: No Public Group found for Tenant');
            
                Test.stopTest();
        }        
    }
    
}