/**
 * @description Utility class for creating Identifier records
 * Provides reusable methods for creating internal identifier records
 * with proper field mappings and validations
 * @group Utility Classes
 * @see InternalIDGeneratorHelper
 */
@namespaceAccessible
public with sharing class IdentifierUtility {
    
    // Constants for default values
    private static final String DEFAULT_SOURCE_SYSTEM = 'Internal';
    private static final String SYSTEM_STATUS_ACTIVE = 'Active';
    
    // Constants for record types and code set names
    private static final String NON_TERMINOLOGY_RECORD_TYPE = 'NonTerminology';
    private static final String PATIENT_INTERNAL_IDENTIFIER_NAME = '%Patient internal identifier%';
    
    // Constants for logger tags
    private static final String TAG_IDENTIFIER_CREATION = 'Identifier Creation';
    private static final String TAG_INPUT_VALIDATION = 'Input Validation';
    private static final String TAG_DATA_VALIDATION = 'Data Validation';
    private static final String TAG_CODESET_ERROR = 'CodeSet Error';
    private static final String TAG_CODESET_WARNING = 'CodeSet Warning';
    private static final String TAG_SUCCESS = 'Success';
    private static final String TAG_EXCEPTION = 'Exception';
    private static final String TAG_QUERY_ERROR = 'Query Error';
    
    // Constants for log messages
    private static final String LOG_WRAPPER_EMPTY = 'IdentifierWrapper list is null or empty. Skipping identifier creation.';
    private static final String LOG_WRAPPER_INVALID = 'Invalid IdentifierWrapper data. Skipping.';
    private static final String LOG_CREATED_IDENTIFIERS = 'Successfully created {0} Identifier records';
    private static final String LOG_ID_TYPE_NOT_FOUND = 'PI - Patient internal identifier not found in CodeSetBundle';
    
    // Constants for error messages
    private static final String ERROR_ID_TYPE_NOT_FOUND = 'PI - Patient internal identifier type not found in CodeSetBundle';
    private static final String ERROR_IN_CREATE_IDENTIFIER = 'Error in createIdentifier: {0} - Stack Trace: {1}';
    private static final String ERROR_QUERY_CODESET = 'Error querying CodeSetBundle: {0}';
    
    
    /**
     * @description Wrapper class to hold identifier data
     */
    public class IdentifierWrapper {
        public String idValue { get; set; }
        public Id parentRecordId { get; set; }
        public String sourceSystem { get; set; }
        public String externalId { get; set; }
        
        public IdentifierWrapper() {
            this.sourceSystem = DEFAULT_SOURCE_SYSTEM;
        }
    }
    
    /**
     * @description Creates Identifier records based on the provided data
     * Maps fields according to the specification:
     * - IdValue: from Contact.PatientID__c
     * - EndDate: Blank
     * - Status__c: Blank
     * - ParentRecordId: PersonAccountId
     * - SourceSystem: Internal
     * - IdTypeId: PI - Patient internal identifier
     * - SystemStatus__c: Active
     * - ExternalId__c: from Contact.PatientID__c
     * - Type__c: Query from Identifier_Configuration__c where IDFhirType__c = IdTypeId
     * - RecordType: Non-Terminology
     * @param identifierWrappers List of IdentifierWrapper objects containing data for identifier creation
     */
    @namespaceAccessible
    public static void createIdentifier(List<IdentifierWrapper> identifierWrappers) {
        try {
            // Validate input
            if (identifierWrappers == null || identifierWrappers.isEmpty()) {
                Nebula.Logger.warn(LOG_WRAPPER_EMPTY)
                    .addTag(TAG_IDENTIFIER_CREATION)
                    .addTag(TAG_INPUT_VALIDATION);
                return;
            }
            
            // Get the Non-Terminology record type
            Id nonTerminologyRecordTypeId = getNonTerminologyRecordType();
            
            
            // Get the PI (Patient Internal) identifier type ID from CodeSet
            Id patientInternalIdTypeId = getPatientInternalIdentifierType();
            
            if (patientInternalIdTypeId == null) {
                Nebula.Logger.error(ERROR_ID_TYPE_NOT_FOUND)
                    .addTag(TAG_IDENTIFIER_CREATION)
                    .addTag(TAG_CODESET_ERROR);
                return; // Exit early if identifier type not found
            }
            
            // Query Identifier_Configuration__c for Type__c field
            Map<Id, String> idToIdTypeMap = getIdentifierConfigurations(patientInternalIdTypeId);
            
            // Prepare Identifier records for insertion
            List<Identifier> identifiersToInsert = new List<Identifier>();
            
            for (IdentifierWrapper wrapper : identifierWrappers) {
                if (wrapper == null || String.isBlank(wrapper.idValue) || wrapper.parentRecordId == null) {
                    Nebula.Logger.warn(LOG_WRAPPER_INVALID)
                        .addTag(TAG_IDENTIFIER_CREATION)
                        .addTag(TAG_DATA_VALIDATION);
                    continue;
                }
                
                Identifier identifier = new Identifier();
                
                // Map fields according to specification
                identifier.IdValue = wrapper.idValue;
                identifier.ParentRecordId = wrapper.parentRecordId;
                identifier.SourceSystem = wrapper.sourceSystem;
                identifier.SystemStatus__c = SYSTEM_STATUS_ACTIVE;
                identifier.ExternalId__c = wrapper.externalId;
                identifier.RecordTypeId = nonTerminologyRecordTypeId;
                identifier.IdTypeId = patientInternalIdTypeId;
                
                // Set Type__c from Identifier_Configuration__c if available
                if (idToIdTypeMap.containsKey(patientInternalIdTypeId)) {
                    identifier.Type__c = idToIdTypeMap.get(patientInternalIdTypeId);
                }
                
                // EndDate and Status__c are left blank as per specification
                
                identifiersToInsert.add(identifier);
            }
            
            // Insert Identifier records
            if (!identifiersToInsert.isEmpty()) {
                insert as system identifiersToInsert;
                
                Nebula.Logger.info(String.format(LOG_CREATED_IDENTIFIERS, new List<String>{String.valueOf(identifiersToInsert.size())}))
                    .addTag(TAG_IDENTIFIER_CREATION)
                    .addTag(TAG_SUCCESS);
            }
            
        } catch (Exception e) {
            String errorMsg = String.format(ERROR_IN_CREATE_IDENTIFIER, new List<String>{e.getMessage(), e.getStackTraceString()});
            Nebula.Logger.error(errorMsg)
                .addTag(TAG_IDENTIFIER_CREATION)
                .addTag(TAG_EXCEPTION);
        }
    }
    
    /**
     * @description Retrieves the Non-Terminology RecordType ID for Identifier object
     * @return Id The RecordType ID for Non-Terminology
     */
    @TestVisible
    private static Id getNonTerminologyRecordType() {
        Schema.RecordTypeInfo rtInfo = Schema.SObjectType.Identifier
            .getRecordTypeInfosByDeveloperName()
            .get(NON_TERMINOLOGY_RECORD_TYPE);
        
        if (rtInfo != null) {
            return rtInfo.getRecordTypeId();
        }
        return null;            
    }
    
    /**
     * @description Retrieves the PI (Patient Internal) identifier type from CodeSetBundle
     * @return Id The CodeSetBundle ID for PI identifier type
     */
    @TestVisible
    private static Id getPatientInternalIdentifierType() {
        try {
            // Query CodeSetBundle for PI - Patient internal identifier
            
            List<CodeSetBundle> codeSetBundles = [
                SELECT Id, Name
                FROM CodeSetBundle
                where Name LIKE :PATIENT_INTERNAL_IDENTIFIER_NAME
                WITH SYSTEM_MODE
                LIMIT 1
            ];
            
            if (!codeSetBundles.isEmpty()) {
                return codeSetBundles[0].Id;
            }
            
            Nebula.Logger.warn(LOG_ID_TYPE_NOT_FOUND)
                .addTag(TAG_IDENTIFIER_CREATION)
                .addTag(TAG_CODESET_WARNING);
            return null;
            
        } catch (Exception e) {
            String errorMsg = String.format(ERROR_QUERY_CODESET, new List<String>{e.getMessage()});
            Nebula.Logger.error(errorMsg)
                .addTag(TAG_IDENTIFIER_CREATION)
                .addTag(TAG_QUERY_ERROR);
            return null;
        }
    }
    
    /**
     * @description Queries Identifier_Configuration__c to get Type__c mappings
     * @param idTypeId The IdTypeId to query for
     * @return Map of IdTypeId to IDFhirType__c value
     */
    @TestVisible
    private static Map<Id, String> getIdentifierConfigurations(Id idTypeId) {
        Map<Id, String> idToIdTypeMap = new Map<Id, String>();
        
        if (idTypeId == null) {
            return idToIdTypeMap;
        }
        
        List<IdentifierConfiguration__c> configs = [
            SELECT Id, IdTypeCode__c
            FROM IdentifierConfiguration__c
            WHERE IdTypeCode__c = :idTypeId
            WITH USER_MODE
            LIMIT 1
        ];
        
        if (!configs.isEmpty() && String.isNotBlank(configs[0].IdTypeCode__c)) {
            idToIdTypeMap.put(configs[0].IdTypeCode__c, configs[0].Id);
        }
        
        return idToIdTypeMap;
            
    }
}