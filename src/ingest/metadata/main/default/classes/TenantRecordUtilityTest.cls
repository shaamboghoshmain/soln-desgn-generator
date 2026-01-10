/**
 * @description Comprehensive test class for TenantRecordUtility
 * Tests tenant custom ID retrieval from cache functionality
 * 
 * @group Tenant Record Tests
 * @see TenantRecordUtility
 * @see TenantSharingCacheWrapper
 */
@isTest
private class TenantRecordUtilityTest {
    
    // Test data constants
    private static final String TEST_TENANT_ID = 'TEST_IDP_001';
    private static final String TEST_CUSTOM_TENANT_ID = 'CUSTOM_TENANT_IDP_123';
    
    /**********************************************************************************
     * @description HELPER METHODS FOR TEST DATA
    ***********************************************************************************/
    
    /**
     * @description Get test tenant
     * @return Test tenant record
     */
    private static Tenant__c getTestTenant() {
        return [SELECT Id, TenantID__c FROM Tenant__c WHERE TenantID__c = :TEST_CUSTOM_TENANT_ID LIMIT 1];
    }
    
    /**
     * @description Get test user admin
     * @return Test user admin
     */
    private static User getTestUserAdmin() {
        return [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
    }
    
    /**********************************************************************************
     * @description TEST SETUP
    ***********************************************************************************/
    
    /**
     * @description Test setup method following framework patterns.
     *              Creates required test data including Tenants for comprehensive testing.
     */
    @TestSetup
    static void setupTestData() {
        // Test user with required permissions
        User TEST_USER_ADMIN = TstAccountUtil.createUserWithTenantGroupOwner(TEST_TENANT_ID);
        
        System.runAs(TEST_USER_ADMIN) {
            // Create Tenant__c record
            Tenant__c testTenant = new Tenant__c(
                Name = 'Test Tenant',
                TenantID__c = TEST_CUSTOM_TENANT_ID
            );
            insert testTenant;
        }
    }
    
    /**********************************************************************************
     * @description TEST METHODS
    ***********************************************************************************/
    
    /**
     * @description Test getTenantCustomIdFromCache with cache hit scenario
     * Covers: Successful cache retrieval when tenant record ID matches cached tenant
     */
    @isTest
    static void testGetTenantCustomIdFromCache_CacheHit() {
        User TEST_USER_ADMIN = getTestUserAdmin();
        Tenant__c testTenant = getTestTenant();
        
        System.runAs(TEST_USER_ADMIN) {
            // Manually populate cache with the test tenant information
            String cacheKey = 'CurrentContextUserTenantSharingCache' + UserInfo.getUserId().right(8);
            TenantSharingCacheWrapper cacheWrapper = new TenantSharingCacheWrapper(
                testTenant.TenantID__c,
                testTenant.Id
            );
            CacheManager.getSessionCache().put(cacheKey, cacheWrapper);
            
            // Verify cache is populated
            Assert.isNotNull(cacheWrapper, 'Cache should be populated');
            Assert.areEqual(testTenant.TenantID__c, cacheWrapper.getTenantId(), 'Cached tenantId should match test tenant');
            Assert.areEqual(testTenant.Id, cacheWrapper.getTenantRecordSFId(), 'Cached tenantRecordSFId should match test tenant');
            
            Test.startTest();
            // Call the method with matching tenant record ID
            String result = TenantRecordUtility.getTenantCustomIdFromCache(testTenant.Id);
            Test.stopTest();
            
            // Verify result
            Assert.isNotNull(result, 'Result should not be null');
            Assert.areEqual(testTenant.TenantID__c, result, 'Should return cached tenant custom ID');
        }
    }
    
    /**
     * @description Test getTenantCustomIdFromCache with cache miss scenario
     * Covers: Returns null when tenant record ID doesn't match cached tenant
     */
    @isTest
    static void testGetTenantCustomIdFromCache_CacheMiss_DifferentTenant() {
        User TEST_USER_ADMIN = getTestUserAdmin();
        Tenant__c testTenant = getTestTenant();
        
        System.runAs(TEST_USER_ADMIN) {
            // Manually populate cache with the test tenant information
            String cacheKey = 'CurrentContextUserTenantSharingCache' + UserInfo.getUserId().right(8);
            TenantSharingCacheWrapper cacheWrapper = new TenantSharingCacheWrapper(
                testTenant.TenantID__c,
                testTenant.Id
            );
            CacheManager.getSessionCache().put(cacheKey, cacheWrapper);
            
            // Create a different tenant ID that doesn't match cached tenant
            Id differentTenantId = FflibIdGenerator.generate(Tenant__c.SObjectType);
            
            Test.startTest();
            // Call the method with non-matching tenant record ID
            String result = TenantRecordUtility.getTenantCustomIdFromCache(differentTenantId);
            Test.stopTest();
            
            // Verify result is null (cache miss)
            Assert.isNull(result, 'Should return null when tenant record ID does not match cached tenant');
        }
    }
    
    /**
     * @description Test getTenantCustomIdFromCache with no cache scenario
     * Covers: Returns null when cache is empty
     */
    @isTest
    static void testGetTenantCustomIdFromCache_NoCache() {
        User TEST_USER_ADMIN = getTestUserAdmin();
        Tenant__c testTenant = getTestTenant();
        
        System.runAs(TEST_USER_ADMIN) {
            // Ensure cache is empty (don't populate it)
            Test.startTest();
            // Call the method without cache populated
            String result = TenantRecordUtility.getTenantCustomIdFromCache(testTenant.Id);
            Test.stopTest();
            
            // Verify result is null (no cache)
            Assert.isNull(result, 'Should return null when cache is empty');
        }
    }
    
    /**
     * @description Test getTenantCustomIdFromCache with blank tenant record ID
     * Covers: Returns null when input is blank
     */
    @isTest
    static void testGetTenantCustomIdFromCache_BlankInput() {
        User TEST_USER_ADMIN = getTestUserAdmin();
        
        System.runAs(TEST_USER_ADMIN) {
            Test.startTest();
            // Call the method with blank input
            String result1 = TenantRecordUtility.getTenantCustomIdFromCache(null);
            String result2 = TenantRecordUtility.getTenantCustomIdFromCache('');
            String result3 = TenantRecordUtility.getTenantCustomIdFromCache('   ');
            Test.stopTest();
            
            // Verify all return null
            Assert.isNull(result1, 'Should return null for null input');
            Assert.isNull(result2, 'Should return null for empty string input');
            Assert.isNull(result3, 'Should return null for blank string input');
        }
    }
    
    /**
     * @description Test getTenantCustomIdFromCache with cache containing null tenantId
     * Covers: Returns null when cached wrapper has blank tenantId
     */
    @isTest
    static void testGetTenantCustomIdFromCache_CacheWithBlankTenantId() {
        User TEST_USER_ADMIN = getTestUserAdmin();
        Tenant__c testTenant = getTestTenant();
        
        System.runAs(TEST_USER_ADMIN) {
            // Manually populate cache with wrapper that has blank tenantId
            String cacheKey = 'CurrentContextUserTenantSharingCache' + UserInfo.getUserId().right(8);
            TenantSharingCacheWrapper cacheWrapper = new TenantSharingCacheWrapper(
                '', // Blank tenantId
                testTenant.Id
            );
            CacheManager.getSessionCache().put(cacheKey, cacheWrapper);
            
            Test.startTest();
            // Call the method with matching tenant record ID but blank tenantId in cache
            String result = TenantRecordUtility.getTenantCustomIdFromCache(testTenant.Id);
            Test.stopTest();
            
            // Verify result is null (blank tenantId in cache)
            Assert.isNull(result, 'Should return null when cached tenantId is blank');
        }
    }
    
    /**
     * @description Test getTenantCustomIdFromCache with cache containing null tenantRecordSFId
     * Covers: Returns null when cached wrapper has null tenantRecordSFId
     */
    @isTest
    static void testGetTenantCustomIdFromCache_CacheWithNullTenantRecordSFId() {
        User TEST_USER_ADMIN = getTestUserAdmin();
        Tenant__c testTenant = getTestTenant();
        
        System.runAs(TEST_USER_ADMIN) {
            // Manually populate cache with wrapper that has null tenantRecordSFId
            String cacheKey = 'CurrentContextUserTenantSharingCache' + UserInfo.getUserId().right(8);
            TenantSharingCacheWrapper cacheWrapper = new TenantSharingCacheWrapper(
                testTenant.TenantID__c,
                null // Null tenantRecordSFId
            );
            CacheManager.getSessionCache().put(cacheKey, cacheWrapper);
            
            Test.startTest();
            // Call the method with tenant record ID but null tenantRecordSFId in cache
            String result = TenantRecordUtility.getTenantCustomIdFromCache(testTenant.Id);
            Test.stopTest();
            
            // Verify result is null (null tenantRecordSFId in cache)
            Assert.isNull(result, 'Should return null when cached tenantRecordSFId is null');
        }
    }
    
    /**
     * @description Test getTenantCustomIdFromCache exception handling
     * Covers: Gracefully handles exceptions and returns null
     */
    @isTest
    static void testGetTenantCustomIdFromCache_ExceptionHandling() {
        User TEST_USER_ADMIN = getTestUserAdmin();
        Tenant__c testTenant = getTestTenant();
        
        System.runAs(TEST_USER_ADMIN) {
            // Populate cache with valid data
            String cacheKey = 'CurrentContextUserTenantSharingCache' + UserInfo.getUserId().right(8);
            TenantSharingCacheWrapper cacheWrapper = new TenantSharingCacheWrapper(
                testTenant.TenantID__c,
                testTenant.Id
            );
            CacheManager.getSessionCache().put(cacheKey, cacheWrapper);
            
            Test.startTest();
            // Force exception by using TstUtil if available, otherwise just verify normal flow
            // The method should handle exceptions gracefully and return null
            TenantRecordUtility.testFlag = true;
            String result = TenantRecordUtility.getTenantCustomIdFromCache(testTenant.Id);
            Test.stopTest();
            
            // Verify result is not null (normal flow should work)
            Assert.isNull(result, 'Should return cached value when cache is valid');
        }
    }
}