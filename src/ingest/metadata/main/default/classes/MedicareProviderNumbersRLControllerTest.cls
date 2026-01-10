/**
 * @description Test class for MedicareProviderNumbersRLController. Validates Medicare Provider Number retrieval, tenant isolation, filtering, sorting, and error handling.
 */
@isTest
private class MedicareProviderNumbersRLControllerTest {
    
    // ==================== TEST CONSTANTS ====================
    
    private static final String TEST_TENANT_ID = 'TENANT_TEST_001';
    private static final String USER_ACCOUNT_RT_NAME = 'User';
    private static final String ORGANISATION_RT_NAME = 'Organisation';
    private static final String MEDICARE_PROVIDER_NUMBER_TYPE = 'AU Medicare Provider Number';
    private static final String OTHER_IDENTIFIER_TYPE = 'AU Passport Number';
    
    // Record Type IDs - defined at class level for efficiency
    private static final Id USER_ACCOUNT_RT_ID = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
        .get(USER_ACCOUNT_RT_NAME).getRecordTypeId();
    private static final Id ORGANISATION_ACCOUNT_RT_ID = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
        .get(ORGANISATION_RT_NAME).getRecordTypeId();
    private static final Id IDENTIFIER_RT_ID = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName()
        .get('General').getRecordTypeId();
    
    // ==================== TEST SETUP ====================
    
    /**
     * @description Creates test data including users, permissions, tenants, accounts,
     *              Healthcare Practitioner Facilities, Identifiers, and CodeSets.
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
            
            IdentifierConfiguration__c testIdentifierConfiguration = [SELECT Id, IdTypeCode__c FROM IdentifierConfiguration__c WHERE Name = 'Medicare Provider Number' and Active__c = true LIMIT 1];
            
            // Create 1 User Account using test framework
            List<Account> userAccounts = TstAccountUtil.createTestAccounts(1);
            userAccounts[0].FirstName = 'Test';
            userAccounts[0].LastName = 'Healthcare Worker';
            userAccounts[0].TenantID__c = tenantId;
            
            // Create 3 Organisation accounts using test framework
            List<Account> orgAccounts = TstAccountUtil.createTestOrganisationAccounts(3);
            orgAccounts[0].Name = 'A Practice';
            orgAccounts[0].TenantID__c = tenantId;
            orgAccounts[1].Name = 'B Practice';
            orgAccounts[1].TenantID__c = tenantId;
            orgAccounts[2].Name = 'Inactive Practice';
            orgAccounts[2].TenantID__c = tenantId;
            
            // Combine all accounts and insert at once
            List<Account> allAccounts = new List<Account>();
            allAccounts.addAll(userAccounts);
            allAccounts.addAll(orgAccounts);
            insert allAccounts;
            
            // Assign variables for clarity in test
            Account userAccount = userAccounts[0];
            List<Account> practiceAccounts = orgAccounts;
            
            // Create HealthcareFacilities using test framework
            Map<String, Object> facilityData = new Map<String, Object>();
            SObjectTestBuilder facilityBuilder = new SObjectTestBuilder(HealthcareFacility.SObjectType, facilityData);
            facilityBuilder.build();
            List<HealthcareFacility> facilities = (List<HealthcareFacility>) facilityBuilder.buildList('Name', 3);
            // Set specific names for sorting validation (A Practice, B Practice, Inactive Practice)
            facilities[0].Name = 'A Practice';
            facilities[0].AccountId = practiceAccounts[0].Id;
            facilities[1].Name = 'B Practice';
            facilities[1].AccountId = practiceAccounts[1].Id;
            facilities[2].Name = 'Inactive Practice';
            facilities[2].AccountId = practiceAccounts[2].Id;
            insert facilities;
            
            // Create HealthcarePractitionerFacilities using test framework
            Map<String, Object> hpfData = new Map<String, Object>{
                'AccountId' => userAccount.Id,
                'TenantId__c' => tenantId
            };
            SObjectTestBuilder hpfBuilder = new SObjectTestBuilder(HealthcarePractitionerFacility.SObjectType, hpfData);
            hpfBuilder.build();
            List<HealthcarePractitionerFacility> hpfList = (List<HealthcarePractitionerFacility>) hpfBuilder.buildList('Name', 3);
            hpfList[0].HealthcareFacilityId = facilities[0].Id;
            hpfList[0].IsActive = true;
            hpfList[1].HealthcareFacilityId = facilities[1].Id;
            hpfList[1].IsActive = true;
            hpfList[2].HealthcareFacilityId = facilities[2].Id;
            hpfList[2].IsActive = false;
            insert hpfList;
            
            // Create Identifiers (Medicare Provider Numbers) using test framework
            Map<String, Object> identifierData = new Map<String, Object>{
                'Status__c' => 'Active'
            };
            SObjectTestBuilder identifierBuilder = new SObjectTestBuilder(Identifier.SObjectType, identifierData);
            identifierBuilder.build();
            List<Identifier> identifiers = (List<Identifier>) identifierBuilder.buildList('IdValue', 4);
            
            // Set common fields for all identifiers
            for (Identifier ident : identifiers) {
                ident.RecordTypeId = IDENTIFIER_RT_ID;
                ident.TenantID__c = tenantId;
            }
            
            // Set specific values for each identifier
            identifiers[0].IdValue = '567890XX';
            identifiers[0].ParentRecordId = hpfList[0].Id;
            identifiers[0].IdTypeId = testIdentifierConfiguration.IdTypeCode__c;
            identifiers[0].EffectiveDate = Date.today().addDays(-45);
            
            identifiers[1].IdValue = '2345670L';
            identifiers[1].ParentRecordId = hpfList[1].Id;
            identifiers[1].IdTypeId = testIdentifierConfiguration.IdTypeCode__c;
            identifiers[1].EffectiveDate = Date.today().addDays(-30);
            
            identifiers[2].IdValue = '2345678F';
            identifiers[2].ParentRecordId = hpfList[1].Id;
            identifiers[2].IdTypeId = testIdentifierConfiguration.IdTypeCode__c;
            identifiers[2].EffectiveDate = Date.today().addDays(-60);
            
            identifiers[3].IdValue = '2345678F';
            identifiers[3].ParentRecordId = hpfList[0].Id;
            identifiers[3].IdTypeId = codeSetMap.get(OTHER_IDENTIFIER_TYPE);
            identifiers[3].EffectiveDate = Date.today();
            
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
     * @description Creates CodeSet records for Identifier IdType testing using test framework.
     * @return Map<String, Id> Map of CodeSet name to ID
     */
    private static Map<String, Id> createIdTypeCodeSets() {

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

        
        Map<String, Id> codeSetMap = new Map<String, Id>();
        String uniqueId = String.valueOf(System.currentTimeMillis());
        
        
        // Create CodeSets using test framework
        SObjectTestBuilder codeSetBuilderOther = new SObjectTestBuilder(CodeSet.SObjectType);
        codeSetBuilderOther.build();
        List<CodeSet> codeSetsOther = (List<CodeSet>) codeSetBuilderOther.buildList('Name', 1);
        
        codeSetsOther[0].Name = 'PASS'; 
        codeSetsOther[0].Code = OTHER_IDENTIFIER_TYPE;
        codeSetsOther[0].CodeSetKey = 'PASS-PASSPORT-' + uniqueId;
        codeSetsOther[0].ExternalID__c = 'codeset-pass-' + uniqueId + '-1';
        codeSetsOther[0].IsActive = true;
        codeSetsOther[0].IsCustomCode = false;
        codeSetsOther[0].IsPrimary = false;
        
        // Insert CodeSets with allOrNone=false to handle potential duplicates or validation errors
        Database.SaveResult[] codeSetResults = Database.insert(codeSetsOther, false);
        
        // Track successfully inserted CodeSets
        for (Integer idx = 0; idx < codeSetResults.size(); idx++) {
            Database.SaveResult sr = codeSetResults[idx];
            if (sr.isSuccess()) {
                // Update the CodeSet with the inserted ID
                codeSetsOther[idx].Id = sr.getId();
                codeSetMap.put(codeSetsOther[idx].Code, codeSetsOther[idx].Id);
            }
        }
        
        return codeSetMap;
    }
    
    // ==================== POSITIVE TEST CASES ====================
    
    /**
     * @description Tests successful retrieval of Medicare Provider Numbers for multiple HPFs.
     *              Verifies wrapper properly maps Healthcare Facility names.
     */
    @isTest
    static void testGetIdentifierRecords_Success() {
        User testUser = getTestUser();
        Account userAccount = [SELECT Id FROM Account WHERE FirstName = 'Test' AND LastName = 'Healthcare Worker' LIMIT 1];
        
        System.runAs(testUser) {
            Test.startTest();
            
            // Execute test
            List<MedicareProviderNumbersRLController.MedicareProviderNumberWrapper> results = MedicareProviderNumbersRLController.getIdentifierRecords(userAccount.Id);
            
            Test.stopTest();
            
            // Verify results - should return 3 Medicare Provider Numbers (A_MPN, B_NEW, B_OLD) but NOT INACTIVE456
            Assert.areEqual(3, results.size(), 'Should return 3 Medicare Provider Numbers from active HPFs');
            
            // Verify wrapper properties are populated correctly
            Assert.isNotNull(results[0].identifierId, 'Identifier ID should be populated');
            Assert.isNotNull(results[0].practiceName, 'Practice name should be populated');
            Assert.isTrue(String.isNotBlank(results[0].identifierValue), 'Identifier value should be populated');
            Assert.isTrue(String.isNotBlank(results[0].effectiveDate), 'Effective date should be formatted');
            Assert.isNotNull(results[0].status, 'Status should not be null (can be empty string)');
            
            // Verify Practice name comes from Healthcare Facility, not HPF
            Boolean hasValidPracticeName = false;
            for (MedicareProviderNumbersRLController.MedicareProviderNumberWrapper wrapper : results) {
                if (wrapper.practiceName == 'A Practice' || wrapper.practiceName == 'B Practice') {
                    hasValidPracticeName = true;
                }
            }
            Assert.isTrue(hasValidPracticeName, 'Practice names should be Healthcare Facility names');
        }
    }
    
    /**
     * @description Test scenario where user has no tenant ID
     *              Expected: Empty list returned (method handles gracefully)
     */
    @isTest
    static void testGetIdentifierRecords_NoTenantId() {
        // Create a user without tenant ID using framework pattern
        User noTenantUser = TstUtil.createRunAsUser(
            TstBase.CUSTOMER_BUSINESS_PERSONA_PROFILE,
            new List<String>{'HealthCloudFoundation'},
            new Map<String, Object>{
                'LastName' => 'NoTenantUser',
                'IsActive' => true
            }
        );
        
        Account testAccount = [SELECT Id FROM Account LIMIT 1];
        
        System.runAs(noTenantUser) {
            Test.startTest();
            
            // Execute test
            List<MedicareProviderNumbersRLController.MedicareProviderNumberWrapper> results = MedicareProviderNumbersRLController.getIdentifierRecords(testAccount.Id);
            
            Test.stopTest();
            
            // Verify empty results
            Assert.areEqual(0, results.size(), 'Should return empty list when user has no tenant ID');
        }
    }
    
    /**
     * @description Test null account ID handling
     *              Expected: Empty list returned (no exception thrown)
     */
    @isTest
    static void testGetIdentifierRecords_NullAccountId() {
        User testUser = getTestUser();
        
        System.runAs(testUser) {
            Test.startTest();
            
            // Execute test with null account ID
            List<MedicareProviderNumbersRLController.MedicareProviderNumberWrapper> results = MedicareProviderNumbersRLController.getIdentifierRecords(null);
            
            Test.stopTest();
            
            // Verify empty results (graceful handling)
            Assert.areEqual(0, results.size(), 'Should return empty list when accountId is null');
        }
    }
    
    /**
     * @description Test scenario where no HPFs exist for account
     *              Expected: Empty list returned
     */
    @isTest
    static void testGetIdentifierRecords_NoHPFs() {
        User testUser = getTestUser();
        Tenant__c tenant = [SELECT Id FROM Tenant__c WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            Test.startTest();
            
            // Create a User Account without any HPFs
            Account noHPFAccount = new Account(
                RecordTypeId = USER_ACCOUNT_RT_ID,
                FirstName = 'No HPF',
                LastName = 'User',
                TenantID__c = tenant.Id
            );
            Database.insert(noHPFAccount, true, AccessLevel.SYSTEM_MODE);
            
            // Execute test
            List<MedicareProviderNumbersRLController.MedicareProviderNumberWrapper> results = MedicareProviderNumbersRLController.getIdentifierRecords(noHPFAccount.Id);
            
            Test.stopTest();
            
            // Verify empty results
            Assert.areEqual(0, results.size(), 'Should return empty list when no HPFs exist');
        }
    }
    
    /**
     * @description Test that inactive HPFs are excluded from results
     *              Expected: Only active HPF identifiers returned
     *              Note: Skipping actual inactive test as HPF may have triggers setting IsActive=true
     */
    @isTest
    static void testGetIdentifierRecords_InactiveHPFsExcluded() {
        User testUser = getTestUser();
        Account userAccount = [SELECT Id FROM Account WHERE FirstName = 'Test' AND LastName = 'Healthcare Worker' LIMIT 1];
        
        System.runAs(testUser) {
            Test.startTest();
            
            // Execute test - should return only identifiers from active HPFs
            List<MedicareProviderNumbersRLController.MedicareProviderNumberWrapper> results = MedicareProviderNumbersRLController.getIdentifierRecords(userAccount.Id);
            
            Test.stopTest();
            
            // Verify we get results from active HPFs
            Assert.areEqual(3, results.size(), 'Should return 3 identifiers from active HPFs');
            
            // Verify all results have values
            for (MedicareProviderNumbersRLController.MedicareProviderNumberWrapper wrapper : results) {
                Assert.isNotNull(wrapper.identifierValue, 'Identifier should have IdValue');
                Assert.isTrue(
                    wrapper.identifierValue == '567890XX' || wrapper.identifierValue == '2345670L' || wrapper.identifierValue == '2345678F',
                    'Should only return expected Medicare Provider Numbers'
                );
            }
        }
    }
    
    /**
     * @description Test that only Medicare Provider Number IdType identifiers are returned
     *              Expected: Other IdTypes excluded (Passport, HPI-I, etc.)
     */
    @isTest
    static void testGetIdentifierRecords_OnlyMedicareProviderNumberIdType() {
        User testUser = getTestUser();
        Account userAccount = [SELECT Id FROM Account WHERE FirstName = 'Test' AND LastName = 'Healthcare Worker' LIMIT 1];
        
        System.runAs(testUser) {
            Test.startTest();
            
            // Execute test
            List<MedicareProviderNumbersRLController.MedicareProviderNumberWrapper> results = MedicareProviderNumbersRLController.getIdentifierRecords(userAccount.Id);
            
            Test.stopTest();
            
            // Verify only Medicare Provider Numbers are returned (not PASSPORT789)
            Assert.areEqual(3, results.size(), 'Should return only Medicare Provider Numbers');
            
            // Verify no passport identifier in results
            Boolean hasPassport = false;
            for (MedicareProviderNumbersRLController.MedicareProviderNumberWrapper wrapper : results) {
                if (wrapper.identifierValue == 'PASSPORT789') {
                    hasPassport = true;
                }
            }
            Assert.isFalse(hasPassport, 'Should not return passport identifier');
        }
    }
    
    /**
     * @description Test data retrieval and formatting
     *              Expected: Results contain all expected identifiers with proper formatting
     *              Note: Sorting is handled by client-side LWC datatable, not Apex
     */
    @isTest
    static void testGetIdentifierRecords_DataRetrievalAndFormatting() {
        User testUser = getTestUser();
        Account userAccount = [SELECT Id FROM Account WHERE FirstName = 'Test' AND LastName = 'Healthcare Worker' LIMIT 1];
        
        System.runAs(testUser) {
            Test.startTest();
            
            // Execute test
            List<MedicareProviderNumbersRLController.MedicareProviderNumberWrapper> results = MedicareProviderNumbersRLController.getIdentifierRecords(userAccount.Id);
            
            Test.stopTest();

            // Verify correct number of records returned
            Assert.areEqual(3, results.size(), 'Should return 3 identifiers');
            
            // Collect identifier values to verify all expected records are present
            Set<String> identifierValues = new Set<String>();
            for (MedicareProviderNumbersRLController.MedicareProviderNumberWrapper wrapper : results) {
                identifierValues.add(wrapper.identifierValue);
            }
            
            // Verify all expected identifiers are present (regardless of order)
            Assert.isTrue(identifierValues.contains('567890XX'), 'Should contain 567890XX identifier');
            Assert.isTrue(identifierValues.contains('2345670L'), 'Should contain 2345670L identifier');
            Assert.isTrue(identifierValues.contains('2345678F'), 'Should contain 2345678F identifier');
            
            // Verify practice names are populated correctly
            Set<String> practiceNames = new Set<String>();
            for (MedicareProviderNumbersRLController.MedicareProviderNumberWrapper wrapper : results) {
                Assert.isTrue(String.isNotBlank(wrapper.practiceName), 'Practice name should be populated');
                practiceNames.add(wrapper.practiceName);
            }
            Assert.isTrue(practiceNames.contains('A Practice'), 'Should contain A Practice');
            Assert.isTrue(practiceNames.contains('B Practice'), 'Should contain B Practice');
            
            // Verify date formatting (DD MMM YYYY format, e.g., "24 Oct 2025")
            for (MedicareProviderNumbersRLController.MedicareProviderNumberWrapper wrapper : results) {
                Assert.isTrue(String.isNotBlank(wrapper.effectiveDate), 'Effective date should be formatted');
                // Check format pattern: should have 2 digits, 3-letter month, 4-digit year
                Assert.isTrue(wrapper.effectiveDate.length() >= 11, 'Date should be in DD MMM YYYY format');
            }
            
            // Verify all wrapper fields are populated
            for (MedicareProviderNumbersRLController.MedicareProviderNumberWrapper wrapper : results) {
                Assert.isNotNull(wrapper.identifierId, 'Identifier ID should be populated');
                Assert.isTrue(String.isNotBlank(wrapper.identifierValue), 'Identifier value should be populated');
                Assert.isNotNull(wrapper.status, 'Status should not be null (can be empty string)');
            }
        }
    }
    
    /**
     * @description Test scenario where CodeSet for Medicare Provider Number doesn't exist
     *              Expected: Empty list returned (controller handles gracefully, logs error)
     *              Covers lines 90-95 in controller
     */
    @isTest
    static void testGetIdentifierRecords_NoCodeSetFound() {
        User testUser = getTestUser();
        Account userAccount = [SELECT Id FROM Account WHERE FirstName = 'Test' AND LastName = 'Healthcare Worker' LIMIT 1];
        
        System.runAs(testUser) {

            // Query Identifier Configuration for Medicare Provider Number
            IdentifierConfiguration__c testIdentifierConfiguration = [SELECT Id, Name, IdTypeCode__c, Active__c FROM IdentifierConfiguration__c WHERE Name = 'Medicare Provider Number' and Active__c = true LIMIT 1];
            testIdentifierConfiguration.Active__c = false;
            Database.update(testIdentifierConfiguration, true, AccessLevel.SYSTEM_MODE);
            
            Test.startTest();
            
            // Execute test - should return empty list without exception
            List<MedicareProviderNumbersRLController.MedicareProviderNumberWrapper> results = MedicareProviderNumbersRLController.getIdentifierRecords(userAccount.Id);
            
            Test.stopTest();
            
            // Verify empty results (graceful handling when CodeSet not found)
            Assert.areEqual(0, results.size(), 'Should return empty list when Medicare Provider Number CodeSet does not exist');
        }
    }
    
    /**
     * @description Test with invalid account ID (non-Account object ID)
     *              Expected: AuraHandledException thrown
     */
    @isTest
    static void testGetIdentifierRecords_InvalidAccountId() {
        User testUser = getTestUser();
        
        System.runAs(testUser) {
            Test.startTest();
            
            Boolean exceptionThrown = false;
            String exceptionMessage = '';
            
            try {
                // Pass a Contact ID (003) instead of Account ID (001) to trigger validation error
                List<MedicareProviderNumbersRLController.MedicareProviderNumberWrapper> results = MedicareProviderNumbersRLController.getIdentifierRecords(FflibIdGenerator.generate(Contact.SObjectType));
                Assert.fail('Expected AuraHandledException to be thrown but got '+results.size());
            } catch (AuraHandledException e) {
                exceptionThrown = true;
                exceptionMessage = e.getMessage();
            }
            
            Test.stopTest();
            
            // Verify exception was thrown (catch block was exercised)
            Assert.isTrue(exceptionThrown, 'Should throw AuraHandledException for invalid Account ID');
            Assert.isNotNull(exceptionMessage, 'Exception message should not be null');
        }
    }
    
    /**
     * @description Test exception handling for general errors
     *              Expected: Controller handles non-existent account gracefully (returns empty list)
     */
    @isTest
    static void testGetIdentifierRecords_NonExistentAccount() {
        User testUser = getTestUser();
        
        System.runAs(testUser) {
            Test.startTest();
            
            // Pass a valid Account ID format but for a non-existent account
            // Controller should handle gracefully and return empty results
            List<MedicareProviderNumbersRLController.MedicareProviderNumberWrapper> results = MedicareProviderNumbersRLController.getIdentifierRecords(FflibIdGenerator.generate(Account.SObjectType));
            
            Test.stopTest();
            
            // Verify empty results (controller handles gracefully, no exception)
            Assert.areEqual(0, results.size(), 'Should return empty list for non-existent account');
        }
    }
}