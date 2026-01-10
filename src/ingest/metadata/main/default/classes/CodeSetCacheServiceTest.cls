/**
 * @description Test class for CodeSetCacheService
 * Tests the caching functionality and data retrieval for TerminologyOption objects
 * @see CodeSetCacheService
 * @see TestDataFactoryBase
 */
@isTest
private class CodeSetCacheServiceTest {
    
    private static final User TEST_USER_NON_ADMIN = TstUtil.createRunAsUser(TstUtil.STANDARD_USER_PROFILE, new List<String>{'HealthCloudFoundation','Base'});
    private static final User TEST_USER_ADMIN = TstUtil.createRunAsUser(TstUtil.ADMINISTRATOR_PROFILE);
    
    /**
     * @description Test data setup method using TestDataFactoryBase
     */
    @TestSetup
    static void setupTestData() {

        System.runAs(TEST_USER_ADMIN) {
            SObjectTestBuilder codeSetBundleBuilder = new SObjectTestBuilder(CodeSetBundle.SObjectType);
            CodeSetBundle cdeSetBundle = (CodeSetBundle) codeSetBundleBuilder.build().getRecord();
            insert cdeSetBundle;

            Map<String, Object> bundleGroupData = new Map<String, Object>();
            bundleGroupData.put('valueSetId', 'marital-status');
            bundleGroupData.put('currentVersion', true);
            bundleGroupData.put('codeSetBundle', cdeSetBundle.Id);
    
            SObjectTestBuilder builder = new SObjectTestBuilder(CodeSetBundleGroup__c.SObjectType, bundleGroupData);
            // Build a list of 8 records using the 'ValueSetID__c' field for unique values
            List<CodeSetBundleGroup__c> testRecords = (List<CodeSetBundleGroup__c>) builder.build().buildList('ValueSetID__c', 8);
    
            //Update the records with specific values for testing
            for (Integer i = 0; i < testRecords.size(); i++) {
                CodeSetBundleGroup__c record = testRecords[i];
               if (i < 2) {
                    // First 2 records: Use 'marital-status' for VS001, current version
                    record.ValueSetID__c = 'marital-status';
                    record.CurrentVersion__c = true;
                    record.CodeSetBundle__c = cdeSetBundle.Id;
               } else {
                    // Last 2 records: Use 'employment-status' for VS002, current version
                    record.ValueSetID__c = 'employment-status';
                    record.CurrentVersion__c = true;
                    record.CodeSetBundle__c = cdeSetBundle.Id;
                }
            }
            
            insert testRecords;
        }
    }
    
    /**
     * @description Test getTerminologyOptionsByValueSet with valid valueSetId
     */
    @isTest
    static void getTerminologyOptionsByValueSetTest() {
        // Given: Valid valueSetId
        String valueSetId = 'marital-status';
        List<TerminologyPicklistController.TerminologyOption> results = new List<TerminologyPicklistController.TerminologyOption>();
        
        System.runAs(TEST_USER_NON_ADMIN) {
            Test.startTest();
            // When: Call the method
            results = CodeSetCacheService.getTerminologyOptionsByValueSet(valueSetId);
            Test.stopTest();
        }
        
        // Then: Verify results
        Assert.areNotEqual(null, results, 'Results should not be null');
        Assert.isTrue(results.size() > 0, 'Should return at least one record');
        
        // Verify all returned records have matching ValueSetID
        for (TerminologyPicklistController.TerminologyOption option : results) {
            Assert.areEqual(valueSetId, option.valueSetId, 'All returned options should have matching ValueSetID');
        }
    }
    
    /**
     * @description Test getTerminologyOptionsByValueSet with empty valueSetId
     */
    @isTest
    static void getTerminologyOptionsByValueSetEmptyValueSetIdTest() {
        // Given: Empty valueSetId
        String valueSetId = '';
        List<TerminologyPicklistController.TerminologyOption> results = new List<TerminologyPicklistController.TerminologyOption>();
        
        System.runAs(TEST_USER_NON_ADMIN) {
            Test.startTest();
            // When: Call the method
            results = CodeSetCacheService.getTerminologyOptionsByValueSet(valueSetId);
            Test.stopTest();
        }
            
        // Then: Verify results
        Assert.areNotEqual(null, results, 'Results should not be null');
        Assert.areEqual(0, results.size(), 'Should return empty list for empty valueSetId');
    }
    
    /**
     * @description Test getTerminologyOptionsByValueSet with null valueSetId
     */
    @isTest
    static void getTerminologyOptionsByValueSetNullValueSetIdTest() {
        String valueSetId = null;
        List<TerminologyPicklistController.TerminologyOption> results = new List<TerminologyPicklistController.TerminologyOption>();
        
        System.runAs(TEST_USER_NON_ADMIN) {
            Test.startTest();
            results = CodeSetCacheService.getTerminologyOptionsByValueSet(valueSetId);
            Test.stopTest();
        }
            
        Assert.areNotEqual(null, results, 'Results should not be null');
        Assert.areEqual(0, results.size(), 'Should return empty list for null valueSetId');
    }
    
    /**
     * @description Test getTerminologyOptionsByValueSet caching behavior
     */
    @isTest
    static void getTerminologyOptionsByValueSetCachingTest() {
        String valueSetId = 'marital-status';
        List<TerminologyPicklistController.TerminologyOption> firstResults = new List<TerminologyPicklistController.TerminologyOption>();
        List<TerminologyPicklistController.TerminologyOption> secondResults = new List<TerminologyPicklistController.TerminologyOption>();
        
        System.runAs(TEST_USER_NON_ADMIN) {
            Test.startTest();
            firstResults = CodeSetCacheService.getTerminologyOptionsByValueSet(valueSetId);
            secondResults = CodeSetCacheService.getTerminologyOptionsByValueSet(valueSetId);
            Test.stopTest();
        }
        
        // Verify both calls return the same results
        Assert.areNotEqual(null, firstResults, 'First results should not be null');
        Assert.areNotEqual(null, secondResults, 'Second results should not be null');
        Assert.areEqual(firstResults.size(), secondResults.size(), 'Both calls should return same number of records');
        
        // Verify the results are identical (cached)
        for (Integer i = 0; i < firstResults.size(); i++) {
            Assert.areEqual(firstResults[i].value, secondResults[i].value, 'Cached results should be identical');
            Assert.areEqual(firstResults[i].label, secondResults[i].label, 'Cached results should be identical');
        }
    }
    
    /**
     * @description Test transaction cache functionality specifically
     */
    @isTest
    static void transactionCacheTest() {
        String valueSetId = 'marital-status';
        
        // Call the method to populate transaction cache
        List<TerminologyPicklistController.TerminologyOption> firstResults = new List<TerminologyPicklistController.TerminologyOption>();
        List<TerminologyPicklistController.TerminologyOption> secondResults = new List<TerminologyPicklistController.TerminologyOption>();
        
        System.runAs(TEST_USER_NON_ADMIN) {
            Test.startTest();    
            firstResults = CodeSetCacheService.getTerminologyOptionsByValueSet(valueSetId);

            Assert.areNotEqual(null, firstResults, 'First results should not be null');
            Assert.isTrue(firstResults.size() > 0, 'Should return at least one record');
        
            // Verify the transaction cache was populated by checking if subsequent calls are faster
            // (This is an indirect test since we can't directly access the cache in test context)
            secondResults = CodeSetCacheService.getTerminologyOptionsByValueSet(valueSetId);
            Assert.areEqual(firstResults.size(), secondResults.size(), 'Transaction cache should return same results');
            
            Test.stopTest(); 
        }
    }
    
    /**
     * @description Test buildCacheKey method
     */
    @isTest
    static void buildCacheKeyTest() {
        String objectType = 'TerminologyOptions';
        String valueSetId = 'marital-status';
        Boolean currentVersionOnly = true;
        
        String cacheKey = CodeSetCacheService.buildCacheKey(objectType, valueSetId, currentVersionOnly);
        
        // Verify the cache key is built correctly
        Assert.areNotEqual(null, cacheKey, 'Cache key should not be null');
        Assert.isTrue(cacheKey.contains(objectType), 'Cache key should contain object type');
        Assert.isTrue(cacheKey.contains(String.valueOf(currentVersionOnly)), 'Cache key should contain version flag');
    }
    
    /**
     * @description Test buildCacheKey method with empty valueSetId
     */
    @isTest
    static void buildCacheKeyEmptyValueSetIdTest() {
        String objectType = 'TerminologyOptions';
        String valueSetId = '';
        Boolean currentVersionOnly = true;
        
        String cacheKey = CodeSetCacheService.buildCacheKey(objectType, valueSetId, currentVersionOnly);
        
        // Verify the cache key is built correctly
        Assert.areNotEqual(null, cacheKey, 'Cache key should not be null');
        Assert.isTrue(cacheKey.contains(objectType), 'Cache key should contain object type');
        Assert.isTrue(cacheKey.contains('empty'), 'Cache key should contain empty indicator');
    }
    
    /**
     * @description Test cache promotion from transaction cache to org cache (lines 29-33)
     */
    @isTest
    static void cachePromotionTest() {
        String valueSetId = 'marital-status';
        
        System.runAs(TEST_USER_NON_ADMIN) {
            Test.startTest();
            
            // Manually populate transaction cache with test data
            String cacheKey = CodeSetCacheService.buildCacheKey('TerminologyOptions', valueSetId, true);
            List<TerminologyPicklistController.TerminologyOption> testData = new List<TerminologyPicklistController.TerminologyOption>();
            
            // Create test option
            TerminologyPicklistController.TerminologyOption option = new TerminologyPicklistController.TerminologyOption();
            option.value = 'test-bundle-id';
            option.label = 'Test Bundle';
            option.bundleGroupId = 'test-group-id';
            option.valueSetId = valueSetId;
            option.valueSetVersion = '1.0';
            option.currentVersion = true;
            testData.add(option);
            
            // Put data in transaction cache only
            CodeSetCacheService.transactionCache.put(cacheKey, testData);
            
            // When: Call the method - should hit transaction cache and promote to org cache
            List<TerminologyPicklistController.TerminologyOption> results = 
                CodeSetCacheService.getTerminologyOptionsByValueSet(valueSetId);
            
            Test.stopTest();
            
            //Verify results and cache promotion
            Assert.areNotEqual(null, results, 'Results should not be null');
            Assert.areEqual(1, results.size(), 'Should return one test record');
            Assert.areEqual('test-bundle-id', results[0].value, 'Should return test data');
            
            // Verify org cache now contains the promoted data
            Assert.isTrue(CodeSetCacheService.orgCache.contains(cacheKey), 'Org cache should contain promoted data');
        }
    }
}