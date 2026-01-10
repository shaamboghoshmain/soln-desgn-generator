/**
 * @description Service to check for duplicate identifiers before verification
 * WITHOUT SHARING to search all identifiers within tenant
 */
public without sharing class DuplicateIdentifierChecker {
    public static IdentifierOperationResponse checkDuplicate(
        String identifierType,
        String identifierValue,
        String irnNumber,
        Id tenantId,
        Id excludePatientId
    ) {
        try {
            //String normalizedValue = normalizeValue(identifierType, identifierValue);
            String soslQuery = buildSoslQuery(identifierType, identifierValue, irnNumber, tenantId);
            List<List<SObject>> searchResults = Search.query(soslQuery);
            List<Identifier> identifiers = (List<Identifier>) searchResults[0];
            List<DuplicateRecordCardWrapper> duplicateCards = buildDuplicateCards(identifiers, excludePatientId);
            if (!duplicateCards.isEmpty()) {
                return IdentifierOperationResponse.createDuplicate(duplicateCards);
            }
            return IdentifierOperationResponse.createSuccess();
        } catch (Exception e) {
            Nebula.Logger.warn('Duplicate check failed: ' + e.getMessage())
                .setExceptionDetails(e)
                .addTag('Duplicate Check Error');
            return IdentifierOperationResponse.createSuccess();
        }
    }
    private static String normalizeValue(String identifierType, String value) {
        if (String.isBlank(value)) {
            return '';
        }
        if (identifierType.equalsIgnoreCase('Medicare')) {
            String digitsOnly = value.replaceAll('\\D', '');
            return digitsOnly.length() >= 9 ? digitsOnly.substring(0, 9) : digitsOnly;
        } else {
            return value.replaceAll('\\s+', '');
        }
    }
    
    private static String buildSoslQuery(String identifierType, String identifierValue, String irnNumber, Id tenantId) {
      // Add additional fields as per Figma. These are not complete fields.  
      

      String soslQuery = '';
      if(identifierType == 'DVA') {
        soslQuery = 'FIND {' + String.escapeSingleQuotes(identifierValue) + '*} ';
      } else {
        String normalizedValue = normalizeValue(identifierType, identifierValue);
        soslQuery = 'FIND {' + String.escapeSingleQuotes(normalizedValue) + '*} ';
      }
      //String soslQuery = 'FIND {' + String.escapeSingleQuotes(normalizedValue) + '*} ' +
            soslQuery = soslQuery + 'IN ALL FIELDS ' +
            'RETURNING Identifier(' +
            'Id, ParentRecordId, Type__c, IdValue, IRNNumber__c, ' +
            'ParentRecord.FirstName, ' +
            'ParentRecord.LastName, ' +
            'ParentRecord.MiddleName '+
            'WHERE Type__c LIKE \'' + String.escapeSingleQuotes(identifierType)+ '%' + '\' ' +
            'AND TenantID__c = \'' + String.valueOf(tenantId) + '\' ';
        if (identifierType.equalsIgnoreCase('Medicare') && String.isNotBlank(irnNumber)) {
            soslQuery += 'AND IRNNumber__c = \'' + String.escapeSingleQuotes(irnNumber) + '\' ';
        }
        soslQuery += ')';
        return soslQuery;
    }
    private static List<DuplicateRecordCardWrapper> buildDuplicateCards(List<Identifier> identifiers, Id excludePatientId) {
        List<DuplicateRecordCardWrapper> cards = new List<DuplicateRecordCardWrapper>();
        
        // Collect ParentRecordIds for querying Account details
        Set<Id> accountIds = new Set<Id>();
        for (Identifier ident : identifiers) {
            /*if (excludePatientId == null || ident.ParentRecordId != excludePatientId) {
                accountIds.add(ident.ParentRecordId);
            }*/
            accountIds.add(ident.ParentRecordId);
        }
        
        // Query Account records with additional fields
        Map<Id, Account> accountMap = new Map<Id, Account>();
        if (!accountIds.isEmpty()) {
            accountMap = new Map<Id, Account>([
                SELECT Id, FirstName, LastName, MiddleName, PreferredName__pc, PatientID__pc,
                    PersonBirthdate, PersonGender, PersonMobilePhone, ExternalID__c,
                    PersonMailingStreet, PersonMailingCity, PersonMailingState, PersonMailingPostalCode, PersonMailingCountry
                FROM Account
                WHERE Id IN :accountIds
                WITH SYSTEM_MODE
            ]);
        }
        
        // Build duplicate cards
        for (Identifier ident : identifiers) {
            
            Account acc = accountMap.get(ident.ParentRecordId);
            if (acc == null) {
                continue;
            }
            
            Map<String, Object> fields = new Map<String, Object>();
            fields.put('firstName', ident.ParentRecord.FirstName);
            fields.put('lastName', ident.ParentRecord.LastName);
            fields.put('middleName', ident.ParentRecord.MiddleName);
            fields.put('preferredName', acc.PreferredName__pc);
            fields.put('dateOfBirth', acc.PersonBirthdate != null ? acc.PersonBirthdate.format() : null);
            fields.put('sex', acc.PersonGender);
            fields.put('mobileNumber', acc.PersonMobilePhone);
            fields.put('patientId', acc.PatientID__pc);
            fields.put('nationalIdentifier', acc.ExternalID__c);
            
            // Build address string
            String address = buildAddress(acc.PersonMailingStreet, acc.PersonMailingCity, acc.PersonMailingState, acc.PersonMailingPostalCode, acc.PersonMailingCountry);
            fields.put('homeAddress', address);
            
            fields.put('identifierValue', ident.IdValue);
            
            DuplicateRecordCardWrapper card = new DuplicateRecordCardWrapper(
                ident.ParentRecordId,
                'Account', // Object type
                fields
            );
            cards.add(card);
        }
        return cards;
    }
    
    private static String buildAddress(String street, String city, String state, String postalCode, String country) {
        List<String> addressParts = new List<String>();
        if (String.isNotBlank(street)) {
            addressParts.add(street);
        }
        if (String.isNotBlank(city)) {
            addressParts.add(city);
        }
        if (String.isNotBlank(state)) {
            addressParts.add(state);
        }
        if (String.isNotBlank(postalCode)) {
            addressParts.add(postalCode);
        }
        if (String.isNotBlank(country)) {
            addressParts.add(country);
        }
        return String.join(addressParts, ', ');
    }
}