/**
 * @description Controller class for ActivateProdaDevice LWC component.
 *              Handles PRODA device activation by interfacing with PRODAActivationService
 *              and creating Identifier records based on activation results.
 * 
 * @group PRODA Integration
 * @see PRODAActivationService
 * @see ActivateProdaDevice LWC
 */
public with sharing class ActivateProdaDeviceController {
    
    // Constants for record types and field values
    private static final String NON_TERMINOLOGY_RECORD_TYPE = 'NonTerminology';
    private static final String PRODA_B2B_DEVICE_TYPE = 'PRODA B2B Device';
    private static final String ACTIVE_STATUS = 'Active';
    
    /**
     * @description Result wrapper for device activation operations.
     *              Contains success status, message, and created identifier ID.
     */
    public class ActivationResult {
        @AuraEnabled public Boolean isSuccess { get; private set; }
        @AuraEnabled public String message { get; private set; }
        @AuraEnabled public Id identifierId { get; private set; }
        
        /**
         * @description Constructor for successful activation result.
         * @param resultMessage Human-readable success message
         * @param createdIdentifierId The ID of created Identifier record
         */
        public ActivationResult(String resultMessage, Id createdIdentifierId) {
            this.isSuccess = true;
            this.message = resultMessage;
            this.identifierId = createdIdentifierId;
        }
        
    }
    
    /**
     * @description Activates a PRODA device by calling PRODAActivationService and creating
     *              an Identifier record upon successful activation.
     *              
     *              This method handles the complete activation workflow:
     *              1. Queries Account to get Tenant ID
     *              2. Creates PRODAActivationService request
     *              3. Calls activation service
     *              4. Creates Identifier record on success
     * 
     * @param parentRecordId The Account ID for the device activation
     * @param raNumber PRODA Organisation ID (RA Number)
     * @param idValue Device identifier/name
     * @param activationCode One-time Device Activation Code (DAC)
     * @return ActivationResult The structured result containing success status and details
     * @throws AuraHandledException If validation fails or activation errors occur
     */
    @AuraEnabled
    public static ActivationResult activateDevice(
        Id parentRecordId, 
        String raNumber, 
        String idValue, 
        String activationCode
    ) {
        try {
            // Log method entry
            Nebula.Logger.info('Starting PRODA device activation from LWC - ParentRecordId: ' + parentRecordId + ', RANumber: ' + raNumber + ', DeviceId: ' + idValue)
                .addTag('PRODA LWC Activation');
            
            // Step 1: Validate input parameters
            validateInputParameters(parentRecordId, raNumber, idValue, activationCode);
            
            // Step 2: Get the Tenant ID from the Account
            String tenantId = getTenantIdFromAccount(parentRecordId);
            
            // Step 3: Create activation request
            PRODAActivationService.ActivationRequest request = new PRODAActivationService.ActivationRequest(
                raNumber,
                idValue,
                activationCode,
                tenantId
            );
            
            // Step 4: Execute activation via PRODAActivationService
            Nebula.Logger.info('Calling PRODAActivationService for device activation - TenantId: ' + tenantId)
                .addTag('PRODA Service Call');
            
            PRODAActivationService.ActivationResult result = PRODAActivationService.activateDevice(request);
            
            // Step 5: Process activation result
            if (result.isSuccess) {
                // Create Identifier record on successful activation
                Id identifierId = createIdentifierRecord(
                    parentRecordId, 
                    raNumber, 
                    idValue, 
                    result.activationResponse
                );

                Identifier identifier = [SELECT Id, Name FROM Identifier WHERE Id = :identifierId WITH USER_MODE LIMIT 1];
                
                Nebula.Logger.info('PRODA device activation completed successfully - IdentifierId: ' + identifierId)
                    .addTag('PRODA Success');
                
                return new ActivationResult('Device "' + identifier.Name + '" was created.', identifierId);
            } else {
                // Log activation failure
                Nebula.Logger.error('PRODA device activation failed: ' + result.message)
                    .addTag('PRODA Failure');
                
                AuraHandledException e = new AuraHandledException('Please recheck the details and try again.');
                e.setMessage('Please recheck the details and try again.');
                throw e;
            }
            
        } catch (AuraHandledException e) {
            // Re-throw AuraHandledException to preserve user-friendly message
            Nebula.Logger.error('PRODA activation failed with handled exception: ' + e.getMessage())
                .addTag('PRODA AuraHandled Error');
            throw e;
            
        } catch (Exception e) {
            // Handle unexpected errors
            String errorMessage = 'An unexpected error occurred during device activation: ' + e.getMessage();
            Nebula.Logger.error(errorMessage, e)
                .addTag('PRODA Unexpected Error');
            AuraHandledException ahe = new AuraHandledException(errorMessage);
            ahe.setMessage(errorMessage);
            throw ahe;
            
        } finally {
            // Ensure all log entries are persisted
            Nebula.Logger.saveLog();
        }
    }
    
    /**
     * @description Validates input parameters for device activation.
     * @param parentRecordId The Account ID (cannot be null)
     * @param raNumber PRODA Organisation ID (cannot be blank)
     * @param idValue Device identifier (cannot be blank)
     * @param activationCode Device Activation Code (cannot be blank, max 40 chars)
     * @throws AuraHandledException If any parameter is invalid
     */
    private static void validateInputParameters(
        Id parentRecordId, 
        String raNumber, 
        String idValue, 
        String activationCode
    ) {
        if (parentRecordId == null) {
            AuraHandledException e = new AuraHandledException('Account is required for device activation.');
            e.setMessage('Account is required for device activation.');
            throw e;
        }
        
        if (String.isBlank(raNumber)) {
            AuraHandledException e = new AuraHandledException('RA Number is required for device activation.');
            e.setMessage('RA Number is required for device activation.');
            throw e;
        }
        
        if (String.isBlank(idValue)) {
            AuraHandledException e = new AuraHandledException('Device Identifier is required for device activation.');
            e.setMessage('Device Identifier is required for device activation.');
            throw e;
        }
        
        if (String.isBlank(activationCode)) {
            AuraHandledException e = new AuraHandledException('Device Activation Code is required for device activation.');
            e.setMessage('Device Activation Code is required for device activation.');
            throw e;
        }
        
        if (activationCode.length() > 40) {
            AuraHandledException e = new AuraHandledException('Device Activation Code cannot exceed 40 characters.');
            e.setMessage('Device Activation Code cannot exceed 40 characters.');
            throw e;
        }
    }
    
    /**
     * @description Gets the Tenant ID text value from the Account's Tenant lookup.
     * @param account The Account record with TenantID__c lookup populated
     * @return String The TenantID__c text value from the related Tenant__c record
     * @throws AuraHandledException If Tenant record not found or TenantID__c is missing
     */
    @TestVisible
    private static String getTenantIdFromAccount(Id accountId) {
        try {
            if (accountId == null) {
                AuraHandledException e = new AuraHandledException('Account record ID must be selected for PRODA device activation.');
                e.setMessage('Account record ID must be selected for PRODA device activation.');
                throw e;
            }
            
            // Query the Tenant__c record to get the actual TenantID__c text value
            List<Account> accounts = [SELECT TenantID__c, TenantID__r.TenantID__c
                FROM Account WHERE Id = :accountId WITH USER_MODE LIMIT 1];
            
            if (accounts.isEmpty()) {
                AuraHandledException e = new AuraHandledException('Account not found for the provided Account record ID.');
                e.setMessage('Account not found for the provided Account record ID.');
                throw e;
            }
            
            Account account = accounts[0];
            
            // As per the HZCM-793 requirement, there will never be a situation where account will exist without tenant
            // so removing checks on the same. 
            
            return account.TenantID__r.TenantID__c;
            
        } catch (QueryException e) {
            Nebula.Logger.error('Error querying Account for Tenant ID: ' + e.getMessage(), e)
                .addTag('Account Query Error');
            AuraHandledException ahe = new AuraHandledException('Unable to retrieve account information. Please verify the account exists.');
            ahe.setMessage('Unable to retrieve account information. Please verify the account exists.');
            throw ahe;
        }
    }
    
    /**
     * @description Creates an Identifier record based on successful PRODA activation.
     * @param parentRecordId The Account ID to associate with the Identifier
     * @param raNumber PRODA Organisation ID
     * @param idValue Device identifier
     * @param activationResponse The response data from PRODA activation
     * @return Id The ID of the created Identifier record
     * @throws AuraHandledException If Identifier creation fails
     */
    private static Id createIdentifierRecord(
        Id parentRecordId, 
        String raNumber, 
        String idValue, 
        Map<String, Object> activationResponse
    ) {
        try {
            Identifier identifier = new Identifier();
            
            // Map basic fields from request
            identifier.IdValue = idValue;
            identifier.RANumber__c = raNumber;
            identifier.ParentRecordId = parentRecordId;
            identifier.NonTerminologyType__c = PRODA_B2B_DEVICE_TYPE;
            identifier.Status__c = ACTIVE_STATUS;
            identifier.SystemStatus__c = ACTIVE_STATUS;
            
            // Assign NonTerminology record type
            assignRecordType(identifier);
            
            
            // Map date fields from activation response if available
            if (activationResponse != null) {
                String keyExpiry = (String) activationResponse.get('keyExpiry');
                String deviceExpiry = (String) activationResponse.get('deviceExpiry');
                
                if (String.isNotBlank(keyExpiry)) {
                    try {
                        identifier.SystemEndDate__c = Datetime.valueOf(keyExpiry);
                    } catch (TypeException e) {
                        Nebula.Logger.error('Unable to parse PRODA key expiry date: ' + keyExpiry, e)
                            .addTag('Date Parse Error');
                        AuraHandledException ahe = new AuraHandledException('Unable to parse the System End Date returned by PRODA. Please contact support.');
                        ahe.setMessage('Unable to parse the System End Date returned by PRODA. Please contact support.');
                        throw ahe;
                    }
                }
                
                if (String.isNotBlank(deviceExpiry)) {
                    try {
                        Datetime expiryDatetime = Datetime.valueOf(deviceExpiry);
                        identifier.ExpiryDate__c = expiryDatetime.format('dd/MM/yyyy');
                    } catch (TypeException e) {
                        Nebula.Logger.error('Unable to parse PRODA device expiry date: ' + deviceExpiry, e)
                            .addTag('Date Parse Error');
                        AuraHandledException ahe = new AuraHandledException('Unable to parse the Device End Date returned by PRODA. Please contact support.');
                        ahe.setMessage('Unable to parse the Device End Date returned by PRODA. Please contact support.');
                        throw ahe;
                    }
                }
            }
            
            // Check if user has create access to Identifier object and required fields
            if (!Schema.sObjectType.Identifier.isCreateable()) {
                AuraHandledException e = new AuraHandledException('Insufficient permissions to create Identifier records.');
                e.setMessage('Insufficient permissions to create Identifier records.');
                throw e;
            }
            
            if (!Schema.sObjectType.Identifier.fields.IdValue.isCreateable() ||
                !Schema.sObjectType.Identifier.fields.RANumber__c.isCreateable() ||
                !Schema.sObjectType.Identifier.fields.ParentRecordId.isCreateable() ||
                !Schema.sObjectType.Identifier.fields.NonTerminologyType__c.isCreateable() ||
                !Schema.sObjectType.Identifier.fields.Status__c.isCreateable() ||
                !Schema.sObjectType.Identifier.fields.SystemStatus__c.isCreateable() ||
                !Schema.sObjectType.Identifier.fields.ExpiryDate__c.isCreateable() ||
                !Schema.sObjectType.Identifier.fields.SystemEndDate__c.isCreateable()) {
                AuraHandledException e = new AuraHandledException('Insufficient permissions to create required Identifier fields.');
                e.setMessage('Insufficient permissions to create required Identifier fields.');
                throw e;
            }
            
            // Insert the Identifier record
            insert as system identifier;
            
            Nebula.Logger.info('Identifier record created successfully - IdentifierId: ' + identifier.Id)
                .addTag('Identifier Creation');
            
            return identifier.Id;
            
        } catch (AuraHandledException e) {
            // Re-throw AuraHandledException to preserve user-friendly message
            throw e;
            
        } catch (Exception e) {
            // Handle DML exceptions and other exceptions (e.g., security exceptions)
            String errorMessage = 'Failed to create Identifier record: ';
            String logTag = 'Identifier Creation Error';
            
            // Extract detailed DML error message if it's a DML exception
            if (e instanceof DmlException) {
                DmlException dmlEx = (DmlException) e;
                if (dmlEx.getNumDml() > 0) {
                    errorMessage += dmlEx.getDmlMessage(0);
                } else {
                    errorMessage += dmlEx.getMessage();
                }
                logTag = 'Identifier DML Error';
            } else {
                errorMessage += e.getMessage();
            }
            
            Nebula.Logger.error(errorMessage, e)
                .addTag(logTag);
            AuraHandledException ahe = new AuraHandledException(errorMessage);
            ahe.setMessage(errorMessage);
            throw ahe;
        }
    }
    
    /**
     * @description Assigns the NonTerminology record type to the Identifier record.
     *              Uses Schema.SObjectType approach for best practice record type assignment.
     * @param identifier The Identifier record to assign the record type to
     */
    private static void assignRecordType(Identifier identifier) {
        try {
            Map<String, Schema.RecordTypeInfo> recordTypeMap = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName();
            
            if (recordTypeMap.containsKey(NON_TERMINOLOGY_RECORD_TYPE)) {
                Schema.RecordTypeInfo nonTerminologyRecordType = recordTypeMap.get(NON_TERMINOLOGY_RECORD_TYPE);
                
                if (nonTerminologyRecordType.isActive()) {
                    identifier.RecordTypeId = nonTerminologyRecordType.getRecordTypeId();
                    Nebula.Logger.debug('Successfully assigned ' + NON_TERMINOLOGY_RECORD_TYPE + ' record type to Identifier record')
                        .addTag('Record Type Assignment');
                } else {
                    Nebula.Logger.warn(NON_TERMINOLOGY_RECORD_TYPE + ' record type is not active, proceeding without record type assignment')
                        .addTag('Record Type Warning');
                }
            } else {
                Nebula.Logger.warn(NON_TERMINOLOGY_RECORD_TYPE + ' record type not found for Identifier object, proceeding without record type assignment')
                    .addTag('Record Type Warning');
            }
        } catch (Exception e) {
            // Log the error but don't fail the entire operation
            Nebula.Logger.error('Error assigning record type to Identifier: ' + e.getMessage(), e)
                .addTag('Record Type Error');
        }
    }
}