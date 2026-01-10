/**
 * @description Test class for Auto_ContactPointPhoneSync flow
 * Provides test coverage for the ContactPointPhone sync flow including
 * phone field processing and ContactPointPhone record creation/updates.
 */
@IsTest
private class AutoContactPointPhoneSyncTest {

    private static final String FLOW_DEV_NAME = 'Auto_ContactPointPhoneSync';
    private static final String FLOW_DEV_NAME_WITH_NAMESPACE = 'th_dev__'.removeEnd('__');
    private static final String ORGANISATION_RECORD_TYPE = 'Organisation';
    private static final Id ORGANISATION_RECORD_TYPE_ID = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get(ORGANISATION_RECORD_TYPE).getRecordTypeId();

    /**
     * @description Helper method to execute Auto_ContactPointPhoneSync flow with account record
     * @param accountRecord Account record to pass to the flow
     * @return Flow.Interview flow interview instance for assertions
     */
    private static Flow.Interview executeFlow(Account accountRecord) {
        // Only set process flags to true if the corresponding field has a value
        Boolean hasPersonMobilePhone = String.isNotBlank(accountRecord.PersonMobilePhone);
        Boolean hasPersonHomePhone = String.isNotBlank(accountRecord.PersonHomePhone);
        Boolean hasPersonOtherPhone = String.isNotBlank(accountRecord.PersonOtherPhone);
        Boolean hasPhone = String.isNotBlank(accountRecord.Phone);
        Boolean hasFax = String.isNotBlank(accountRecord.Fax);
        
        Map<String, Object> inputVariables = new Map<String, Object>{
            'accountRecord' => accountRecord,
            'processPersonMobilePhone' => hasPersonMobilePhone,
            'processPersonHomePhone' => hasPersonHomePhone,
            'processPersonOtherPhone' => hasPersonOtherPhone,
            'processPhone' => hasPhone,
            'processFax' => hasFax
        };
        Flow.Interview flowInterview = Flow.Interview.createInterview(
            FLOW_DEV_NAME_WITH_NAMESPACE,
            FLOW_DEV_NAME,
            inputVariables
        );
        flowInterview.start();
        return flowInterview;
    }
     @TestSetup
    static void setupTestData() {
        TstAccountUtil.createOrgLevelRecordOwner();
        User testUserAdmin = TstUtil.createRunAsUser(
            'CustomerBusinessPersona',
            new List<String>{'AdminConsoleOrganisationSetupAccessBase','ManageUsersAndAccessBase','HealthCloudFoundation','Base'},
            new Map<String, Object>{
                'th_dev__TenantID__c' => 'TEST_PHONE_001',
                'LastName'=>'OwnerTEST_PHONE_001'
            }
        );
            
        Group testGroup = TstBase.createRegularPublicGroup('Test Tenant Group');

        GroupMember testUserAdminGM = new GroupMember(
            UserOrGroupId = testUserAdmin.Id,
            GroupId = testGroup.Id
        );
        insert testUserAdminGM;

        System.runAs(testUserAdmin) {
            SObjectTestBuilder tenantBuilder = new SObjectTestBuilder(Tenant__c.SObjectType);
            Tenant__c testTenant = (Tenant__c) tenantBuilder.build().getRecord();
            testTenant.TenantID__c = 'TEST_PHONE_001';
            testTenant.MarketSegment__c = 'Primary Care';
            insert testTenant;

            Map<String, Object> featureData = new Map<String, Object>{
                'FeatureAPIName__c' => 'DefaultTenantLevel',
                'TenantID__c' => testTenant.Id,
                'PublicGroupID__c' => testGroup.Id
            };
            SObjectTestBuilder featureBuilder = new SObjectTestBuilder(Feature__c.SObjectType, featureData);
            Feature__c testFeature = (Feature__c) featureBuilder.build().getRecord();
            testFeature.IsPublicGroupFeature__c = true;
            testFeature.IsTemplate__c = false;
            insert testFeature;

            Account testAccount = createTestAccount('Organisation Account', new Map<String, Object> {
                'Email__c' => 'work@test.com',
                'Phone' => '0398765000',
                'Fax' => '0398765001'
            });
            insert testAccount;

            List<Account> testAccounts = TstAccountUtil.createTestAccounts(1);
            database.insert(testAccounts, true, AccessLevel.SYSTEM_MODE);
        }
    }
   

    /**
     * @description Helper method to create test Account using framework factory
     * @param name Account name
     * @param fieldValues Additional field values to set
     * @return Account test account record
     */
    private static Account createTestAccount(String name, Map<String, Object> fieldValues) {
        Tenant__c testTenant = [SELECT Id FROM Tenant__c WHERE TenantID__c = 'TEST_PHONE_001' LIMIT 1];
        
        Map<String, Object> accountData = new Map<String, Object>{
            'Name' => name,
            'RecordTypeId' => ORGANISATION_RECORD_TYPE_ID,
            'TenantID__c' => testTenant.Id
        };
        
        if (fieldValues != null) {
            accountData.putAll(fieldValues);
        }
        
        SObjectTestBuilder accountBuilder = new SObjectTestBuilder(Account.SObjectType, accountData);
        return (Account) accountBuilder.build().getRecord();
    }

    /**
     * @description Test ContactPointPhone sync with PersonMobilePhone field to verify mobile phone creation
     */
    @IsTest
    static void testContactPointPhoneSyncWithMobilePhone() {
        User testUserAdmin = [SELECT Id FROM User WHERE LastName = 'OwnerTEST_PHONE_001' LIMIT 1];
        System.runAs(testUserAdmin) {
            Account testAccount = [
                SELECT Id, PersonMobilePhone, PersonHomePhone, PersonOtherPhone, Phone, Fax, TenantID__c 
                FROM Account 
                WHERE IsPersonAccount = true 
                WITH SYSTEM_MODE 
                LIMIT 1
            ];
            
            Test.startTest();
            
            // Clear any existing phone value and set the test value
            testAccount.PersonMobilePhone = '0498765432';
            testAccount.PersonHomePhone = null;
            testAccount.PersonOtherPhone = null;
            testAccount.Phone = null;
            testAccount.Fax = null;
            executeFlow(testAccount);
            
            Test.stopTest();
            
            List<ContactPointPhone> phoneRecords = [
                SELECT Id, TelephoneNumber, UsageType, IsPrimary, IsSmsCapable, IsPersonalPhone
                FROM ContactPointPhone
                WHERE ParentId = :testAccount.Id AND TelephoneNumber = '0498765432'
            ];
            
            System.assert(!phoneRecords.isEmpty(), 'ContactPointPhone records should be created');
            
            ContactPointPhone mobilePhone = phoneRecords[0];
            
            System.assertEquals('Mobile', mobilePhone.UsageType, 'Should be Mobile usage type');
            System.assertEquals('0498765432', mobilePhone.TelephoneNumber, 'Mobile phone number should match');
            System.assertEquals(true, mobilePhone.IsPrimary, 'Mobile phone should be primary');
            System.assertEquals(true, mobilePhone.IsSmsCapable, 'Mobile phone should be SMS capable');
            System.assertEquals(true, mobilePhone.IsPersonalPhone, 'Mobile phone should be personal');
        }
    }

    /**
     * @description Test ContactPointPhone sync with Phone field to verify work phone creation
     */
    @IsTest
    static void testContactPointPhoneSyncWithWorkPhone() {
        User testUserAdmin = [SELECT Id FROM User WHERE LastName = 'OwnerTEST_PHONE_001' LIMIT 1];
        System.runAs(testUserAdmin) {
            Test.startTest();
            
            Account testAccount = [
                SELECT Id, Phone, Fax, PersonMobilePhone, PersonHomePhone, PersonOtherPhone, TenantID__c 
                FROM Account 
                WHERE Name = 'Organisation Account' 
                LIMIT 1
            ];
            testAccount.Phone = '0398765002';
            executeFlow(testAccount);
            
            Test.stopTest();
            
            List<ContactPointPhone> phoneRecords = [
                SELECT Id, TelephoneNumber, UsageType, IsPrimary, IsBusinessPhone
                FROM ContactPointPhone
                WHERE ParentId = :testAccount.Id
            ];
            
            System.assert(!phoneRecords.isEmpty(), 'ContactPointPhone records should be created');
            
            ContactPointPhone workPhone = null;
            for (ContactPointPhone phone : phoneRecords) {
                if (phone.UsageType == 'Work') {
                    workPhone = phone;
                    break;
                }
            }
            
            System.assertNotEquals(null, workPhone, 'WorkPhone ContactPointPhone should be created');
            System.assertEquals('0398765002', workPhone.TelephoneNumber, 'Work phone number should match');
            System.assertEquals(true, workPhone.IsPrimary, 'Work phone should be primary');
            System.assertEquals(true, workPhone.IsBusinessPhone, 'Work phone should be business phone');
        }
    }

    /**
     * @description Test ContactPointPhone sync with Fax field to verify fax phone creation
     */
    @IsTest
    static void testContactPointPhoneSyncWithFax() {
        User testUserAdmin = [SELECT Id FROM User WHERE LastName = 'OwnerTEST_PHONE_001' LIMIT 1];
        System.runAs(testUserAdmin) {
            Test.startTest();
            
            Account testAccount = [
                SELECT Id, Fax, Phone, PersonMobilePhone, PersonHomePhone, PersonOtherPhone, TenantID__c 
                FROM Account 
                WHERE Name = 'Organisation Account' 
                LIMIT 1
            ];
            testAccount.Fax = '0398765003';
            executeFlow(testAccount);
            
            Test.stopTest();
            
            List<ContactPointPhone> phoneRecords = [
                SELECT Id, TelephoneNumber, UsageType, IsPrimary, IsFaxCapable, IsBusinessPhone
                FROM ContactPointPhone
                WHERE ParentId = :testAccount.Id
            ];
            
            System.assert(!phoneRecords.isEmpty(), 'ContactPointPhone records should be created');
            
            ContactPointPhone faxPhone = null;
            for (ContactPointPhone phone : phoneRecords) {
                if (phone.UsageType == 'Work' && phone.IsFaxCapable == true) {
                    faxPhone = phone;
                    break;
                }
            }
            
            System.assertNotEquals(null, faxPhone, 'Fax ContactPointPhone should be created');
            System.assertEquals('0398765003', faxPhone.TelephoneNumber, 'Fax number should match');
            System.assertEquals(true, faxPhone.IsPrimary, 'Fax should be primary');
            System.assertEquals(true, faxPhone.IsFaxCapable, 'Fax should be fax capable');
            System.assertEquals(true, faxPhone.IsBusinessPhone, 'Fax should be business phone');
        }
    }

    /**
     * @description Test ContactPointPhone sync with no phone fields to verify no records are created
     */
    @IsTest
    static void testContactPointPhoneSyncWithNoPhones() {
        User testUserAdmin = [SELECT Id FROM User WHERE LastName = 'OwnerTEST_PHONE_001' LIMIT 1];
        System.runAs(testUserAdmin) {
            Test.startTest();
            
            Account testAccount = createTestAccount('Test No Phones Account', new Map<String, Object> {});
            insert testAccount;
            
            Test.stopTest();
            
            List<ContactPointPhone> phoneRecords = [
                SELECT Id FROM ContactPointPhone WHERE ParentId = :testAccount.Id
            ];
            
            System.assertEquals(0, phoneRecords.size(), 'No ContactPointPhone records should be created');
        }
    }

    /**
     * @description Test ContactPointPhone sync with PersonHomePhone field to verify home phone creation
     */
    @IsTest
    static void testContactPointPhoneSyncWithPersonHomePhone() {
        User testUserAdmin = [SELECT Id FROM User WHERE LastName = 'OwnerTEST_PHONE_001' LIMIT 1];
        System.runAs(testUserAdmin) {
            Test.startTest();
            
            Account testAccount = [
                SELECT Id, PersonHomePhone, PersonMobilePhone, PersonOtherPhone, Phone, Fax, TenantID__c 
                FROM Account 
                WHERE IsPersonAccount = true 
                WITH SYSTEM_MODE 
                LIMIT 1
            ];
            testAccount.PersonHomePhone = '0498765432';
            executeFlow(testAccount);
            
            Test.stopTest();
            
            List<ContactPointPhone> phoneRecords = [
                SELECT Id, TelephoneNumber, UsageType, IsPrimary, IsSmsCapable, IsPersonalPhone
                FROM ContactPointPhone
                WHERE ParentId = :testAccount.Id
            ];
            
            System.assert(!phoneRecords.isEmpty(), 'ContactPointPhone records should be created');
            
            ContactPointPhone homePhone = null;
            for (ContactPointPhone phone : phoneRecords) {
                if (phone.UsageType == 'Home') {
                    homePhone = phone;
                    break;
                }
            }
            
            System.assertNotEquals(null, homePhone, 'HomePhone ContactPointPhone should be created');
            System.assertEquals('0498765432', homePhone.TelephoneNumber, 'Home phone number should match');
            System.assertEquals(true, homePhone.IsPrimary, 'Home phone should be primary');
            System.assertEquals(false, homePhone.IsSmsCapable, 'Home phone should not be SMS capable');
            System.assertEquals(true, homePhone.IsPersonalPhone, 'Home phone should be personal');
        }
    }

    /**
     * @description Test ContactPointPhone sync with PersonOtherPhone field to verify other phone creation
     */
    @IsTest
    static void testContactPointPhoneSyncWithPersonOtherPhone() {
        User testUserAdmin = [SELECT Id FROM User WHERE LastName = 'OwnerTEST_PHONE_001' LIMIT 1];
        System.runAs(testUserAdmin) {
            Test.startTest();
            
            Account testAccount = [
                SELECT Id, PersonOtherPhone, PersonMobilePhone, PersonHomePhone, Phone, Fax, TenantID__c 
                FROM Account 
                WHERE IsPersonAccount = true 
                WITH SYSTEM_MODE 
                LIMIT 1
            ];
            testAccount.PersonOtherPhone = '0498765432';
            executeFlow(testAccount);
            
            Test.stopTest();
            
            List<ContactPointPhone> phoneRecords = [
                SELECT Id, TelephoneNumber, UsageType, IsPrimary, IsSmsCapable, IsPersonalPhone
                FROM ContactPointPhone
                WHERE ParentId = :testAccount.Id
            ];
            
            System.assert(!phoneRecords.isEmpty(), 'ContactPointPhone records should be created');
            
            ContactPointPhone otherPhone = null;
            for (ContactPointPhone phone : phoneRecords) {
                if (phone.UsageType == 'Temporary') {
                    otherPhone = phone;
                    break;
                }
            }
            
            System.assertNotEquals(null, otherPhone, 'OtherPhone ContactPointPhone should be created');
            System.assertEquals('0498765432', otherPhone.TelephoneNumber, 'Other phone number should match');
            System.assertEquals(true, otherPhone.IsPrimary, 'Other phone should be primary');
            System.assertEquals(false, otherPhone.IsSmsCapable, 'Other phone should not be SMS capable');
            System.assertEquals(true, otherPhone.IsPersonalPhone, 'Other phone should be personal');
        }
    }

    /**
     * @description Test ContactPointPhone sync with existing phone to verify old phone is marked inactive and new phone is created
     */
    @IsTest
    static void testContactPointPhoneSyncWithExistingPhoneUpdate() {
        User testUserAdmin = [SELECT Id FROM User WHERE LastName = 'OwnerTEST_PHONE_001' LIMIT 1];
        System.runAs(testUserAdmin) {
            Account testAccount = [
                SELECT Id, PersonMobilePhone, PersonHomePhone, PersonOtherPhone, Phone, Fax, TenantID__c 
                FROM Account 
                WHERE IsPersonAccount = true 
                WITH SYSTEM_MODE 
                LIMIT 1
            ];
            
            // Clear all phone fields first
            testAccount.PersonMobilePhone = null;
            testAccount.PersonHomePhone = null;
            testAccount.PersonOtherPhone = null;
            testAccount.Phone = null;
            testAccount.Fax = null;
            
            Test.startTest();
            
            // First create a mobile phone
            testAccount.PersonMobilePhone = '0498765432';
            executeFlow(testAccount);
            
            List<ContactPointPhone> initialPhones = [
                SELECT Id, IsPrimary, ActiveToDate, TelephoneNumber
                FROM ContactPointPhone
                WHERE ParentId = :testAccount.Id AND UsageType = 'Mobile' AND TelephoneNumber = '0498765432'
            ];
            System.assertEquals(1, initialPhones.size(), 'Initial ContactPointPhone should be created');
            System.assertEquals(true, initialPhones[0].IsPrimary, 'Initial phone should be primary');
            System.assertEquals(null, initialPhones[0].ActiveToDate, 'Initial phone should not have ActiveToDate');
            
            // Re-query account to get all fields for second flow call
            testAccount = [
                SELECT Id, PersonMobilePhone, PersonHomePhone, PersonOtherPhone, Phone, Fax, TenantID__c 
                FROM Account 
                WHERE Id = :testAccount.Id
            ];
            testAccount.PersonMobilePhone = '0498765999';
            executeFlow(testAccount);
            
            Test.stopTest();
            
            List<ContactPointPhone> oldPhones = [
                SELECT Id, IsPrimary, ActiveToDate
                FROM ContactPointPhone
                WHERE Id = :initialPhones[0].Id
            ];
            System.assertEquals(1, oldPhones.size(), 'Should have one old phone record');
            System.assertEquals(false, oldPhones[0].IsPrimary, 'Old phone should not be primary');
            System.assertNotEquals(null, oldPhones[0].ActiveToDate, 'Old phone should have ActiveToDate set');
            
            List<ContactPointPhone> newPhones = [
                SELECT Id, TelephoneNumber, IsPrimary, ActiveToDate
                FROM ContactPointPhone
                WHERE ParentId = :testAccount.Id AND TelephoneNumber = '0498765999'
            ];
            System.assertEquals(1, newPhones.size(), 'Should have one new phone record');
            System.assertEquals(true, newPhones[0].IsPrimary, 'New phone should be primary');
            System.assertEquals(null, newPhones[0].ActiveToDate, 'New phone should not have ActiveToDate');
        }
    }

    /**
     * @description Test ContactPointPhone sync with multiple phone updates to verify multiple phones are handled correctly
     */
    @IsTest
    static void testContactPointPhoneSyncMultiplePhoneUpdates() {
        User testUserAdmin = [SELECT Id FROM User WHERE LastName = 'OwnerTEST_PHONE_001' LIMIT 1];
        System.runAs(testUserAdmin) {
            Account testAccount = [
                SELECT Id, Phone, Fax, PersonMobilePhone, PersonHomePhone, PersonOtherPhone, TenantID__c 
                FROM Account 
                WHERE Name = 'Organisation Account' 
                LIMIT 1
            ];
            
            Test.startTest();
            
            testAccount.Phone = '0398765100';
            executeFlow(testAccount);
            
            List<ContactPointPhone> initialPhones = [
                SELECT Id, IsPrimary, ActiveToDate, TelephoneNumber
                FROM ContactPointPhone
                WHERE ParentId = :testAccount.Id AND UsageType = 'Work' AND IsFaxCapable = false
            ];
            System.assertEquals(1, initialPhones.size(), 'Should have one initial phone record');
            
            // Re-query account to get all fields for second flow call
            testAccount = [
                SELECT Id, Phone, Fax, PersonMobilePhone, PersonHomePhone, PersonOtherPhone, TenantID__c 
                FROM Account 
                WHERE Id = :testAccount.Id
            ];
            testAccount.Phone = '0398765200';
            testAccount.Fax = '0398765300';
            executeFlow(testAccount);
            
            Test.stopTest();
            
            List<ContactPointPhone> oldPhones = [
                SELECT Id, IsPrimary, ActiveToDate
                FROM ContactPointPhone
                WHERE Id = :initialPhones[0].Id
            ];
            System.assertEquals(false, oldPhones[0].IsPrimary, 'Old phone should not be primary');
            System.assertNotEquals(null, oldPhones[0].ActiveToDate, 'Old phone should have ActiveToDate set');
            
            List<ContactPointPhone> workPhones = [
                SELECT Id, IsPrimary
                FROM ContactPointPhone
                WHERE ParentId = :testAccount.Id AND TelephoneNumber = '0398765200'
            ];
            System.assertEquals(1, workPhones.size(), 'Should have one work phone record');
            System.assertEquals(true, workPhones[0].IsPrimary, 'Work phone should be primary');
            
            List<ContactPointPhone> faxPhones = [
                SELECT Id, IsFaxCapable
                FROM ContactPointPhone
                WHERE ParentId = :testAccount.Id AND TelephoneNumber = '0398765300'
            ];
            System.assertEquals(1, faxPhones.size(), 'Should have one fax phone record');
            System.assertEquals(true, faxPhones[0].IsFaxCapable, 'Fax phone should be fax capable');
        }
    }

    /**
     * @description Test ContactPointPhone sync with existing phone record via direct flow execution to cover loop and update assignments
     */
    @IsTest
    static void testContactPointPhoneSyncUpdateExistingViaFlow() {
        User testUserAdmin = [SELECT Id FROM User WHERE LastName = 'OwnerTEST_PHONE_001' LIMIT 1];
        System.runAs(testUserAdmin) {
            Account testAccount = [
                SELECT Id, Phone, Fax, PersonMobilePhone, PersonHomePhone, PersonOtherPhone, TenantID__c 
                FROM Account 
                WHERE Name = 'Organisation Account' 
                LIMIT 1
            ];
            
            // Create existing ContactPointPhone record for Phone field
            Map<String, Object> phoneData = new Map<String, Object>{
                'ParentId' => testAccount.Id,
                'TelephoneNumber' => '0398765000',
                'UsageType' => 'Work',
                'SystemType__c' => 'phone',
                'IsPrimary' => true,
                'ActiveFromDate' => Date.today().addDays(-30),
                'TenantID__c' => testAccount.TenantID__c,
                'IsBusinessPhone' => true
            };
            SObjectTestBuilder phoneBuilder = new SObjectTestBuilder(ContactPointPhone.SObjectType, phoneData);
            ContactPointPhone existingPhone = (ContactPointPhone) phoneBuilder.build().getRecord();
            insert existingPhone;
            
            Test.startTest();
            
            // Update account with new phone number and call flow directly
            testAccount.Phone = '0398765999';
            executeFlow(testAccount);
            
            Test.stopTest();
            
            // Verify old phone is marked inactive
            List<ContactPointPhone> oldPhones = [
                SELECT Id, IsPrimary, ActiveToDate
                FROM ContactPointPhone
                WHERE Id = :existingPhone.Id
            ];
            System.assertEquals(1, oldPhones.size(), 'Should have old phone record');
            System.assertEquals(false, oldPhones[0].IsPrimary, 'Old phone should not be primary');
            System.assertNotEquals(null, oldPhones[0].ActiveToDate, 'Old phone should have ActiveToDate set');
            
            // Verify new phone is created
            List<ContactPointPhone> newPhones = [
                SELECT Id, TelephoneNumber, IsPrimary, ActiveToDate
                FROM ContactPointPhone
                WHERE ParentId = :testAccount.Id AND TelephoneNumber = '0398765999'
            ];
            System.assertEquals(1, newPhones.size(), 'Should have new phone record');
            System.assertEquals(true, newPhones[0].IsPrimary, 'New phone should be primary');
            System.assertEquals(null, newPhones[0].ActiveToDate, 'New phone should not have ActiveToDate');
        }
    }

    /**
     * @description Test error handling paths to verify flow error variable is populated on errors
     */
    @IsTest
    static void testErrorHandlingPaths() {
        User testUser = [SELECT Id FROM User WHERE LastName = 'OwnerTEST_PHONE_001' LIMIT 1];
        System.runAs(testUser) {
            Account testAccount = [SELECT Id, Phone, TenantID__c FROM Account WHERE Name = 'Organisation Account' LIMIT 1];
            
            Test.startTest();
            
            Account invalidAccount = new Account(
                Id = FflibIdGenerator.generate(Account.SObjectType),
                Phone = '0398765000',
                PersonMobilePhone = '0498765000',
                Fax = '0398765001',
                PersonHomePhone = '0498765002',
                PersonOtherPhone = '0498765003',
                TenantID__c = testAccount.TenantID__c
            );
            
            Flow.Interview errorFlow = executeFlow(invalidAccount);
            
            Test.stopTest();
            
            String flowError = (String) errorFlow.getVariableValue('outFlowError');
            System.assert(String.isNotBlank(flowError), 'Flow error should be captured in outFlowError variable. Error: ' + flowError);
        }
    }
}