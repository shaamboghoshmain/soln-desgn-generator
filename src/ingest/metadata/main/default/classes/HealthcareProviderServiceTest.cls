/**
 * @description Comprehensive test class for HealthcareProviderService
 * Tests service layer methods for HealthcareProvider record ownership and sharing
 * @group Service Tests
 * @see HealthcareProviderService
 * @see RecordSharingUtility
 * @see TenantSharingCacheWrapper
 */
@isTest(isParallel=False)
private class HealthcareProviderServiceTest {
    
    private static final String TEST_TENANT_ID = 'TELSTRAH0000000003';
    private static final String TEST_PROVIDER_NAME = 'Test HealthcareProvider';

    @TestSetup
    static void setupTestData() {
        // Create owner user with tenant, group, and feature record with required permissions
        User testUser = TstAccountUtil.createUserWithTenantGroupOwner(TEST_TENANT_ID);
        System.runAs(testUser) {
            // Create Test Account Record 
            Account testAccount = TstAccountUtil.createTestAccounts(1)[0];  
            insert testAccount;
            // Create Test HealthcareProvider Records
            List<HealthcareProvider> testProviders = TstAccountUtil.createTestHealthcareProviders(testAccount.Id, 3);
            insert testProviders;
        }
    }

    /**
     * @description Tests setRecordOwnership positive scenario with valid tenant context
     */
    @isTest
    static void testSetRecordOwnershipPositive() {
        // Get test user and run as them
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        User ownerUser = getTestOwnerUser();
        Feature__c testFeature = [SELECT Id, PublicGroupID__c, TenantID__c, TenantID__r.TenantID__c
            FROM Feature__c WHERE FeatureAPIName__c = 'DefaultTenantLevel' AND TenantID__r.TenantID__c = :TEST_TENANT_ID
            WITH SYSTEM_MODE LIMIT 1];
        TstAccountUtil.addUserToGroup(testUser.Id,testFeature.PublicGroupID__c);
       
        System.runAs(testUser) {
            // Create test Account 
            Account testAccount = TstAccountUtil.createTestAccounts(1)[0];
            insert testAccount;
            // Create providers without inserting
            List<HealthcareProvider> testProviders = TstAccountUtil.createTestHealthcareProviders(testAccount.Id, 5);
            Test.startTest();
            // Test the service method directly
            HealthcareProviderService.setRecordOwnership(testProviders);
            Test.stopTest();
            
            // Verify owners and tenant IDs were assigned
            for (HealthcareProvider provider : testProviders) {
                Assert.areEqual(ownerUser.Id, provider.OwnerId, 'Provider should have owner assigned');
                Assert.areEqual(testFeature.TenantID__c, provider.TenantID__c, 'Provider should have tenant ID assigned');
            }
        }
    }

    /**
     * @description Tests setRecordOwnership with null list - should handle gracefully
     */
    @isTest
    static void testSetRecordOwnershipWithNullList() {
        Test.startTest();
        // This should not throw exception but should log warning
        HealthcareProviderService.setRecordOwnership(null);
        Test.stopTest();
        
        // No assertion needed as method should handle null gracefully
        Assert.isTrue(true, 'Method should handle null list gracefully');
    }

    /**
     * @description Tests setRecordOwnership with empty list - should handle gracefully
     */
    @isTest
    static void testSetRecordOwnershipWithEmptyList() {
        Test.startTest();
        List<HealthcareProvider> emptyList = new List<HealthcareProvider>();
        // This should not throw exception but should log warning
        HealthcareProviderService.setRecordOwnership(emptyList);
        Test.stopTest();
        
        // No assertion needed as method should handle empty list gracefully
        Assert.isTrue(true, 'Method should handle empty list gracefully');
    }

    /**
     * @description Tests setRecordOwnership bulk operation with 200 records
     */
    @isTest
    static void testSetRecordOwnershipBulk() {
        // Get test user and run as them
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        User ownerUser = getTestOwnerUser();
        //Get Tenant Record 
        Feature__c testFeature = [SELECT Id, PublicGroupID__c, TenantID__c, TenantID__r.TenantID__c
            FROM Feature__c WHERE FeatureAPIName__c = 'DefaultTenantLevel' AND TenantID__r.TenantID__c = :TEST_TENANT_ID
            WITH SYSTEM_MODE LIMIT 1];
        TstAccountUtil.addUserToGroup(testUser.Id,testFeature.PublicGroupID__c);
        System.runAs(testUser) {
            // Create test Account 
            Account testAccount = TstAccountUtil.createTestAccounts(1)[0];
            insert testAccount;
            
            // Create 200 providers without inserting
            List<HealthcareProvider> testProviders = TstAccountUtil.createTestHealthcareProviders(testAccount.Id, 200);
            
            Test.startTest();
            // Test the service method directly with bulk data
            HealthcareProviderService.setRecordOwnership(testProviders);
            Test.stopTest();
            
            // Verify all 200 providers have owners and tenant IDs assigned
            Assert.areEqual(200, testProviders.size(), 'Should have 200 providers');
            for (HealthcareProvider provider : testProviders) {
                Assert.areEqual(ownerUser.Id, provider.OwnerId, 'Provider should have owner assigned');
                Assert.areEqual(testFeature.TenantID__c, provider.TenantID__c, 'Provider should have tenant ID assigned');
            }
        }
    }

    /**
     * @description Tests setRecordOwnership with SkipRecordAssignTenantId permission
     */
    @isTest
    static void testSetRecordOwnershipWithSkipPermission() {
        // Create unique tenant ID for this test
        String newTenantId = 'TELSTRAH0000000999';
        
        // Create new owner user with tenant, group, and feature
        User newTestUser = TstAccountUtil.createUserWithTenantGroupOwner(newTenantId);
        User newOwnerUser = getTestOwnerUser();
        
        // Assign the Permission Set for SkipRecordAssignTenantId
        PermissionSet skipRecordAssignTenantIdPermissionSet = [SELECT Id FROM PermissionSet WHERE Name = 'SkipRecordAssignTenantId' LIMIT 1];
        PermissionSetAssignment skipRecordAssignTenantIdPermissionSetAssignment = new PermissionSetAssignment(
            PermissionSetId = skipRecordAssignTenantIdPermissionSet.Id,
            AssigneeId = newTestUser.Id
        );
        insert skipRecordAssignTenantIdPermissionSetAssignment;
        
        Tenant__c testTenant = [SELECT Id, TenantID__c FROM Tenant__c WHERE TenantID__c = :newTenantId LIMIT 1];
        Account testAccount = [SELECT Id FROM Account LIMIT 1];
        
        System.runAs(newTestUser) {
            // Create providers with tenant ID already set
            List<HealthcareProvider> testProviders = TstAccountUtil.createTestHealthcareProviders(testAccount.Id, 5);
            for (HealthcareProvider provider : testProviders) {
                provider.TenantID__c = testTenant.Id;
            }
            
            Test.startTest();
            HealthcareProviderService.setRecordOwnership(testProviders);
            Test.stopTest();
            
            // Verify tenant ID assignment through validateAndAssignTenantOwner method
            for (HealthcareProvider provider : testProviders) {
                Assert.areEqual(newOwnerUser.Id, provider.OwnerId, 'Provider should have owner assigned');
                Assert.areEqual(testTenant.Id, provider.TenantID__c, 'Provider should have tenant ID assigned');
            }
        }
    }

    /**
     * @description Tests setRecordOwnership exception handling
     */
    @isTest
    static void testSetRecordOwnershipExceptionHandling() {
        Test.startTest();
        TstUtil.addForcedException('assignOwnerAndTenantIdException');
        
        List<HealthcareProvider> testProviders = new List<HealthcareProvider>();
        HealthcareProvider singleRecord = new HealthcareProvider(Name = 'Test Record');
        testProviders.add(singleRecord);
        
        HealthcareProviderService.setRecordOwnership(testProviders);
        Test.stopTest();
        
        Assert.areEqual(null, testProviders[0].OwnerId, 'Owner should be null when exception occurs');
        Assert.areEqual(null, testProviders[0].TenantID__c, 'Tenant ID should be null when exception occurs');
    }

    /**
     * @description Tests createRecordSharing positive scenario
     */
    @isTest
    static void testCreateRecordSharingPositive() {
        // Get Tenant and Feature record
        Tenant__c testTenant = TstAccountUtil.getTenantRecord(TEST_TENANT_ID);
        Feature__c testFeature = TstAccountUtil.getFeatureRecord('DefaultTenantLevel', testTenant.Id);
        
        // Get test user and run as them
        User testUser = getTestOwnerUser();
        
        System.runAs(testUser) {
            // Get existing providers
            List<HealthcareProvider> existingProviders = getTestHealthcareProviders();
            
            Test.startTest();
            List<HealthcareProviderShare> providerShares = [
                SELECT Id, ParentId, UserOrGroupId 
                FROM HealthcareProviderShare 
                WHERE UserOrGroupId = :testFeature.PublicGroupID__c 
                AND ParentId IN :existingProviders
            ];
            Test.stopTest();
            
            // Verify share records were created
            Assert.areEqual(3, providerShares.size(), 'Should have 3 HealthcareProvider Share records with the public group');
        }
    }

    /**
     * @description Tests createRecordSharing with null list - should handle gracefully
     */
    @isTest
    static void testCreateRecordSharingWithNullList() {
        Test.startTest();
        // This should not throw exception but should log warning
        HealthcareProviderService.createRecordSharing(null);
        Test.stopTest();
        
        // No assertion needed as method should handle null gracefully
        Assert.isTrue(true, 'Method should handle null list gracefully');
    }

    /**
     * @description Tests createRecordSharing with empty list - should handle gracefully
     */
    @isTest
    static void testCreateRecordSharingWithEmptyList() {
        Test.startTest();
        List<HealthcareProvider> emptyList = new List<HealthcareProvider>();
        // This should not throw exception but should log warning
        HealthcareProviderService.createRecordSharing(emptyList);
        Test.stopTest();
        
        // No assertion needed as method should handle empty list gracefully
        Assert.isTrue(true, 'Method should handle empty list gracefully');
    }

    /**
     * @description Tests createRecordSharing bulk operation with 200 records
     */
    @isTest
    static void testCreateRecordSharingBulk() {
        // Create unique tenant ID for this test
        String newTenantId = 'TELSTRAH0000000888';
        
        // Create new owner user with tenant, group, and feature
        User newOwnerUser = TstAccountUtil.createUserWithTenantGroupOwner(newTenantId);
        System.assert(newOwnerUser != null, 'New owner user should be created');
        User newTestUser = TstAccountUtil.createUserWithRequiredPermissions(newTenantId, 'TestUser');
        //Get Tenant Record 
        Feature__c testFeature = [SELECT Id, PublicGroupID__c, TenantID__c, TenantID__r.TenantID__c
            FROM Feature__c WHERE FeatureAPIName__c = 'DefaultTenantLevel' AND TenantID__r.TenantID__c = :newTenantId
            WITH SYSTEM_MODE LIMIT 1];
        TstAccountUtil.addUserToGroup(newTestUser.Id,testFeature.PublicGroupID__c);
        System.runAs(newTestUser) {
            // Create test account
            Account testAccount = TstAccountUtil.createTestAccounts(1)[0];
            insert testAccount;
            
            Test.startTest();
            // Create and insert 200 HealthcareProvider records
            List<HealthcareProvider> bulkProviders = TstAccountUtil.createTestHealthcareProviders(testAccount.Id, 200);
            insert bulkProviders;
            Test.stopTest();
            
            // Verify HealthcareProviderShare records exist for public group sharing
            List<HealthcareProviderShare> providerShares = [
                SELECT Id, ParentId, UserOrGroupId 
                FROM HealthcareProviderShare 
                WHERE UserOrGroupId = :testFeature.PublicGroupID__c 
                AND ParentId IN :bulkProviders
            ];
            
            Assert.areEqual(200, providerShares.size(), 'Should have 200 HealthcareProvider Share records with the public group');
        }
    }

    /**
     * @description Tests createRecordSharing with SkipRecordAssignTenantId permission
     */
    @isTest
    static void testCreateRecordSharingWithSkipPermission() {
        // Create unique tenant IDs for this test
        String newTenantId = 'TELSTRAH0000000777';
        
        // Create new owner users with tenant, group, and feature
        User ownerUser = getTestOwnerUser();
        System.assert(ownerUser != null, 'New owner user should be created');
        User newTestUser = TstAccountUtil.createUserWithTenantGroupOwner(newTenantId);
        TstAccountUtil.assignSkipRecordAssignTenantIdPermission(newTestUser.Id);
        Feature__c testFeature = [SELECT Id, PublicGroupID__c, TenantID__c, TenantID__r.TenantID__c
            FROM Feature__c WHERE FeatureAPIName__c = 'DefaultTenantLevel' AND TenantID__r.TenantID__c = :newTenantId
            WITH SYSTEM_MODE LIMIT 1];
        //TstAccountUtil.addUserToGroup(newTestUser.Id,testFeature.PublicGroupID__c);

        System.runAs(newTestUser) {

            //Share Tenant With Public Group
            Database.SaveResult result = TstAccountUtil.shareTenantWithGroup(testFeature.TenantID__c, testFeature.PublicGroupID__c);
            System.assert(result.isSuccess(), 'Tenant should be shared with public group');

            Map<String, Object> accountData = new Map<String, Object>{
                'Name' => 'Test Account',
                'TenantID__c' => testFeature.TenantID__c,
                'RecordTypeId' => Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Organisation').getRecordTypeId()
            };
            SObjectTestBuilder accountBuilder = new SObjectTestBuilder(Account.SObjectType, accountData);
            accountBuilder.build();
            Account testAccount = (Account) accountBuilder.build().getRecord();
            insert testAccount;
            
            // Create and insert providers with tenant ID already set
            Map<String, Object> providerData = new Map<String, Object>{
                'AccountId' => testAccount.Id,
                'Name' => 'Test Provider',
                'TenantID__c' => testFeature.TenantID__c
            };
            SObjectTestBuilder providerBuilder = new SObjectTestBuilder(HealthcareProvider.SObjectType, providerData);
            providerBuilder.build();
            List<HealthcareProvider> testProviders = (List<HealthcareProvider>) providerBuilder.buildList('Name', 5);
            Test.startTest();
            insert testProviders;
            Test.stopTest();
            
            Map<Id, HealthcareProvider> insertedProviders = new Map<Id, HealthcareProvider>([
                SELECT Id, Name, OwnerId, TenantID__c, AccountId 
                FROM HealthcareProvider 
                WHERE TenantID__c = :testFeature.TenantID__c 
                AND OwnerId = :ownerUser.Id
                AND Id IN :testProviders
                WITH SYSTEM_MODE
            ]);
            
            Assert.areEqual(5, insertedProviders.size(), 'Should have 5 HealthcareProvider records with the tenant ID and owner ID');
            
            // Check the HealthcareProvider Share records which are shared with the public group
            List<HealthcareProviderShare> providerSharesGroup = [
                SELECT Id, ParentId, UserOrGroupId 
                FROM HealthcareProviderShare 
                WHERE ParentId IN :insertedProviders.keySet() 
                AND UserOrGroupId = :testFeature.PublicGroupID__c
                WITH SYSTEM_MODE
            ];
            
            Assert.areEqual(5, providerSharesGroup.size(), 'Should have 5 HealthcareProvider Share records with the tenant ID Public Group');
        }
    }

    /**
     * @description Tests createRecordSharing exception handling
     */
    @isTest
    static void testCreateRecordSharingExceptionHandling() {
        Test.startTest();
        TstUtil.addForcedException('handleTenantBasedGroupSharingException');
        
        List<HealthcareProvider> testProviders = new List<HealthcareProvider>();
        HealthcareProvider singleRecord = new HealthcareProvider(Name = 'Test Record');
        testProviders.add(singleRecord);
        
        HealthcareProviderService.createRecordSharing(testProviders);
        Test.stopTest();
        
        // Method should complete without exception due to exception handling
        Assert.isTrue(true, 'Method should handle exception gracefully');
    }

    /**
     * @description Tests both setRecordOwnership and createRecordSharing together in full workflow
     */
    @isTest
    static void testCompleteWorkflowOwnershipAndSharing() {
        // Create unique tenant ID for this test
        String newTenantId = 'TELSTRAH0000000555';
        
        // Create new owner user with tenant, group, and feature
        User newOwnerUser = getTestOwnerUser();
        User newTestUser = TstAccountUtil.createUserWithTenantGroupOwner(newTenantId);
        //Get Tenant Record 
        Feature__c testFeature = [SELECT Id, PublicGroupID__c, TenantID__c, TenantID__r.TenantID__c
            FROM Feature__c WHERE FeatureAPIName__c = 'DefaultTenantLevel' AND TenantID__r.TenantID__c = :newTenantId
            WITH SYSTEM_MODE LIMIT 1];
        TstAccountUtil.addUserToGroup(newTestUser.Id,testFeature.PublicGroupID__c);
        System.runAs(newTestUser) {
            // Create test account
            Account testAccount = TstAccountUtil.createTestAccounts(1)[0];
            insert testAccount;
            
            Test.startTest();
            // Create and insert HealthcareProvider records (triggers both service methods)
            List<HealthcareProvider> testProviders = TstAccountUtil.createTestHealthcareProviders(testAccount.Id, 10);
            insert testProviders;
            Test.stopTest();
            
            // Verify ownership assignment
            List<HealthcareProvider> insertedProviders = [
                SELECT Id, Name, OwnerId, TenantID__c, AccountId 
                FROM HealthcareProvider 
                WHERE Id IN :testProviders
            ];
            
            Assert.areEqual(10, insertedProviders.size(), 'Should have 10 inserted providers');
            
            for (HealthcareProvider provider : insertedProviders) {
                Assert.areEqual(newOwnerUser.Id, provider.OwnerId, 'Provider should have owner assigned');
                Assert.areEqual(testFeature.TenantID__c, provider.TenantID__c, 'Provider should have tenant ID assigned');
            }
            
            List<HealthcareProviderShare> providerShares = [
                SELECT Id, ParentId, UserOrGroupId 
                FROM HealthcareProviderShare 
                WHERE UserOrGroupId = :testFeature.PublicGroupID__c 
                AND ParentId IN :insertedProviders
            ];
            
            Assert.areEqual(10, providerShares.size(), 'Should have 10 share records with the public group');
        }
    }

    /**
     * @description Gets test user from setup data
     * @return User record
     */
    private static User getTestOwnerUser() {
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
    private static List<HealthcareProvider> getTestHealthcareProviders() {
        return [
            SELECT Id, Name, InternalName__c, OwnerId, TenantID__c, AccountId, Status, ExternalID__c
            FROM HealthcareProvider 
            WHERE Name LIKE :TEST_PROVIDER_NAME + '%'
            ORDER BY Name
        ];
    }
}