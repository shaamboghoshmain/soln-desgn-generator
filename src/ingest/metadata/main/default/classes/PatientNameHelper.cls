public with sharing class PatientNameHelper {
    
    // Static variable for recursion control
    @testVisible
    private static Boolean isExecutingPatientNameSync = false;
    
    /**
     * Method to be called from Account trigger - after insert, after update
     * Syncs Patient name changes to PersonName records
     */
    public static void PatientNameSync(List<Account> newAccounts, Map<Id, Account> oldAccountsMap) {
        // Recursion check
        if (isExecutingPatientNameSync) {
            return;
        }
        
        isExecutingPatientNameSync = true;
        
        try {
            // Filter for Patient record type accounts that have name changes
            Map<Id, Account> patientsToProcess = new Map<Id, Account>();
            Map<Id, Account> patientsWithOfficialChanges = new Map<Id, Account>();
            Map<Id, Account> patientsWithPreferredChanges = new Map<Id, Account>();
            Map<Id, Account> patientsWithPseudonymousChanges = new Map<Id, Account>();
            for (Account acc : newAccounts) {
                // Check if this is a PersonAccount that should be processed as a Patient
                Boolean isPatientAccount = false;
                if (acc.IsPersonAccount && acc.RecordTypeId != null) {
                    
                        String recordTypeDeveloperName = Schema.SObjectType.Account.getRecordTypeInfosById().get(acc.RecordTypeId).getDeveloperName();
                        // Accept both 'Patient' and 'PersonAccount' record types as patient accounts
                        isPatientAccount = (recordTypeDeveloperName == 'Patient');
                  
                } else if (acc.IsPersonAccount) {
                    // If no record type specified but it's a PersonAccount, treat as patient
                    isPatientAccount = true;
                }
                
                if (isPatientAccount) {
                    Account oldPatient = oldAccountsMap?.get(acc.Id);
                    Boolean hasOfficialChange = false;
                    Boolean hasPreferredChange = false;
                    Boolean hasPseudonymousChange = false;
                    if (oldPatient==null) {
                        // New record
                        // If pseudonymous, Official PersonName will be created by PatientRegistration
                        // We only need to create Anonymous PersonName
                        if(acc.PseudonymousName__pc) {
                            hasPseudonymousChange = true;
                        } else {
                            // Regular patient - create Official PersonName from Account
                            hasOfficialChange = true;
                        }
                        if (String.isNotBlank(acc.PreferredName__pc)) {
                            hasPreferredChange = true;
                        }
                    } else {
                        // Update scenario - Pseudonymous functionality is only for new records
                        // Check for official name changes (only if not pseudonymous)
                        if (!acc.PseudonymousName__pc) {
                            hasOfficialChange = (acc.FirstName != oldPatient.FirstName ||
                                               acc.LastName != oldPatient.LastName ||
                                               acc.MiddleName != oldPatient.MiddleName ||
                                               acc.Salutation != oldPatient.Salutation);
                        }
                        
                        // Check for preferred name changes
                        hasPreferredChange = (acc.PreferredName__pc != oldPatient.PreferredName__pc);
                        
                        // Note: Pseudonymous name changes are NOT tracked on updates
                        // Pseudonymous functionality is only applied during patient registration (insert)
                    }
                    
                    if (hasOfficialChange || hasPreferredChange || hasPseudonymousChange) {
                        patientsToProcess.put(acc.Id, acc);
                        
                        if (hasOfficialChange) {
                            patientsWithOfficialChanges.put(acc.Id, acc);
                        }
                        if (hasPreferredChange) {
                            patientsWithPreferredChanges.put(acc.Id, acc);
                        }
                        if (hasPseudonymousChange) {
                            patientsWithPseudonymousChanges.put(acc.Id, acc);
                        }
                    }
                }
            }
            
            if (patientsToProcess.isEmpty()) {
                return;
            }
            
            // Single SOQL query to get all existing PersonName records with user mode security
            Map<Id, List<PersonName>> existingPersonNamesMap = new Map<Id, List<PersonName>>();
            for (PersonName pn : [
                SELECT Id, ParentRecordId, FirstName, LastName, MiddleName__c, Prefix, FullName, 
                       NameUsageType, TenantID__c, SourceSystem
                FROM PersonName 
                WHERE (ParentRecordId IN :patientsToProcess.keySet())
                AND NameUsageType IN ('Official', 'Usual', 'Anonymous')
                WITH USER_MODE
            ]) {
                if (!existingPersonNamesMap.containsKey(pn.ParentRecordId)) {
                    existingPersonNamesMap.put(pn.ParentRecordId, new List<PersonName>());
                }
                existingPersonNamesMap.get(pn.ParentRecordId).add(pn);
            }
            
            List<PersonName> personNamesToUpsert = new List<PersonName>();
            
            // Process all patients - this will handle both existing records and create missing ones
            for (Account patient : patientsToProcess.values()) {
                Account oldPatient = oldAccountsMap?.get(patient.Id);
                List<PersonName> existingPersonNames = existingPersonNamesMap.get(patient.Id);
                
                // Check if patient has no PersonName records and needs them created
                Boolean needsOfficialName = false;
                Boolean needsUsualName = false;
                Boolean needsPseudonymousName = false;
                
                if (existingPersonNames == null || existingPersonNames.isEmpty()) {
                    // No PersonName records exist - create them if we have data
                    // Only create Official if NOT pseudonymous (Official will be created by PatientRegistration)
                    if (!patient.PseudonymousName__pc && (String.isNotBlank(patient.FirstName) || String.isNotBlank(patient.LastName))) {
                        needsOfficialName = true;
                    }
                    if (String.isNotBlank(patient.PreferredName__pc)) {
                        needsUsualName = true;
                    }
                    // Create Anonymous PersonName if pseudonymous flag is checked (INSERT ONLY)
                    if (patient.PseudonymousName__pc && (String.isNotBlank(patient.FirstName) || String.isNotBlank(patient.LastName))) {
                        needsPseudonymousName = true;
                    }
                } else {
                    // Check for missing PersonName types
                    Boolean hasOfficialName = false;
                    Boolean hasUsualName = false;
                    Boolean hasPseudonymousName = false;

                    for (PersonName pn : existingPersonNames) {
                        if (pn.NameUsageType == 'Official') {
                            hasOfficialName = true;
                        } else if (pn.NameUsageType == 'Usual') {
                            hasUsualName = true;
                        } else if (pn.NameUsageType == 'Anonymous') {
                            hasPseudonymousName = true;
                        }
                    }
                    
                    // Create missing Official PersonName if we have name data and NOT pseudonymous
                    if (!hasOfficialName && !patient.PseudonymousName__pc && (String.isNotBlank(patient.FirstName) || String.isNotBlank(patient.LastName))) {
                        needsOfficialName = true;
                    }
                    
                    // Create missing Usual PersonName if we have preferred name data
                    if (!hasUsualName && String.isNotBlank(patient.PreferredName__pc)) {
                        needsUsualName = true;
                    }
                    
                    // Note: Do NOT create missing Anonymous PersonName on updates
                    // Pseudonymous functionality is only for new patient registration (insert)
                    // If a patient was created without pseudonymous flag, it should not be added later
                }
                
                // Handle Official Name (either update existing or create new)
                if (patientsWithOfficialChanges.containsKey(patient.Id) || needsOfficialName) {
                    handleOfficialName(patient, oldPatient, existingPersonNames, personNamesToUpsert);
                }
                
                // Handle Preferred Name (either update existing or create new)
                if (patientsWithPreferredChanges.containsKey(patient.Id) || needsUsualName) {
                    handlePreferredName(patient, oldPatient, existingPersonNames, personNamesToUpsert);
                }

                // Handle Pseudonymous Name (create new only - INSERT only operation)
                if (patientsWithPseudonymousChanges.containsKey(patient.Id) || needsPseudonymousName) {
                    handlePseudonymousName(patient, personNamesToUpsert);
                }
            }
            
            if (!personNamesToUpsert.isEmpty()) {
                // Enqueue the queueable to upsert PersonName records asynchronously
                System.enqueueJob(new UpsertPersonNameRecordAsync(personNamesToUpsert));
            }
            
        } catch (Exception e) {
            Nebula.logger.error('Error in creating/updating person name records ' + e.getMessage());
            // Only reset on exception to allow proper error handling
            isExecutingPatientNameSync = false;
            throw e;
        }    
    }
    
    /**
     * Helper method to handle Official Name sync
     */
    private static void handleOfficialName(Account patient, Account oldPatient, 
                                          List<PersonName> existingPersonNames,
                                          List<PersonName> toUpsert) {
        
        PersonName existingOfficialName = null;
        Boolean doNotCreateRecords = false;
        // Find existing Official PersonName record
        if (existingPersonNames != null) {
            for (PersonName pn : existingPersonNames) {
                if (pn.NameUsageType == 'Official') {
                    if (oldPatient != null) {
                        // Match with old values for updates
                        if (pn.FirstName == oldPatient.FirstName &&
                            pn.LastName == oldPatient.LastName &&
                            pn.MiddleName__c == oldPatient.MiddleName) {
                            existingOfficialName = pn;
                            break;
                        }
                    } else {
                        // For new records, take the first Official name found
                        existingOfficialName = pn;
                        break;
                    }
                }
                else if(pn.NameUsageType == 'Usual'){
                    doNotCreateRecords=true;
                }
                
            }
        }
        
        // Only proceed if we have name data
        if (String.isBlank(patient.FirstName) && String.isBlank(patient.LastName)) {
            return;
        }
        
        if (existingOfficialName != null) {
            // Update existing record
            existingOfficialName.FirstName = patient.FirstName;
            existingOfficialName.LastName = patient.LastName;
            existingOfficialName.MiddleName__c = patient.MiddleName;
            existingOfficialName.Prefix = patient.Salutation;
            toUpsert.add(existingOfficialName);
        } else if(!doNotCreateRecords){
            // Create new Official PersonName record
            PersonName officialName = new PersonName();
            officialName.FirstName = patient.FirstName;
            officialName.LastName = patient.LastName;
            officialName.MiddleName__c = patient.MiddleName;
            officialName.Prefix = patient.Salutation;
            officialName.ParentRecordId = patient.Id;
            officialName.TenantID__c = patient.TenantID__c;
            officialName.NameUsageType = 'Official';
            toUpsert.add(officialName);
        }
    }
    
    /**
     * Helper method to handle Preferred Name (Usual) sync
     */
    private static void handlePreferredName(Account patient, Account oldPatient, 
                                           List<PersonName> existingPersonNames,
                                           List<PersonName> toUpsert) {
        
        PersonName existingUsualName = null;
        boolean doNotCreateRecords = false;                                      
        // Find existing Usual PersonName record
        if (existingPersonNames != null) {
            for (PersonName pn : existingPersonNames) {
                if (pn.NameUsageType == 'Usual') {
                    if (oldPatient != null && String.isNotBlank(oldPatient.PreferredName__pc)) {
                        // Match with old preferred name value
                        if (pn.FullName == oldPatient.PreferredName__pc) {
                            existingUsualName = pn;
                            break;
                        }
                    } else {
                        // For new records or when old preferred name was blank, take first Usual name
                        existingUsualName = pn;
                        break;
                    }
                }
                else if(pn.NameUsageType == 'Official'){
                    doNotCreateRecords=true;
                }
            }
        }
        
        if (String.isNotBlank(patient.PreferredName__pc)) {
            if (existingUsualName != null) {
                // Update existing Usual name
                existingUsualName.FullName = patient.PreferredName__pc;
                toUpsert.add(existingUsualName);
            } else if(!doNotCreateRecords){
                // Create new Usual PersonName record
                PersonName usualName = new PersonName();
                usualName.FullName = patient.PreferredName__pc;
                usualName.ParentRecordId = patient.Id;
                usualName.TenantID__c = patient.TenantID__c;
                usualName.NameUsageType = 'Usual';
                toUpsert.add(usualName);
            }
        } 
    }

    /**
     * Helper method to create Anonymous PersonName for pseudonymous patients
     * Note: This method is ONLY called for new patient registration (INSERT)
     *       - Official PersonName with real names is created by PatientRegistrationService
     *       - This method creates Anonymous PersonName with pseudonymous names from Account
     *       - Pseudonymous functionality is not supported on updates
     * @param patient The patient Account record containing pseudonymous names
     * @param toUpsert List to add the created PersonName record to
     */
    private static void handlePseudonymousName(Account patient, List<PersonName> toUpsert) {
        
        // Create Anonymous PersonName record with pseudonymous names from Account
        // This method is only called for new patients with PseudonymousName__pc = true
        PersonName pseudonymousName = new PersonName();
        pseudonymousName.FirstName = patient.FirstName;
        pseudonymousName.LastName = patient.LastName;
        // Middle name is not included in Anonymous PersonName records
        // pseudonymousName.MiddleName__c = patient.MiddleName;
        pseudonymousName.Prefix = patient.Salutation;
        pseudonymousName.ParentRecordId = patient.Id;
        pseudonymousName.TenantID__c = patient.TenantID__c;
        pseudonymousName.NameUsageType = 'Anonymous';
        toUpsert.add(pseudonymousName);
    }
}