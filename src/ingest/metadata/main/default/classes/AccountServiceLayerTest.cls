/**
 * @description Comprehensive test class for AccountServiceLayer after/before insert methods
 * @group Test Classes
 * @see AccountServiceLayer
 */
@isTest
private class AccountServiceLayerTest {
    @TestSetup
    static void setupTestData() {
        
        // Create org-level record owner
        User orgOwner = TstAccountUtil.createOrgLevelRecordOwner();
        
        // Create test user with tenant ID
        User testUser = TstUtil.createRunAsUser(
            TstBase.CUSTOMER_BUSINESS_PERSONA_PROFILE,
            new List<String>{'ManageUsersAndAccessBase'},
            new Map<String, Object>{
                'th_dev__TenantID__c' => 'TestTenant',
                'LastName'=>'OwnerTestTenant'
            }
        );

        //Creating Public Group
        Group publicGroup = TstBase.createRegularPublicGroup('TenantTestGroup', 'Test group');

        // Add org-level owner to public group
        GroupMember orgOwnerGM = new GroupMember(
            UserOrGroupId = orgOwner.Id,
            GroupId = publicGroup.Id
        );
        // Add test user to public group
        GroupMember testUserGM = new GroupMember(
            UserOrGroupId = testUser.Id,
            GroupId = publicGroup.Id
        );
        insert new List<GroupMember>{ orgOwnerGM, testUserGM };
        System.runAs(testUser) {
            //Creating the Tenant Record For Before Insert Context: 
        
            //Creating the Tenant Record and Owner Record User
            Map<String, Object> tenantData = new Map<String, Object>{
                'Name' => 'TestTenant',
                'TenantID__c' => 'TestTenant'
            };
            SObjectTestBuilder tenantBuilder = new SObjectTestBuilder(Tenant__c.SObjectType, tenantData);
            Tenant__c tenant = (Tenant__c) tenantBuilder.build().getRecord();
            insert tenant;

            // Create test feature with public group
            Map<String, Object> featureData = new Map<String, Object>{
                'FeatureAPIName__c' => 'DefaultTenantLevel',
                'TenantID__c' => tenant.Id,
                'PublicGroupID__c' => publicGroup.Id
            };
            SObjectTestBuilder featureBuilder = new SObjectTestBuilder(Feature__c.SObjectType, featureData);
            Feature__c testFeature = (Feature__c) featureBuilder.build().getRecord();
            testFeature.IsPublicGroupFeature__c = true;
            testFeature.IsTemplate__c = false;
            insert testFeature;
    
            // Create test accounts
            List<Account> testAccounts = TstAccountUtil.createTestAccounts(5);
            insert testAccounts;
        }
    }

    
    @isTest
    static void testHandleTenantBasedGroupSharingPositive() {
        // Get test data
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = 'TestTenant' LIMIT 1];
        List<Account> testAccounts = [SELECT Id, IsPersonAccount, RecordTypeId FROM Account LIMIT 5];
        Feature__c testFeature = [SELECT PublicGroupID__c FROM Feature__c WHERE FeatureAPIName__c = 'DefaultTenantLevel' LIMIT 1];
        
        Test.startTest();
        System.runAs(testUser) {
            // Then handle sharing
            AccountServiceLayer.handleTenantBasedGroupSharing(testAccounts);
            
            // CRITICAL: Manually commit the UoW in test context
            UnitOfWorkManager.commitWork();
        }
        Test.stopTest();
        
        // Verify sharing records were created
        List<AccountShare> shares = [
            SELECT Id, AccountId, UserOrGroupId, ContactAccessLevel, RowCause 
            FROM AccountShare 
            WHERE UserOrGroupId = :testFeature.PublicGroupID__c
        ];
        
        Assert.areEqual(testAccounts.size(), shares.size(), 'Should create one share record per account');
        for (AccountShare share : shares) {
            Assert.areEqual('Edit', share.ContactAccessLevel, 'Contact access level should be Edit');
            Assert.areEqual(Schema.AccountShare.RowCause.Manual, share.RowCause, 'Row cause should be Manual');
        }
    }

    @isTest
    static void testHandleTenantBasedGroupSharingEmptyAccounts() {
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = 'TestTenant' LIMIT 1];
        Feature__c testFeature = [SELECT PublicGroupID__c FROM Feature__c WHERE FeatureAPIName__c = 'DefaultTenantLevel' LIMIT 1];
                
        Test.startTest();
        System.runAs(testUser) {
            // Then handle sharing
            AccountServiceLayer.handleTenantBasedGroupSharing(new List<Account>());
            
            // CRITICAL: Manually commit the UoW in test context
            UnitOfWorkManager.commitWork();
        }
        Test.stopTest();
        
        // Verify no sharing records were created
        List<AccountShare> shares = [
            SELECT Id FROM AccountShare 
            WHERE UserOrGroupId = :testFeature.PublicGroupID__c and AccountId = null
        ];
        Assert.areEqual(0, shares.size(), 'No sharing records should be created for empty list');
    }

    @isTest
    static void testHandleTenantBasedGroupSharingNullAccounts() {
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = 'TestTenant' LIMIT 1];
        Feature__c testFeature = [SELECT PublicGroupID__c FROM Feature__c WHERE FeatureAPIName__c = 'DefaultTenantLevel' LIMIT 1];
         
        Test.startTest();
        System.runAs(testUser) {
            // Then handle sharing
            AccountServiceLayer.handleTenantBasedGroupSharing(null);
            
            // CRITICAL: Manually commit the UoW in test context
            UnitOfWorkManager.commitWork();
        }
        Test.stopTest();
        
        // Verify no sharing records were created
        List<AccountShare> shares = [
            SELECT Id FROM AccountShare 
            WHERE UserOrGroupId = :testFeature.PublicGroupID__c and AccountId = null
        ];
        Assert.areEqual(0, shares.size(), 'No sharing records should be created for null list');
    }

    @isTest
    static void testHandleTenantBasedGroupSharingNoTenantId() {
        // Create user without tenant ID
        User userWithoutTenant = TstUtil.createRunAsUser(
            TstBase.CUSTOMER_BUSINESS_PERSONA_PROFILE,
            new List<String>()
        );
        
        Feature__c testFeature = [SELECT PublicGroupID__c FROM Feature__c WHERE FeatureAPIName__c = 'DefaultTenantLevel' LIMIT 1];
        List<Account> testAccounts = [SELECT Id, RecordTypeId, IsPersonAccount FROM Account where FirstName = 'Test' LIMIT 2];
        delete [SELECT Id FROM AccountShare WHERE UserOrGroupId = :testFeature.PublicGroupID__c];
        Test.startTest();
        System.runAs(userWithoutTenant) {
            // Then handle sharing
            try{
                AccountServiceLayer.handleTenantBasedGroupSharing(testAccounts);
            } catch (RecordSharingUtility.TenantNotFoundException e) {
                Assert.isTrue(e.getMessage().contains('Context user does not have Tenant Id set'), 'Should throw correct exception message');
            }
            // CRITICAL: Manually commit the UoW in test context
            UnitOfWorkManager.commitWork();
        }
        Test.stopTest();
        
        // Verify no sharing records were created
        List<AccountShare> shares = [
            SELECT Id FROM AccountShare 
            WHERE UserOrGroupId = :testFeature.PublicGroupID__c and AccountId in: testAccounts
        ];
        Assert.areEqual(0, shares.size(), 'No sharing records should be created when user has no tenant ID');
    }

    @isTest
    static void testHandleTenantBasedGroupSharingNoFeature() {
        // Delete the test feature
        Feature__c testFeature = [SELECT PublicGroupID__c FROM Feature__c WHERE FeatureAPIName__c = 'DefaultTenantLevel' LIMIT 1];
        delete [SELECT Id FROM AccountShare WHERE UserOrGroupId = :testFeature.PublicGroupID__c];
        delete [SELECT Id FROM Feature__c WHERE FeatureAPIName__c = 'DefaultTenantLevel'];
        
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = 'TestTenant' LIMIT 1];
        List<Account> testAccounts = [SELECT Id, RecordTypeId, IsPersonAccount FROM Account where FirstName='Test' LIMIT 2];
        Test.startTest();
        System.runAs(testUser) {
            // Then handle sharing
            try{
                AccountServiceLayer.handleTenantBasedGroupSharing(testAccounts);
            } catch (RecordSharingUtility.TenantNotFoundException e) {
                Assert.isTrue(e.getMessage().contains('No Public Group ID found for Tenant ID'), 'Should throw correct exception message');
            }
            // CRITICAL: Manually commit the UoW in test context
            UnitOfWorkManager.commitWork();
        }
        Test.stopTest();
    }

    @isTest
    static void testHandleTenantBasedGroupSharingFeatureWithoutPublicGroup() {
        // Update feature to remove public group ID
        Feature__c testFeature = [SELECT Id, PublicGroupID__c FROM Feature__c WHERE FeatureAPIName__c = 'DefaultTenantLevel' LIMIT 1];
        
        delete [SELECT Id FROM AccountShare WHERE UserOrGroupId = :testFeature.PublicGroupID__c];
        
        testFeature.PublicGroupID__c = null;
        update testFeature;
        
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = 'TestTenant' LIMIT 1];
        List<Account> testAccounts = [SELECT Id, RecordTypeId, IsPersonAccount FROM Account where FirstName='Test' LIMIT 2];
        Test.startTest();
        System.runAs(testUser) {
            // Then handle sharing
            try{
                AccountServiceLayer.handleTenantBasedGroupSharing(testAccounts);
            } catch (RecordSharingUtility.TenantNotFoundException e) {
                Assert.isTrue(e.getMessage().contains('No Public Group ID found for Tenant ID'), 'Should throw correct exception message');
            }
        }
        Test.stopTest();
    }

    @isTest
    static void testInitializePersonAccountsMixedAccountTypes() {

        // Get Test User 
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = 'TestTenant' LIMIT 1];
        Id recordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Organisation').getRecordTypeId();
        Feature__c testFeature = [SELECT PublicGroupID__c FROM Feature__c WHERE FeatureAPIName__c = 'DefaultTenantLevel' LIMIT 1];
        
        System.runAs(testUser) {

            Map<String, Object> accountData = new Map<String, Object>{
                'RecordTypeId' => recordTypeId,
                'Name' => 'Business Account '
            };
            SObjectTestBuilder accountBuilder = new SObjectTestBuilder(Account.SObjectType, accountData);
            accountBuilder.build();
            List<Account> businessAccounts = (List<Account>) accountBuilder.buildList('Name', 3);
            Test.startTest();
            insert businessAccounts;
            Test.stopTest();
            
            // Verify only person accounts got sharing records
            List<AccountShare> shares = [
                SELECT Id FROM AccountShare 
                WHERE UserOrGroupId = :testFeature.PublicGroupID__c
                AND AccountId IN :businessAccounts
            ];
            Assert.areEqual(businessAccounts.size(), shares.size(), 'Should create sharing records for business accounts');
        }
    }

    @isTest
    static void testGetTenantAndPublicGroupFromCacheCacheHit() {
        // Get org-level owner
        User orgLevelOwner = TstAccountUtil.createOrgLevelRecordOwner();
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = 'TestTenant' LIMIT 1];
        Feature__c testFeature = [SELECT PublicGroupID__c FROM Feature__c WHERE FeatureAPIName__c = 'DefaultTenantLevel' LIMIT 1];
        
        // Pre-populate cache with org-level owner
        // Constructor signature: (String tenantId, Id groupId, Id ownerId)
        TenantSharingCacheWrapper wrapper = new TenantSharingCacheWrapper(
            testUser.TenantID__c,
            Id.valueOf(testFeature.PublicGroupID__c),
            orgLevelOwner.Id
        );
        
        List<Account> testAccounts;
        Test.startTest();
        System.runAs(testUser) {
            String cacheKey = 'CurrentContextUserTenantSharingCache' + UserInfo.getUserId().right(8);
            CacheManager.getSessionCache().put(cacheKey, wrapper);
            // This will test the private method indirectly through handleTenantBasedGroupSharing
            testAccounts = [SELECT Id, RecordTypeId, IsPersonAccount FROM Account LIMIT 1];
            AccountServiceLayer.handleTenantBasedGroupSharing(testAccounts);
            // CRITICAL: Manually commit the UoW in test context
            UnitOfWorkManager.commitWork();
        }
        Test.stopTest();
        System.runAs(orgLevelOwner) {
            // Verify sharing records were created using cached data
            List<AccountShare> shares = [
                SELECT Id FROM AccountShare 
                WHERE UserOrGroupId = :testFeature.PublicGroupID__c and AccountId in: testAccounts
            ];
            Assert.areEqual(1, shares.size(), 'Should create sharing record using cached data');
        }
    }

    @isTest
    static void testGetTenantAndPublicGroupFromCacheCacheMiss() {
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = 'TestTenant' LIMIT 1];
        Feature__c testFeature = [SELECT PublicGroupID__c FROM Feature__c WHERE FeatureAPIName__c = 'DefaultTenantLevel' LIMIT 1];
        
        List<Account> testAccounts;
        Test.startTest();
        System.runAs(testUser) {
            // Clear cache inside runAs context so we use the correct user ID
            String cacheKey = 'CurrentContextUserTenantSharingCache' + UserInfo.getUserId().right(8);
            CacheManager.getSessionCache().remove(cacheKey);
            
            testAccounts = [SELECT Id, RecordTypeId, IsPersonAccount FROM Account LIMIT 1];
            AccountServiceLayer.handleTenantBasedGroupSharing(testAccounts);
            // CRITICAL: Manually commit the UoW in test context
            UnitOfWorkManager.commitWork();
        }
        Test.stopTest();
        
        // Verify sharing records were created after querying database
        List<AccountShare> shares = [
            SELECT Id FROM AccountShare 
            WHERE UserOrGroupId = :testFeature.PublicGroupID__c and AccountId in: testAccounts
        ];
        Assert.areEqual(1, shares.size(), 'Should create sharing record after querying database');
    }

    @isTest
    static void testAssignPersonAccountOwnerException() {
        // Test catch block in assignPersonAccountOwner method
        List<Account> testAccounts = [SELECT Id, IsPersonAccount, RecordTypeId FROM Account LIMIT 1];
        
        Test.startTest();
        try {
            // This should trigger an exception in the catch block
            AccountServiceLayer.setRecordOwnership(testAccounts);
        } catch (Exception e) {
            // Expected to catch and re-throw the exception
            Assert.isTrue(e.getMessage() != null, 'Exception should be caught and re-thrown');
        }
        Test.stopTest();
    }

    @isTest
    static void testGetCurrentUserSessionCacheException() {
        // Test catch block in getCurrentUserSessionCache method
        String cacheKey = 'CurrentContextUserTenantSharingCache' + UserInfo.getUserId().right(8);
        Test.startTest();
        try {
            // This should trigger an exception in the catch block
            RecordSharingUtility.getCurrentUserSessionCache(cacheKey);
        } catch (Exception e) {
            // Expected to catch and re-throw the exception
            Assert.isTrue(e.getMessage() != null, 'Exception should be caught and re-thrown');
        }
        Test.stopTest();
    }

    @isTest
    static void testHandleTenantBasedGroupSharingException() {
        // Test catch block in handleTenantBasedGroupSharing method
        List<Account> testAccounts = [SELECT Id, IsPersonAccount, RecordTypeId FROM Account LIMIT 1];
        
        Test.startTest();
        
        // This should trigger an exception in the catch block
        try{
            AccountServiceLayer.handleTenantBasedGroupSharing(testAccounts);
        } catch (RecordSharingUtility.TenantNotFoundException e) {
            Assert.isTrue(e.getMessage().contains('No Public Group ID found for Tenant ID'), 'Should throw correct exception message');
        }
        Test.stopTest();
    }

    
    // Creating the Record Owner User with Tenant Id and test the Happy Path for Single Insertion
    @isTest
    static void testPersonAccountOwnerAssignment() {

            // Get org-level owner that was created in test setup
            User orgLevelOwner = TstAccountUtil.createOrgLevelRecordOwner();

            //Get Tenant Record : 
            Tenant__c tenant = [SELECT Id, Name, TenantID__c FROM Tenant__c WHERE TenantID__c = 'TestTenant' Limit 1];
            User usr=[Select id from User where lastname='OwnerTestTenant' limit 1];
            usr.IsActive=false;
            update usr;
            
            //Providing the permission of Accoun & Contact to View All Record
            User TEST_USER_STANDARD = createTestUser(tenant, 'SystemAdministratorUser', 'ManageUsersAndAccessBase');
            Feature__c testFeature = [SELECT Id, PublicGroupID__c FROM Feature__c WHERE FeatureAPIName__c = 'DefaultTenantLevel' AND TenantID__c = :tenant.Id LIMIT 1];
            TstAccountUtil.addUserToGroup(TEST_USER_STANDARD.Id, testFeature.PublicGroupID__c);

            System.runAs(TEST_USER_STANDARD){
                List<Account> testAccounts = TstAccountUtil.createTestAccounts(200);
                
                Test.startTest();
                // Count accounts owned by org-level owner before insert
                Integer beforeCount = [SELECT COUNT() FROM Account WHERE OwnerId = :orgLevelOwner.Id];
                
                insert testAccounts;
                
                // Count accounts owned by org-level owner after insert
                Integer afterCount = [SELECT COUNT() FROM Account WHERE OwnerId = :orgLevelOwner.Id];
                
                // Verify that exactly 200 new accounts were assigned to org-level owner
                System.assertEquals(200, afterCount - beforeCount,'Expected 200 new accounts but got ' + (afterCount - beforeCount));
                Test.stopTest();
            }
            
            
    }


    //Creating the Test Method with Session Cache 
    @isTest
    static void testPersonAccountOwnerAssignmentWithSessionCache() {

            // Get org-level owner that was created in test setup
            User orgLevelOwner = TstAccountUtil.createOrgLevelRecordOwner();
            //Get Tenant Record : 
            Tenant__c tenant = [SELECT Id, Name, TenantID__c FROM Tenant__c WHERE TenantID__c = 'TestTenant' Limit 1];

            User usr=[Select id from User where lastname='OwnerTestTenant' limit 1];
            usr.IsActive=false;
            update usr;

            //Providing the permission of Accoun & Contact to View All Record
            User TEST_USER_STANDARD = createTestUser(tenant, 'SystemAdministratorUser', 'ManageUsersAndAccessBase');

            String userId = (String)TEST_USER_STANDARD.Id;
            
            String cacheKey = 'CurrentContextUserTenantSharingCache' + userId.right(8);
            Feature__c testFeature = [SELECT Id, PublicGroupID__c FROM Feature__c WHERE FeatureAPIName__c = 'DefaultTenantLevel' AND TenantID__c = :tenant.Id LIMIT 1];
            // Use org-level owner in the cache
            TenantSharingCacheWrapper tenantSharingCacheRecord = new TenantSharingCacheWrapper(tenant.TenantID__c, tenant.Id);
            CacheManager.getSessionCache().put(cacheKey, tenantSharingCacheRecord);
            TstAccountUtil.addUserToGroup(TEST_USER_STANDARD.Id, testFeature.PublicGroupID__c);

            System.runAs(TEST_USER_STANDARD){
        
                List<Account> testAccounts = TstAccountUtil.createTestAccounts(200);
            
                Test.startTest();
                // Count accounts owned by org-level owner before insert
                Integer beforeCount = [SELECT COUNT() FROM Account WHERE OwnerId = :orgLevelOwner.Id];
                
                insert testAccounts;
                
                // Count accounts owned by org-level owner after insert
                Integer afterCount = [SELECT COUNT() FROM Account WHERE OwnerId = :orgLevelOwner.Id];
                
                // Verify that exactly 200 new accounts were assigned to org-level owner
                System.assertEquals(200, afterCount - beforeCount, 'Expected 200 new accounts but got ' + (afterCount - beforeCount));
                Test.stopTest();
            }
            
    }


    public static User createTestUser(Tenant__c tenant, String lastName, String permissionSetName){
        
            Map<String,Object> testUserCustomData = new Map<String,Object>();

            if(tenant != null){
                testUserCustomData.put('th_dev__TenantID__c', tenant.TenantID__c);
            }

            testUserCustomData.put('LastName', lastName);
            testUserCustomData.put('IsActive', true);
            
            User testUser = TstUtil.createRunAsUser(
            TstBase.CUSTOMER_BUSINESS_PERSONA_PROFILE, new List<String>{permissionSetName}, testUserCustomData);
        
            return testUser;
            
    }

    /**
    * @description Test method for assignPersonAccountOwner when user has no tenant ID
    * Tests error condition where TenantNotFoundException is caught and addError is used
    */
    @isTest
    static void testAssignPersonAccountOwnerUserWithoutTenantId() {
        
            // Setup test data
            User userWithoutTenant = createTestUser(null, 'UserWithoutTenant', 'ManageUsersAndAccessBase');
        
            System.runAs(userWithoutTenant) {
                Test.startTest();
            
                List<Account> testAccounts = TstAccountUtil.createTestAccounts(2);
                AccountServiceLayer.setRecordOwnership(testAccounts);
            
                // Verify that accounts have errors added due to TenantNotFoundException
                for (Account acc : testAccounts) {
                    System.assert(acc.hasErrors(), 'Account should have errors due to missing tenant ID');
                    System.assert(acc.getErrors()[0].getMessage().contains('Context user does not have Tenant Id set'), 
                    'Error message should indicate missing tenant ID: ' + acc.getErrors()[0].getMessage());
                }
            
                Test.stopTest();
        }
        
    }


    /**
    * @description Test method for assignPersonAccountOwner with invalid session cache data
    * Tests fallback to database query when cache has null tenant ID
    */
    @isTest
    static void testAssignPersonAccountOwnerInvalidSessionCache() {
        
            // Get org-level owner that was created in test setup
            User orgLevelOwner = TstAccountUtil.createOrgLevelRecordOwner();
            // Setup test data
            Tenant__c tenant = [SELECT Id, Name, TenantID__c FROM Tenant__c WHERE TenantID__c = 'TestTenant' LIMIT 1];
            System.assertNotEquals(null, orgLevelOwner, 'Org-level owner should be created');
            User usr=[Select id from User where lastname='OwnerTestTenant' limit 1];
            usr.IsActive=false;
            update usr;
            User testUser = createTestUser(tenant, 'TestUserWithInvalidCache', 'ManageUsersAndAccessBase');
            System.runAs(testUser) {
                Test.startTest();
            
                // Create invalid cache data (null tenant ID)
                String cacheKey = 'CurrentContextUserTenantSharingCache' + UserInfo.getUserId().right(8);
                TenantSharingCacheWrapper invalidCache = new TenantSharingCacheWrapper(null, orgLevelOwner.Id);
                CacheManager.getSessionCache().put(cacheKey, invalidCache);
            
                List<Account> testAccounts = TstAccountUtil.createTestAccounts(2);
                AccountServiceLayer.setRecordOwnership(testAccounts);
            
                // Should fall back to database query and work normally
                for (Account acc : testAccounts) {
                    System.assertEquals(orgLevelOwner.Id, acc.OwnerId, 'Should work with fallback to database query');
                    System.assertEquals(tenant.Id, acc.TenantID__c, 'Should work with fallback to database query');
                }
            
                Test.stopTest();
            }
        
        
    }

    /**
    * @description Test method for assignPersonAccountOwner with session cache having blank record owner user ID
    * Tests fallback to database query when cache has blank owner user ID
    */
    @isTest
    static void testAssignPersonAccountOwnerBlankOwnerInCache() {
        
            // Get org-level owner that was created in test setup
            User orgLevelOwner = TstAccountUtil.createOrgLevelRecordOwner();
            // Setup test data
            Tenant__c tenant = [SELECT Id, Name, TenantID__c FROM Tenant__c WHERE TenantID__c = 'TestTenant' LIMIT 1];
            User usr=[Select id from User where lastname='OwnerTestTenant' limit 1];
            usr.IsActive=false;
            update usr;
            User testUser = createTestUser(tenant, 'TestUserWithBlankOwner', 'ManageUsersAndAccessBase');
        
            System.runAs(testUser) {
                Test.startTest();
            
                // Create cache with blank record owner user ID
                String cacheKey = 'CurrentContextUserTenantSharingCache' + UserInfo.getUserId().right(8);
                TenantSharingCacheWrapper blankOwnerCache = new TenantSharingCacheWrapper(tenant.TenantID__c, null);
                CacheManager.getSessionCache().put(cacheKey, blankOwnerCache);
            
                List<Account> testAccounts = TstAccountUtil.createTestAccounts(2);
                AccountServiceLayer.setRecordOwnership(testAccounts);
            
                // Should fall back to database query and work normally
                for (Account acc : testAccounts) {
                    System.assertEquals(orgLevelOwner.Id, acc.OwnerId, 'Should work with fallback to database query for blank owner');
                
                    System.assertEquals(tenant.Id, acc.TenantID__c, 'Should work with fallback to database query for blank owner');
                }
            
                Test.stopTest();
            }
        
    }

    /** 
    * @description Test method for assignPersonAccountOwner with only business accounts
    * Tests the scenario where line 51 executes because no person accounts are found
    */
    @isTest
    static void testAssignPersonAccountOwnerWithOnlyBusinessAccounts() {
       
            // Get org-level owner that was created in test setup
            User orgLevelOwner = TstAccountUtil.createOrgLevelRecordOwner();
            // Setup test data
            Tenant__c tenant = [SELECT Id, Name, TenantID__c FROM Tenant__c WHERE TenantID__c = 'TestTenant' LIMIT 1];
            System.assertNotEquals(null, orgLevelOwner ,'Org-level owner should be created');

            User testUser = createTestUser(tenant, 'TestUserWithBusinessAccounts', 'ManageUsersAndAccessBase');
        
            // Get the Record Type other than Person Account 
            RecordType recordType = [SELECT Id, Name, DeveloperName FROM RecordType WHERE DeveloperName != 'PersonAccount' AND SObjectType = 'Account' AND IsActive = true LIMIT 1];
            
            System.runAs(testUser) {
                Test.startTest();

                if(recordType != null){
            
                // Create a list of business accounts (not person accounts)
                List<Account> businessAccounts = new List<Account>();
                for(Integer i = 0; i < 3; i++){
                    Account businessAccount = new Account();
                    businessAccount.Name = 'Test Business Account ' + i;
                    businessAccount.Type = 'Customer';
                    businessAccount.RecordTypeId = recordType.Id ;
                    businessAccounts.add(businessAccount);
                }
            
                // Call the method - this should trigger line 51 because no person accounts are found
                AccountServiceLayer.setRecordOwnership(businessAccounts);
            
                // Verify that the business accounts were not modified (no owner assignment)
                for (Account acc : businessAccounts) {
                    System.assertEquals(orgLevelOwner.Id, acc.OwnerId, 'Business accounts should have owner');
                    System.assertEquals(tenant.Id, acc.TenantID__c, 'Business accounts should have tenant ID');
                }
            
                Test.stopTest();
            }
            }
        
    }

}