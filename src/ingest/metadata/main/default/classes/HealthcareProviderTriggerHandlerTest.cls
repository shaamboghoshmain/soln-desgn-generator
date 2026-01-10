/**
 * @description Comprehensive test class for HealthcareProviderTriggerHandler
 * Tests trigger handler methods with positive and negative scenarios
 * @group Trigger Tests
 * @see HealthcareProviderTriggerHandler
 * @see HealthcareProviderService
 */
@isTest
private class HealthcareProviderTriggerHandlerTest {
    
    private static final String TEST_TENANT_ID = 'TELSTRAH0000000003';
    private static final String TEST_PROVIDER_NAME = 'Test HealthcareProvider';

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
            //Create Test HealthcareProvider Records
            List<HealthcareProvider> testProviders = TstAccountUtil.createTestHealthcareProviders(testAccount.Id, 3);
            insert testProviders;
        }
        
    }

    /**
     * @description Tests the constructor
     */
    @isTest
    static void testConstructor() {
        // Positive test - constructor should work
        // Get pre-created providers from setup
        List<HealthcareProvider> testProviders = getTestHealthcareProviders();
        Assert.areEqual(3, testProviders.size(), 'Should have 3 test providers from setup');
        Assert.isNotNull(testProviders[0].Id, 'First provider should have valid ID');
        Assert.areEqual(TEST_PROVIDER_NAME + ' 0', testProviders[0].Name, 'Provider name should match');
    }

    /**
     * @description Tests the exception class
     */
    @isTest
    static void testExceptionClass() {
        // Positive test - exception class should work
        HealthcareProviderTriggerHandler.HealthcareProviderTriggerHandlerException ex = 
            new HealthcareProviderTriggerHandler.HealthcareProviderTriggerHandlerException('Test message');
        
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
            // Get test account
            Account testAccount = [SELECT Id FROM Account WHERE Name LIKE 'Test Account %' LIMIT 1];
            
            Test.startTest();
            HealthcareProvider newProvider = TstAccountUtil.createTestHealthcareProviders(testAccount.Id, 1)[0];
            insert newProvider; 
            Test.stopTest();
            
            // Verify the provider was processed by handler
            HealthcareProvider insertedProvider = [
                SELECT Id, Name, OwnerId, TenantID__c, AccountId 
                FROM HealthcareProvider 
                WHERE Id = :newProvider.Id
            ];
            
            Assert.isNotNull(insertedProvider.Id, 'Provider should have valid ID');
            Assert.isNotNull(insertedProvider.OwnerId, 'Provider should have owner assigned');
            Assert.isNotNull(insertedProvider.TenantID__c, 'Provider should have tenant ID assigned');
            Assert.areEqual(testAccount.Id, insertedProvider.AccountId, 'Account ID should match');
        }
    }

    /**
     * @description Tests the beforeInsert negative scenario without context tenant ID
     */
    @isTest
    static void testBeforeInsertNegativeWithoutContextTenantId() {

        User testUser = TstAccountUtil.createUserWithRequiredPermissions('', 'Test User');
        //Get Test Account that has been created in the setup
        Account testAccount = [SELECT Id FROM Account WHERE Name LIKE 'Test Account %' LIMIT 1];
        System.runAs(testUser) {
            Test.startTest();
            try{
                //Create HealthcareProvider records 
               List<HealthcareProvider> testProviders = TstAccountUtil.createTestHealthcareProviders(testAccount.Id, 200);
               insert testProviders;
            }catch(Exception e){
                System.assert(e.getMessage().contains('Context user does not have Tenant Id set'), 'Should throw correct exception message');
            }
            Test.stopTest();
        }

    }

    /**
     * @description Tests the beforeInsert negative scenario without record owner user
     */
    @isTest
    static void testBeforeInsertNegativeWithoutRecordOwnerUser(){
        User ownerUser = getTestOwnerUser();
        ownerUser.isActive = false;
        update ownerUser;
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        //Get Test Account that has been created in the setup
        Account testAccount = [SELECT Id FROM Account WHERE Name LIKE 'Test Account %' LIMIT 1];
        System.runAs(testUser) {
            Test.startTest();
            try{
                clearCache();
                //Create HealthcareProvider records 
                List<HealthcareProvider> testProviders = TstAccountUtil.createTestHealthcareProviders(testAccount.Id, 200);
                insert testProviders;
            }catch(Exception e){
                System.assert(e.getMessage().contains('No org-level Record Owner User found with ExternalId__c "DefaultOrgRecordOwner'), 'Should throw correct exception message');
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
        System.runAs(testUser) {
            Test.startTest();
            try{
                //Create HealthcareProvider records 
                List<HealthcareProvider> testProviders = TstAccountUtil.createTestHealthcareProviders(testAccount.Id, 200);
                insert testProviders;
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
        //Get Test Account that has been created in the setup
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
                //Create HealthcareProvider records 
                List<HealthcareProvider> testProviders = TstAccountUtil.createTestHealthcareProviders(testAccount.Id, 200);
                insert testProviders;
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
        HealthcareProviderService.setRecordOwnership(null);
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
        List<HealthcareProvider> emptyList = new List<HealthcareProvider>();
        // This should not throw exception but should log warning
        HealthcareProviderService.setRecordOwnership(emptyList);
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
            // Get test account
            Account testAccount = [SELECT Id FROM Account WHERE Name LIKE 'Test Account %' LIMIT 1];
            Test.startTest();
            HealthcareProvider newProvider = TstAccountUtil.createTestHealthcareProviders(testAccount.Id, 1)[0];
            insert newProvider;
            Test.stopTest();
            
            // Verify the provider was processed by handler
            HealthcareProvider insertedProvider = [
                SELECT Id, Name, OwnerId, TenantID__c, AccountId 
                FROM HealthcareProvider 
                WHERE Id = :newProvider.Id
            ];
            Assert.isNotNull(insertedProvider.Id, 'Provider should have valid ID');
            Assert.isNotNull(insertedProvider.OwnerId, 'Provider should have owner assigned');
            Assert.isNotNull(insertedProvider.TenantID__c, 'Provider should have tenant ID assigned');
            Assert.areEqual('Test HealthcareProvider 0', insertedProvider.Name, 'Provider name should match');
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
        HealthcareProviderService.createRecordSharing(null);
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
        List<HealthcareProvider> emptyList = new List<HealthcareProvider>();
        // This should not throw exception but should log warning
        HealthcareProviderService.createRecordSharing(emptyList);
        Test.stopTest();
        // No assertion needed as method should handle empty list gracefully
        Assert.isTrue(true, 'Method should handle empty list gracefully');
    }

    /**
     * @description Tests the service layer assignOwnerAndTenantId positive scenario
     */
    @isTest
    static void testServiceLayerAssignOwnerAndTenantIdPositive() {
        
        // Get test user and run as them
        User ownerUser = getTestOwnerUser();
        Tenant__c testTenant = [SELECT Id, TenantID__c, Name FROM Tenant__c WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        System.runAs(testUser) {
            // Get test account
            Account testAccount = [SELECT Id FROM Account WHERE Name LIKE 'Test Account %' LIMIT 1];
            // Create providers without inserting
            List<HealthcareProvider> testProviders = TstAccountUtil.createTestHealthcareProviders(testAccount.Id, 2);
            Test.startTest();
            // Test the service method directly
            HealthcareProviderService.setRecordOwnership(testProviders);
            Test.stopTest();

            // Verify owners and tenant IDs were assigned
            for (HealthcareProvider provider : testProviders) {
                System.assertEquals(ownerUser.Id, provider.OwnerId, 'Provider should have owner assigned');
                System.assertEquals(testTenant.Id, provider.TenantID__c, 'Provider should have tenant ID assigned');
            }
        }
    }

    /**
     * @description Tests the service layer handleTenantBasedGroupSharing positive scenario
     */
    @isTest
    static void testServiceLayerHandleTenantBasedGroupSharingPositive() {

        //Get Tenant and Feature record
        Tenant__c testTenant = TstAccountUtil.getTenantRecord(TEST_TENANT_ID);
        Feature__c testFeature = TstAccountUtil.getFeatureRecord('DefaultTenantLevel', testTenant.Id);
        // Get test user and run as them
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        System.runAs(testUser) {
            // Get existing providers
            List<HealthcareProvider> existingProviders = getTestHealthcareProviders();
            Test.startTest();
            List<HealthcareProviderShare> providerShares = [SELECT Id, ParentId, UserOrGroupId FROM HealthcareProviderShare WHERE UserOrGroupId = :testFeature.PublicGroupID__c AND ParentId IN :existingProviders];
            Test.stopTest();
            // Verify method completed without exception
            Assert.areEqual(3, providerShares.size(), 'Should have 3 HeathcareProvider Share Record with the public group');
        }
    }       

    /**
     * @description Gets test user from setup data
     * @return User record
     */
    public static User getTestOwnerUser() {
        return [
            SELECT Id, TenantID__c, LastName, ExternalId__c 
            FROM User 
            WHERE LastName = 'RecordOwner'
            AND ExternalId__c = 'DefaultOrgRecordOwner'
            AND IsActive = true 
            LIMIT 1
        ];
    }

    /**
     * @description Gets test HealthcareProvider records from setup data
     * @return List of HealthcareProvider records
     */
    public static List<HealthcareProvider> getTestHealthcareProviders() {
        return [
            SELECT Id, Name, InternalName__c, OwnerId, TenantID__c, AccountId, Status, ExternalID__c
            FROM HealthcareProvider 
            WHERE Name LIKE :TEST_PROVIDER_NAME + '%'
            ORDER BY Name
        ];
    }

     /**
     * @description Comprehensive test method that inserts 500 HealthcareProvider records
     * Verifies ownership assignment, tenant ID assignment, and public group sharing
     * Creates all new test data including users, tenant, feature, and public group
     * @group Integration Tests
     */
    @isTest
    static void testBulkInsert500ProvidersWithOwnershipAndSharing() {
        User newOwnerUser = getTestOwnerUser();
        
        User newTestUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        // Get tenant record for verification
        Tenant__c tenantRecord = [SELECT Id, TenantID__c FROM Tenant__c WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        // Get feature record with public group
        Feature__c featureRecord = [
            SELECT Id, PublicGroupID__c 
            FROM Feature__c 
            WHERE FeatureAPIName__c = 'DefaultTenantLevel' 
            AND TenantID__c = :tenantRecord.Id 
            LIMIT 1
        ];
        System.runAs(newTestUser) {
            // Create test account
            Account testAccount = TstAccountUtil.createTestAccounts(1)[0];
            insert testAccount;
            Test.startTest();
            // Create and insert 500 HealthcareProvider records
            List<HealthcareProvider> bulkProviders = TstAccountUtil.createTestHealthcareProviders(testAccount.Id, 250);
            insert bulkProviders;
            Test.stopTest();
            // Verify all 500 records were inserted
            List<HealthcareProvider> insertedProviders = [
                SELECT Id, Name, OwnerId, TenantID__c, AccountId 
                FROM HealthcareProvider 
                WHERE Id IN :bulkProviders
            ];
            
            Assert.areEqual(250, insertedProviders.size(), 'Should have inserted exactly 500 HealthcareProvider records');
            // Verify ownership and tenant assignment for all records
            for (HealthcareProvider provider : insertedProviders) {
                Assert.areEqual(newOwnerUser.Id, provider.OwnerId, 
                    'Provider ' + provider.Name + ' should have owner assigned to newOwnerUser');
                Assert.areEqual(tenantRecord.Id, provider.TenantID__c, 
                    'Provider ' + provider.Name + ' should have tenant ID assigned to tenantRecord');
                Assert.areEqual(testAccount.Id, provider.AccountId, 
                    'Provider ' + provider.Name + ' should be associated with test account');
            }
            // Verify HealthcareProviderShare records exist for public group sharing
            List<HealthcareProviderShare> providerShares = [
                SELECT Id, ParentId, UserOrGroupId, AccessLevel, RowCause
                FROM HealthcareProviderShare 
                WHERE UserOrGroupId = :featureRecord.PublicGroupID__c 
                AND ParentId IN :insertedProviders
            ];
            Assert.areEqual(250, providerShares.size(), 
                'Should have 250 HealthcareProviderShare records with the public group');
            // Verify each share record has correct properties
            for (HealthcareProviderShare share : providerShares) {
                Assert.areEqual(featureRecord.PublicGroupID__c, share.UserOrGroupId, 
                    'Share record should be associated with the correct public group');
                Assert.isTrue(share.AccessLevel == 'Read' || share.AccessLevel == 'Edit', 
                    'Share record should have appropriate access level');
            }
            // Additional verification: Ensure all inserted records can be queried back
            List<HealthcareProvider> verificationQuery = [
                SELECT Id, Name, OwnerId, TenantID__c, AccountId, Status
                FROM HealthcareProvider 
                WHERE AccountId = :testAccount.Id
                AND OwnerId = :newOwnerUser.Id
                AND TenantID__c = :tenantRecord.Id
            ];
            Assert.areEqual(250, verificationQuery.size(), 
                'Should be able to query back all 250 records with correct ownership and tenant assignment');
        }
    }

    /**
     * @description Covers exception coverage
     */
    @isTest
    static void coverExceptionCoverage(){
        Test.startTest();
        TstUtil.addForcedException('handleTenantBasedGroupSharingException');
        TstUtil.addForcedException('assignOwnerAndTenantIdException');
        List<HealthcareProvider> listOfHPF = new List<HealthcareProvider>();
        HealthcareProvider singleRecord = new HealthcareProvider(Name = 'Test Record');
        listOfHPF.add(singleRecord);
        HealthcareProviderService.setRecordOwnership(listOfHPF);
        HealthcareProviderService.createRecordSharing(listOfHPF);
		Test.stopTest();
        System.assertEquals(null, listOfHPF[0].OwnerId, 'Owner ID should be null');
        System.assertEquals(null, listOfHPF[0].TenantID__c, 'Tenant ID should be null');
    }

    /**
     * @description Tests the service layer methods with SkipRecordAssignTenantId permission set
     * Positive test case Test Sharing Records 
     * @group Service Layer Tests
     */
    @isTest 
    static void positiveTestForskipRecordAssignTenantId(){
        // Create new owner user with tenant, group, and feature
        User newOwnerUser = getTestOwnerUser();
        System.assert(newOwnerUser != null, 'New Owner User should be created');
        // Create new test user for running the test
        User newTestUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        newTestUser.TenantID__c = null;
        update newTestUser;
        TstAccountUtil.assignSkipRecordAssignTenantIdPermission(newTestUser.Id);
        Feature__c testFeature = [SELECT Id, PublicGroupID__c, TenantID__c, TenantID__r.TenantID__c
            FROM Feature__c WHERE FeatureAPIName__c = 'DefaultTenantLevel' AND TenantID__r.TenantID__c = :TEST_TENANT_ID
            WITH SYSTEM_MODE LIMIT 1];
        System.runAs(newTestUser) {
            List<HealthcareProvider> existingHCPs = [SELECT Id FROM HealthcareProvider];
            List<HealthcareProviderShare> existingProviderSharesGroup = [SELECT Id, ParentId, UserOrGroupId FROM HealthcareProviderShare  WHERE UserOrGroupId = :testFeature.PublicGroupID__c WITH SYSTEM_MODE];
            List<HealthcareProviderShare> existingProviderSharesOwner = [SELECT Id, ParentId, UserOrGroupId FROM HealthcareProviderShare  WHERE UserOrGroupId != :testFeature.PublicGroupID__c WITH SYSTEM_MODE];
        
            //Share Tenant With Public Group
            Database.SaveResult result = TstAccountUtil.shareTenantWithGroup(testFeature.TenantID__c, testFeature.PublicGroupID__c);
            System.assert(result.isSuccess(), 'Tenant should be shared with public group');
            //Create Test Account Record 
            List<Account> testAccount = TstAccountUtil.createTestAccounts(1);
            testAccount[0].TenantID__c = testFeature.TenantID__c;
            insert testAccount;
            // Create and insert 5 HealthcareProvider records
            List<HealthcareProvider> bulkProviders = TstAccountUtil.createTestHealthcareProviders(testAccount[0].Id, 5);
            for(HealthcareProvider provider : bulkProviders){
                provider.TenantID__c = testFeature.TenantID__c;
            }
            Test.startTest();
            insert bulkProviders;
            Map<Id, HealthcareProvider> insertedProviders = new Map<Id, HealthcareProvider>([SELECT Id, Name, OwnerId, TenantID__c, AccountId FROM HealthcareProvider WHERE TenantID__c = :testFeature.TenantID__c and OwnerId = :newOwnerUser.Id]);
            Assert.areEqual(5, insertedProviders.size() - existingHCPs.size(), 'Should have 5 HealthcareProvider records with the tenant ID and owner ID');
            // Check the HealthcareProvider Share records which are shared with the public group
            List<HealthcareProviderShare> providerSharesGroup = [SELECT Id, ParentId, UserOrGroupId FROM HealthcareProviderShare WHERE ParentId IN :insertedProviders.keySet() and UserOrGroupId = :testFeature.PublicGroupID__c WITH SYSTEM_MODE];
            Assert.areEqual(5, providerSharesGroup.size() - existingProviderSharesGroup.size(), 'Should have 5 HealthcareProvider Share records with the tenant ID Public Group owner');
            List<HealthcareProviderShare> providerSharesOwner = [SELECT Id, ParentId, UserOrGroupId FROM HealthcareProviderShare WHERE ParentId IN :insertedProviders.keySet() and UserOrGroupId != :testFeature.PublicGroupID__c WITH SYSTEM_MODE];
            Assert.areEqual(5, providerSharesOwner.size() - existingProviderSharesOwner.size(), 'Should have 5 HealthcareProvider Share records with the tenant ID Record owner');
            Test.stopTest();
        }
    }

    @isTest 
    static void negativeTestForskipRecordAssignTenantIdWithoutTenantId(){
        // Create unique tenant ID for this test
        String newTenantId = 'TELSTRAH0000000999';
      
        User newOwnerUser = getTestOwnerUser();
        // Create new test user for running the test
        User newTestUser = TstAccountUtil.createUserWithTenantGroupOwner(newTenantId);
        //Assign the Permission Set for SkipRecordAssignTenantId
        TstAccountUtil.assignSkipRecordAssignTenantIdPermission(newTestUser.Id);
        //Get Feature Record USING SOQL Mode
        Feature__c testFeature = [SELECT Id, PublicGroupID__c, TenantID__c, TenantID__r.TenantID__c
            FROM Feature__c WHERE FeatureAPIName__c = 'DefaultTenantLevel' AND TenantID__r.TenantID__c = :newTenantId
            WITH SYSTEM_MODE LIMIT 1];
        
        System.runAs(newTestUser) {

            //Share Tenant With Public Group
            Database.SaveResult result = TstAccountUtil.shareTenantWithGroup(testFeature.TenantID__c, testFeature.PublicGroupID__c);
            System.assert(result.isSuccess(), 'Tenant should be shared with public group');
            //Create Test Account Record 
            List<Account> testAccount = TstAccountUtil.createTestAccounts(1);  
            testAccount[0].TenantID__c = testFeature.TenantID__c;
            insert testAccount;
            // Create and insert 500 HealthcareProvider records
            List<HealthcareProvider> bulkProviders = TstAccountUtil.createTestHealthcareProviders(testAccount[0].Id, 5);
            for(HealthcareProvider provider : bulkProviders){
                provider.TenantID__c = testFeature.TenantID__c;
            }

            Test.startTest();
            insert bulkProviders;
            Map<Id, HealthcareProvider> insertedProviders = new Map<Id, HealthcareProvider>([SELECT Id, Name, OwnerId, TenantID__c, AccountId FROM HealthcareProvider WHERE TenantID__c = :testFeature.TenantID__c and OwnerId = :newOwnerUser.Id]);
            Assert.areEqual(5, insertedProviders.size(), 'Should have 5 HealthcareProvider records with the tenant ID and owner ID');
            // Check the HealthcareProvider Share records which are shared with the public group
            List<HealthcareProviderShare> providerSharesGroup = [SELECT Id, ParentId, UserOrGroupId FROM HealthcareProviderShare WHERE ParentId IN :insertedProviders.keySet() and UserOrGroupId = :testFeature.PublicGroupID__c WITH SYSTEM_MODE];
            Assert.areEqual(5, providerSharesGroup.size(), 'Should have 5 HealthcareProvider Share records with the tenant ID Public Group owner');
            List<HealthcareProviderShare> providerSharesOwner = [SELECT Id, ParentId, UserOrGroupId FROM HealthcareProviderShare WHERE ParentId IN :insertedProviders.keySet() and UserOrGroupId != :testFeature.PublicGroupID__c WITH SYSTEM_MODE];
            Assert.areEqual(5, providerSharesOwner.size(), 'Should have 5 HealthcareProvider Share records with the tenant ID Record owner');
            Test.stopTest();

        }
    }

    @isTest 
    static void negativeTestForskipRecordAssignTenantIdWOTenantIdOnContextUser(){
        // Create unique tenant ID for this test
        String newTenantId = 'TELSTRAH0000000999';
        // Create new owner user with tenant, group, and feature
        User newOwnerUser = TstAccountUtil.createUserWithTenantGroupOwner(newTenantId);
        System.assert(newOwnerUser != null, 'New Owner User should be created');
        // Create new test user for running the test
        User newTestUser = TstAccountUtil.createUserWithRequiredPermissions('','TestUser');
        //Assign the Permission Set for SkipRecordAssignTenantId
        PermissionSet skipRecordAssignTenantIdPermissionSet = [SELECT Id FROM PermissionSet WHERE Name = 'SkipRecordAssignTenantId' LIMIT 1];
        //Assign the Permission Set to the new test user 
        PermissionSetAssignment skipRecordAssignTenantIdPermissionSetAssignment = new PermissionSetAssignment(
            PermissionSetId = skipRecordAssignTenantIdPermissionSet.Id,
            AssigneeId = newTestUser.Id
        );
        insert skipRecordAssignTenantIdPermissionSetAssignment;
        Account testAccount = [SELECT Id FROM Account LIMIT 1];
        

        System.runAs(newTestUser) {
            // Create and insert 500 HealthcareProvider records
            List<HealthcareProvider> bulkProviders = TstAccountUtil.createTestHealthcareProviders(testAccount.Id, 5);

            Test.startTest();
            try{
                insert bulkProviders;
            } catch(Exception e){
                System.assert(e.getMessage().contains('Tenant is required. Please set a Tenant ID before saving this record.'), 'Should have thrown a TenantNotFoundException');
            }
            Test.stopTest();

        }
    }

    @isTest 
    static void negativeTestForskipRecordAssignWithoutTenantIdNoTenantRecord(){
        // Org-level owner already exists from test setup
        User orgLevelOwner = [SELECT Id FROM User WHERE ExternalId__c = 'DefaultOrgRecordOwner' LIMIT 1];
        System.assert(orgLevelOwner != null, 'Org-level owner should exist');

        // Get Test User
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];

        // Assign the Permission Set for SkipRecordAssignTenantId
        TstAccountUtil.assignSkipRecordAssignTenantIdPermission(testUser.Id);

        // Get Feature Record 
        Feature__c testFeature = [SELECT Id, PublicGroupID__c, TenantID__c, TenantID__r.TenantID__c
            FROM Feature__c WHERE FeatureAPIName__c = 'DefaultTenantLevel' AND TenantID__r.TenantID__c = :TEST_TENANT_ID
            WITH SYSTEM_MODE LIMIT 1];
        TstAccountUtil.shareTenantWithGroup(testFeature.TenantID__c, testFeature.PublicGroupID__c);
       
        System.runAs(testUser) {
            Test.startTest();
            try{
                //Create Test Account Record 
                Map<String, Object> accountData = new Map<String, Object>{
                    'Name' => 'Test Account',
                    'RecordTypeId' => Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Organisation').getRecordTypeId()
                };
                SObjectTestBuilder accountBuilder = new SObjectTestBuilder(Account.SObjectType, accountData);
                Account testAccount = (Account) accountBuilder.build().getRecord();
                insert testAccount;
                //Create HealthcareProvider records 
                Map<String, Object> providerData = new Map<String, Object>{
                    'Name' => 'Test Provider'
                };
                SObjectTestBuilder providerBuilder = new SObjectTestBuilder(HealthcareProvider.SObjectType, providerData);
                providerBuilder.build();
                List<HealthcareProvider> testProviders = (List<HealthcareProvider>) providerBuilder.buildList('Name', 10);
                insert testProviders;
            }catch(Exception e){
                System.assert(e.getMessage().contains('Tenant is required. Please set a Tenant ID before saving this record.'), 'Should throw correct exception message');
            }
            Test.stopTest();
        }
    }

    @isTest 
    static void negativeTestForskipRecordAssignWithoutRecordOwnerUser(){

        String newTenantId = 'TELSTRAH0000000005';

        // Get org-level owner and deactivate it to test error handling
        User orgLevelOwner = [SELECT Id, IsActive FROM User WHERE ExternalId__c = 'DefaultOrgRecordOwner' LIMIT 1];
        orgLevelOwner.isActive=false;
        update orgLevelOwner;

        // Create new test user with tenant ID
        User newTestUser = TstAccountUtil.createUserWithTenantGroupOwner(newTenantId);
        
        // Assign the Permission Set for SkipRecordAssignTenantId
        TstAccountUtil.assignSkipRecordAssignTenantIdPermission(newTestUser.Id);

        // Get Feature Record 
        Feature__c testFeature = [SELECT Id, PublicGroupID__c, TenantID__c, TenantID__r.TenantID__c
            FROM Feature__c WHERE FeatureAPIName__c = 'DefaultTenantLevel' AND TenantID__r.TenantID__c = :newTenantId
            WITH SYSTEM_MODE LIMIT 1];
        TstAccountUtil.shareTenantWithGroup(testFeature.TenantID__c, testFeature.PublicGroupID__c);

        System.runAs(newTestUser) {

            clearCache();

            Map<String, Object> providerData = new Map<String, Object>{
                'Name' => 'Test Provider',
                'TenantID__c' => testFeature.TenantID__c
            };
            SObjectTestBuilder providerBuilder = new SObjectTestBuilder(HealthcareProvider.SObjectType, providerData);
            providerBuilder.build();
            List<HealthcareProvider> testProviders = (List<HealthcareProvider>) providerBuilder.buildList('Name', 10);
            Test.startTest();
            try{
                insert testProviders;
            }catch(Exception e){
                
                System.assert(e.getMessage().contains('No org-level Record Owner User found with ExternalId__c "DefaultOrgRecordOwner'), 'Should throw correct exception message');
            }
            Test.stopTest();
        }
    }

    @isTest 
    static void positiveTestForskipRecordAssignTenantIdEdgeCase(){
        User newOwnerUser = getTestOwnerUser();
        System.assert(newOwnerUser != null, 'New Owner User should be available');
        newOwnerUser.isActive=false;
        update newOwnerUser;
        // Create new test user for running the test
        User newTestUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        TstAccountUtil.assignSkipRecordAssignTenantIdPermission(newTestUser.Id);
        //Assign the Permission Set for SkipRecordAssignTenantId
        Feature__c testFeature = [SELECT Id, PublicGroupID__c, TenantID__c, TenantID__r.TenantID__c
            FROM Feature__c WHERE FeatureAPIName__c = 'DefaultTenantLevel' AND TenantID__r.TenantID__c = :TEST_TENANT_ID
            WITH SYSTEM_MODE LIMIT 1];
       
        System.runAs(newTestUser) {
            //Share Tenant With Public Group
            Database.SaveResult result = TstAccountUtil.shareTenantWithGroup(testFeature.TenantID__c, testFeature.PublicGroupID__c);
            System.assert(result.isSuccess(), 'Tenant should be shared with public group');
            // Create and insert 5 HealthcareProvider records
            Test.startTest();
            try{
                clearCache();
                Map<String, Object> providerData = new Map<String, Object>{
                    'Name' => 'Test Provider',
                    'TenantID__c' => testFeature.TenantID__c
                };
                SObjectTestBuilder providerBuilder = new SObjectTestBuilder(HealthcareProvider.SObjectType, providerData);
                providerBuilder.build();
                List<HealthcareProvider> testProviders = (List<HealthcareProvider>) providerBuilder.buildList('Name', 5);
                insert testProviders;
            }catch(Exception e){
                System.assert(e.getMessage().contains('No org-level Record Owner User found with ExternalId__c "DefaultOrgRecordOwner'), 'Should throw correct exception message');
            }
            Test.stopTest();
        }
    }

    @isTest 
    static void negativeTestMixNoTenantRecordAvailable(){

        // Get Test User
        User newTestUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        // Assign the Permission Set for SkipRecordAssignTenantId
        TstAccountUtil.assignSkipRecordAssignTenantIdPermission(newTestUser.Id);

        Feature__c testFeature = [SELECT Id, PublicGroupID__c, TenantID__c, TenantID__r.TenantID__c
            FROM Feature__c WHERE FeatureAPIName__c = 'DefaultTenantLevel' AND TenantID__r.TenantID__c = :TEST_TENANT_ID
            WITH SYSTEM_MODE LIMIT 1];

        System.runAs(newTestUser) {

            //Share Tenant With Public Group
            Database.SaveResult result = TstAccountUtil.shareTenantWithGroup(testFeature.TenantID__c, testFeature.PublicGroupID__c);
            System.assert(result.isSuccess(), 'Tenant should be shared with public group');

            //Get Record Type
            Id providerRecordTypeId = Schema.SObjectType.HealthcareProvider.getRecordTypeInfosByDeveloperName().get('Organisation').getRecordTypeId();
            if(providerRecordTypeId == null){
                providerRecordTypeId = Schema.SObjectType.HealthcareProvider.getRecordTypeInfosByDeveloperName().get('Practitioner').getRecordTypeId();
            }

            Map<String, Object> healthcareProviderData = new Map<String, Object>{
                'Name' => 'Test Healthcare Provider',
                'RecordTypeId' => providerRecordTypeId
            };
            SObjectTestBuilder healthcareProviderBuilder = new SObjectTestBuilder(HealthcareProvider.SObjectType, healthcareProviderData);
            healthcareProviderBuilder.build();
            List<HealthcareProvider> healthcareProviderList = (List<HealthcareProvider>) healthcareProviderBuilder.buildList('Name', 2);
            healthcareProviderList[0].TenantID__c = testFeature.TenantID__c;
            Test.startTest();
                // Use Database.insert with partial success
            Database.SaveResult[] results = Database.insert(healthcareProviderList, false, AccessLevel.SYSTEM_MODE);
            System.assertEquals(2, results.size(), 'Should have 2 results');
            System.assert(results[0].isSuccess(), 'First record should succeed');
            System.assert(!results[1].isSuccess(), 'Second record should fail');
            String errorMessage = results[1].getErrors()[0].getMessage();
            System.assert(errorMessage.contains('Tenant is required. Please set a Tenant ID before saving this record.'), 'Error message should contain expected text: Tenant is required. Please set a Tenant ID before saving this record.');
        }
    }

    /**
     * @description Helper method to clear the cache 
     */
    private static void clearCache() {
        CacheManager.getSessionCache().removeAll();
        CacheManager.getOrganizationCache().removeAll();
    }
}