@NamespaceAccessible
public with sharing class TerminologyPicklistController {
    
    /**
     * Validate user access to required objects and fields
     * @return Boolean indicating if user has sufficient access
     */
    @AuraEnabled(cacheable=true)
    public static Boolean validateUserAccess() {
            // Check access to CodeSetBundleGroup__c (custom object)
            Boolean hasCodeSetBundleGroupAccess = Schema.sObjectType.CodeSetBundleGroup__c.isAccessible();
            
            // Check access to CodeSetBundle (standard object)
            Boolean hasCodeSetBundleAccess = Schema.sObjectType.CodeSetBundle.isAccessible();
            
            // Check access to CodeSet (standard object)
            Boolean hasCodeSetAccess = Schema.sObjectType.CodeSet.isAccessible();
            
            //Check field-level security for required fields
             Boolean hasCodeSetBundleGroupFieldsAccess = 
                 Schema.sObjectType.CodeSetBundleGroup__c.fields.ValueSetID__c.isAccessible() ;
            // Return true only if user has access to all required objects and fields
            return hasCodeSetBundleGroupAccess && hasCodeSetBundleAccess && hasCodeSetAccess &&
                   hasCodeSetBundleGroupFieldsAccess ; 
        }
    
    
    /**
     * Get CodeSetBundle options filtered by ValueSetID (current version only)
     * @param valueSetId 
     * @return List of CodeSetBundle options with their names
     */
    @AuraEnabled(cacheable=true)
    public static List<TerminologyOption> getCodeSetBundleOptions(String valueSetId) {
            // Check user access first
            if (!validateUserAccess()) {
                throw new AuraHandledException('Insufficient access. Please contact your System Administrator.');
            }
            
            // Get options with caching, returns empty list on errors instead of throwing exceptions
            return CodeSetCacheService.getTerminologyOptionsByValueSet(valueSetId);
            
        }
    
    /**
     * Search CodeSetBundle options with pagination for the lookup modal
     * @param searchTerm 
     * @param valueSetId
     * @param offset 
     * @param limitCount 
     * @return SearchResult with options and total count
     */
    @AuraEnabled(cacheable=true)
    public static SearchResult searchCodeSetBundleOptions(String searchTerm, String valueSetId, Integer offset, Integer limitCount) {
            // Check user access first
            if (!validateUserAccess()) {
                throw new AuraHandledException('Insufficient access. Please contact your System Administrator.');
            }
            
            // Handle null parameters
            searchTerm = searchTerm != null ? searchTerm : '';
            valueSetId = valueSetId != null ? valueSetId : '';
            offset = offset != null ? offset : 0;
            limitCount = limitCount != null ? limitCount : 10;
            
            // Build SOQL query with search term for current version only
            String soqlQuery = buildSearchSOQLQuery(searchTerm, valueSetId, offset, limitCount);
            
            // Execute query
            List<CodeSetBundleGroup__c> bundleGroups = Database.query(soqlQuery);
            
            // Get total count for pagination
            String countQuery = buildCountSOQLQuery(searchTerm, valueSetId);
            Integer totalCount = Database.countQuery(countQuery);
            
            // Transform results to options
            List<TerminologyOption> options = new List<TerminologyOption>();
            Set<Id> processedBundleIds = new Set<Id>();
            
            for (CodeSetBundleGroup__c bundleGroup : bundleGroups) {
                if (bundleGroup.CodeSetBundle__c != null && !processedBundleIds.contains(bundleGroup.CodeSetBundle__c)) {
                    TerminologyOption option = new TerminologyOption();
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
            
            SearchResult result = new SearchResult();
            result.options = options;
            result.totalCount = totalCount;
            result.hasMore = (offset + limitCount) < totalCount;
            
            return result;
            
    }
    
    /**
     * Build SOQL query for searching with pagination (current version only)
     */
    private static String buildSearchSOQLQuery(String searchTerm, String valueSetId, Integer offset, Integer limitCount) {
        // Handle empty valueSetId
        if (String.isBlank(valueSetId)) {
            return 'SELECT Id, ValueSetID__c, ValueSetVersion__c, CurrentVersion__c, CodeSetBundle__c, CodeSetBundle__r.Name ' +
                   'FROM CodeSetBundleGroup__c ' +
                   'WHERE Id = null LIMIT 0'; // Return no results for empty valueSetId
        }
        
        String baseQuery = 'SELECT Id, ValueSetID__c, ValueSetVersion__c, CurrentVersion__c, CodeSetBundle__c, CodeSetBundle__r.Name ' +
                          'FROM CodeSetBundleGroup__c ' +
                          'WHERE ValueSetID__c = :valueSetId ' +
                          'AND CurrentVersion__c = true ';
        
        if (String.isNotBlank(searchTerm)) {
            baseQuery += 'AND CodeSetBundle__r.Name LIKE :searchTerm ';
        }
        
        baseQuery += 'ORDER BY CodeSetBundle__r.Name LIMIT :limitCount OFFSET :offset';
        
        return baseQuery;
    }
    
    /**
     * Build count query for pagination (current version only)
     */
    private static String buildCountSOQLQuery(String searchTerm, String valueSetId) {
        // Handle empty valueSetId
        if (String.isBlank(valueSetId)) {
            return 'SELECT COUNT() FROM CodeSetBundleGroup__c WHERE Id = null'; // Return 0 for empty valueSetId
        }
        
        String baseQuery = 'SELECT COUNT() FROM CodeSetBundleGroup__c ' +
                          'WHERE ValueSetID__c = :valueSetId ' +
                          'AND CurrentVersion__c = true ';
        
        if (String.isNotBlank(searchTerm)) {
            baseQuery += 'AND CodeSetBundle__r.Name LIKE :searchTerm ';
        }
        
        baseQuery += 'WITH USER_MODE';
        
        return baseQuery;
    }
    
    /**
     * Wrapper class for terminology options
     */
    public class TerminologyOption {
        @AuraEnabled public String value;
        @AuraEnabled public String label;
        @AuraEnabled public String bundleGroupId;
        @AuraEnabled public String valueSetId;
        @AuraEnabled public String valueSetVersion;
        @AuraEnabled public Boolean currentVersion;
    }
    
    /**
     * Wrapper class for search results with pagination
     */
    public class SearchResult {
        @AuraEnabled public List<TerminologyOption> options;
        @AuraEnabled public Integer totalCount;
        @AuraEnabled public Boolean hasMore;
    }
}