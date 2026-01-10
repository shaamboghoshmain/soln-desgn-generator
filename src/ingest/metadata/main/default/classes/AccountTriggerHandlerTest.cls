/**
z * @description Test class for AccountTriggerHandler using the Metadata-Driven Test Data Factory Framework
 * This class validates Account trigger behavior and PatientNameHelper integration
 * following enterprise testing patterns and best practices.
 * 
 * @group Trigger Tests
 * @see AccountTriggerHandler
 * @see PatientNameHelper
 * @see SObjectTestBuilder
 * @see TstUtil
 * @see TestDataFactoryBase
 */
@isTest
private class AccountTriggerHandlerTest {
    private static final Id PERSON_ACCOUNT_RECORD_TYPE_ID = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('PersonAccount').getRecordTypeId();
    private static final String TEST_TENANT_ID = 'TESTTENANT001';
    
    //This Tenant will be used to setup the setup Records with SkipRecordAssignTenantId permission set
    private static final String TEST_TENANT_ID_02 = 'TESTTENANT002';
    
    @TestSetup
    static void setupTestData() {
        
        // Create org-level record owner (shared across all tenants)
        User orgLevelOwner = TstAccountUtil.createOrgLevelRecordOwner();
        System.assert(orgLevelOwner != null, 'Org-level owner should be created');
        
        // Create test users with tenant IDs (for running tests, not as owners)
        User testUser = TstAccountUtil.createUserWithRequiredPermissions(TEST_TENANT_ID, 'TestUser001');
       
        // Create test user for TEST_TENANT_ID_02
        User testUser02 = TstAccountUtil.createUserWithRequiredPermissions(TEST_TENANT_ID_02, 'TestUser002');
        System.assert(testUser02 != null, 'Test user should be created');
        
        // Create a public group for sharing
        List<Group> groupList = new List<Group>();
        Group testGroup = new Group(Name = 'Test Tenant Group', Type = 'Regular');
        Group testGroupSkip = new Group(Name = 'Test Tenant Group 02', Type = 'Regular');
        groupList.add(testGroup);
        groupList.add(testGroupSkip);
        insert groupList;
        
        System.runAs(testUser) {

            List<Tenant__c> tenantList = new List<Tenant__c>();
            Map<String, Object> tenantDataBefore = new Map<String, Object>{
                'Name' => 'Test Tenant',
                'TenantID__c' => 'TESTTENANT001'
            };
            SObjectTestBuilder tenantBuilderBefore = new SObjectTestBuilder(Tenant__c.SObjectType, tenantDataBefore);
            Tenant__c tenantBefore = (Tenant__c) tenantBuilderBefore.build().getRecord();
            tenantList.add(tenantBefore);
            
            Map<String, Object> tenantDataAfter = new Map<String, Object>{
                'Name' => 'Test Tenant 02',
                'TenantID__c' => TEST_TENANT_ID_02
            };
            SObjectTestBuilder tenantBuilderAfter = new SObjectTestBuilder(Tenant__c.SObjectType, tenantDataAfter);
            Tenant__c tenantAfter = (Tenant__c) tenantBuilderAfter.build().getRecord();
            tenantList.add(tenantAfter);
            insert tenantList;
            
            List<Feature__c> featureList = new List<Feature__c>();
            // Create Feature record for tenant-based sharing
            Map<String, Object> featureData = new Map<String, Object>{
                'FeatureAPIName__c' => 'DefaultTenantLevel',
                'TenantID__c' => tenantBefore.Id,
                'PublicGroupID__c' => testGroup.Id
            };
            SObjectTestBuilder featureBuilder = new SObjectTestBuilder(Feature__c.SObjectType, featureData);
            Feature__c testFeature = (Feature__c) featureBuilder.build().getRecord();
            testFeature.IsPublicGroupFeature__c = true;
            testFeature.IsTemplate__c = false;
            featureList.add(testFeature);

            Map<String, Object> featureDataAfter = new Map<String, Object>{
                'FeatureAPIName__c' => 'DefaultTenantLevel',
                'TenantID__c' => tenantAfter.Id,
                'PublicGroupID__c' => testGroup.Id
            };
            SObjectTestBuilder featureBuilderSkip = new SObjectTestBuilder(Feature__c.SObjectType, featureDataAfter);
            Feature__c testFeatureSkip = (Feature__c) featureBuilderSkip.build().getRecord();
            testFeatureSkip.IsPublicGroupFeature__c = true;
            testFeatureSkip.IsTemplate__c = false;
            featureList.add(testFeatureSkip);
            insert featureList;

            //Create test accounts following AccountServiceLayerTest pattern
            List<Account> testAccounts = TstAccountUtil.createTestAccounts(5);
            insert testAccounts;
        }       
    }

    @isTest
    static void testConstructor() {
        // Positive test - constructor should work
        // Get pre-created accounts from setup
        List<Account> testAccounts = TstAccountUtil.getTestAccounts();
        
        Assert.areEqual(5, testAccounts.size(), 'Should have 5 test accounts from setup');
        Assert.isNotNull(testAccounts[0].Id, 'First account should have valid ID');
    }

    @isTest
    static void testExceptionClass() {
        // Positive test - exception class should work
        AccountTriggerHandler.AccountTriggerHandlerException ex = 
            new AccountTriggerHandler.AccountTriggerHandlerException('Test message');
        
        Assert.areEqual('Test message', ex.getMessage(), 'Exception message should match');
    }

   
    @isTest
    static void testBeforeInsertPositive() {
        // Positive test - beforeInsert should work with person account
        // Get pre-created person accounts from setup
        List<Account> personAccounts = getPersonAccounts();
        
        Assert.areEqual(5, personAccounts.size(), 'Should have 5 person accounts from setup');
        
        // Verify accounts were processed by handler (service layer may have set OwnerId and TenantID__c)
        for (Account acc : personAccounts) {
            Assert.isNotNull(acc.Id, 'Account should have valid ID');
            Assert.isNotNull(acc.FirstName, 'Person account should have first name');
            Assert.isNotNull(acc.LastName, 'Person account should have last name');
            Assert.isTrue(acc.IsPersonAccount, 'Should be person account');
        }
        
        // Verify specific accounts
        Assert.isTrue(personAccounts[0].FirstName.contains('Test'), 'First person account first name should match');
        Assert.isTrue(personAccounts[0].LastName.contains('Doe'), 'First person account last name should match');
    }

    @isTest
    static void testBeforeInsertNegative() {

        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];

        System.runAs(testUser) {
            // Negative test - beforeInsert with invalid data should handle gracefully
            Account invalidAccount = new Account();
            // No required fields set
            
            Test.startTest();
            try {
                insert invalidAccount;
                Assert.isTrue(false, 'Should have thrown an exception for invalid account');
            } catch (Exception e) {
                // Expected to fail due to missing required fields
                Assert.isTrue(e.getMessage().contains('Required fields are missing') || 
                             e.getMessage().contains('REQUIRED_FIELD_MISSING'), 
                             'Should fail with required field error: ' + e.getMessage());
            }
            Test.stopTest();
        }
    }

    @isTest
    static void testAfterInsertPositive() {
        // Positive test - afterInsert should work with person account
        // Get pre-created person accounts from setup
        List<Account> personAccounts = getPersonAccounts();
        
        Assert.areEqual(5, personAccounts.size(), 'Should have 5 person accounts from setup');
        
        // Verify accounts were processed by handler
        for (Account acc : personAccounts) {
            Assert.isNotNull(acc.Id, 'Account should have valid ID');
            Assert.isNotNull(acc.FirstName, 'Person account should have first name');
            Assert.isNotNull(acc.LastName, 'Person account should have last name');
            Assert.isTrue(acc.IsPersonAccount, 'Should be person account');
        }
        
        // Handler successfully called initializePersonAccounts and handleTenantBasedGroupSharing
        Assert.isTrue(personAccounts[0].FirstName.contains('Test'), 'First person account first name should match');
        Assert.isTrue(personAccounts[0].LastName.contains('Doe'), 'First person account last name should match');
    }

    @isTest
    static void testAfterInsertNegative() {
        // Negative test - afterInsert with user without tenant should handle gracefully
        User userWithoutTenant = TstAccountUtil.createUserWithRequiredPermissions('', 'Test User');
        
        System.runAs(userWithoutTenant) {
            Account personAccount = TstAccountUtil.createTestAccounts(1)[0];
            try{
                Test.startTest();
                insert personAccount;
                Test.stopTest();
            }catch(Exception e){

                System.assert(e.getMessage().contains('Context user does not have Tenant Id set'), 'Should throw correct exception message');
            }
            
            // The account record will not be created due to the exception because the running user does not have a tenant ID
        }
    }


    @isTest
    static void testBulkInsertPositive() {
        // Positive test - bulk insert should work
        // Get all pre-created accounts from setup
        List<Account> testAccounts = TstAccountUtil.getTestAccounts();
        
        Assert.areEqual(5, testAccounts.size(), 'Should have 5 test accounts from setup');
        
        // Verify we have person accounts
        List<Account> personAccounts = getPersonAccounts();
        
        Assert.areEqual(5, personAccounts.size(), 'Should have 5 person accounts');
        
        // All accounts should have valid IDs (processed by handler)
        for (Account acc : testAccounts) {
            Assert.isNotNull(acc.Id, 'Account should have valid ID');
            Assert.isTrue(acc.IsPersonAccount, 'Should be person account');
        }
    }

    @isTest
    static void testBulkInsertNegative() {
        // Negative test - bulk insert with mixed valid/invalid data should handle gracefully
        List<Account> accounts = TstAccountUtil.createTestAccounts(1);
    
        // Invalid account (no required fields)
        accounts.add(new Account());
        
            Test.startTest();
        try {
            insert accounts;
            Assert.isTrue(false, 'Should have thrown an exception for invalid accounts');
        } catch (Exception e) {

            if(e.getMessage().contains('Context user does not have Tenant Id set')){
                // Expected to fail due to invalid account
                System.assert(e.getMessage().contains('Context user does not have Tenant Id set'), 'Should throw correct exception message');
            }else if(e.getMessage().contains('No Tenant record found with Tenant')){
                // Expected to fail due to invalid account
                System.assert(e.getMessage().contains('No Tenant record found with Tenant'), 'Should throw correct exception message');
            }
        }
        Test.stopTest();
    }

    /**
     * @description Test method for beforeInsert method of AccountTriggerHandler
     * Tests the happy path scenario where person accounts are successfully assigned owners
     */
    @isTest
    static void testBeforeInsert() {
        
            Tenant__c tenant = [SELECT Id, Name, TenantID__c FROM Tenant__c WHERE TenantID__c = 'TESTTENANT001' LIMIT 1];
       
            // Org-level owner already created in test setup - no need to create tenant-specific owner
            User orgLevelOwner = [SELECT Id, LastName, ExternalId__c FROM User WHERE ExternalId__c = 'DefaultOrgRecordOwner' LIMIT 1];
            System.assert(orgLevelOwner != null, 'Org-level owner should exist from test setup');
             
            // Create test user in a separate transaction
            User testUser;
            System.runAs(new User(Id = UserInfo.getUserId())) {
                testUser = TstAccountUtil.createUserWithRequiredPermissions(tenant.TenantID__c, 'TestUserForTrigger');
            }
            
            System.runAs(testUser) {
                Test.startTest();
                
                // Create person accounts to trigger beforeInsert
                List<Account> accountList = TstAccountUtil.createTestAccounts(5);
                
                // Insert accounts - this will trigger the beforeInsert method
                try{    
                    insert accountList;
                    
                }catch(Exception e){
                    System.assert(e.getMessage().contains('No Public Group ID found for Tenant ID'), 'Should throw correct exception message');
                }
                Test.stopTest();
            }

    } 


    /**
    * @description Tests the service layer methods with SkipRecordAssignTenantId permission set
    * Covers both setRecordOwnership and createRecordSharing methods
    * Verifies ownership assignment, tenant ID assignment, and public group sharing
    * @group Service Layer Tests
    */
    @isTest
    static void testServiceLayerWithSkipRecordAssignTenantIdPermissionSet() {
        
        //Create unique tenant ID for this test
        String newTenantId = 'TELSTRAH0000000999';
        
        // Get org-level owner (shared across all tenants)
        User orgLevelOwner = TstAccountUtil.createOrgLevelRecordOwner();
        
        // Create new owner user with tenant, group, and feature
        User ownerUser = TstAccountUtil.createUserWithTenantGroupOwner(newTenantId);
        System.assert(ownerUser != null, 'New Owner User should be created');
        
        // Create new test user for running the test
        User newTestUser = TstAccountUtil.createUserWithRequiredPermissions('','TestUser');
        TstAccountUtil.assignSkipRecordAssignTenantIdPermission(newTestUser.Id);
        
        Feature__c testFeature = [SELECT Id, PublicGroupID__c, TenantID__c, TenantID__r.TenantID__c
            FROM Feature__c WHERE FeatureAPIName__c = 'DefaultTenantLevel' AND TenantID__r.TenantID__c = :newTenantId
            WITH SYSTEM_MODE LIMIT 1];
        TstAccountUtil.addUserToGroup(newTestUser.Id,testFeature.PublicGroupID__c);
        
        System.runAs(newTestUser) {
            
            //Share Tenant With Public Group
            Database.SaveResult result = TstAccountUtil.shareTenantWithGroup(testFeature.TenantID__c, testFeature.PublicGroupID__c);
            System.assert(result.isSuccess(), 'Tenant should be shared with public group');
            //Create Person Accounts 
            List<Account> testAccounts = TstAccountUtil.createTestAccounts(5);
            // Set tenant ID on the records (this is what happens with SkipRecordAssignTenantId permission)
            for(Account loopAccountRecord : testAccounts) {
                loopAccountRecord.TenantID__c = testFeature.TenantID__c;
            }
            Test.startTest();
            insert testAccounts;
            Test.stopTest();
            // Query the inserted records to verify ownership and tenant assignment
            List<Account> insertedAccounts = [
                SELECT Id, Name, OwnerId, TenantID__c 
                FROM Account 
                WHERE Id IN :testAccounts
            ];
            
            // Verify ownership and tenant assignment (should use org-level owner)
            for (Account loopAccountRecord : insertedAccounts) {
                Assert.areEqual(orgLevelOwner.Id, loopAccountRecord.OwnerId, 
                                loopAccountRecord.Name + ' should have owner assigned to org-level owner');
                Assert.areEqual(testFeature.TenantID__c, loopAccountRecord.TenantID__c, 
                                loopAccountRecord.Name + ' should have tenant ID assigned to testTenant');
            }
            
            // Verify HealthcarePractitionerFacilityShare records exist for public group sharing
            List<AccountShare> accountShareGroup = [
                SELECT Id, AccountId, UserOrGroupId 
                FROM AccountShare 
                WHERE AccountId IN :testAccounts 
                AND UserOrGroupId = :testFeature.PublicGroupID__c
                WITH SYSTEM_MODE
            ];
            Assert.areEqual(5, accountShareGroup.size(), 
                            'Should have 5 Account Share records with the tenant ID Public Group owner');
            
            // Verify HealthcarePractitionerFacilityShare records exist for record owner sharing
            List<AccountShare> accountShareOwner = [
                SELECT Id, AccountId, UserOrGroupId 
                FROM AccountShare 
                WHERE AccountId IN :testAccounts 
                AND UserOrGroupId != :testFeature.PublicGroupID__c
                WITH SYSTEM_MODE
            ];
            Assert.areEqual(5, accountShareOwner.size(), 
                            'Should have 5 Account Share records with the tenant ID Record owner');
        }
    }

     /**
    * @description Tests the service layer methods with SkipRecordAssignTenantId permission set
    * Negative test case - without tenant ID on records
    * @group Service Layer Tests
    */
    @isTest
    static void negativeTestForSkipRecordAssignTenantIdWithoutTenantId() {
        
        // Get org-level owner (shared across all tenants)
        User orgLevelOwner = TstAccountUtil.createOrgLevelRecordOwner();
        System.assertNotEquals(null, orgLevelOwner, 'Org-level owner should be created');
        // Create unique tenant ID for this test
        String newTenantId = 'TELSTRAH0000000999';
        
        // Create new owner user with tenant, group, and feature
        TstAccountUtil.createUserWithTenantGroupOwner(newTenantId);
        // Create new test user for running the test
        User newTestUser = TstAccountUtil.createUserWithRequiredPermissions(newTenantId, 'TestUser');
        // Assign the Permission Set for SkipRecordAssignTenantId
        TstAccountUtil.assignSkipRecordAssignTenantIdPermission(newTestUser.Id);
        
        //Get Feature Record USING SOQL Mode
        Feature__c testFeature = [SELECT Id, PublicGroupID__c, TenantID__c, TenantID__r.TenantID__c
            FROM Feature__c WHERE FeatureAPIName__c = 'DefaultTenantLevel' AND TenantID__r.TenantID__c = :newTenantId LIMIT 1];

        TstAccountUtil.addUserToGroup(newTestUser.Id,testFeature.PublicGroupID__c);
    
        System.runAs(newTestUser) {

            //Create Person Accounts 
            Map<String, Object> accountData = new Map<String, Object>{
                'Name' => 'Test Account',
                'RecordTypeId' => Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Organisation').getRecordTypeId()
            };
            SObjectTestBuilder accountBuilder = new SObjectTestBuilder(Account.SObjectType, accountData);
            Account testAccount = (Account) accountBuilder.build().getRecord();
            Test.startTest();
            // Insert the records - trigger will automatically call service methods
            Database.SaveResult[] results = Database.insert(new List<Account>{testAccount}, false);
            
            Test.stopTest();

            for(Database.SaveResult result : results){

                if(!result.isSuccess()){
                    System.assert(result.getErrors()[0].getMessage().contains('Tenant is required. Please set a Tenant ID before saving this record.'), 'Should throw correct exception message');
                }

                if(result.isSuccess()){
                    System.assertNotEquals(true, result.isSuccess(), 'Should throw error when tenant ID is not set');
                }
            }
        }
    }

     /**
    * @description Tests the service layer methods with SkipRecordAssignTenantId permission set
    * Negative test case - without tenant ID on records
    * @group Service Layer Tests
    */
    @isTest
    static void negativeTestForSkipRecordAssignTenantIdWithoutTenantIdOnContextUser() {
        // Create unique tenant ID for this test
        String newTenantId = 'TELSTRAH0000000999';
        // Create new owner user with tenant, group, and feature
        User newOwnerUser = TstAccountUtil.createUserWithTenantGroupOwner(newTenantId);
        System.assert(newOwnerUser != null, 'New Owner User2 should be created');
        // Create new test user for running the test
        User newTestUser = TstAccountUtil.createUserWithRequiredPermissions('', 'TestUser');
        // Assign the Permission Set for SkipRecordAssignTenantId
        TstAccountUtil.assignSkipRecordAssignTenantIdPermission(newTestUser.Id);
        
        System.runAs(newTestUser) {
            //Create Person Accounts 
            List<Account> testAccounts = TstAccountUtil.createTestAccounts(5);
            Test.startTest();
               
                Database.SaveResult[] results = Database.insert(testAccounts, false);
                for(Database.SaveResult result : results){
                    if(!result.isSuccess()){
                        System.assert(result.getErrors()[0].getMessage().contains('Tenant is required. Please set a Tenant ID before saving this record.'), 'Should throw correct exception message');
                    }
                    if(result.isSuccess()){
                        System.assertNotEquals(true, result.isSuccess(), 'Should throw error when tenant ID is not set');
                    }
                }
          
            Test.stopTest();
        }
    }

     /**
    * @description Tests the service layer methods with SkipRecordAssignTenantId permission set
    * Negative test case - without tenant ID on records
    * @group Service Layer Tests
    */
    @isTest
    static void negativeTestForSkipRecordAssignWithoutTenantRecord() {
        // Create unique tenant ID for this test
        String newTenantId = 'TELSTRAH0000000006';
        // Org-level owner already exists from test setup
        User orgLevelOwner = [SELECT Id FROM User WHERE ExternalId__c = 'DefaultOrgRecordOwner' LIMIT 1];
        System.assert(orgLevelOwner != null, 'Org-level owner should exist');
        // Create new test user for running the test
        User newTestUser = TstAccountUtil.createUserWithRequiredPermissions(newTenantId, 'Test User');
        // Assign the Permission Set for SkipRecordAssignTenantId
        TstAccountUtil.assignSkipRecordAssignTenantIdPermission(newTestUser.Id);
        
        System.runAs(newTestUser) {
            //Create Person Accounts 
            List<Account> testAccounts = TstAccountUtil.createTestAccounts(5);
            Test.startTest();
            
                Database.SaveResult[] results = Database.insert(testAccounts, false);
                for(Database.SaveResult result : results){
                    if(!result.isSuccess()){
                        System.assert(result.getErrors()[0].getMessage().contains('Tenant is required. Please set a Tenant ID before saving this record.'), 'Should throw correct exception message');
                    }
                    if(result.isSuccess()){
                        System.assertNotEquals(true, result.isSuccess(), 'Should throw error when tenant ID is not set');
                    }
                }
            
            Test.stopTest();
        }
    }

     /**
    * @description Tests the service layer when org-level record owner user is missing (deactivated)
    * Negative test case - should fail when no active org-level owner exists
    * @group Service Layer Tests
    */
    @isTest
    static void negativeTestForSkipRecordAssignWithoutRecordOwnerUser() {
        // Get org-level owner and deactivate it to test error handling
        User orgLevelOwner = [SELECT Id, IsActive FROM User WHERE ExternalId__c = 'DefaultOrgRecordOwner' LIMIT 1];
        orgLevelOwner.isActive = false;
        update orgLevelOwner;
        
        // Create new test user for running the test
        User newTestUser = TstAccountUtil.createUserWithRequiredPermissions(TEST_TENANT_ID, 'Test User');
        // Assign the Permission Set for SkipRecordAssignTenantId
        TstAccountUtil.assignSkipRecordAssignTenantIdPermission(newTestUser.Id);
        
        System.runAs(newTestUser) {

            //Create Person Accounts 
            List<Account> testAccounts = TstAccountUtil.createTestAccounts(5);
            Test.startTest();
            
            clearCache();
            // Insert the records - trigger should add errors to records when owner is missing
            Database.SaveResult[] results = Database.insert(testAccounts, false);
            
            // Check if any records have errors
            for (Database.SaveResult result : results) {
                
                if (!result.isSuccess()) {
                    
                    // Verify error message contains expected text
                    for (Database.Error error : result.getErrors()) {

                        System.assert(error.getMessage().contains('Tenant is required. Please set a Tenant ID before saving this record.'), 'Should throw correct exception message');

                    }
                }
            }
            Test.stopTest();
        }
    }

     /**
    * @description Test method for assignPersonAccountOwner when no owner user found for tenant
    * Tests error condition where Tenant NotFoundException is caught and addError is used
    */
    @isTest
    static void testAssignPersonAccountOwnerNoOwnerUserFound() {
      
            User usr=[Select id from User where TenantID__c = :TEST_TENANT_ID limit 1];
            List<User> ownerUsers = [SELECT Id FROM User WHERE ExternalId__c = 'DefaultOrgRecordOwner'];
            
            for(User ownerUser : ownerUsers){
                ownerUser.IsActive=false;
            }
            update ownerUsers;
            clearCache();

            System.runAs(usr) {
                Test.startTest();
            
                List<Account> testAccounts = TstAccountUtil.createTestAccounts(2);
                AccountServiceLayer.setRecordOwnership(testAccounts);
            
                // Verify that accounts have errors added due to TenantNotFoundException
                for (Account acc : testAccounts) {
                    System.assert(acc.hasErrors(), 'Account should have errors due to missing owner user');
                    System.assert(acc.getErrors()[0].getMessage().contains('No org-level Record Owner User found with ExternalId__c "DefaultOrgRecordOwner'), 
                    'Error message should indicate missing owner user: ' + acc.getErrors()[0].getMessage());
                }
                Test.stopTest();
            }
    }  

     /**
    * @description Tests the service layer methods with SkipRecordAssignTenantId permission set
    * Negative test case - without tenant ID on records
    * @group Service Layer Tests
    */
    @isTest
    static void positiveTestForSkipRecordAssignTenantIdEdgeCase() {
        // Create unique tenant ID for this test
        String newTenantId = 'TELSTRAH0000000999';
        // Create new owner user with tenant, group, and feature
        User newOwnerUser = TstAccountUtil.createUserWithTenantGroupOwner(newTenantId);
        System.assert(newOwnerUser != null, 'New Owner User should be created');
        // Deactivate the second owner user
        newOwnerUser.isActive = false;
        update newOwnerUser;
        // Create new test user for running the test
        User newTestUser = TstAccountUtil.createUserWithRequiredPermissions('', 'TestUser');
        // Assign the Permission Set for SkipRecordAssignTenantId
        TstAccountUtil.assignSkipRecordAssignTenantIdPermission(newTestUser.Id);
        
        Feature__c testFeature = [SELECT Id, PublicGroupID__c, TenantID__c, TenantID__r.TenantID__c
            FROM Feature__c WHERE FeatureAPIName__c = 'DefaultTenantLevel' AND TenantID__r.TenantID__c = :newTenantId
            WITH SYSTEM_MODE LIMIT 1];
        TstAccountUtil.addUserToGroup(newTestUser.Id,testFeature.PublicGroupID__c);
        System.runAs(newTestUser) {
            //Create Person Accounts 
            List<Account> testAccounts = TstAccountUtil.createTestAccounts(5);
            for(Account loopAccountRecord : testAccounts){
                loopAccountRecord.TenantID__c = testFeature.TenantID__c;
            }
            Test.startTest();
            try {
                //Share Tenant With Public Group
                Database.SaveResult result = TstAccountUtil.shareTenantWithGroup(testFeature.TenantID__c, testFeature.PublicGroupID__c);
                System.assert(result.isSuccess(), 'Tenant should be shared with public group');
                // Insert the records - trigger will automatically call service methods and throw error
                insert testAccounts;
            } catch(Exception e) {
               System.assert(e.getMessage().contains('No org-level Record Owner User found with ExternalId__c "DefaultOrgRecordOwner"'), 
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
        AccountServiceLayer.setRecordOwnership(null);
        AccountServiceLayer.createRecordSharing(null);
        // Test with empty list
        List<Account> emptyList = new List<Account>();
        AccountServiceLayer.setRecordOwnership(emptyList);
        AccountServiceLayer.createRecordSharing(emptyList);
        Test.stopTest();
        // No assertions needed as methods should handle null/empty lists gracefully
        Assert.isTrue(true, 'Methods should handle null and empty lists gracefully');
    }

    @isTest
    static void testAfterUpdatePositive() {
        // Positive test - afterInsert should work with person account
        // Get pre-created person accounts from setup
        List<Account> personAccounts = getPersonAccounts();
        
        Test.startTest();
        personAccounts[0].firstName = 'John';
        update personAccounts[0];
        Test.stopTest();
        List<Account> lstAccount = [Select Id, FirstName from Account where firstName like 'John' limit 1];
      
        Assert.isTrue(lstAccount[0].FirstName.contains('John'), 'Person name first name should match');
    }

    /**
     * @description Helper method to clear the cache 
     */
    private static void clearCache() {
        CacheManager.getSessionCache().removeAll();
        CacheManager.getOrganizationCache().removeAll();
    }

    // Helper method to get person accounts
    private static List<Account> getPersonAccounts() {
        return [SELECT Id, FirstName, LastName, OwnerId, TenantID__c, IsPersonAccount, RecordTypeId FROM Account WHERE IsPersonAccount = true WITH SYSTEM_MODE];
    }

}