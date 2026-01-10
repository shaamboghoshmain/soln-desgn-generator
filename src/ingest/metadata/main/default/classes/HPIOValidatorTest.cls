/**
 * @description Comprehensive test class for HPIOValidator
 * Tests validation methods for HPI-O (Healthcare Provider Identifier - Organisation) identifiers
 * including format validation, prefix validation, and duplicate checking within tenant context
 * @group Test Classes
 * @see HPIOValidator
 * @see IdentifierService
 */
@isTest
private class HPIOValidatorTest {
    
    // Test Constants
    private static final String TEST_TENANT_ID = 'TELSTRAH0000000001';
    private static final String TEST_TENANT_ID_02 = 'TELSTRAH0000000002';
    
    /**
     * @description Test data setup method that creates test users, tenants, and related records
     * Creates two tenants with users, healthcare records, and CodeSet for HPIO type
     */
    @TestSetup
    static void setupTestData() {
        
        // Create Owner, Test User With Tenant PublicGroup Feature for First Tenant 
        User orgAdminTenantUser = TstAccountUtil.createUserWithTenantGroupOwner(TEST_TENANT_ID);
        TstUtil.assignPermissionSetsToUser(new List<String>{'AdminConsoleOrganisationSetupAccess','AdminConsoleOrganisationSetupAccessBase'}, orgAdminTenantUser.Id);
        
        // Create Owner, Test User With Tenant PublicGroup Feature for Second Tenant 
        User orgAdminTenantUser02 = TstAccountUtil.createUserWithTenantGroupOwner(TEST_TENANT_ID_02);
        TstUtil.assignPermissionSetsToUser(new List<String>{'AdminConsoleOrganisationSetupAccess','AdminConsoleOrganisationSetupAccessBase'}, orgAdminTenantUser02.Id);
        System.assertNotEquals(null, orgAdminTenantUser02, 'Test user should be created');
        
        System.runAs(orgAdminTenantUser) {
            
            // Get Tenant Record 
            Tenant__c testTenant = [SELECT Id FROM Tenant__c WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
            
            // Create Organisation Account for Healthcare records
            Map<String,Object> accountData = new Map<String,Object>{
                'RecordTypeId' => Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Organisation').getRecordTypeId(),
                'Name' => 'Test Organisation for HPIO'
            };
            SObjectTestBuilder accountBuilder = new SObjectTestBuilder(Account.SObjectType, accountData);
            Account testAccount = (Account) accountBuilder.build().getRecord();
            insert testAccount;
            
            // Create HealthcareProvider for identifier association
            Map<String,Object> providerData = new Map<String,Object>{
                'AccountId' => testAccount.Id,
                'Name' => 'Test Provider',
                'TenantID__c' => testTenant.Id
            };
            SObjectTestBuilder providerBuilder = new SObjectTestBuilder(HealthcareProvider.SObjectType, providerData);
            HealthcareProvider testProvider = (HealthcareProvider) providerBuilder.build().getRecord();
            insert testProvider;
            
            // Create CodeSet Record for HPIO Type
             Map<String,Object> codeSetData = new Map<String,Object>{
                'Code' => 'NOIs',
                'Name' =>  'National Organisation Identifiers',
                'IsActive' => true
            };
            SObjectTestBuilder codeSetBuilder = new SObjectTestBuilder(CodeSet.SObjectType, codeSetData);
            CodeSet testCodeSet = (CodeSet) codeSetBuilder.build().getRecord();
            testCodeSet.SourceSystem = 'http://terminology.hl7.org.au/CodeSystem/v2-0204';
            insert testCodeSet;

            // Create Code Set Bundle Record using framework 
            Map<String, Object> codeSetBundleData = new Map<String, Object>{
                'Name' => 'HPI-O',
                'ExternalID__c' => 'CSB-http://terminology.hl7.org.au/CodeSystem/v2-0204-UPIN'
            };
            SObjectTestBuilder codeSetBundleBuilder = new SObjectTestBuilder(CodeSetBundle.SObjectType, codeSetBundleData);
            CodeSetBundle testCodeSetBundle = (CodeSetBundle) codeSetBundleBuilder.build().getRecord();
            testCodeSetBundle.CodeSet1Id = testCodeSet.Id;
            insert testCodeSetBundle;
            
             Map<String, Object> identifierConfigurationData = new Map<String, Object>{
                'Name' => 'HPI-O',
                'Active__c' => true,
                'IdSubType__c' => 'Test',
                'IdType__c' => 'Test',
                'DisplayObject__c' => 'Organisation'
            };
            
            SObjectTestBuilder identifierConfigurationBuilder = new SObjectTestBuilder(IdentifierConfiguration__c.SObjectType, identifierConfigurationData);
            IdentifierConfiguration__c testIdentifierConfiguration = (IdentifierConfiguration__c) identifierConfigurationBuilder.build().getRecord();
            testIdentifierConfiguration.IdTypeCode__c = testCodeSetBundle.Id;
            insert testIdentifierConfiguration;
            
            
            Id recordTypeId = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName().get('General').getRecordTypeId();
            // Create Identifier Record with valid IHI number (passes Luhn check)
            Map<String,Object> identifierData = new Map<String,Object>{
                'ParentRecordId' => testProvider.Id,
                'IdValue' => '8003620000000005',
                'IdTypeId' => testCodeSetBundle.Id,
                'Status__c' => 'Active',
                'RecordTypeId' => recordTypeId,
                'Type__c' => 'HPI-O'
            };
            SObjectTestBuilder identifierBuilder = new SObjectTestBuilder(Identifier.SObjectType, identifierData);
            Identifier testIdentifier = (Identifier) identifierBuilder.build().getRecord();
            Insert testIdentifier;
        }
    }
    
    /**
     * @description Helper method to retrieve test user
     * @return User Test user with TEST_TENANT_ID
     */
    private static User getTestUser() {
        return [SELECT Id, TenantID__c FROM User WHERE LastName = 'TestUserRecord' AND TenantID__c = :TEST_TENANT_ID LIMIT 1];
    }
    
    // ============================================
    // getHPIOConfig() Tests
    // ============================================
    
    /**
     * @description Tests getHPIOConfig with valid DisplayObject 'Organisation'
     * Expected: Returns matching IdentifierConfiguration record
     */
    @isTest
    static void testGetHPIOConfigWithOrganisationDisplayObject() {
        User testUser = getTestUser();
        
        System.runAs(testUser) {
            Test.startTest();
            IdentifierConfiguration__c result = HPIOValidator.getHPIOConfig('Organisation');
            Test.stopTest();
            
            System.assertNotEquals(null, result, 'Should return IdentifierConfiguration record');
            System.assertEquals('HPI-O', result.Name, 'Name should be HPI-O');
            System.assertNotEquals(null, result.IdTypeCode__c, 'IdTypeCode__c should be populated');
        }
    }
    
    /**
     * @description Tests getHPIOConfig with null and blank DisplayObject parameter
     * Expected: Returns any active HPI-O config (without DisplayObject filter)
     */
    @isTest
    static void testGetHPIOConfigWithNullAndBlankDisplayObject() {
        User testUser = getTestUser();
        
        System.runAs(testUser) {
            Test.startTest();
            IdentifierConfiguration__c result1 = HPIOValidator.getHPIOConfig(null);
            IdentifierConfiguration__c result2 = HPIOValidator.getHPIOConfig('');
            Test.stopTest();
            
            // Should return existing HPI-O config from setup (without DisplayObject filter)
            System.assertNotEquals(null, result1, 'Should return IdentifierConfiguration record');
            System.assertEquals('HPI-O', result1.Name, 'Name should be HPI-O');

            // Should return existing HPI-O config from setup (without DisplayObject filter)
            System.assertNotEquals(null, result2, 'Should return IdentifierConfiguration record');
            System.assertEquals('HPI-O', result2.Name, 'Name should be HPI-O');
        }
    }
    
    /**
     * @description Tests getHPIOConfig when no matching configuration exists
     * Expected: Returns null
     */
    @isTest
    static void testGetHPIOConfigNoMatchingConfig() {
        User testUser = getTestUser();
        
        System.runAs(testUser) {
            // Delete all HPI-O configs to test null scenario
            delete [SELECT Id FROM IdentifierConfiguration__c WHERE Name = 'HPI-O'];
            
            Test.startTest();
            IdentifierConfiguration__c result = HPIOValidator.getHPIOConfig('Organisation');
            Test.stopTest();
            
            System.assertEquals(null, result, 'Should return null when no matching config exists');
        }
    }
    
    /**
     * @description Tests getHPIOConfig when inactive configuration exists
     * Expected: Returns null (only active configs should be returned)
     */
    @isTest
    static void testGetHPIOConfigInactiveConfig() {
        User testUser = getTestUser();
        
        System.runAs(testUser) {
            // Deactivate all HPI-O configs
            List<IdentifierConfiguration__c> configs = [SELECT Id, Active__c FROM IdentifierConfiguration__c WHERE Name = 'HPI-O'];
            for(IdentifierConfiguration__c config : configs) {
                config.Active__c = false;
            }
            update configs;
            
            Test.startTest();
            IdentifierConfiguration__c result = HPIOValidator.getHPIOConfig('Organisation');
            Test.stopTest();
            
            System.assertEquals(null, result, 'Should return null when only inactive configs exist');
        }
    }
    
    // ============================================
    // validateFormat() Tests
    // ============================================
    
    /**
     * @description Tests validateFormat with valid 16-digit numeric HPI-O
     * Expected: Returns true
     */
    @isTest
    static void testValidateFormat_ValidHPIO() {
        Test.startTest();
        Boolean result = HPIOValidator.validateFormat('8003620000000005');
        Test.stopTest();
        
        System.assertEquals(true, result, 'Valid 16-digit numeric HPI-O should pass format validation');
    }
    
    /**
     * @description Tests validateFormat with blank/null input
     * Expected: Returns false
     */
    @isTest
    static void testValidateFormat_BlankInput() {
        Test.startTest();
        Boolean resultNull = HPIOValidator.validateFormat(null);
        Boolean resultEmpty = HPIOValidator.validateFormat('');
        Boolean resultWhitespace = HPIOValidator.validateFormat('   ');
        Test.stopTest();
        
        System.assertEquals(false, resultNull, 'Null input should fail format validation');
        System.assertEquals(false, resultEmpty, 'Empty string should fail format validation');
        System.assertEquals(false, resultWhitespace, 'Whitespace string should fail format validation');
    }
    
    /**
     * @description Tests validateFormat with incorrect length
     * Expected: Returns false
     */
    @isTest
    static void testValidateFormat_IncorrectLength() {
        Test.startTest();
        Boolean resultTooShort = HPIOValidator.validateFormat('800362123');
       
        Test.stopTest();
        
        System.assertEquals(false, resultTooShort, 'HPI-O shorter than 16 digits should fail');
    }
    
    /**
     * @description Tests validateFormat with non-numeric characters
     * Expected: Returns false
     */
    @isTest
    static void testValidateFormat_NonNumeric() {
        Test.startTest();
        Boolean resultAlphabetic = HPIOValidator.validateFormat('800362ABCDEFGHIJ');
       
        Test.stopTest();
        
        System.assertEquals(false, resultAlphabetic, 'HPI-O with alphabetic characters should fail');
    
    }
    
    /**
     * @description Tests validatePrefix with valid '800362' prefix
     * Expected: Returns true
     */
    @isTest
    static void testValidatePrefix_ValidPrefix() {
        Test.startTest();
        Boolean result = HPIOValidator.validatePrefix('8003620000000005');
        Test.stopTest();
        
        System.assertEquals(true, result, 'HPI-O with valid prefix 800362 should pass prefix validation');
    }
    
    /**
     * @description Tests validatePrefix with invalid prefix
     * Expected: Returns false
     */
    @isTest
    static void testValidatePrefix_InvalidPrefix() {
        Test.startTest();
        Boolean resultWrongPrefix = HPIOValidator.validatePrefix('7003620000000005');
        Test.stopTest();
        
        System.assertEquals(false, resultWrongPrefix, 'HPI-O with prefix 800363 should fail prefix validation');
    }
    
    /**
     * @description Tests validateDuplicateBulk with bulk validation (multiple identifiers)
     * Expected: Returns correct results for mix of duplicate and non-duplicate identifiers
     */
    @isTest
    static void testValidateDuplicateBulkMultipleIdentifiers() {
        User testUser = getTestUser();
        
        System.runAs(testUser) {
            // Get Identifier Configuration Record
            IdentifierConfiguration__c idConfig = [SELECT Id, Name, IdTypeCode__c FROM IdentifierConfiguration__c WHERE Name = 'HPI-O' LIMIT 1];

            // Check multiple identifiers in one call (all unique/non-existing)
            Set<String> testIdNumbers = new Set<String>{
                '8003620000000005',  // Exists
                '8003620000000021',  // Doesn't exist
                '8003620000000039',  // Doesn't exist
                '8003620000000047'   // Doesn't exist
            };
            
            Test.startTest();
            Map<String, Boolean> results = HPIOValidator.validateDuplicateBulk(testIdNumbers, idConfig);
            Test.stopTest();

            // Verify all return true (no duplicates found) or false (duplicate found)
            System.assertEquals(4, results.size(), 'Should return results for three identifiers');
            System.assertEquals(false, results.get('8003620000000005'), 'First identifier should be valid (duplicate)');
            System.assertEquals(true, results.get('8003620000000021'), 'Second identifier should be valid (no duplicate)');
            System.assertEquals(true, results.get('8003620000000039'), 'Third identifier should be valid (no duplicate)');
            System.assertEquals(true, results.get('8003620000000047'), 'Fourth identifier should be valid (no duplicate)');
        }
    }
    /**
     * @description Tests validateDuplicateBulk exception handling
     * Expected: Catches and handles exception properly when forced exception occurs
     */
    @isTest
    static void testValidateDuplicateBulkExceptionHandling() {
        User testUser = getTestUser();
        
        System.runAs(testUser) {
            // Get Identifier Configuration Record
            IdentifierConfiguration__c idConfig = [SELECT Id, Name, IdTypeCode__c FROM IdentifierConfiguration__c WHERE Name = 'HPI-O' LIMIT 1];
            
            Set<String> testIdNumbers = new Set<String>{
                '8003620000000021'
            };
            
            Test.startTest();
            TstUtil.addForcedException('validateDuplicateBulk');
            try{
                 HPIOValidator.validateDuplicateBulk(testIdNumbers, idConfig);
                 System.assert(false, 'Should have thrown exception');
            }catch(Exception ex){
                 System.assertNotEquals(null, ex.getMessage(), 'Should return error message');
                 System.assert(ex.getMessage().contains('Error validating duplicate identifiers'), 'Error message should mention duplicate validation');
            }
           
            Test.stopTest();
            
        }
    }
}