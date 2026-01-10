public with sharing class ManageIdentifiersController {
    
    // Class-specific constants
    // Identifier field API names
    private static final String FIELD_EXPIRY_DATE = 'ExpiryDate__c';
    private static final String FIELD_END_DATE = 'EndDate';
    private static final String FIELD_ID_VALUE = 'IdValue';
    private static final String FIELD_IRN_NUMBER = 'IRNNumber__c';
    
    // Identifier type constants
    private static final String IDENTIFIER_TYPE_IHI = 'IHI';
    
    // Error messages
    private static final String ERROR_PATIENT_ID_REQUIRED = 'Patient ID is required';
    private static final String ERROR_PATIENT_NOT_FOUND = 'Patient account not found: ';
    private static final String ERROR_VALIDATION_FAILED = 'Validation failed for ';
    private static final String ERROR_MAPPING_FIELD = 'Error mapping field ';
    private static final String ERROR_BUILDING_EXTERNAL_ID = 'Error building ExternalId for ';
    private static final String ERROR_MISSING_EXTERNAL_ID = 'Cannot save {0}: Required identifier value (ExternalId) is missing. IdValue: {1}, IRN: {2}. Please ensure all required fields are provided.';
    private static final String ERROR_SETTING_NEW_RECORD_FIELDS = 'Error setting new record fields for ';
    private static final String ERROR_SETTING_CONFIG_FIELDS = 'Error setting identifier configuration fields for ';
    private static final String ERROR_PROCESSING_FIELD = 'Error processing field: ';
    private static final String ERROR_RECORD_TYPE_NOT_FOUND = 'Identifier Record Type not found: ';
    
    /**
     * Get existing identifier data for a patient
     * Returns identifier data grouped by configuration ID
     * @param patientId The Person Account record ID
     * @return Map of configuration ID to PatientIdentifierData
     */
    @AuraEnabled
    public static Map<String, PatientIdentifierData> getPatientIdentifiers(String patientId) {
        try {
            // Validate required fields
            if (String.isBlank(patientId)) {
                throw new AuraHandledException(ERROR_PATIENT_ID_REQUIRED);
            }
            
            // Validate FLS for Identifier object
            if (!Schema.sObjectType.Identifier.isAccessible()) {
                throw new AuraHandledException(ConstantsUtil.ERROR_INSUFFICIENT_PERMISSIONS + 'Identifiers');
            }
            
            // Query all identifiers for this patient
            List<Identifier> existingIdentifiers = [
                SELECT Id, 
                       Type__c,
                       IdValue,
                       IRNNumber__c,
                       ExpiryDate__c,
                       EndDate,
                       Status__c,
                       StatusCode__c,
                       StatusMessage__c,
                       SystemStatus__c,
                       LastVerificationDate__c,
                       LastSearchDate__c,
                       RecordTypeId
                FROM Identifier
                WHERE ParentRecordId = :patientId
                WITH SECURITY_ENFORCED
            ];
            
            if (existingIdentifiers.isEmpty()) {
                return new Map<String, PatientIdentifierData>();
            }
            
            // Get all active configurations using the same query and grouping as getIdentifierConfigurations
            List<IdentifierConfiguration__c> allConfigs = [
                SELECT Id, 
                       Name,
                       IdType__c,
                       IdSubType__c,
                       Active__c,
                       DisplayOrder__c,
                       Verify__c,
                       Retrieve__c,
                       IdTypeCode__c,
                       (SELECT Id,
                               Name,
                               IdentifierConfiguration__c,
                               MaxLength__c,
                               MinLength__c,
                               MandatoryValidation__c,
                               Active__c,
                               DataType__c,
                               Placeholder__c,
                               DisplayFormat__c,
                               DisplayOrder__c,
                               TargetField__c,
                               ReadOnly__c,
                               ColumnSize__c
                        FROM IdentifierConfigurationFields__r
                        WHERE Active__c = true
                        ORDER BY DisplayOrder__c ASC NULLS LAST)
                FROM IdentifierConfiguration__c
                WHERE Active__c = true
                WITH SECURITY_ENFORCED
                ORDER BY DisplayOrder__c ASC NULLS LAST, 
                         IdType__c ASC,
                         IdSubType__c ASC NULLS LAST
            ];
            
            // Group configurations by type to get the same parent IDs as getIdentifierConfigurations
            List<IdentifierConfigurationWrapper> groupedConfigs = groupConfigurationsByType(allConfigs);
            
            // Build mapping from individual subtype config ID to grouped parent ID
            Map<String, String> subtypeIdToParentIdMap = new Map<String, String>();
            for (IdentifierConfigurationWrapper wrapper : groupedConfigs) {
                if (wrapper.hasSubTypes && wrapper.subTypeConfigs != null) {
                    // Map each subtype config ID to the parent/grouped ID
                    for (SubTypeConfig subConfig : wrapper.subTypeConfigs) {
                        subtypeIdToParentIdMap.put(subConfig.Id, wrapper.Id);
                    }
                }
            }
            
            // Build mapping from Type__c to configuration ID
            Map<String, String> typeToConfigIdMap = new Map<String, String>();
            Map<String, IdentifierConfiguration__c> configMap = new Map<String, IdentifierConfiguration__c>();
            
            for (IdentifierConfiguration__c config : allConfigs) {
                // Skip configurations without IdType
                if (String.isBlank(config.IdType__c)) {
                    continue;
                }
                
                String typeKey;
                if (String.isNotBlank(config.IdSubType__c)) {
                    typeKey = config.IdType__c + ' ' + config.IdSubType__c;
                } else {
                    typeKey = config.IdType__c;
                }
                typeToConfigIdMap.put(typeKey.toLowerCase(), config.Id);
                configMap.put(config.Id, config);
            }
            
            // Process existing identifiers and map to configuration structure
            Map<String, PatientIdentifierData> result = new Map<String, PatientIdentifierData>();
            
            for (Identifier ident : existingIdentifiers) {
                try {
                    // Test framework exception hook
                    TstUtil.forceException('getPatientIdentifiers_identifierException');
                    
                    String identifierType = ident.Type__c != null ? ident.Type__c.toLowerCase() : '';
                    String configId = typeToConfigIdMap.get(identifierType);
                    
                    if (String.isBlank(configId)) {
                        // Skip identifiers without matching configuration
                        continue;
                    }
                    
                    IdentifierConfiguration__c config = configMap.get(configId);
                    if (config == null) {
                        continue;
                    }
                    
                    // Create PatientIdentifierData wrapper
                    PatientIdentifierData identData = new PatientIdentifierData();
                    identData.identifierId = ident.Id;
                    identData.fieldValues = new Map<String, String>();
                    
                    // Map identifier fields back to configuration fields
                    // Add null check for the relationship query result
                    if (config.IdentifierConfigurationFields__r != null && !config.IdentifierConfigurationFields__r.isEmpty()) {
                        for (IdentifierConfigurationField__c field : config.IdentifierConfigurationFields__r) {
                            String fieldValue = null;
                            
                            try {
                                if (String.isNotBlank(field.TargetField__c)) {
                                    // Use dynamic field access for all target fields
                                    Object fieldValueObj = null;
                                    
                                    // Special handling for EndDate (Date type)
                                    if (field.TargetField__c == FIELD_END_DATE) {
                                        fieldValueObj = ident.EndDate;
                                    } else {
                                        fieldValueObj = ident.get(field.TargetField__c);
                                    }
                                    
                                    if (fieldValueObj != null) {
                                        // Format DateTime and Date fields using Display_Format from config
                                        if (fieldValueObj instanceof DateTime) {
                                            DateTime dtValue = (DateTime) fieldValueObj;
                                            // Use Display_Format if defined (e.g., 'DD/MM/YYYY'), otherwise use standard format dd/MM/yyyy
                                            if (String.isNotBlank(field.DisplayFormat__c)) {
                                                // Convert display format to Apex format (DD/MM/YYYY -> dd/MM/yyyy)
                                                String apexFormat = field.DisplayFormat__c.replace('DD', 'dd').replace('YYYY', 'yyyy').replace('YY', 'yy').replace('MM', 'MM');
                                                fieldValue = dtValue.format(apexFormat);
                                            } else {
                                                // Default DateTime format: DD/MM/YYYY
                                                fieldValue = dtValue.format(ConstantsUtil.DATE_FORMAT_DD_MM_YYYY);
                                            }
                                        } else if (fieldValueObj instanceof Date) {
                                            Date dValue = (Date) fieldValueObj;
                                            DateTime dtValue = DateTime.newInstance(dValue.year(), dValue.month(), dValue.day());
                                            // Use Display_Format if defined (e.g., 'DD/MM/YYYY'), otherwise use standard format dd/MM/yyyy
                                            if (String.isNotBlank(field.DisplayFormat__c)) {
                                                // Convert display format to Apex format (DD/MM/YYYY -> dd/MM/yyyy)
                                                String apexFormat = field.DisplayFormat__c.replace('DD', 'dd').replace('YYYY', 'yyyy').replace('YY', 'yy').replace('MM', 'MM');
                                                fieldValue = dtValue.format(apexFormat);
                                            } else {
                                                // Default Date format: DD/MM/YYYY
                                                fieldValue = dtValue.format(ConstantsUtil.DATE_FORMAT_DD_MM_YYYY);
                                            }
                                        } else {
                                            fieldValue = String.valueOf(fieldValueObj);
                                        }
                                    }
                                }
                                
                                if (String.isNotBlank(fieldValue)) {
                                    identData.fieldValues.put(field.Id, fieldValue);
                                }
                            } catch (Exception fieldEx) {
                                // Log field-level error but continue processing other fields
                                logError(ERROR_PROCESSING_FIELD + field.Name + 
                                        ', TargetField: ' + field.TargetField__c + 
                                        ', DisplayFormat: ' + field.DisplayFormat__c, fieldEx);
                            }
                        }
                    }
                    
                    // Get sub-type directly from the matched configuration
                    // Since we already mapped Type__c to configId, the config already has the correct IdSubType__c
                    if (String.isNotBlank(config.IdSubType__c)) {
                        identData.selectedSubType = config.IdSubType__c.toLowerCase();
                    }
                    
                    // Populate verification fields from existing Identifier record
                    identData.status = ident.Status__c;
                    identData.statusCode = ident.StatusCode__c;
                    identData.statusMessage = ident.StatusMessage__c;
                    identData.systemStatus = ident.SystemStatus__c;
                    identData.lastVerificationDate = ident.LastVerificationDate__c;
                    identData.lastSearchDate = ident.LastSearchDate__c;
                    
                    // Use grouped/parent config ID for subtypes (e.g., map DVA Gold ID to DVA parent ID)
                    // This ensures the LWC can find the data under the correct configuration key
                    String resultKey = subtypeIdToParentIdMap.containsKey(configId) ? 
                                       subtypeIdToParentIdMap.get(configId) : configId;
                    
                    result.put(resultKey, identData);
                    
                } catch (Exception identEx) {
                    // Log error for this specific identifier but continue processing others
                    logError('ManageIdentifiersController.getPatientIdentifiers - Error processing identifier: ' + identEx.getMessage(), identEx);
                }
            }
            
            return result;
            
        } catch (Exception e) {
            logError('ManageIdentifiersController.getPatientIdentifiers: ' + e.getMessage(), e);
            throw new AuraHandledException(ConstantsUtil.ERROR_RETRIEVING_DATA + 'patient identifiers: ' + e.getMessage());
        }
    }
    
    /**
     * Get all identifier configurations that should be displayed on registration
     * Returns configurations grouped by Identifier Type with sub-type handling
     * @return List of IdentifierConfigurationWrapper
     */
    @AuraEnabled(cacheable=true)
    public static List<IdentifierConfigurationWrapper> getIdentifierConfigurations() {
        try {
            // Test framework exception hook
            TstUtil.forceException('getIdentifierConfigurations_exception');
            
            // Validate FLS for IdentifierConfiguration__c
            if (!Schema.sObjectType.IdentifierConfiguration__c.isAccessible()) {
                throw new AuraHandledException(ConstantsUtil.ERROR_INSUFFICIENT_PERMISSIONS + 'Identifier Configurations');
            }
            
            // Query all configurations with their fields
            List<IdentifierConfiguration__c> allConfigs = [
                SELECT Id, 
                       Name,
                       IdType__c,
                       IdSubType__c,
                       Active__c,
                       DisplayDefault__c,
                       Verify__c,
                       Retrieve__c,
                       DisplayOrder__c,
                       IdTypeCode__c,
                       (SELECT Id,
                               Name,
                               IdentifierConfiguration__c,
                               MaxLength__c,
                               MinLength__c,
                               MandatoryValidation__c,
                               Active__c,
                               DataType__c,
                               Placeholder__c,
                               DisplayFormat__c,
                               DisplayOrder__c,
                               TargetField__c,
                               ReadOnly__c,
                               ColumnSize__c
                        FROM IdentifierConfigurationFields__r
                        WHERE Active__c = true
                        ORDER BY DisplayOrder__c ASC NULLS LAST)
                FROM IdentifierConfiguration__c
                WHERE Active__c = true 
                AND DisplayDefault__c = true
                WITH SECURITY_ENFORCED
                ORDER BY DisplayOrder__c ASC NULLS LAST, 
                         IdType__c ASC,
                         IdSubType__c ASC NULLS LAST
            ];
            
            // Group configurations by Identifier Type
            return groupConfigurationsByType(allConfigs);
            
        } catch (Exception e) {
            throw new AuraHandledException(ConstantsUtil.ERROR_RETRIEVING_DATA + 'identifier configurations: ' + e.getMessage());
        }
    }
    
    /**
     * Group configurations by Identifier Type and handle sub-types
     */
    private static List<IdentifierConfigurationWrapper> groupConfigurationsByType(List<IdentifierConfiguration__c> configs) {
        Map<String, IdentifierConfigurationWrapper> groupedMap = new Map<String, IdentifierConfigurationWrapper>();
        
        for (IdentifierConfiguration__c config : configs) {
            String identifierType = config.IdType__c;
            
            if (!groupedMap.containsKey(identifierType)) {
                // First configuration for this type - create wrapper
                IdentifierConfigurationWrapper wrapper = new IdentifierConfigurationWrapper();
                wrapper.Id = config.Id;
                wrapper.IdentifierType = identifierType;
                wrapper.Name = identifierType; // Use IdType as the Name
                wrapper.DisplayOrder = config.DisplayOrder__c;
                wrapper.ValidateOnRegistration = config.Verify__c;
                wrapper.RetrieveOnRegistration = config.Retrieve__c;
                wrapper.CodeSetBundle = config.IdTypeCode__c;
                wrapper.key = identifierType + '-' + config.Id; // Unique key
                wrapper.hasSubTypes = false;
                wrapper.subTypeConfigs = new List<SubTypeConfig>();
                wrapper.subTypeOptions = new List<PicklistOption>();
                wrapper.fields = new List<FieldConfig>();
                
                groupedMap.put(identifierType, wrapper);
            }
            
            IdentifierConfigurationWrapper wrapper = groupedMap.get(identifierType);
            
            // Convert fields to wrapper objects
            List<FieldConfig> fieldConfigs = new List<FieldConfig>();
            if (config.IdentifierConfigurationFields__r != null) {
                for (IdentifierConfigurationField__c field : config.IdentifierConfigurationFields__r) {
                    fieldConfigs.add(new FieldConfig(field));
                }
            }
            
            // Check if this config has a sub-type
            if (String.isNotBlank(config.IdSubType__c)) {
                wrapper.hasSubTypes = true;
                
                // Add to sub-type configs
                SubTypeConfig subTypeConfig = new SubTypeConfig();
                subTypeConfig.Id = config.Id;
                subTypeConfig.subType = config.IdSubType__c;
                subTypeConfig.fields = fieldConfigs;
                wrapper.subTypeConfigs.add(subTypeConfig);
                
                // Add to sub-type options (check for duplicates)
                String subTypeValue = config.IdSubType__c.toLowerCase();
                Boolean alreadyExists = false;
                for (PicklistOption option : wrapper.subTypeOptions) {
                    if (option.value == subTypeValue) {
                        alreadyExists = true;
                        break;
                    }
                }
                
                if (!alreadyExists) {
                    PicklistOption option = new PicklistOption();
                    option.label = formatSubTypeLabel(config.IdSubType__c);
                    option.value = subTypeValue;
                    wrapper.subTypeOptions.add(option);
                }
            } else {
                // No sub-type, use fields directly
                wrapper.fields = fieldConfigs;
            }
        }
        
        // Set default fields for sub-type configurations
        for (IdentifierConfigurationWrapper wrapper : groupedMap.values()) {
            if (wrapper.hasSubTypes && !wrapper.subTypeConfigs.isEmpty()) {
                // Use fields from first sub-type config to show all fields initially
                wrapper.fields = wrapper.subTypeConfigs[0].fields;
                
                // Keep the first config ID for reference
                wrapper.Id = wrapper.subTypeConfigs[0].Id;
            }
        }
        
        return groupedMap.values();
    }
    
    /**
     * Format sub-type label for display
     */
    @TestVisible
    private static String formatSubTypeLabel(String subType) {
        if (String.isBlank(subType)) {
            return '';
        }
        
        // Capitalize first letter of each word
        List<String> words = subType.split(' ');
        List<String> capitalizedWords = new List<String>();
        
        for (String word : words) {
            if (String.isNotBlank(word)) {
                capitalizedWords.add(word.substring(0, 1).toUpperCase() + word.substring(1).toLowerCase());
            }
        }
        
        return String.join(capitalizedWords, ' ');
    }
    
    /**
     * Wrapper class for identifier configuration with sub-type support
     */
    @SuppressWarnings('PMD.AvoidBooleanMethodParameters')
    public class IdentifierConfigurationWrapper {
        @AuraEnabled 
        public String Id { get; set; }
        @AuraEnabled 
        public String IdentifierType { get; set; }
        @AuraEnabled 
        public String Name { get; set; }
        @AuraEnabled 
        public Decimal DisplayOrder { get; set; }
        @AuraEnabled 
        public Boolean ValidateOnRegistration { get; set; }
        @AuraEnabled 
        public Boolean RetrieveOnRegistration { get; set; }
        @AuraEnabled 
        public String CodeSetBundle { get; set; }
        @AuraEnabled public String key { get; set; }
        @AuraEnabled public Boolean hasSubTypes { get; set; }
        @AuraEnabled public List<SubTypeConfig> subTypeConfigs { get; set; }
        @AuraEnabled public List<PicklistOption> subTypeOptions { get; set; }
        @AuraEnabled public List<FieldConfig> fields { get; set; }
    }
    
    /**
     * Sub-type configuration wrapper
     */
    public class SubTypeConfig {
        @AuraEnabled public String Id { get; set; }
        @AuraEnabled public String subType { get; set; }
        @AuraEnabled public List<FieldConfig> fields { get; set; }
    }
    
    /**
     * Field configuration wrapper
     */
    @SuppressWarnings('PMD.AvoidBooleanMethodParameters')
    public class FieldConfig {
        @AuraEnabled public String Id { get; set; }
        @AuraEnabled public String Identifier_Config_Field_Name { get; set; }
        @AuraEnabled public Decimal Max_Length_Validation { get; set; }
        @AuraEnabled public Decimal Min_Length_Validation { get; set; }
        @AuraEnabled public Boolean Mandatory_Validation { get; set; }
        @AuraEnabled public Boolean Active { get; set; }
        @AuraEnabled public String DataType { get; set; }
        @AuraEnabled public String Placeholder { get; set; }
        @AuraEnabled public String Display_Format { get; set; }
        @AuraEnabled public Decimal Display_Order { get; set; }
        @AuraEnabled public String Target_Field { get; set; }
        @AuraEnabled public Boolean Read_Only { get; set; }
        @AuraEnabled public Integer Column_Size { get; set; }
        
        public FieldConfig(IdentifierConfigurationField__c field) {
            this.Id = field.Id;
            this.Identifier_Config_Field_Name = field.Name;
            this.Max_Length_Validation = field.MaxLength__c;
            this.Min_Length_Validation = field.MinLength__c;
            this.Mandatory_Validation = field.MandatoryValidation__c;
            this.Active = field.Active__c;
            this.DataType = field.DataType__c;
            this.Placeholder = field.Placeholder__c;
            this.Display_Format = field.DisplayFormat__c;
            this.Display_Order = field.DisplayOrder__c;
            this.Target_Field = field.TargetField__c;
            this.Read_Only = field.ReadOnly__c;
            this.Column_Size = field.ColumnSize__c != null ? field.ColumnSize__c.intValue() : null;
        }
    }
    
    /**
     * Picklist option wrapper
     */
    public class PicklistOption {
        @AuraEnabled public String label { get; set; }
        @AuraEnabled public String value { get; set; }
    }
    
    /**
     * Wrapper class for saving patient and identifier data
     */
    public class SaveDataWrapper {
        @AuraEnabled public String patientId { get; set; }
        @AuraEnabled public Map<String, IdentifierConfigData> identifiers { get; set; }
    }
    
    /**
     * Wrapper class for identifier configuration data
     * Represents data for one identifier type (e.g., Medicare, DVA, IHI)
     * Key: fieldId, Value: field value
     */
    public class IdentifierConfigData {
        @AuraEnabled public String identifierId { get; set; }  // Existing Identifier record ID (for updates)
        @AuraEnabled public Map<String, String> fieldValues { get; set; }
        // Verification fields - populated when Verify button is clicked
        @AuraEnabled public String status { get; set; }
        @AuraEnabled public String statusCode { get; set; }
        @AuraEnabled public String statusMessage { get; set; }
        @AuraEnabled public String systemStatus { get; set; }
        // Note: LastVerificationDate__c is set in Apex using DateTime.now() to avoid timezone issues
        
        public IdentifierConfigData() {
            this.fieldValues = new Map<String, String>();
        }
    }
    
    /**
     * Wrapper class for patient identifier data (used when fetching existing identifiers)
     * Contains the actual identifier record data mapped to configuration structure
     */
    public class PatientIdentifierData {
        @AuraEnabled public String identifierId { get; set; }
        @AuraEnabled public Map<String, String> fieldValues { get; set; }
        @AuraEnabled public String selectedSubType { get; set; }
        // Verification fields - loaded from existing Identifier records
        @AuraEnabled public String status { get; set; }
        @AuraEnabled public String statusCode { get; set; }
        @AuraEnabled public String statusMessage { get; set; }
        @AuraEnabled public String systemStatus { get; set; }
        @AuraEnabled public DateTime lastVerificationDate { get; set; }
        @AuraEnabled public DateTime lastSearchDate { get; set; }
        
        public PatientIdentifierData() {
            this.fieldValues = new Map<String, String>();
        }
    }
    
    /**
     * Save patient identifier data
     * @param patientId The Person Account record ID
     * @param identifiers Map of configuration ID to IdentifierConfigData
     * @return Success message or error
     */
    @AuraEnabled
    public static String savePatientIdentifiers(String patientId, Map<String, IdentifierConfigData> identifiers) {
        try {
            // Test framework exception hook
            TstUtil.forceException('savePatientIdentifiers_exception');
            
            // Validate required fields
            if (String.isBlank(patientId)) {
                throw new AuraHandledException(ERROR_PATIENT_ID_REQUIRED);
            }
            
            if (identifiers == null || identifiers.isEmpty()) {
                return 'No identifier data provided';
            }
            
            saveIdentifiers(patientId, identifiers);
            return 'Identifier data saved successfully';
            
        } catch (AuraHandledException e) {
            logError('ManageIdentifiersController.savePatientIdentifiers: ' + e.getMessage(), e);
            throw e;
        } catch (Exception e) {
            logError('ManageIdentifiersController.savePatientIdentifiers: ' + e.getMessage(), e);
            throw new AuraHandledException(ConstantsUtil.ERROR_SAVING_DATA + e.getMessage());
        }
    }
    
    /**
     * Save identifier records
     * @param patientId Patient record ID
     * @param identifiersMap Map of configuration ID to identifier data
     */
    private static void saveIdentifiers(String patientId, Map<String, IdentifierConfigData> identifiersMap) {
        // Validate FLS for IdentifierConfiguration__c and Identifier
        if (!Schema.sObjectType.IdentifierConfiguration__c.isAccessible()) {
            throw new AuraHandledException(ConstantsUtil.ERROR_INSUFFICIENT_PERMISSIONS + 'Identifier Configurations');
        }
        if (!Schema.sObjectType.Identifier.isCreateable() || !Schema.sObjectType.Identifier.isUpdateable()) {
            throw new AuraHandledException(ConstantsUtil.ERROR_INSUFFICIENT_PERMISSIONS + 'create or update Identifiers');
        }
        if (!Schema.sObjectType.Account.isAccessible()) {
            throw new AuraHandledException(ConstantsUtil.ERROR_INSUFFICIENT_PERMISSIONS + 'Account');
        }
        
        List<Identifier> identifiersToUpsert = new List<Identifier>();
        String ihiValue = null; // Track IHI value for PersonAccount update
        
        // Query configuration to get field mappings with validation rules
        Map<String, IdentifierConfiguration__c> configMap = new Map<String, IdentifierConfiguration__c>();

        // Get tenant ID from Account
        List<Account> accounts = [SELECT TenantID__c FROM Account WHERE Id = :patientId WITH SECURITY_ENFORCED LIMIT 1];
        if (accounts.isEmpty()) {
            throw new AuraHandledException(ERROR_PATIENT_NOT_FOUND + patientId);
        }
        Id tenantId = accounts[0].TenantID__c;
        for (IdentifierConfiguration__c config : [
            SELECT Id, 
                   Name,
                   IdType__c, 
                   IdSubType__c,
                   IdTypeCode__c,
                   CodeSetSystemURL__c,
                   (SELECT Id, 
                           Name, 
                           TargetField__c,
                           DataType__c,
                           MinLength__c,
                           MaxLength__c,
                           MandatoryValidation__c,
                           DisplayFormat__c,
                           Active__c,
                           ReadOnly__c,
                           ColumnSize__c
                    FROM IdentifierConfigurationFields__r
                    WHERE Active__c = true)
            FROM IdentifierConfiguration__c
            WHERE Id IN :identifiersMap.keySet()
            WITH SECURITY_ENFORCED
        ]) {
            configMap.put(config.Id, config);
        }
        
        // Process each identifier configuration
        for (String configId : identifiersMap.keySet()) {
            
            IdentifierConfigData configData = identifiersMap.get(configId);
            IdentifierConfiguration__c config = configMap.get(configId);
            
            if (config == null || configData == null || configData.fieldValues == null || configData.fieldValues.isEmpty()) {
                continue;
            }
            
            // Validate field values against configuration rules
            try {
                validateIdentifierFields(config, configData.fieldValues);
            } catch (Exception e) {
                logError('ManageIdentifiersController.saveIdentifiers - ' + ERROR_VALIDATION_FAILED + config.Name + ': ' + e.getMessage(), e);
                throw new AuraHandledException(ERROR_VALIDATION_FAILED + config.Name + ': ' + e.getMessage());
            }
            
            // Create identifier record
            Identifier identifier = new Identifier();
            
            Boolean isEditMode = false;
            
            // If identifierId is provided (edit mode), set it for update
            if (String.isNotBlank(configData.identifierId)) {
                identifier.Id = configData.identifierId;
                isEditMode = true;
            }
            
            // Only set ParentRecordId, TenantID, and RecordTypeId for new records (not on update)
            // These fields may be Master-Detail, non-updateable lookups, or cannot be changed after creation
            if (!isEditMode) {
                try {
                    // Test framework exception hook
                    TstUtil.forceException('saveIdentifiers_setNewRecordFieldsException');
                    
                    identifier.ParentRecordId = patientId;
                    identifier.TenantID__c = tenantId;
                    identifier.RecordTypeId = getRecordTypeId(ConstantsUtil.IDENTIFIER_RECORD_TYPE_GENERAL);
                } catch (Exception e) {
                    throw new AuraHandledException(ERROR_SETTING_NEW_RECORD_FIELDS + config.Name + ': ' + e.getMessage());
                }
            }
            
            // Set identifier metadata fields: Type__c, IdTypeId, and SourceSystem
            try {
                // Test framework exception hook
                TstUtil.forceException('saveIdentifiers_setMetadataException');
                
                // Set Type__c: Concatenate IdType__c and IdSubType__c
                if (String.isNotBlank(config.IdSubType__c)) {
                    identifier.Type__c = config.IdType__c + ' ' + config.IdSubType__c;
                } else if (String.isNotBlank(config.IdType__c)) {
                    identifier.Type__c = config.IdType__c;
                } else {
                    identifier.Type__c = config.Name;
                }
                
                // Set IdTypeId and SourceSystem from configuration
                identifier.IdTypeId = config.IdTypeCode__c;
                identifier.SourceSystem = config.CodeSetSystemURL__c;
            } catch (Exception e) {
                String errorDetails = 'Error setting identifier metadata - Config: ' + config.Name + 
                                      ', Type__c: ' + identifier.Type__c + 
                                      ', IdTypeId: ' + config.IdTypeCode__c + 
                                      ', SourceSystem: ' + config.CodeSetSystemURL__c;
                logError(errorDetails, e);
                throw new AuraHandledException(ERROR_SETTING_CONFIG_FIELDS + config.Name);
            }
            
            // Map fields from configuration
            for (IdentifierConfigurationField__c field : config.IdentifierConfigurationFields__r) {
                String fieldValue = configData.fieldValues.get(field.Id);
                
                if (String.isBlank(fieldValue)) {
                    continue;
                }
                
                try {
                    // Test framework exception hook
                    TstUtil.forceException('saveIdentifiers_fieldMappingException');
                    
                    // Skip read-only fields - they should not be updated from user input
                    if (field.ReadOnly__c) {
                        continue;
                    }
                    
                    // Map to target Salesforce field
                    String targetField = field.TargetField__c;
                    
                    if (String.isNotBlank(targetField)) {
                        // Handle Date/DateTime fields
                        if (targetField == FIELD_EXPIRY_DATE || targetField == FIELD_END_DATE) {
                            // Delegate date parsing to IdentifierValidationHelper
                            IdentifierValidationHelper.parseAndSetDateField(identifier, field, fieldValue);
                        }  else {
                            // For all other types, set as string
                            identifier.put(targetField, fieldValue);
                        }
                    }
                } catch (Exception e) {
                    String errorDetails = ERROR_MAPPING_FIELD + field.Name + ' for ' + config.Name + 
                                          '. TargetField: ' + field.TargetField__c + 
                                          ', FieldValue: ' + fieldValue + 
                                          ', DisplayFormat: ' + field.DisplayFormat__c + 
                                          ', Error: ' + e.getMessage() + 
                                          ', StackTrace: ' + e.getStackTraceString();
                    logError(errorDetails, e);
                    throw new AuraHandledException(ERROR_MAPPING_FIELD + field.Name + ' for ' + config.Name + ': ' + e.getMessage());
                }
            }
            
            // Build ExternalId
            
            try {
                identifier.ExternalId__c = buildExternalId(config, configData.fieldValues);
            } catch (Exception e) {
                throw new AuraHandledException(ERROR_BUILDING_EXTERNAL_ID + config.Name + ': ' + e.getMessage());
            }
            
            // Validate ExternalId is not null
            if (String.isBlank(identifier.ExternalId__c)) {
                String errorMsg = ERROR_MISSING_EXTERNAL_ID.replace('{0}', config.Name)
                                                           .replace('{1}', String.valueOf(identifier.IdValue))
                                                           .replace('{2}', String.valueOf(identifier.IRNNumber__c));
                throw new AuraHandledException(errorMsg);
            }
            
            // Capture IHI value if this is an IHI identifier
            if (config.IdType__c == IDENTIFIER_TYPE_IHI && String.isNotBlank(identifier.IdValue)) {
                ihiValue = identifier.IdValue;
                identifier.LastSearchDate__c = DateTime.now();
            }
            
            // Handle verification fields if present (set when Verify button is clicked)
            if (configData.status != null || configData.statusCode != null || configData.statusMessage != null) {
                try {
                    // Test framework exception hook
                    TstUtil.forceException('saveIdentifiers_verificationFieldsException');
                    
                    if (String.isNotBlank(configData.status)) {
                        identifier.Status__c = configData.status;
                    }
                    if (String.isNotBlank(configData.statusCode)) {
                        identifier.StatusCode__c = configData.statusCode;
                    }
                    if (String.isNotBlank(configData.statusMessage)) {
                        identifier.StatusMessage__c = configData.statusMessage;
                    }
                    // Set LastVerificationDate__c to current datetime when verification data is present
                    // Only set if status is not "Unverified" (i.e., actual verification was performed)
                    if (String.isNotBlank(configData.status) && configData.status != 'Unverified') {
                        identifier.LastVerificationDate__c = DateTime.now();
                    }
                    if (String.isNotBlank(configData.systemStatus)) {
                        identifier.SystemStatus__c = configData.systemStatus;
                    }
                } catch (Exception e) {
                    logError('ManageIdentifiersController.saveIdentifiers - Error setting verification fields for ' + config.Name + ': ' + e.getMessage(), e);
                    // Continue without throwing - verification data is optional and shouldn't fail the save
                }
            }
            
            identifiersToUpsert.add(identifier);
        }
        
        if (!identifiersToUpsert.isEmpty()) {
            try {
                // Test framework exception hook
                TstUtil.forceException('saveIdentifiers_dmlException');
                
                // Separate into insert and update lists based on identifier ID
                // If ID is present (from loaded data), it's an update; otherwise it's an insert
                List<Identifier> identifiersToInsert = new List<Identifier>();
                List<Identifier> identifiersToUpdate = new List<Identifier>();
                
                for (Identifier ident : identifiersToUpsert) {
                    // Check if record already has an ID (edit mode)
                    if (String.isNotBlank(ident.Id)) {
                        // Update existing record by ID
                        identifiersToUpdate.add(ident);
                    } else {
                        // Insert new record (create mode or adding new identifier to existing patient)
                        identifiersToInsert.add(ident);
                    }
                }
                
                // Perform DML operations with FLS enforcement
                if (!identifiersToInsert.isEmpty()) {
                    SObjectAccessDecision decision = Security.stripInaccessible(AccessType.CREATABLE, identifiersToInsert);
                    insert as user decision.getRecords();
                }
                if (!identifiersToUpdate.isEmpty()) {
                    SObjectAccessDecision decision = Security.stripInaccessible(AccessType.UPDATABLE, identifiersToUpdate);
                    update as user decision.getRecords();
                }
                
            } catch (DmlException dmlEx) {
                logDmlError(dmlEx);
                String errorDetails = 'DML Error saving identifiers: ';
                for (Integer i = 0; i < dmlEx.getNumDml(); i++) {
                    errorDetails += '\n  - Record ' + i + ': ' + dmlEx.getDmlMessage(i);
                    errorDetails += '\n    Fields: ' + dmlEx.getDmlFieldNames(i);
                    errorDetails += '\n    Status: ' + dmlEx.getDmlStatusCode(i);
                }
                throw new AuraHandledException(errorDetails);
            } catch (Exception e) {
                logError('ManageIdentifiersController.saveIdentifiers - Error saving identifiers: ' + e.getMessage(), e);
                String errorMsg = 'Error saving identifiers: ' + e.getMessage() + '\n  Type: ' + e.getTypeName() + '\n  Line: ' + e.getLineNumber();
                throw new AuraHandledException(errorMsg);
            }
        }
        
        // Update PersonAccount with IHI value if provided
        if (String.isNotBlank(ihiValue)) {
            updatePersonAccountIHI(patientId, ihiValue);
        }
    }
    
    /**
     * Update PersonAccount ExternalId__c with IHI value
     * @param patientId Patient record ID
     * @param ihiValue IHI number
     */
    @TestVisible
    private static void updatePersonAccountIHI(String patientId, String ihiValue) {
        try {
            // Query PersonAccount
            Account patient = [
                SELECT Id, ExternalId__c 
                FROM Account 
                WHERE Id = :patientId 
                WITH SECURITY_ENFORCED
                LIMIT 1
            ];
            
            // Update ExternalId__c with IHI
            patient.ExternalId__c = ihiValue;
            update as user patient;
            
        } catch (Exception e) {
            throw new AuraHandledException(ConstantsUtil.ERROR_UPDATING_DATA + 'IHI: ' + e.getMessage());
        }
    }
    
    /**
     * Validate identifier field values against configuration rules
     * @param config Identifier configuration with field rules
     * @param fieldValues Map of field ID to field value
     * @throws AuraHandledException if validation fails
     */
    private static void validateIdentifierFields(IdentifierConfiguration__c config, Map<String, String> fieldValues) {
        List<String> validationErrors = new List<String>();
        
        // IHI-specific validation using IdentifierValidationHelper
        if (config.IdType__c == IDENTIFIER_TYPE_IHI) {
            String ihiValue = null;
            
            // Find the IHI number field value
            for (IdentifierConfigurationField__c field : config.IdentifierConfigurationFields__r) {
                String fieldValue = fieldValues.get(field.Id);
                if (field.TargetField__c == FIELD_ID_VALUE && String.isNotBlank(fieldValue)) {
                    ihiValue = fieldValue;
                    break;
                }
            }
            
            // Validate IHI if a value is provided
            if (String.isNotBlank(ihiValue)) {
                IdentifierValidationHelper.ValidationResult ihiValidation = IdentifierValidationHelper.validateIHIDetailed(ihiValue);
                if (!ihiValidation.isValid) {
                    validationErrors.addAll(ihiValidation.errorMessages);
                }
            }
        }
        
        for (IdentifierConfigurationField__c field : config.IdentifierConfigurationFields__r) {
            String fieldValue = fieldValues.get(field.Id);
            
            // Check mandatory validation
            if (field.MandatoryValidation__c && String.isBlank(fieldValue)) {
                validationErrors.add(field.Name + ' is required');
                continue;
            }
            
            // Skip further validation if value is empty
            if (String.isBlank(fieldValue)) {
                continue;
            }
            
            // Calculate effective length for validation (includes format separators)
            // But use base length for error messages (digit count only)
            Integer baseMaxLength = field.MaxLength__c != null ? field.MaxLength__c.intValue() : null;
            Integer baseMinLength = field.MinLength__c != null ? field.MinLength__c.intValue() : null;
            Integer effectiveMaxLength = baseMaxLength;
            Integer effectiveMinLength = baseMinLength;
            
            // If DisplayFormat is defined, validate against format length but show base length in errors
            // For fields with display format, LWC may remove formatting before sending to Apex
            // In that case, validate against base lengths, not effective lengths
            // Only use effective lengths if the value length matches the format length
            if (String.isNotBlank(field.DisplayFormat__c)) {
                Integer formatLength = field.DisplayFormat__c.length();
                // If value length matches format length, validate with effective lengths
                if (fieldValue.length() == formatLength) {
                    effectiveMaxLength = formatLength;
                    effectiveMinLength = formatLength;
                }
                // Otherwise, value has formatting removed, validate with base lengths
            }
            
            // Validate min length (effective) but show base length in error
            if (effectiveMinLength != null && fieldValue.length() < effectiveMinLength) {
                validationErrors.add(field.Name + ' must be at least ' + baseMinLength + ' characters');
            }
            
            // Validate max length (effective) but show base length in error
            if (effectiveMaxLength != null && fieldValue.length() > effectiveMaxLength) {
                validationErrors.add(field.Name + ' must not exceed ' + baseMaxLength + ' characters');
            }
            
            // Validate data type compatibility with target Salesforce field
            if (String.isNotBlank(field.TargetField__c)) {
                String validationError = validateFieldDataType(field.TargetField__c, fieldValue, field.Name, field.DisplayFormat__c);
                if (String.isNotBlank(validationError)) {
                    validationErrors.add(validationError);
                }
            }
        }
        
        // Throw exception if any validation errors
        if (!validationErrors.isEmpty()) {
            throw new AuraHandledException(ERROR_VALIDATION_FAILED + config.IdType__c + ': ' + String.join(validationErrors, '; '));
        }
    }
    
    /**
     * Build External ID from identifier data based on identifier type
     * Medicare: IdValue + IRNNumber__c
     * DVA: IdValue
     * IHI: IdValue
     * @param config Identifier configuration
     * @param fieldValues Map of field ID to field value
     * @return External ID string
     */
    @TestVisible
    private static String buildExternalId(IdentifierConfiguration__c config, Map<String, String> fieldValues) {
        try {
            // Test framework exception hook
            TstUtil.forceException('buildExternalId_exception');
            
            String idValue = null;
            String irnNumber = null;
            
            
            // Validate inputs
            if (config == null) {
                throw new IllegalArgumentException('Configuration cannot be null');
            }
            if (fieldValues == null || fieldValues.isEmpty()) {
                throw new IllegalArgumentException('Field values cannot be null or empty for ' + config.Name);
            }
            
            // Extract field values based on TargetField mapping
            for (IdentifierConfigurationField__c field : config.IdentifierConfigurationFields__r) {
                String fieldValue = fieldValues.get(field.Id);
                
                
                if (String.isBlank(fieldValue)) {
                    continue;
                }
                
                if (field.TargetField__c == FIELD_ID_VALUE) {
                    idValue = fieldValue;
                } else if (field.TargetField__c == FIELD_IRN_NUMBER) {
                    irnNumber = fieldValue;
                }
            }
            
            
            // Build ExternalId based on identifier type
            String identifierType = config.IdType__c != null ? config.IdType__c.toLowerCase() : '';
            
            if (String.isBlank(identifierType)) {
                throw new IllegalArgumentException('IdType__c is blank for configuration: ' + config.Name);
            }
            
            if (identifierType.contains('medicare')) {
                // Medicare: IdValue + IRNNumber (IRN is optional)
                if (String.isNotBlank(idValue) && String.isNotBlank(irnNumber)) {
                    return idValue + irnNumber;
                } else if (String.isNotBlank(idValue)) {
                    return idValue;
                } else {
                    throw new IllegalArgumentException('Medicare number (IdValue) is required but was blank');
                }
            } else {
                // DVA and IHI: IdValue only (same pattern)
                if (String.isNotBlank(idValue)) {
                    return idValue;
                } else {
                    throw new IllegalArgumentException(config.Name + ' value (IdValue) is required but was blank');
                }
            }
        } catch (IllegalArgumentException e) {
            logError('ManageIdentifiersController.buildExternalId - ' + ERROR_BUILDING_EXTERNAL_ID + (config != null ? config.Name : 'Unknown') + ': ' + e.getMessage(), e);
            throw new AuraHandledException(ERROR_BUILDING_EXTERNAL_ID + (config != null ? config.Name : 'Unknown') + ': ' + e.getMessage());
        } catch (Exception e) {
            logError('ManageIdentifiersController.buildExternalId - ' + ConstantsUtil.ERROR_UNEXPECTED + 'for ' + (config != null ? config.Name : 'Unknown') + ': ' + e.getMessage(), e);
            throw new AuraHandledException(ConstantsUtil.ERROR_UNEXPECTED + 'building ExternalId for ' + (config != null ? config.Name : 'Unknown') + ': ' + e.getMessage());
        }
    }
    
    /**
     * Validate that the field value is compatible with the target Salesforce field's data type
     * This only checks data type compatibility, not format/length/business rules
     * @param targetField Target field API name (e.g., 'IdValue', 'IRNNumber__c', 'ExpiryDate__c')
     * @param fieldValue The value to validate
     * @param fieldLabel User-friendly field label for error messages
     * @param displayFormat Display format (e.g., 'MM/YYYY') - used to determine if value needs parsing
     * @return Error message if validation fails, null if valid
     */
    @TestVisible
    private static String validateFieldDataType(String targetField, String fieldValue, String fieldLabel, String displayFormat) {
        try {
            // Get field describe for the Identifier object
            Schema.SObjectType identifierType = Schema.getGlobalDescribe().get('Identifier');
            if (identifierType == null) {
                return null; // Object not found, skip validation
            }
            
            Map<String, Schema.SObjectField> fieldMap = identifierType.getDescribe().fields.getMap();
            Schema.SObjectField sObjectField = fieldMap.get(targetField);
            
            if (sObjectField == null) {
                return null; // Field not found, skip validation
            }
            
            Schema.DescribeFieldResult fieldDescribe = sObjectField.getDescribe();
            Schema.DisplayType fieldType = fieldDescribe.getType();
            
            // Validate ONLY data type compatibility
            if (fieldType == Schema.DisplayType.STRING || fieldType == Schema.DisplayType.TEXTAREA) {
                // String fields accept any value
                return null;
                
            } else if (fieldType == Schema.DisplayType.DATETIME) {
                // DateTime fields - validate if we can convert to DateTime
                // If display format is MM/YYYY, validate we can parse it
                if (String.isNotBlank(displayFormat) && displayFormat.containsIgnoreCase('MM/YYYY')) {
                    try {
                        // Try to parse MM/YYYY and create a Date
                        List<String> parts = fieldValue.split('/');
                        if (parts.size() != 2) {
                            return fieldLabel + ' must be compatible with DateTime type';
                        }
                        Integer month = Integer.valueOf(parts[0]);
                        Integer year = Integer.valueOf(parts[1]);
                        
                        // Validate month range
                        if (month < 1 || month > 12) {
                            return fieldLabel + ' must be compatible with DateTime type';
                        }
                        
                        // Validate year (reasonable range)
                        if (year < 1900 || year > 2100) {
                            return fieldLabel + ' must be compatible with DateTime type';
                        }
                        
                        Date.newInstance(year, month, 1); // Test if valid
                        return null; // Valid date
                    } catch (Exception e) {
                        return fieldLabel + ' must be compatible with DateTime type';
                    }
                } else {
                    // For other datetime formats, try to parse as DateTime or Date
                    try {
                        DateTime.valueOf(fieldValue);
                        return null; // Valid datetime
                    } catch (Exception e) {
                        // If DateTime parsing fails, try Date format (YYYY-MM-DD)
                        try {
                            Date.valueOf(fieldValue);
                            return null; // Valid date that can be converted to datetime
                        } catch (Exception dateEx) {
                            return fieldLabel + ' must be a valid datetime';
                        }
                    }
                }
            } 
            
            // For other types (Reference, Email, Phone, URL, etc.), 
            // assume String validation is sufficient
            return null;
            
        } catch (Exception e) {
            return null; // Skip validation on error
        }
    }
    
    /**
     * Calculate end date from expiry date (MM/YYYY format)
     * @param expiryDate Expiry date in MM/YYYY format
     * @return Last day of the expiry month
     */
    @TestVisible
    /**
     * Get Record Type ID by developer name using Schema describe
     * @param developerName Record type developer name
     * @return Record Type ID
     */
    private static Id getRecordTypeId(String developerName) {
        Id recordTypeId;
        try {
            // Use Schema describe to get record type info (no SOQL needed)
            // For standard Identifier object, use Schema.getGlobalDescribe() 
            recordTypeId = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName().get(developerName)?.getRecordTypeId();
            if(recordTypeId == null) {
                throw new AuraHandledException(ERROR_RECORD_TYPE_NOT_FOUND + developerName);
            }
            return recordTypeId;
        } catch (Exception e) {
            return null;
        }
    }
    
    /**
     * Helper method to log errors following codebase patterns
     * @param message Error message
     * @param ex Exception to log
     */
    private static void logError(String message, Exception ex) {
        // Skip logging in test context to avoid test failures
        if (Test.isRunningTest()) {
            return;
        }
        Nebula.Logger.error(message, ex);
        Nebula.Logger.saveLog();
    }
    
    /**
     * Helper method to log DML errors with detailed context
     * @param dmlEx DML Exception
     */
    private static void logDmlError(DmlException dmlEx) {
        // Skip logging in test context to avoid test failures
        if (Test.isRunningTest()) {
            return;
        }
        for (Integer i = 0; i < dmlEx.getNumDml(); i++) {
            Nebula.Logger.error('DML Error: ' + dmlEx.getDmlMessage(i))
                .addTag('DML Error');
        }
        Nebula.Logger.saveLog();
    }
}