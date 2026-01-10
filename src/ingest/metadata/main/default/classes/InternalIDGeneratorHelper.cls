/**
 * @description Helper class for generating internal IDs with Luhn check digit
 * This class generates patient internal IDs using a prefix from custom settings
 * and appends a Luhn check digit for validation
 * This class uses 'without sharing' to allow read-only PatientID field updates
 * that regular users don't have write access to
 * @group Utility Classes
 * @see IdentifierUtility
 */
@namespaceAccessible
public without sharing class InternalIDGeneratorHelper {
    
    // Constants for record type and field names
    private static final String PATIENT_RECORD_TYPE = 'Patient';
    private static final String SOURCE_SYSTEM_INTERNAL = 'Internal';
    
    // Constants for logger tags
    private static final String TAG_INTERNAL_ID_GENERATION = 'Internal ID Generation';
    private static final String TAG_SKIP = 'Skip';
    private static final String TAG_CONFIG_ERROR = 'Configuration Error';
    private static final String TAG_SUCCESS = 'Success';
    private static final String TAG_CONTACT_UPDATE = 'Contact Update';
    private static final String TAG_IDENTIFIER_CREATION = 'Identifier Creation';
    private static final String TAG_EXCEPTION = 'Exception';
    private static final String TAG_CLEANUP_EXCEPTION = 'Cleanup Exception';
    private static final String TAG_DML_LIMIT_EXCEEDED = 'DML Limit Exceeded';
    
    // Constants for error messages
    private static final String ERROR_ID_PREFIX_NOT_FOUND = 'ID Prefix not found in InternalIdentifierConfig__c custom setting';
    private static final String ERROR_CANNOT_CREATE_COUNTER = 'Cannot create counter records: Operation would exceed DML row limit. Remaining: {0}, Required: {1}';
    private static final String ERROR_CANNOT_DELETE_COUNTER = 'Cannot delete counter records: Operation would exceed DML row limit. Remaining: {0}, Required: {1}';
    private static final String ERROR_IN_GENERATOR = 'Error in internalIDGenerator: {0} - Stack Trace: {1}';
    private static final String ERROR_CLEANUP_COUNTER = 'Error cleaning up counter records: {0}';
    
    // Constants for log messages
    private static final String LOG_SKIPPING_ACCOUNT = 'Skipping Account {0} - PatientID already exists: {1}';
    private static final String LOG_GENERATED_PATIENT_ID = 'Generated Patient ID: {0} for Account: {1}';
    private static final String LOG_UPDATED_CONTACTS = 'Updated {0} Contact records with Patient IDs';
    private static final String LOG_CREATED_IDENTIFIERS = 'Created {0} Identifier records';
    
    // Constants for regex pattern
    private static final String REGEX_NON_NUMERIC = '[^0-9]';
    
    /**
     * @description Generates internal IDs for Person Account records synchronously
     * Creates counter records, retrieves auto-number values, calculates Luhn check digit,
     * updates Contact records, creates Identifier records, and deletes counter records
     * This method should be called from afterInsert context to ensure PersonContactId is available
     * @param accounts List of Account records to process
     */
    @namespaceAccessible
    public static void internalIDGenerator(List<Account> accounts) {
        List<PatientIdCounter__c> counterRecordsToDelete = new List<PatientIdCounter__c>();
        
        try {
            // Validate input
            if (accounts == null || accounts.isEmpty()) {
                return;
            }
            
            // Get Patient RecordType ID
            Id patientRecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get(PATIENT_RECORD_TYPE)?.getRecordTypeId();
                
            // Get Account IDs to query
            Set<Id> accountIds = new Set<Id>();
            for (Account acc : accounts) {
                if (acc.Id != null) {
                    accountIds.add(acc.Id);
                }
            }
            
            if (accountIds.isEmpty()) {
                return;
            }
            
            // Query Account records to get PersonContactId and check existing PatientID
            // Only get Patient PersonAccounts that don't already have a PatientID
            Map<Id, Account> accountsWithContactId = new Map<Id, Account>([
                SELECT Id, PersonContactId, RecordTypeId, IsPersonAccount
                FROM Account
                WHERE Id IN :accountIds
                AND IsPersonAccount = true
                AND RecordTypeId = :patientRecordTypeId
                AND PersonContactId != null
                WITH SYSTEM_MODE
            ]);
            
            if (accountsWithContactId.isEmpty()) {
                return;
            }
            
            // Query Contact records to check if PatientID already exists
            Set<Id> contactIds = new Set<Id>();
            for (Account acc : accountsWithContactId.values()) {
                if (acc.PersonContactId != null) {
                    contactIds.add(acc.PersonContactId);
                }
            }
            
            Map<Id, Contact> contactMap = new Map<Id, Contact>([
                SELECT Id, PatientID__c
                FROM Contact
                WHERE Id IN :contactIds
                WITH SYSTEM_MODE
            ]);
            
            // Filter out accounts that already have a PatientID
            List<Account> accountsNeedingId = new List<Account>();
            for (Account acc : accountsWithContactId.values()) {
                Contact personContact = contactMap.get(acc.PersonContactId);
                    
                if (personContact == null || String.isBlank(personContact.PatientID__c)) {
                    accountsNeedingId.add(acc);
                } else {
                    Nebula.Logger.info(String.format(LOG_SKIPPING_ACCOUNT, new List<String>{acc.Id, personContact.PatientID__c}))
                        .addTag(TAG_INTERNAL_ID_GENERATION)
                        .addTag(TAG_SKIP);
                }
            }
            
            if (accountsNeedingId.isEmpty()) {
                return;
            }
            
            accountsWithContactId = new Map<Id, Account>(accountsNeedingId);
            
            // Get the prefix from custom setting
            String idPrefix = getIdPrefixFromCustomSetting();
            
            if (String.isBlank(idPrefix)) {
                Nebula.Logger.error(ERROR_ID_PREFIX_NOT_FOUND)
                    .addTag(TAG_INTERNAL_ID_GENERATION)
                    .addTag(TAG_CONFIG_ERROR);
                return;
            }
            
            // Create counter records to get auto-numbers
            Map<Id, PatientIdCounter__c> accountToCounterMap = createCounterRecords(new List<Account>(accountsWithContactId.values()));
            counterRecordsToDelete.addAll(accountToCounterMap.values());
            
            // Generate Patient IDs and prepare Contact updates
            List<Contact> contactsToUpdate = new List<Contact>();
            List<IdentifierUtility.IdentifierWrapper> identifiersToCreate = new List<IdentifierUtility.IdentifierWrapper>();
            
            for (Account acc : accountsWithContactId.values()) {
                PatientIdCounter__c counterRecord = accountToCounterMap.get(acc.Id);
                
                if (counterRecord != null && String.isNotBlank(counterRecord.Name)) {
                    // Extract the base number from the auto-number field
                    String baseNumber = extractBaseNumber(counterRecord.Name);
                    
                    // Calculate check digit
                    String checkDigit = calculateLuhnCheckDigit(baseNumber);
                    
                    // Generate the final Patient ID
                    String patientId = idPrefix + baseNumber + checkDigit;
                    
                    // Update contact with generated Patient ID
                    Contact contactWithPatientId = new Contact();
                    contactWithPatientId.Id = acc.PersonContactId;
                    contactWithPatientId.PatientID__c = patientId;
                    contactWithPatientId.PatientIdCounter__c = counterRecord.Name;
                    contactsToUpdate.add(contactWithPatientId);
                    
                    // Prepare Identifier record data
                    IdentifierUtility.IdentifierWrapper idWrapper = new IdentifierUtility.IdentifierWrapper();
                    idWrapper.idValue = patientId;
                    idWrapper.parentRecordId = acc.Id;
                    idWrapper.sourceSystem = SOURCE_SYSTEM_INTERNAL;
                    idWrapper.externalId = patientId;
                    identifiersToCreate.add(idWrapper);
                    
                    Nebula.Logger.info(String.format(LOG_GENERATED_PATIENT_ID, new List<String>{patientId, acc.Id}))
                        .addTag(TAG_INTERNAL_ID_GENERATION)
                        .addTag(TAG_SUCCESS);
                }
            }
            
            // Update contacts with Patient IDs synchronously
            if (!contactsToUpdate.isEmpty()) {
                update as system contactsToUpdate;
                
                Nebula.Logger.info(String.format(LOG_UPDATED_CONTACTS, new List<String>{String.valueOf(contactsToUpdate.size())}))
                    .addTag(TAG_INTERNAL_ID_GENERATION)
                    .addTag(TAG_CONTACT_UPDATE);
            }
            
            // Create Identifier records synchronously
            if (!identifiersToCreate.isEmpty()) {
                IdentifierUtility.createIdentifier(identifiersToCreate);
                
                Nebula.Logger.info(String.format(LOG_CREATED_IDENTIFIERS, new List<String>{String.valueOf(identifiersToCreate.size())}))
                    .addTag(TAG_INTERNAL_ID_GENERATION)
                    .addTag(TAG_IDENTIFIER_CREATION);
            }
            
            // Delete counter records after successful processing
            if (!counterRecordsToDelete.isEmpty()) {
                deleteCounterRecords(counterRecordsToDelete);
            }
            
        } catch (Exception e) {
            String errorMsg = String.format(ERROR_IN_GENERATOR, new List<String>{e.getMessage(), e.getStackTraceString()});
            Nebula.Logger.error(errorMsg)
                .addTag(TAG_INTERNAL_ID_GENERATION)
                .addTag(TAG_EXCEPTION);
        }
    }
    
    /**
     * @description Creates PatientIdCounter__c records to generate auto-number values
     * @param accounts List of Account records to create counters for
     * @return Map of Account IDs to their corresponding counter records
     */
    @namespaceAccessible
    @TestVisible
    public static Map<Id, PatientIdCounter__c> createCounterRecords(List<Account> accounts) {
        List<PatientIdCounter__c> counterRecords = new List<PatientIdCounter__c>();
        
        // Create counter records for each account
        for (Account acc : accounts) {
            PatientIdCounter__c counter = new PatientIdCounter__c();
            counterRecords.add(counter);
        }
        
        // Check if inserting these counter records would exceed DML row limit
        if (!counterRecords.isEmpty()) {
            Integer currentDmlRows = Limits.getDmlRows();
            Integer dmlRowLimit = Limits.getLimitDmlRows();
            Integer remainingDmlRows = dmlRowLimit - currentDmlRows;
            
            if (counterRecords.size() > remainingDmlRows) {
                String errorMsg = String.format(ERROR_CANNOT_CREATE_COUNTER, new List<String>{String.valueOf(remainingDmlRows), String.valueOf(counterRecords.size())});
                Nebula.Logger.error(errorMsg)
                    .addTag(TAG_INTERNAL_ID_GENERATION)
                    .addTag(TAG_DML_LIMIT_EXCEEDED);
                throw new System.LimitException(errorMsg);
            }
            
            // Insert counter records to get auto-number values
            insert as system counterRecords;
            
            // Re-query to get the auto-number Name field populated
            Set<Id> counterIds = new Set<Id>();
            for (PatientIdCounter__c counter : counterRecords) {
                counterIds.add(counter.Id);
            }
            
            counterRecords = [
                SELECT Id, Name
                FROM PatientIdCounter__c
                WHERE Id IN :counterIds
                WITH SYSTEM_MODE
            ];
        }
        
        // Create map of Account ID to Counter record
        Map<Id, PatientIdCounter__c> accountToCounterMap = new Map<Id, PatientIdCounter__c>();
        for (Integer i = 0; i < accounts.size(); i++) {
            if (i < counterRecords.size()) {
                accountToCounterMap.put(accounts[i].Id, counterRecords[i]);
            }
        }
        
        return accountToCounterMap;
    }
    
    /**
     * @description Deletes PatientIdCounter__c records after ID generation
     * @param counterRecords List of counter records to delete
     */
    @namespaceAccessible
    @TestVisible
    public static void deleteCounterRecords(List<PatientIdCounter__c> counterRecords) {
        if (!counterRecords.isEmpty()) {
            // Check if deleting these records would exceed DML row limit
            Integer currentDmlRows = Limits.getDmlRows();
            Integer dmlRowLimit = Limits.getLimitDmlRows();
            Integer remainingDmlRows = dmlRowLimit - currentDmlRows;
            
            if (counterRecords.size() > remainingDmlRows) {
                String errorMsg = String.format(ERROR_CANNOT_DELETE_COUNTER, new List<String>{String.valueOf(remainingDmlRows), String.valueOf(counterRecords.size())});
                Nebula.Logger.error(errorMsg)
                    .addTag(TAG_INTERNAL_ID_GENERATION)
                    .addTag(TAG_DML_LIMIT_EXCEEDED);
                throw new System.LimitException(errorMsg);
            }
            
            delete as system counterRecords;
        }
    }
    
    /**
     * @description Retrieves the ID prefix from custom setting
     * @return String The ID prefix configured in InternalIdentifierConfig__c
     */
    @TestVisible
    private static String getIdPrefixFromCustomSetting() {
        InternalIdentifierConfig__c config = InternalIdentifierConfig__c.getOrgDefaults();
        
        if (config != null && String.isNotBlank(config.IdPrefix__c)) {
            return config.IdPrefix__c;
        }
        
        return null;
    }
    
    /**
     * @description Extracts the numeric base number from the autonumber field
     * Removes any non-numeric characters to get the base number
     * Preserves the original length of the counter value
     * @param counterValue The autonumber value from PatientIdCounter__c field
     * @return String The numeric base number with original length preserved
     */
    @TestVisible
    private static String extractBaseNumber(String counterValue) {
        // Remove any non-numeric characters, keeping original length
        String numericOnly = counterValue.replaceAll(REGEX_NON_NUMERIC, '');
        return numericOnly;
    }
    
    /**
     * @description Calculates the Luhn check digit for the given base number
     * @param baseNumber The base number as a string (can be any length)
     * @return String The calculated check digit
     */
    @TestVisible
    private static String calculateLuhnCheckDigit(String baseNumber) {
        Integer sum = 0;
        // Process digits from right to left
        for (Integer i = baseNumber.length() - 1; i >= 0; i--) {
            Integer digit = Integer.valueOf(baseNumber.substring(i, i + 1));
            // Double every second digit from the right (odd positions when counting from 1)
            Integer positionFromRight = baseNumber.length() - i;
            if (Math.mod(positionFromRight, 2) == 1) {
                digit *= 2;
                if (digit > 9) {
                    digit = digit - 9; // Equivalent to adding the digits
                }
            }
            sum += digit;
        }
        // Calculate check digit
        Integer checkDigit = (10 - Math.mod(sum, 10));
        if (checkDigit == 10) {
            checkDigit = 0;
        }
        return String.valueOf(checkDigit);
    }
}