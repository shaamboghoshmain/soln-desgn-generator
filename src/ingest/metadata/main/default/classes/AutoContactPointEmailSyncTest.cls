/**
 * @description Test class for Auto_ContactPointEmailSync flow
 * Provides test coverage for the ContactPointEmail sync flow including
 * email field processing and ContactPointEmail record creation/updates.
 */
@IsTest
private class AutoContactPointEmailSyncTest {

    private static final String FLOW_DEV_NAME = 'Auto_ContactPointEmailSync';
    private static final String FLOW_DEV_NAME_WITH_NAMESPACE = 'th_dev__'.removeEnd('__');
    private static final String ORGANISATION_RECORD_TYPE = 'Organisation';
    private static final Id ORGANISATION_RECORD_TYPE_ID = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get(ORGANISATION_RECORD_TYPE).getRecordTypeId();
    private static final Id PERSON_RECORD_TYPE_ID = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('PersonAccount').getRecordTypeId();
    private static final String EMAIL_FIELD_NAME = 'th_dev__Email__c';

    
    @TestSetup
    static void setupTestData() {
        TstAccountUtil.createOrgLevelRecordOwner();
        // Create test user with tenant ID 'CustomerBusinessPersona',
        User testUserAdmin = TstUtil.createRunAsUser(
            'CustomerBusinessPersona',
            new List<String>{'AdminConsoleOrganisationSetupAccessBase','ManageUsersAndAccessBase','HealthCloudFoundation','Base'},
            new Map<String, Object>{
                'th_dev__TenantID__c' => 'TEST_EMAIL_001',
                'LastName'=>'OwnerTEST_EMAIL_001'
            }
        );
        Group testGroup = TstBase.createRegularPublicGroup('Test Tenant Group');

        GroupMember testUserAdminGM = new GroupMember(
            UserOrGroupId = testUserAdmin.Id,
            GroupId = testGroup.Id
        );
        insert testUserAdminGM;

        System.runAs(testUserAdmin) {
            // Create test Tenant record
            SObjectTestBuilder tenantBuilder = new SObjectTestBuilder(Tenant__c.SObjectType);
            Tenant__c testTenant = (Tenant__c) tenantBuilder.build().getRecord();
            // testTenant.Name = 'Test Email Tenant';
            testTenant.TenantID__c = 'TEST_EMAIL_001';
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

            // Create test Account without email fields to avoid triggering flow during setup
            Account testAccount = createTestAccount('Organisation Account', new Map<String, Object>());
            insert testAccount;

            //Create test accounts following AccountServiceLayerTest pattern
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
        Tenant__c testTenant = [SELECT Id FROM Tenant__c WHERE TenantID__c = 'TEST_EMAIL_001' LIMIT 1];
        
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
     * @description Helper method to execute Auto_ContactPointEmailSync flow with account record
     * @param accountRecord Account record to pass to the flow
     * @return Flow.Interview flow interview instance for assertions
     */
    private static Flow.Interview executeFlow(Account accountRecord) {
       Map<String, Object> inputVariables = new Map<String, Object>{
            'accountRecord' => accountRecord
        };
        Flow.Interview flowInterview = Flow.Interview.createInterview(
            FLOW_DEV_NAME_WITH_NAMESPACE,
            FLOW_DEV_NAME,
            inputVariables
        );
        flowInterview.start();
        return flowInterview;
    }
    
    /**
     * @description Test ContactPointEmail sync with PersonEmail field to verify home email creation
     */
    @IsTest
    static void testContactPointEmailSyncWithPersonEmail() {
        user testUserAdmin = [SELECT Id, FirstName, LastName FROM User WHERE  LastName = 'OwnerTEST_EMAIL_001' LIMIT 1];
        System.runAs(testUserAdmin) {
            Test.startTest();
            
            Account testAccount = [SELECT Id, PersonEmail, Email__c, TenantID__c FROM Account WHERE IsPersonAccount = true WITH SYSTEM_MODE LIMIT 1];
            testAccount.PersonEmail = 'updated.person@test.com';
            executeFlow(testAccount);
            
            Test.stopTest();
            
            List<ContactPointEmail> emailRecords = [
                SELECT Id, EmailAddress, UsageType, IsPrimary
                FROM ContactPointEmail
                WHERE ParentId = :testAccount.Id AND EmailAddress = 'updated.person@test.com'
            ];
            
            System.assertEquals(1, emailRecords.size(), 'Should create one ContactPointEmail record');
            System.assertEquals('updated.person@test.com', emailRecords[0].EmailAddress, 'PersonEmail should match');
            System.assertEquals(true, emailRecords[0].IsPrimary, 'PersonEmail should be primary');
            System.assertEquals('Home', emailRecords[0].UsageType, 'PersonEmail should have Home usage type');
        }
    }

    /**
     * @description Test ContactPointEmail sync with Email__c field to verify work email creation
     */
    @IsTest
    static void testContactPointEmailSyncWithWorkEmail() {
        user testUserAdmin = [SELECT Id, FirstName, LastName FROM User WHERE  LastName = 'OwnerTEST_EMAIL_001' LIMIT 1];
        System.runAs(testUserAdmin) {
            Test.startTest();
            
            Account testAccount = [SELECT Id, PersonEmail, TenantID__c FROM Account WHERE Name = 'Organisation Account' LIMIT 1];
            testAccount.put(EMAIL_FIELD_NAME, 'updated.work@test.com');
            executeFlow(testAccount);
            
            Test.stopTest();
            
            List<ContactPointEmail> emailRecords = [
                SELECT Id, EmailAddress, UsageType, IsPrimary
                FROM ContactPointEmail
                WHERE ParentId = :testAccount.Id AND EmailAddress = 'updated.work@test.com'
            ];
            
            System.assertEquals(1, emailRecords.size(), 'Should create one ContactPointEmail record');
            System.assertEquals('updated.work@test.com', emailRecords[0].EmailAddress, 'WorkEmail should match');
            System.assertEquals(true, emailRecords[0].IsPrimary, 'WorkEmail should be primary');
            System.assertEquals('Work', emailRecords[0].UsageType, 'WorkEmail should have Work usage type');
        }
    }

    /**
     * @description Test ContactPointEmail sync with both PersonEmail and Email__c fields to verify multiple email records
     */
    @IsTest
    static void testContactPointEmailSyncWithBothEmails() {
        user testUserAdmin = [SELECT Id, FirstName, LastName FROM User WHERE  LastName = 'OwnerTEST_EMAIL_001' LIMIT 1];
        System.runAs(testUserAdmin) {
            Test.startTest();
            
            Account testAccount = [SELECT Id, PersonEmail, TenantID__c FROM Account WHERE IsPersonAccount = true WITH SYSTEM_MODE LIMIT 1];
            testAccount.PersonEmail = 'person@test.com';
            testAccount.put(EMAIL_FIELD_NAME, 'work@test.com');
            executeFlow(testAccount);
            
            Test.stopTest();
            
            List<ContactPointEmail> emailRecords = [
                SELECT Id, EmailAddress, UsageType, IsPrimary
                FROM ContactPointEmail
                WHERE ParentId = :testAccount.Id
                AND EmailAddress IN ('person@test.com', 'work@test.com')
                ORDER BY UsageType
            ];
            
            System.assertEquals(2, emailRecords.size(), 'Should create two ContactPointEmail records for this test');
            System.assertEquals('person@test.com', emailRecords[0].EmailAddress, 'PersonEmail should match');
            System.assertEquals('Home', emailRecords[0].UsageType, 'First email should be Home type');
            System.assertEquals(true, emailRecords[0].IsPrimary, 'PersonEmail should be primary');
            System.assertEquals('work@test.com', emailRecords[1].EmailAddress, 'WorkEmail should match');
            System.assertEquals('Work', emailRecords[1].UsageType, 'Second email should be Work type');
            System.assertEquals(true, emailRecords[1].IsPrimary, 'WorkEmail should be primary');
        }
    }

    /**
     * @description Test ContactPointEmail sync with no email fields to verify no records are created
     */
    @IsTest
    static void testContactPointEmailSyncWithNoEmails() {
        user testUserAdmin = [SELECT Id, FirstName, LastName FROM User WHERE  LastName = 'OwnerTEST_EMAIL_001' LIMIT 1];
        System.runAs(testUserAdmin) {
            Test.startTest();
            
            Account testAccount = [SELECT Id, PersonEmail, TenantID__c FROM Account WHERE Name = 'Organisation Account' LIMIT 1];
            testAccount.PersonEmail = null;
            testAccount.put(EMAIL_FIELD_NAME, null);
            executeFlow(testAccount);
            
            Test.stopTest();
            
            List<ContactPointEmail> emailRecords = [
                SELECT Id
                FROM ContactPointEmail
                WHERE ParentId = :testAccount.Id
            ];
            
            System.assertEquals(0, emailRecords.size(), 'No ContactPointEmail records should be created when no email fields are populated');
        }
    }
    
    /**
     * @description Test ContactPointEmail sync with existing email to verify old email is marked inactive and new email is created
     */
    @IsTest
    static void testContactPointEmailSyncUpdateExisting() {
        user testUserAdmin = [SELECT Id, FirstName, LastName FROM User WHERE  LastName = 'OwnerTEST_EMAIL_001' LIMIT 1];
        System.runAs(testUserAdmin) {
            Account testAccount = [SELECT Id, PersonEmail, TenantID__c FROM Account WHERE Name = 'Organisation Account' LIMIT 1];
            
            Map<String, Object> emailData = new Map<String, Object>{
                'ParentId' => testAccount.Id,
                'EmailAddress' => 'old.work@test.com',
                'UsageType' => 'work',
                'IsPrimary' => true,
                'ActiveFromDate' => Date.today().addDays(-30),
                'TenantID__c' => testAccount.TenantID__c
            };
            SObjectTestBuilder emailBuilder = new SObjectTestBuilder(ContactPointEmail.SObjectType, emailData);
            ContactPointEmail existingEmail = (ContactPointEmail) emailBuilder.build().getRecord();
            insert existingEmail;
            
            Test.startTest();
            
            testAccount.put(EMAIL_FIELD_NAME, 'new.work@test.com');
            executeFlow(testAccount);
            
            Test.stopTest();
            
            List<ContactPointEmail> emailRecords = [
                SELECT Id, EmailAddress, IsPrimary, ActiveToDate
                FROM ContactPointEmail
                WHERE ParentId = :testAccount.Id
                ORDER BY CreatedDate
            ];
            
            System.assertEquals(2, emailRecords.size(), 'Should have old and new email records');
            System.assertEquals('old.work@test.com', emailRecords[0].EmailAddress, 'Old email should exist');
            System.assertEquals(false, emailRecords[0].IsPrimary, 'Old email should not be primary');
            System.assertNotEquals(null, emailRecords[0].ActiveToDate, 'Old email should have ActiveToDate set');
            System.assertEquals('new.work@test.com', emailRecords[1].EmailAddress, 'New email should exist');
            System.assertEquals(true, emailRecords[1].IsPrimary, 'New email should be primary');
        }
    }
    
    /**
     * @description Test ContactPointEmail sync with existing PersonEmail to verify old email is marked inactive
     */
    @IsTest
    static void testContactPointEmailSyncUpdateExistingPersonEmail() {
        user testUserAdmin = [SELECT Id, FirstName, LastName FROM User WHERE  LastName = 'OwnerTEST_EMAIL_001' LIMIT 1];
        System.runAs(testUserAdmin) {
            Account testAccount = [SELECT Id, PersonEmail, TenantID__c FROM Account WHERE IsPersonAccount = true WITH SYSTEM_MODE LIMIT 1];
            
            // Create existing PersonEmail ContactPointEmail
            Map<String, Object> emailData = new Map<String, Object>{
                'ParentId' => testAccount.Id,
                'EmailAddress' => 'old.person@test.com',
                'UsageType' => 'home',
                'IsPrimary' => true,
                'ActiveFromDate' => Date.today().addDays(-30),
                'TenantID__c' => testAccount.TenantID__c
            };
            SObjectTestBuilder emailBuilder = new SObjectTestBuilder(ContactPointEmail.SObjectType, emailData);
            ContactPointEmail existingEmail = (ContactPointEmail) emailBuilder.build().getRecord();
            insert existingEmail;
            
            Test.startTest();
            
            testAccount.PersonEmail = 'new.person@test.com';
            // Set Email__c to null explicitly since flow checks this field
            testAccount.put(EMAIL_FIELD_NAME, null);
            executeFlow(testAccount);
            
            Test.stopTest();
            
            List<ContactPointEmail> emailRecords = [
                SELECT Id, EmailAddress, IsPrimary, ActiveToDate
                FROM ContactPointEmail
                WHERE ParentId = :testAccount.Id
                AND EmailAddress IN ('old.person@test.com', 'new.person@test.com')
                ORDER BY CreatedDate
            ];
            
            System.assertEquals(2, emailRecords.size(), 'Should have old and new email records');
            System.assertEquals('old.person@test.com', emailRecords[0].EmailAddress, 'Old email should exist');
            System.assertEquals(false, emailRecords[0].IsPrimary, 'Old email should not be primary');
            System.assertNotEquals(null, emailRecords[0].ActiveToDate, 'Old email should have ActiveToDate set');
            System.assertEquals('new.person@test.com', emailRecords[1].EmailAddress, 'New email should exist');
            System.assertEquals(true, emailRecords[1].IsPrimary, 'New email should be primary');
        }
    }
    
    /**
     * @description Test error handling paths to verify flow error variable is populated on errors
     */
    @IsTest
    static void testErrorHandlingPaths() {
        User testUser = [SELECT Id FROM User WHERE LastName = 'OwnerTEST_EMAIL_001' LIMIT 1];
        System.runAs(testUser) {
            Account testAccount = [SELECT Id, TenantID__c FROM Account WHERE Name = 'Organisation Account' LIMIT 1];
            
            Test.startTest();
            
            Account invalidAccount = new Account(
                Id = FflibIdGenerator.generate(Account.SObjectType),
                PersonEmail = 'invalid.person@test.com',   
                TenantID__c = testAccount.TenantID__c
            );
            invalidAccount.put(EMAIL_FIELD_NAME, 'invalid.email@test.com');
            
            Flow.Interview errorFlow = executeFlow(invalidAccount);

            Test.stopTest();
        
            String flowError = (String) errorFlow.getVariableValue('outFlowError');
            System.assert(String.isNotBlank(flowError), 'Flow error should be captured in outFlowError variable. Error: ' + flowError);
        }
    }
}