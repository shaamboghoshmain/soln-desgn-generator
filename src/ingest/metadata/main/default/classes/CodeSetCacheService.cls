@namespaceAccessible
public with sharing class CodeSetCacheService {

    @TestVisible
    public static CacheManager.Cacheable orgCache = CacheManager.getOrganizationCache();
    @TestVisible
    public static CacheManager.Cacheable transactionCache = CacheManager.getTransactionCache();

    /**
     * Get TerminologyOption objects by ValueSetId with caching
     * @param valueSetId
     * @return List of TerminologyOption objects
     */
    @NamespaceAccessible
    public static List<TerminologyPicklistController.TerminologyOption> getTerminologyOptionsByValueSet(String valueSetId) {
        try{
            // Build deterministic cache key
            String cacheKey = buildCacheKey('TerminologyOptions', valueSetId, true); // true for current version only

            // Attempt Platform Cache retrieval first (L1 cache)
            List<TerminologyPicklistController.TerminologyOption> cachedResults;
            if (orgCache.contains(cacheKey) == true) {
                cachedResults = (List<TerminologyPicklistController.TerminologyOption>) orgCache.get(cacheKey);
                if (cachedResults != null && !cachedResults.isEmpty()) {
                    return cachedResults;
                }
            }
            // Check Transaction Cache (L2 cache)
            if (transactionCache.contains(cacheKey) == true) {
                cachedResults = (List<TerminologyPicklistController.TerminologyOption>) transactionCache.get(cacheKey);
                if (cachedResults != null) {
                    // Promote to Platform Cache if available
                    orgCache.put(cacheKey, cachedResults);
                    return cachedResults;
                }
            }

            // Cache miss - execute SOQL query
            String soqlQuery = buildSOQLQuery(valueSetId);
            List<CodeSetBundleGroup__c> bundleGroups = Database.query(soqlQuery);

            // Transform results to options
            List<TerminologyPicklistController.TerminologyOption> options = new List<TerminologyPicklistController.TerminologyOption>();
            Set<Id> processedBundleIds = new Set<Id>();

            for (CodeSetBundleGroup__c bundleGroup : bundleGroups) {
                if (bundleGroup.CodeSetBundle__c != null && !processedBundleIds.contains(bundleGroup.CodeSetBundle__c)) {
                    TerminologyPicklistController.TerminologyOption option = new TerminologyPicklistController.TerminologyOption();
                    option.value = bundleGroup.CodeSetBundle__c;
                    option.label = bundleGroup.CodeSetBundle__r.Name;
                    option.bundleGroupId = bundleGroup.Id;
                    option.valueSetId = bundleGroup.ValueSetID__c;
                    option.valueSetVersion = bundleGroup.ValueSetVersion__c;
                    option.currentVersion = bundleGroup.CurrentVersion__c;

                    options.add(option);
                    processedBundleIds.add(bundleGroup.CodeSetBundle__c);
                }
            }

            // Populate both cache layers
            transactionCache.put(cacheKey, options);
            orgCache.put(cacheKey, options);

            return options;
        } catch (Exception e) {
            Nebula.logger.error('Error retrieving terminology options: ' + e.getMessage());
            return new List<TerminologyPicklistController.TerminologyOption>();
        } finally {
            Nebula.logger.saveLog();
        }
    }


    /**
     * Build SOQL query for filtering CodeSetBundleGroup records (current version only)
     */
    private static String buildSOQLQuery(String valueSetId) {

            String baseQuery = 'SELECT Id, ValueSetID__c, ValueSetVersion__c, CurrentVersion__c, CodeSetBundle__c, CodeSetBundle__r.Name ' +
                              'FROM CodeSetBundleGroup__c ' +
                              'WHERE ValueSetID__c = :valueSetId ' +
                              'AND CurrentVersion__c = true ' +
                              'ORDER BY CodeSetBundle__r.Name LIMIT 1000';

            return baseQuery;
        }


    /**
     * Build deterministic cache key for terminology options
     * @param objectType The object type identifier
     * @param valueSetId The Value Set ID
     * @param currentVersionOnly Whether to include current version filter
     * @return Deterministic cache key
     */
    @TestVisible
    private static String buildCacheKey(String objectType, String valueSetId, Boolean currentVersionOnly) {

            // Handle empty or null inputs
            if (String.isBlank(valueSetId)) {
                return objectType + 'empty' + String.valueOf(currentVersionOnly);
            }

            // Create deterministic key using hash of valueSetId
            return String.join(new List<String>{
                objectType,
                String.valueOf(Math.abs(valueSetId.hashCode())),
                String.valueOf(currentVersionOnly)
            }, '');
        }

}