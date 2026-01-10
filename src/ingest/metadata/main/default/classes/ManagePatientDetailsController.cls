/**
 * @description Controller for ManagePatientDetails LWC
 * Handles patient demographic updates with proper security and validation
 * @author Telstra Health
 * @date 2024
 */
public with sharing class ManagePatientDetailsController {

    // Constants for better maintainability and PMD compliance
    private static final String PERMISSION_MANAGE_PATIENTS = 'RegisterPatientPermission';
    private static final String SUCCESS_MESSAGE = 'Patient details updated successfully';
    private static final String ERROR_MESSAGE = 'Error updating patient details';
    
    // Validation patterns added
    private static final String NAME_REGEX_PATTERN = '^(?=.*[a-zA-Z0-9])[a-zA-Z0-9\\s\'\\-]+$';
    private static final String EMAIL_REGEX_PATTERN = '^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\\.[a-zA-Z]{2,}$';
    
    // Date validation constants
    private static final Integer MAX_AGE_YEARS = 130;
    private static final Integer MIN_AGE_YEARS = 0;

    /**
     * @description Wrapper class for Patient Data
     */
    @SuppressWarnings('PMD.AvoidBooleanMethodParameters') // Boolean properties required for LWC data binding, UI flags, and operation status
    public class PatientDataWrapper {
        @AuraEnabled public String accountId { get; set; }
        @AuraEnabled public String contactId { get; set; }
        @AuraEnabled public String personContactId { get; set; }
        @AuraEnabled public String patientId { get; set; }
        
        // Basic Information
        @AuraEnabled public String salutation { get; set; }
        @AuraEnabled public Boolean singleNameOnly { get; set; }
        @AuraEnabled public String firstName { get; set; }
        @AuraEnabled public String middleName { get; set; }
        @AuraEnabled public String lastName { get; set; }
        @AuraEnabled public String preferredName { get; set; }
        @AuraEnabled public Boolean pseudonymousName { get; set; }
        @AuraEnabled public Date birthdate { get; set; }
        @AuraEnabled public Boolean estimated { get; set; }
        @AuraEnabled public String gender { get; set; }
        
        // Code Set Values - Store both ID and Name
        @AuraEnabled public String genderIdentity { get; set; }
       
        @AuraEnabled public String pronoun { get; set; }
      
        
        // Deceased Information
        @AuraEnabled public Boolean deceased { get; set; }
        @AuraEnabled public Datetime deceasedDate { get; set; }
        
        // Contact Details
        @AuraEnabled public String email { get; set; }
        @AuraEnabled public String mobilePhone { get; set; }
        @AuraEnabled public String homePhone { get; set; }
        @AuraEnabled public String workPhone { get; set; }
        
        // Cultural Background
        @AuraEnabled public String indigenousStatus { get; set; }
        @AuraEnabled public String preferredLanguage { get; set; }
       
        @AuraEnabled public Boolean interpreterRequired { get; set; }
        @AuraEnabled public String countryOfBirth { get; set; }
  
        @AuraEnabled public Date yearOfArrival { get; set; }
    }
    /**
     * @description Checks if current user has required permission
     * @return Boolean indicating if user has permission
     */
    @AuraEnabled(cacheable=true)
    public static Boolean checkUserAccess() {
        return hasRequiredPermission();
    }

    /**
     * @description Checks if patient has an active pseudonym (Anonymous PersonName with no EndDate)
     * @param accountId The Account ID (Person Account)
     * @return Boolean indicating if active pseudonym exists
     */
    @AuraEnabled(cacheable=false)
    public static Boolean hasActivePseudonym(String accountId) {
        try {
            if (String.isBlank(accountId)) {
                return false;
            }

            // Query for PersonName records with NameUsageType = 'Anonymous' and EndDate = null
            List<PersonName> pseudonymRecords = [
                SELECT Id 
                FROM PersonName 
                WHERE ParentRecordId = :accountId 
                AND NameUsageType = 'Anonymous'
                AND EndDate = null
                WITH USER_MODE
                LIMIT 1
            ];

            return !pseudonymRecords.isEmpty();
        } catch (Exception e) {
            Nebula.Logger.error('Error checking for active pseudonym: ' + e.getMessage(), e);
            Nebula.Logger.saveLog();
            return false;
        }
    }

    /**
     * @description Checks if current user has required permission
     * @return Boolean indicating if user has permission
     */
    private static Boolean hasRequiredPermission() {
        Map<String, Boolean> permissionCheck = AccessCheckerService.customPermissionCheck(
            new Set<String>{PERMISSION_MANAGE_PATIENTS}
        );
        return permissionCheck.get(PERMISSION_MANAGE_PATIENTS) == true;
    }

    /**
     * @description Retrieves patient details for the given Account ID
     * @param accountId The Account ID (Person Account)
     * @return Map containing patient details
     */
    @AuraEnabled(cacheable=false)
    public static Map<String, Object> getPatientDetails(String accountId) {
        Map<String, Object> result = new Map<String, Object>();
        
        try {
            if (String.isBlank(accountId)) {
                throw new AuraHandledException('Account ID is required');
            }

         
            // Query the Person Account and related Contact
            List<Account> accounts = [
                SELECT Id, PersonContactId, Salutation, FirstName, MiddleName, 
                      LastName, PersonEmail, PersonMobilePhone, PersonHomePhone, 
                       PersonOtherPhone, PersonBirthdate, PersonGender
                FROM Account 
                WHERE Id = :accountId 
                AND IsPersonAccount = true
                WITH USER_MODE
                LIMIT 1 
            ];
         
			
            if (accounts.isEmpty()) {
                throw new AuraHandledException('Patient account not found');
            }

            Account personAccount = accounts[0];
            // Query the Contact for additional fields including CodeSetBundle lookups
            List<Contact> contacts = [
                SELECT Id, PatientID__c, Salutation, SingleNameOnly__c, FirstName, MiddleName, 
                       LastName, PreferredName__c, PseudonymousName__c, 
                       Birthdate, BirthdateAccuracyIndicator__c, 
                       Gender, GenderIdentity__c, GenderIdentity__r.Name, 
                       Pronoun__c, Pronoun__r.Name,
                       Deceased__c, DeceasedDate,
                       Email, MobilePhone, HomePhone, 
                        otherPhone,
                       IndigenousStatus__c, 
                       PreferredLanguage__c,
                       PreferredLanguage__r.Name,
                       InterpreterRequired__c, 
                       CountryOfBirth__c, CountryOfBirth__r.Name,
                       DateOfArrival__c
                FROM Contact 
                WHERE Id = :personAccount.PersonContactId
                WITH USER_MODE
                LIMIT 1
            ];
            if (contacts.isEmpty()) {
                throw new AuraHandledException('Patient contact not found');
            }

            Contact patientContact = contacts[0];
            
            // Build the patient data wrapper
            PatientDataWrapper patientData = buildPatientDataWrapper(personAccount, patientContact);
            // Build the result map
            result.put('success', true);
            result.put('patientData', patientData);

            return result;
          
        } catch (Exception e) {
            Nebula.Logger.error('Error retrieving patient details: ' + e.getMessage(), e);
            result.put('success', false);
            result.put('error', e.getMessage());
            return result;
        } finally {
            Nebula.Logger.saveLog();
        }
    }

    /**
     * @description Updates patient details
     * @param patientDataJson JSON string containing patient data
     * @return Map containing success status and message
     */
    @AuraEnabled(cacheable=false)
    public static Map<String, Object> updatePatientDetails(String patientDataJson) {
        Map<String, Object> result = new Map<String, Object>();
        
        try {
            if (String.isBlank(patientDataJson)) {
                throw new AuraHandledException('Patient data is required');
            }

            
            // Parse the JSON data
            Map<String, Object> allData = (Map<String, Object>) JSON.deserializeUntyped(patientDataJson);
            
            // Extract nested data objects
            Map<String, Object> patientData = allData.containsKey('patientData') ? 
                (Map<String, Object>) allData.get('patientData') : allData;
            Map<String, Object> contactData = allData.containsKey('contactData') ? 
                (Map<String, Object>) allData.get('contactData') : new Map<String, Object>();
            Map<String, Object> culturalData = allData.containsKey('culturalData') ? 
                (Map<String, Object>) allData.get('culturalData') : new Map<String, Object>();
            Map<String, Object> identifierData = allData.containsKey('identifierData') ? 
                (Map<String, Object>) allData.get('identifierData') : new Map<String, Object>();
            
            
            // Validate the data
            List<String> validationErrors = validatePatientData(allData);

            if (!validationErrors.isEmpty()) {
                result.put('success', false);
                result.put('errors', validationErrors);
                return result;
            }

            // Get the account and contact IDs from patientData
            String accountId = (String) patientData.get('accountId');
            String contactId = (String) patientData.get('contactId');

            if (String.isBlank(accountId) || String.isBlank(contactId)) {
                throw new AuraHandledException('Account ID and Contact ID are required');
            }

            // Merge all data for updates
            Map<String, Object> mergedData = new Map<String, Object>();
            mergedData.putAll(patientData);
            mergedData.putAll(contactData);
            mergedData.putAll(culturalData);
            
            // Clean empty strings for ID/lookup fields (convert to null)
            cleanupIdFields(mergedData);

            // Update the Account (Person Account)
            Account accountToUpdate = new Account(Id = accountId);
            updatePersonAccountFields(accountToUpdate, mergedData);
            
            // Update the Contact
            Contact contactToUpdate = new Contact(Id = contactId);
            updateContactFields(contactToUpdate, mergedData);
         
            // Perform the updates
            update as user accountToUpdate;
            update as user contactToUpdate;

            // Save identifier data if provided
            if (!identifierData.isEmpty()) {
                try {
                    Nebula.Logger.debug('Identifier data received: ' + JSON.serialize(identifierData));
                    
                    // Convert Map<String, Object> to Map<String, IdentifierConfigData>
                    // by serializing and deserializing with the correct type
                    String identifierJson = JSON.serialize(identifierData);
                    Nebula.Logger.debug('Serialized identifier JSON: ' + identifierJson);
                    
                    Map<String, ManageIdentifiersController.IdentifierConfigData> typedIdentifierData = 
                        (Map<String, ManageIdentifiersController.IdentifierConfigData>) JSON.deserialize(
                            identifierJson, 
                            Map<String, ManageIdentifiersController.IdentifierConfigData>.class
                        );
                    
                    Nebula.Logger.debug('Type conversion successful, calling savePatientIdentifiers');
                    
                    String identifierResult = ManageIdentifiersController.savePatientIdentifiers(
                        accountId, 
                        typedIdentifierData
                    );
                    Nebula.Logger.info('Identifiers saved successfully: ' + identifierResult);
                } catch (JSONException jsonEx) {
                    // JSON deserialization error
                    Nebula.Logger.error('JSON deserialization error: ' + jsonEx.getMessage(), jsonEx);
                    throw new AuraHandledException('Failed to process identifier data: ' + jsonEx.getMessage());
                } catch (Exception identEx) {
                    // Other errors (validation, DML, etc.)
                    Nebula.Logger.error('Error saving identifiers: ' + identEx.getMessage() + 
                        '\nType: ' + identEx.getTypeName() + 
                        '\nLine: ' + identEx.getLineNumber() + 
                        '\nStack: ' + identEx.getStackTraceString(), identEx);
                    throw new AuraHandledException('Patient details saved but failed to save identifiers: ' + identEx.getMessage());
                }
            }

            result.put('success', true);
            result.put('message', SUCCESS_MESSAGE);

            return result;

        } catch (Exception e) {
            Nebula.Logger.error('Error updating patient details: ' + e.getMessage(), e);
            result.put('success', false);
            result.put('error', e.getMessage());
            return result;
        } finally {
            Nebula.Logger.saveLog();
            return result;

        }
    }

    /**
     * @description Builds patient data wrapper from Account and Contact records
     * @param personAccount The Person Account record
     * @param patientContact The Contact record
     * @return PatientDataWrapper instance with all patient data
     */
    private static PatientDataWrapper buildPatientDataWrapper(Account personAccount, Contact patientContact) {
        PatientDataWrapper wrapper = new PatientDataWrapper();
        
        // Account and Contact IDs
        wrapper.accountId = personAccount.Id;
        wrapper.contactId = patientContact.Id;
        wrapper.personContactId = personAccount.PersonContactId;
        
        // Basic Information
        wrapper.patientId = patientContact.PatientID__c;
        wrapper.salutation = patientContact.Salutation;
        wrapper.singleNameOnly = patientContact.SingleNameOnly__c;
        wrapper.firstName = patientContact.FirstName;
        wrapper.middleName = patientContact.MiddleName;
        wrapper.lastName = patientContact.LastName;
        wrapper.preferredName = patientContact.PreferredName__c;
        wrapper.pseudonymousName = patientContact.PseudonymousName__c;
        wrapper.birthdate = patientContact.Birthdate;
        wrapper.estimated = patientContact.BirthdateAccuracyIndicator__c;
        // Map Contact.Gender to 'gender' field for wrapper (LWC uses 'sex' but stores in 'gender')
        wrapper.gender = patientContact.Gender;
        
        // Code Set Values - Gender Identity
        wrapper.genderIdentity = patientContact.GenderIdentity__c;
       /* if (patientContact.GenderIdentity__r != null) {
            wrapper.genderIdentity__r.name = patientContact.GenderIdentity__r.Name;
           
        }*/
        
        // Code Set Values - Pronoun
        wrapper.pronoun = patientContact.Pronoun__c;
        
        // Deceased Information
        wrapper.deceased = patientContact.Deceased__c;
        wrapper.deceasedDate = patientContact.DeceasedDate; //(Date) patientContact.DeceasedDate;
        
        // Contact Details
        wrapper.email = patientContact.Email;
        wrapper.mobilePhone = personAccount.PersonMobilePhone;
        wrapper.homePhone = personAccount.PersonHomePhone;
        wrapper.workPhone = personAccount.PersonOtherPhone;
        //wrapper.pseudonymousName = personAccount.PseudonymousName__pc;
        
        // Cultural Background
        wrapper.indigenousStatus = patientContact.IndigenousStatus__c;
        wrapper.interpreterRequired = patientContact.InterpreterRequired__c;
        wrapper.yearOfArrival = patientContact.DateOfArrival__c;
        
        // Code Set Values - Preferred Language
        wrapper.preferredLanguage = patientContact.PreferredLanguage__c;
       
        
        // Code Set Values - Country of Birth
        wrapper.countryOfBirth = patientContact.CountryOfBirth__c;
  
        
        
        return wrapper;

    }

    /**
     * @description Validates patient data according to business rules
     */
    private static List<String> validatePatientData(Map<String, Object> allData) {
        List<String> errors = new List<String>();
        
        // Extract nested data objects
        Map<String, Object> patientData = allData.containsKey('patientData') ? 
            (Map<String, Object>) allData.get('patientData') : allData;
        Map<String, Object> contactData = allData.containsKey('contactData') ? 
            (Map<String, Object>) allData.get('contactData') : new Map<String, Object>();
        
        // Validate required fields
        if (String.isBlank((String)patientData.get('lastName'))) {
           
            errors.add('Last Name is required');
        }
        
        if (patientData.get('birthdate') == null) {
            errors.add('Date of Birth is required');
        }
        
        if (String.isBlank((String)patientData.get('sex'))) {
            errors.add('Sex is required');
        }
        
        // Validate name fields if Single Name Only is false
        Boolean singleNameOnly = (Boolean)patientData.get('singleNameOnly');
        if (singleNameOnly == false) {
            String firstName = (String) patientData.get('firstName');
            String middleName = (String) patientData.get('middleName');
            
            if (String.isNotBlank(firstName) && !validateNameFormat(firstName)) {
                errors.add('First Name contains invalid characters');
            }
            
            if (String.isNotBlank(middleName) && !validateNameFormat(middleName)) {
                errors.add('Middle Name contains invalid characters');
            }
        } else {
            // If Single Name Only is true, First Name and Middle Name should be empty
            String firstName = (String) patientData.get('firstName');
            String middleName = (String) patientData.get('middleName');
            
            if (String.isNotBlank(firstName)) {
                errors.add('Single Name cannot have a First Name');
            }
            
            if (String.isNotBlank(middleName)) {
                errors.add('Single Name cannot have a Middle Name');
            }
        }
        
        // Validate Last Name format
        String lastName = (String) patientData.get('lastName');
        if (String.isNotBlank(lastName) && !validateNameFormat(lastName)) {
            errors.add('Last Name contains invalid characters');
        }
        
        // Validate email format - check contactData first
        String email = (String) contactData.get('email');
        if (String.isNotBlank(email) && !validateEmailFormat(email)) {
            errors.add('Enter a valid email address, such as name@email.com.');
        }
        
        // Validate birth date range
        Date birthdate = parseDateField(patientData.get('birthdate'));
        if (birthdate != null) {
            Date today = Date.today();
            Date minDate = today.addYears(-MAX_AGE_YEARS);
            
            if (birthdate > today) {
                errors.add('Date of Birth must be between today and 130 years ago');
            } else if (birthdate < minDate) {
                errors.add('Date of Birth must be between today and 130 years ago');
            }
        }
        
        // Validate deceased date
        Boolean deceased = (Boolean) patientData.get('deceased');
        Date deceasedDate = parseDateField(patientData.get('deceasedDate'));
        
        if (deceasedDate != null && deceased != true) {
            errors.add('Please Mark deceased as True');
        }
        
        if (deceasedDate != null && birthdate != null && deceasedDate < birthdate) {
            errors.add(System.Label.DeceasedDateBeforeBirth);
        }
        
        if (deceasedDate != null && deceasedDate > Date.today()) {
            errors.add(System.Label.DeceasedDateFuture);
        }
        
        // Validate date of arrival
        Date dateOfArrival = parseDateField(patientData.get('yearOfArrival'));
        if (dateOfArrival != null && dateOfArrival > Date.today()) {
            errors.add('Year of Arrival in Australia cannot be in the future');
        }
        
        return errors;
    }

    /**
     * @description Parses a date field from Object (handles both String and Date types)
     */
    private static Date parseDateField(Object dateValue) {
        if (dateValue == null) {
            return null;
        }
        
        if (dateValue instanceof Date) {
            return (Date) dateValue;
        }
        
        if (dateValue instanceof String) {
            String dateStr = (String) dateValue;
            if (String.isBlank(dateStr)) {
                return null;
            }
            try {
                return Date.valueOf(dateStr);
            } catch (Exception e) {
                return null;
            }
        }
        
        return null;
    }
    
    /**
     * @description Validates name format using regex
     */
    private static Boolean validateNameFormat(String name) {
        if (String.isBlank(name)) {
            return true; // Empty names are valid
        }
        Pattern p = Pattern.compile(NAME_REGEX_PATTERN);
        Matcher m = p.matcher(name);
        return m.matches();
    }

    /**
     * @description Validates email format using regex
     */
    private static Boolean validateEmailFormat(String email) {
        if (String.isBlank(email)) {
            return true; // Empty emails are valid
        }
        Pattern p = Pattern.compile(EMAIL_REGEX_PATTERN);
        Matcher m = p.matcher(email);
        return m.matches();
    }

    /**
     * @description Updates Person Account fields
     */
    private static void updatePersonAccountFields(Account account, Map<String, Object> patientData) {
        // Map Contact fields to Person Account fields
        //account.PersonTitle = (String) patientData.get('salutation');
        account.FirstName = (String) patientData.get('firstName');
        account.MiddleName = (String) patientData.get('middleName');
        account.LastName = (String) patientData.get('lastName');
        account.PersonEmail = (String) patientData.get('email');
        account.PersonMobilePhone = (String) patientData.get('mobilePhone');
        account.PersonHomePhone = (String) patientData.get('homePhone');
        account.PersonOtherPhone = (String) patientData.get('workPhone');
        account.PersonBirthdate = parseDateField(patientData.get('birthdate'));
        // Update PersonGender from 'sex' field (the field name used in LWC)
        account.PersonGender = (String) patientData.get('sex');
        // Note: PersonPronouns is a standard picklist, but we store pronouns in Contact.Pronoun__c (CodeSetBundle lookup)
        // PersonPronouns is not updated here as it's a restricted picklist and we're using the custom lookup field
    }

    /**
     * @description Updates Contact fields
     */
    private static void updateContactFields(Contact contact, Map<String, Object> patientData) {
        // Basic Information
        contact.Salutation = (String) patientData.get('salutation');
        contact.SingleNameOnly__c = (Boolean) patientData.get('singleNameOnly');
        contact.FirstName = (String) patientData.get('firstName');
        contact.MiddleName = (String) patientData.get('middleName');
        contact.LastName = (String) patientData.get('lastName');
        contact.PreferredName__c = (String) patientData.get('preferredName');
        contact.PseudonymousName__c = (Boolean) patientData.get('pseudonymousName');
        contact.Birthdate = parseDateField(patientData.get('birthdate'));
        contact.BirthdateAccuracyIndicator__c = (Boolean) patientData.get('estimated');
        // Update Contact.Gender from 'sex' field (the field name used in LWC)
        contact.Gender = (String) patientData.get('sex');
        contact.GenderIdentity__c = (String) patientData.get('genderIdentity');
        contact.Pronoun__c = (String) patientData.get('pronoun');
        contact.Deceased__c = (Boolean) patientData.get('deceased');
        contact.DeceasedDate = parseDateField(patientData.get('deceasedDate'));
        
        // Contact Details
        contact.Email = (String) patientData.get('email');
        contact.MobilePhone = (String) patientData.get('mobilePhone');
        contact.HomePhone = (String) patientData.get('homePhone');
        // Use Phone field for work phone (standard Contact field)
        contact.otherPhone = (String) patientData.get('workPhone');
        
        // Cultural Background
        contact.IndigenousStatus__c = (String) patientData.get('indigenousStatus');
        contact.PreferredLanguage__c = (String) patientData.get('preferredLanguage');
        contact.InterpreterRequired__c = (Boolean) patientData.get('interpreterRequired');
        contact.CountryOfBirth__c = (String) patientData.get('countryOfBirth');
        contact.DateOfArrival__c = parseDateField(patientData.get('yearOfArrival'));
       
    }
    
    /**
     * @description Cleans up empty strings for ID/lookup fields by converting them to null
     * This prevents "Invalid id: " errors when updating lookup fields
     */
    private static void cleanupIdFields(Map<String, Object> data) {
        // List of fields that are ID/lookup fields and should be null instead of empty string
        List<String> idFields = new List<String>{
            'genderIdentity',
            'pronoun',
            'preferredLanguage',
            'countryOfBirth'
        };
        
        for (String field : idFields) {
            if (data.containsKey(field)) {
                Object value = data.get(field);
                // Convert empty string to null for ID fields
                if (value instanceof String && String.isBlank((String)value)) {
                    data.put(field, null);
                }
            }
        }
    }
}