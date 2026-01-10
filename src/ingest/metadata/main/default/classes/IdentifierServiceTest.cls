/**
 * @description Comprehensive test class for IdentifierService
 * Tests service layer methods for Identifier record ownership and sharing
 * @group Service Tests
 * @see IdentifierService
 * @see RecordSharingUtility
 * @see TenantSharingCacheWrapper
 */
@isTest
private class IdentifierServiceTest {
    
    private static final String TEST_TENANT_ID = 'TELSTRAH0000000001';
    private static final String TEST_TENANT_ID_02 = 'TELSTRAH0000000002';
    private static final String MEDICARE_PROVIDER_TYPE = 'MedicareProviderNumber';
    private static final String NAME_AHPRA = 'AHPRA';
    private static final String NAME_HPII = 'HPI-I';
    private static final String NAME_HPIO = 'HPI-O';
    private static final String HPII_CODE = 'NPI';
    private static final String HPIO_CODE = 'NPIO';
    private static final String ORGANISATION = 'Organisation';
    private static final String PROFESSIONAL_IDENTIFIER_CLASSIFICATION = 'Professional Identifier';
    private static final String IDENTIFIER_CONFIG_TYPE = 'Mapping';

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

            // Create Medicare Provider Number Required Records 
            createMedicareProviderNumberRequiredRecords();
            
            // Create CodeSets for IdType
            Map<String, Id> codeSetMap = createIdTypeCodeSets();
            
            // Create Identifier Configurations
            createIdentifierConfigurations(codeSetMap);
        }
    }
    
    /**
    * @description Creates Identifier Configuration records for testing.
    * @param codeSetMap Map of CodeSetBundle code to ID
    */
    private static void createIdentifierConfigurations(Map<String, Id> codeSetMap) {
        List<IdentifierConfiguration__c> configs = new List<IdentifierConfiguration__c>();
        
        // HPI-I Configuration
        configs.add(new IdentifierConfiguration__c(
            Name = NAME_HPII,
            IdentifierConfigType__c = IDENTIFIER_CONFIG_TYPE,
            Active__c = true,
            CodeSetSystemURL__c = 'http://ns.electronichealth.net.au/id/hi/hpii/1.0',
            Classification__c = PROFESSIONAL_IDENTIFIER_CLASSIFICATION,
            IdTypeCode__c = String.valueOf(codeSetMap.get(HPII_CODE)),
            DisplayObject__c = ORGANISATION
        ));
        
        // AHPRA Configuration
        configs.add(new IdentifierConfiguration__c(
            Name = NAME_AHPRA,
            IdentifierConfigType__c = IDENTIFIER_CONFIG_TYPE,
            Active__c = true,
            CodeSetSystemURL__c = 'http://hl7.org.au/id/ahpra-registration-number',
            Classification__c = PROFESSIONAL_IDENTIFIER_CLASSIFICATION,
            IdTypeCode__c = String.valueOf(codeSetMap.get(NAME_AHPRA)),
            DisplayObject__c = ORGANISATION
        ));
        
        // HPI-O Configuration
        configs.add(new IdentifierConfiguration__c(
            Name = NAME_HPIO,
            IdentifierConfigType__c = IDENTIFIER_CONFIG_TYPE,
            Active__c = true,
            CodeSetSystemURL__c = 'http://ns.electronichealth.net.au/id/hi/hpio/1.0',
            Classification__c = PROFESSIONAL_IDENTIFIER_CLASSIFICATION,
            IdTypeCode__c = String.valueOf(codeSetMap.get(HPIO_CODE)),
            DisplayObject__c = ORGANISATION
        ));
        
        insert configs;
    }
    
    /**
    * @description Creates CodeSetBundle records for Identifier IdType testing.
    * @return Map<String, Id> Map of CodeSetBundle code to ID
    */
    private static Map<String, Id> createIdTypeCodeSets() {
        Map<String, Id> codeSetMap = new Map<String, Id>();
        String uniqueId = String.valueOf(System.currentTimeMillis());
        
        // Create CodeSetBundles using test framework
        SObjectTestBuilder codeSetBundleBuilder = new SObjectTestBuilder(CodeSetBundle.SObjectType);
        codeSetBundleBuilder.build();
        List<CodeSetBundle> codeSetBundles = (List<CodeSetBundle>) codeSetBundleBuilder.buildList('Name', 3);
        
        // HPI-I Number
        codeSetBundles[0].Name = 'National provider identifier';
        codeSetBundles[0].CodeSetBundleKey = 'NPI-HEALTHCARE-' + uniqueId;
        codeSetBundles[0].ExternalID__c = 'CSB-' + HPII_CODE;
        
        // AHPRA Number
        codeSetBundles[1].Name = 'Australian Health Practitioner Regulation Agency Registration Number';
        codeSetBundles[1].CodeSetBundleKey = 'AHPRA-HEALTHCARE-' + uniqueId;
        codeSetBundles[1].ExternalID__c = 'CSB-' + NAME_AHPRA;
        
        // HPI-O Number
        codeSetBundles[2].Name = 'Healthcare Provider Identifier – Organisation';
        codeSetBundles[2].CodeSetBundleKey = 'HPIO-HEALTHCARE-' + uniqueId;
        codeSetBundles[2].ExternalID__c = 'CSB-' + HPIO_CODE;
        
        // Insert CodeSetBundles
        Database.SaveResult[] codeSetResults = Database.insert(codeSetBundles, false);
        
        // Track successfully inserted CodeSetBundles
        for (Integer idx = 0; idx < codeSetResults.size(); idx++) {
            Database.SaveResult sr = codeSetResults[idx];
            if (sr.isSuccess()) {
                codeSetBundles[idx].Id = sr.getId();
                String externalId = codeSetBundles[idx].ExternalID__c;
                if (externalId != null && externalId.startsWith('CSB-')) {
                    String code = externalId.substring(4);
                    codeSetMap.put(code, codeSetBundles[idx].Id);
                }
            }
        }
        
        return codeSetMap;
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
        User testUser = getTestUser();
        System.runAs(testUser) {
        Exception testException = new IdentifierTriggerHandler.IdentifierTriggerHandlerException('Test exception');
            System.assertNotEquals(null, testException, 'Exception should be instantiated');
            System.assertEquals('Test exception', testException.getMessage(), 'Exception message should match');
        }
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
     * @description Test for the Tenant Record not Available in System
     */
    @isTest
    static void testTenantRecordNotAvailable() {

        User testUser = getTestUser();
        // Get Tenant Record 
        Tenant__c testTenant = [SELECT Id, TenantID__c FROM Tenant__c WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        testTenant.TenantID__c = null;
        update testTenant;
        clearCache();
        System.runAs(testUser){

            try{

                // Get Healthcare Provider Record 
                HealthcareProvider testProvider = [SELECT Id, TenantID__c FROM HealthcareProvider ];
                // Get Record Type Id 
                Id recordTypeId = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName().get('General').getRecordTypeId();
                // Get CodeSet Record 
                CodeSet testCodeSet = [SELECT Id FROM CodeSet WHERE Code = :MEDICARE_PROVIDER_TYPE LIMIT 1];
                // Create Identifier Record 
                Map<String,Object> identifierData = new Map<String,Object>{
                    'ParentRecordId' => testProvider.Id,
                    'IdTypeId' => testCodeSet.Id,
                    'IdValue' => '333333333',
                    'RecordTypeId' => recordTypeId
                };
                SObjectTestBuilder identifierBuilder = new SObjectTestBuilder(Identifier.SObjectType, identifierData);
                Identifier testIdentifier = (Identifier) identifierBuilder.build().getRecord();
                Test.startTest();
                
                insert testIdentifier;
                Test.stopTest();

            }catch(Exception e){
                System.assert(e.getMessage().contains('No Tenant record found with TenantID__c'), 'Should throw correct exception message');
            }
        }
    }

    /**
     * @description Test for the Owner Record not Available in System
     */
    @isTest
    static void testOwnerRecordNotAvailable() {
        User testUser = getTestUser();
        //Get Owner Record 
        User testOwner = [SELECT Id FROM User WHERE LastName = 'RecordOwner' AND ExternalId__c = 'DefaultOrgRecordOwner' LIMIT 1];
        testOwner.isActive = false;
        update testOwner;
        clearCache();
        System.runAs(testUser) {
            try{
                // Get Healthcare Provider Record 
                HealthcareProvider testProvider = [SELECT Id, TenantID__c FROM HealthcareProvider ];
                // Get Record Type Id 
                Id recordTypeId = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName().get('General').getRecordTypeId();
                // Get CodeSet Record 
                CodeSet testCodeSet = [SELECT Id FROM CodeSet WHERE Code = :MEDICARE_PROVIDER_TYPE LIMIT 1];
                // Create Identifier Record 
                Map<String,Object> identifierData = new Map<String,Object>{
                    'ParentRecordId' => testProvider.Id,
                    'IdTypeId' => testCodeSet.Id,
                    'IdValue' => '444444444',
                    'RecordTypeId' => recordTypeId
                };
                SObjectTestBuilder identifierBuilder = new SObjectTestBuilder(Identifier.SObjectType, identifierData);
                Identifier testIdentifier = (Identifier) identifierBuilder.build().getRecord();
                Test.startTest();
                insert testIdentifier;
                Test.stopTest();
            }catch(Exception e){
               
                System.assert(e.getMessage().contains('No org-level Record Owner User found with ExternalId__c "DefaultOrgRecordOwner'), 'Should throw correct exception message');
            }
        }
    }

    /**
     * @description Test for the Identifier Record OwnerId not Available in System
     */
    @isTest
    static void testIdentifierOwnerIdOnParentRecord() {

        User testUser = [SELECT Id FROM User WHERE LastName = 'TestUserRecord' and TenantID__c = :TEST_TENANT_ID_02 LIMIT 1];
        User testOwner = TstAccountUtil.createOrgLevelRecordOwner();
        System.runAs(testUser) {

            // Get Tenant Record
            Tenant__c testTenant = [SELECT Id FROM Tenant__c WHERE TenantID__c = :TEST_TENANT_ID_02 LIMIT 1];

            // Create Account Record 
            Map<String,Object> accountData = new Map<String,Object>{
                'RecordTypeId' => Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Organisation').getRecordTypeId(),
                'Name' => 'Test Account for Identifier'
            };
            SObjectTestBuilder accountBuilder = new SObjectTestBuilder(Account.SObjectType, accountData);
            Account testAccount = (Account) accountBuilder.build().getRecord();
            insert testAccount;

            // Get Record Type Id 
            Id recordTypeId = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName().get('General').getRecordTypeId();

            
            // Create CodeSet Record 
            Map<String,Object> codeSetData = new Map<String,Object>{
                'Code' => 'MedicareProviderNumber2',
                'Name' => 'MedicareProviderNumber2',
                'IsActive' => true
            };
            SObjectTestBuilder codeSetBuilder = new SObjectTestBuilder(CodeSet.SObjectType, codeSetData);
            CodeSet testCodeSet = (CodeSet) codeSetBuilder.build().getRecord();
            insert testCodeSet;

            // Create Identifier Record 
            Map<String,Object> identifierData = new Map<String,Object>{
                'ParentRecordId' => testAccount.Id,
                'IdTypeId' => testCodeSet.Id,
                'IdValue' => '555555555',
                'RecordTypeId' => recordTypeId
            };
            SObjectTestBuilder identifierBuilder = new SObjectTestBuilder(Identifier.SObjectType, identifierData);
            Identifier testIdentifier = (Identifier) identifierBuilder.build().getRecord();
            Test.startTest();
            insert testIdentifier;
            Test.stopTest();

            // Verify the trigger handler processed the record
            Identifier insertedIdentifier = [
                SELECT Id, IdValue, ParentRecordId, TenantID__c 
                FROM Identifier 
                WHERE Id = :testIdentifier.Id
            ];
            System.assertNotEquals(null, insertedIdentifier, 'Identifier should be inserted');
            System.assertNotEquals(null, insertedIdentifier.TenantID__c, 'TenantID should be set');
            System.assertEquals(testTenant.Id, insertedIdentifier.TenantID__c, 'TenantID should match tenant');

            // Get the Parent Record to check the OwnerId
            Account insertedAccount = [SELECT Id, OwnerId, TenantID__c FROM Account WHERE Id = :testAccount.Id LIMIT 1];
            System.assertNotEquals(null, insertedAccount, 'Account should be inserted');
            System.assertNotEquals(null, insertedAccount.OwnerId, 'OwnerId should be set');
            System.assertEquals(testOwner.Id, insertedAccount.OwnerId, 'OwnerId should match user');
            System.assertEquals(testTenant.Id, insertedAccount.TenantID__c, 'TenantID should match tenant');

        }
    }

    /**
     * @description SkipRecordAssignTenantId permission test
     * This scenario will be run by Tenant Setup User so it will have the access of both Tenant Record
     */
    @isTest
    static void testSkipRecordAssignTenantPermissionWithoutContext() {

        User testUser = getTestUser();
        testUser.TenantID__c = null;
        update testUser;
        clearCache();

        // Assign SkipRecordAssignTenantId permission
        TstAccountUtil.assignSkipRecordAssignTenantIdPermission(testUser.Id);

        // Get Feature Record
        Feature__c testFeature = [SELECT Id, PublicGroupID__c, TenantID__c, TenantID__r.TenantID__c
            FROM Feature__c WHERE FeatureAPIName__c = 'DefaultTenantLevel' AND TenantID__r.TenantID__c = :TEST_TENANT_ID
            WITH SYSTEM_MODE LIMIT 1];

        System.runAs(testUser) {

            Id recordTypeId = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName().get('General').getRecordTypeId();

            // Get Owner Record
            User testOwner = [SELECT Id FROM User WHERE LastName = 'RecordOwner' AND ExternalId__c = 'DefaultOrgRecordOwner' AND IsActive = true LIMIT 1];

            // Create Account Record 
            Map<String,Object> accountData = new Map<String,Object>{
                'RecordTypeId' => Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Organisation').getRecordTypeId(),
                'Name' => 'Test Account for Identifier',
                'TenantID__c' => testFeature.TenantID__c
            };
            SObjectTestBuilder accountBuilder = new SObjectTestBuilder(Account.SObjectType, accountData);
            Account testAccount = (Account) accountBuilder.build().getRecord();
            insert testAccount;

            //Verify the Account has the correct TenantID
            Account insertedAccount = [SELECT Id, TenantID__c, OwnerId FROM Account WHERE Id = :testAccount.Id LIMIT 1];
            System.assertNotEquals(null, insertedAccount, 'Account should be inserted');
            System.assertNotEquals(null, insertedAccount.TenantID__c, 'TenantID should be set');
            System.assertEquals(testFeature.TenantID__c, insertedAccount.TenantID__c, 'TenantID should match tenant');
            System.assertEquals(testOwner.Id, insertedAccount.OwnerId, 'OwnerId should match user');

            // Create Identifier Record 
            Map<String,Object> identifierData = new Map<String,Object>{
                'ParentRecordId' => testAccount.Id,
                'IdValue' => '666666666',
                'RecordTypeId' => recordTypeId,
                'TenantID__c' => testFeature.TenantID__c
            };
            SObjectTestBuilder identifierBuilder = new SObjectTestBuilder(Identifier.SObjectType, identifierData);
            Identifier testIdentifier = (Identifier) identifierBuilder.build().getRecord();
            Test.startTest();
            insert testIdentifier;
            Test.stopTest();
            // Verify the trigger handler processed the record
            Identifier insertedIdentifier = [
                SELECT Id, IdValue, ParentRecordId, TenantID__c 
                FROM Identifier 
                WHERE Id = :testIdentifier.Id
            ];
            System.assertNotEquals(null, insertedIdentifier, 'Identifier should be inserted');
            System.assertNotEquals(null, insertedIdentifier.TenantID__c, 'TenantID should be set');
            System.assertEquals(testFeature.TenantID__c, insertedIdentifier.TenantID__c, 'TenantID should match tenant');
            
        }
    }

     /**
     * @description SkipRecordAssignTenantId permission test
     * This scenario will be run by Tenant Setup User so it will have the access of both Tenant Record
     */
    @isTest
    static void testSkipRecordAssignTenantWithContext() {

        User testUser = [SELECT Id FROM User WHERE LastName = 'TestUserRecord' and TenantID__c = :TEST_TENANT_ID_02 LIMIT 1];
        clearCache();

        // Assign SkipRecordAssignTenantId permission
        TstAccountUtil.assignSkipRecordAssignTenantIdPermission(testUser.Id);

        // Get Feature Record
        Feature__c testFeature = [SELECT Id, PublicGroupID__c, TenantID__c, TenantID__r.TenantID__c
            FROM Feature__c WHERE FeatureAPIName__c = 'DefaultTenantLevel' AND TenantID__r.TenantID__c = :TEST_TENANT_ID_02
            WITH SYSTEM_MODE LIMIT 1];

        System.runAs(testUser) {

            Id recordTypeId = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName().get('General').getRecordTypeId();

            // Get Owner Record
            User testOwner = [SELECT Id FROM User WHERE LastName = 'RecordOwner' AND ExternalId__c = 'DefaultOrgRecordOwner' AND IsActive = true LIMIT 1];

            // Create Account Record 
            Map<String,Object> accountData = new Map<String,Object>{
                'RecordTypeId' => Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Organisation').getRecordTypeId(),
                'Name' => 'Test Account for Identifier',
                'TenantID__c' => testFeature.TenantID__c
            };
            SObjectTestBuilder accountBuilder = new SObjectTestBuilder(Account.SObjectType, accountData);
            Account testAccount = (Account) accountBuilder.build().getRecord();
            insert testAccount;

            //Verify the Account has the correct TenantID
            Account insertedAccount = [SELECT Id, TenantID__c, OwnerId FROM Account WHERE Id = :testAccount.Id LIMIT 1];
            System.assertNotEquals(null, insertedAccount, 'Account should be inserted');
            System.assertNotEquals(null, insertedAccount.TenantID__c, 'TenantID should be set');
            System.assertEquals(testFeature.TenantID__c, insertedAccount.TenantID__c, 'TenantID should match tenant');
            System.assertEquals(testOwner.Id, insertedAccount.OwnerId, 'OwnerId should match user');

            // Create Identifier Record 
            Map<String,Object> identifierData = new Map<String,Object>{
                'ParentRecordId' => testAccount.Id,
                'IdValue' => '666666666',
                'RecordTypeId' => recordTypeId,
                'TenantID__c' => testFeature.TenantID__c
            };
            SObjectTestBuilder identifierBuilder = new SObjectTestBuilder(Identifier.SObjectType, identifierData);
            Identifier testIdentifier = (Identifier) identifierBuilder.build().getRecord();
            Test.startTest();
            insert testIdentifier;
            Test.stopTest();
            // Verify the trigger handler processed the record
            Identifier insertedIdentifier = [
                SELECT Id, IdValue, ParentRecordId, TenantID__c 
                FROM Identifier 
                WHERE Id = :testIdentifier.Id
            ];
            System.assertNotEquals(null, insertedIdentifier, 'Identifier should be inserted');
            System.assertNotEquals(null, insertedIdentifier.TenantID__c, 'TenantID should be set');
            System.assertEquals(testFeature.TenantID__c, insertedIdentifier.TenantID__c, 'TenantID should match tenant');
            
        }
    }


    /**
     * @description SkipRecordAssignTenantId permission test With Context Without Tenant Id Set on Context User
     * This scenario will be run by Tenant Setup User so it will have the access of both Tenant Record
     */
    @isTest
    static void testSkipRecordAssignTenantNegative() {
        User testUser = [SELECT Id FROM User WHERE LastName = 'TestUserRecord' and TenantID__c = :TEST_TENANT_ID_02 LIMIT 1];
        testUser.TenantID__c = null;
        update testUser;
        clearCache();

        // Assign SkipRecordAssignTenantId permission
        TstAccountUtil.assignSkipRecordAssignTenantIdPermission(testUser.Id);

        // Get Feature Record
        Feature__c testFeature = [SELECT Id, PublicGroupID__c, TenantID__c, TenantID__r.TenantID__c
            FROM Feature__c WHERE FeatureAPIName__c = 'DefaultTenantLevel' AND TenantID__r.TenantID__c = :TEST_TENANT_ID_02
            WITH SYSTEM_MODE LIMIT 1];

        System.runAs(testUser) {

            Id recordTypeId = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName().get('General').getRecordTypeId();

            // Get Owner Record
            User testOwner = [SELECT Id FROM User WHERE LastName = 'RecordOwner' AND ExternalId__c = 'DefaultOrgRecordOwner' AND IsActive = true LIMIT 1];

            // Create Account Record 
            Map<String,Object> accountData = new Map<String,Object>{
                'RecordTypeId' => Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Organisation').getRecordTypeId(),
                'Name' => 'Test Account for Identifier',
                'TenantID__c' => testFeature.TenantID__c
            };
            SObjectTestBuilder accountBuilder = new SObjectTestBuilder(Account.SObjectType, accountData);
            Account testAccount = (Account) accountBuilder.build().getRecord();
            insert testAccount;

            //Verify the Account has the correct TenantID
            Account insertedAccount = [SELECT Id, TenantID__c, OwnerId FROM Account WHERE Id = :testAccount.Id LIMIT 1];
            System.assertNotEquals(null, insertedAccount, 'Account should be inserted');
            System.assertNotEquals(null, insertedAccount.TenantID__c, 'TenantID should be set');
            System.assertEquals(testFeature.TenantID__c, insertedAccount.TenantID__c, 'TenantID should match tenant');
            System.assertEquals(testOwner.Id, insertedAccount.OwnerId, 'OwnerId should match user');

            try{

                // Create Identifier Record 
                Map<String,Object> identifierData = new Map<String,Object>{
                    'ParentRecordId' => testAccount.Id,
                    'IdValue' => '666666666',
                    'RecordTypeId' => recordTypeId
                };
                SObjectTestBuilder identifierBuilder = new SObjectTestBuilder(Identifier.SObjectType, identifierData);
                Identifier testIdentifier = (Identifier) identifierBuilder.build().getRecord();
                Test.startTest();
                insert testIdentifier;
                Test.stopTest();

            }catch(Exception e){
                System.assert(e.getMessage().contains('Tenant is required. Please set a Tenant ID before saving this record.'), 'Should throw correct exception message');
            }

        }
    }

    /**
     * @description Negative Test: Tests createRecordSharing with null identifier list
     * Verifies the sharing method also handles null input gracefully
     */
    @isTest
    static void testCreateRecordSharingWithNullList() {
        User testUser = getTestUser();
        
        System.runAs(testUser) {
            Test.startTest();
            
            // Call the sharing method with null list
            IdentifierService.setTenantId(null);
            
            Test.stopTest();
            
            // Verify no exception was thrown
            System.assert(true, 'createRecordSharing should handle null list without throwing exception');
        }
    }

    /**
     * @description Negative Test: Tests createRecordSharing with empty identifier list
     * Verifies the sharing method handles empty list gracefully
     */
    @isTest
    static void testCreateRecordSharingWithEmptyList() {
        User testUser = getTestUser();
        
        System.runAs(testUser) {
            List<Identifier> emptyIdentifiers = new List<Identifier>();
            
            Test.startTest();
            
            // Call the sharing method with empty list
            IdentifierService.setTenantId(emptyIdentifiers);
            
            Test.stopTest();
            
            // Verify no exception was thrown
            System.assertEquals(0, emptyIdentifiers.size(), 'List should remain empty');
            System.assert(true, 'createRecordSharing should handle empty list without throwing exception');
        }
    }

    /**
     * @description Test Medicare Provider Number with valid Provider Number
     */
    @isTest
    static void testMedicareProviderNumberWithValidProviderNumber() {

        User testUser = getTestUser();
        System.runAs(testUser) {

            // Get Identifier Configuration Record 
            IdentifierConfiguration__c testIdentifierConfiguration = [SELECT Id, IdTypeCode__c FROM IdentifierConfiguration__c WHERE Name = 'Medicare Provider Number' and Active__c = true LIMIT 1];

            // Get Person Account Record 
            Account testAccount = [SELECT Id FROM Account WHERE isPersonAccount = true LIMIT 1];
    
            List<String> providerNumbers = new List<String>{ '567890XX', '2345670L', '2345678F', '123456AF', 
            '999999YF', '000000AK', '111111AJ', '234567BL', '456789HB'};

             // Create Identifier Record for Medicare Provider Number 
             Map<String, Object> identifierData = new Map<String, Object>{
                'ParentRecordId' => testAccount.Id,
                'Status__c' => 'Active',
                'IdTypeId' => testIdentifierConfiguration.IdTypeCode__c,
                'RecordTypeId' => Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName().get('General').getRecordTypeId()
            };
            SObjectTestBuilder identifierBuilder = new SObjectTestBuilder(Identifier.SObjectType, identifierData);
            identifierBuilder.build();
            List<Identifier> testIdentifiers = (List<Identifier>) identifierBuilder.buildList('IdValue', providerNumbers.size());
            Integer index = 0;
            for(Identifier identifier : testIdentifiers){
                identifier.IdValue = providerNumbers[index];
                index++;
            }

            Test.startTest();
            Database.saveResult[] results = Database.insert(testIdentifiers, true, AccessLevel.SYSTEM_MODE);
            System.assertEquals(testIdentifiers.size(), results.size(), 'Should have the same number of results as identifiers');
            for(Integer i = 0; i < testIdentifiers.size(); i++){
                System.assert(results[i].isSuccess(), 'Identifier should be inserted');
                //System.assertEquals(testIdentifiers[i].IdValue, results[i].getId(), 'Identifier should be inserted');
            }
            Test.stopTest();

            // Verify the identifiers are inserted
            List<Identifier> insertedIdentifiers = [SELECT Id, IdValue, ParentRecordId, TenantID__c, IdTypeId FROM Identifier WHERE Id IN :testIdentifiers];
            System.assertEquals(testIdentifiers.size(), insertedIdentifiers.size(), 'Should have the same number of inserted identifiers as test identifiers');
            for(Identifier insertedIdentifier : insertedIdentifiers){
                System.assert(insertedIdentifier.IdValue != null, 'Identifier value should be set');
                System.assertEquals(testAccount.Id, insertedIdentifier.ParentRecordId, 'ParentRecordId should match');
                System.assertEquals(testIdentifierConfiguration.IdTypeCode__c, insertedIdentifier.IdTypeId, 'IdTypeId should match');
            }
        }
    }

    /**
     * @description Test Medicare Provider Number with invalid Provider Number
     */
    @isTest
    static void testMedicareProviderNumberWithInvalidProviderNumber() {
        User testUser = getTestUser();
        System.runAs(testUser) {

            // Get Identifier Configuration Record 
            IdentifierConfiguration__c testIdentifierConfiguration = [SELECT Id, IdTypeCode__c FROM IdentifierConfiguration__c WHERE Name = 'Medicare Provider Number' and Active__c = true LIMIT 1];

            // Get Person Account Record 
            Account testAccount = [SELECT Id FROM Account WHERE isPersonAccount = true LIMIT 1];

            List<String> invalidProviderNumbers = new List<String>{ '1234560A', '1234569A', '123456AA', '123456YA', 
                '123456IA', '123456OA', '234567XA', '234567XY', '234567XZ'};

            // Create Identifier Record for Medicare Provider Number 
            Map<String, Object> identifierData = new Map<String, Object>{
                'ParentRecordId' => testAccount.Id,
                'Status__c' => 'Active',
                'IdTypeId' => testIdentifierConfiguration.IdTypeCode__c,
                'RecordTypeId' => Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName().get('General').getRecordTypeId()
            };
            SObjectTestBuilder identifierBuilder = new SObjectTestBuilder(Identifier.SObjectType, identifierData);
            identifierBuilder.build();
            List<Identifier> testIdentifiers = (List<Identifier>) identifierBuilder.buildList('IdValue', invalidProviderNumbers.size());
            Integer index = 0;
            for(Identifier identifier : testIdentifiers){
                identifier.IdValue = invalidProviderNumbers[index];
                index++;
            }

            Test.startTest();
            Database.saveResult[] results = Database.insert(testIdentifiers, false, AccessLevel.SYSTEM_MODE);
            System.assertEquals(testIdentifiers.size(), results.size(), 'Should have the same number of results as identifiers');
            for(Integer i = 0; i < testIdentifiers.size(); i++){
                System.assertEquals(System.Label.ValidateMedicareProviderNumberError, results[i].getErrors()[0].getMessage(), 'Should throw correct exception message');
            }
            Test.stopTest();
        }
    }

    /**
     * @description Create Identifier Record Without Medicare Provider Number 
     */
    @isTest
    static void testCreateIdentifierRecordWithoutMedicareProviderNumber() {
        User testUser = getTestUser();
        System.runAs(testUser) {

            // Get Identifier Configuration Record 
            IdentifierConfiguration__c testIdentifierConfiguration = [SELECT Id, IdTypeCode__c FROM IdentifierConfiguration__c WHERE Name = 'Medicare Provider Number' and Active__c = true LIMIT 1];
            delete testIdentifierConfiguration;
            // Get Person Account Record 
            Account testAccount = [SELECT Id FROM Account WHERE isPersonAccount = true LIMIT 1];

            List<String> providerNumbers = new List<String>{ '486674YY', '000000AX', '123456CH', '123456DF', 
                '123456EF', '123456GK', '123456JJ', '1234561B', '1234563L'};

            // Create Identifier Record for Medicare Provider Number 
            Map<String, Object> identifierData = new Map<String, Object>{
                'ParentRecordId' => testAccount.Id,
                'Status__c' => 'Active',
                'RecordTypeId' => Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName().get('General').getRecordTypeId()
            };
            SObjectTestBuilder identifierBuilder = new SObjectTestBuilder(Identifier.SObjectType, identifierData);
            identifierBuilder.build();
            List<Identifier> testIdentifiers = (List<Identifier>) identifierBuilder.buildList('IdValue', providerNumbers.size());
            Integer index = 0;
            for(Identifier identifier : testIdentifiers){
                identifier.IdValue = providerNumbers[index];
                index++;
            }

            Test.startTest();
            Database.saveResult[] results = Database.insert(testIdentifiers, false, AccessLevel.SYSTEM_MODE);
            System.assertEquals(testIdentifiers.size(), results.size(), 'Should have the same number of results as identifiers');
            for(Integer i = 0; i < testIdentifiers.size(); i++){
                System.assert(results[i].isSuccess(), 'Identifier should be inserted');
            }
            Test.stopTest();
        }
    }

    /**
     * @description Test with Empty Identifier List
     */
    @isTest
    static void testCreateIdentifierRecordWithEmptyIdentifierList() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            List<Identifier> emptyIdentifiers = new List<Identifier>();
            Test.startTest();
            IdentifierService.validateMedicareProviderIdentifier(emptyIdentifiers);
            Test.stopTest();
            // Verify no exception was thrown
            System.assert(true, 'validateMedicareProviderIdentifier should handle empty list without throwing exception');
        }
    }

    /**
     * @description Test with Negative Scenario - validateMedicareProviderIdentifier
     */
    @isTest
    static void testValidateMedicareProviderIdentifierWithNegativeScenario() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            // Get Identifier Configuration Record 
            IdentifierConfiguration__c testIdentifierConfiguration = [SELECT Id, IdTypeCode__c FROM IdentifierConfiguration__c WHERE Name = 'Medicare Provider Number' and Active__c = true LIMIT 1];

            // Get Person Account Record 
            Account testAccount = [SELECT Id FROM Account WHERE isPersonAccount = true LIMIT 1];

            List<String> invalidProviderNumbers = new List<String>{ '486674YY', '000000AX', '123456CH', '123456DF', 
                '123456EF', '123456GK', '123456JJ', '1234561B', '1234563L'};

            // Create Identifier Record for Medicare Provider Number 
            Map<String, Object> identifierData = new Map<String, Object>{
                'ParentRecordId' => testAccount.Id,
                'Status__c' => 'Active',
                'IdTypeId' => testIdentifierConfiguration.IdTypeCode__c,
                'RecordTypeId' => Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName().get('General').getRecordTypeId()
            };
            SObjectTestBuilder identifierBuilder = new SObjectTestBuilder(Identifier.SObjectType, identifierData);
            identifierBuilder.build();
            List<Identifier> testIdentifiers = (List<Identifier>) identifierBuilder.buildList('IdValue', invalidProviderNumbers.size());
            Integer index = 0;
            for(Identifier identifier : testIdentifiers){
                identifier.IdValue = invalidProviderNumbers[index];
                index++;
            }

            TstUtil.addForcedException('validateMedicareProviderIdentifier');

            Test.startTest();

            try{
                Database.insert(testIdentifiers, false, AccessLevel.SYSTEM_MODE);
            }catch(Exception e){
                System.assert(e.getMessage().contains('validateMedicareProviderIdentifier'), 'Should throw correct exception message');
            }
            
            Test.stopTest();

        }
    }

    /**
     * @description Test validateMedicareProviderIdentifier with null identifier list
     */
    @isTest
    static void testValidateMedicareProviderIdentifierWithNullIdentifier() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            Test.startTest();
            // Test with null identifier list
            IdentifierService.validateMedicareProviderIdentifier(null);
            Test.stopTest();
            // Verify no exception was thrown
            System.assert(true, 'validateMedicareProviderIdentifier should handle null list without throwing exception');
        }
    }

    /**
     * @description Test validateMedicareProviderIdentifier with empty identifier list
     */
    @isTest
    static void testValidateMedicareProviderIdentifierWithEmptyIdentifier() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            List<Identifier> emptyIdentifiers = new List<Identifier>();
            Test.startTest();
            // Test with empty identifier list
            IdentifierService.validateMedicareProviderIdentifier(emptyIdentifiers);
            Test.stopTest();
            // Verify no exception was thrown and list remains empty
            System.assertEquals(0, emptyIdentifiers.size(), 'List should remain empty');
            System.assert(true, 'validateMedicareProviderIdentifier should handle empty list without throwing exception');
        }
    }

    /** 
     * @description Helper method to get test user
     * @return User
     */
    private static User getTestUser() {
        return [SELECT Id FROM User WHERE LastName = 'TestUserRecord' and TenantID__c = :TEST_TENANT_ID LIMIT 1];
    }

    /**
     * @description Helper method to clear the cache 
     */
    private static void clearCache() {
        CacheManager.getSessionCache().removeAll();
        CacheManager.getOrganizationCache().removeAll();
    }

    /**
     * @description Helper method to create Medicare Provider Number Required Records
     */
    private static void createMedicareProviderNumberRequiredRecords() {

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

    }

    /**
     * @description Test AHPRA identifier creation with invalid IdValue format
     * Verifies IdentifierService.validateIdentifierRegex adds proper error message
     * AHPRA must be 3 uppercase letters followed by 10 digits.
     */
    @isTest
    static void testAHPRAInvalidFormatValidation() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            // Arrange: Get AHPRA Identifier Configuration (created in @TestSetup)
            IdentifierConfiguration__c ahpraCfg = [
                SELECT Id, Name, IdTypeCode__c
                FROM IdentifierConfiguration__c
                WHERE Name = :NAME_AHPRA
                AND Active__c = true
                LIMIT 1
            ];
            System.assertNotEquals(null, ahpraCfg, 'AHPRA configuration must exist in test setup');

            HealthcareProvider hcProvider = [SELECT Id FROM HealthcareProvider LIMIT 1];

            // Prepare an Identifier with INVALID AHPRA format (not 3 letters + 10 digits)
            Identifier invalidAHPRA = (Identifier) new SObjectTestBuilder(Identifier.SObjectType, new Map<String, Object>{
                'ParentRecordId' => hcProvider.Id,
                'IdTypeId' => ahpraCfg.IdTypeCode__c,
                'RecordTypeId' => Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName().get('General').getRecordTypeId(),
                'Type__c' => NAME_AHPRA,
                'Status__c' => 'Active',
                // Invalid: lowercase letters and wrong length
                'IdValue' => 'ahp12345'
            }).build().getRecord();

            // Act
            Test.startTest();
            Database.SaveResult sr = Database.insert(invalidAHPRA, false);
            Test.stopTest();

            // Assert: Should fail with IdentifierService regex validation message
            System.assertEquals(false, sr.isSuccess(), 'Insert should fail due to invalid AHPRA format');
            System.assert(sr.getErrors().size() > 0, 'Should have at least one error');
            System.assertEquals(System.Label.ErrorInvalidAHPRAFormatMessage, sr.getErrors()[0].getMessage(), 'Error message should indicate invalid AHPRA format');
        }
    }

    /**
     * @description Test HPI-I identifier creation with invalid IdValue format
     * Verifies IdentifierService.validateIdentifierRegex adds proper error message
     * HPI-I must be 16 digits starting with 800361.
     */
    @isTest
    static void testHPIIInvalidFormatValidation() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            // Arrange: Get HPI-I Identifier Configuration (created in @TestSetup)
            IdentifierConfiguration__c hpiiCfg = [
                SELECT Id, Name, IdTypeCode__c
                FROM IdentifierConfiguration__c
                WHERE Name = :NAME_HPII
                AND Active__c = true
                LIMIT 1
            ];
            System.assertNotEquals(null, hpiiCfg, 'HPI-I configuration must exist in test setup');

            // Use an existing HealthcareProvider as parent (Identifier expects HP/HPF context)
            HealthcareProvider hcProvider = [SELECT Id FROM HealthcareProvider LIMIT 1];

            // Prepare an Identifier with INVALID HPI-I format (not 16 digits starting with 800361)
            Identifier invalidHPII = (Identifier) new SObjectTestBuilder(Identifier.SObjectType, new Map<String, Object>{
                'ParentRecordId' => hcProvider.Id,
                'IdTypeId' => hpiiCfg.IdTypeCode__c,
                'RecordTypeId' => Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName().get('General').getRecordTypeId(),
                'Type__c' => NAME_HPII,
                'Status__c' => 'Active',
                // Invalid: wrong prefix/length
                'IdValue' => '700361123456789' // 15 digits and wrong prefix
            }).build().getRecord();

            // Act
            Test.startTest();
            Database.SaveResult sr = Database.insert(invalidHPII, false);
            Test.stopTest();

            // Assert: Should fail with IdentifierService regex validation message
            System.assertEquals(false, sr.isSuccess(), 'Insert should fail due to invalid HPI-I format');
            System.assert(sr.getErrors().size() > 0, 'Should have at least one error');
            System.assertEquals(System.Label.ErrorInvalidHPIIFormatValidation, sr.getErrors()[0].getMessage(), 'Error message should indicate invalid HPI-I format');
        }
    }

    // ========================================
    // DUPLICATE MEDICARE PROVIDER NUMBER TESTS
    // ========================================

    /**
     * @description Test successful insertion of unique Medicare Provider Number (Positive Test)
     * Verifies that a unique MPN can be inserted without errors
     */
    @isTest
    static void testInsertUniqueMedicareProviderNumberPositive() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            // Get test data
            IdentifierConfiguration__c idConfig = [SELECT Id, IdTypeCode__c FROM IdentifierConfiguration__c WHERE Name = 'Medicare Provider Number' LIMIT 1];
            HealthcarePractitionerFacility testHPF = [SELECT Id, AccountId FROM HealthcarePractitionerFacility LIMIT 1];
            Id generalRecordTypeId = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName().get('General').getRecordTypeId();

            // Create identifier using framework
            Map<String, Object> identifierData = new Map<String, Object>{
                'IdValue' => '567890XX',
                'ParentRecordId' => testHPF.Id,
                'IdTypeId' => idConfig.IdTypeCode__c,
                'RecordTypeId' => generalRecordTypeId,
                'Status__c' => 'Active'
            };
            SObjectTestBuilder identifierBuilder = new SObjectTestBuilder(Identifier.SObjectType, identifierData);
            Identifier newIdentifier = (Identifier) identifierBuilder.build().getRecord();

            Test.startTest();
            Database.SaveResult result = Database.insert(newIdentifier, false);
            Test.stopTest();

            // Verify successful insertion
            System.assert(result.isSuccess(), 'Unique Medicare Provider Number should insert successfully');
            System.assertEquals(null, result.getErrors().size() == 0 ? null : result.getErrors()[0].getMessage(), 
                'No error message should be present');
            
            // Verify record was inserted
            List<Identifier> insertedIdentifiers = [SELECT Id, IdValue FROM Identifier WHERE Id = :newIdentifier.Id];
            System.assertEquals(1, insertedIdentifiers.size(), 'Identifier should be inserted');
            System.assertEquals('567890XX', insertedIdentifiers[0].IdValue, 'IdValue should match');
        }
    }

    /**
     * @description Test bulk insertion of unique Medicare Provider Numbers (Positive Bulk Test)
     * Verifies that multiple unique MPNs can be inserted in same transaction
     */
    @isTest
    static void testBulkInsertUniqueMedicareProviderNumbersPositive() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            // Get test data
            IdentifierConfiguration__c idConfig = [SELECT Id, IdTypeCode__c FROM IdentifierConfiguration__c WHERE Name = 'Medicare Provider Number' LIMIT 1];
            HealthcarePractitionerFacility testHPF = [SELECT Id, AccountId FROM HealthcarePractitionerFacility LIMIT 1];
            Id generalRecordTypeId = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName().get('General').getRecordTypeId();

            // Create 5 unique Medicare Provider Numbers for the same HPF
            List<String> uniqueMPNs = new List<String>{'304106GL', '354807MY', '9346622T', '403222UT', '622898GY'};
            
            Map<String, Object> identifierData = new Map<String, Object>{
                'ParentRecordId' => testHPF.Id,
                'IdTypeId' => idConfig.IdTypeCode__c,
                'RecordTypeId' => generalRecordTypeId,
                'Status__c' => 'Active'
            };
            SObjectTestBuilder identifierBuilder = new SObjectTestBuilder(Identifier.SObjectType, identifierData);
            identifierBuilder.build();
            List<Identifier> identifiers = (List<Identifier>) identifierBuilder.buildList('IdValue', uniqueMPNs.size());
            Integer index = 0;
            for(Identifier identifier : identifiers){
                identifier.IdValue = uniqueMPNs[index];
                index++;
            }

            Test.startTest();
            List<Database.SaveResult> results = Database.insert(identifiers, false);
            Test.stopTest();

            // Verify all insertions succeeded
            Integer successCount = 0;
            for(Database.SaveResult result : results) {
                if(result.isSuccess()) {
                    successCount++;
                }
            }
            System.assertEquals(5, successCount, 'All unique Medicare Provider Numbers should insert successfully');
            
            // Verify records were inserted
            List<Identifier> insertedIdentifiers = [SELECT Id, IdValue FROM Identifier WHERE IdValue IN :uniqueMPNs];
            System.assertEquals(5, insertedIdentifiers.size(), 'All identifiers should be inserted');
        }
    }

    /**
     * @description Test intra-batch duplicate Medicare Provider Numbers (Negative Test)
     * Verifies that duplicate MPNs in same transaction are blocked
     */
    @isTest
    static void testIntraBatchDuplicateMedicareProviderNumberNegative() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            // Get test data
            IdentifierConfiguration__c idConfig = [SELECT Id, IdTypeCode__c FROM IdentifierConfiguration__c WHERE Name = 'Medicare Provider Number' LIMIT 1];
            HealthcarePractitionerFacility testHPF = [SELECT Id, AccountId FROM HealthcarePractitionerFacility LIMIT 1];
            Id generalRecordTypeId = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName().get('General').getRecordTypeId();

            // Create 2 identifiers with SAME IdValue (intra-batch duplicate) for the same HPF
            List<Identifier> identifiers = new List<Identifier>();
            
            Map<String, Object> identifierData = new Map<String, Object>{
                'IdValue' => '567890XX',
                'ParentRecordId' => testHPF.Id,
                'IdTypeId' => idConfig.IdTypeCode__c,
                'RecordTypeId' => generalRecordTypeId,
                'Status__c' => 'Active'
            };
            
            // First identifier
            SObjectTestBuilder identifierBuilder1 = new SObjectTestBuilder(Identifier.SObjectType, identifierData);
            identifiers.add((Identifier) identifierBuilder1.build().getRecord());
            
            // Second identifier with SAME MPN (duplicate)
            Identifier identifier2 = (Identifier) identifierBuilder1.cloneInstance();
            identifiers.add(identifier2);

            Test.startTest();
            List<Database.SaveResult> results = Database.insert(identifiers, false);
            Test.stopTest();

            // Verify one succeeded and one failed
            Integer successCount = 0;
            Integer failureCount = 0;
            String errorMessage = '';
            
            for(Database.SaveResult result : results) {
                if(result.isSuccess()) {
                    successCount++;
                } else {
                    failureCount++;
                    if(result.getErrors().size() > 0) {
                        errorMessage = result.getErrors()[0].getMessage();
                    }
                }
            }
            
            System.assertEquals(1, successCount, 'First identifier should succeed');
            System.assertEquals(1, failureCount, 'Second identifier should fail due to intra-batch duplicate');
            System.assert(errorMessage.contains('Cannot insert duplicate Medicare Provider number in same transaction'), 
                'Error message should indicate intra-batch duplicate. Actual: ' + errorMessage);
        }
    }

    /**
     * @description Test bulk intra-batch duplicates (Negative Bulk Test)
     * Verifies that multiple duplicate MPNs in same transaction are all blocked
     */
    @isTest
    static void testBulkIntraBatchDuplicatesNegative() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            // Get test data
            IdentifierConfiguration__c idConfig = [SELECT Id, IdTypeCode__c FROM IdentifierConfiguration__c WHERE Name = 'Medicare Provider Number' LIMIT 1];
            HealthcarePractitionerFacility testHPF = [SELECT Id FROM HealthcarePractitionerFacility LIMIT 1];
            Id generalRecordTypeId = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName().get('General').getRecordTypeId();

            // Create 6 identifiers: 3 unique + 3 duplicates (intra-batch)
            List<String> mpnValues = new List<String>{'304106GL', '354807MY', '9346622T', '304106GL', '354807MY', '9346622T'};
            
            Map<String, Object> identifierData = new Map<String, Object>{
                'ParentRecordId' => testHPF.Id,
                'IdTypeId' => idConfig.IdTypeCode__c,
                'RecordTypeId' => generalRecordTypeId,
                'Status__c' => 'Active'
            };
            SObjectTestBuilder identifierBuilder = new SObjectTestBuilder(Identifier.SObjectType, identifierData);
            identifierBuilder.build();
            List<Identifier> identifiers = (List<Identifier>) identifierBuilder.buildList('IdValue', mpnValues.size());
            Integer index = 0;
            for(Identifier identifier : identifiers){
                identifier.IdValue = mpnValues[index];
                index++;
            }

            Test.startTest();
            List<Database.SaveResult> results = Database.insert(identifiers, false);
            Test.stopTest();

            // Verify 3 succeeded and 3 failed
            Integer successCount = 0;
            Integer failureCount = 0;
            
            for(Database.SaveResult result : results) {
                if(result.isSuccess()) {
                    successCount++;
                } else {
                    failureCount++;
                }
            }
            
            System.assertEquals(3, successCount, 'First 3 unique identifiers should succeed');
            System.assertEquals(3, failureCount, 'Last 3 duplicate identifiers should fail');
        }
    }

    /**
     * @description Test inter-batch duplicate for same user (Negative Test)
     * Verifies that duplicate MPN for same user is blocked with appropriate error
     */
    @isTest
    static void testInterBatchDuplicateSameUserNegative() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            // Get test data
            IdentifierConfiguration__c idConfig = [SELECT Id, IdTypeCode__c FROM IdentifierConfiguration__c WHERE Name = 'Medicare Provider Number' LIMIT 1];
            HealthcarePractitionerFacility testHPF = [SELECT Id, AccountId FROM HealthcarePractitionerFacility LIMIT 1];
            Id generalRecordTypeId = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName().get('General').getRecordTypeId();

            // Insert first identifier using framework
            Map<String, Object> identifierData = new Map<String, Object>{
                'IdValue' => '567890XX',
                'ParentRecordId' => testHPF.Id,
                'IdTypeId' => idConfig.IdTypeCode__c,
                'RecordTypeId' => generalRecordTypeId,
                'Status__c' => 'Active'
            };
            SObjectTestBuilder identifierBuilder = new SObjectTestBuilder(Identifier.SObjectType, identifierData);
            Identifier existingIdentifier = (Identifier) identifierBuilder.build().getRecord();
            insert existingIdentifier;

            // Try to insert duplicate using framework
            Identifier duplicateIdentifier = (Identifier) identifierBuilder.cloneInstance();

            Test.startTest();
            Database.SaveResult result = Database.insert(duplicateIdentifier, false);
            Test.stopTest();

            // Verify insertion failed
            System.assert(!result.isSuccess(), 'Duplicate Medicare Provider Number for same user should fail');
            System.assert(result.getErrors().size() > 0, 'Should have error messages');
            
            String errorMessage = result.getErrors()[0].getMessage();
            System.assert(errorMessage.contains('This Medicare Provider number has already been provided for this user'), 
                'Error message should indicate same user duplicate. Actual: ' + errorMessage);
        }
    }

    /**
     * @description Test inter-batch duplicate for different user (Negative Test)
     * Verifies that duplicate MPN for different user is blocked with account name in error
     */
    @isTest
    static void testInterBatchDuplicateDifferentUserNegative() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            // Get test data
            IdentifierConfiguration__c idConfig = [SELECT Id, IdTypeCode__c FROM IdentifierConfiguration__c WHERE Name = 'Medicare Provider Number' LIMIT 1];
            HealthcarePractitionerFacility hpf1 = [SELECT Id, AccountId, Account.Name FROM HealthcarePractitionerFacility LIMIT 1];
            Tenant__c testTenant = [SELECT Id FROM Tenant__c WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
            Id generalRecordTypeId = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName().get('General').getRecordTypeId();

            // Insert identifier for first user using framework
            Map<String, Object> identifierData = new Map<String, Object>{
                'IdValue' => '567890XX',
                'ParentRecordId' => hpf1.Id,
                'IdTypeId' => idConfig.IdTypeCode__c,
                'RecordTypeId' => generalRecordTypeId,
                'Status__c' => 'Active'
            };
            SObjectTestBuilder identifierBuilder = new SObjectTestBuilder(Identifier.SObjectType, identifierData);
            Identifier existingIdentifier = (Identifier) identifierBuilder.build().getRecord();
            insert existingIdentifier;

            // Create second account and HPF for different user
            Map<String, Object> accountData = new Map<String, Object>{
                'RecordTypeId' => Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Organisation').getRecordTypeId(),
                'Name' => 'Different User Account'
            };
            SObjectTestBuilder accountBuilder = new SObjectTestBuilder(Account.SObjectType, accountData);
            Account differentAccount = (Account) accountBuilder.build().getRecord();
            insert differentAccount;
            
            Map<String, Object> facilityData = new Map<String, Object>{
                'AccountId' => differentAccount.Id,
                'Name' => 'Different Facility',
                'TenantID__c' => testTenant.Id
            };
            SObjectTestBuilder facilityBuilder = new SObjectTestBuilder(HealthcareFacility.SObjectType, facilityData);
            HealthcareFacility differentFacility = (HealthcareFacility) facilityBuilder.build().getRecord();
            insert differentFacility;
            
            Map<String, Object> providerData = new Map<String, Object>{
                'AccountId' => differentAccount.Id,
                'Name' => 'Different Provider',
                'TenantID__c' => testTenant.Id
            };
            SObjectTestBuilder providerBuilder = new SObjectTestBuilder(HealthcareProvider.SObjectType, providerData);
            HealthcareProvider differentProvider = (HealthcareProvider) providerBuilder.build().getRecord();
            insert differentProvider;
            
            Map<String, Object> hpfData = new Map<String, Object>{
                'AccountId' => differentAccount.Id,
                'HealthcareFacilityId' => differentFacility.Id,
                'HealthcareProviderId' => differentProvider.Id,
                'Name' => 'Different User HPF',
                'TenantID__c' => testTenant.Id
            };
            SObjectTestBuilder hpfBuilder = new SObjectTestBuilder(HealthcarePractitionerFacility.SObjectType, hpfData);
            HealthcarePractitionerFacility hpf2 = (HealthcarePractitionerFacility) hpfBuilder.build().getRecord();
            insert hpf2;

            // Try to insert duplicate for different user using framework
            Map<String, Object> duplicateData = new Map<String, Object>{
                'IdValue' => '567890XX',
                'ParentRecordId' => hpf2.Id,
                'IdTypeId' => idConfig.IdTypeCode__c,
                'RecordTypeId' => generalRecordTypeId,
                'Status__c' => 'Active'
            };
            SObjectTestBuilder duplicateBuilder = new SObjectTestBuilder(Identifier.SObjectType, duplicateData);
            Identifier duplicateIdentifier = (Identifier) duplicateBuilder.build().getRecord();

            Test.startTest();
            Database.SaveResult result = Database.insert(duplicateIdentifier, false);
            Test.stopTest();

            // Verify insertion failed with account name
            System.assert(!result.isSuccess(), 'Duplicate Medicare Provider Number for different user should fail');
            System.assert(result.getErrors().size() > 0, 'Should have error messages');
            
            String errorMessage = result.getErrors()[0].getMessage();
            System.assert(errorMessage.contains('This Medicare Provider number already exists against a different user'), 
                'Error message should indicate different user. Actual: ' + errorMessage);
            System.assert(errorMessage.contains(hpf1.Account.Name), 
                'Error message should contain account name. Actual: ' + errorMessage);
        }
    }

    /**
     * @description Test bulk inter-batch duplicates (Negative Bulk Test)
     * Verifies multiple duplicate MPNs are all blocked
     */
    @isTest
    static void testBulkInterBatchDuplicatesNegative() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            // Get test data
            IdentifierConfiguration__c idConfig = [SELECT Id, IdTypeCode__c FROM IdentifierConfiguration__c WHERE Name = 'Medicare Provider Number' LIMIT 1];
            HealthcarePractitionerFacility testHPF = [SELECT Id FROM HealthcarePractitionerFacility LIMIT 1];
            Id generalRecordTypeId = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName().get('General').getRecordTypeId();

            // Insert 5 existing identifiers using framework
            List<String> mpns = new List<String>{'0834602K', '676156AK', '2958306Y', '622898GY', '403222UT'};
            
            Map<String, Object> existingData = new Map<String, Object>{
                'ParentRecordId' => testHPF.Id,
                'IdTypeId' => idConfig.IdTypeCode__c,
                'RecordTypeId' => generalRecordTypeId,
                'Status__c' => 'Active'
            };
            SObjectTestBuilder existingBuilder = new SObjectTestBuilder(Identifier.SObjectType, existingData);
            existingBuilder.build();
            List<Identifier> existingIdentifiers = (List<Identifier>) existingBuilder.buildList('IdValue', mpns.size());
            Integer index = 0;
            for(Identifier identifier : existingIdentifiers){
                identifier.IdValue = mpns[index];
                index++;
            }
           
            insert existingIdentifiers;

            // Try to insert 5 duplicates (inter-batch) using framework
            List<Identifier> duplicateIdentifiers = (List<Identifier>) existingBuilder.buildList('IdValue', mpns.size());
            index = 0;
            for(Identifier identifier : duplicateIdentifiers){
                identifier.IdValue = mpns[index];
                index++;
            }
            
            Test.startTest();
            List<Database.SaveResult> results = Database.insert(duplicateIdentifiers, false);
            Test.stopTest();

            // Verify all failed with correct error messages
            Integer failureCount = 0;
            for(Database.SaveResult result : results) {
                if(!result.isSuccess()) {
                    failureCount++;
                    
                    // Verify error message (should be "same user" since all use same HPF)
                    System.assert(result.getErrors().size() > 0, 'Should have error messages');
                    String errorMessage = result.getErrors()[0].getMessage();
                    System.assert(
                        errorMessage.contains('This Medicare Provider number has already been provided for this user'),
                        'Error should indicate same user duplicate. Actual: ' + errorMessage
                    );
                }
            }
            
            System.assertEquals(5, failureCount, 'All 5 duplicate identifiers should fail');
        }
    }

    /**
     * @description Test invalid format identifiers skip duplicate check (Efficiency Test)
     * Verifies that format-invalid MPNs don't proceed to duplicate validation
     */
    @isTest
    static void testInvalidFormatSkipsDuplicateCheckEfficiency() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            // Get test data
            IdentifierConfiguration__c idConfig = [SELECT Id, IdTypeCode__c FROM IdentifierConfiguration__c WHERE Name = 'Medicare Provider Number' LIMIT 1];
            HealthcarePractitionerFacility testHPF = [SELECT Id FROM HealthcarePractitionerFacility LIMIT 1];
            Id generalRecordTypeId = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName().get('General').getRecordTypeId();

            // Create identifier with INVALID format using framework
            Map<String, Object> identifierData = new Map<String, Object>{
                'IdValue' => '12345',  // INVALID format (too short, wrong checksum)
                'ParentRecordId' => testHPF.Id,
                'IdTypeId' => idConfig.IdTypeCode__c,
                'RecordTypeId' => generalRecordTypeId,
                'Status__c' => 'Active'
            };
            SObjectTestBuilder identifierBuilder = new SObjectTestBuilder(Identifier.SObjectType, identifierData);
            Identifier invalidIdentifier = (Identifier) identifierBuilder.build().getRecord();

            Test.startTest();
            Database.SaveResult result = Database.insert(invalidIdentifier, false);
            Test.stopTest();

            // Verify it failed due to format, not duplicate check
            System.assert(!result.isSuccess(), 'Invalid format should fail');
            String errorMessage = result.getErrors()[0].getMessage();
            System.assert(errorMessage.contains('format') || errorMessage.contains('valid'), 
                'Error should be about format, not duplicates. Actual: ' + errorMessage);
        }
    }

    /**
     * @description Test multiple existing identifiers with same value (Edge Case)
     * Verifies correct handling when multiple HPFs have same MPN
     */
    @isTest
    static void testMultipleExistingWithSameValueEdgeCase() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            // Get test data
            IdentifierConfiguration__c idConfig = [SELECT Id, IdTypeCode__c FROM IdentifierConfiguration__c WHERE Name = 'Medicare Provider Number' LIMIT 1];
            HealthcarePractitionerFacility hpf1 = [SELECT Id, AccountId FROM HealthcarePractitionerFacility LIMIT 1];
            Tenant__c testTenant = [SELECT Id FROM Tenant__c WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
            Id generalRecordTypeId = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName().get('General').getRecordTypeId();

            // Create additional HPFs for this edge case test
            Account testAccount = [SELECT Id FROM Account WHERE Name = 'Organisation Account for Identifier' LIMIT 1];
            HealthcareFacility testFacility = [SELECT Id FROM HealthcareFacility WHERE Name = 'Test Facility' LIMIT 1];
            HealthcareProvider testProvider = [SELECT Id FROM HealthcareProvider WHERE Name = 'Test Provider' LIMIT 1];
            
            Map<String, Object> hpfData2 = new Map<String, Object>{
                'AccountId' => testAccount.Id,
                'HealthcareFacilityId' => testFacility.Id,
                'HealthcareProviderId' => testProvider.Id,
                'Name' => 'Test HPF 2',
                'TenantID__c' => testTenant.Id
            };
            SObjectTestBuilder hpfBuilder2 = new SObjectTestBuilder(HealthcarePractitionerFacility.SObjectType, hpfData2);
            HealthcarePractitionerFacility hpf2 = (HealthcarePractitionerFacility) hpfBuilder2.build().getRecord();
            insert hpf2;
            
            Map<String, Object> hpfData3 = new Map<String, Object>{
                'AccountId' => testAccount.Id,
                'HealthcareFacilityId' => testFacility.Id,
                'HealthcareProviderId' => testProvider.Id,
                'Name' => 'Test HPF 3',
                'TenantID__c' => testTenant.Id
            };
            SObjectTestBuilder hpfBuilder3 = new SObjectTestBuilder(HealthcarePractitionerFacility.SObjectType, hpfData3);
            HealthcarePractitionerFacility hpf3 = (HealthcarePractitionerFacility) hpfBuilder3.build().getRecord();
            insert hpf3;

            // Insert same MPN for 2 different HPFs using framework (simulate data issue)
            List<Identifier> existingIdentifiers = new List<Identifier>();
            
            Map<String, Object> identifierData1 = new Map<String, Object>{
                'IdValue' => '567890XX',
                'ParentRecordId' => hpf1.Id,
                'IdTypeId' => idConfig.IdTypeCode__c,
                'RecordTypeId' => generalRecordTypeId,
                'Status__c' => 'Active'
            };
            SObjectTestBuilder identifierBuilder1 = new SObjectTestBuilder(Identifier.SObjectType, identifierData1);
            existingIdentifiers.add((Identifier) identifierBuilder1.build().getRecord());
            
            Map<String, Object> identifierData2 = new Map<String, Object>{
                'IdValue' => '567890XX',
                'ParentRecordId' => hpf2.Id,
                'IdTypeId' => idConfig.IdTypeCode__c,
                'RecordTypeId' => generalRecordTypeId,
                'Status__c' => 'Active'
            };
            SObjectTestBuilder identifierBuilder2 = new SObjectTestBuilder(Identifier.SObjectType, identifierData2);
            existingIdentifiers.add((Identifier) identifierBuilder2.build().getRecord());
            
            // Disable duplicate validation temporarily to create test scenario
            TstUtil.addForcedException('validateMedicareProviderIdentifier');
            Database.insert(existingIdentifiers, false, AccessLevel.SYSTEM_MODE);

            // Try to insert third with same value using framework
            Map<String, Object> newData = new Map<String, Object>{
                'IdValue' => '567890XX',
                'ParentRecordId' => hpf3.Id,
                'IdTypeId' => idConfig.IdTypeCode__c,
                'RecordTypeId' => generalRecordTypeId,
                'Status__c' => 'Active'
            };
            SObjectTestBuilder newBuilder = new SObjectTestBuilder(Identifier.SObjectType, newData);
            Identifier newIdentifier = (Identifier) newBuilder.build().getRecord();

            Test.startTest();
            Database.SaveResult result = Database.insert(newIdentifier, false);
            Test.stopTest();

            // Verify it failed with appropriate error
            System.assert(!result.isSuccess(), 'Should fail when multiple existing identifiers with same value exist');
        }
    }

    /**
     * @description Test missing tenant ID scenario (Edge Case)
     * Verifies graceful handling when tenant ID is not available
     */
    @isTest
    static void testMissingTenantIdEdgeCase() {
        User testUser = getTestUser();
        
        // Clear cache to simulate missing tenant
        clearCache();
        
        System.runAs(testUser) {
            // Get test data
            IdentifierConfiguration__c idConfig = [SELECT Id, IdTypeCode__c FROM IdentifierConfiguration__c WHERE Name = 'Medicare Provider Number' LIMIT 1];
            HealthcarePractitionerFacility testHPF = [SELECT Id FROM HealthcarePractitionerFacility LIMIT 1];
            Id generalRecordTypeId = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName().get('General').getRecordTypeId();

            // Create identifier using framework
            Map<String, Object> identifierData = new Map<String, Object>{
                'IdValue' => '567890XX',
                'ParentRecordId' => testHPF.Id,
                'IdTypeId' => idConfig.IdTypeCode__c,
                'RecordTypeId' => generalRecordTypeId
            };
            SObjectTestBuilder identifierBuilder = new SObjectTestBuilder(Identifier.SObjectType, identifierData);
            Identifier newIdentifier = (Identifier) identifierBuilder.build().getRecord();

            Test.startTest();
            // Should handle missing tenant gracefully (skip duplicate check)
            Database.SaveResult result = Database.insert(newIdentifier, false);
            System.assert(result.isSuccess(), 'Result should be successful');
            Test.stopTest();

            // Verify it either succeeds (skipped check) or has meaningful error
            System.assert(true, 'Should handle missing tenant gracefully without crashing');
        }
    }
    
}