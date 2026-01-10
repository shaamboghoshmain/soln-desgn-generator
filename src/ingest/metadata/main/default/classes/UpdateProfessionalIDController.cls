/**
 * @description
 * Controller for updateProfessionalIdentifier LWC component.
 *
 * 
 * Responsibilities:
 * - findHPII: Calls the external HPI-I service (via HIFacade) to locate a practitioner’s HPI-I
 *   using the current Account’s HPI-O, the practitioner’s family name, and optional AHPRA number.
 * - upsertIdentifiers: Creates or updates Identifier records (AHPRA, optionally HPI-I) for the
 *   Practitioner HealthcareProvider related to a given Account. Performs minimal reads, batched DML,
 *   and structured error logging.
 *
 */
public with sharing class UpdateProfessionalIDController {
    
    //  Constants
    private static final String PRACTITIONER_RECORD_TYPE = 'Practitioner';
    private static final String GENERAL_RECORD_TYPE = 'General';
    private static final String ORGANISATION = 'Organisation';
    private static final String LOOKUP_AHPRA = 'lookupAHPRA';
    private static final String USE_HPII = 'useHPII';
    private static final String HPII = 'HPI-I';
    private static final String AHPRA = 'AHPRA';
    private static final String HPIO = 'HPI-O';
    
    @AuraEnabled
    public static Object findHPII(String recordId, String hpiiNumber, String ahpraNumber) {
        try {
            
            String hpioNumber = getHPIONumber(recordId);

            Account acc = [
                SELECT Id, LastName,
                TenantID__r.TenantID__c
                FROM Account
                WHERE Id = :recordId
                WITH SYSTEM_MODE
                LIMIT 1
            ];

            Map<String,Object> mapRequestHeader = new Map<String,Object>();
            Map<String,Object> mapRequestBody = new Map<String,Object>();

            //Request Headers
            mapRequestHeader.put(HPIIServiceHandler.REQUEST_HEADER_HPIO, hpioNumber);

            // Add Tenant Id if found
            if (acc.TenantID__r.TenantID__c != null && !String.isBlank(acc.TenantID__r.TenantID__c)) {
                mapRequestHeader.put(HPIIServiceHandler.REQUEST_HEADER_TENANT_ID, acc.TenantID__r.TenantID__c);
            }
            
            //Request Body
            mapRequestBody.put(HPIIServiceHandler.REQUEST_ATTRIBUTE_REGISTRATION_ID, ahpraNumber);
            mapRequestBody.put(HPIIServiceHandler.REQUEST_ATTRIBUTE_HPII_NUMBER, hpiiNumber);
            mapRequestBody.put(HPIIServiceHandler.REQUEST_ATTRIBUTE_FAMILY_NAME, acc.LastName);

            
			// Check if we have at least one header or body parameter to send
            if (mapRequestBody.isEmpty() && mapRequestHeader.isEmpty()) {
                return null;
            }
            
            // Capture and return the result
            Object result = HIFacade.findHPII(mapRequestHeader,mapRequestBody);
            return result;
            } catch (Exception e) {
                // Logging
                Nebula.Logger.error('Error while findHPII: ' + recordId + ', User: ' + UserInfo.getUserId() + e.getMessage())
                    .addTag('Find HPII');
                Nebula.Logger.saveLog();
                throw new AuraHandledException(e.getMessage());
            }
    }


    /**
     * @description: Fetches Identifier for HPI-O.
     * @param recordId The record ID to query for.
     * @return The Identifier record Id.
     *
     */
    public static String getHPIONumber(String recordId) {
        Set<String> configNameSet = new Set<String>{HPIO};
        // Find configuration for HPI-O using the cache
        Map<String, IdentifierConfiguration__c> cfgMap = getIdConfigByName(configNameSet);
        IdentifierConfiguration__c cfgHPIO = new IdentifierConfiguration__c();
        
        if(cfgMap.containsKey(HPIO)) {
            if(cfgMap.get(HPIO).DisplayObject__c == ORGANISATION) {
                cfgHPIO = cfgMap.get(HPIO);
            } else {
                throw new AuraHandledException(System.Label.NoHPIOIdConfigFound);
            }
        } else {
            throw new AuraHandledException(System.Label.NoHPIOIdConfigFound);
        }

        // Query for HPI-O Identifier (Original SOQL structure preserved)
        List<Identifier> hpioIdentifier = [
            SELECT Id, IdValue, Status__c
            FROM Identifier
            WHERE ParentRecordId = :recordId
            AND IdTypeId = :cfgHPIO.IdTypeCode__c
            AND Status__c = 'Active'
            AND RecordType.Name = 'General'
            AND Type__c = :cfgHPIO.Name 
            WITH SYSTEM_MODE
            LIMIT 1
        ];
        
        if(hpioIdentifier.size() > 0) {
            return hpioIdentifier[0].IdValue;
        } else {
            throw new AuraHandledException(System.Label.HPIIdentifierNotFound);
        }
        
    }   

    /**
     * @description Fetches IdentifierConfiguration__c by Name, filtered by Organisation DisplayObject.
     * @param configNameSet The Name field values (e.g., 'HPI-O', 'AHPRA', 'HPI-I').
     * @return Map of Name to IdentifierConfiguration__c records.
     */
    private static Map<String, IdentifierConfiguration__c> getIdConfigByName(Set<String> configNameSet) {
        Map<String, IdentifierConfiguration__c> configMap = new Map<String, IdentifierConfiguration__c>();
        
        // Query for configurations - always filtered by Organisation DisplayObject
        for (IdentifierConfiguration__c cfg : [
                SELECT Id, IdTypeCode__c, Name, DisplayObject__c
                FROM IdentifierConfiguration__c
                WHERE Name IN :configNameSet
                WITH SYSTEM_MODE
            ]) {
                configMap.put(cfg.Name, cfg);
            }
        
        if (configMap.isEmpty()) {
            throw new AuraHandledException(System.Label.NoIdConfigFound);
        }
        return configMap;
    }

    /**
     * @description Fetches HealthcareProvider
     * @param Account record Id, Healthcare Provider record type Name
     * @return The Healthcare Provider record Id.
     */
    private static Id getHealthCareProvider(String recordId, String recordTypeName) {
        Id practitionerRtId = Schema.SObjectType.HealthcareProvider
        .getRecordTypeInfosByDeveloperName()
        .get(PRACTITIONER_RECORD_TYPE)
        .getRecordTypeId();

        if(practitionerRtId == null) {
            throw new AuraHandledException(System.Label.NoRecTypeFoundForName+ ' ' +PRACTITIONER_RECORD_TYPE);
        }
        Account acc = [
            SELECT Id, TenantId__c
            FROM Account
            WHERE Id = :recordId
            WITH SYSTEM_MODE
            LIMIT 1
        ];
        
        List<HealthcareProvider> hpList = [
            SELECT Id
            FROM HealthcareProvider
            WHERE AccountId = :recordId
            AND TenantId__c = :acc.TenantId__c
            AND RecordTypeId = :practitionerRtId
            WITH SYSTEM_MODE
            LIMIT 1
        ];
        
        Id healthcareProviderId = hpList.isEmpty() ? null : hpList[0].Id;
        
        if (healthcareProviderId == null) {
            throw new AuraHandledException(System.Label.NoPractionerHealthCareProviderFound);
        }
        return healthcareProviderId;
    }
    
    /**
     * @description Checks if the current user has the required permission.
     */
    private static Boolean hasRequiredPermission(String permission) {
        try {
            TstUtil.forceException('hasRequiredPermissionException');
            
            Boolean hasPermission = FeatureManagement.checkPermission(permission);
            
            Nebula.Logger.info('hasRequiredPermission ' + hasPermission);
            return hasPermission;
             
        } catch (Exception e) {
            Nebula.Logger.warn('Permission check failed for ' + permission + ': ' + e.getMessage());
            return false;
        } finally {
            Nebula.Logger.saveLog();
        }
    }

    /**
     * @description Response wrapper for upserting identifiers.
     */
    @TestVisible
    public class UpsertResponseWrapper {
        @AuraEnabled public String responseMessage;
        @AuraEnabled public Id ahpraRecordId;
        @AuraEnabled public Id hpiiRecordId;
        @AuraEnabled public String upsertStatus; // e.g., "SUCCESS", "PARTIAL", "FAILED"
    }

    /**
     * @description Upserts AHPRA and HPI-I Identifier records for a practitioner.
     * @param recordId The Account record ID
     * @param ahpraValue The AHPRA registration number
     * @param hpiiValue The HPI-I number
     * @param hpiiStatus The HPI-I status (Active, Retired, Deactivated)
     * @param validationOption The validation option used (lookupAHPRA or useHPII)
     * @return UpsertResponseWrapper containing operation results
     */
    @AuraEnabled
    public static UpsertResponseWrapper upsertIdentifiers(
        String recordId, 
        String ahpraValue, 
        String hpiiValue, 
        String hpiiStatus,
        String validationOption
    ) {
        // Validate CRUD permissions before proceeding with SOQL
        if (!hasRequiredPermission('ManageUsersAndAccess')) {
            throw new AuraHandledException(System.label.CreateMedicareProviderNumber);
        }
        UpsertResponseWrapper response = new UpsertResponseWrapper();
        response.upsertStatus = 'SUCCESS';
        
        try {
            // Validate inputs
            if (String.isBlank(recordId)) {
                throw new AuraHandledException(System.label.RecordIDIsRequired);
            }

            // Get HealthcareProvider for the Account
            Id healthcareProviderId = getHealthCareProvider(recordId, PRACTITIONER_RECORD_TYPE);

            // Get Identifier Configurations for AHPRA and HPI-I
            Set<String> configNames = new Set<String>();
            if (!String.isBlank(ahpraValue)) {
                configNames.add(AHPRA);
            }
            if (!String.isBlank(hpiiValue)) {
                configNames.add(HPII);
            }

            if (configNames.isEmpty()) {
                throw new AuraHandledException(System.Label.AHPRAorHPIIRequired);
            }

            Map<String, IdentifierConfiguration__c> configMap = getIdConfigByName(configNames);

            // Validate HPI-I consistency if provided
            if (!String.isBlank(hpiiValue)) {
                validateHPIIConsistency(recordId, ahpraValue, hpiiValue, hpiiStatus, validationOption);
            }

            // Collect all identifiers to upsert
            List<Identifier> identifiersListToUpsert = new List<Identifier>();
            List<Identifier> ahpraIdentifiers = new List<Identifier>();
            List<Identifier> hpiiIdentifiers = new List<Identifier>();

            // Prepare AHPRA Identifier if provided
            if (!String.isBlank(ahpraValue)) {
                IdentifierConfiguration__c ahpraConfig = configMap.get(AHPRA);
                if (ahpraConfig == null) {
                    throw new AuraHandledException(System.Label.ErrorAHPRAIdConfigNotFound);
                }

                ahpraIdentifiers = upsertIdentifierRecord(
                    healthcareProviderId,
                    ahpraConfig.IdTypeCode__c,
                    ahpraValue,
                    'Active', // AHPRA is always Active
                    AHPRA
                );

                if (!ahpraIdentifiers.isEmpty()) {
                    identifiersListToUpsert.addAll(ahpraIdentifiers);
                }
            }

            // Prepare HPI-I Identifier if provided
            if (!String.isBlank(hpiiValue)) {
                IdentifierConfiguration__c hpiiConfig = configMap.get(HPII);
                if (hpiiConfig == null) {
                    throw new AuraHandledException(System.Label.ErrorHPIIIdConfigNotFound);
                }

                hpiiIdentifiers = upsertIdentifierRecord(
                    healthcareProviderId,
                    hpiiConfig.IdTypeCode__c,
                    hpiiValue,
                    hpiiStatus, // Use provided status
                    HPII
                );

                if (!hpiiIdentifiers.isEmpty()) {
                    identifiersListToUpsert.addAll(hpiiIdentifiers);
                }
            }

            // Perform single upsert operation for all identifiers
            if (!identifiersListToUpsert.isEmpty()) {
                upsert as system identifiersListToUpsert;
                
                // Set response IDs based on upserted records
                for (Identifier id : identifiersListToUpsert) {
                    if (id.Type__c == AHPRA && id.Status__c == 'Active') {
                        response.ahpraRecordId = id.Id;
                        Nebula.Logger.info('AHPRA Identifier upserted: ' + id.Id)
                            .addTag('Upsert Identifiers');
                    } else if (id.Type__c == HPII && id.Status__c != 'Inactive') {
                        response.hpiiRecordId = id.Id;
                        Nebula.Logger.info('HPI-I Identifier upserted: ' + id.Id)
                            .addTag('Upsert Identifiers');
                    }
                }
            }

            // Set response message
            if (response.ahpraRecordId != null && response.hpiiRecordId != null) {
                response.responseMessage = System.Label.AHPRAAndHPIIUpsertedSuccessfully;
            } else if (response.ahpraRecordId != null) {
                response.responseMessage = System.Label.AHPRAUpsertedSuccessfully;
            } else if (response.hpiiRecordId != null) {
                response.responseMessage = System.Label.HPIIUpsertedSuccessfully;
            } else {
                response.responseMessage = System.Label.NoChangesNeeded;
            }

            Nebula.Logger.saveLog();
            return response;

        } catch (Exception e) {
            response.upsertStatus = 'FAILED';
            response.responseMessage = e.getMessage();
            
            Nebula.Logger.error('Error upserting identifiers: ' + e.getMessage())
                .addTag('Upsert Identifiers')
                .setExceptionDetails(e);
            Nebula.Logger.saveLog();
            
            throw new AuraHandledException(e.getMessage());
        }
    }

    /**
     * @description Helper method to create a new Identifier instance.
     * @param parentRecordId The parent record ID
     * @param idTypeCode The IdTypeCode from IdentifierConfiguration
     * @param idValue The identifier value
     * @param status The status of the identifier
     * @param type The type of identifier (AHPRA or HPI-I)
     * @param recordTypeId The record type ID for the Identifier
     * @return New Identifier instance
     */
    private static Identifier createIdentifierInstance(
        Id parentRecordId,
        String idTypeCode,
        String idValue,
        String status,
        String type,
        Id recordTypeId
    ) {
        return new Identifier(
            ParentRecordId = parentRecordId,
            IdTypeId = idTypeCode,
            IdValue = idValue,
            Status__c = status,
            Type__c = type,
            RecordTypeId = recordTypeId,
            EffectiveDate = System.now(),
            EndDate = null
        );
    }

    /**
     * @description Prepares Identifier records for upsert with versioning logic.
     *              For AHPRA: If IdValue matches, activate it. If IdValue changes, inactivate old and create new.
     *              For HPI-I: If IdValue matches, update status only if needed. If IdValue changes or status is Inactive, inactivate old and create new.
     * @param parentRecordId The parent record ID (HealthcareProvider or Account)
     * @param idTypeCode The IdTypeCode__c from IdentifierConfiguration__c
     * @param idValue The identifier value (AHPRA number or HPI-I number)
     * @param status The status of the identifier (e.g., 'Active', 'Retired', 'Deactivated')
     * @param type The type of identifier (e.g., 'AHPRA', 'HPI-I')
     * @param recordTypeName The record type name for the Identifier (e.g., 'General', 'Practitioner')
     * @return List of Identifier records to be upserted (empty list if no changes needed)
     */
    private static List<Identifier> upsertIdentifierRecord(
        Id parentRecordId, 
        String idTypeCode, 
        String idValue, 
        String status, 
        String type
    ) {
        // Validate required parameters
        if (parentRecordId == null || String.isBlank(idTypeCode) || String.isBlank(idValue)) {
            throw new AuraHandledException(System.Label.ErrorMissingParametersForIdentifier);
        }

        // Get Record Type Id
        Id identifierGeneralRtId = Schema.SObjectType.Identifier
                .getRecordTypeInfosByDeveloperName()
                .get(GENERAL_RECORD_TYPE)
                .getRecordTypeId();

        if (identifierGeneralRtId == null) {
            throw new AuraHandledException(System.Label.NoRecTypeFoundForName +' ' + GENERAL_RECORD_TYPE);
        }

        // List to collect all identifiers that need to be upserted
        List<Identifier> identifiersToUpsert = new List<Identifier>();

        // Query for ALL existing Identifiers (including Inactive) to reuse for duplicate check
        List<Identifier> existingIdentifiers = [
            SELECT Id, IdValue, Status__c, Type__c, IdTypeId, RecordTypeId, EffectiveDate, EndDate
            FROM Identifier
            WHERE ParentRecordId = :parentRecordId
            AND IdTypeId = :idTypeCode
            AND Type__c = :type
            AND RecordTypeId = :identifierGeneralRtId
            WITH SYSTEM_MODE
            ORDER BY EffectiveDate DESC, Status__c DESC
        ];

        // Find active identifier from the list
        Identifier activeIdentifier = null;
        for (Identifier id : existingIdentifiers) {
            if(id.idValue == idValue) {                     //Identifying existing identifier based on Id value. 
                activeIdentifier = id;
                break;
            } else if (id.Status__c != 'Inactive') {        //Identifying existing identifier based on status to update it. 
                activeIdentifier = id;
                break;
            }
        }

        // If active existing record found
        if (activeIdentifier != null) {
            Identifier existingId = activeIdentifier;
            Boolean idValueMatches = (existingId.IdValue == idValue);
            
            // AHPRA Logic
            if (type == AHPRA) {
                if (idValueMatches) {
                    if (existingId.Status__c != 'Active') {
                        existingId.Status__c = 'Active';
                        existingId.EffectiveDate = System.now();
                        existingId.EndDate = null;
                        identifiersToUpsert.add(existingId);
                    }  else {
                        return new List<Identifier>(); // No changes needed
                    }
                } else {
                    // IdValue doesn't match: Inactivate old and create new
                    existingId.Status__c = 'Inactive';
                    existingId.EndDate = System.now();
                    identifiersToUpsert.add(existingId);
                    identifiersToUpsert.add(createIdentifierInstance(parentRecordId, idTypeCode, idValue, 'Active', type, identifierGeneralRtId));
                }
            } 
            // HPI-I Logic
            else if (type == HPII) {
                if (idValueMatches) {
                    // IdValue matches: Update status only if it changed
                    if (existingId.Status__c == 'Inactive') {
                        identifiersToUpsert.add(createIdentifierInstance(parentRecordId, idTypeCode, idValue, status, type, identifierGeneralRtId));
                    } else if (!String.isBlank(status) && existingId.Status__c != status) {
                        // Status changed: update it
                        existingId.Status__c = status;
                        if(status == 'Inactive') {
                            existingId.EndDate = System.now();
                        }
                        identifiersToUpsert.add(existingId);
                    } else {
                        return new List<Identifier>(); // No changes needed
                    }
                } else {
                    // IdValue doesn't match: Inactivate old and create new
                    existingId.Status__c = 'Inactive';
                    existingId.EndDate = System.now();
                    identifiersToUpsert.add(existingId);
                    identifiersToUpsert.add(createIdentifierInstance(parentRecordId, idTypeCode, idValue, status, type, identifierGeneralRtId));
                }
            }
        } else {
            // No existing record found: Insert new Identifier
            if (type == AHPRA) {
                status = 'Active';
            }
            identifiersToUpsert.add(createIdentifierInstance(parentRecordId, idTypeCode, idValue, status, type, identifierGeneralRtId));
        }

        // Check for duplicates in identifiers to upsert against existing identifiers
        List<Identifier> finalIdentifiersToUpsert = new List<Identifier>();
        for (Identifier idToUpsert : identifiersToUpsert) {
            // Only check for duplicates if it's a new record (no Id)
            if (idToUpsert.Id == null) {
                Boolean isDuplicate = false;
                for (Identifier existing : existingIdentifiers) {
                    if (existing.IdValue == idToUpsert.IdValue) {
                        isDuplicate = true;
                        finalIdentifiersToUpsert.add(existing);
                        break;
                    }
                }
                if (!isDuplicate) {
                    finalIdentifiersToUpsert.add(idToUpsert);
                }
            } else {
                finalIdentifiersToUpsert.add(idToUpsert);
            }
        }

        return finalIdentifiersToUpsert;
    }

    /**
     * @description Validates that the provided HPI-I details match the HI Service response.
     *              Throws AuraHandledException on mismatch so client can prompt revalidation.
     */
    @TestVisible
    public static void validateHPIIConsistency(Id recordId, String ahpraValue, String hpiiValue, String hpiiStatus, String validationOption) {
        Object hiResult;
        if(!String.isBlank(validationOption) && validationOption == 'lookupAHPRA') {
            hiResult = findHPII(String.valueOf(recordId), '', ahpraValue);
        } else if(!String.isBlank(validationOption) && validationOption == 'useHPII') {
            hiResult = findHPII(String.valueOf(recordId), hpiiValue, ahpraValue);
        }
        if (hiResult == null) {
            throw new AuraHandledException(System.Label.RetrieveOrValidateAgain);
        }
        try {
            Map<String, Object> resultMap = (Map<String, Object>)JSON.deserializeUntyped(JSON.serialize(hiResult));
            Map<String, Object> success = (resultMap != null) ? (Map<String, Object>)resultMap.get('hiSuccessResponse') : null;
            String respHpii = success != null ? (String)success.get('hpiiNumber') : null;
            String respStatus = success != null ? (String)success.get('providerStatus') : null;
            String respAHPRA = success != null ? (String)success.get('registrationId') : null;

            //When HPII Validation option is Lookup AHPRA, HI response would return registrationId as null
            if (validationOption == 'lookupAHPRA' && !String.isBlank(ahpraValue) && respAHPRA != null && respAHPRA != ahpraValue) {
                throw new AuraHandledException(System.Label.AHPRADoesNotMatch);
            }
            if (respHpii != null && respHpii != hpiiValue) {
                throw new AuraHandledException(System.Label.HPIIDoesNotMatch);
            }
            if (respStatus != null && respStatus != hpiiStatus) {
                throw new AuraHandledException(System.Label.HPIIStatusDoesNotMatch);
            }
        } catch (Exception ve) {
            throw new AuraHandledException(System.Label.HPIIValidationFailedInHIService+' '+ ve.getMessage());
        }
    }
}