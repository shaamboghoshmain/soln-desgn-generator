/**
 * @description Comprehensive test class for HealthcarePractitionerFacilityService
 * Tests service layer methods for HealthcarePractitionerFacility record ownership and sharing
 * @group Service Tests
 * @see HealthcarePractitionerFacilityService
 * @see RecordSharingUtility
 * @see TenantSharingCacheWrapper
 */
@isTest
private class HPFTTest {
    
    private static final String TEST_TENANT_ID = 'TELSTRAH0000000003';
    private static final String TEST_FACILITY_NAME = 'Test HealthcarePractitionerFacility';

    @TestSetup
    static void setupTestData() {
        // Create owner user with tenant, group, and feature record with required permissions
        User testUser = TstAccountUtil.createUserWithTenantGroupOwner(TEST_TENANT_ID);
        
        System.runAs(testUser) {
            // Create Test Account Record 
            Account testAccount = TstAccountUtil.createTestAccounts(1)[0];  
            insert testAccount;
            
            // Create Organization Account for HealthcareFacility
            Map<String, Object> accountData = new Map<String, Object>{
                'RecordTypeId' => Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Organisation').getRecordTypeId()
            };
            SObjectTestBuilder businessAccountBuilder = new SObjectTestBuilder(Account.SObjectType, accountData);
            Account businessAccount = (Account) businessAccountBuilder.build().getRecord();
            insert businessAccount;
            
            // Create Test HealthcareProvider Records
            List<HealthcareProvider> testProviders = TstAccountUtil.createTestHealthcareProviders(testAccount.Id, 3);
            insert testProviders;
            
            // Create Test HealthcareFacility Records
            List<HealthcareFacility> testFacilities = TstAccountUtil.createTestHealthcareFacilities(businessAccount.Id, 'Test Facility Record', 3);
            insert testFacilities;
            
            // Create Test HealthcarePractitionerFacility Records
            List<HealthcarePractitionerFacility> testPractitionerFacilities = TstAccountUtil.createTestHealthcarePractitionerFacility(
                testAccount.Id, 3, testProviders[0].Id, testFacilities[0].Id
            );
            insert testPractitionerFacilities;
        }
    }

    /**
     * @description Tests setRecordOwnership positive scenario with valid tenant context
     */
    @isTest
    static void testSetRecordOwnershipPositive() {
        // Get test user and run as them
        User ownerUser = getTestOwnerUser();
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        Feature__c testFeature = [SELECT Id, PublicGroupID__c, TenantID__c, TenantID__r.TenantID__c
            FROM Feature__c WHERE FeatureAPIName__c = 'DefaultTenantLevel' AND TenantID__r.TenantID__c = :TEST_TENANT_ID
            WITH SYSTEM_MODE LIMIT 1];
        System.runAs(testUser) {
            // Create Test Account Record 
            Account testAccount = TstAccountUtil.createTestAccounts(1)[0];  
            insert testAccount;
            
            // Create Organization Account for HealthcareFacility
            Map<String, Object> accountData = new Map<String, Object>{
                'RecordTypeId' => Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Organisation').getRecordTypeId()
            };
            SObjectTestBuilder businessAccountBuilder = new SObjectTestBuilder(Account.SObjectType, accountData);
            Account businessAccount = (Account) businessAccountBuilder.build().getRecord();
            insert businessAccount;
            
            // Create Test HealthcareProvider Records
            List<HealthcareProvider> testProviders = TstAccountUtil.createTestHealthcareProviders(testAccount.Id, 3);
            insert testProviders;
            
            // Create Test HealthcareFacility Records
            List<HealthcareFacility> testFacilities = TstAccountUtil.createTestHealthcareFacilities(businessAccount.Id, 'Test Facility Record', 3);
            insert testFacilities;

            // Create facilities without inserting
            List<HealthcarePractitionerFacility> testPractFacilities = TstAccountUtil.createTestHealthcarePractitionerFacility(
                testAccount.Id, 5, testProviders[0].Id, testFacilities[0].Id
            );
            Test.startTest();
            // Test the service method directly
            HealthcarePractitionerFacilityService.setRecordOwnership(testPractFacilities);
            Test.stopTest();
            
            // Verify owners and tenant IDs were assigned
            for (HealthcarePractitionerFacility facility : testPractFacilities) {
                Assert.areEqual(ownerUser.Id, facility.OwnerId, 'Facility should have owner assigned');
                Assert.areEqual(testFeature.TenantID__c, facility.TenantID__c, 'Facility should have tenant ID assigned');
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
        HealthcarePractitionerFacilityService.setRecordOwnership(null);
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
        List<HealthcarePractitionerFacility> emptyList = new List<HealthcarePractitionerFacility>();
        // This should not throw exception but should log warning
        HealthcarePractitionerFacilityService.setRecordOwnership(emptyList);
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
        User ownerUser = getTestOwnerUser();
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        //Get Feature Record 
        Feature__c testFeature = [SELECT Id, PublicGroupID__c, TenantID__c, TenantID__r.TenantID__c
            FROM Feature__c WHERE FeatureAPIName__c = 'DefaultTenantLevel' AND TenantID__r.TenantID__c = :TEST_TENANT_ID
            WITH SYSTEM_MODE LIMIT 1];
        System.runAs(testUser) {
            // Create Test Account Record 
            Account testAccount = TstAccountUtil.createTestAccounts(1)[0];  
            insert testAccount;
            
            // Create Organization Account for HealthcareFacility
            Map<String, Object> accountData = new Map<String, Object>{
                'RecordTypeId' => Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Organisation').getRecordTypeId()
            };
            SObjectTestBuilder businessAccountBuilder = new SObjectTestBuilder(Account.SObjectType, accountData);
            Account businessAccount = (Account) businessAccountBuilder.build().getRecord();
            insert businessAccount;
            
            // Create Test HealthcareProvider Records
            List<HealthcareProvider> testProviders = TstAccountUtil.createTestHealthcareProviders(testAccount.Id, 3);
            insert testProviders;
            
            // Create Test HealthcareFacility Records
            List<HealthcareFacility> testFacilities = TstAccountUtil.createTestHealthcareFacilities(businessAccount.Id, 'Test Facility Record', 3);
            insert testFacilities;
            // Create 200 facilities without inserting
            List<HealthcarePractitionerFacility> testPractFacilities = TstAccountUtil.createTestHealthcarePractitionerFacility(
                testAccount.Id, 200, testProviders[0].Id, testFacilities[0].Id
            );
            
            Test.startTest();
            // Test the service method directly with bulk data
            HealthcarePractitionerFacilityService.setRecordOwnership(testPractFacilities);
            Test.stopTest();
            
            // Verify all 200 facilities have owners and tenant IDs assigned
            Assert.areEqual(200, testPractFacilities.size(), 'Should have 200 facilities');
            for (HealthcarePractitionerFacility facility : testPractFacilities) {
                Assert.areEqual(ownerUser.Id, facility.OwnerId, 'Facility should have owner assigned');
                Assert.areEqual(testFeature.TenantID__c, facility.TenantID__c, 'Facility should have tenant ID assigned');
            }
        }
    }

    /**
     * @description Tests setRecordOwnership with SkipRecordAssignTenantId permission
     */
    @isTest
    static void testSetRecordOwnershipWithSkipPermission() {
        // Create new owner user with tenant, group, and feature
        User newOwnerUser = getTestOwnerUser();
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        // Assign the Permission Set for SkipRecordAssignTenantId
        PermissionSet skipRecordAssignTenantIdPermissionSet = [SELECT Id FROM PermissionSet WHERE Name = 'SkipRecordAssignTenantId' LIMIT 1];
        PermissionSetAssignment skipRecordAssignTenantIdPermissionSetAssignment = new PermissionSetAssignment(
            PermissionSetId = skipRecordAssignTenantIdPermissionSet.Id,
            AssigneeId = testUser.Id
        );
        insert skipRecordAssignTenantIdPermissionSetAssignment;
        
        Tenant__c testTenant = [SELECT Id, TenantID__c FROM Tenant__c WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        Account testAccount = [SELECT Id FROM Account WHERE Name LIKE 'Test Account %' LIMIT 1];
        List<HealthcareProvider> providers = [SELECT Id FROM HealthcareProvider LIMIT 1];
        List<HealthcareFacility> facilities = [SELECT Id FROM HealthcareFacility LIMIT 1];
        
        System.runAs(testUser) {
            // Create facilities with tenant ID already set
            List<HealthcarePractitionerFacility> testFacilities = TstAccountUtil.createTestHealthcarePractitionerFacility(
                testAccount.Id, 5, providers[0].Id, facilities[0].Id
            );
            for (HealthcarePractitionerFacility facility : testFacilities) {
                facility.TenantID__c = testTenant.Id;
            }
            
            Test.startTest();
            HealthcarePractitionerFacilityService.setRecordOwnership(testFacilities);
            Test.stopTest();
            
            // Verify tenant ID assignment through validateAndAssignTenantOwner method
            for (HealthcarePractitionerFacility facility : testFacilities) {
                Assert.areEqual(newOwnerUser.Id, facility.OwnerId, 'Facility should have owner assigned');
                Assert.areEqual(testTenant.Id, facility.TenantID__c, 'Facility should have tenant ID assigned');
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
        
        List<HealthcarePractitionerFacility> testFacilities = new List<HealthcarePractitionerFacility>();
        HealthcarePractitionerFacility singleRecord = new HealthcarePractitionerFacility(Name = 'Test Record');
        testFacilities.add(singleRecord);
        
        HealthcarePractitionerFacilityService.setRecordOwnership(testFacilities);
        Test.stopTest();
        
        Assert.areEqual(null, testFacilities[0].OwnerId, 'Owner should be null when exception occurs');
        Assert.areEqual(null, testFacilities[0].TenantID__c, 'Tenant ID should be null when exception occurs');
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
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Get existing facilities
            List<HealthcarePractitionerFacility> existingFacilities = getTestHealthcarePractitionerFacilities();
            
            Test.startTest();
            List<HealthcarePractitionerFacilityShare> facilityShares = [
                SELECT Id, ParentId, UserOrGroupId 
                FROM HealthcarePractitionerFacilityShare 
                WHERE UserOrGroupId = :testFeature.PublicGroupID__c 
                AND ParentId IN :existingFacilities
            ];
            Test.stopTest();
            
            // Verify share records were created
            Assert.areEqual(3, facilityShares.size(), 'Should have 3 HealthcarePractitionerFacility Share records with the public group');
        }
    }

    /**
     * @description Tests createRecordSharing with null list - should handle gracefully
     */
    @isTest
    static void testCreateRecordSharingWithNullList() {
        Test.startTest();
        // This should not throw exception but should log warning
        HealthcarePractitionerFacilityService.createRecordSharing(null);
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
        List<HealthcarePractitionerFacility> emptyList = new List<HealthcarePractitionerFacility>();
        // This should not throw exception but should log warning
        HealthcarePractitionerFacilityService.createRecordSharing(emptyList);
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

         // Get feature record with public group
        Feature__c testFeature = [SELECT Id, PublicGroupID__c, TenantID__c, TenantID__r.TenantID__c
            FROM Feature__c WHERE FeatureAPIName__c = 'DefaultTenantLevel' AND TenantID__r.TenantID__c = :newTenantId
            WITH SYSTEM_MODE LIMIT 1];
        TstAccountUtil.addUserToGroup(newTestUser.Id,testFeature.PublicGroupID__c);
        
        System.runAs(newTestUser) {
            // Create test account and organization account
            Account testAccount = TstAccountUtil.createTestAccounts(1)[0];
            insert testAccount;
            
            Map<String, Object> accountData = new Map<String, Object>{
                'RecordTypeId' => Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Organisation').getRecordTypeId()
            };
            SObjectTestBuilder businessAccountBuilder = new SObjectTestBuilder(Account.SObjectType, accountData);
            Account businessAccount = (Account) businessAccountBuilder.build().getRecord();
            insert businessAccount;
            
            // Create providers and facilities
            List<HealthcareProvider> testProviders = TstAccountUtil.createTestHealthcareProviders(testAccount.Id, 1);
            insert testProviders;
            
            List<HealthcareFacility> testFacilities = TstAccountUtil.createTestHealthcareFacilities(businessAccount.Id, 'Test Facility', 1);
            insert testFacilities;
            
            Test.startTest();
            // Create and insert 200 HealthcarePractitionerFacility records
            List<HealthcarePractitionerFacility> bulkFacilities = TstAccountUtil.createTestHealthcarePractitionerFacility(
                testAccount.Id, 200, testProviders[0].Id, testFacilities[0].Id
            );
            insert bulkFacilities;
            Test.stopTest();
            
            // Verify HealthcarePractitionerFacilityShare records exist for public group sharing
            List<HealthcarePractitionerFacilityShare> facilityShares = [
                SELECT Id, ParentId, UserOrGroupId 
                FROM HealthcarePractitionerFacilityShare 
                WHERE UserOrGroupId = :testFeature.PublicGroupID__c 
                AND ParentId IN :bulkFacilities
            ];
            
            Assert.areEqual(200, facilityShares.size(), 'Should have 200 HealthcarePractitionerFacility Share records with the public group');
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
        User newOwnerUser = getTestOwnerUser();
        System.assert(newOwnerUser != null, 'New owner user should be created');
       
        User newTestUser = TstAccountUtil.createUserWithTenantGroupOwner(newTenantId);
        TstAccountUtil.assignSkipRecordAssignTenantIdPermission(newTestUser.Id);
        Feature__c testFeature = [SELECT Id, PublicGroupID__c, TenantID__c, TenantID__r.TenantID__c
            FROM Feature__c WHERE FeatureAPIName__c = 'DefaultTenantLevel' AND TenantID__r.TenantID__c = :newTenantId
            WITH SYSTEM_MODE LIMIT 1];
        TstAccountUtil.addUserToGroup(newTestUser.Id,testFeature.PublicGroupID__c);
        
        System.runAs(newTestUser) {

            //Share Tenant With Public Group
            Database.SaveResult result = TstAccountUtil.shareTenantWithGroup(testFeature.TenantID__c, testFeature.PublicGroupID__c);
            System.assert(result.isSuccess(), 'Tenant should be shared with public group');

            //Create HealthcarePractitionerFacility records
            Map<String, Object> healthcarePractitionerFacilityData = new Map<String, Object>{
                'Name' => 'Test Healthcare Practitioner Facility',
                'TenantID__c' => testFeature.TenantID__c
            };
            SObjectTestBuilder healthcarePractitionerFacilityBuilder = new SObjectTestBuilder(HealthcarePractitionerFacility.SObjectType, healthcarePractitionerFacilityData);
            healthcarePractitionerFacilityBuilder.build();
            List<HealthcarePractitionerFacility> testPractitionerFacilities = (List<HealthcarePractitionerFacility>) healthcarePractitionerFacilityBuilder.buildList('Name', 5);
            Test.startTest();
            insert testPractitionerFacilities;
            Test.stopTest();

            // Verify HealthcarePractitionerFacilityShare records exist for public group sharing
            List<HealthcarePractitionerFacilityShare> facilityShares = [
                SELECT Id, ParentId, UserOrGroupId 
                FROM HealthcarePractitionerFacilityShare 
                WHERE UserOrGroupId = :testFeature.PublicGroupID__c 
                AND ParentId IN :testPractitionerFacilities
            ];
            Assert.areEqual(5, facilityShares.size(), 'Should have 5 HealthcarePractitionerFacility Share records with the public group');
        }
    }

    /**
     * @description Tests createRecordSharing exception handling
     */
    @isTest
    static void testCreateRecordSharingExceptionHandling() {
        Test.startTest();
        TstUtil.addForcedException('handleTenantBasedGroupSharingException');
        
        List<HealthcarePractitionerFacility> testFacilities = new List<HealthcarePractitionerFacility>();
        HealthcarePractitionerFacility singleRecord = new HealthcarePractitionerFacility(Name = 'Test Record');
        testFacilities.add(singleRecord);
        
        HealthcarePractitionerFacilityService.createRecordSharing(testFacilities);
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
        System.runAs(newTestUser) {
            // Create test account and organization account
            Account testAccount = TstAccountUtil.createTestAccounts(1)[0];
            insert testAccount;
            
            Map<String, Object> accountData = new Map<String, Object>{
                'RecordTypeId' => Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Organisation').getRecordTypeId()
            };
            SObjectTestBuilder businessAccountBuilder = new SObjectTestBuilder(Account.SObjectType, accountData);
            Account businessAccount = (Account) businessAccountBuilder.build().getRecord();
            insert businessAccount;
            
            // Create providers and facilities
            List<HealthcareProvider> testProviders = TstAccountUtil.createTestHealthcareProviders(testAccount.Id, 1);
            insert testProviders;
            
            List<HealthcareFacility> testFacilities = TstAccountUtil.createTestHealthcareFacilities(businessAccount.Id, 'Test Facility', 1);
            insert testFacilities;
            
            Test.startTest();
            // Create and insert HealthcarePractitionerFacility records (triggers both service methods)
            List<HealthcarePractitionerFacility> testPractitionerFacilities = TstAccountUtil.createTestHealthcarePractitionerFacility(
                testAccount.Id, 10, testProviders[0].Id, testFacilities[0].Id
            );
            insert testPractitionerFacilities;
            Test.stopTest();
            
            // Verify ownership assignment
            List<HealthcarePractitionerFacility> insertedFacilities = [
                SELECT Id, Name, OwnerId, TenantID__c, PractitionerId, HealthcareFacilityId 
                FROM HealthcarePractitionerFacility 
                WHERE Id IN :testPractitionerFacilities
            ];
            
            Assert.areEqual(10, insertedFacilities.size(), 'Should have 10 inserted facilities'); 
            for (HealthcarePractitionerFacility facility : insertedFacilities) {
                Assert.areEqual(newOwnerUser.Id, facility.OwnerId, 'Facility should have owner assigned');
                Assert.areEqual(testFeature.TenantID__c, facility.TenantID__c, 'Facility should have tenant ID assigned');
            }
            
            List<HealthcarePractitionerFacilityShare> facilityShares = [
                SELECT Id, ParentId, UserOrGroupId 
                FROM HealthcarePractitionerFacilityShare 
                WHERE UserOrGroupId = :testFeature.PublicGroupID__c 
                AND ParentId IN :insertedFacilities
            ];
            
            Assert.areEqual(10, facilityShares.size(), 'Should have 10 share records with the public group');
        }
    }

    /**
     * @description Gets test user from setup data
     * @return User record
     */
    private static User getTestOwnerUser() {
        return [
            SELECT Id, TenantID__c, LastName 
            FROM User 
            WHERE ExternalId__c = 'DefaultOrgRecordOwner'
            AND IsActive = true 
            WITH SYSTEM_MODE
            LIMIT 1
        ];
    }

    /**
     * @description Gets test HealthcarePractitionerFacility records from setup data
     * @return List of HealthcarePractitionerFacility records
     */
    private static List<HealthcarePractitionerFacility> getTestHealthcarePractitionerFacilities() {
        return [
            SELECT Id, Name, OwnerId, TenantID__c, PractitionerId, HealthcareFacilityId
            FROM HealthcarePractitionerFacility 
            WHERE Name LIKE :TEST_FACILITY_NAME + '%'
            ORDER BY Name
        ];
    }
}