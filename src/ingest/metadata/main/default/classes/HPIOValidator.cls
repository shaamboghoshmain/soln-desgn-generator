/**
 * @description Validator class for HPI-O (Healthcare Provider Identifier - Organisation) identifiers.
 * Provides validation methods for format, prefix, and duplicate checking within tenant context.
 * @group Validation
 * @see IdentifierService
 * @see HIServiceCommon
 */
public with sharing class HPIOValidator {
    
    private static final String HPIO_REQUIRED_PREFIX = '800362';
    private static final String TENANT_CACHE_KEY_PREFIX = 'CurrentContextUserTenantSharingCache';
    
    /**
     * @description Retrieves HPI-O Identifier Configuration record based on optional DisplayObject filter
     * @param dispObj Optional DisplayObject__c value to filter by (e.g., 'Organisation', 'Person')
     * @return IdentifierConfiguration__c record or null if not found
     */
    public static IdentifierConfiguration__c getHPIOConfig(String dispObj) {
        String query = 'SELECT Id, Name, IdTypeCode__c FROM IdentifierConfiguration__c WHERE Active__c = true AND Name = \'HPI-O\' ';
        
        if(String.isNotBlank(dispObj)){
            query += ' AND DisplayObject__c = :dispObj';
        }

        query += ' WITH SYSTEM_MODE ORDER BY Name ASC LIMIT 1';

        List<IdentifierConfiguration__c> configs = Database.query(query);
        return configs.isEmpty() ? null : configs[0];
    }

    /**
     * @description Validates the format of an HPI-O identifier
     * Checks that the identifier is 16 digits long and contains only numeric characters
     * @param idNumber The identifier value to validate
     * @return Boolean true if format is valid (16 numeric digits), false otherwise
     */
    public static Boolean validateFormat(String idNumber) {
        if (String.isBlank(idNumber) || idNumber.length() != 16 || !idNumber.isNumeric()) {
            return false;
        }else{
            return true;
        }
    }
    
    /**
     * @description Validates the prefix of an HPI-O identifier
     * Ensures the identifier starts with the required prefix '800362'
     * @param idNumber The identifier value to validate (must be at least 6 characters)
     * @return Boolean true if prefix is '800362', false otherwise
     */
    public static Boolean validatePrefix(String idNumber) {
        String prefix = idNumber.substring(0, 6);
        if (prefix == HPIO_REQUIRED_PREFIX) {
            return true;
        } else {
            return false;
        }
    }
    
    /**
     * @description Validates multiple identifiers for duplicates within tenant context using a single bulk query.
     * Queries existing active Identifier records with matching IdValues, IdTypeId, Type, and tenant context.
     * @param idNumbers Set of identifier values to check for duplicates
     * @param idConfig The IdentifierConfiguration__c record containing IdTypeCode__c and Name for validation
     * @return Map of idNumber to Boolean (true if no duplicate exists, false if duplicate found)
     */
    public static Map<String, Boolean> validateDuplicateBulk(Set<String> idNumbers, IdentifierConfiguration__c idConfig) {

        Map<String, Boolean> validationResults = new Map<String, Boolean>();
        try{
            TstUtil.forceException('validateDuplicateBulk');

            // Build cache key based on current user ID
            String sessionCacheKey = TENANT_CACHE_KEY_PREFIX + UserInfo.getUserId().right(8);
            // Get tenant sharing cache from session
            TenantSharingCacheWrapper tenantCache = RecordSharingUtility.getCurrentUserSessionCache(sessionCacheKey);
            Id tenantRecordSFId = tenantCache.getTenantRecordSFId();
            // Initialize all identifier values as valid (true = no duplicate)
            for (String idNumber : idNumbers) {
                validationResults.put(idNumber, true);
            }
            // Query existing active identifiers within tenant to check for duplicates
            // Filters by IdValue, IdTypeId, Type__c, TenantID__c, and Status__c
            for (Identifier existing: [SELECT IdValue FROM Identifier WHERE IdValue IN :idNumbers AND IdTypeId = :idConfig.IdTypeCode__c AND TenantID__c = :tenantRecordSFId AND Status__c = 'Active' AND Type__c = :idConfig.Name WITH SYSTEM_MODE]) {
                // Mark as invalid (false) if duplicate found
                validationResults.put(existing.IdValue, false);
            }
        }catch (Exception ex) {

            Nebula.Logger.error('Error validating duplicate identifiers: ' + ex.getMessage())
                .setExceptionDetails(ex)
                .addTag('validateDuplicateBulk')
                .addTag('Error');
            
            AuraHandledException e = new AuraHandledException('Error validating duplicate identifiers: ' + ex.getMessage());
            e.setMessage('Error validating duplicate identifiers: ' + ex.getMessage());
            throw e;
        } finally {
            Nebula.Logger.saveLog();
        }
        
        return validationResults;
    }
}