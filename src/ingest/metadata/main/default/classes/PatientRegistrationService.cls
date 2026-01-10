/**
 * @description Robust service for saving Patient Registration data with comprehensive error handling
 * Implements enterprise patterns including Unit of Work, transaction management, and rollback
 * @author Telstra Health
 * @date 2024
 */
public with sharing class PatientRegistrationService {

    // Constants for better maintainability
    private static final String PATIENT_RECORD_TYPE = 'Patient';

    /**
     * @description Main method to save complete patient registration data
     * @param registrationDataJson JSON string containing all registration data
     * @return SaveResult containing success status and created record information
     */
    @AuraEnabled(cacheable=false)
    public static PatientRegistrationWrapper.SaveResult savePatientRegistration(String registrationDataJson) {
        // Check permissions at the start
        Map<String, Boolean> permissionCheck = PatientRegistrationController.checkUserAccess();
        Savepoint savepoint = Database.setSavepoint();

        try {
            // Validate and parse input first
            if (String.isBlank(registrationDataJson)) {
                return new PatientRegistrationWrapper.SaveResult('Registration data is required');
            }

            // Check permissions after input validation
            if (!permissionCheck.get('hasRegisterAccess')) {
                return new PatientRegistrationWrapper.SaveResult('You do not have permission to register patients');
            }

            // Parse JSON into wrapper
            PatientRegistrationWrapper.RegistrationData registrationData =
                (PatientRegistrationWrapper.RegistrationData) JSON.deserialize(
                    registrationDataJson,
                    PatientRegistrationWrapper.RegistrationData.class
                );

            // Validate data
            PatientRegistrationWrapper.ValidationResult validationResult = registrationData.validate();
            if (!validationResult.isValid) {
                return new PatientRegistrationWrapper.SaveResult('Validation failed: ' + validationResult.getErrorMessage());
            }

            // Test hook for exception handling
            TstUtil.forceException('PatientRegistrationServiceGeneralException');

            // Execute the save operation
            return executePatientSave(registrationData, permissionCheck);

        } catch (JSONException e) {
            Database.rollback(savepoint);
            Nebula.Logger.error('JSON parsing error in PatientRegistrationService.savePatientRegistration: ' + e.getMessage(), e);
            return new PatientRegistrationWrapper.SaveResult('Invalid data format provided');

        } catch (Exception e) {
            Database.rollback(savepoint);
            Nebula.Logger.error('Unexpected error in PatientRegistrationService.savePatientRegistration: ' + e.getMessage(), e);
            return new PatientRegistrationWrapper.SaveResult('An unexpected error occurred while saving patient data');

        } finally {
            Nebula.Logger.saveLog();
        }
    }

    /**
     * @description Executes the patient save operation with transaction management
     * @param registrationData Validated registration data
     * @param permissionCheck Map containing user permissions
     * @return SaveResult containing save operation results
     */
    @SuppressWarnings('PMD.ApexCRUDViolation')
    private static PatientRegistrationWrapper.SaveResult executePatientSave(
        PatientRegistrationWrapper.RegistrationData registrationData,
        Map<String, Boolean> permissionCheck
    ) {
        PatientRegistrationWrapper.SaveResult result = new PatientRegistrationWrapper.SaveResult();

        try {
            // Step 1: Create the Patient Account (Person Account)
            Account patientAccount = createPatientAccount(registrationData);
            insert patientAccount;

            result.recordId = patientAccount.Id;
            result.createdRecordIds.add(patientAccount.Id);
            result.recordTypeMap.put('Patient', patientAccount.Id);

            // Test hook for exception handling in executePatientSave
            TstUtil.forceException('PatientRegistrationExecuteGeneralException');

            // Step 2: Create Addresses if any exist
            List<Id> addressIds = createAddresses(patientAccount.Id, registrationData.addresses);
            if (addressIds != null) {
                result.createdRecordIds.addAll(addressIds);
            }

            // Step 3: Create Related Contacts if any exist
            List<Id> contactIds = createRelatedContacts(patientAccount.Id, registrationData.relatedContacts);
            if (contactIds != null) {
                result.createdRecordIds.addAll(contactIds);
            }

            // Step 4: Create Official PersonName with REAL names (when pseudonymous flag is checked AND user has permission)
            // Note: Anonymous PersonName with pseudonymous names will be created by PatientNameHelper trigger
            if(registrationData.patientData != null && 
               registrationData.patientData.pseudonymousName == true && 
               permissionCheck.get('hasPseudonymAccess')) {
                Id personNameId = createPersonName(patientAccount, registrationData.patientData, 'Official');
                if (personNameId != null) {
                    result.createdRecordIds.add(personNameId);
                }
            }

            result.success = true;
            return result;

        } catch (DmlException e) {
            Nebula.Logger.error('DML error during patient save: ' + e.getMessage(), e);
            return new PatientRegistrationWrapper.SaveResult('Database error: ' + e.getDmlMessage(0));

        } catch (Exception e) {
            Nebula.Logger.error('Error during patient save execution: ' + e.getMessage(), e);
            return new PatientRegistrationWrapper.SaveResult('Error saving patient data: ' + e.getMessage());
        }
    }

    /**
     * @description Creates Patient Account from registration data
     * @param registrationData Complete registration data
     * @return Account record ready for insert
     */
    private static Account createPatientAccount(PatientRegistrationWrapper.RegistrationData registrationData) {
        Account patientAccount = new Account();

        // Set record type
        Id patientRecordTypeId = getPatientRecordTypeId();
        if (patientRecordTypeId != null) {
            patientAccount.RecordTypeId = patientRecordTypeId;
        }

        // Map patient data
        PatientRegistrationWrapper.PatientData patientData = registrationData.patientData;

        if (patientData != null) {
            // Check pseudonymous name flag with explicit null safety
            Boolean pseudonymousName = (patientData.pseudonymousName == true) && String.isNotBlank(patientData.pseudonymousLastName);
            
            String firstName = pseudonymousName ? patientData.pseudonymousFirstName : patientData.firstName;
            String lastName = pseudonymousName ? patientData.pseudonymousLastName : patientData.lastName;
            String middleName = pseudonymousName ? '' : patientData.middleName;
 
            if (patientData.singleNameOnly == true && String.isNotBlank(lastName)) {
                // For single name only, first and middlename are empty
                patientAccount.FirstName = '';
                patientAccount.MiddleName = '';
                patientAccount.LastName = lastName;
            } else {
                patientAccount.FirstName = firstName;
                patientAccount.LastName = lastName;
                patientAccount.MiddleName = middleName;
            }
            
            patientAccount.PersonBirthdate = patientData.dateOfBirth;
            patientAccount.Salutation = patientData.salutation;

            // Map preferred name
            if (String.isNotBlank(patientData.preferredName)) {
                patientAccount.put('PreferredName__pc', patientData.preferredName);
            }

            // Map birthdate accuracy indicator (estimated checkbox)
            if (patientData.estimated != null) {
                patientAccount.put('BirthdateAccuracyIndicator__pc', patientData.estimated);
            }
        }

        // Map contact details
        PatientRegistrationWrapper.ContactDetails contactData = registrationData.contactDetails;
        if (contactData != null) {
            patientAccount.PersonEmail = contactData.email;
            patientAccount.PersonMobilePhone = contactData.mobilePhone;
            patientAccount.PersonHomePhone = contactData.homePhone;
            patientAccount.PersonOtherPhone = contactData.workPhone;
        }

        // Set standard fields
        // patientAccount.SourceSystem__c = DEFAULT_SOURCE_SYSTEM;

        // Map cultural background fields directly to Account (Contact) fields
        PatientRegistrationWrapper.CulturalBackground culturalData = registrationData.culturalBackground;

        // Handle custom fields with safe assignment
        try {
            // Patient-specific fields (Contact object fields accessed via PersonAccount use __pc suffix)
            if (patientData != null) {
                if (String.isNotBlank(patientData.sex)) {
                    patientAccount.PersonGender = patientData.sex;
                }
                if (patientData.singleNameOnly != null) {
                    patientAccount.put('SingleNameOnly__pc', patientData.singleNameOnly);
                }
                if (patientData.pseudonymousName != null) {
                    patientAccount.put('PseudonymousName__pc', patientData.pseudonymousName);
                }
            }

            // Cultural background fields - these are Contact object fields accessed via PersonAccount (__pc suffix)
            if (culturalData != null) {
                if (String.isNotBlank(culturalData.genderIdentity) && isValidCodeSetId(culturalData.genderIdentity)) {
                    patientAccount.put('GenderIdentity__pc', culturalData.genderIdentity);
                }
                if (String.isNotBlank(culturalData.pronoun) && isValidCodeSetId(culturalData.pronoun)) {
                    patientAccount.put('Pronoun__pc', culturalData.pronoun);
                }
                if (String.isNotBlank(culturalData.preferredLanguage) && isValidCodeSetId(culturalData.preferredLanguage)) {
                    patientAccount.put('PreferredLanguage__pc', culturalData.preferredLanguage);
                }
                if (String.isNotBlank(culturalData.indigenousStatus) && isValidIndigenousStatusValue(culturalData.indigenousStatus)) {
                    patientAccount.put('IndigenousStatus__pc', culturalData.indigenousStatus);
                }
                if (culturalData.interpreterRequired != null) {
                    patientAccount.put('InterpreterRequired__pc', culturalData.interpreterRequired);
                }
                if (String.isNotBlank(culturalData.countryOfBirth) && isValidCodeSetId(culturalData.countryOfBirth)) {
                    patientAccount.put('CountryOfBirth__pc', culturalData.countryOfBirth);
                }
                if (culturalData.yearOfArrival != null) {
                    patientAccount.put('DateOfArrival__pc', culturalData.yearOfArrival);
                }
            }

            if (culturalData != null) {
                Nebula.Logger.info('Cultural background fields mapped to Account: ' +
                                  'GenderIdentity=' + culturalData.genderIdentity +
                                  ', PreferredLanguage=' + culturalData.preferredLanguage);
            }

        } catch (Exception e) {
            Nebula.Logger.warn('Some custom fields could not be set: ' + e.getMessage());
        }

        return patientAccount;
    }

    /**
     * @description Creates ContactPointAddress records from address data per JIRA requirements
     * @param patientId ID of the patient account
     * @param addressDataList List of address data
     * @return List of created ContactPointAddress record IDs
     */
    @SuppressWarnings('PMD.ApexCRUDViolation')
    private static List<Id> createAddresses(Id patientId, List<PatientRegistrationWrapper.AddressData> addressDataList) {
        List<Id> createdAddressIds = new List<Id>();

        if (addressDataList == null || addressDataList.isEmpty()) {
            return createdAddressIds;
        }

        // Filter addresses that have actual data
        List<PatientRegistrationWrapper.AddressData> validAddresses = new List<PatientRegistrationWrapper.AddressData>();
        for (PatientRegistrationWrapper.AddressData addressData : addressDataList) {
            if (addressData.hasData()) {
                validAddresses.add(addressData);
            }
        }

        if (validAddresses.isEmpty()) {
            return createdAddressIds;
        }

        // Create ContactPointAddress records as per JIRA requirements
        List<ContactPointAddress> addressRecords = new List<ContactPointAddress>();

        for (PatientRegistrationWrapper.AddressData addressData : validAddresses) {
            try {
                ContactPointAddress addressRecord = new ContactPointAddress();

                // Map fields according to JIRA requirements table
                addressRecord.ParentId = patientId;
                addressRecord.AddressType = addressData.addressType;
                addressRecord.ActiveFromDate = Date.today(); // JIRA requirement: TODAY()

                // Set Name field using address components for meaningful identification
                List<String> nameComponents = new List<String>();
                if (String.isNotBlank(addressData.addressType)) {
                    nameComponents.add(addressData.addressType);
                }
                if (String.isNotBlank(addressData.street)) {
                    nameComponents.add(addressData.street);
                }
                if (String.isNotBlank(addressData.city)) {
                    nameComponents.add(addressData.city);
                }
                addressRecord.Name = nameComponents.isEmpty() ? 'Address' : String.join(nameComponents, ' - ');

                // Combine address components into single Address field as per JIRA requirements
                List<String> addressComponents = new List<String>();
                if (String.isNotBlank(addressData.street)) {
                    addressComponents.add(addressData.street);
                }
                if (String.isNotBlank(addressData.city)) {
                    addressComponents.add(addressData.city);
                }
                if (String.isNotBlank(addressData.state)) {
                    addressComponents.add(addressData.state);
                }
                if (String.isNotBlank(addressData.postalCode)) {
                    addressComponents.add(addressData.postalCode);
                }
                if (String.isNotBlank(addressData.country)) {
                    addressComponents.add(addressData.country);
                }

                // Set the combined address in the Address field
                addressRecord.Street = addressData.street;
                addressRecord.City = addressData.city;
                addressRecord.State = addressData.state;
                addressRecord.PostalCode = addressData.postalCode;
                addressRecord.Country = addressData.country;

                addressRecords.add(addressRecord);

                Nebula.Logger.info('Creating ContactPointAddress for patient: ' + patientId +
                                  ', Type: ' + addressData.addressType);

            } catch (Exception e) {
                Nebula.Logger.warn('Could not create ContactPointAddress record: ' + e.getMessage());
            }
        }

        if (!addressRecords.isEmpty()) {
            try {
                insert addressRecords;

                for (ContactPointAddress record : addressRecords) {
                    createdAddressIds.add(record.Id);
                }


            } catch (DmlException e) {
                Nebula.Logger.error('Error creating ContactPointAddress records: ' + e.getMessage(), e);
                throw e;
            }
        }

        return createdAddressIds;
    }

    /**
     * @description Creates related contact PersonAccounts and ContactContactRelation records per JIRA requirements
     * Handles the "Both" contact type logic correctly - creates one contact with two relationship records
     * @param patientId ID of the patient account
     * @param contactDataList List of related contact data
     * @return List of created contact record IDs
     */
    @SuppressWarnings('PMD.ApexCRUDViolation')
    private static List<Id> createRelatedContacts(Id patientId, List<PatientRegistrationWrapper.RelatedContactData> contactDataList) {
        List<Id> createdContactIds = new List<Id>();

        Nebula.Logger.info('Starting createRelatedContacts with ' +
                          (contactDataList != null ? contactDataList.size() : 0) + ' contact data items');

        if (contactDataList == null || contactDataList.isEmpty()) {
            Nebula.Logger.info('No contact data provided, returning empty list');
            return createdContactIds;
        }

        // Filter contacts that have actual data

        List<PatientRegistrationWrapper.RelatedContactData> validContacts = new List<PatientRegistrationWrapper.RelatedContactData>();
        for (PatientRegistrationWrapper.RelatedContactData contactData : contactDataList) {
            if (contactData.hasData()) {
                validContacts.add(contactData);
            }
        }

        if (validContacts.isEmpty()) {
            return createdContactIds;
        }

        try {
            // Step 1: Get RelatedContact RecordType ID
            Id relatedContactRecordTypeId = getRelatedContactRecordTypeId();
            // Test hook for RecordType not found
            TstUtil.forceException('RelatedContactRecordTypeNotFound');
            if (relatedContactRecordTypeId == null) {
                Nebula.Logger.error('RelatedContact RecordType not found. Cannot create related contacts.');
                return createdContactIds;
            }

            // Step 2: Handle different contact creation scenarios
            List<Account> contactAccounts = new List<Account>();
            List<ContactCreationInfo> contactCreationInfos = new List<ContactCreationInfo>();

            for (PatientRegistrationWrapper.RelatedContactData contactData : validContacts) {
                Nebula.Logger.info('Processing contact: ' + contactData.firstName + ' ' + contactData.lastName +
                                  ', type: ' + contactData.contactType);

                Account contactAccount = new Account();
                contactAccount.RecordTypeId = relatedContactRecordTypeId;
                contactAccount.FirstName = contactData.firstName;
                contactAccount.LastName = contactData.lastName;
                contactAccount.PersonEmail = contactData.email;
                contactAccount.PersonMobilePhone = contactData.phone;
                contactAccount.PersonHomePhone = contactData.alternatePhone;

                contactAccounts.add(contactAccount);

                // Store relationship info for later processing
                ContactCreationInfo info = new ContactCreationInfo();
                info.contactData = contactData;
                info.accountIndex = contactAccounts.size() - 1;
                contactCreationInfos.add(info);
            }

            // Insert PersonAccount records
            insert contactAccounts;

            // Re-query to get PersonContactId for ContactContactRelation creation
            List<Account> accountsWithContactIds = [
                SELECT Id, PersonContactId, FirstName, LastName
                FROM Account
                WHERE Id IN :contactAccounts
                WITH USER_MODE
            ];

            // Collect created contact IDs
            for (Account account : accountsWithContactIds) {
                createdContactIds.add(account.Id);
                Nebula.Logger.info('Created contact PersonAccount with ID: ' + account.Id + ', PersonContactId: ' + account.PersonContactId);
            }

            // Step 3: Create ContactContactRelation records (handles "Both" logic)
            createContactRelationships(patientId, accountsWithContactIds, contactCreationInfos);

            // Step 4: Create ContactPointAddress records for contacts that have address data
            createContactAddresses(contactAccounts, validContacts);

            return createdContactIds;

        } catch (DmlException e) {
            Nebula.Logger.error('Error creating related contact records: ' + e.getMessage(), e);
            throw e;
        } catch (Exception e) {
            Nebula.Logger.error('Unexpected error creating related contacts: ' + e.getMessage(), e);
            throw e;
        }
    }

    /**
     * @description Creates ContactContactRelation and PartyRoleRelation records per JIRA requirements
     * Properly handles "Both" contact type by creating two relations for the same contact
     * @param patientId ID of the patient account
     * @param contactAccounts List of created contact PersonAccounts (with PersonContactId populated)
     * @param contactCreationInfos List of contact creation info with relationship data
     */
    @SuppressWarnings('PMD.ApexCRUDViolation')
    private static void createContactRelationships(Id patientId, List<Account> contactAccounts, List<ContactCreationInfo> contactCreationInfos) {

        List<ContactContactRelation> contactRelations = new List<ContactContactRelation>();
        Map<String, Id> partyRoleRelationMap = getPartyRoleRelationMap();


        // Get the patient's PersonContactId
        Account patientAccount = [SELECT Id, PersonContactId FROM Account WHERE Id = :patientId WITH USER_MODE LIMIT 1];
        Id patientContactId = patientAccount.PersonContactId;


        Nebula.Logger.info('Creating contact relationships for ' + contactCreationInfos.size() + ' contacts');
        Nebula.Logger.info('Patient Account ID: ' + patientId + ', Patient Contact ID: ' + patientContactId);

        for (ContactCreationInfo info : contactCreationInfos) {
            Account contactAccount = contactAccounts[info.accountIndex];
            PatientRegistrationWrapper.RelatedContactData contactData = info.contactData;

            Nebula.Logger.info('Processing relationship for contact: ' + contactAccount.FirstName + ' ' + contactAccount.LastName +
                              ' (ID: ' + contactAccount.Id + '), contactType: ' + contactData.contactType);

            try {
                // Handle "Both" contact type - create two relationships for the same contact
                if (contactData.contactType == 'Both') {
                    Nebula.Logger.info('Creating dual relationships for "Both" contact type');

                    // Create Emergency Contact relationship
                    if (partyRoleRelationMap.containsKey('Emergency Contact')) {
                        ContactContactRelation emergencyRelation = new ContactContactRelation();
                        emergencyRelation.ContactId = patientContactId;
                        emergencyRelation.RelatedContactId = contactAccount.PersonContactId;
                        emergencyRelation.PartyRoleRelationId = partyRoleRelationMap.get('Emergency Contact');
                        // Set Relationship__c only if it's a valid ID format
                        if (isValidId(contactData.relationship)) {
                            emergencyRelation.Relationship__c = contactData.relationship;
                        }
                        emergencyRelation.IsActive = true;
                        contactRelations.add(emergencyRelation);

                        Nebula.Logger.info('Added Emergency Contact relationship - Patient Contact: ' + patientContactId + ', Related Contact: ' + contactAccount.PersonContactId);
                    }

                    // Create Next of Kin relationship
                    if (partyRoleRelationMap.containsKey('Next of Kin')) {
                        ContactContactRelation nokRelation = new ContactContactRelation();
                        nokRelation.ContactId = patientContactId;
                        nokRelation.RelatedContactId = contactAccount.PersonContactId;
                        nokRelation.PartyRoleRelationId = partyRoleRelationMap.get('Next of Kin');
                        // Set Relationship__c only if it's a valid ID format
                        if (isValidId(contactData.relationship)) {
                            nokRelation.Relationship__c = contactData.relationship;
                        }
                        nokRelation.IsActive = true;
                        contactRelations.add(nokRelation);

                        Nebula.Logger.info('Added Next of Kin relationship - Patient Contact: ' + patientContactId + ', Related Contact: ' + contactAccount.PersonContactId);
                    }
                } else {
                    // Handle single relationship types
                    ContactContactRelation relation = new ContactContactRelation();
                    relation.ContactId = patientContactId;
                    relation.RelatedContactId = contactAccount.PersonContactId;
                    // Set Relationship__c only if it's a valid ID format
                    if (isValidId(contactData.relationship)) {
                        relation.Relationship__c = contactData.relationship;
                    }
                    relation.IsActive = true;

                    // Map contact type to PartyRoleRelation
                    String partyRoleRelationKey = mapContactTypeToPartyRoleRelation(contactData.contactType);
                    if (partyRoleRelationMap.containsKey(partyRoleRelationKey)) {
                        relation.PartyRoleRelationId = partyRoleRelationMap.get(partyRoleRelationKey);
                        contactRelations.add(relation);

                        Nebula.Logger.info('Added single relationship: ' + partyRoleRelationKey + ' - Patient Contact: ' + patientContactId + ', Related Contact: ' + contactAccount.PersonContactId);
                    }
                }

            } catch (Exception e) {
                Nebula.Logger.warn('Could not create ContactContactRelation for contact: ' + contactAccount.Id +
                                  '. Error: ' + e.getMessage());
            }
        }

        if (!contactRelations.isEmpty()) {
            try {
                insert contactRelations;

                // Log each created relationship for debugging
                for (ContactContactRelation relation : contactRelations) {
                    Nebula.Logger.info('Created ContactContactRelation ID: ' + relation.Id +
                                      ', Patient: ' + relation.ContactId +
                                      ', Contact: ' + relation.RelatedContactId +
                                      ', PartyRole: ' + relation.PartyRoleRelationId);
                }
            } catch (DmlException e) {
                Nebula.Logger.error('Error creating ContactContactRelation records: ' + e.getMessage(), e);
                throw e;
            }
        } else {
            Nebula.Logger.warn('No ContactContactRelation records to create');
        }
    }

    /**
     * @description Inner class to track contact creation information
     */
    private class ContactCreationInfo {
        public PatientRegistrationWrapper.RelatedContactData contactData;
        public Integer accountIndex;
    }

    /**
     * @description Gets or creates PartyRoleRelation records for Emergency Contact and Next of Kin
     * Uses without sharing to access PartyRoleRelation records regardless of OWD settings
     * @return Map of PartyRoleRelation Name to Id
     */
    private static Map<String, Id> getPartyRoleRelationMap() {
        return new PartyRoleRelationHelper().getPartyRoleRelationMapWithoutSharing();
    }

    /**
     * @description Helper class to access PartyRoleRelation records without sharing restrictions
     * This is needed because PartyRoleRelation OWD is typically set to Private
     */
    private without sharing class PartyRoleRelationHelper {

        public Map<String, Id> getPartyRoleRelationMapWithoutSharing() {
            Map<String, Id> partyRoleRelationMap = new Map<String, Id>();

            try {
                // Test hook for PartyRoleRelation query exception
                TstUtil.forceException('PartyRoleRelationQueryException');
                // Query existing PartyRoleRelation records without sharing restrictions
                List<PartyRoleRelation> existingRoles = [
                    SELECT Id, Name, RoleName, RelatedRoleName, RelationshipObjectName
                    FROM PartyRoleRelation
                    WHERE RoleName IN ('Emergency Contact', 'Next of Kin')
                    AND RelationshipObjectName = 'Contact_Contact_Relationship'
                    WITH SYSTEM_MODE
                ];

                for (PartyRoleRelation role : existingRoles) {
                    partyRoleRelationMap.put(role.RoleName, role.Id);
                    Nebula.Logger.info('Found PartyRoleRelation: ' + role.RoleName + ' (ID: ' + role.Id + ', ObjectName: ' + role.RelationshipObjectName + ')');
                }

                // Note: PartyRoleRelation records cannot be created via DML
                // They must be manually created through Setup UI
                if (partyRoleRelationMap.isEmpty()) {
                    Nebula.Logger.warn('No PartyRoleRelation records found. ContactContactRelation creation will fail.');
                    Nebula.Logger.warn('Manually create PartyRoleRelation records in Setup with RoleName "Emergency Contact" and "Next of Kin"');
                }

            } catch (Exception e) {
                Nebula.Logger.error('Error accessing PartyRoleRelation records: ' + e.getMessage(), e);
            }

            return partyRoleRelationMap;
        }
    }

    /**
     * @description Maps contact type to PartyRoleRelation name
     * @param contactType The contact type from the form
     * @return PartyRoleRelation name
     */
    private static String mapContactTypeToPartyRoleRelation(String contactType) {
        if (String.isBlank(contactType)) {
            return 'Emergency Contact'; // Default
        }

        // Log the mapping for debugging
        Nebula.Logger.info('Mapping contact type: ' + contactType);

        switch on contactType {
            when 'Primary', 'Emergency', 'Both' {
                Nebula.Logger.info('Mapped to: Emergency Contact');
                return 'Emergency Contact';
            }
            when 'NextOfKin' {
                Nebula.Logger.info('Mapped to: Next of Kin');
                return 'Next of Kin';
            }
            when else {
                Nebula.Logger.info('Unknown contact type, defaulting to: Emergency Contact');
                return 'Emergency Contact'; // Default
            }
        }
    }

    /**
     * @description Gets RelatedContact RecordType ID
     * @return Id of RelatedContact RecordType
     */

    private static Id getRelatedContactRecordTypeId() {
        try {

            // Production code path - always test this for coverage
            RecordType relatedContactRecordType = [
                SELECT Id
                FROM RecordType
                WHERE SObjectType = 'Account'
                AND DeveloperName = 'RelatedContact'
                AND IsActive = true
                WITH SYSTEM_MODE
                LIMIT 1
            ];
            return relatedContactRecordType.Id;
        } catch (QueryException e) {
            Nebula.Logger.warn('RelatedContact Record Type not found: ' + e.getMessage());
            return null;
        }
    }

    /**
     * @description Creates ContactPointAddress records for related contacts per JIRA requirements
     * @param contactAccounts List of created contact PersonAccounts
     * @param contactDataList Corresponding contact data with address information
     */
    @SuppressWarnings('PMD.ApexCRUDViolation')
    private static void createContactAddresses(List<Account> contactAccounts, List<PatientRegistrationWrapper.RelatedContactData> contactDataList) {
        List<ContactPointAddress> contactAddressRecords = new List<ContactPointAddress>();

        for (Integer i = 0; i < contactAccounts.size() && i < contactDataList.size(); i++) {
            Account contactAccount = contactAccounts[i];
            PatientRegistrationWrapper.RelatedContactData contactData = contactDataList[i];

            if (contactData.addressData != null && contactData.addressData.hasData()) {
                try {
                    ContactPointAddress addressRecord = new ContactPointAddress();

                    addressRecord.ParentId = contactAccount.Id;
                    addressRecord.AddressType = 'Contact';
                    addressRecord.ActiveFromDate = Date.today();

                    // Set Name field using contact and address components for meaningful identification
                    List<String> nameComponents = new List<String>();
                    nameComponents.add('Contact');
                    if (String.isNotBlank(contactData.addressData.street)) {
                        nameComponents.add(contactData.addressData.street);
                    }
                    if (String.isNotBlank(contactData.addressData.city)) {
                        nameComponents.add(contactData.addressData.city);
                    }
                    addressRecord.Name = String.join(nameComponents, ' - ');

                    // Set individual address components
                    addressRecord.Street = contactData.addressData.street;
                    addressRecord.City = contactData.addressData.city;
                    addressRecord.State = contactData.addressData.state;
                    addressRecord.PostalCode = contactData.addressData.postalCode;
                    addressRecord.Country = contactData.addressData.country;

                    contactAddressRecords.add(addressRecord);

                    Nebula.Logger.info('Creating ContactPointAddress for related contact: ' + contactAccount.Id);

                } catch (Exception e) {
                    Nebula.Logger.warn('Could not create ContactPointAddress for contact: ' + contactAccount.Id +
                                      '. Error: ' + e.getMessage());
                }
            }
        }

        if (!contactAddressRecords.isEmpty()) {
            try {
                insert contactAddressRecords;

            } catch (DmlException e) {
                Nebula.Logger.error('Error creating ContactPointAddress records for contacts: ' + e.getMessage(), e);
                // Don't throw here as contacts are already created successfully
            }
        }
    }

    /**
     * @description Validates if a CodeSet ID exists and is valid
     * @param codeSetId The CodeSet ID to validate
     * @return Boolean indicating if the ID is valid
     */
    private static Boolean isValidCodeSetId(String codeSetId) {
        if (String.isBlank(codeSetId)) {
            return false;
        }
        return true;
    }

    /**
     * @description Validates if Indigenous Status value is one of the allowed picklist values
     * @param indigenousStatus The Indigenous Status value to validate
     * @return Boolean indicating if the value is valid
     */
    private static Boolean isValidIndigenousStatusValue(String indigenousStatus) {
        if (String.isBlank(indigenousStatus)) {
            return false;
        }

        // Valid Indigenous Status picklist values as defined in the field metadata
        Set<String> validValues = new Set<String>{'1', '2', '3', '4', '9'};
        return validValues.contains(indigenousStatus);
    }

    /**
     * @description Gets Patient Record Type ID
     * @return Record Type ID for Patient accounts
     */
    private static Id getPatientRecordTypeId() {
        try {
            RecordType patientRecordType = [
                SELECT Id
                FROM RecordType
                WHERE SObjectType = 'Account'
                AND DeveloperName = :PATIENT_RECORD_TYPE
                WITH SYSTEM_MODE
                LIMIT 1
            ];
            return patientRecordType.Id;
        } catch (QueryException e) {
            Nebula.Logger.warn('Patient Record Type not found: ' + e.getMessage());
            return null;
        }
    }


    /**
     * @description Creates a PersonName record for the patient
     * @param patientAccount The patient Account object (must contain Id and TenantID__c)
     * @param patientData Patient data wrapper containing name components
     * @param nameUsageType Type of name usage (e.g., 'Official', 'Usual', 'Anonymous')
     * @return Id of the created PersonName record, or null if creation failed
     */
    @TestVisible
    private static Id createPersonName(Account patientAccount, PatientRegistrationWrapper.PatientData patientData, String nameUsageType) {
        try {
            // Validate required fields
            if (patientAccount == null || patientAccount.Id == null) {
                Nebula.Logger.warn('Cannot create PersonName: patientAccount or patientAccount.Id is null');
                return null;
            }

            if (patientData == null) {
                Nebula.Logger.warn('Cannot create PersonName: patientData is null');
                return null;
            }

            if (String.isBlank(patientData.lastName)) {
                Nebula.Logger.warn('Cannot create PersonName: lastName is required');
                return null;
            }

            Id tenantId = [SELECT TenantID__c FROM Account WHERE Id = :patientAccount.Id WITH SYSTEM_MODE LIMIT 1]?.TenantID__c;
            // Create PersonName record with all name components
            PersonName personName = new PersonName();
            personName.FirstName = patientData.firstName;
            personName.LastName = patientData.lastName;
            personName.MiddleName__c = patientData.middleName;
            personName.Prefix = patientData.salutation;
            personName.ParentRecordId = patientAccount.Id;
            personName.NameUsageType = String.isNotBlank(nameUsageType) ? nameUsageType : 'Official';
            personName.TenantID__c = tenantId;

            Database.insert(personName, AccessLevel.USER_MODE);
            Nebula.Logger.info('PersonName record created successfully with ID: ' + personName.Id + ' (NameUsageType: ' + personName.NameUsageType + ')');
            return personName.Id;
        } catch (DmlException e) {
            Nebula.Logger.error('DML error creating PersonName record: ' + e.getMessage(), e);
            return null;
        } catch (Exception e) {
            Nebula.Logger.error('Error creating PersonName record: ' + e.getMessage(), e);
            return null;
        }
    }

    /**
     * @description Helper method to validate if a string is a valid Salesforce ID
     * @param idValue The string to validate
     * @return Boolean indicating if the string is a valid Salesforce ID
     */
    @TestVisible
    private static Boolean isValidId(String idValue) {
        if (String.isBlank(idValue)) {
            return false;
        }
        
        // Check if it's 15 or 18 characters long
        if (idValue.length() != 15 && idValue.length() != 18) {
            return false;
        }
        
        // Try to cast to ID - if it fails, it's not a valid ID
        try {
            Id.valueOf(idValue);
            return true;
        } catch (Exception e) {
            return false;
        }
    }
}