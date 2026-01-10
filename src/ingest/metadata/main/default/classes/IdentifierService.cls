/**
 * @description Service Layer for Identifier object operations, specifically handling
 * tenant-based owner assignment and tenant ID population using session cache from
 * RecordSharingUtility. Manages caching of tenant sharing information.
 * @group Shared Code
 * @see IdentifierTriggerHandler
 * @see TenantSharingCacheWrapper
 * @see RecordSharingUtility
 */
@namespaceAccessible
public without sharing class IdentifierService { 

    // Medicare Provider Number Type
    private static final String MEDICARE_PROVIDER_NUMBER_TYPE = 'Medicare Provider Number';

    /**
     * @description Assigns owner and tenant ID to Identifier records based on session cache
     * @param identifiers List of Identifier records to process
     */
    @namespaceAccessible
    public static void setTenantId(List<Identifier> identifiers) {
        if(identifiers == null || identifiers.isEmpty()){
            String errorMsg = 'Identifier list is null or empty. Skipping owner and tenant ID assignment.';
            Nebula.Logger.warn(errorMsg)
                .addTag('Input Validation')
                .addTag('Identifier Assignment');
            return;
        }
        if(RecordSharingUtility.verifySkipRecordAssignTenantID()){
            RecordSharingUtility.validateTenantIds(identifiers);
        }else{
            RecordSharingUtility.assignTenantIdFromContext(identifiers);
        }
    }

    /**
     * @description Validate Medicare Provider Identifier Record
     * Includes format validation and duplicate checking
     * @param identifiers List of Identifier records to validate
     */
    @namespaceAccessible
    public static void validateMedicareProviderIdentifier(List<Identifier> identifiers) {

        if(identifiers == null || identifiers.isEmpty()){
            String errorMsg = 'Identifier list is null or empty. Skipping Medicare Provider Identifier validation.';
            Nebula.Logger.warn(errorMsg)
                .addTag('Input Validation')
                .addTag('Medicare Provider Identifier Validation');
            return;
        }

        try{
            // Get Medicare Provider From Identifier Configuration Record - ONCE!
            IdentifierConfiguration__c idConfig = getMedicareProviderNumberIdConfig();
            if(idConfig == null){
                String errorMsg = 'Medicare Provider Identifier Configuration not found. Skipping Medicare Provider Identifier validation.';
                Nebula.Logger.warn(errorMsg)
                    .addTag('Input Validation')
                    .addTag('Medicare Provider Identifier Validation');
                return;
            }

            // Test utility exception hook
            TstUtil.forceException('validateMedicareProviderIdentifier');

            //Filter to get only Medicare Provider Numbers - ONCE!
            List<Identifier> medicareProviderIdentifiers = filterMedicareProviderIdentifiers(identifiers, idConfig.IdTypeCode__c);

            // Early exit if no MedicareProviderNumber Record found 
            if(medicareProviderIdentifiers.isEmpty()){
                return;
            }

            Nebula.Logger.info('Validating ' + medicareProviderIdentifiers.size() + ' Medicare Provider Numbers')
                .addTag('Medicare Provider Identifier Validation')
                .addTag('Validation Progress');
                
            // Step 1: Validate the Medicare Provider Numbers FORMAT
            // Returns only VALID identifiers (those without format errors)
            List<Identifier> validIdentifiers = filterValidMedicareProviderNumbers(medicareProviderIdentifiers);
            
            // Step 2: Validate for DUPLICATES (only for valid formatted identifiers)
            if(!validIdentifiers.isEmpty()){
                checkForDuplicateMedicareProviderNumbers(validIdentifiers, idConfig);
            }

        } catch (Exception ex) {
            Nebula.Logger.error('Error validating Medicare Provider Identifier: ' + ex.getMessage())
                .addTag('Exception')
                .addTag('Medicare Provider Identifier Validation');
            throw ex;
        }

    }

    /**
     * @description get Medicare Provider From Identifier Configuration Record
     * @return IdentifierConfiguration__c record or null if not found
     */
    @namespaceAccessible
    public static IdentifierConfiguration__c getMedicareProviderNumberIdConfig() {
        
            List<IdentifierConfiguration__c> configs = [
                SELECT Id, Name, IdTypeCode__c
                FROM IdentifierConfiguration__c
                WHERE Name = :MEDICARE_PROVIDER_NUMBER_TYPE
                AND Active__c = true
                AND IdentifierConfigType__c = 'Mapping'
                WITH SYSTEM_MODE
                LIMIT 1
            ];
            return configs.isEmpty() ? null : configs[0];
        
    }

    /**
     * @description Filter identifiers to get only Medicare Provider Numbers
     * @param identifiers List of all Identifier records
     * @param medicareIdTypeId The IdTypeId for Medicare Provider Numbers
     * @return List of filtered Medicare Provider Identifier records
     */
    @TestVisible
    private static List<Identifier> filterMedicareProviderIdentifiers(
        List<Identifier> identifiers, 
        Id medicareIdTypeId
    ) {
        List<Identifier> medicareProviderIdentifiers = new List<Identifier>();
        
        for(Identifier identifier : identifiers){
            if(identifier.IdTypeId == medicareIdTypeId){
                medicareProviderIdentifiers.add(identifier);
            }
        }
        
        return medicareProviderIdentifiers;
    }

    /**
     * @description Validate a list of Medicare Provider Number identifiers format
     * Returns only identifiers that passed format validation
     * @param medicareProviderIdentifiers List of Medicare Provider Identifier records to validate
     * @return List of identifiers that passed format validation
     */
    @TestVisible
    private static List<Identifier> filterValidMedicareProviderNumbers(List<Identifier> medicareProviderIdentifiers) {
        List<Identifier> validIdentifiers = new List<Identifier>();
        
        for(Identifier identifier : medicareProviderIdentifiers){
            // isValidProviderNumber returns true if valid, false if invalid (and adds error)
            Boolean isValid = ProviderNumberValidator.isValidProviderNumber(identifier);
            
            if(isValid){
                validIdentifiers.add(identifier);
            }
            // If Medicare Provider Number having the invalid format, then error Message 
            // is added to that Identifier Record in isValidProviderNumber method 
            // If Medicare Provider Number have the valid format, then that Identifier record will 
            // proceed for Duplicate check
        }
        
        return validIdentifiers;
    }

    /**
     * @description Check for duplicate Medicare Provider Numbers (internal method)
     * Called from validateMedicareProviderIdentifier after format validation
     * Only processes identifiers that passed format validation
     * @param medicareProviderIdentifiers Already filtered list of VALID Medicare Provider Identifiers
     * @param idConfig Identifier Configuration record (already retrieved)
     */
    @TestVisible
    private static void checkForDuplicateMedicareProviderNumbers(
        List<Identifier> medicareProviderIdentifiers, 
        IdentifierConfiguration__c idConfig
    ) {

        try {

            // Collect NEW identifiers - already filtered AND format-validated!
            Set<Id> newParentIds = new Set<Id>();
            Map<String, Identifier> idValueToNewIdentifier = new Map<String, Identifier>();
            
            for(Identifier identifier : medicareProviderIdentifiers){
                // Additional safety check (should always be true since already filtered)
                if(identifier.ParentRecordId != null && String.isNotBlank(identifier.IdValue)){
                    
                    // Check intra-batch duplicates
                    if(idValueToNewIdentifier.containsKey(identifier.IdValue)){
                        identifier.addError('Cannot insert duplicate Medicare Provider number in same transaction');
                        Nebula.Logger.error('Intra-batch duplicate Medicare Provider Number: ' + identifier.IdValue)
                            .addTag('Duplicate Within Batch')
                            .addTag('Medicare Provider Number');
                        continue; // Skip this one for inter-batch validation
                    }
                    
                    idValueToNewIdentifier.put(identifier.IdValue, identifier);
                    newParentIds.add(identifier.ParentRecordId);
                }
            }

            if(idValueToNewIdentifier.keySet().isEmpty()) {
                Nebula.Logger.warn('No new Medicare Provider Numbers to validate for duplicates.')
                    .addTag('Duplicate Validation')
                    .addTag('Medicare Provider Number');
                return;
            }

            // Get AccountId for NEW identifiers' parent HPF records
            Map<Id, Id> newParentToAccountMap = new Map<Id, Id>();
            for(HealthcarePractitionerFacility hpf : [
                SELECT Id, AccountId 
                FROM HealthcarePractitionerFacility 
                WHERE Id IN :newParentIds 
                WITH USER_MODE
            ]){
                newParentToAccountMap.put(hpf.Id, hpf.AccountId);
            }

            // Query HPF records that have existing identifiers with matching IdValue
            Map<String, List<HealthcarePractitionerFacility>> existingIdValueToHPFs = queryHPFsByExistingIdentifierValues(idValueToNewIdentifier.keySet(), idConfig.IdTypeCode__c);

            // Validate each NEW identifier against ALL existing matches
            validateNewIdentifiersAgainstExisting(
                idValueToNewIdentifier,
                existingIdValueToHPFs,
                newParentToAccountMap
            );

        } catch (Exception ex) {
            Nebula.Logger.error('Error validating duplicate Medicare Provider Numbers: ' + ex.getMessage())
                .setExceptionDetails(ex);
            throw ex;
        } 
    }

    /**
     * Queries HealthcarePractitionerFacility records that have existing identifiers 
     * matching the provided identifier values and maps them by IdValue.
     * 
     * @param idValues Set of identifier values to search for
     * @param idTypeCode The identifier type code to filter by
     * @param generalRecordTypeId The general record type ID for identifiers
     * @param currentUserTenantId The current user's tenant ID
     * @return Map of identifier values to their associated HPF records
     */
    private static Map<String, List<HealthcarePractitionerFacility>> queryHPFsByExistingIdentifierValues(
        Set<String> idValues,
        Id idTypeCode
    ) {

        // Get current user's Tenant ID from cache (efficient - no SOQL!)
        String cacheKey = 'CurrentContextUserTenantSharingCache' + UserInfo.getUserId().right(8);
        TenantSharingCacheWrapper tenantSharingCacheRecord = RecordSharingUtility.getCurrentUserSessionCache(cacheKey);
        String currentUserTenantId = tenantSharingCacheRecord != null ? tenantSharingCacheRecord.getTenantId() : null;
        
        Id generalRecordTypeId = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName()
            .get('General').getRecordTypeId();

        Map<String, List<HealthcarePractitionerFacility>> existingIdValueToHPFs = 
            new Map<String, List<HealthcarePractitionerFacility>>();
        
        for(HealthcarePractitionerFacility hpf : [
            SELECT Id, AccountId, Account.Name,
                (SELECT Id, IdValue 
                 FROM Identifiers 
                 WHERE IdValue IN :idValues
                 AND IdTypeId = :idTypeCode
                 AND RecordTypeId = :generalRecordTypeId
                 AND TenantID__r.TenantID__c = :currentUserTenantId)
            FROM HealthcarePractitionerFacility
            WHERE Id IN (
                SELECT ParentRecordId
                FROM Identifier
                WHERE IdValue IN :idValues
                AND IdTypeId = :idTypeCode
                AND RecordTypeId = :generalRecordTypeId
                AND TenantID__r.TenantID__c = :currentUserTenantId
            )
            AND TenantID__r.TenantID__c = :currentUserTenantId
            WITH SYSTEM_MODE
        ]){
            // Map each existing identifier value to ALL its HPFs
            for(Identifier existingIdentifier : hpf.Identifiers){
                if(!existingIdValueToHPFs.containsKey(existingIdentifier.IdValue)){
                    existingIdValueToHPFs.put(existingIdentifier.IdValue, new List<HealthcarePractitionerFacility>());
                }
                existingIdValueToHPFs.get(existingIdentifier.IdValue).add(hpf);
            }
        }
        
        return existingIdValueToHPFs;
    }

    /**
     * Validates new identifiers against existing HPF records and adds appropriate
     * error messages for duplicates. Distinguishes between duplicates for the same
     * user vs different users.
     * 
     * @param idValueToNewIdentifier Map of identifier values to new identifier records
     * @param existingIdValueToHPFs Map of identifier values to existing HPF records
     * @param newParentToAccountMap Map of parent HPF IDs to their Account IDs
     */
    private static void validateNewIdentifiersAgainstExisting(
        Map<String, Identifier> idValueToNewIdentifier,
        Map<String, List<HealthcarePractitionerFacility>> existingIdValueToHPFs,
        Map<Id, Id> newParentToAccountMap
    ) {
        // Validate each NEW identifier against ALL existing matches
        for(String idValue : idValueToNewIdentifier.keySet()){
            Identifier newIdentifier = idValueToNewIdentifier.get(idValue);
            List<HealthcarePractitionerFacility> existingHPFs = existingIdValueToHPFs.get(idValue);
            
            if(existingHPFs != null && !existingHPFs.isEmpty()){
                Id newAccountId = newParentToAccountMap.get(newIdentifier.ParentRecordId);
                Boolean foundForCurrentUser = false;
                String differentUserAccountName = '';
                
                // Check ALL existing HPFs for this identifier value
                for(HealthcarePractitionerFacility existingHPF : existingHPFs){
                    if(existingHPF.AccountId == newAccountId){
                        foundForCurrentUser = true;
                        break; // Early exit - same user takes priority
                    } else if(String.isBlank(differentUserAccountName)){
                        differentUserAccountName = existingHPF.Account.Name != null ? existingHPF.Account.Name : 'Unknown';
                    }
                }
                
                // Add appropriate error
                if(foundForCurrentUser){
                    newIdentifier.addError(System.Label.MedicareProviderNumberAlreadyExistsForThisUser);
                    Nebula.Logger.error(System.Label.MedicareProviderNumberAlreadyExistsForThisUser + ' IdValue: ' + idValue)
                        .addTag('Duplicate Identifier')
                        .addTag('Medicare Provider Number');
                } else {
                    newIdentifier.addError(System.Label.MedicareProviderNumberAlreadyExistsForDifferentUser + ' ' + differentUserAccountName);
                    Nebula.Logger.error(System.Label.MedicareProviderNumberAlreadyExistsForDifferentUser + ' ' + differentUserAccountName + ' IdValue: ' + idValue)
                        .addTag('Duplicate Identifier')
                        .addTag('Medicare Provider Number');
                }
            }
        }
    }
    
    /**
     * @description Validates Identifier IdValue against AHPRA and HPI-I regex patterns
     * @param identifiers List of Identifier records to validate
     */
    public static void validateIdentifierRegex(List<Identifier> identifiers) {
        // Get Identifier Configuration records for AHPRA and HPI-I
        Set<String> configNames = new Set<String>{'AHPRA', 'HPI-I'};
        Map<String, IdentifierConfiguration__c> configMap = new Map<String, IdentifierConfiguration__c>();

        for (IdentifierConfiguration__c cfg : [
            SELECT Id, Name, IdTypeCode__c
            FROM IdentifierConfiguration__c
            WHERE Name IN :configNames
            WITH SYSTEM_MODE
        ]) {
            configMap.put(cfg.IdTypeCode__c, cfg);
        }
        for (Identifier identifier : identifiers) {
            if(identifier.Type__c == 'AHPRA' || identifier.Type__c == 'HPI-I') {
                // Get the identifier type configuration
                IdentifierConfiguration__c idConfig = null;
                if (identifier.IdTypeId != null) {
                    // Find the corresponding configuration by IdTypeCode
                    if(configMap.containsKey(identifier.IdTypeId)) {
                        idConfig = configMap.get(identifier.IdTypeId);
                    } 
                    else {
                        // Identifier configuration missing for provided IdTypeId - halt transaction
                        Nebula.Logger.error('IdentifierService.validateIdentifierRegex: Missing IdentifierConfiguration for IdTypeId=' + String.valueOf(identifier.IdTypeId))
                            .addTag('Identifier Format Validation');
                        throw new AuraHandledException(System.Label.IdConfigNotFoundForProvidedIdType);
                    }
                }
            
                if (idConfig.Name == 'AHPRA' && identifier.IdValue != null) {
                    if(!HIServiceCommon.isValidAHPRA(identifier.IdValue)) {
                        identifier.addError(System.Label.ErrorInvalidAHPRAFormatMessage);
                    }
                } else if (idConfig.Name == 'HPI-I' && identifier.IdValue != null) {
                    if(!HIServiceCommon.isValidHPII(identifier.IdValue)) {
                        identifier.addError(System.Label.ErrorInvalidHPIIFormatValidation);
                    }
                }
        	}
        }
    }
}