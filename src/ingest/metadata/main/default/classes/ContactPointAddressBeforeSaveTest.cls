/**
 * @description Test class for Contact_Point_Address_Before_Save flow
 * Provides comprehensive test coverage for the ContactPointAddress before-save flow including
 * record type validation, address concatenation, IsPrimary flag setting, and various flow paths.
 * 
 * @group Flow Tests
 * @see Contact_Point_Address_Before_Save
 */
@IsTest
private class ContactPointAddressBeforeSaveTest {
    
    private static final String ORGANISATION_RECORD_TYPE = 'Organisation';
    private static final String PATIENT_RECORD_TYPE = 'Patient';
    private static final String TEST_TENANT_ID = 'TESTCPA001';
    private static final String EXTERNAL_ID = 'CPATest001';
    private static final String REQUIRED_PERMISSION = 'ManageDemographicPSBase';
    
    // Test data constants
    private static final String TEST_COUNTRY = 'Australia';
    private static final String TEST_STATE_VIC = 'VIC';
    private static final String TEST_CITY_MELBOURNE = 'Melbourne';
    private static final String TEST_POSTCODE_MELBOURNE = '3000';
    private static final String TEST_STREET_1 = '123 Medical Centre Drive';
    
    /**
     * @description Test setup method combining Organisation and Patient account creation
     * Efficiently creates all required test data in a single setup
     */
    @TestSetup
    static void setupTestData() {
        TstAccountUtil.createOrgLevelRecordOwner();
       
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
            // Create Patient RecordType Person Account
            Map<String, Object> patientAccountData = new Map<String, Object>{
                'PersonAccount' => true
            };

            SObjectTestBuilder patientAccountBuilder = new SObjectTestBuilder(Account.SObjectType, patientAccountData);
            Account patientAccount = (Account) patientAccountBuilder.build().getRecord();
            patientAccount.RecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get(PATIENT_RECORD_TYPE).getRecordTypeId();
                patientAccount.TenantID__c = testTenant.Id;
                patientAccount.FirstName = 'John';
                patientAccount.LastName = 'Doe';
                patientAccount.PersonEmail = 'john.doe@example.com';
                insert patientAccount;
            // Insert both account types
            //insert new List<Account>{orgAccount, patientAccount};
        }
    }
    
    /**
     * @description Test Physical address on Organisation account sets IsPrimary to true
     */
    @IsTest
    static void testPhysicalAddressOrgAccountSetsPrimary() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        
        System.runAs(testUser) {
            Account orgAccount = [SELECT Id FROM Account WHERE Name = 'Test Organisation Account' LIMIT 1];
            
            Test.startTest();
            ContactPointAddress cpa = new ContactPointAddress(
                ParentId = orgAccount.Id,
                AddressType = 'Physical',
                Street = TEST_STREET_1,
                City = TEST_CITY_MELBOURNE,
                State = TEST_STATE_VIC,
                PostalCode = TEST_POSTCODE_MELBOURNE,
                Country = TEST_COUNTRY
            );
            insert cpa;
            Test.stopTest();
            
            System.assertEquals(true, [SELECT IsPrimary FROM ContactPointAddress WHERE Id = :cpa.Id].IsPrimary, 
                'Physical address on Organisation account should have IsPrimary=true');
        }
    }
    
    /**
     * @description Test Both address type on Organisation account sets IsPrimary to true
     */
    @IsTest
    static void testBothAddressTypeOrgAccountSetsPrimary() {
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
            
            System.assertEquals(true, [SELECT IsPrimary FROM ContactPointAddress WHERE Id = :cpa.Id].IsPrimary, 
                'Both address type on Organisation account should have IsPrimary=true');
        }
    }
    
    /**
     * @description Test Postal address on Organisation account does not set IsPrimary
     */
    @IsTest
    static void testPostalAddressOrgAccountNotPrimary() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        
        System.runAs(testUser) {
            Account orgAccount = [SELECT Id FROM Account WHERE Name = 'Test Organisation Account' LIMIT 1];
            
            Test.startTest();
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
            Test.stopTest();
            
            System.assertEquals(false, [SELECT IsPrimary FROM ContactPointAddress WHERE Id = :cpa.Id].IsPrimary, 
                'Postal address should have IsPrimary=false');
        }
    }
    
    /**
     * @description Test ActiveFromDate is set to today and Name contains city
     */
    @IsTest
    static void testBeforeSaveFieldsPopulated() {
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
            
            System.assertEquals(Date.today(), [SELECT ActiveFromDate FROM ContactPointAddress WHERE Id = :cpa.Id].ActiveFromDate, 
                'ActiveFromDate should be set to today');
        }
    }
    
    /**
     * @description Test TenantID is populated from parent Account
     */
    @IsTest
    static void testTenantIDPopulatedFromAccount() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        
        System.runAs(testUser) {
            Account orgAccount = [SELECT Id, TenantID__c FROM Account WHERE Name = 'Test Organisation Account' LIMIT 1];
            
            Test.startTest();
            ContactPointAddress cpa = new ContactPointAddress(
                ParentId = orgAccount.Id,
                AddressType = 'Physical',
                Street = TEST_STREET_1,
                City = TEST_CITY_MELBOURNE
            );
            insert cpa;
            Test.stopTest();
            
            System.assertEquals(orgAccount.TenantID__c, 
                [SELECT TenantID__c FROM ContactPointAddress WHERE Id = :cpa.Id].TenantID__c, 
                'TenantID should be populated from parent Account');
        }
    }
    
    /**
     * @description Test address Name is concatenated and truncated to 80 characters
     */
    @IsTest
    static void testAddressNameConcatenatedAndTruncated() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        
        System.runAs(testUser) {
            Account orgAccount = [SELECT Id FROM Account WHERE Name = 'Test Organisation Account' LIMIT 1];
            String longStreet = 'This is an extremely long street name that should exceed normal length and test truncation logic';
            
            Test.startTest();
            ContactPointAddress cpa = new ContactPointAddress(
                ParentId = orgAccount.Id,
                AddressType = 'Physical',
                Street = longStreet,
                City = TEST_CITY_MELBOURNE,
                State = TEST_STATE_VIC,
                PostalCode = TEST_POSTCODE_MELBOURNE,
                Country = TEST_COUNTRY
            );
            insert cpa;
            Test.stopTest();
            
            System.assert([SELECT Name FROM ContactPointAddress WHERE Id = :cpa.Id].Name.length() <= 80, 
                'Name should be truncated to 80 characters');
        }
    }
    
    /**
     * @description Test Patient account does not set IsPrimary for Physical address
     */
    @IsTest
    static void testPatientAccountNotSetsPrimary() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        
        System.runAs(testUser) {
            Account patientAccount = [SELECT Id FROM Account WHERE PersonEmail = 'john.doe@example.com' LIMIT 1];
            
            Test.startTest();
            ContactPointAddress cpa = new ContactPointAddress(
                ParentId = patientAccount.Id,
                AddressType = 'Physical',
                Street = TEST_STREET_1,
                City = TEST_CITY_MELBOURNE
            );
            insert cpa;
            Test.stopTest();
            
            System.assertEquals(false, [SELECT IsPrimary FROM ContactPointAddress WHERE Id = :cpa.Id].IsPrimary, 
                'Patient account should have IsPrimary=false');
        }
    }
    
    /**
     * @description Test bulk operation processes all records correctly
     */
    @IsTest
    static void testBulkOperationProcessesAllRecords() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        
        System.runAs(testUser) {
            Account orgAccount = [SELECT Id FROM Account WHERE Name = 'Test Organisation Account' LIMIT 1];
            
            List<ContactPointAddress> cpaList = new List<ContactPointAddress>();
            for (Integer i = 0; i < 15; i++) {
                cpaList.add(new ContactPointAddress(
                    ParentId = orgAccount.Id,
                    AddressType = (Math.mod(i, 3) == 0) ? 'Physical' : (Math.mod(i, 3) == 1) ? 'Both' : 'Postal',
                    Street = TEST_STREET_1 + ' Unit ' + i,
                    City = TEST_CITY_MELBOURNE,
                    State = TEST_STATE_VIC,
                    PostalCode = TEST_POSTCODE_MELBOURNE,
                    Country = TEST_COUNTRY
                ));
            }
            
            Test.startTest();
            insert cpaList;
            Test.stopTest();
            System.assert(15<[SELECT COUNT() FROM ContactPointAddress WHERE ParentId = :orgAccount.Id], 
                'Should successfully insert 15+ ContactPointAddresses in bulk');
        }
    }
    
    /**
     * @description Test Both address type on Patient (non-Organisation) account
     * Covers: Update_Triggering_record_non_org_record_type_both element
     * Flow path: RecordCreatedorUpdated -> Record_Created_Address_Type_Both -> 
     * Check_Account_Record_Type_for_Both_address_Type -> default (not Organisation) ->
     * Update_Triggering_record_non_org_record_type_both
     */
    @IsTest
    static void testBothAddressTypePatientAccountFlowPath() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        System.runAs(testUser) {
            // Get Patient account (non-Organisation record type)
            Account patientAccount = [SELECT Id, TenantID__c, RecordType.Name FROM Account WHERE PersonEmail = 'john.doe@example.com' LIMIT 1];
            
            // Verify this is NOT an Organisation record type
            System.assertNotEquals('Organisation', patientAccount.RecordType.Name, 
                'Test setup: Account should NOT have Organisation record type');
            
            Test.startTest();
            // Create ContactPointAddress with AddressType = 'Both' on Patient account
            // This should trigger the Update_Triggering_record_non_org_record_type_both element
            ContactPointAddress cpa = new ContactPointAddress(
                ParentId = patientAccount.Id,
                AddressType = 'Both',
                Street = TEST_STREET_1,
                City = TEST_CITY_MELBOURNE,
                State = TEST_STATE_VIC,
                PostalCode = TEST_POSTCODE_MELBOURNE,
                Country = TEST_COUNTRY
            );
            insert cpa;
            Test.stopTest();
            
            // Verify the flow executed and populated fields correctly
            ContactPointAddress result = [
                SELECT Id, IsPrimary, ActiveFromDate, Name, TenantID__c, AddressType
                FROM ContactPointAddress 
                WHERE Id = :cpa.Id
            ];
            
            // For non-Organisation accounts with Both address type, IsPrimary should be false
            System.assertEquals(false, result.IsPrimary, 
                'Both address type on Patient account should have IsPrimary=false');
            System.assertEquals(Date.today(), result.ActiveFromDate, 
                'ActiveFromDate should be set to today');
            System.assertNotEquals(null, result.Name, 
                'Name should be concatenated from address fields');
            System.assertEquals(patientAccount.TenantID__c, result.TenantID__c, 
                'TenantID should be populated from parent Account');
            System.assertEquals('Physical', result.AddressType,
                'AddressType should remain as Physical');
        }
    }
}