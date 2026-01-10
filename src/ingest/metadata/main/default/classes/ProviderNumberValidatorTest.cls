/**
 * @description Comprehensive test class for ProviderNumberValidator
 * Tests all validation scenarios including format, checksum, edge cases
 * @group Validation Tests
 * @see ProviderNumberValidator
 */
@isTest
private class ProviderNumberValidatorTest {
    
    private static final String MEDICARE_PROVIDER_TYPE = 'Medicare Provider Number';
    private static final String TEST_TENANT_ID = 'TEST-MPN-001';
    /**
     * @description Test data setup - creates required configuration records
     * Test data setup - creates required configuration records
     * Note: Uses IdentifierServiceTest.createMedicareProviderNumberRequiredRecords() pattern
     */
    @TestSetup
    static void setupTestData() {

        TstAccountUtil.createOrgLevelRecordOwner();
        User orgAdminTenantUser = TstAccountUtil.createUserWithTenantGroupOwner(TEST_TENANT_ID);
        System.runAs(orgAdminTenantUser) {

        
        // Create CodeSet using framework
        Map<String, Object> codeSetData = new Map<String, Object>{
            'Name' => MEDICARE_PROVIDER_TYPE,
            'Code' => 'UPIN',
            'IsActive' => true
        };
        SObjectTestBuilder codeSetBuilder = new SObjectTestBuilder(CodeSet.SObjectType, codeSetData);
        CodeSet testCodeSet = (CodeSet) codeSetBuilder.build().getRecord();
        testCodeSet.SourceSystem = 'http://terminology.hl7.org.au/CodeSystem/v2-0203';
        insert testCodeSet;
        
        // Create CodeSetBundle using framework
        Map<String, Object> codeSetBundleData = new Map<String, Object>{
            'Name' => MEDICARE_PROVIDER_TYPE,
            'ExternalID__c' => 'CSB-http://terminology.hl7.org.au/CodeSystem/v2-0203-UPIN'
        };
        SObjectTestBuilder codeSetBundleBuilder = new SObjectTestBuilder(CodeSetBundle.SObjectType, codeSetBundleData);
        CodeSetBundle testCodeSetBundle = (CodeSetBundle) codeSetBundleBuilder.build().getRecord();
        testCodeSetBundle.CodeSet1Id = testCodeSet.Id;
        insert testCodeSetBundle;
        
        // Create IdentifierConfiguration using framework
        Map<String, Object> identifierConfigurationData = new Map<String, Object>{
            'Name' => MEDICARE_PROVIDER_TYPE,
            'Active__c' => true
        };
        SObjectTestBuilder identifierConfigurationBuilder = new SObjectTestBuilder(IdentifierConfiguration__c.SObjectType, identifierConfigurationData);
        IdentifierConfiguration__c testIdentifierConfiguration = (IdentifierConfiguration__c) identifierConfigurationBuilder.build().getRecord();
        testIdentifierConfiguration.IdTypeCode__c = testCodeSetBundle.Id;
        insert testIdentifierConfiguration;
    }
    }
    
    // ==================== POSITIVE TEST CASES ====================
    
    /**
     * @description Test valid Medicare Provider Numbers
     * TC-V-001 to TC-V-010: Test valid Medicare Provider Numbers
     * Verifies format validation and checksum calculation work correctly
     */
    @isTest
    static void testValidProviderNumbersBasicCases() {

        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID and LastName = 'TestUserRecord' LIMIT 1];
        System.runAs(testUser) {
            // Query once before loop to avoid SOQL limit
            CodeSetBundle codeSetBundle = [SELECT Id FROM CodeSetBundle WHERE Name = :MEDICARE_PROVIDER_TYPE LIMIT 1];
            Id recordTypeId = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName()
                .get('General').getRecordTypeId();
            
            List<String> validNumbers = new List<String>{
                '486674YB',   // Documentation example
                '123456AF',   // Location A (checksum 8→F)
                '1234560T',   // Location 0 (checksum 3→T)
                '123456BT',   // Location B (checksum 3→T)
                '123456YW',   // Location Y (checksum 2→W)
                '000000AK',   // All zeros stem (checksum 5→K)
                '999999AT',   // Maximum numeric stem (checksum 3→T)
                '486674yb',   // Lowercase (should convert)
                '123456yw'    // Mixed case lowercase (should convert to 123456YW)
            };
            
            Test.startTest();
            for(String providerNumber : validNumbers) {
                Identifier testId = createTestIdentifier(providerNumber, codeSetBundle.Id, recordTypeId);
                Boolean result = ProviderNumberValidator.isValidProviderNumber(testId);
                
                System.assertEquals(true, result, 
                    'Provider number should be valid: ' + providerNumber);
                System.assertEquals(0, testId.getErrors().size(),
                    'Should have no errors for valid number: ' + providerNumber);
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test all valid location characters (0-9, A-Y excluding I,O,S,Z)
     * TC-LOC-001 to TC-LOC-032: Test all valid location characters (0-9, A-Y excluding I,O,S,Z)
     * Verifies each location character PLV mapping is correct
     */
    @isTest
    static void testValidLocationCharactersNumeric() {

        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID and LastName = 'TestUserRecord' LIMIT 1];
        System.runAs(testUser) {
            // Query once before loop to avoid SOQL limit
            CodeSetBundle codeSetBundle = [SELECT Id FROM CodeSetBundle WHERE Name = :MEDICARE_PROVIDER_TYPE LIMIT 1];
            Id recordTypeId = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName()
                .get('General').getRecordTypeId();
            
            // Test numeric location characters (0-9)
            List<String> validNumbers = new List<String>{
                '1234560T',   // Location 0 (PLV=0, checksum=3→T)
                '1234561B',   // Location 1 (PLV=1, checksum=9→B)
                '1234562L',   // Location 2 (PLV=2, checksum=4→L)
                '1234563A',   // Location 3 (PLV=3, checksum=10→A)
                '1234564K',   // Location 4 (PLV=4, checksum=5→K)
                '1234565Y',   // Location 5 (PLV=5, checksum=0→Y)
                '1234566J',   // Location 6 (PLV=6, checksum=6→J)
                '1234567X',   // Location 7 (PLV=7, checksum=1→X)
                '1234568H',   // Location 8 (PLV=8, checksum=7→H)
                '1234569W'    // Location 9 (PLV=9, checksum=2→W)
            };
            
            Test.startTest();
            for(String providerNumber : validNumbers) {
                Identifier testId = createTestIdentifier(providerNumber, codeSetBundle.Id, recordTypeId);
                Boolean result = ProviderNumberValidator.isValidProviderNumber(testId);
                
                System.assertEquals(true, result, 
                    'Valid location char should pass: ' + providerNumber);
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test letter location characters (A-Y excluding I,O,S,Z)
     * TC-LOC-011 to TC-LOC-032: Test letter location characters (A-Y excluding I,O,S,Z)
     */
    @isTest
    static void testValidLocationCharactersLetters() {

        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID and LastName = 'TestUserRecord' LIMIT 1];
        System.runAs(testUser) {
            // Query once before loop to avoid SOQL limit
            CodeSetBundle codeSetBundle = [SELECT Id FROM CodeSetBundle WHERE Name = :MEDICARE_PROVIDER_TYPE LIMIT 1];
            Id recordTypeId = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName()
                .get('General').getRecordTypeId();
            
            List<String> validNumbers = new List<String>{
                '123456AF',   // Location A (PLV=10, checksum=8→F)
                '123456BT',   // Location B (PLV=11, checksum=3→T)
                '123456CB',   // Location C (PLV=12, checksum=9→B)
                '123456DL',   // Location D (PLV=13, checksum=4→L)
                '123456EA',   // Location E (PLV=14, checksum=10→A)
                '123456FK',   // Location F (PLV=15, checksum=5→K)
                '123456GY',   // Location G (PLV=16, checksum=0→Y)
                '123456HJ',   // Location H (PLV=17, checksum=6→J)
                '123456JX',   // Location J (PLV=18, checksum=1→X)
                '123456KH',   // Location K (PLV=19, checksum=7→H)
                '123456LW',   // Location L (PLV=20, checksum=2→W)
                '123456MF',   // Location M (PLV=21, checksum=8→F)
                '123456NT',   // Location N (PLV=22, checksum=3→T)
                '123456PB',   // Location P (PLV=23, checksum=9→B)
                '123456QL',   // Location Q (PLV=24, checksum=4→L)
                '123456RA',   // Location R (PLV=25, checksum=10→A)
                '123456TK',   // Location T (PLV=26, checksum=5→K)
                '123456UY',   // Location U (PLV=27, checksum=0→Y)
                '123456VJ',   // Location V (PLV=28, checksum=6→J)
                '123456WX',   // Location W (PLV=29, checksum=1→X)
                '123456XH',   // Location X (PLV=30, checksum=7→H)
                '123456YW'    // Location Y (PLV=31, checksum=2→W)
            };
            
            Test.startTest();
            for(String providerNumber : validNumbers) {
                Identifier testId = createTestIdentifier(providerNumber, codeSetBundle.Id, recordTypeId);
                Boolean result = ProviderNumberValidator.isValidProviderNumber(testId);
                
                System.assertEquals(true, result, 
                    'Valid location char should pass: ' + providerNumber);
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test all check character mappings (checksum 0-10)
     * TC-CHK-000 to TC-CHK-010: Test all check character mappings (checksum 0-10)
     * Verifies CHECKSUM_MAP is correctly configured
     */
    @isTest
    static void testAllCheckCharacterMappings() {

        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID and LastName = 'TestUserRecord' LIMIT 1];
        System.runAs(testUser) {
            // Query once before loop to avoid SOQL limit
            CodeSetBundle codeSetBundle = [SELECT Id FROM CodeSetBundle WHERE Name = :MEDICARE_PROVIDER_TYPE LIMIT 1];
            Id recordTypeId = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName()
                .get('General').getRecordTypeId();
            
            Map<String, String> checksumTestCases = new Map<String, String>{
            '1234565Y' => 'Checksum 0 → Y',
            '1234567X' => 'Checksum 1 → X',
            '1234569W' => 'Checksum 2 → W',
            '1234560T' => 'Checksum 3 → T',
            '1234562L' => 'Checksum 4 → L',
            '1234564K' => 'Checksum 5 → K',
            '123456HJ' => 'Checksum 6 → J',
            '123456KH' => 'Checksum 7 → H',
            '123456MF' => 'Checksum 8 → F',
            '1234561B' => 'Checksum 9 → B',
            '1234563A' => 'Checksum 10 → A'
            };
            
            Test.startTest();
            for(String providerNumber : checksumTestCases.keySet()) {
                Identifier testId = createTestIdentifier(providerNumber, codeSetBundle.Id, recordTypeId);
                Boolean result = ProviderNumberValidator.isValidProviderNumber(testId);
                
                System.assertEquals(true, result, 
                    checksumTestCases.get(providerNumber) + ' failed for: ' + providerNumber);
            }
            Test.stopTest();
        }
    }
    
    // ==================== NEGATIVE TEST CASES - FORMAT VALIDATION ====================
    
    /**
     * @description Test invalid length
     * TC-INV-001 to TC-INV-007: Test invalid length
     * Verifies regex catches length violations
     */
    @isTest
    static void testInvalidFormatLength() {

        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID and LastName = 'TestUserRecord' LIMIT 1];
        System.runAs(testUser) {
            // Query once before loop to avoid SOQL limit
            CodeSetBundle codeSetBundle = [SELECT Id FROM CodeSetBundle WHERE Name = :MEDICARE_PROVIDER_TYPE LIMIT 1];
            Id recordTypeId = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName()
                .get('General').getRecordTypeId();
            
            Map<String, String> invalidCases = new Map<String, String>{
            '48667YB' => 'Too short (5 digits)',
            '4866745YB' => 'Too long (7 digits)',
            '486674Y' => 'Missing check character',
            '486674' => 'Missing location and check',
            '486674YBX' => 'Extra character',
            '48667' => 'Only 5 chars total',
            'YB' => 'Only 2 chars'
            };
            
            Test.startTest();
            for(String invalidNumber : invalidCases.keySet()) {
                Identifier testId = createTestIdentifier(invalidNumber, codeSetBundle.Id, recordTypeId);
                Boolean result = ProviderNumberValidator.isValidProviderNumber(testId);
                
                System.assertEquals(false, result, 
                    'Should fail length validation: ' + invalidCases.get(invalidNumber));
                System.assertEquals(1, testId.getErrors().size(),
                    'Should have error for: ' + invalidNumber);
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test invalid characters in provider stem
     * TC-INV-010 to TC-INV-016: Test invalid characters in provider stem
     * Verifies only digits (0-9) are allowed in positions 1-6
     */
    @isTest
    static void testInvalidFormatProviderStem() {

        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID and LastName = 'TestUserRecord' LIMIT 1];
        System.runAs(testUser) {
            // Query once before loop to avoid SOQL limit
            CodeSetBundle codeSetBundle = [SELECT Id FROM CodeSetBundle WHERE Name = :MEDICARE_PROVIDER_TYPE LIMIT 1];
            Id recordTypeId = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName()
                .get('General').getRecordTypeId();
            
            Map<String, String> invalidCases = new Map<String, String>{
            '48667AYB' => 'Letter in position 6',
            '48A674YB' => 'Letter in position 3',
            'A86674YB' => 'Letter in position 1',
            '486-74YB' => 'Hyphen in stem',
            '486 74YB' => 'Space in stem',
            '486.74YB' => 'Period in stem',
            '48667!YB' => 'Special char in stem'
            };
            
            Test.startTest();
            for(String invalidNumber : invalidCases.keySet()) {
                Identifier testId = createTestIdentifier(invalidNumber, codeSetBundle.Id, recordTypeId);
                Boolean result = ProviderNumberValidator.isValidProviderNumber(testId);
                
                System.assertEquals(false, result, 
                    'Should fail stem validation: ' + invalidCases.get(invalidNumber));
                System.assertEquals(1, testId.getErrors().size(),
                    'Should have error for: ' + invalidNumber);
            }
            Test.stopTest();
        }
    }

    /**
     * @description Test invalid location characters
     * TC-INV-020 to TC-INV-026: Test invalid location characters
     * Verifies I, O, S, Z are excluded from valid location characters
     */
    @isTest
    static void testInvalidFormatLocationCharacter() {

        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID and LastName = 'TestUserRecord' LIMIT 1];
        System.runAs(testUser) {
            // Query once before loop to avoid SOQL limit
            CodeSetBundle codeSetBundle = [SELECT Id FROM CodeSetBundle WHERE Name = :MEDICARE_PROVIDER_TYPE LIMIT 1];
            Id recordTypeId = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName()
                .get('General').getRecordTypeId();
            
            Map<String, String> invalidCases = new Map<String, String>{
            '486674IB' => 'Letter I excluded',
            '486674OB' => 'Letter O excluded',
            '486674SB' => 'Letter S excluded',
            '486674ZB' => 'Letter Z excluded',
            '486674-B' => 'Hyphen in location',
            '486674 B' => 'Space in location',
            '486674!B' => 'Special char in location'
            };
            
            Test.startTest();
            for(String invalidNumber : invalidCases.keySet()) {
                Identifier testId = createTestIdentifier(invalidNumber, codeSetBundle.Id, recordTypeId);
                Boolean result = ProviderNumberValidator.isValidProviderNumber(testId);
                
                System.assertEquals(false, result, 
                    'Should fail location validation: ' + invalidCases.get(invalidNumber));
                System.assertEquals(1, testId.getErrors().size(),
                    'Should have error for: ' + invalidNumber);
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test invalid check characters
     * TC-INV-030 to TC-INV-039: Test invalid check characters
     * Verifies only A,B,F,H,J,K,L,T,W,X,Y are valid check characters
     */
    @isTest
    static void testInvalidFormatCheckCharacter() {

        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID and LastName = 'TestUserRecord' LIMIT 1];
        System.runAs(testUser) {
            // Query once before loop to avoid SOQL limit
            CodeSetBundle codeSetBundle = [SELECT Id FROM CodeSetBundle WHERE Name = :MEDICARE_PROVIDER_TYPE LIMIT 1];
            Id recordTypeId = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName()
                .get('General').getRecordTypeId();
            
            Map<String, String> invalidCases = new Map<String, String>{
            '486674YC' => 'C not valid check',
            '486674YD' => 'D not valid check',
            '486674YE' => 'E not valid check',
            '486674YG' => 'G not valid check',
            '486674YI' => 'I not valid check',
            '486674YZ' => 'Z not valid check',
            '486674Y1' => 'Numeric check char',
            '486674Y-' => 'Hyphen check char',
            '486674Y ' => 'Space check char',
            '486674Y!' => 'Special check char'
            };
            
            Test.startTest();
            for(String invalidNumber : invalidCases.keySet()) {
                Identifier testId = createTestIdentifier(invalidNumber, codeSetBundle.Id, recordTypeId);
                Boolean result = ProviderNumberValidator.isValidProviderNumber(testId);
                
                System.assertEquals(false, result, 
                    'Should fail check char validation: ' + invalidCases.get(invalidNumber));
                System.assertEquals(1, testId.getErrors().size(),
                    'Should have error for: ' + invalidNumber);
            }
            Test.stopTest();
        }
    }
    
    // ==================== NEGATIVE TEST CASES - CHECKSUM VALIDATION ====================
    
    /**
     * @description Test invalid checksum (valid format, wrong check character)
     * TC-CS-001 to TC-CS-010: Test invalid checksum (valid format, wrong check character)
     * Verifies checksum algorithm detects incorrect check characters
     */
    @isTest
    static void testInvalidChecksumWrongCheckCharacter() {

        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID and LastName = 'TestUserRecord' LIMIT 1];
        System.runAs(testUser) {
            // Query once before loop to avoid SOQL limit
            CodeSetBundle codeSetBundle = [SELECT Id FROM CodeSetBundle WHERE Name = :MEDICARE_PROVIDER_TYPE LIMIT 1];
            Id recordTypeId = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName()
                .get('General').getRecordTypeId();
            
            Map<String, String> invalidChecksums = new Map<String, String>{
            '486674YA' => 'Expected B, got A (off by 1)',
            '486674YF' => 'Expected B, got F (off by 2)',
            '486674YH' => 'Expected B, got H',
            '486674YY' => 'Expected B, got Y',
            '123456AY' => 'Expected F, got Y',
            '123456AH' => 'Expected F, got H',
            '123456AB' => 'Expected F, got B',
            '1234560Y' => 'Expected T, got Y',
            '1234560X' => 'Expected T, got X',
            '1234560W' => 'Expected T, got W'
            };
            
            Test.startTest();
            for(String invalidNumber : invalidChecksums.keySet()) {
                Identifier testId = createTestIdentifier(invalidNumber, codeSetBundle.Id, recordTypeId);
                Boolean result = ProviderNumberValidator.isValidProviderNumber(testId);
                
                System.assertEquals(false, result, 
                    'Should fail checksum: ' + invalidChecksums.get(invalidNumber));
                System.assertEquals(1, testId.getErrors().size(),
                    'Should have checksum error for: ' + invalidNumber);
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test checksum failures with different provider numbers
     * TC-CS-020 to TC-CS-025: Test checksum failures with different provider numbers
     * Verifies checksum validation works across various number patterns
     */
    @isTest
    static void testInvalidChecksumTranscriptionErrors() {

        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID and LastName = 'TestUserRecord' LIMIT 1];
        System.runAs(testUser) {
            // Query once before loop to avoid SOQL limit
            CodeSetBundle codeSetBundle = [SELECT Id FROM CodeSetBundle WHERE Name = :MEDICARE_PROVIDER_TYPE LIMIT 1];
            Id recordTypeId = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName()
                .get('General').getRecordTypeId();
            
            Map<String, String> transcriptionErrors = new Map<String, String>{
            '123456BX' => 'Wrong check char for Location B (expected T, got X)',
            '123456YX' => 'Wrong check char for Location Y (expected W, got X)',
            '000000AH' => 'Wrong check char for zeros (expected K, got H)',
            '999999AH' => 'Wrong check char for nines (expected T, got H)',
            '486674YX' => 'Wrong check char for 486674Y (expected B, got X)',
            '1234561W' => 'Wrong check char for Location 1 (expected B, got W)'
            };
            
            Test.startTest();
            for(String invalidNumber : transcriptionErrors.keySet()) {
                Identifier testId = createTestIdentifier(invalidNumber, codeSetBundle.Id, recordTypeId);
                Boolean result = ProviderNumberValidator.isValidProviderNumber(testId);
                
                System.assertEquals(false, result, 
                    'Should detect checksum error: ' + transcriptionErrors.get(invalidNumber));
                System.assertEquals(1, testId.getErrors().size(),
                    'Should have error for: ' + invalidNumber);
            }
            Test.stopTest();
        }
    }
    
    // ==================== EDGE CASES ====================
    
    /**
     * @description Test null, empty, and blank values
     * TC-EDGE-001 to TC-EDGE-003: Test null, empty, and blank values
     * Verifies proper handling of missing data
     */
    @isTest
    static void testEdgeCasesNullAndEmpty() {

        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID and LastName = 'TestUserRecord' LIMIT 1];
        System.runAs(testUser) {
            // Query once before creating identifiers to avoid SOQL limit
            CodeSetBundle codeSetBundle = [SELECT Id FROM CodeSetBundle WHERE Name = :MEDICARE_PROVIDER_TYPE LIMIT 1];
            Id recordTypeId = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName()
                .get('General').getRecordTypeId();
            
            Test.startTest();
            
            // Test null value
            Identifier nullId = createTestIdentifier(null, codeSetBundle.Id, recordTypeId);
            Boolean nullResult = ProviderNumberValidator.isValidProviderNumber(nullId);
            System.assertEquals(false, nullResult, 'Null should be invalid');
            System.assertEquals(1, nullId.getErrors().size(), 'Should have error for null');
            
            // Test empty string
            Identifier emptyId = createTestIdentifier('', codeSetBundle.Id, recordTypeId);
            Boolean emptyResult = ProviderNumberValidator.isValidProviderNumber(emptyId);
            System.assertEquals(false, emptyResult, 'Empty string should be invalid');
            System.assertEquals(1, emptyId.getErrors().size(), 'Should have error for empty');
            
            // Test whitespace only
            Identifier wsId = createTestIdentifier('        ', codeSetBundle.Id, recordTypeId);
            Boolean wsResult = ProviderNumberValidator.isValidProviderNumber(wsId);
            System.assertEquals(false, wsResult, 'Whitespace should be invalid');
            System.assertEquals(1, wsId.getErrors().size(), 'Should have error for whitespace');
            
            Test.stopTest();
        }
    }
    
    /**
     * @description Test whitespace handling
     * TC-EDGE-010 to TC-EDGE-013: Test whitespace handling
     * Verifies spaces are not trimmed/accepted
     */
    @isTest
    static void testEdgeCasesWhitespace() {

        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID and LastName = 'TestUserRecord' LIMIT 1];
        System.runAs(testUser) {
            // Query once before loop to avoid SOQL limit
            CodeSetBundle codeSetBundle = [SELECT Id FROM CodeSetBundle WHERE Name = :MEDICARE_PROVIDER_TYPE LIMIT 1];
            Id recordTypeId = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName()
                .get('General').getRecordTypeId();
            
            Map<String, String> whitespaceTests = new Map<String, String>{
            ' 486674YB' => 'Leading space',
            '486674YB ' => 'Trailing space',
            ' 486674YB ' => 'Leading and trailing spaces',
            '486 674YB' => 'Space in middle'
            };
            
            Test.startTest();
            for(String testNumber : whitespaceTests.keySet()) {
                Identifier testId = createTestIdentifier(testNumber, codeSetBundle.Id, recordTypeId);
                Boolean result = ProviderNumberValidator.isValidProviderNumber(testId);
                
                System.assertEquals(false, result, 
                    'Should reject: ' + whitespaceTests.get(testNumber));
                System.assertEquals(1, testId.getErrors().size(),
                    'Should have error for: ' + testNumber);
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test case sensitivity
     * TC-EDGE-020 to TC-EDGE-022: Test case sensitivity
     * Verifies lowercase and mixed case are handled via toUpperCase()
     */
    @isTest
    static void testEdgeCasesCaseSensitivity() {

        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID and LastName = 'TestUserRecord' LIMIT 1];
        System.runAs(testUser) {
            // Query once before loop to avoid SOQL limit
            CodeSetBundle codeSetBundle = [SELECT Id FROM CodeSetBundle WHERE Name = :MEDICARE_PROVIDER_TYPE LIMIT 1];
            Id recordTypeId = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName()
                .get('General').getRecordTypeId();
            
            Map<String, Boolean> caseTests = new Map<String, Boolean>{
            '486674yb' => true,   // All lowercase - should be valid
            '486674Yb' => true,   // Mixed case - should be valid
            '486674YB' => true,   // All uppercase - should be valid
            'abcdefYB' => false,  // Invalid stem (letters) even with case conversion
            '486674yz' => false   // Invalid check char even with case conversion
            };
            
            Test.startTest();
            for(String testNumber : caseTests.keySet()) {
                Identifier testId = createTestIdentifier(testNumber, codeSetBundle.Id, recordTypeId);
                Boolean result = ProviderNumberValidator.isValidProviderNumber(testId);
                Boolean expected = caseTests.get(testNumber);
                
                System.assertEquals(expected, result, 
                    'Case handling failed for: ' + testNumber);
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test special characters throughout
     * TC-EDGE-030: Test special characters throughout
     * Verifies special characters are rejected in all positions
     */
    @isTest
    static void testEdgeCasesSpecialCharacters() {

        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID and LastName = 'TestUserRecord' LIMIT 1];
        System.runAs(testUser) {
            // Query once before loop to avoid SOQL limit
            CodeSetBundle codeSetBundle = [SELECT Id FROM CodeSetBundle WHERE Name = :MEDICARE_PROVIDER_TYPE LIMIT 1];
            Id recordTypeId = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName()
                .get('General').getRecordTypeId();
            
            List<String> specialCharTests = new List<String>{
            '@86674YB',   // @ in stem
            '486674@B',   // @ in location
            '486674Y@',   // @ in check
            '486-674YB',  // Hyphen
            '486.674YB',  // Period
            '486,674YB',  // Comma
            '486/674YB',  // Slash
            '486\\674YB', // Backslash
            '486#674YB'   // Hash
            };
            
            Test.startTest();
            for(String testNumber : specialCharTests) {
                Identifier testId = createTestIdentifier(testNumber, codeSetBundle.Id, recordTypeId);
                Boolean result = ProviderNumberValidator.isValidProviderNumber(testId);
                
                System.assertEquals(false, result, 
                    'Should reject special chars: ' + testNumber);
                System.assertEquals(1, testId.getErrors().size(),
                    'Should have error for: ' + testNumber);
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test boundary values for provider stem
     * TC-EDGE-040: Test boundary values for provider stem
     * Verifies minimum and maximum numeric values
     */
    @isTest
    static void testEdgeCasesBoundaryValues() {

        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID and LastName = 'TestUserRecord' LIMIT 1];
        System.runAs(testUser) {
            // Query once before loop to avoid SOQL limit
            CodeSetBundle codeSetBundle = [SELECT Id FROM CodeSetBundle WHERE Name = :MEDICARE_PROVIDER_TYPE LIMIT 1];
            Id recordTypeId = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName()
                .get('General').getRecordTypeId();
            
            Map<String, Boolean> boundaryTests = new Map<String, Boolean>{
            '000000AK' => true,   // Minimum value (all zeros, checksum 5→K)
            '999999AT' => true,   // Maximum value (all nines, checksum 3→T)
            '000001AJ' => true,   // Minimum + 1 (checksum 6→J)
            '999998AW' => true    // Maximum - 1 (checksum 2→W)
            };
            
            Test.startTest();
            for(String testNumber : boundaryTests.keySet()) {
                Identifier testId = createTestIdentifier(testNumber, codeSetBundle.Id, recordTypeId);
                Boolean result = ProviderNumberValidator.isValidProviderNumber(testId);
                Boolean expected = boundaryTests.get(testNumber);
                
                System.assertEquals(expected, result, 
                    'Boundary test failed for: ' + testNumber);
            }
            Test.stopTest();
        }
    }
    
    // ==================== BULK TESTING ====================
    
    /**
     * @description Test bulk validation (200+ records)
     * TC-BULK-001: Test bulk validation (200+ records)
     * Verifies performance with large datasets
     */
    @isTest
    static void testBulkValidationMixedRecords() {

        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID and LastName = 'TestUserRecord' LIMIT 1];
        System.runAs(testUser) {
            // Query CodeSetBundle once before loop to avoid SOQL limit
            CodeSetBundle codeSetBundle = [SELECT Id FROM CodeSetBundle WHERE Name = :MEDICARE_PROVIDER_TYPE LIMIT 1];
            Id recordTypeId = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName()
                .get('General').getRecordTypeId();
            
            List<Identifier> testIdentifiers = new List<Identifier>();
            Integer validCount = 0;
            Integer invalidCount = 0;
            
            // Add valid records
            List<String> validNumbers = new List<String>{
                '486674YB', '123456AF', '1234560T', '123456BT', '123456YW'
            };
            for(Integer i = 0; i < 100; i++) {
                String providerNum = validNumbers[Math.mod(i, validNumbers.size())];
                testIdentifiers.add(createTestIdentifier(providerNum, codeSetBundle.Id, recordTypeId));
                validCount++;
            }
            
            // Add invalid records
            List<String> invalidNumbers = new List<String>{
                '486674YA', '123456AY', '48667YB', '486674IB', '486674YC'
            };
            for(Integer i = 0; i < 100; i++) {
                String providerNum = invalidNumbers[Math.mod(i, invalidNumbers.size())];
                testIdentifiers.add(createTestIdentifier(providerNum, codeSetBundle.Id, recordTypeId));
                invalidCount++;
            }
            
            Test.startTest();
            Integer passCount = 0;
            Integer failCount = 0;
            
            for(Identifier testId : testIdentifiers) {
                Boolean result = ProviderNumberValidator.isValidProviderNumber(testId);
                if(result) {
                    passCount++;
                } else {
                    failCount++;
                }
            }
            Test.stopTest();
            
            System.assertEquals(validCount, passCount, 
                'Should pass all valid records');
            System.assertEquals(invalidCount, failCount, 
                'Should fail all invalid records');
        }
    }
    
    // ==================== HELPER METHODS ====================
    
    /**
     * @description Helper method to create test Identifier record
     * Helper method to create test Identifier record
     * @param idValue The provider number value to test
     * @return Identifier record with test data
     */
    private static Identifier createTestIdentifier(String idValue) {
        // Get CodeSetBundle for Medicare Provider Number
        CodeSetBundle codeSetBundle = [SELECT Id FROM CodeSetBundle WHERE Name = :MEDICARE_PROVIDER_TYPE LIMIT 1];
        
        // Get record type
        Id recordTypeId = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName()
            .get('General').getRecordTypeId();
        
        Identifier testId = new Identifier(
            IdValue = idValue,
            IdTypeId = codeSetBundle.Id,
            RecordTypeId = recordTypeId
        );
        
        return testId;
    }
    
    /**
     * @description Overloaded helper method to create test Identifier record with pre-queried IDs
     * Overloaded helper method to create test Identifier record with pre-queried IDs
     * Use this version in bulk tests to avoid SOQL governor limits
     * @param idValue The provider number value to test
     * @param codeSetBundleId The CodeSetBundle ID (pre-queried)
     * @param recordTypeId The record type ID (pre-queried)
     * @return Identifier record with test data
     */
    private static Identifier createTestIdentifier(String idValue, Id codeSetBundleId, Id recordTypeId) {
        Identifier testId = new Identifier(
            IdValue = idValue,
            IdTypeId = codeSetBundleId,
            RecordTypeId = recordTypeId
        );
        
        return testId;
    }
}