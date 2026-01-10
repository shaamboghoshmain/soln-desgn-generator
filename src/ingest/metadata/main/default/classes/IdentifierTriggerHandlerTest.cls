/**
 * @description Comprehensive test class for IdentifierTriggerHandler
 * Tests trigger handler methods with positive and negative scenarios
 * Tests TenantID assignment for child objects without OwnerId
 * Note: Identifier is a polymorphic child that can relate to multiple parent objects
 * @group Trigger Tests
 * @see IdentifierTriggerHandler
 * @see IdentifierService
 * @see RecordSharingUtility
 */
@isTest
private class IdentifierTriggerHandlerTest {
    
    private static final String TEST_TENANT_ID = 'TELSTRAH0000000001';
    private static final String TEST_TENANT_ID_02 = 'TELSTRAH0000000002';
    private static final String MEDICARE_PROVIDER_TYPE = 'MedicareProviderNumber';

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

            Map<String,Object> accountData = new Map<String,Object>{
                'RecordTypeId' => Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Organisation').getRecordTypeId(),
                'Name' => 'Organisation Account for Identifier'
            };
            SObjectTestBuilder accountBuilder = new SObjectTestBuilder(Account.SObjectType, accountData);
            Account testAccount = (Account) accountBuilder.build().getRecord();
            insert testAccount;

            Map<String,Object> facilityData = new Map<String,Object>{
                'AccountId' => testAccount.Id,
                'Name' => 'Test Facility',
                'TenantID__c' => testTenant.Id
            };
            SObjectTestBuilder facilityBuilder = new SObjectTestBuilder(HealthcareFacility.SObjectType, facilityData);
            HealthcareFacility testFacility = (HealthcareFacility) facilityBuilder.build().getRecord();
            insert testFacility;

            Map<String,Object> providerData = new Map<String,Object>{
                'AccountId' => testAccount.Id,
                'Name' => 'Test Provider',
                'TenantID__c' => testTenant.Id
            };
            SObjectTestBuilder providerBuilder = new SObjectTestBuilder(HealthcareProvider.SObjectType, providerData);
            HealthcareProvider testProvider = (HealthcareProvider) providerBuilder.build().getRecord();
            insert testProvider;

            Map<String,Object> hpfData = new Map<String,Object>{
                'AccountId' => testAccount.Id,
                'HealthcareFacilityId' => testFacility.Id,
                'HealthcareProviderId' => testProvider.Id,
                'Name' => 'Test Healthcare Practitioner Facility',
                'TenantID__c' => testTenant.Id
            };
            SObjectTestBuilder hpfBuilder = new SObjectTestBuilder(HealthcarePractitionerFacility.SObjectType, hpfData);
            HealthcarePractitionerFacility testHPF = (HealthcarePractitionerFacility) hpfBuilder.build().getRecord();
            insert testHPF;

            // Create CodeSet Record 
            Map<String,Object> codeSetData = new Map<String,Object>{
                'Code' => MEDICARE_PROVIDER_TYPE,
                'Name' => MEDICARE_PROVIDER_TYPE,
                'IsActive' => true
            };
            SObjectTestBuilder codeSetBuilder = new SObjectTestBuilder(CodeSet.SObjectType, codeSetData);
            CodeSet testCodeSet = (CodeSet) codeSetBuilder.build().getRecord();
            insert testCodeSet;

        }
    }

    /**
     * @description Tests the constructor initializes trigger context variables correctly
     */
    @isTest
    static void testBeforeInsertSingleRecord() {

        // Get Test User 
        User testUser = getTestUser();
        
        System.runAs(testUser){

            // Get Tenant Record 
            Tenant__c testTenant = [SELECT Id FROM Tenant__c WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];

            // Get Identifier Record Type 
            Id recordTypeId = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName().get('General').getRecordTypeId();

            // Get HealthcarePractitionerFacility Record 
            HealthcarePractitionerFacility testHPF= [SELECT Id, Name FROM HealthcarePractitionerFacility WHERE Name = 'Test Healthcare Practitioner Facility' LIMIT 1];

            Map<String,Object> identifierData = new Map<String,Object>{
                'ParentRecordId' => testHPF.Id,
                'IdValue' => '1234567890',
                'RecordTypeId' => recordTypeId
            };
            SObjectTestBuilder identifierBuilder = new SObjectTestBuilder(Identifier.SObjectType, identifierData);
            Identifier testIdentifier = (Identifier) identifierBuilder.build().getRecord();
            Test.startTest();
            insert testIdentifier;
            Test.stopTest();

            // Verify the trigger handler processed the record
            Identifier insertedIdentifier = [
                SELECT Id, IdValue, TenantID__c 
                FROM Identifier 
                WHERE Id = :testIdentifier.Id
            ];
            System.assertNotEquals(null, insertedIdentifier, 'Identifier should be inserted');
            System.assertNotEquals(null, insertedIdentifier.TenantID__c, 'TenantID should be set');
            System.assertEquals(testTenant.Id, insertedIdentifier.TenantID__c, 'TenantID should match tenant');

        }
        
    }

    /**
     * @description Tests the custom exception class
     */
    @isTest
    static void testCustomException() {
        Exception testException = new IdentifierTriggerHandler.IdentifierTriggerHandlerException('Test exception');
        System.assertNotEquals(null, testException, 'Exception should be instantiated');
        System.assertEquals('Test exception', testException.getMessage(), 'Exception message should match');
    }

    /**
     * @description Tests beforeInsert with multiple Identifier records
     * Verifies bulk processing and TenantID assignment
     */
    @isTest
    static void testBeforeInsertBulkRecords() {
        User testUser = getTestUser();
        
        System.runAs(testUser) {

            //Get Tenant Record 
            Tenant__c testTenant = [SELECT Id FROM Tenant__c WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];

            // Get Healthcare Provider Record 
            HealthcareProvider testProvider = [SELECT Id, TenantID__c FROM HealthcareProvider WHERE TenantID__c = :testTenant.Id LIMIT 1];
            //Get Record Type Id 
            Id recordTypeId = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName().get('General').getRecordTypeId();
            // Get CodeSet Record 
            CodeSet testCodeSet = [SELECT Id FROM CodeSet WHERE Code = :MEDICARE_PROVIDER_TYPE LIMIT 1];
            // Create Identifier Record 
            Map<String,Object> identifierData = new Map<String,Object>{
                'ParentRecordId' => testProvider.Id,
                'IdTypeId' => testCodeSet.Id,
                'IdValue' => '222222222',
                'RecordTypeId' => recordTypeId
            };
            SObjectTestBuilder identifierBuilder = new SObjectTestBuilder(Identifier.SObjectType, identifierData);
            identifierBuilder.build();
            List<Identifier> testIdentifiers = (List<Identifier>) identifierBuilder.buildList('IdValue', 200);
            
            Test.startTest();
            insert testIdentifiers;
            Test.stopTest();
            
            // Query and verify all records have TenantID set
            List<Identifier> insertedIdentifiers = [
                SELECT Id, IdValue, TenantID__c, TenantID__r.TenantID__c
                FROM Identifier 
                WHERE Id IN :testIdentifiers
            ];
            
            System.assertEquals(200, insertedIdentifiers.size(), 'Should have 200 identifiers inserted');
            
            for (Identifier identifier : insertedIdentifiers) {
                System.assertNotEquals(null, identifier.TenantID__c, 'TenantID should be set for all records');
                System.assertEquals(TEST_TENANT_ID, identifier.TenantID__r.TenantID__c, 
                    'TenantID should match user tenant for all records');
            }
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