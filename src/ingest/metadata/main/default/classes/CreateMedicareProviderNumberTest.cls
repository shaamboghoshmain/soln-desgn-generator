/**
 * @description Test class for CreateMedicareProviderNumber following Salesforce Test Data Factory Framework
 * Tests invocable method for Medicare Provider Number creation with comprehensive coverage
 * 
 * @author Salesforce Development Team
 * @date 2025-01-14
 * 
 * @group Test Classes
 * @see CreateMedicareProviderNumber
 * @see TstUtil
 * @see TstAccountUtil
 */
@isTest
private class CreateMedicareProviderNumberTest {
    
    // Test Constants
    private static final String TEST_TENANT_ID = 'TEST-MPN-001';
    private static final String TEST_TENANT_ID_2 = 'TEST-MPN-002';
    private static final String TEST_IDENTIFIER_VALUE = '486674YB';
    private static final String IDENTIFIER_CONFIG_NAME = 'Medicare Provider Number';
    
    /**
     * @description Test data setup using framework patterns
     */
    @TestSetup
    static void setupTestData() {

        // Create org level owner for tenant-based records
        TstAccountUtil.createOrgLevelRecordOwner();

        User orgAdminTenantUser = TstAccountUtil.createUserWithTenantGroupOwner(TEST_TENANT_ID);

        // Get Feature Record 
        Feature__c testFeature = [SELECT Id, PublicGroupID__c, TenantID__c, TenantID__r.TenantID__c
            FROM Feature__c WHERE FeatureAPIName__c = 'DefaultTenantLevel' AND TenantID__r.TenantID__c = :TEST_TENANT_ID
            WITH SYSTEM_MODE LIMIT 1];

        // Share Tenant Record with public group
        TstAccountUtil.shareTenantWithGroup(testFeature.TenantID__c, testFeature.PublicGroupID__c);

        System.runAs(orgAdminTenantUser) {
           
            // Create Person Account using framework factory
            Map<String, Object> personAccountData = new Map<String, Object>{
                'PersonAccount' => true,
                'FirstName' => 'TestPersonAccount',
                'LastName' => 'Practitioner',
                'PersonEmail' => 'mpntest@example.com',
                'RecordTypeId' => Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('PersonAccount').getRecordTypeId()
            };
            SObjectTestBuilder personAccountBuilder = new SObjectTestBuilder(Account.SObjectType, personAccountData);
            Account testAccount = (Account) personAccountBuilder.build().getRecord();
            insert testAccount;

            // Create Code Set Record using framework factory
            Map<String, Object> codeSetData = new Map<String, Object>{
                'Name' => 'Medicare Provider Number',
                'Code' => 'UPIN',
                'IsActive' => true
            };
            SObjectTestBuilder codeSetBuilder = new SObjectTestBuilder(CodeSet.SObjectType, codeSetData);
            CodeSet testCodeSet = (CodeSet) codeSetBuilder.build().getRecord();
            testCodeSet.SourceSystem = 'http://terminology.hl7.org.au/CodeSystem/v2-0203';
            insert testCodeSet;

            // Create Code Set Bundle Record using framework 
            Map<String, Object> codeSetBundleData = new Map<String, Object>{
                'Name' => 'Medicare Provider Number',
                'ExternalID__c' => 'CSB-http://terminology.hl7.org.au/CodeSystem/v2-0203-UPIN'
            };
            SObjectTestBuilder codeSetBundleBuilder = new SObjectTestBuilder(CodeSetBundle.SObjectType, codeSetBundleData);
            CodeSetBundle testCodeSetBundle = (CodeSetBundle) codeSetBundleBuilder.build().getRecord();
            testCodeSetBundle.CodeSet1Id = testCodeSet.Id;
            insert testCodeSetBundle;

            // Create Identifier Configuration Record using framework 
            Map<String, Object> identifierConfigurationData = new Map<String, Object>{
                'Name' => 'Medicare Provider Number',
                'Active__c' => true,
                'IdentifierConfigType__c' => 'Mapping'
            };
            SObjectTestBuilder identifierConfigurationBuilder = new SObjectTestBuilder(IdentifierConfiguration__c.SObjectType, identifierConfigurationData);
            IdentifierConfiguration__c testIdentifierConfiguration = (IdentifierConfiguration__c) identifierConfigurationBuilder.build().getRecord();
            testIdentifierConfiguration.IdTypeCode__c = testCodeSetBundle.Id;
            insert testIdentifierConfiguration;

            // Create Healthcare Provider Record for Person Account 
            Map<String, Object> healthcareProviderData = new Map<String, Object>{
                'AccountId' => testAccount.Id,
                'Name' => 'Test Person Account Healthcare Provider',
                'Status' => 'Active',
                'EffectiveFrom' => Date.today()
            };
            SObjectTestBuilder healthcareProviderBuilder = new SObjectTestBuilder(HealthcareProvider.SObjectType, healthcareProviderData);
            HealthcareProvider testProvider = (HealthcareProvider) healthcareProviderBuilder.build().getRecord();
            insert testProvider;

            // Create Org Account for Tenant Record 
            Map<String, Object> orgAccountData = new Map<String, Object>{
                'Name' => 'Tenant Org Account',
                'RecordTypeId' => Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Organisation').getRecordTypeId()
            };
            SObjectTestBuilder orgAccountBuilder = new SObjectTestBuilder(Account.SObjectType, orgAccountData);
            Account orgAccount = (Account) orgAccountBuilder.build().getRecord();
            insert orgAccount;

            // Create Healthcare Facility for Org Account 
            Map<String, Object> facilityData = new Map<String, Object>{
                'AccountId' => orgAccount.Id,
                'Name' => 'Test Facility'
            };
            SObjectTestBuilder facilityBuilder = new SObjectTestBuilder(HealthcareFacility.SObjectType, facilityData);
            facilityBuilder.build();
            List<HealthcareFacility> testFacilities = (List<HealthcareFacility>) facilityBuilder.buildList('Name', 5);
            insert testFacilities;

            // Create Healthcare Practitioner Facility for Person Account 
            Map<String, Object> hpfData = new Map<String, Object>{
                'AccountId' => testAccount.Id,
                'HealthcareFacilityId' => testFacilities[0].Id,
                'HealthcareProviderId' => testProvider.Id,
                'IsActive' => true
            };
            SObjectTestBuilder hpfBuilder = new SObjectTestBuilder(HealthcarePractitionerFacility.SObjectType, hpfData);
            HealthcarePractitionerFacility testHPF = (HealthcarePractitionerFacility) hpfBuilder.build().getRecord();
            insert testHPF;

            // Create Identifier Record for Medicare Provider Number 
            Map<String, Object> identifierData = new Map<String, Object>{
                'ParentRecordId' => testHPF.Id,
                'IdValue' => TEST_IDENTIFIER_VALUE,
                'Status__c' => 'Active',
                'IdTypeId' => testCodeSetBundle.Id,
                'RecordTypeId' => Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName().get('General').getRecordTypeId()
            };
            SObjectTestBuilder identifierBuilder = new SObjectTestBuilder(Identifier.SObjectType, identifierData);
            Identifier testIdentifier = (Identifier) identifierBuilder.build().getRecord();
            insert testIdentifier;

        }
        
    }

    /**
     * @description Test with empty request list
     */
    @isTest
    static void testEmptyRequestReturnsError() {
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            Test.startTest();
            List<CreateMedicareProviderNumber.Response> responses = 
                CreateMedicareProviderNumber.createMedicareProviderNumber(new List<CreateMedicareProviderNumber.Request>());
            Test.stopTest();
            
            // Verify error response
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.isFalse(responses[0].success, 'Operation should fail');
        }
    }

    /**
     * @description Test missing custom permission scenario
     */
    @isTest
    static void testMissingPermissionReturnsError() {

        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        // Remove Organisation Administrator PSG From User 
        PermissionSet manageUsersAndAccessBasePS = [SELECT Id FROM PermissionSet WHERE Name = 'ManageUsersAndAccessBase' LIMIT 1];

        PermissionSetAssignment psa = [SELECT Id FROM PermissionSetAssignment WHERE PermissionSetId = :manageUsersAndAccessBasePS.Id AND AssigneeId = :testUser.Id LIMIT 1];
        delete psa;

        System.runAs(testUser) {

            // Get Person Account for User 
            Account testAccount = [SELECT Id, FirstName, LastName FROM Account LIMIT 1];
            Assert.isNotNull(testAccount, 'Test Person Account should be created');

            // Get Healthcare Facility Record 
            HealthcareFacility testFacility = [SELECT Id FROM HealthcareFacility LIMIT 1];
            Assert.isNotNull(testFacility, 'Test Healthcare Facility should be created');

            // Create Request 
            CreateMedicareProviderNumber.Request req = new CreateMedicareProviderNumber.Request();
            req.identifierValue = TEST_IDENTIFIER_VALUE;
            req.relatedPracticeId = testFacility.Id;
            req.accountId = testAccount.Id;

            Test.startTest();
            List<CreateMedicareProviderNumber.Response> responses = 
                CreateMedicareProviderNumber.createMedicareProviderNumber(new List<CreateMedicareProviderNumber.Request>{ req });
            Test.stopTest();
            
            // Verify error response
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.isFalse(responses[0].success, 'Operation should fail');
            Assert.areEqual(System.Label.CreateMedicareProviderNumber, responses[0].errorMessage, 'Error message should be correct');
        }
    }

    /**
     * @description Test with blank identifier value
     */
    @isTest
    static void testBlankIdentifierValueReturnsError() {

        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {

            // Get Person Account for User 
            Account testAccount = [SELECT Id, FirstName, LastName FROM Account WHERE isPersonAccount = true LIMIT 1];
            Assert.isNotNull(testAccount, 'Test Person Account should be created');

            // Get Healthcare Facility Record 
            HealthcareFacility testFacility = [SELECT Id FROM HealthcareFacility LIMIT 1];
            Assert.isNotNull(testFacility, 'Test Healthcare Facility should be created');

            // Create Request 
            CreateMedicareProviderNumber.Request req = new CreateMedicareProviderNumber.Request();
            req.identifierValue = '';
            req.relatedPracticeId = testFacility.Id;
            req.accountId = testAccount.Id;

            Test.startTest();
            List<CreateMedicareProviderNumber.Response> responses = 
                CreateMedicareProviderNumber.createMedicareProviderNumber(new List<CreateMedicareProviderNumber.Request>{ req });
            Test.stopTest();

            // Verify error response
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.isFalse(responses[0].success, 'Operation should fail');
            Assert.areEqual('Identifier Value is required', responses[0].errorMessage, 'Error message should be correct');

        }
    }

    /**
     * @description Test with blank related Practice Id
     */
    @isTest
    static void testBlankRelatedPracticeIdReturnsError() {
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {

            // Get Person Account for User 
            Account testAccount = [SELECT Id, FirstName, LastName FROM Account WHERE isPersonAccount = true LIMIT 1];
            Assert.isNotNull(testAccount, 'Test Person Account should be created');

            // Create Request 
            CreateMedicareProviderNumber.Request req = new CreateMedicareProviderNumber.Request();
            req.identifierValue = '486674Yb';
            req.accountId = testAccount.Id;

            Test.startTest();
            List<CreateMedicareProviderNumber.Response> responses = 
                CreateMedicareProviderNumber.createMedicareProviderNumber(new List<CreateMedicareProviderNumber.Request>{ req });
            Test.stopTest();

            // Verify error response
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.isFalse(responses[0].success, 'Operation should fail');
            Assert.areEqual('Related Practice Id is required', responses[0].errorMessage, 'Error message should be correct');
            
        }

    }

    /**
     * @description Test with blank account Id
     */
    @isTest
    static void testBlankAccountIdReturnsError() {
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        System.runAs(testUser) {

            // Get Healthcare Facility Record 
            HealthcareFacility testFacility = [SELECT Id FROM HealthcareFacility LIMIT 1];
            Assert.isNotNull(testFacility, 'Test Healthcare Facility should be created');

            // Create Request 
            CreateMedicareProviderNumber.Request req = new CreateMedicareProviderNumber.Request();
            req.identifierValue = TEST_IDENTIFIER_VALUE;
            req.relatedPracticeId = testFacility.Id;
            Test.startTest();
            List<CreateMedicareProviderNumber.Response> responses = 
                CreateMedicareProviderNumber.createMedicareProviderNumber(new List<CreateMedicareProviderNumber.Request>{ req });
            Test.stopTest();

            // Verify error response
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.isFalse(responses[0].success, 'Operation should fail');
            Assert.areEqual('Account Id is required', responses[0].errorMessage, 'Error message should be correct');
        }
    }

    /**
     * @description Test with No Account Record Found
     */
    @isTest
    static void testNoAccountRecordFoundReturnsError() {

        // Create Test Data for Different Tenant
        createTestDataForDifferentTenant();

        // Get Person Account for Different Tenant
        Account testAccount = [SELECT Id, FirstName, LastName FROM Account WHERE isPersonAccount = true AND TenantID__r.TenantID__c = :TEST_TENANT_ID_2 LIMIT 1];
        Assert.isNotNull(testAccount, 'Test Person Account should be created');

        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {

            // Get Healthcare Facility Record 
            HealthcareFacility testFacility = [SELECT Id FROM HealthcareFacility LIMIT 1];
            Assert.isNotNull(testFacility, 'Test Healthcare Facility should be created');

            // Create Request 
            CreateMedicareProviderNumber.Request req = new CreateMedicareProviderNumber.Request();
            req.identifierValue = '486674YY';
            req.relatedPracticeId = testFacility.Id;
            req.accountId = testAccount.Id;

            Test.startTest();
            List<CreateMedicareProviderNumber.Response> responses = 
                CreateMedicareProviderNumber.createMedicareProviderNumber(new List<CreateMedicareProviderNumber.Request>{ req });
            Test.stopTest();

            // Verify error response
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.isFalse(responses[0].success, 'Operation should fail');
            Assert.areEqual(System.Label.GenericRequiredRecordError, responses[0].errorMessage, 'Error message should be correct');

        }
    }

    /**
     * @description Test with No Account Record Found
     */
    @isTest
    static void testNoFacilityRecordFoundReturnsError() {

        // Create Test Data for Different Tenant
        createTestDataForDifferentTenant();

        // Get Healthcare Facility Record of Different Tenant
        HealthcareFacility testFacility = [SELECT Id FROM HealthcareFacility WHERE TenantID__r.TenantID__c = :TEST_TENANT_ID_2 LIMIT 1];
        Assert.isNotNull(testFacility, 'Test Healthcare Facility should be created');

        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {

            // Get Person Account for Different Tenant
            Account testAccount = [SELECT Id, FirstName, LastName FROM Account WHERE isPersonAccount = true LIMIT 1];
            Assert.isNotNull(testAccount, 'Test Person Account should be created');

            // Create Request 
            CreateMedicareProviderNumber.Request req = new CreateMedicareProviderNumber.Request();
            req.identifierValue = '486674YY';
            req.relatedPracticeId = testFacility.Id;
            req.accountId = testAccount.Id;

            Test.startTest();
            List<CreateMedicareProviderNumber.Response> responses = 
                CreateMedicareProviderNumber.createMedicareProviderNumber(new List<CreateMedicareProviderNumber.Request>{ req });
            Test.stopTest();

            // Verify error response
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.isFalse(responses[0].success, 'Operation should fail');
            Assert.areEqual(System.Label.GenericRequiredRecordError, responses[0].errorMessage, 'Error message should be correct');

        }
    }

    /**
     * @description Test with Negative Scenario - providing Facility Id which is not selected by User
     */
    @isTest
    static void testInvalidFacilityRecordReturnsError() {

        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];

        System.runAs(testUser) {

            // Get Person Account for User 
            Account testAccount = [SELECT Id, FirstName, LastName FROM Account WHERE isPersonAccount = true LIMIT 1];
            Assert.isNotNull(testAccount, 'Test Person Account should be created');

            // Get Healthcare Practitioner Facility Record for User 
            HealthcarePractitionerFacility testHPF = [SELECT Id, HealthcareFacilityId FROM HealthcarePractitionerFacility WHERE AccountId = :testAccount.Id LIMIT 1];
            Assert.isNotNull(testHPF, 'Test Healthcare Practitioner Facility should be created');

            // Get Healthcare Facility Record 
            HealthcareFacility testFacility = [SELECT Id FROM HealthcareFacility WHERE Id != :testHPF.HealthcareFacilityId LIMIT 1];
            Assert.isNotNull(testFacility, 'Test Healthcare Facility should be created');

            // Create Request 
            CreateMedicareProviderNumber.Request req = new CreateMedicareProviderNumber.Request();
            req.identifierValue = TEST_IDENTIFIER_VALUE;
            req.relatedPracticeId = testFacility.Id;
            req.accountId = testAccount.Id;

            Test.startTest();
            List<CreateMedicareProviderNumber.Response> responses = 
                CreateMedicareProviderNumber.createMedicareProviderNumber(new List<CreateMedicareProviderNumber.Request>{ req });
            Test.stopTest();

            // Verify error response
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.isFalse(responses[0].success, 'Operation should fail');
            Assert.areEqual(System.Label.GenericRequiredRecordError, responses[0].errorMessage, 'Error message should be correct');

        }

    }

    /**
     * @description Test with Negative Scenario - no Identifier Configuration Found
     */
    @isTest
    static void testNoIdentifierConfigurationFoundReturnsError() {
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        System.runAs(testUser) {

            // Delete Identifier Configuration
            IdentifierConfiguration__c idConfig = [SELECT Id FROM IdentifierConfiguration__c WHERE Name = 'Medicare Provider Number' LIMIT 1];
            delete idConfig;

            // Get Person Account for User 
            Account testAccount = [SELECT Id, FirstName, LastName FROM Account WHERE isPersonAccount = true LIMIT 1];
            Assert.isNotNull(testAccount, 'Test Person Account should be created');

            // Get Healthcare Practitioner Facility Record for User 
            HealthcarePractitionerFacility testHPF = [SELECT Id, HealthcareFacilityId FROM HealthcarePractitionerFacility WHERE AccountId = :testAccount.Id LIMIT 1];
            Assert.isNotNull(testHPF, 'Test Healthcare Practitioner Facility should be created');

            // Create Request 
            CreateMedicareProviderNumber.Request req = new CreateMedicareProviderNumber.Request();
            req.identifierValue = TEST_IDENTIFIER_VALUE;
            req.relatedPracticeId = testHPF.HealthcareFacilityId;
            req.accountId = testAccount.Id;

            Test.startTest();
            List<CreateMedicareProviderNumber.Response> responses = 
                CreateMedicareProviderNumber.createMedicareProviderNumber(new List<CreateMedicareProviderNumber.Request>{ req });
            Test.stopTest();

            // Verify error response
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.isFalse(responses[0].success, 'Operation should fail');
            Assert.areEqual(System.Label.GenericRequiredRecordError, responses[0].errorMessage, 'Error message should be correct');

        }
    }

    /**
     * @description Test with Positive Scenario - creating new Medicare Provider Number
     */
    @isTest
    static void testNewMedicareProviderNumberCreationSuccess() {

        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        System.runAs(testUser) {

            // Get Person Account for User 
            Account testAccount = [SELECT Id, FirstName, LastName, TenantID__c FROM Account WHERE isPersonAccount = true LIMIT 1];

            // Get Healthcare Practitioner Facility Record for User 
            HealthcarePractitionerFacility testHPF = [SELECT Id, HealthcareFacilityId FROM HealthcarePractitionerFacility WHERE AccountId = :testAccount.Id LIMIT 1];
            Assert.isNotNull(testHPF, 'Test Healthcare Practitioner Facility should be created');

            // Create Request 
            CreateMedicareProviderNumber.Request req = new CreateMedicareProviderNumber.Request();
            req.identifierValue = '567890XX';
            req.relatedPracticeId = testHPF.HealthcareFacilityId;
            req.accountId = testAccount.Id;

            Test.startTest();
            List<CreateMedicareProviderNumber.Response> responses = 
                CreateMedicareProviderNumber.createMedicareProviderNumber(new List<CreateMedicareProviderNumber.Request>{ req });
            Test.stopTest();

            // Verify response
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.isTrue(responses[0].success, 'Operation should succeed');

            // Verify identifier created
            List<Identifier> identifiers = [
                SELECT Id, IdValue, Status__c, IdTypeId, EffectiveDate, ParentRecordId, 
                RecordTypeId, EndDate, TenantID__c
                FROM Identifier
                WHERE IdValue = '567890XX'
            ];
            Assert.areEqual(1, identifiers.size(), 'Should create one identifier');
            Assert.areEqual('567890XX', identifiers[0].IdValue, 'Identifier value should match');
            Assert.areEqual('Active', identifiers[0].Status__c, 'Status should be Active');
            Assert.areEqual(testHPF.Id, identifiers[0].ParentRecordId, 'ParentRecordId should match');
            Assert.areEqual(Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName().get('General').getRecordTypeId(), identifiers[0].RecordTypeId, 'RecordTypeId should match');
            Assert.areEqual(null, identifiers[0].EndDate, 'EndDate should be null');
            Assert.areEqual(testAccount.TenantID__c, identifiers[0].TenantID__c, 'TenantID should match');
        }
    }

    /**
     * @description Test with Negative Scenario - creating Duplicate Medicare Provider Number
     */
    @isTest
    static void testDuplicateIdentifierValueReturnsError() {

        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        System.runAs(testUser) {

            // Get Person Account for User 
            Account testAccount = [SELECT Id, FirstName, LastName, TenantID__c FROM Account WHERE isPersonAccount = true LIMIT 1];

            // Get Healthcare Practitioner Facility Record for User 
            HealthcarePractitionerFacility testHPF = [SELECT Id, HealthcareFacilityId FROM HealthcarePractitionerFacility WHERE AccountId = :testAccount.Id LIMIT 1];
            Assert.isNotNull(testHPF, 'Test Healthcare Practitioner Facility should be created');

            // Create Request 
            CreateMedicareProviderNumber.Request req = new CreateMedicareProviderNumber.Request();
            req.identifierValue = '486674YB';
            req.relatedPracticeId = testHPF.HealthcareFacilityId;
            req.accountId = testAccount.Id;

            Test.startTest();
            List<CreateMedicareProviderNumber.Response> responses = 
                CreateMedicareProviderNumber.createMedicareProviderNumber(new List<CreateMedicareProviderNumber.Request>{ req });
            Test.stopTest();

            // Verify response
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.isFalse(responses[0].success, 'Operation should fail');
            Assert.areEqual(System.Label.MedicareProviderNumberAlreadyExistsForThisUser, responses[0].errorMessage,'Error message should be correct');

        }
    }
    
     /**
     * @description Test with Negative Scenario - creating Invalid Identifier Format
     */
    @isTest
    static void testInvalidIdentifierFormatReturnsError() {

        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        System.runAs(testUser) {

            // Get Person Account for User 
            Account testAccount = [SELECT Id, FirstName, LastName, TenantID__c FROM Account WHERE isPersonAccount = true LIMIT 1];

            // Get Healthcare Practitioner Facility Record for User 
            HealthcarePractitionerFacility testHPF = [SELECT Id, HealthcareFacilityId FROM HealthcarePractitionerFacility WHERE AccountId = :testAccount.Id LIMIT 1];
            Assert.isNotNull(testHPF, 'Test Healthcare Practitioner Facility should be created');

            // Create Request 
            CreateMedicareProviderNumber.Request req = new CreateMedicareProviderNumber.Request();
            req.identifierValue = '123456AY';
            req.relatedPracticeId = testHPF.HealthcareFacilityId;
            req.accountId = testAccount.Id;

            Test.startTest();
            List<CreateMedicareProviderNumber.Response> responses = 
                CreateMedicareProviderNumber.createMedicareProviderNumber(new List<CreateMedicareProviderNumber.Request>{ req });
            Test.stopTest();

            // Verify response
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.isFalse(responses[0].success, 'Operation should fail');
            Assert.areEqual(System.Label.ValidateMedicareProviderNumberError, responses[0].errorMessage,'Error message should be correct');

        }
    }
    
    /**
     * @description Test bulk creation of Medicare Provider Numbers
     */
    @isTest
    static void testBulkOperationsWithMixedResults() {
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        System.runAs(testUser) {

            // Get Person Account for User 
            Account testAccount = [SELECT Id, FirstName, LastName, TenantID__c FROM Account WHERE isPersonAccount = true LIMIT 1];

            // Get Healthcare Practitioner Facility Record for User 
            HealthcarePractitionerFacility testHPF = [SELECT Id, HealthcareFacilityId FROM HealthcarePractitionerFacility WHERE AccountId = :testAccount.Id LIMIT 1];
            Assert.isNotNull(testHPF, 'Test Healthcare Practitioner Facility should be created');

            // Create Request With Success Scenario
            CreateMedicareProviderNumber.Request req = new CreateMedicareProviderNumber.Request();
            req.identifierValue = '2345670L';
            req.relatedPracticeId = testHPF.HealthcareFacilityId;
            req.accountId = testAccount.Id;

            // Create Request With Failure Scenario
            CreateMedicareProviderNumber.Request req2 = new CreateMedicareProviderNumber.Request();
            req2.identifierValue = '486674YY';
            req2.relatedPracticeId = testHPF.HealthcareFacilityId;
            req2.accountId = testAccount.Id;

            Test.startTest();
            List<CreateMedicareProviderNumber.Response> responses = 
                CreateMedicareProviderNumber.createMedicareProviderNumber(new List<CreateMedicareProviderNumber.Request>{ req, req2 });
            Test.stopTest();

            // Verify response
            Assert.areEqual(2, responses.size(), 'Should return two responses');
            Assert.isTrue(responses[0].success, 'First request should succeed');
            Assert.isFalse(responses[1].success, 'Second request should fail');
            Assert.areEqual(System.Label.ValidateMedicareProviderNumberError, responses[1].errorMessage,'Error message should be correct');

            // Verify identifier created
            List<Identifier> identifiers = [
                SELECT Id, IdValue, Status__c, IdTypeId, EffectiveDate, ParentRecordId, 
                RecordTypeId, EndDate, TenantID__c
                FROM Identifier
                WHERE IdValue IN ('2345670L', '486674YY')
            ];
            Assert.areEqual(1, identifiers.size(), 'Should create one identifier');
            Assert.areEqual('2345670L', identifiers[0].IdValue, 'Identifier value should match');
            Assert.areEqual('Active', identifiers[0].Status__c, 'Status should be Active');
            Assert.areEqual(testHPF.Id, identifiers[0].ParentRecordId, 'ParentRecordId should match');
            Assert.areEqual(Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName().get('General').getRecordTypeId(), identifiers[0].RecordTypeId, 'RecordTypeId should match');
            Assert.areEqual(null, identifiers[0].EndDate, 'EndDate should be null');
            Assert.areEqual(testAccount.TenantID__c, identifiers[0].TenantID__c, 'TenantID should match');
        }
    }

    /**
     * @description Test with Negative Scenario - updating existing identifier failed
     */
    @isTest
    static void testUpdateExistingIdentifierFailureReturnsError() {
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        System.runAs(testUser) {

            // Get Person Account for User 
            Account testAccount = [SELECT Id, FirstName, LastName, TenantID__c FROM Account WHERE isPersonAccount = true LIMIT 1];
        
            // Get Healthcare Practitioner Facility Record for User 
            HealthcarePractitionerFacility testHPF = [SELECT Id, HealthcareFacilityId FROM HealthcarePractitionerFacility WHERE AccountId = :testAccount.Id LIMIT 1];
            Assert.isNotNull(testHPF, 'Test Healthcare Practitioner Facility should be created');

            // Create Request 
            CreateMedicareProviderNumber.Request req = new CreateMedicareProviderNumber.Request();
            req.identifierValue = '123456BW';
            req.relatedPracticeId = testHPF.HealthcareFacilityId;
            req.accountId = testAccount.Id;

            TstUtil.addForcedException('UpdateExistingIdentifierException');

            Test.startTest();
            List<CreateMedicareProviderNumber.Response> responses = 
                CreateMedicareProviderNumber.createMedicareProviderNumber(new List<CreateMedicareProviderNumber.Request>{ req });
            Test.stopTest();

            // Verify response
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.isFalse(responses[0].success, 'Operation should fail');
            Assert.isTrue(responses[0].errorMessage.contains('Failed to update existing identifier'), 'Error message should contain "Failed to update existing identifier"');
        }
    }

/**
 * @description Test with multiple requests to validate sequential processing
 * NOTE: This invocable method is designed for Screen Flows (single-record),
 * but Salesforce requires List<Request> signature. This test validates that
 * if multiple requests are received, each is processed independently with
 * its own savepoint and no governor limit violations occur.
 */
@isTest
static void testCreateMPNMultipleRequests() {
    User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
    
    System.runAs(testUser) {
        Account testAccount = [SELECT Id FROM Account WHERE isPersonAccount = true LIMIT 1];
        HealthcarePractitionerFacility testHPF = [SELECT Id, HealthcareFacilityId 
            FROM HealthcarePractitionerFacility WHERE AccountId = :testAccount.Id LIMIT 1];
        
        // Create just 5 requests (not 200) to prove the pattern works
        List<CreateMedicareProviderNumber.Request> requests = 
            new List<CreateMedicareProviderNumber.Request>();
        
        List<String> validNumbers = new List<String>{
            '2345678F', '234567BW', '345678FL', '456789HK', '567890KJ'
        };

        for(String mpnValue : validNumbers) {
            CreateMedicareProviderNumber.Request req = 
                new CreateMedicareProviderNumber.Request();
            req.identifierValue = mpnValue;
            req.relatedPracticeId = testHPF.HealthcareFacilityId;
            req.accountId = testAccount.Id;
            requests.add(req);
        }
        
        Test.startTest();
        List<CreateMedicareProviderNumber.Response> responses = 
            CreateMedicareProviderNumber.createMedicareProviderNumber(requests);
        Test.stopTest();
        
        // Verify all requests processed independently
        Assert.areEqual(5, responses.size(), 
            'Should process all 5 requests sequentially');
        Assert.areEqual(true,responses[0].success,'First Request Should Success');
        
        for(Integer i=1 ; i<5 ; i++){
            Assert.areEqual(false,responses[i].success,'Request should fail');
        }
    }
}


     /**
     * @description Create Test Data for Different Tenant
     */
    private static void createTestDataForDifferentTenant(){

        User testUser = TstAccountUtil.createUserWithTenantGroupOwner(TEST_TENANT_ID_2);
        System.runAs(testUser) {
            // Create Person Account using framework factory
            Map<String, Object> personAccountData = new Map<String, Object>{
                'PersonAccount' => true,
                'FirstName' => 'TestPersonAccount',
                'LastName' => 'Practitioner',
                'PersonEmail' => 'mpntest@example.com',
                'RecordTypeId' => Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('PersonAccount').getRecordTypeId()
            };
            SObjectTestBuilder personAccountBuilder = new SObjectTestBuilder(Account.SObjectType, personAccountData);
            Account testAccount = (Account) personAccountBuilder.build().getRecord();
            insert testAccount;

            // Create Org Account for Tenant Record 
            Map<String, Object> orgAccountData = new Map<String, Object>{
                'Name' => 'Tenant Org Account',
                'RecordTypeId' => Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Organisation').getRecordTypeId()
            };
            SObjectTestBuilder orgAccountBuilder = new SObjectTestBuilder(Account.SObjectType, orgAccountData);
            Account orgAccount = (Account) orgAccountBuilder.build().getRecord();
            insert orgAccount;
            
            // Create Healthcare Facility for Org Account 
            Map<String, Object> facilityData = new Map<String, Object>{
                'AccountId' => orgAccount.Id,
                'Name' => 'Test Facility'
            };
            SObjectTestBuilder facilityBuilder = new SObjectTestBuilder(HealthcareFacility.SObjectType, facilityData);
            facilityBuilder.build();
            List<HealthcareFacility> testFacilities = (List<HealthcareFacility>) facilityBuilder.buildList('Name', 5);
            insert testFacilities;

        }
    }

    /**
     * @description Test method of Negative Scenario - creating Duplicate Medicare Provider Number for Different User
     * Tests that when a second PersonAccount tries to use the same MPN that's already assigned to a first PersonAccount,
     * the CreateMedicareProviderNumber invocable method fails with appropriate error message showing first user's account name
     */
    @isTest
    static void testDuplicateMedicareProviderNumberForDifferentUser_Negative() {
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            
            // Get first PersonAccount that already has identifier '486674YB' from test setup
            Account firstPersonAccount = [SELECT Id, FirstName, LastName, IsPersonAccount 
                FROM Account WHERE IsPersonAccount = true LIMIT 1];
            Assert.isTrue(firstPersonAccount.IsPersonAccount, 'First account should be PersonAccount');
            
            // Verify existing identifier for first user
            Identifier existingIdentifier = [SELECT Id, IdValue, ParentRecordId 
                FROM Identifier WHERE IdValue = :TEST_IDENTIFIER_VALUE LIMIT 1];
            Assert.areEqual(TEST_IDENTIFIER_VALUE, existingIdentifier.IdValue, 'Existing identifier should have value 486674YB');
            
            // Step 1: Create SECOND PersonAccount (different user in same tenant)
            Map<String, Object> personAccountData = new Map<String, Object>{
                'PersonAccount' => true,
                'FirstName' => 'SecondTestPerson',
                'LastName' => 'DifferentUser',
                'PersonEmail' => 'secondperson@example.com',
                'RecordTypeId' => Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('PersonAccount').getRecordTypeId()
            };
            SObjectTestBuilder personAccountBuilder = new SObjectTestBuilder(Account.SObjectType, personAccountData);
            Account secondPersonAccount = (Account) personAccountBuilder.build().getRecord();
            insert secondPersonAccount;
            
            Assert.isNotNull(secondPersonAccount.Id, 'Second PersonAccount should be created');
            Assert.areNotEqual(firstPersonAccount.Id, secondPersonAccount.Id, 'Two accounts should be different');
            
            // Step 2: Get existing HealthcareFacility Record
            HealthcareFacility existingFacility = [SELECT Id, Name FROM HealthcareFacility LIMIT 1];
            Assert.isNotNull(existingFacility, 'HealthcareFacility should exist');
            
            // Step 3: Create HealthcareProvider for the SECOND PersonAccount
            Map<String, Object> healthcareProviderData = new Map<String, Object>{
                'AccountId' => secondPersonAccount.Id,
                'Name' => 'Second Person Healthcare Provider',
                'Status' => 'Active',
                'EffectiveFrom' => Date.today()
            };
            SObjectTestBuilder healthcareProviderBuilder = new SObjectTestBuilder(HealthcareProvider.SObjectType, healthcareProviderData);
            HealthcareProvider secondProvider = (HealthcareProvider) healthcareProviderBuilder.build().getRecord();
            insert secondProvider;
            
            // Step 4: Create HealthcarePractitionerFacility for SECOND PersonAccount
            Map<String, Object> hpfData = new Map<String, Object>{
                'AccountId' => secondPersonAccount.Id,
                'HealthcareFacilityId' => existingFacility.Id,
                'HealthcareProviderId' => secondProvider.Id,
                'IsActive' => true
            };
            SObjectTestBuilder hpfBuilder = new SObjectTestBuilder(HealthcarePractitionerFacility.SObjectType, hpfData);
            HealthcarePractitionerFacility secondHPF = (HealthcarePractitionerFacility) hpfBuilder.build().getRecord();
            insert secondHPF;
            
            // Verify second HPF is for different account
            HealthcarePractitionerFacility verifyHPF = [SELECT Id, AccountId 
                FROM HealthcarePractitionerFacility WHERE Id = :secondHPF.Id];
            Assert.areEqual(secondPersonAccount.Id, verifyHPF.AccountId, 'Second HPF should belong to second account');
            
            // Step 5: Try to create DUPLICATE identifier '486674YB' for SECOND user using invocable method
            CreateMedicareProviderNumber.Request req = new CreateMedicareProviderNumber.Request();
            req.identifierValue = TEST_IDENTIFIER_VALUE; // Same value '486674YB' as first user
            req.relatedPracticeId = existingFacility.Id;
            req.accountId = secondPersonAccount.Id;
            
            Test.startTest();
            List<CreateMedicareProviderNumber.Response> responses = 
                CreateMedicareProviderNumber.createMedicareProviderNumber(new List<CreateMedicareProviderNumber.Request>{ req });
            Test.stopTest();
            
            // Verify operation failed with appropriate error
            Assert.areEqual(1, responses.size(), 'Should return one response');
            Assert.isFalse(responses[0].success, 'Operation should fail - duplicate MPN for different user');
            
            // Verify error message indicates different user and contains first account name
            String errorMessage = responses[0].errorMessage;
            Assert.isTrue(
                errorMessage.contains(System.Label.MedicareProviderNumberAlreadyExistsForDifferentUser),
                'Error message should indicate different user. Actual: ' + errorMessage
            );
            Assert.isTrue(
                errorMessage.contains(firstPersonAccount.FirstName) || errorMessage.contains(firstPersonAccount.LastName),
                'Error message should contain first user account name. Actual: ' + errorMessage
            );
            
            // Verify no new identifier was created
            List<Identifier> allIdentifiers = [SELECT Id FROM Identifier WHERE IdValue = :TEST_IDENTIFIER_VALUE];
            Assert.areEqual(1, allIdentifiers.size(), 'Should still have only one identifier with value 486674YB');
        }
    }

}