/**
 * @description Test class for Contact_Point_Address_After_Save flow
 * Provides comprehensive test coverage for the ContactPointAddress after-save flow including
 * record creation scenarios, address updates, and various flow decision paths.
 * 
 * @group Flow Tests
 * @see Contact_Point_Address_After_Save
 */
@IsTest(isParallel=False)
private class ContactPointAddressAfterSaveTest {
    
    private static final String ORGANISATION_RECORD_TYPE = 'Organisation';
    private static final String TEST_TENANT_ID = 'TESTCPA001';
    private static final String EXTERNAL_ID = 'CPATest001';
    private static final String REQUIRED_PERMISSION = 'ManageDemographicPSBase';
    
    // Test data constants
    private static final String TEST_COUNTRY = 'Australia';
    private static final String TEST_STATE_VIC = 'VIC';
    private static final String TEST_CITY_MELBOURNE = 'Melbourne';
    private static final String TEST_POSTCODE_MELBOURNE = '3000';
    private static final String TEST_STREET_1 = '123 Medical Centre Drive';
    private static final String TEST_STREET_2 = '456 Hospital Lane';
    
    /**
     * @description Test setup method for creating required test data
     * Creates user, tenant, and organization account for flow testing
     */
    @TestSetup
    static void setupTestData() {

        // Create org-level record owner user
        User orgLevelOwner = TstAccountUtil.createOrgLevelRecordOwner();
        System.assertNotEquals(null, orgLevelOwner, 'Org-level owner should be created');
        
        // Create test user with required permissions
        User testUser = TstUtil.createRunAsUser(
            'CustomerBusinessPersona',
            new List<String>{
                'ManageDemographicPS',
                REQUIRED_PERMISSION,
                'HealthCloudFoundation'
            },
            new Map<String, Object>{
                'th_dev__TenantID__c' => 'TestTenant',
                'LastName' => 'OwnerTestTenant',
                'th_dev__ExternalID__c' => EXTERNAL_ID
            }
        );
        
        //Creating Public Group
        Group publicGroup = TstBase.createRegularPublicGroup('TenantTestGroup');

        // Add test user to public group to review the Records
        GroupMember testUserGM = new GroupMember(
            UserOrGroupId = testUser.Id,
            GroupId = publicGroup.Id
        );
        insert testUserGM;

        System.runAs(testUser) {
            // Create Tenant record
            Map<String, Object> tenantData = new Map<String, Object>{
                'Name' => 'TestTenant',
                'TenantID__c' => 'TestTenant'
            };
            SObjectTestBuilder tenantBuilder = new SObjectTestBuilder(Tenant__c.SObjectType, tenantData);
            Tenant__c testTenant = (Tenant__c) tenantBuilder.build().getRecord();
            insert testTenant;
            
            // Create Feature record with public group
            Map<String, Object> featureData = new Map<String, Object>{
                'FeatureAPIName__c' => 'DefaultTenantLevel',
                'TenantID__c' => testTenant.Id,
                'PublicGroupID__c' => publicGroup.Id
            };
            SObjectTestBuilder featureBuilder = new SObjectTestBuilder(Feature__c.SObjectType, featureData);
            Feature__c testFeature = (Feature__c) featureBuilder.build().getRecord();
            testFeature.IsPublicGroupFeature__c = true;
            testFeature.IsTemplate__c = false;
            insert testFeature;
            
            // Create Organisation RecordType Account
            Map<String, Object> orgAccountData = new Map<String, Object>{
                'Name' => 'Test Organisation Account',
                'RecordTypeId' => Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get(ORGANISATION_RECORD_TYPE).getRecordTypeId(),
                'TenantID__c' => testTenant.Id
            };
            SObjectTestBuilder orgAccountBuilder = new SObjectTestBuilder(Account.SObjectType, orgAccountData);
            Account orgAccount = (Account) orgAccountBuilder.build().getRecord();
            insert orgAccount;
        }
    }
    
    /**
     * @description Test new record creation with AddressType 'Both' creates postal address
     */
    @IsTest
    static void testNewRecordWithBothAddressTypeCreatesPostalAddress() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        
        System.runAs(testUser) {
            Account orgAccount = [SELECT Id FROM Account WHERE Name = 'Test Organisation Account' LIMIT 1];
            
            Test.startTest();
            ContactPointAddress cpa = new ContactPointAddress(
                ParentId = orgAccount.Id,
                AddressType = 'Both',
                Street = TEST_STREET_1,
                City = TEST_CITY_MELBOURNE,
                State = TEST_STATE_VIC,
                PostalCode = TEST_POSTCODE_MELBOURNE,
                Country = TEST_COUNTRY
            );
            insert cpa;
            Test.stopTest();
            
            System.assertEquals(2, [SELECT COUNT() FROM ContactPointAddress WHERE ParentId = :orgAccount.Id], 
                'Should create 2 addresses: Physical and Postal');
        }
    }
    
    /**
     * @description Test postal address is created with correct AddressType
     */
    @IsTest
    static void testBothTypeCreatesPostalAddressType() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        
        System.runAs(testUser) {
            Account orgAccount = [SELECT Id FROM Account WHERE Name = 'Test Organisation Account' LIMIT 1];
            
            Test.startTest();
            ContactPointAddress cpa = new ContactPointAddress(
                ParentId = orgAccount.Id,
                AddressType = 'Both',
                Street = TEST_STREET_1,
                City = TEST_CITY_MELBOURNE
            );
            insert cpa;
            Test.stopTest();
            
            System.assertEquals(1, [SELECT COUNT() FROM ContactPointAddress WHERE ParentId = :orgAccount.Id AND AddressType = 'Postal'], 
                'Should create one address with AddressType Postal');
        }
    }
    
    /**
     * @description Test Both type converts original to Physical AddressType
     */
    @IsTest
    static void testBothTypeConvertsToPhysicalAddressType() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        
        System.runAs(testUser) {
            Account orgAccount = [SELECT Id FROM Account WHERE Name = 'Test Organisation Account' LIMIT 1];
            
            Test.startTest();
            ContactPointAddress cpa = new ContactPointAddress(
                ParentId = orgAccount.Id,
                AddressType = 'Both',
                Street = TEST_STREET_1,
                City = TEST_CITY_MELBOURNE
            );
            insert cpa;
            Test.stopTest();
            
            System.assertEquals('Physical', [SELECT AddressType FROM ContactPointAddress WHERE Id = :cpa.Id].AddressType, 
                'Original address should be converted to Physical type');
        }
    }
    
    /**
     * @description Test new record creation with Physical address type
     */
    @IsTest
    static void testNewRecordWithPhysicalAddressType() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        
        System.runAs(testUser) {
            Account orgAccount = [SELECT Id FROM Account WHERE Name = 'Test Organisation Account' LIMIT 1];
            
            Test.startTest();
            ContactPointAddress cpa = new ContactPointAddress(
                ParentId = orgAccount.Id,
                AddressType = 'Physical',
                Street = TEST_STREET_1,
                City = TEST_CITY_MELBOURNE
            );
            insert cpa;
            Test.stopTest();
            
            System.assertEquals(1, [SELECT COUNT() FROM ContactPointAddress WHERE ParentId = :orgAccount.Id], 
                'Should create only 1 address for Physical type');
        }
    }
    
    /**
     * @description Test new record creation with Postal address type
     */
    @IsTest
    static void testNewRecordWithPostalAddressType() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        
        System.runAs(testUser) {
            Account orgAccount = [SELECT Id FROM Account WHERE Name = 'Test Organisation Account' LIMIT 1];
            
            Test.startTest();
            ContactPointAddress cpa = new ContactPointAddress(
                ParentId = orgAccount.Id,
                AddressType = 'Postal',
                Street = TEST_STREET_1,
                City = TEST_CITY_MELBOURNE
            );
            insert cpa;
            Test.stopTest();
            
            System.assertEquals(1, [SELECT COUNT() FROM ContactPointAddress WHERE ParentId = :orgAccount.Id], 
                'Should create only 1 address for Postal type');
        }
    }
    
    /**
     * @description Test address update creates new ContactPointAddress
     */
    @IsTest
    static void testAddressUpdateCreatesNewRecord() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        
        System.runAs(testUser) {
            Account orgAccount = [SELECT Id FROM Account WHERE Name = 'Test Organisation Account' LIMIT 1];
            
            ContactPointAddress cpa = new ContactPointAddress(
                ParentId = orgAccount.Id,
                AddressType = 'Physical',
                Street = TEST_STREET_1,
                City = TEST_CITY_MELBOURNE
            );
            insert cpa;
            
            Test.startTest();
            cpa.Street = TEST_STREET_2;
            update cpa;
            Test.stopTest();
            
            System.assertEquals(2, [SELECT COUNT() FROM ContactPointAddress WHERE ParentId = :orgAccount.Id], 
                'Should create 2 addresses after update');
        }
    }
    
    /**
     * @description Test address update restores prior address values
     */
    @IsTest
    static void testAddressUpdateRestoresPriorValues() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        
        System.runAs(testUser) {
            Account orgAccount = [SELECT Id FROM Account WHERE Name = 'Test Organisation Account' LIMIT 1];
            
            ContactPointAddress cpa = new ContactPointAddress(
                ParentId = orgAccount.Id,
                AddressType = 'Physical',
                Street = TEST_STREET_1,
                City = TEST_CITY_MELBOURNE
            );
            insert cpa;
            
            Test.startTest();
            cpa.Street = TEST_STREET_2;
            update cpa;
            Test.stopTest();
            
            System.assertEquals(TEST_STREET_1, [SELECT Street FROM ContactPointAddress WHERE Id = :cpa.Id].Street, 
                'Original address should be restored to prior value');
        }
    }
    
    /**
     * @description Test City field update triggers address update flow
     */
    @IsTest
    static void testCityUpdateTriggersFlow() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        
        System.runAs(testUser) {
            Account orgAccount = [SELECT Id FROM Account WHERE Name = 'Test Organisation Account' LIMIT 1];
            
            ContactPointAddress cpa = new ContactPointAddress(
                ParentId = orgAccount.Id,
                AddressType = 'Physical',
                Street = TEST_STREET_1,
                City = TEST_CITY_MELBOURNE
            );
            insert cpa;
            
            Test.startTest();
            cpa.City = 'Sydney';
            update cpa;
            Test.stopTest();
            
            System.assertEquals(2, [SELECT COUNT() FROM ContactPointAddress WHERE ParentId = :orgAccount.Id], 
                'City change should trigger new address creation');
        }
    }
    
    /**
     * @description Test State field update triggers address update flow
     */
    @IsTest
    static void testStateUpdateTriggersFlow() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        
        System.runAs(testUser) {
            Account orgAccount = [SELECT Id FROM Account WHERE Name = 'Test Organisation Account' LIMIT 1];
            
            ContactPointAddress cpa = new ContactPointAddress(
                ParentId = orgAccount.Id,
                AddressType = 'Physical',
                Street = TEST_STREET_1,
                State = TEST_STATE_VIC
            );
            insert cpa;
            
            Test.startTest();
            cpa.State = 'NSW';
            update cpa;
            Test.stopTest();
            
            System.assertEquals(2, [SELECT COUNT() FROM ContactPointAddress WHERE ParentId = :orgAccount.Id], 
                'State change should trigger new address creation');
        }
    }
    
    /**
     * @description Test PostalCode field update triggers address update flow
     */
    @IsTest
    static void testPostalCodeUpdateTriggersFlow() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        
        System.runAs(testUser) {
            Account orgAccount = [SELECT Id FROM Account WHERE Name = 'Test Organisation Account' LIMIT 1];
            
            ContactPointAddress cpa = new ContactPointAddress(
                ParentId = orgAccount.Id,
                AddressType = 'Physical',
                Street = TEST_STREET_1,
                PostalCode = TEST_POSTCODE_MELBOURNE
            );
            insert cpa;
            
            Test.startTest();
            cpa.PostalCode = '2000';
            update cpa;
            Test.stopTest();
            
            System.assertEquals(2, [SELECT COUNT() FROM ContactPointAddress WHERE ParentId = :orgAccount.Id], 
                'PostalCode change should trigger new address creation');
        }
    }
    
    /**
     * @description Test Country field update triggers address update flow
     */
    @IsTest
    static void testCountryUpdateTriggersFlow() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        
        System.runAs(testUser) {
            Account orgAccount = [SELECT Id FROM Account WHERE Name = 'Test Organisation Account' LIMIT 1];
            
            ContactPointAddress cpa = new ContactPointAddress(
                ParentId = orgAccount.Id,
                AddressType = 'Physical',
                Street = TEST_STREET_1,
                Country = TEST_COUNTRY
            );
            insert cpa;
            
            Test.startTest();
            cpa.Country = 'New Zealand';
            update cpa;
            Test.stopTest();
            
            System.assertEquals(2, [SELECT COUNT() FROM ContactPointAddress WHERE ParentId = :orgAccount.Id], 
                'Country change should trigger new address creation');
        }
    }
    
    /**
     * @description Test AddressType change from Physical to Both triggers update flow
     */
    @IsTest
    static void testAddressTypeUpdateToBothTriggersFlow() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        
        System.runAs(testUser) {
            Account orgAccount = [SELECT Id FROM Account WHERE Name = 'Test Organisation Account' LIMIT 1];
            
            ContactPointAddress cpa = new ContactPointAddress(
                ParentId = orgAccount.Id,
                AddressType = 'Physical',
                Street = TEST_STREET_1,
                City = TEST_CITY_MELBOURNE
            );
            insert cpa;
            
            Test.startTest();
            cpa.AddressType = 'Both';
            update cpa;
            Test.stopTest();
            
            System.assertEquals(2, [SELECT COUNT() FROM ContactPointAddress WHERE ParentId = :orgAccount.Id], 
                'AddressType change to Both should create postal address');
        }
    }
    
    /**
     * @description Test new address has ActiveFromDate set to today
     */
    @IsTest
    static void testNewAddressHasCurrentActiveFromDate() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        
        System.runAs(testUser) {
            Account orgAccount = [SELECT Id FROM Account WHERE Name = 'Test Organisation Account' LIMIT 1];
            
            ContactPointAddress cpa = new ContactPointAddress(
                ParentId = orgAccount.Id,
                AddressType = 'Physical',
                Street = TEST_STREET_1,
                City = TEST_CITY_MELBOURNE
            );
            insert cpa;
            
            Test.startTest();
            cpa.Street = TEST_STREET_2;
            update cpa;
            Test.stopTest();
            
            System.assertEquals(Date.today(), 
                [SELECT ActiveFromDate FROM ContactPointAddress WHERE ParentId = :orgAccount.Id AND Street = :TEST_STREET_2].ActiveFromDate, 
                'New address should have ActiveFromDate as today');
        }
    }
    
    /**
     * @description Test bulk operation with multiple new records
     */
    @IsTest
    static void testBulkInsertMultipleRecords() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        
        System.runAs(testUser) {
            Account orgAccount = [SELECT Id FROM Account WHERE Name = 'Test Organisation Account' LIMIT 1];
            
            List<ContactPointAddress> cpaList = new List<ContactPointAddress>();
            for (Integer i = 0; i < 10; i++) {
                cpaList.add(new ContactPointAddress(
                    ParentId = orgAccount.Id,
                    AddressType = 'Physical',
                    Street = TEST_STREET_1 + ' Unit ' + i,
                    City = TEST_CITY_MELBOURNE
                ));
            }
            
            Test.startTest();
            insert cpaList;
            Test.stopTest();
            
            System.assertEquals(10, [SELECT COUNT() FROM ContactPointAddress WHERE ParentId = :orgAccount.Id], 
                'Should successfully insert 10 ContactPointAddresses in bulk');
        }
    }
    
    /**
     * @description Test bulk operation with Both address type creates multiple postal addresses
     */
    @IsTest
    static void testBulkInsertWithBothTypeCreatesMultiplePostal() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        
        System.runAs(testUser) {
            Account orgAccount = [SELECT Id FROM Account WHERE Name = 'Test Organisation Account' LIMIT 1];
            
            List<ContactPointAddress> cpaList = new List<ContactPointAddress>();
            for (Integer i = 0; i < 5; i++) {
                cpaList.add(new ContactPointAddress(
                    ParentId = orgAccount.Id,
                    AddressType = 'Both',
                    Street = TEST_STREET_1 + ' Unit ' + i,
                    City = TEST_CITY_MELBOURNE
                ));
            }
            
            Test.startTest();
            insert cpaList;
            Test.stopTest();
            
            System.assertEquals(10, [SELECT COUNT() FROM ContactPointAddress WHERE ParentId = :orgAccount.Id], 
                'Should create 10 addresses: 5 Physical and 5 Postal');
        }
    }
    
    /**
     * @description Test Street field update on Postal address triggers flow (covers Create_New_Contact_Point_address and Update_Address)
     * This test specifically covers the "Record_updated" decision rule path
     */
    @IsTest
    static void testPostalAddressStreetUpdateFlow() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        
        System.runAs(testUser) {
            Account orgAccount = [SELECT Id FROM Account WHERE Name = 'Test Organisation Account' LIMIT 1];
            
            // Create Postal address (not Physical, not Both)
            ContactPointAddress cpa = new ContactPointAddress(
                ParentId = orgAccount.Id,
                AddressType = 'Postal',
                Street = TEST_STREET_1,
                City = TEST_CITY_MELBOURNE,
                State = TEST_STATE_VIC,
                PostalCode = TEST_POSTCODE_MELBOURNE,
                Country = TEST_COUNTRY
            );
            insert cpa;
            
            Test.startTest();
            // Update ONLY Street field (ActiveToDate is NOT changed)
            cpa.Street = TEST_STREET_2;
            update cpa;
            Test.stopTest();
            
            // Verify flow executed: Original address restored, new address created
            System.assertEquals(TEST_STREET_1, [SELECT Street FROM ContactPointAddress WHERE Id = :cpa.Id].Street, 
                'Original address Street should be restored by Update_Address element');
            
            Integer totalAddresses = [SELECT COUNT() FROM ContactPointAddress WHERE ParentId = :orgAccount.Id];
            System.assert(totalAddresses >= 2, 'Should create new address via Create_New_Contact_Point_address element');
        }
    }
}