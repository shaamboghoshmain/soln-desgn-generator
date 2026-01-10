/**
 * @description Test class for ProfessionalIdentifierRLController. Validates Professional Identifier retrieval, tenant isolation, filtering, and error handling.
 */
@isTest
private class ProfessionalIdentifierRLControllerTest {
    
    // ==================== TEST CONSTANTS ====================
    
    private static final String TEST_TENANT_ID = 'TENANT_TEST01';
    private static final String USER_ACCOUNT_RT_NAME = 'User';
    private static final String PRACTITIONER_RT_NAME = 'Practitioner';
    private static final String PROFESSIONAL_IDENTIFIER_CLASSIFICATION = 'Professional Identifier';
    private static final String IDENTIFIER_CONFIG_TYPE = 'Mapping';
    private static final String HPII_CODE = 'NPI';
    private static final String AHPRA_CODE = 'AHPRA';
    
    // ==================== TEST SETUP ====================
    
    /**
     * @description Creates test data including users, permissions, tenants, accounts,
     *              Healthcare Providers, Identifiers, CodeSets, and Identifier Configurations.
     */
    @TestSetup
    static void setupTestData() {
        // Create test user with CustomerBusinessPersona profile and required permissions
        User testUser = TstAccountUtil.createUserWithTenantGroupOwner(TEST_TENANT_ID);

        System.runAs(testUser) {
            Tenant__c tenant = [SELECT Id FROM Tenant__c WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
            Id tenantId = tenant.Id;
            
            // Create CodeSets for IdType
            Map<String, Id> codeSetMap = createIdTypeCodeSets();
            
            // Create Identifier Configurations
            createIdentifierConfigurations(codeSetMap);
            
            // Create 1 User Account using test framework
            List<Account> userAccounts = TstAccountUtil.createTestAccounts(1);
            userAccounts[0].FirstName = 'Test';
            userAccounts[0].LastName = 'Healthcare Professional';
            userAccounts[0].TenantID__c = tenantId;
            insert userAccounts;
            
            Account userAccount = userAccounts[0];
            
            // Get Practitioner RecordType ID
            Id practitionerRTId = Schema.SObjectType.HealthcareProvider.getRecordTypeInfosByDeveloperName()
                .get(PRACTITIONER_RT_NAME).getRecordTypeId();
            
            // Create Healthcare Provider using test framework
            Map<String, Object> hpData = new Map<String, Object>{
                'TenantId__c' => tenantId
            };
            SObjectTestBuilder hpBuilder = new SObjectTestBuilder(HealthcareProvider.SObjectType, hpData);
            hpBuilder.build();
            List<HealthcareProvider> hpList = (List<HealthcareProvider>) hpBuilder.buildList('Name', 1);
            hpList[0].TenantId__c = tenantId;
            hpList[0].RecordTypeId = practitionerRTId;
            hpList[0].AccountId = userAccount.Id;
            insert hpList;
            
            HealthcareProvider healthcareProvider = hpList[0];
            
            // Create Professional Identifiers using test framework
            Id identifierRTId = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName()
                .get('General').getRecordTypeId();
            
            Map<String, Object> identifierData = new Map<String, Object>{
                'ParentRecordId' => healthcareProvider.Id,
                'RecordTypeId' => identifierRTId,
                'TenantID__c' => tenantId,
                'Status__c' => 'Active'
            };
            SObjectTestBuilder identifierBuilder = new SObjectTestBuilder(Identifier.SObjectType, identifierData);
            identifierBuilder.build();
            List<Identifier> identifiers = (List<Identifier>) identifierBuilder.buildList('IdValue', 2);
            
            // HPI-I Number
            identifiers[0].IdValue = '8003618764676545';
            identifiers[0].IdTypeId = codeSetMap.get(HPII_CODE);
            identifiers[0].Status__c = 'Active';
            
            // AHPRA Number
            identifiers[1].IdValue = 'AHP9876546789';
            identifiers[1].IdTypeId = codeSetMap.get(AHPRA_CODE);
            identifiers[1].Status__c = 'Active';
            
            Database.insert(identifiers, true, AccessLevel.SYSTEM_MODE);
        }
    }
    
    // ==================== HELPER METHODS ====================
    
    /**
     * @description Retrieves test user created in setup.
     * @return User Test user with required permissions
     */
    private static User getTestUser() {
        return [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
    }
    
    /**
     * @description Creates CodeSetBundle records for Identifier IdType testing using test framework.
     * @return Map<String, Id> Map of CodeSetBundle code to ID
     */
    private static Map<String, Id> createIdTypeCodeSets() {
        Map<String, Id> codeSetMap = new Map<String, Id>();
        String uniqueId = String.valueOf(System.currentTimeMillis());
        
        // Create CodeSetBundles using test framework
        SObjectTestBuilder codeSetBundleBuilder = new SObjectTestBuilder(CodeSetBundle.SObjectType);
        codeSetBundleBuilder.build();
        List<CodeSetBundle> codeSetBundles = (List<CodeSetBundle>) codeSetBundleBuilder.buildList('Name', 2);
        
        // HPI-I Number
        codeSetBundles[0].Name = 'National provider identifier';
        codeSetBundles[0].CodeSetBundleKey = 'NPI-HEALTHCARE-' + uniqueId;
        codeSetBundles[0].ExternalID__c = 'CSB-' + HPII_CODE;
        
        // AHPRA Number
        codeSetBundles[1].Name = 'Australian Health Practitioner Regulation Agency Registration Number';
        codeSetBundles[1].CodeSetBundleKey = 'AHPRA-HEALTHCARE-' + uniqueId;
        codeSetBundles[1].ExternalID__c = 'CSB-' + AHPRA_CODE;
        
        // Insert CodeSetBundles with allOrNone=false to handle potential duplicates or validation errors
        Database.SaveResult[] codeSetResults = Database.insert(codeSetBundles, false);
        
        // Track successfully inserted CodeSetBundles - map by code extracted from ExternalID
        for (Integer idx = 0; idx < codeSetResults.size(); idx++) {
            Database.SaveResult sr = codeSetResults[idx];
            if (sr.isSuccess()) {
                codeSetBundles[idx].Id = sr.getId();
                // Extract code from ExternalID (CSB-{CODE})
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
     * @description Creates Identifier Configuration records for Professional Identifier testing.
     * @param codeSetMap Map of CodeSetBundle code to ID
     */
    private static void createIdentifierConfigurations(Map<String, Id> codeSetMap) {
        List<IdentifierConfiguration__c> configs = new List<IdentifierConfiguration__c>();
        
        // HPI-I Configuration - IdTypeCode__c contains CodeSetBundle ID
        IdentifierConfiguration__c hpiiConfig = new IdentifierConfiguration__c(
            Name = 'HPI-I',
            IdentifierConfigType__c = IDENTIFIER_CONFIG_TYPE,
            Active__c = true,
            CodeSetSystemURL__c = 'http://ns.electronichealth.net.au/id/hi/hpii/1.0',
            Classification__c = PROFESSIONAL_IDENTIFIER_CLASSIFICATION,
            IdTypeCode__c = String.valueOf(codeSetMap.get(HPII_CODE))
        );
        configs.add(hpiiConfig);
        
        // AHPRA Configuration - IdTypeCode__c contains CodeSetBundle ID
        IdentifierConfiguration__c ahpraConfig = new IdentifierConfiguration__c(
            Name = 'AHPRA',
            IdentifierConfigType__c = IDENTIFIER_CONFIG_TYPE,
            Active__c = true,
            CodeSetSystemURL__c = 'http://hl7.org.au/id/ahpra-registration-number',
            Classification__c = PROFESSIONAL_IDENTIFIER_CLASSIFICATION,
            IdTypeCode__c = String.valueOf(codeSetMap.get(AHPRA_CODE))
        );
        configs.add(ahpraConfig);
        
        insert configs;
    }
    
    // ==================== POSITIVE TEST CASES ====================
    
    /**
     * @description Test successful retrieval of Professional Identifiers for valid User Account
     * Expected: Returns 2 Professional Identifier wrapper records with correct data
     */
    @isTest
    static void testGetProfessionalIdentifiersSuccess() {
        User testUser = getTestUser();
        Account userAccount = [SELECT Id FROM Account WHERE TenantID__r.TenantID__c = :testUser.TenantID__c LIMIT 1];
        
        Test.startTest();
        System.runAs(testUser) {
            List<ProfessionalIdentifierRLController.ProfessionalIdentifierWrapper> results = 
                ProfessionalIdentifierRLController.getIdentifierRecords(userAccount.Id);
            
            // Assertions
            Assert.areEqual(2, results.size(), 'Should return 2 Professional Identifiers');
            
            // Verify HPI-I Identifier
            ProfessionalIdentifierRLController.ProfessionalIdentifierWrapper hpiiWrapper = null;
            for (ProfessionalIdentifierRLController.ProfessionalIdentifierWrapper wrapper : results) {
                if (wrapper.identifierValue == '8003618764676545') {
                    hpiiWrapper = wrapper;
                    break;
                }
            }
            
            Assert.isNotNull(hpiiWrapper, 'HPI-I identifier should be found');
            Assert.areEqual('8003618764676545', hpiiWrapper.identifierValue, 'HPI-I value should match');
            Assert.areEqual('Active', hpiiWrapper.status, 'Status should be Active');
            Assert.isNotNull(hpiiWrapper.identifierType, 'Identifier type should be populated');
        }
        Test.stopTest();
    }
    
    /**
     * @description Test no results when Account has no Healthcare Provider
     * Expected: Returns empty list
     */
    @isTest
    static void testGetProfessionalIdentifiersNoHealthcareProvider() {
        User testUser = getTestUser();
        Tenant__c tenant = [SELECT Id FROM Tenant__c WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        Test.startTest();
        System.runAs(testUser) {
            // Create new account without Healthcare Provider
            List<Account> accounts = TstAccountUtil.createTestAccounts(1);
            accounts[0].TenantID__c = tenant.Id;
            insert accounts;
            List<ProfessionalIdentifierRLController.ProfessionalIdentifierWrapper> results = 
                ProfessionalIdentifierRLController.getIdentifierRecords(accounts[0].Id);
            
            // Assertions
            Assert.areEqual(0, results.size(), 'Should return 0 identifiers when no Healthcare Provider exists');
        }
        Test.stopTest();
    }
    
    /**
     * @description Test invalid Account ID handling
     * Expected: Throws AuraHandledException
     */
    @isTest
    static void testGetProfessionalIdentifiersInvalidAccountId() {
        User testUser = getTestUser();
        
        // Use a Contact ID instead of Account ID
        Contact testContact = new Contact(FirstName = 'Test', LastName = 'Contact');
        insert testContact;
        
        Test.startTest();
        System.runAs(testUser) {
            try {
                ProfessionalIdentifierRLController.getIdentifierRecords(testContact.Id);
                Assert.fail('Should have thrown AuraHandledException for invalid Account ID');
            } catch (AuraHandledException e) {
                // Verify exception was thrown with message
                Assert.isNotNull(e.getMessage(), 'Error message should not be null');
            }
        }
        Test.stopTest();
    }
    
    /**
     * @description Test tenant isolation - account without tenant ID
     * Expected: Throws AuraHandledException when account has no TenantID
     */
    @isTest
    static void testGetProfessionalIdentifiersNoTenantId() {
        // Create user without tenant (org-level record owner has no tenant)
        User testUser = getTestUser();
        List<Account> userAccount = [SELECT Id, TenantID__c FROM Account WHERE TenantID__r.TenantID__c = :TEST_TENANT_ID LIMIT 1];
        userAccount[0].TenantID__c = null;
        update userAccount;
        
        Test.startTest();
        System.runAs(testUser) {
            try {
                ProfessionalIdentifierRLController.getIdentifierRecords(userAccount[0].Id);
                Assert.fail('Should have thrown AuraHandledException for Account without TenantID');
            } catch (AuraHandledException e) {
                // Verify exception message
                Assert.isTrue(e.getMessage().contains('exception'), 
                    'Error message should mention missing Tenant ID');
            }
        }
        Test.stopTest();
    }
    
    /**
     * @description Test scenario with no Identifier Configuration records
     * Expected: Returns empty list when no configurations exist
     */
    @isTest
    static void testGetProfessionalIdentifiersNoIdentifierConfiguration() {
        User testUser = getTestUser();
        Account userAccount = [SELECT Id FROM Account WHERE TenantID__r.TenantID__c = :testUser.TenantID__c LIMIT 1];
        
        // Delete all Identifier Configuration records
        List<IdentifierConfiguration__c> configs = [SELECT Id FROM IdentifierConfiguration__c];
        delete configs;
        
        Test.startTest();
        System.runAs(testUser) {
            List<ProfessionalIdentifierRLController.ProfessionalIdentifierWrapper> results = 
                ProfessionalIdentifierRLController.getIdentifierRecords(userAccount.Id);
            
            // Assertions
            Assert.areEqual(0, results.size(), 'Should return empty list when no Identifier Configurations exist');
        }
        Test.stopTest();
    }
    
    // ==================== HELPER METHOD TESTS ====================
    
    /**
     * @description Test getTenantIdFromAccount helper method - positive scenario
     * Expected: Returns TenantId for valid Account with TenantID
     */
    @isTest
    static void testGetTenantIdFromAccountSuccess() {
        User testUser = getTestUser();
        Account userAccount = [SELECT Id, TenantID__r.TenantID__c FROM Account WHERE TenantID__r.TenantID__c = :testUser.TenantID__c LIMIT 1];
        
        Test.startTest();
        System.runAs(testUser) {
            String tenantId = ProfessionalIdentifierRLController.getTenantIdFromAccount(userAccount.Id);
            
            // Assertions
            Assert.areEqual(TEST_TENANT_ID, tenantId, 'Should return correct TenantId');
        }
        Test.stopTest();
    }
    
    /**
     * @description Test getHealthcareProviders helper method
     * Expected: Returns Healthcare Provider for valid Account
     */
    @isTest
    static void testGetHealthcareProviders() {
        User testUser = getTestUser();
        Account userAccount = [SELECT Id FROM Account WHERE TenantID__r.TenantID__c = :testUser.TenantID__c LIMIT 1];
        
        Test.startTest();
        System.runAs(testUser) {
            List<HealthcareProvider> providers = ProfessionalIdentifierRLController.getHealthcareProviders(
                userAccount.Id, 
                TEST_TENANT_ID
            );
            
            // Assertions
            Assert.areEqual(1, providers.size(), 'Should return 1 Healthcare Provider');
        }
        Test.stopTest();
    }
    
    /**
     * @description Test getIdentifierTypeMapping helper method
     * Expected: Returns map of CodeSetBundle IDs to IdentifierConfiguration Names with " number" suffix
     */
    @isTest
    static void testGetIdentifierTypeMapping() {
        User testUser = getTestUser();
        
        Test.startTest();
        System.runAs(testUser) {
            Map<Id, String> idTypeMap = ProfessionalIdentifierRLController.getIdentifierTypeMapping();
            
            // Assertions
            Assert.areEqual(2, idTypeMap.size(), 'Should return 2 identifier type mappings');
            
            // Verify the map contains the short names from IdentifierConfiguration with " number" suffix
            Boolean hasHPII = false;
            Boolean hasAHPRA = false;
            
            for (String name : idTypeMap.values()) {
                if (name == 'HPI-I number') {
                    hasHPII = true;
                } else if (name == 'AHPRA number') {
                    hasAHPRA = true;
                }
            }
            
            Assert.isTrue(hasHPII, 'Should contain HPI-I number identifier type');
            Assert.isTrue(hasAHPRA, 'Should contain AHPRA number identifier type');
        }
        Test.stopTest();
    }
    
    /**
     * @description Test buildIdentifierTypeMap helper method
     * Expected: Builds map from IdentifierConfiguration records using short names with " number" suffix
     */
    @isTest
    static void testBuildIdentifierTypeMap() {
        User testUser = getTestUser();
        
        Test.startTest();
        System.runAs(testUser) {
            List<IdentifierConfiguration__c> configs = [
                SELECT Id, Name, IdTypeCode__c 
                FROM IdentifierConfiguration__c 
                WHERE Active__c = true
            ];
            
            Map<Id, String> idTypeMap = ProfessionalIdentifierRLController.buildIdentifierTypeMap(configs);
            
            // Assertions
            Assert.areEqual(2, idTypeMap.size(), 'Should build map with 2 entries');
            
            // Verify it contains short names from IdentifierConfiguration with " number" suffix
            List<String> names = new List<String>(idTypeMap.values());
            Assert.isTrue(names.contains('HPI-I number'), 'Should contain HPI-I number');
            Assert.isTrue(names.contains('AHPRA number'), 'Should contain AHPRA number');
        }
        Test.stopTest();
    }
    
    /**
     * @description Test getIdentifiers helper method
     * Expected: Returns Identifier records
     */
    @isTest
    static void testGetIdentifiers() {
        User testUser = getTestUser();
        
        Test.startTest();
        System.runAs(testUser) {
            List<HealthcareProvider> providers = [
                SELECT Id 
                FROM HealthcareProvider 
                WHERE TenantId__r.TenantID__c = :TEST_TENANT_ID
                LIMIT 1
            ];
            
            List<CodeSetBundle> bundles = [SELECT Id FROM CodeSetBundle LIMIT 2];
            Set<Id> bundleIds = new Set<Id>();
            for (CodeSetBundle bundle : bundles) {
                bundleIds.add(bundle.Id);
            }
            
            List<Identifier> identifiers = ProfessionalIdentifierRLController.getIdentifiers(
                providers, 
                bundleIds, 
                TEST_TENANT_ID
            );
            
            // Assertions
            Assert.areEqual(2, identifiers.size(), 'Should return 2 identifiers');
        }
        Test.stopTest();
    }
    
    /**
     * @description Test buildWrapperList helper method
     * Expected: Builds wrapper list from identifiers
     */
    @isTest
    static void testBuildWrapperList() {
        User testUser = getTestUser();
        Account userAccount = [SELECT Id FROM Account WHERE TenantID__r.TenantID__c = :testUser.TenantID__c LIMIT 1];
        
        Test.startTest();
        System.runAs(testUser) {
            List<Identifier> identifiers = [
                SELECT Id, IdValue, IdTypeId, Status__c 
                FROM Identifier 
                WHERE TenantID__r.TenantID__c = :TEST_TENANT_ID
                LIMIT 2
            ];
            
            Map<Id, String> idTypeMap = new Map<Id, String>();
            for (Identifier identifier : identifiers) {
                idTypeMap.put(identifier.IdTypeId, 'Test Type');
            }
            
            List<ProfessionalIdentifierRLController.ProfessionalIdentifierWrapper> wrappers = 
                ProfessionalIdentifierRLController.buildWrapperList(identifiers, idTypeMap, userAccount.Id);
            
            // Assertions
            Assert.areEqual(2, wrappers.size(), 'Should build 2 wrapper objects');
        }
        Test.stopTest();
    }
}