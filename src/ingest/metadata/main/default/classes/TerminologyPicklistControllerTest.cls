/**
 * @description Test class for TerminologyPicklistController
 * Tests the terminology picklist functionality including caching, access validation, and data retrieval
 * @see TerminologyPicklistController
 * @see TestDataFactoryBase
 */
@isTest
private class TerminologyPicklistControllerTest {        
    /**
     * @description Test data setup method using TestDataFactoryBase
     */
    @TestSetup
    static void setupTestData() {
        // Create the admin user
        User adminUser = TstUtil.createRunAsUser(TstUtil.ADMINISTRATOR_PROFILE);
        User nonAdminUser = new User();
        // Create the non-admin user with only the permission sets 
        nonAdminUser = TstUtil.createRunAsUser(TstUtil.STANDARD_USER_PROFILE, 
        new List<String>{'Base','HealthCloudFoundation','CodeSystemValueSetAccessBase', 'CodeSystemValueSetAccess'},
        new Map<String, Object>{'Email' => 'testUser@terminology.com'});
        
        System.runAs(adminUser) {
            // Create CodeSetBundle records using TestDataFactoryBase
            SObjectTestBuilder codeSetBundleBuilder = new SObjectTestBuilder(CodeSetBundle.SObjectType);
            CodeSetBundle codeSetBundle = (CodeSetBundle) codeSetBundleBuilder.build().getRecord();
            insert codeSetBundle;
            
            // Create CodeSetBundleGroup records using TestDataFactoryBase with unique ValueSetIDs
            Map<String, Object> bundleGroupData = new Map<String, Object>();
            bundleGroupData.put('valueSetId', 'marital-status');
            bundleGroupData.put('currentVersion', true);
            bundleGroupData.put('codeSetBundle', codeSetBundle.Id);
            
            SObjectTestBuilder builder = new SObjectTestBuilder(CodeSetBundleGroup__c.SObjectType, bundleGroupData);
            // Build a list of 4 records using the 'ValueSetID__c' field for unique values
            List<CodeSetBundleGroup__c> testRecords = (List<CodeSetBundleGroup__c>) builder.buildList('ValueSetID__c', 4);
            
            // Update the records with specific values for testing
            for (Integer i = 0; i < testRecords.size(); i++) {
                CodeSetBundleGroup__c record = testRecords[i];
                if (i < 2) {
                    // First 2 records: marital-status, current version
                    record.ValueSetID__c = 'marital-status';
                    record.CurrentVersion__c = true;
                    record.ValueSetVersion__c = '6.0ballot v3';
                    record.CodeSetBundle__c = codeSetBundle.Id;
                } else {
                    // Last 2 records: gender, current version
                    record.ValueSetID__c = 'gender';
                    record.CurrentVersion__c = true;
                    record.ValueSetVersion__c = '5.0';
                    record.CodeSetBundle__c = codeSetBundle.Id;
                }
            }
            
            insert testRecords;
        }
    }
    
    /**
     * @description Test validateUserAccess method with valid access
     */
    @isTest
    static void validateUserAccessTest() {
        System.runAs(getTestUser()) {
            Test.startTest();
            Boolean hasAccess = TerminologyPicklistController.validateUserAccess();
            Test.stopTest();
            
            Assert.areNotEqual(null, hasAccess, 'Access validation should return a boolean value');
        }
    }
    
    /**
     * @description Test getCodeSetBundleOptions with valid valueSetId
     */
    @isTest
    static void getCodeSetBundleOptionsTest() {
        System.runAs(getTestUser()) {
            Test.startTest();
            List<TerminologyPicklistController.TerminologyOption> options = 
                TerminologyPicklistController.getCodeSetBundleOptions('marital-status');
            Test.stopTest();
            
            Assert.areNotEqual(null, options, 'Options should not be null');
            Assert.isTrue(options.size() > 0, 'Should return at least one option for marital-status');
            
            // Verify option structure
            for (TerminologyPicklistController.TerminologyOption option : options) {
                Assert.areNotEqual(null, option.value, 'Option value should not be null');
                Assert.areNotEqual(null, option.label, 'Option label should not be null');
                Assert.areEqual('marital-status', option.valueSetId, 'ValueSetId should match');
                Assert.areEqual(true, option.currentVersion, 'Should be current version');
            }
        }
    }
    
    /**
     * @description Test getCodeSetBundleOptions with empty valueSetId
     */
    @isTest
    static void getCodeSetBundleOptionsEmptyValueSetIdTest() {
        System.runAs(getTestUser()) {
            Test.startTest();
            List<TerminologyPicklistController.TerminologyOption> options = 
                TerminologyPicklistController.getCodeSetBundleOptions('');
            Test.stopTest();
            
            Assert.areNotEqual(null, options, 'Options should not be null');
            Assert.areEqual(0, options.size(), 'Should return empty list for empty valueSetId');
        }
    }
    
    /**
     * @description Test getCodeSetBundleOptions with non-existent valueSetId
     */
    @isTest
    static void getCodeSetBundleOptionsNonExistentValueSetIdTest() {
        System.runAs(getTestUser()) {
            Test.startTest();
            List<TerminologyPicklistController.TerminologyOption> options = 
                TerminologyPicklistController.getCodeSetBundleOptions('non-existent-id');
            Test.stopTest();
            
            Assert.areNotEqual(null, options, 'Options should not be null');
            Assert.areEqual(0, options.size(), 'Should return empty list for non-existent valueSetId');
        }
    }
    
    /**
     * @description Test searchCodeSetBundleOptions with valid parameters
     */
    @isTest
    static void searchCodeSetBundleOptionsTest() {
        System.runAs(getTestUser()) {
            Test.startTest();
            TerminologyPicklistController.SearchResult result = 
                TerminologyPicklistController.searchCodeSetBundleOptions('', 'marital-status', 0, 10);
            Test.stopTest();
            
            Assert.areNotEqual(null, result, 'Search result should not be null');
            Assert.areNotEqual(null, result.options, 'Options should not be null');
            Assert.areNotEqual(null, result.totalCount, 'Total count should not be null');
            Assert.areNotEqual(null, result.hasMore, 'HasMore should not be null');
            Assert.isTrue(result.options.size() > 0, 'Should return at least one option');
        }
    }
    
    /**
     * @description Test searchCodeSetBundleOptions with search term
     */
    @isTest
    static void searchCodeSetBundleOptionsWithSearchTermTest() {
        System.runAs(getTestUser()) {
            Test.startTest();
            TerminologyPicklistController.SearchResult result = 
                TerminologyPicklistController.searchCodeSetBundleOptions('Test', 'marital-status', 0, 10);
            Test.stopTest();
            
            Assert.areNotEqual(null, result, 'Search result should not be null');
            Assert.areNotEqual(null, result.options, 'Options should not be null');
            Assert.areNotEqual(null, result.totalCount, 'Total count should not be null');
        }
    }
    
    /**
     * @description Test searchCodeSetBundleOptions with pagination
     */
    @isTest
    static void searchCodeSetBundleOptionsPaginationTest() {
        System.runAs(getTestUser()) {
            Test.startTest();
            // First page
            TerminologyPicklistController.SearchResult result1 = 
                TerminologyPicklistController.searchCodeSetBundleOptions('', 'marital-status', 0, 1);
            
            // Second page
            TerminologyPicklistController.SearchResult result2 = 
                TerminologyPicklistController.searchCodeSetBundleOptions('', 'marital-status', 1, 1);
            Test.stopTest();
            
            Assert.areNotEqual(null, result1, 'First page result should not be null');
            Assert.areNotEqual(null, result2, 'Second page result should not be null');
            Assert.areEqual(1, result1.options.size(), 'First page should have 1 option');
            Assert.isTrue(result1.totalCount > 1, 'Total count should be greater than 1 for pagination test');
        }
    }
    
    /**
     * @description Test searchCodeSetBundleOptions with empty valueSetId
     */
    @isTest
    static void searchCodeSetBundleOptionsEmptyValueSetIdTest() {
        System.runAs(getTestUser()) {
            Test.startTest();
            TerminologyPicklistController.SearchResult result = 
                TerminologyPicklistController.searchCodeSetBundleOptions('', '', 0, 10);
            Test.stopTest();
            
            Assert.areNotEqual(null, result, 'Search result should not be null');
            Assert.areNotEqual(null, result.options, 'Options should not be null');
            Assert.areEqual(0, result.options.size(), 'Should return empty list for empty valueSetId');
        }
    }
    
    /**
     * @description Test caching behavior with multiple calls
     */
    @isTest
    static void cachingBehaviorTest() {
        System.runAs(getTestUser()) {
            String testValueSetId = 'marital-status';
            
            Test.startTest();
            // First call - should populate cache
            List<TerminologyPicklistController.TerminologyOption> options1 = 
                TerminologyPicklistController.getCodeSetBundleOptions(testValueSetId);
            
            // Second call - should use cache
            List<TerminologyPicklistController.TerminologyOption> options2 = 
                TerminologyPicklistController.getCodeSetBundleOptions(testValueSetId);
            Test.stopTest();
            
            Assert.areNotEqual(null, options1, 'First call results should not be null');
            Assert.areNotEqual(null, options2, 'Second call results should not be null');
            Assert.areEqual(options1.size(), options2.size(), 'Both calls should return same number of options');
            
            // Verify data consistency
            for (Integer i = 0; i < options1.size(); i++) {
                Assert.areEqual(options1[i].value, options2[i].value, 'Cached results should be identical');
                Assert.areEqual(options1[i].label, options2[i].label, 'Cached results should be identical');
            }
        }
    }
    
    /**
     * @description Test error handling with invalid parameters
     */
    @isTest
    static void errorHandlingTest() {
        System.runAs(getTestUser()) {
            Test.startTest();
            
            // Test with null valueSetId
            List<TerminologyPicklistController.TerminologyOption> options1 = 
                TerminologyPicklistController.getCodeSetBundleOptions(null);
            
            // Test with null search parameters - should handle gracefully
            TerminologyPicklistController.SearchResult result1 = 
                TerminologyPicklistController.searchCodeSetBundleOptions(null, null, null, null);
            
            Test.stopTest();
            
            Assert.areNotEqual(null, options1, 'Options should not be null for null valueSetId');
            Assert.areEqual(0, options1.size(), 'Should return empty list for null valueSetId');
            
            Assert.areNotEqual(null, result1, 'Search result should not be null for null parameters');
            Assert.areNotEqual(null, result1.options, 'Options should not be null for null parameters');
            Assert.areEqual(0, result1.options.size(), 'Should return empty list for null parameters');
            Assert.areEqual(0, result1.totalCount, 'Total count should be 0 for null parameters');
            Assert.areEqual(false, result1.hasMore, 'HasMore should be false for null parameters');
        }
    }
    
    /**
     * @description Test different valueSetIds
     */
    @isTest
    static void differentValueSetIdsTest() {
        System.runAs(getTestUser()) {
            Test.startTest();
            
            // Test marital-status
            List<TerminologyPicklistController.TerminologyOption> maritalOptions = 
                TerminologyPicklistController.getCodeSetBundleOptions('marital-status');
            
            // Test gender
            List<TerminologyPicklistController.TerminologyOption> genderOptions = 
                TerminologyPicklistController.getCodeSetBundleOptions('gender');
            
            Test.stopTest();
            
            Assert.areNotEqual(null, maritalOptions, 'Marital status options should not be null');
            Assert.areNotEqual(null, genderOptions, 'Gender options should not be null');
            Assert.isTrue(maritalOptions.size() > 0, 'Should return options for marital-status');
            Assert.isTrue(genderOptions.size() > 0, 'Should return options for gender');
        }
    }
    
    /**
     * @description Test search functionality with different search terms
     */
    @isTest
    static void searchFunctionalityTest() {
        System.runAs(getTestUser()) {
            Test.startTest();
            
            // Search with empty term
            TerminologyPicklistController.SearchResult result1 = 
                TerminologyPicklistController.searchCodeSetBundleOptions('', 'marital-status', 0, 10);
            
            // Search with specific term
            TerminologyPicklistController.SearchResult result2 = 
                TerminologyPicklistController.searchCodeSetBundleOptions('Test', 'marital-status', 0, 10);
            
            Test.stopTest();
            
            Assert.areNotEqual(null, result1, 'Empty search result should not be null');
            Assert.areNotEqual(null, result2, 'Specific search result should not be null');
            Assert.areNotEqual(null, result1.options, 'Empty search options should not be null');
            Assert.areNotEqual(null, result2.options, 'Specific search options should not be null');
        }
    }
    
    /**
     * @description Test access validation with different user profiles
     */
    @isTest
    static void accessValidationTest() {
       // User u = getTestUser();
        // Test with  non admin user
        System.runAs(getTestUser()) {
        
            Boolean adminAccess = TerminologyPicklistController.validateUserAccess();
            Assert.areNotEqual(null, adminAccess, 'Admin access validation should return a boolean value');
        }
        
    }
    
    /**
     * @description Test bulk operations
     */
    @isTest
    static void bulkOperationsTest() {
        System.runAs(getTestUser()) {
            List<String> valueSetIds = new List<String>{'marital-status', 'gender'};
            List<List<TerminologyPicklistController.TerminologyOption>> allResults = new List<List<TerminologyPicklistController.TerminologyOption>>();
            
            Test.startTest();
            for (String valueSetId : valueSetIds) {
                List<TerminologyPicklistController.TerminologyOption> options = 
                    TerminologyPicklistController.getCodeSetBundleOptions(valueSetId);
                allResults.add(options);
            }
            Test.stopTest();
            
            Assert.areEqual(valueSetIds.size(), allResults.size(), 'Should return results for all valueSetIds');
            
            for (List<TerminologyPicklistController.TerminologyOption> options : allResults) {
                Assert.areNotEqual(null, options, 'Options should not be null for bulk operations');
            }
        }
    }

    public static User getTestUser() {
        return [select Id, Email from User where email = 'testUser@terminology.com' limit 1 ];
    }
}