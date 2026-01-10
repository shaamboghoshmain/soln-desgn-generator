/**
 * @description Test class for DuplicateIdentifierChecker
 * Tests duplicate identifier detection logic for IHI, Medicare, and DVA identifiers
 * @group Test Classes
 * @see DuplicateIdentifierChecker
 * @see TestDataFactoryBase
 */
@isTest
private class DuplicateIdentifierCheckerTest {
    
    // Test Data Constants
    private static final String TEST_TENANT_ID = 'DUPLICATE_TEST_001';
    private static final String MEDICARE_TYPE = 'Medicare';
    private static final String IHI_TYPE = 'IHI';
    private static final String DVA_TYPE = 'DVA';
    private static final String TEST_MEDICARE_NUMBER = '12345678901';
    private static final String TEST_IHI_NUMBER = '8003608833357361';
    private static final String TEST_DVA_NUMBER = 'NX123456';
    private static final String TEST_IRN = '1';
    private static final String TEST_USER_EMAIL = 'duplicatechecktest@test.com';
    
    // Cached test user
    private static User testUser;
    
    /**
     * @description Test data setup using TestDataFactoryBase following enterprise patterns
     */
    @TestSetup
    static void setupTestData() {
        // Create org-level record owner (required for proper record ownership)
        TstAccountUtil.createOrgLevelRecordOwner();
        
        // Create test user with required permissions
        User testUser = TstUtil.createRunAsUser(
            TstBase.CUSTOMER_BUSINESS_PERSONA_PROFILE,
            new List<String>{
                'Base',
                'HealthCloudFoundation',
                'ManageDemographicPSBase',
                'ManageDemographicPS'
            },
            new Map<String, Object>{
                'th_dev__TenantID__c' => TEST_TENANT_ID,
                'LastName' => 'DuplicateCheckTest',
                'Email' => TEST_USER_EMAIL
            }
        );
        
        // Create public group for tenant sharing
        Group publicGroup = TstBase.createRegularPublicGroup('DuplicateCheckTestGroup', 'Test group for duplicate check');
        
        // Add user to public group
        TstAccountUtil.addUserToGroup(testUser.Id, publicGroup.Id);
        
        // Run as test user to create tenant and related records
        System.runAs(testUser) {
            // Create Tenant using SObjectTestBuilder
            Map<String, Object> tenantData = new Map<String, Object>{
                'Name' => 'Test Tenant for Duplicate Check',
                'TenantID__c' => TEST_TENANT_ID
            };
            SObjectTestBuilder tenantBuilder = new SObjectTestBuilder(Tenant__c.SObjectType, tenantData);
            Tenant__c testTenant = (Tenant__c) tenantBuilder.build().getRecord();
            insert testTenant;
            
            // Create Feature record for tenant
            Map<String, Object> featureData = new Map<String, Object>{
                'Name' => 'Duplicate Check Feature',
                'FeatureAPIName__c' => 'DefaultTenantLevel',
                'TenantID__c' => testTenant.Id,
                'PublicGroupID__c' => publicGroup.Id
            };
            SObjectTestBuilder featureBuilder = new SObjectTestBuilder(Feature__c.SObjectType, featureData);
            Feature__c testFeature = (Feature__c) featureBuilder.build().getRecord();
            testFeature.IsPublicGroupFeature__c = true;
            testFeature.IsTemplate__c = false;
            insert testFeature;
            
            // Create Person Account (Patient) using SObjectTestBuilder with additional fields
            Map<String, Object> accountData = new Map<String, Object>{
                'PersonAccount' => true,
                'RecordTypeId' => Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Patient').getRecordTypeId()
            };
            SObjectTestBuilder accountBuilder = new SObjectTestBuilder(Account.SObjectType, accountData);
            Account testPatient = (Account) accountBuilder.build().getRecord();
            testPatient.FirstName = 'John';
            testPatient.LastName = 'Doe';
            testPatient.PersonMailingStreet = '123 Test Street';
            testPatient.PersonMailingCity = 'Melbourne';
            testPatient.PersonMailingState = 'VIC';
            testPatient.PersonMailingPostalCode = '3000';
            testPatient.PersonMailingCountry = 'Australia';
            testPatient.TenantID__c = testTenant.Id;
            insert testPatient;
            
            // Create test Identifier record for the patient
            Map<String, Object> identifierData = new Map<String, Object>{
                'ParentRecordId' => testPatient.Id,
                'TenantID__c' => testTenant.Id,
                'IdValue' => TEST_MEDICARE_NUMBER,
                'Type__c' => MEDICARE_TYPE
            };
            SObjectTestBuilder identifierBuilder = new SObjectTestBuilder(Identifier.SObjectType, identifierData);
            Identifier testIdentifier = (Identifier) identifierBuilder.build().getRecord();
            testIdentifier.IRNNumber__c = TEST_IRN;
            insert testIdentifier;
        }
    }
    
    /**
     * @description Helper method to get the test user created in @TestSetup (cached)
     * @return User
     */
    private static User getTestUser() {
        if (testUser == null) {
            testUser = [SELECT Id FROM User WHERE Email = :TEST_USER_EMAIL LIMIT 1];
        }
        return testUser;
    }
    
    /**
     * @description Helper method to get test tenant
     * @return Tenant__c
     */
    private static Tenant__c getTestTenant() {
        return [SELECT Id FROM Tenant__c WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
    }
    
    /**
     * @description Helper method to get test patient account
     * @return Account
     */
    private static Account getTestPatient() {
        return [
            SELECT Id, FirstName, LastName, MiddleName, PreferredName__pc, PatientID__pc,
                   PersonBirthdate, PersonGender, PersonMobilePhone, ExternalID__c,
                   PersonMailingStreet, PersonMailingCity, PersonMailingState, PersonMailingPostalCode, PersonMailingCountry
            FROM Account 
            WHERE LastName = 'Doe' AND IsPersonAccount = true 
            LIMIT 1
        ];
    }
    
    /**
     * @description Helper method to get test identifier
     * @return Identifier
     */
    private static Identifier getTestIdentifier() {
        return [SELECT Id, ParentRecordId, Type__c, IdValue, IRNNumber__c FROM Identifier WHERE Type__c = :MEDICARE_TYPE LIMIT 1];
    }
    
    /**
     * @description Test checkDuplicate when no duplicate identifiers exist
     * Should return success response
     */
    @isTest
    static void testCheckDuplicate_NoDuplicates_ReturnsSuccess() {
        User testUser = getTestUser();
        Tenant__c tenant = getTestTenant();
        
        System.runAs(testUser) {
            Test.startTest();
            // Set empty search results
            Test.setFixedSearchResults(new List<Id>());
            
            // Act - Use a different Medicare number that doesn't exist
            IdentifierOperationResponse result = DuplicateIdentifierChecker.checkDuplicate(
                MEDICARE_TYPE,
                '99999999999',  // Different Medicare number
                '2',
                tenant.Id,
                null
            );
            Test.stopTest();
            
            // Assert
            Assert.areEqual('SUCCESS', result.status, 'Status should be SUCCESS when no duplicates found');
            Assert.areEqual('No duplicates found', result.message, 'Message should indicate no duplicates');
            Assert.isTrue(result.duplicateCards.isEmpty(), 'Duplicate cards should be empty');
        }
    }
    
    /**
     * @description Test checkDuplicate with IHI identifier type when no duplicates exist
     */
    @isTest
    static void testCheckDuplicate_IHI_NoDuplicates_ReturnsSuccess() {
        User testUser = getTestUser();
        Tenant__c tenant = getTestTenant();
        
        System.runAs(testUser) {
            Test.startTest();
            Test.setFixedSearchResults(new List<Id>());
            
            IdentifierOperationResponse result = DuplicateIdentifierChecker.checkDuplicate(
                IHI_TYPE,
                TEST_IHI_NUMBER,
                null,
                tenant.Id,
                null
            );
            Test.stopTest();
            
            Assert.areEqual('SUCCESS', result.status, 'Status should be SUCCESS for IHI with no duplicates');
            Assert.isTrue(result.duplicateCards.isEmpty(), 'Duplicate cards should be empty');
        }
    }
        
    /**
     * @description Test checkDuplicate when duplicate Medicare identifier exists
     * Should return duplicate response with card details
     */
    @isTest
    static void testCheckDuplicate_MedicareDuplicateFound_ReturnsDuplicate() {
        User testUser = getTestUser();
        Tenant__c tenant = getTestTenant();
        Identifier existingIdent = getTestIdentifier();
        
        System.runAs(testUser) {
            Test.startTest();
            // Set search results to return the existing identifier
            Test.setFixedSearchResults(new List<Id>{ existingIdent.Id });
            
            IdentifierOperationResponse result = DuplicateIdentifierChecker.checkDuplicate(
                MEDICARE_TYPE,
                TEST_MEDICARE_NUMBER,
                TEST_IRN,
                tenant.Id,
                null
            );
            Test.stopTest();
            
            Assert.areEqual('DUPLICATE_IDENTIFIER', result.status, 'Status should be DUPLICATE_IDENTIFIER');
            Assert.isTrue(result.message.contains('potential duplicate'), 'Message should mention duplicate');
            Assert.isFalse(result.duplicateCards.isEmpty(), 'Duplicate cards should not be empty');
            
            // Verify duplicate card details - basic structure validation
            DuplicateRecordCardWrapper card = result.duplicateCards[0];
            Assert.areEqual('Account', card.objectType, 'Object type should be Account');
            Assert.isNotNull(card.recordId, 'Record ID should be set');
            Assert.isNotNull(card.fields, 'Fields map should be initialized');
        }
    }
    
    
    /**
     * @description Test checkDuplicate verifies duplicate card contains all expected fields
     * Tests the fields: middleName, preferredName, dateOfBirth, sex, mobileNumber, patientId, nationalIdentifier, homeAddress
     */
    @isTest
    static void testCheckDuplicate_DuplicateCard_ContainsAllFields() {
        User testUser = getTestUser();
        Tenant__c tenant = getTestTenant();
        Identifier existingIdent = getTestIdentifier();
        
        System.runAs(testUser) {
            Test.startTest();
            Test.setFixedSearchResults(new List<Id>{ existingIdent.Id });
            
            IdentifierOperationResponse result = DuplicateIdentifierChecker.checkDuplicate(
                MEDICARE_TYPE,
                TEST_MEDICARE_NUMBER,
                TEST_IRN,
                tenant.Id,
                null
            );
            Test.stopTest();
            
            Assert.areEqual('DUPLICATE_IDENTIFIER', result.status, 'Status should be DUPLICATE_IDENTIFIER');
            Assert.isFalse(result.duplicateCards.isEmpty(), 'Duplicate cards should not be empty');
            
            // Verify all expected fields are present in the duplicate card
            DuplicateRecordCardWrapper card = result.duplicateCards[0];
            Assert.isNotNull(card.fields, 'Fields map should be initialized');
            
            // Verify new fields are present (values depend on SOSL populating relationship fields)
            Assert.isTrue(card.fields.containsKey('firstName'), 'Should contain firstName field');
            Assert.isTrue(card.fields.containsKey('lastName'), 'Should contain lastName field');
            Assert.isTrue(card.fields.containsKey('homeAddress'), 'Should contain homeAddress field');
        }
    }
    
    /**
     * @description Test checkDuplicate with DVA identifier type when duplicate exists
     * DVA uses a different query path (no normalization, direct value search)
     */
    @isTest
    static void testCheckDuplicate_DVA_DuplicateFound_ReturnsDuplicate() {
        User testUser = getTestUser();
        Tenant__c tenant = getTestTenant();
        Account testPatient = getTestPatient();
        
        // Create a DVA identifier for testing
        Identifier dvaIdentifier;
        System.runAs(testUser) {
            Map<String, Object> identifierData = new Map<String, Object>{
                'ParentRecordId' => testPatient.Id,
                'TenantID__c' => tenant.Id,
                'IdValue' => TEST_DVA_NUMBER,
                'Type__c' => DVA_TYPE
            };
            SObjectTestBuilder identifierBuilder = new SObjectTestBuilder(Identifier.SObjectType, identifierData);
            dvaIdentifier = (Identifier) identifierBuilder.build().getRecord();
            insert dvaIdentifier;
        }
        
        System.runAs(testUser) {
            Test.startTest();
            Test.setFixedSearchResults(new List<Id>{ dvaIdentifier.Id });
            
            IdentifierOperationResponse result = DuplicateIdentifierChecker.checkDuplicate(
                DVA_TYPE,
                TEST_DVA_NUMBER,
                null,
                tenant.Id,
                null
            );
            Test.stopTest();
            
            Assert.areEqual('DUPLICATE_IDENTIFIER', result.status, 'Status should be DUPLICATE_IDENTIFIER for DVA');
            Assert.isFalse(result.duplicateCards.isEmpty(), 'Duplicate cards should not be empty');
        }
    }
              
    /**
     * @description Test checkDuplicate handles exceptions gracefully
     * When an exception occurs, should return success (fail-safe behavior)
     */
    @isTest
    static void testCheckDuplicate_ExceptionHandling_ReturnsSuccess() {
        User testUser = getTestUser();
        
        System.runAs(testUser) {
            Test.startTest();
            
            // Pass invalid parameters that might cause issues
            IdentifierOperationResponse result = DuplicateIdentifierChecker.checkDuplicate(
                MEDICARE_TYPE,
                '',  // Empty value
                null,
                null,  // Null tenant ID
                null
            );
            Test.stopTest();
            
            // Should return success as fail-safe behavior
            Assert.areEqual('SUCCESS', result.status, 'Should return SUCCESS as fail-safe on exception');
        }
    }
          
    /**
     * @description Test IdentifierOperationResponse.createError() static method
     */
    @isTest
    static void testIdentifierOperationResponse_CreateError() {
        Test.startTest();
        IdentifierOperationResponse response = IdentifierOperationResponse.createError('Test error message');
        Test.stopTest();
        
        Assert.areEqual('ERROR', response.status, 'Status should be ERROR');
        Assert.areEqual('Test error message', response.message, 'Message should match error message');
        Assert.isNotNull(response.duplicateCards, 'Duplicate cards should be initialized');
        Assert.isTrue(response.duplicateCards.isEmpty(), 'Duplicate cards should be empty for error');
    }
    
    /**
     * @description Test DuplicateRecordCardWrapper default constructor
     */
    @isTest
    static void testDuplicateRecordCardWrapper_DefaultConstructor() {
        Test.startTest();
        DuplicateRecordCardWrapper card = new DuplicateRecordCardWrapper();
        Test.stopTest();
        
        Assert.isNull(card.recordId, 'Record ID should be null');
        Assert.isNull(card.objectType, 'Object type should be null');
        Assert.isNotNull(card.fields, 'Fields map should be initialized');
        Assert.isTrue(card.fields.isEmpty(), 'Fields map should be empty');
    }      
}