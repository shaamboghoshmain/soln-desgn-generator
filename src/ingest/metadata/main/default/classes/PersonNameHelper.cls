@namespaceAccessible
public with sharing class PersonNameHelper {

    
    /**
     * Method to be called from PersonName trigger - after insert, after update
     * Syncs PersonName changes back to Patient records
     */
    public void PersonNameSync(List<PersonName> newPersonNames, Map<Id, PersonName> oldPersonNamesMap) {
        
        try {
            
            Set<Id> patientIds = new Set<Id>();
            List<PersonName> officialNames = new List<PersonName>();
            List<PersonName> usualNames = new List<PersonName>();
            
            // Collect patient IDs and categorize PersonName records
            for (PersonName pn : newPersonNames) {
                if (pn.ParentRecordId != null && 
                    (pn.NameUsageType == 'Official' || pn.NameUsageType == 'Usual')) {
                    patientIds.add(pn.ParentRecordId);
                    
                    if (pn.NameUsageType == 'Official') {
                        officialNames.add(pn);
                    } else if (pn.NameUsageType == 'Usual') {
                        usualNames.add(pn);
                    }
                }
            }
            
            if (patientIds.isEmpty()) {
                return;
            }
            
            
            // Single SOQL query to get all related Patient accounts with user mode security
            Map<Id, Account> patientMap = new Map<Id, Account>([
                SELECT Id, PersonContactId, FirstName, LastName, MiddleName, Salutation, PreferredName__pc, PseudonymousName__pc
                FROM Account 
                WHERE Id IN :patientIds AND IsPersonAccount = true
                WITH USER_MODE
            ]);
            
            Set<Id> patientsToUpdate = new Set<Id>();
            Set<Id> contactsToUpdate = new Set<Id>();
            
            // Process Official Name updates
            // Skip syncing Official PersonName back to Account for pseudonymous patients
            // (Account should retain pseudonymous names, Official PersonName has real names)
            for (PersonName pn : officialNames) {
                Account patient = patientMap.get(pn.ParentRecordId);
                
                // Skip updating Account if patient is pseudonymous
                if (patient != null && !patient.PseudonymousName__pc && 
                    (patient.firstName!=pn.FirstName || patient.LastName!=pn.LastName
                     || patient.MiddleName!=pn.MiddleName__c)) {
                    patient.FirstName = pn.FirstName;
                    patient.LastName = pn.LastName;
                    patient.MiddleName = pn.MiddleName__c;
                    patient.Salutation = pn.Prefix;
                    patientsToUpdate.add(patient.Id);
                }
            }
            
            // Process Usual Name updates (PreferredName)
            for (PersonName pn : usualNames) {
                Account patient = patientMap.get(pn.ParentRecordId);
                if (patient != null && patient.PreferredName__pc !=pn.FullName) {
                    patient.PreferredName__pc = pn.FullName;
                    patientsToUpdate.add(patient.Id);
                }
            }
            
            Map<Id, Account> contactIdtoAccountMap = new Map<Id, Account>();
            
            // Optimized DML - only update patients that actually changed with user mode security
            if (!patientsToUpdate.isEmpty()) {
                List<Account> accountsToUpdate = new List<Account>();
                for (Id patientId : patientsToUpdate) {
                    accountsToUpdate.add(patientMap.get(patientId));
                    
                    
                    contactsToUpdate.add(patientMap.get(patientId).PersonContactId);
                    
                    contactIdtoAccountMap.put(patientMap.get(patientId).PersonContactId, patientMap.get(patientId));
                    
                }
            
            List<Contact> lstContactUpdate = [Select id, firstname, lastname, middlename, PreferredName__c, salutation  from Contact where id in :contactsToUpdate WITH USER_MODE];
            for(Contact c:lstContactUpdate){
                c.FirstName=contactIdtoAccountMap.get(c.Id).FirstName;
                c.LastName=contactIdtoAccountMap.get(c.Id).LastName;
                c.MiddleName=contactIdtoAccountMap.get(c.Id).MiddleName;
                c.PreferredName__c=contactIdtoAccountMap.get(c.Id).PreferredName__pc;
                c.Salutation=contactIdtoAccountMap.get(c.Id).salutation;
   
            }
            update as user lstContactUpdate;
            }
            
        } catch (Exception e) {
            Nebula.logger.error('Error in updating patient account records ' + e.getMessage());
            throw e;
        }
    }
    
    /**
     * Method to populate FullName field on PersonName records before insert/update
     */
    public void populateFullNames(List<PersonName> personNames) {
        if (personNames == null || personNames.isEmpty()) {
            return;
        }
        
        for (PersonName pn : personNames) {
            // Only populate FullName if it's not already set or if individual name components are provided
            if (String.isBlank(pn.FullName) || 
                (String.isNotBlank(pn.FirstName) || String.isNotBlank(pn.LastName) || 
                 String.isNotBlank(pn.MiddleName__c) || String.isNotBlank(pn.Prefix))) {
                
                pn.FullName = PersonFullNameConcat(pn.Prefix, pn.FirstName, pn.MiddleName__c, pn.LastName);
            }
        }
    }
    
    /**
     * Validate Last Name is required before insert/update for Anonymous (Pseudonym) names only
     */
    public void validateLastName(List<PersonName> personNames) {
        if (personNames == null || personNames.isEmpty()) {
            return;
        }
        
        for (PersonName pn : personNames) {
            // Only validate Last Name for Anonymous (Pseudonym) names
            if (pn.NameUsageType == 'Anonymous' && String.isBlank(pn.LastName)) {
                pn.LastName.addError(System.label.MandatoryFieldError);
            }
        }
    }
    
    /**
     * Validate Official Names before insert/update - only one per person
     */
    public void validateOfficialNames(List<PersonName> newPersonNames) {
        if (newPersonNames == null || newPersonNames.isEmpty()) {
            return;
        }
        
        // Filter for Official names only
        List<PersonName> officialNames = new List<PersonName>();
        Set<Id> patientIds = new Set<Id>();
        
        for (PersonName pn : newPersonNames) {
            if (pn.NameUsageType == 'Official' && pn.ParentRecordId != null) {
                officialNames.add(pn);
                patientIds.add(pn.ParentRecordId);
            }
        }
        
        if (officialNames.isEmpty()) {
            return;
        }
        
        // Get only new PersonName records (without Id) for validation
        List<PersonName> newOfficialNames = new List<PersonName>();
        Set<Id> newOfficialPatientIds = new Set<Id>();

        for (PersonName pn : officialNames) {
            if (pn.Id == null) { // New record
                newOfficialNames.add(pn);
                newOfficialPatientIds.add(pn.ParentRecordId);
            }
        }
        
        if (newOfficialNames.isEmpty()) {
            return; // No validation needed for updates
        }
        
        // Single optimized SOQL query for existing Official names with user mode security
        Map<Id, Integer> officialNameCounts = new Map<Id, Integer>();
        
        for (AggregateResult ar : [
            SELECT ParentRecordId, COUNT(Id) cnt
            FROM PersonName 
            WHERE ParentRecordId IN :newOfficialPatientIds 
            AND NameUsageType = 'Official'
            WITH USER_MODE
            GROUP BY ParentRecordId
        ]) {
            officialNameCounts.put((Id)ar.get('ParentRecordId'), (Integer)ar.get('cnt'));
        }
        
        // Validate each new Official name
        for (PersonName pn : newOfficialNames) {
            Integer existingCount = officialNameCounts.get(pn.ParentRecordId);
            if (existingCount != null && existingCount > 0) {
                // New Official name but one already exists
                pn.addError(System.Label.OfficialPersonNameError);
            }
        }
    }
    
    /**
     * Common utility method to concatenate full name
     */
    public String PersonFullNameConcat(String prefix, String firstName, String middleName, String lastName) {
        List<String> nameParts = new List<String>();
        
        if (String.isNotBlank(prefix)) {
            nameParts.add(prefix.trim());
        }
        if (String.isNotBlank(firstName)) {
            nameParts.add(firstName.trim());
        }
        if (String.isNotBlank(middleName)) {
            nameParts.add(middleName.trim());
        }
        if (String.isNotBlank(lastName)) {
            nameParts.add(lastName.trim());
        }
        
        return String.join(nameParts, ' ');
    }

    /**
     * Prevent NameUsageType field from being changed during update
     * Called from trigger in before update context
     * Applicable to ALL NameUsageType values
     * @param newPersonNames - List of updated PersonName records
     * @param oldPersonNamesMap - Map of old PersonName records
     */
    public void preventNameUsageTypeChange(List<PersonName> newPersonNames, Map<Id, PersonName> oldPersonNamesMap) {
        if (newPersonNames == null || newPersonNames.isEmpty() || oldPersonNamesMap == null) {
            return;
        }
        
        for (PersonName pn : newPersonNames) {
            // Only check for existing records (updates)
            if (pn.Id != null) {
                PersonName oldPN = oldPersonNamesMap.get(pn.Id);
                
                if (oldPN != null && oldPN.NameUsageType != pn.NameUsageType) {
                    // Prevent any change to NameUsageType field
                    pn.NameUsageType.addError(System.label.NameUsageTypeErrorValidation);
                }
            }
        }
    }
    
    /**
     * Validate and manage Anonymous Names (Pseudonyms) before insert/update added as part of US-554
     * Called from trigger in before insert/update context
     * @param newPersonNames - List of new/updated PersonName records
     * @param oldPersonNamesMap - Map of old PersonName records (for updates only)
     */
    public void checkAnonymousName(List<PersonName> newPersonNames, Map<Id, PersonName> oldPersonNamesMap) {
        if (newPersonNames == null || newPersonNames.isEmpty()) {
            return;
        }
        
        // Filter for Anonymous names only
        List<PersonName> anonymousNames = new List<PersonName>();
        Set<Id> patientIds = new Set<Id>();
        
        for (PersonName pn : newPersonNames) {
            if (pn.NameUsageType == 'Anonymous' && pn.ParentRecordId != null) {
                anonymousNames.add(pn);
                patientIds.add(pn.ParentRecordId);
            }
        }
        
        if (anonymousNames.isEmpty()) {
            return;
        }
        
        // Query existing active anonymous names (EndDate is blank/null)
        Map<Id, PersonName> existingAnonymousNamesMap = new Map<Id, PersonName>();
        
        List<PersonName> existingAnonymousNames = [
            SELECT Id, ParentRecordId, FirstName, LastName, NameUsageType, EffectiveDate, EndDate
            FROM PersonName 
            WHERE ParentRecordId IN :patientIds 
            AND NameUsageType = 'Anonymous'
            AND EndDate = null
            WITH USER_MODE
        ];
        
        for (PersonName existingPN : existingAnonymousNames) {
            existingAnonymousNamesMap.put(existingPN.ParentRecordId, existingPN);
        }
        
        // Process each anonymous name record
        for (PersonName pn : anonymousNames) {
            PersonName existingAnonymous = existingAnonymousNamesMap.get(pn.ParentRecordId);
            
            // BEFORE INSERT logic
            if (pn.Id == null) {
                // Check for existing active anonymous name
                if (existingAnonymous != null) {
                    pn.addError(System.label.PseudonymErrorValidation);
                } else {
                    // Set EffectiveDate to today if not already set
                    if (pn.EffectiveDate == null) {
                        pn.EffectiveDate = Date.today();
                    }
                }
                if (pn.EndDate != null && pn.EndDate != Date.today()) {
                    pn.EndDate.addError(System.label.EndDateValidationError);
                }
            } 
            // BEFORE UPDATE logic
            else {
                PersonName oldPN = oldPersonNamesMap != null ? oldPersonNamesMap.get(pn.Id) : null;
                
                if (oldPN != null) {
                    // Check End Date validation
                    if (pn.EndDate != null && pn.EndDate != Date.today()) {
                        pn.EndDate.addError(System.label.EndDateValidationError);
                    }
                }
            }
        }
    }
    
    /**
     * Manage Pseudonym updates to Patient Contact records after insert/update added as part of US-554
     * Called from trigger in after insert/update context
     * @param newPersonNames - List of new/updated PersonName records
     * @param oldPersonNamesMap - Map of old PersonName records (for updates only)
     */
    public void managePseudonym(List<PersonName> newPersonNames, Map<Id, PersonName> oldPersonNamesMap) {
        if (newPersonNames == null || newPersonNames.isEmpty()) {
            return;
        }
        
        // Track patients needing updates
        Set<Id> patientIdsToUpdate = new Set<Id>();
        Map<Id, PersonName> activePseudonyms = new Map<Id, PersonName>(); // PatientId -> Active Pseudonym
        Map<Id, PersonName> inactivePseudonyms = new Map<Id, PersonName>(); // PatientId -> Inactive Pseudonym
        
        // Filter for Anonymous names and categorize
        for (PersonName pn : newPersonNames) {
            if (pn.NameUsageType == 'Anonymous' && pn.ParentRecordId != null) {
                if (pn.EndDate == null) {
                    // Active pseudonym (EndDate is blank)
                    activePseudonyms.put(pn.ParentRecordId, pn);
                    patientIdsToUpdate.add(pn.ParentRecordId);
                } else {
                    inactivePseudonyms.put(pn.ParentRecordId, pn);
                    patientIdsToUpdate.add(pn.ParentRecordId);
                }
            }
        }
        
        if (patientIdsToUpdate.isEmpty()) {
            return;
        }
        
        // Query Patient Accounts
        Map<Id, Account> patientMap = new Map<Id, Account>([
            SELECT Id, PersonContactId, FirstName, LastName, PseudonymousName__pc
            FROM Account 
            WHERE Id IN :patientIdsToUpdate AND IsPersonAccount = true
            WITH USER_MODE
        ]);
        
        // For inactive pseudonyms, query Official names
        Map<Id, PersonName> officialNamesMap = new Map<Id, PersonName>();
        if (!inactivePseudonyms.isEmpty()) {
            List<PersonName> officialNames = [
                SELECT Id, ParentRecordId, FirstName, MiddleName__c , Prefix, LastName, NameUsageType
                FROM PersonName 
                WHERE ParentRecordId IN :inactivePseudonyms.keySet() 
                AND NameUsageType = 'Official'
                WITH USER_MODE
            ];
            
            for (PersonName officialPN : officialNames) {
                officialNamesMap.put(officialPN.ParentRecordId, officialPN);
            }
        }
        
        List<Contact> contactsToUpdate = new List<Contact>();
        Set<Id> contactIds = new Set<Id>();
        
        // Prepare contact IDs for query
        for (Id patientId : patientIdsToUpdate) {
            Account patient = patientMap.get(patientId);
            if (patient != null && patient.PersonContactId != null) {
                contactIds.add(patient.PersonContactId);
            }
        }
        
        if (contactIds.isEmpty()) {
            return;
        }
        
        // Query existing Contact records
        Map<Id, Contact> contactMap = new Map<Id, Contact>([
            SELECT Id, FirstName, MiddleName, Salutation, LastName, PseudonymousName__c
            FROM Contact 
            WHERE Id IN :contactIds
            WITH USER_MODE
        ]);
        
        // Update contacts based on active/inactive pseudonyms
        for (Id patientId : patientIdsToUpdate) {
            Account patient = patientMap.get(patientId);
            if (patient == null || patient.PersonContactId == null) {
                continue;
            }
            
            Contact contactToUpdate = contactMap.get(patient.PersonContactId);
            if (contactToUpdate == null) {
                continue;
            }
            
            // Handle active pseudonym
            if (activePseudonyms.containsKey(patientId)) {
                PersonName activePseudonym = activePseudonyms.get(patientId);
                contactToUpdate.FirstName = activePseudonym.FirstName;
                contactToUpdate.MiddleName = activePseudonym.MiddleName__c;
                contactToUpdate.LastName = activePseudonym.LastName;
                contactToUpdate.PseudonymousName__c = true;
                contactsToUpdate.add(contactToUpdate);
            }
            // Handle inactive pseudonym - revert to Official name
            else if (inactivePseudonyms.containsKey(patientId)) {
                PersonName officialName = officialNamesMap.get(patientId);
                if (officialName != null) {
                    contactToUpdate.FirstName = officialName.FirstName;
                    contactToUpdate.MiddleName = officialName.MiddleName__c;
                    contactToUpdate.LastName = officialName.LastName;
                   contactToUpdate.PseudonymousName__c = false;
                    contactsToUpdate.add(contactToUpdate);
                }
            }
        }
        
        // Perform DML update
        if (!contactsToUpdate.isEmpty()) {
            try {
                update as user contactsToUpdate;
            } catch (Exception e) {
                Nebula.logger.error('Error in managePseudonym: ' + e.getMessage());
                throw e;
            }
        }
    }


    /**
     * @description Assigns owner and tenant ID to PersonName records based on session cache
     * Populates TenantID__c from parent Account, then assigns owner via RecordSharingUtility
     * @param personNames List of PersonName records to process
     */
    @namespaceAccessible
    public void setRecordOwnership(List<PersonName> personNames) {

        if(personNames == null || personNames.isEmpty()){
            String errorMsg = 'PersonName list is null or empty. Skipping owner and tenant ID assignment.';
            Nebula.Logger.warn(errorMsg)
                .addTag('Input Validation')
                .addTag('PersonName Assignment');
            return;
        }
        
        if(RecordSharingUtility.verifySkipRecordAssignTenantID()){
            // For validateAndAssignTenantOwner, TenantID__c must be pre-populated
            // Populate TenantID__c from parent Account records
            Set<Id> parentAccountIds = new Set<Id>();
            for (PersonName pn : personNames) {
                if (pn.ParentRecordId != null && pn.TenantID__c == null) {
                    parentAccountIds.add(pn.ParentRecordId);
                }
            }
            
            if (!parentAccountIds.isEmpty()) {
                // Query parent Accounts with SYSTEM_MODE to get TenantID__c
                Map<Id, Account> parentAccounts = new Map<Id, Account>([
                    SELECT Id, TenantID__c
                    FROM Account
                    WHERE Id IN :parentAccountIds
                    WITH SYSTEM_MODE
                ]);
                
                // Set TenantID__c from parent Account
                for (PersonName pn : personNames) {
                    if (pn.ParentRecordId != null && pn.TenantID__c == null) {
                        Account parentAccount = parentAccounts.get(pn.ParentRecordId);
                        if (parentAccount != null) {
                            pn.TenantID__c = parentAccount.TenantID__c;
                        }
                    }
                }
            }
            
            RecordSharingUtility.validateAndAssignTenantOwner(personNames);
        } else {
            // setRecordOwnerAndTenantId gets TenantID from session cache and sets it
            RecordSharingUtility.setRecordOwnerAndTenantId(personNames);
        }
    }
    
}