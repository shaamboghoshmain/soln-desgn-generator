/**
 * @description Utility class for tenant record operations
 * Provides methods to retrieve tenant custom IDs from cache and database
 * 
 * SECURITY MODEL:
 * This class operates in 'without sharing' mode and uses WITH SYSTEM_MODE for all SOQL queries.
 * This is intentional and required for tenant isolation framework to function correctly.
 * 
 * @security This class intentionally bypasses CRUD/FLS checks. Ensure proper validation 
 *           of inputs before calling methods from this class.
 * @group Shared Code
 */
@namespaceAccessible
public without sharing class TenantRecordUtility {

    /**
     * @description Gets TenantID__c custom field value from cache if tenant record ID matches
     * This method checks the current user's session cache and returns the tenantId
     * if the cached tenantRecordSFId matches the provided tenantRecordId
     * @param tenantRecordId Tenant record ID to match against cached tenant
     * @return String TenantID__c custom field value if found in cache and matches, null otherwise
     */
    @TestVisible
    private static Boolean testFlag = false;
    @TestVisible
    @namespaceAccessible
    public static String getTenantCustomIdFromCache(String tenantRecordId) {
        if (String.isBlank(tenantRecordId)) {
            return null;
        }
        
        try {
            if (TestFlag) {
                throw new IllegalArgumentException('Test exception');
            }
            String cacheKey = 'CurrentContextUserTenantSharingCache' + UserInfo.getUserId().right(8);
            TenantSharingCacheWrapper cachedWrapper = RecordSharingUtility.getCachedWrapper(cacheKey, UserInfo.getUserId());
            
            // Check if cached tenant record ID matches the input tenant record ID
            if (cachedWrapper != null && 
                cachedWrapper.getTenantRecordSFId() != null &&
                String.valueOf(cachedWrapper.getTenantRecordSFId()) == tenantRecordId) {
                
                String cachedTenantId = cachedWrapper.getTenantId();
                if (String.isNotBlank(cachedTenantId)) {
                    Nebula.Logger.debug('Retrieved TenantID__c from cache for Tenant Record ID: ' + tenantRecordId);
                    return cachedTenantId;
                }
            }
        } catch (Exception e) {
            // If cache check fails, return null to allow caller to query
            Nebula.Logger.debug('Cache check failed for tenant record ID ' + tenantRecordId + ': ' + e.getMessage());
        }
        
        return null;
    }
}