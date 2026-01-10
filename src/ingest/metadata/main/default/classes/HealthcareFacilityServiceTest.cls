/**
 * @description Comprehensive test class for HealthcareFacilityService
 * Tests service layer methods for HealthcareFacility record ownership and sharing
 * @group Service Tests
 * @see HealthcareFacilityService
 * @see RecordSharingUtility
 * @see TenantSharingCacheWrapper
 */
@isTest
private class HealthcareFacilityServiceTest {
    
    private static final String TEST_TENANT_ID = 'HZFACILITY0000001';
    private static final String TEST_TENANT_ID_02 = 'HZFACILITY0000002';

    @TestSetup
    static void setupTestData() {

        // Create Owner, Test User With Tenant PublicGroup Feature for First Tenant 
        User orgAdminTenantUser = TstAccountUtil.createUserWithTenantGroupOwner(TEST_TENANT_ID);

        // Create Owner, Test User With Tenant PublicGroup Feature for Second Tenant 
        User orgAdminTenantUser02 = TstAccountUtil.createUserWithTenantGroupOwner(TEST_TENANT_ID_02);
        System.assertNotEquals(null, orgAdminTenantUser02, 'Test user should be created');
        System.runAs(orgAdminTenantUser) {

            // Get Tenant Record 
            Tenant__c testTenant = [SELECT Id FROM Tenant__c WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
            System.assertNotEquals(null, testTenant, 'Tenant should be created');

            Map<String,Object> accountData = new Map<String,Object>{
                'RecordTypeId' => Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Organisation').getRecordTypeId(),
                'Name' => 'Organisation Account for HealthcareFacility'
            };
            SObjectTestBuilder accountBuilder = new SObjectTestBuilder(Account.SObjectType, accountData);
            Account testAccount = (Account) accountBuilder.build().getRecord();
            insert testAccount;
        }
    }

    /**
     * @description Tests setRecordOwnership with single HealthcareFacility record
     * Verifies TenantID is set from current user's session cache
     */
    @isTest
    static void testSetRecordOwnershipSingleRecord() {

        // Get Test User 
        User testUser = getTestUser();
        
        System.runAs(testUser){

            // Get Tenant Record 
            Tenant__c testTenant = [SELECT Id FROM Tenant__c WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];

            // Get Account Record 
            Account testAccount = [SELECT Id FROM Account WHERE Name = 'Organisation Account for HealthcareFacility' LIMIT 1];

            Map<String,Object> facilityData = new Map<String,Object>{
                'AccountId' => testAccount.Id,
                'Name' => 'Test Healthcare Facility'
            };
            SObjectTestBuilder facilityBuilder = new SObjectTestBuilder(HealthcareFacility.SObjectType, facilityData);
            HealthcareFacility testFacility = (HealthcareFacility) facilityBuilder.build().getRecord();
            Test.startTest();
            insert testFacility;
            Test.stopTest();

            // Verify the trigger handler processed the record
            HealthcareFacility insertedFacility = [
                SELECT Id, Name, TenantID__c 
                FROM HealthcareFacility 
                WHERE Id = :testFacility.Id
            ];
            System.assertNotEquals(null, insertedFacility, 'HealthcareFacility should be inserted');
            System.assertNotEquals(null, insertedFacility.TenantID__c, 'TenantID should be set');
            System.assertEquals(testTenant.Id, insertedFacility.TenantID__c, 'TenantID should match tenant');

        }
        
    }

    /**
     * @description Tests setRecordOwnership with multiple HealthcareFacility records
     * Verifies bulk processing and TenantID assignment
     */
    @isTest
    static void testSetRecordOwnershipMultipleRecords() {
        User testUser = getTestUser();
        
        System.runAs(testUser) {

            //Get Tenant Record 
            Tenant__c testTenant = [SELECT Id FROM Tenant__c WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
            // Get Account Record 
            Account testAccount = [SELECT Id FROM Account WHERE Name = 'Organisation Account for HealthcareFacility' LIMIT 1];

            // Create HealthcareFacility Records
            Map<String,Object> facilityData = new Map<String,Object>{
                'AccountId' => testAccount.Id,
                'Name' => 'Test Healthcare Facility'
            };
            SObjectTestBuilder facilityBuilder = new SObjectTestBuilder(HealthcareFacility.SObjectType, facilityData);
            facilityBuilder.build();
            List<HealthcareFacility> testFacilities = (List<HealthcareFacility>) facilityBuilder.buildList('Name', 5);
            
            Test.startTest();
            insert testFacilities;
            Test.stopTest();
            
            // Query and verify all records have TenantID set
            List<HealthcareFacility> insertedFacilities = [
                SELECT Id, Name, TenantID__c, TenantID__r.TenantID__c
                FROM HealthcareFacility 
                WHERE Id IN :testFacilities
            ];
            
            System.assertEquals(5, insertedFacilities.size(), 'Should have 5 facilities inserted');
            
            for (HealthcareFacility facility : insertedFacilities) {
                System.assertNotEquals(null, facility.TenantID__c, 'TenantID should be set for all records');
                System.assertEquals(TEST_TENANT_ID, facility.TenantID__r.TenantID__c, 
                    'TenantID should match user tenant for all records');
                System.assertEquals(testTenant.Id, facility.TenantID__c, 'TenantID should match tenant');
            }
        }
    }

    /**
     * @description Tests setRecordOwnership with bulk insert (200+ records)
     * Verifies performance and governor limits
     */
    @isTest
    static void testSetRecordOwnershipBulkRecords() {

        User testUser = getTestUser();
        System.runAs(testUser) {

            // Get Tenant Record 
            Tenant__c testTenant = [SELECT Id FROM Tenant__c WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];

            // Get Account Record 
            Account testAccount = [SELECT Id FROM Account WHERE Name = 'Organisation Account for HealthcareFacility' LIMIT 1];

            // Create 200 HealthcareFacility Records
            Map<String,Object> facilityData = new Map<String,Object>{
                'AccountId' => testAccount.Id,
                'Name' => 'Test Healthcare Facility'
            };
            SObjectTestBuilder facilityBuilder = new SObjectTestBuilder(HealthcareFacility.SObjectType, facilityData);
            facilityBuilder.build();
            List<HealthcareFacility> testFacilities = (List<HealthcareFacility>) facilityBuilder.buildList('Name', 200);
            
            Test.startTest();
            insert testFacilities;
            Test.stopTest();
            
            // Query and verify all records have TenantID set
            List<HealthcareFacility> insertedFacilities = [
                SELECT Id, TenantID__c, TenantID__r.TenantID__c
                FROM HealthcareFacility 
                WHERE Id IN :testFacilities
            ];
            
            System.assertEquals(200, insertedFacilities.size(), 'Should have 200 facilities inserted');
            
            for (HealthcareFacility facility : insertedFacilities) {
                System.assertNotEquals(null, facility.TenantID__c, 'TenantID should be set for all records');
                System.assertEquals(TEST_TENANT_ID, facility.TenantID__r.TenantID__c, 
                    'TenantID should match user tenant for all records');
                System.assertEquals(testTenant.Id, facility.TenantID__c, 'TenantID should match tenant');
            }
        }
    }


    /**
     * @description Test for the HealthcareFacility parent Account OwnerId and TenantID
     * Verifies parent Account has correct ownership and tenant assignment
     */
    @isTest
    static void testHealthcareFacilityOwnerIdOnParentRecord() {

        User testUser = [SELECT Id FROM User WHERE LastName = 'TestUserRecord' and TenantID__c = :TEST_TENANT_ID_02 LIMIT 1];
        User testOwner = TstAccountUtil.createOrgLevelRecordOwner();
        System.runAs(testUser) {

            // Get Tenant Record
            Tenant__c testTenant = [SELECT Id FROM Tenant__c WHERE TenantID__c = :TEST_TENANT_ID_02 LIMIT 1];

            // Create Account Record 
            Map<String,Object> accountData = new Map<String,Object>{
                'RecordTypeId' => Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Organisation').getRecordTypeId(),
                'Name' => 'Test Account for HealthcareFacility'
            };
            SObjectTestBuilder accountBuilder = new SObjectTestBuilder(Account.SObjectType, accountData);
            Account testAccount = (Account) accountBuilder.build().getRecord();
            insert testAccount;

            // Create HealthcareFacility Record 
            Map<String,Object> facilityData = new Map<String,Object>{
                'AccountId' => testAccount.Id,
                'Name' => 'Test Facility for Owner Test'
            };
            SObjectTestBuilder facilityBuilder = new SObjectTestBuilder(HealthcareFacility.SObjectType, facilityData);
            HealthcareFacility testFacility = (HealthcareFacility) facilityBuilder.build().getRecord();
            Test.startTest();
            insert testFacility;
            Test.stopTest();

            // Verify the trigger handler processed the record
            HealthcareFacility insertedFacility = [
                SELECT Id, Name, AccountId, TenantID__c 
                FROM HealthcareFacility 
                WHERE Id = :testFacility.Id
            ];
            System.assertNotEquals(null, insertedFacility, 'HealthcareFacility should be inserted');
            System.assertNotEquals(null, insertedFacility.TenantID__c, 'TenantID should be set');
            System.assertEquals(testTenant.Id, insertedFacility.TenantID__c, 'TenantID should match tenant');

            // Get the Parent Record to check the OwnerId
            Account insertedAccount = [SELECT Id, OwnerId, TenantID__c FROM Account WHERE Id = :testAccount.Id LIMIT 1];
            System.assertNotEquals(null, insertedAccount, 'Account should be inserted');
            System.assertNotEquals(null, insertedAccount.OwnerId, 'OwnerId should be set');
            System.assertEquals(testOwner.Id, insertedAccount.OwnerId, 'OwnerId should match org-level owner');
            System.assertEquals(testTenant.Id, insertedAccount.TenantID__c, 'TenantID should match tenant');

        }
    }

    /**
     * @description Negative Test: Tests setRecordOwnership with null facility list
     * Verifies the method handles null input gracefully
     */
    @isTest
    static void testSetRecordOwnershipWithNullList() {
        User testUser = getTestUser();
        
        System.runAs(testUser) {
            Test.startTest();
            
            // Call the method with null list using instance method
            HealthcareFacilityService service = new HealthcareFacilityService();
            service.setTenantId(null);
            
            Test.stopTest();
            
            // Verify no exception was thrown
            System.assert(true, 'setRecordOwnership should handle null list without throwing exception');
        }
    }

    /**
     * @description Negative Test: Tests setRecordOwnership with empty facility list
     * Verifies the method handles empty list gracefully
     */
    @isTest
    static void testSetRecordOwnershipWithEmptyList() {
        User testUser = getTestUser();
        
        System.runAs(testUser) {
            List<HealthcareFacility> emptyFacilities = new List<HealthcareFacility>();
            
            Test.startTest();
            
            // Call the method with empty list using instance method
            HealthcareFacilityService service = new HealthcareFacilityService();
            service.setTenantId(emptyFacilities);
            
            Test.stopTest();
            
            // Verify no exception was thrown
            System.assertEquals(0, emptyFacilities.size(), 'List should remain empty');
            System.assert(true, 'setRecordOwnership should handle empty list without throwing exception');
        }
    }

    /** 
     * @description Helper method to get test user
     * @return User
     */
    private static User getTestUser() {
        return [SELECT Id FROM User WHERE LastName = 'TestUserRecord' and TenantID__c = :TEST_TENANT_ID LIMIT 1];
    }
    
}