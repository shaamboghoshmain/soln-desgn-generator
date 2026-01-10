/**
 * @description Controller class for AddIdentifierForm LWC component.
 *              Handles creation of Identifier records with proper validation and logging.
 * 
 * @group Identifier Management
 * @see AddIdentifierForm LWC
 */
public with sharing class AddIdentifierFormController {
    
    // Constants for record types
    private static final String GENERAL_RECORD_TYPE = 'General';
    @TestVisible
    private static final String IDENTIFIER_STATUS_ACTIVE = 'Active';
    
    // Identifier type constants
    @TestVisible
    private static final String IDENTIFIER_TYPE_HPIO = 'HPI-O';
    
    private static final String TENANT_CACHE_KEY_PREFIX = 'CurrentContextUserTenantSharingCache';

    /**
     * @description Custom exception for permission-related errors in Identifier operations.
     *              This exception is thrown when users lack necessary permissions
     *              to create or modify Identifier records.
     */
    public class AddIdentifierFormControllerException extends Exception {
    }
    
    /**
     * @description Result wrapper for identifier creation operations.
     *              Contains record ID and auto-generated Name.
     */
    public class IdentifierResult {
        @AuraEnabled public String recordId { get; private set; }
        @AuraEnabled public String recordName { get; private set; }
        
        /**
         * @description Constructor for successful identifier creation result.
         * @param createdRecordId The ID of created Identifier record
         * @param createdRecordName The auto-generated Name of created Identifier record
         */
        public IdentifierResult(String createdRecordId, String createdRecordName) {
            this.recordId = createdRecordId;
            this.recordName = createdRecordName;
        }
    }
    
    /**
     * @description Wrapper class to hold simplified identifier configuration data for UI display.
     */
    public class IdentifierTypeOption {
        @AuraEnabled public String id { get; private set; }
        @AuraEnabled public String name { get; private set; }
        
        public IdentifierTypeOption(String configId, String configName) {
            this.id = configId;
            this.name = configName;
        }
    }
    
    /**
     * @description Retrieves HPI-O Identifier Configuration for Organisation using HPIOValidator.
     *              Used to populate the Identifier Type picklist in the form.
     * 
     * @return List<IdentifierTypeOption> List containing the HPI-O identifier type option
     * @throws AuraHandledException If HPI-O configuration not found or user lacks access
     */
    @AuraEnabled(cacheable=true)
    public static List<IdentifierTypeOption> getIdentifierTypes() {
        try {
            // Test hook to force exception for testing generic exception handling
            TstUtil.forceException('getIdentifierTypesGenericException');
            
            // Log method entry
            Nebula.Logger.info('Fetching HPI-O Identifier configuration using HPIOValidator')
                .addTag('Identifier Config Query');
            
            // Check object-level access
            if (!Schema.sObjectType.IdentifierConfiguration__c.isAccessible()) {
                AuraHandledException e = new AuraHandledException('Insufficient permissions to access Identifier Configuration records.');
                e.setMessage('Insufficient permissions to access Identifier Configuration records.');
                throw e;
            }
            
            // Use HPIOValidator to get HPI-O config for Organisation
            IdentifierConfiguration__c hpioConfig = HPIOValidator.getHPIOConfig('Organisation');
            
            if (hpioConfig == null) {
                AuraHandledException e = new AuraHandledException('HPI-O Identifier Configuration not found for Organisation. Please contact your administrator.');
                e.setMessage('HPI-O Identifier Configuration not found for Organisation. Please contact your administrator.');
                throw e;
            }
            
            // Build list with single HPI-O option
            List<IdentifierTypeOption> options = new List<IdentifierTypeOption>{
                new IdentifierTypeOption(hpioConfig.Id, hpioConfig.Name)
            };
            
            Nebula.Logger.info('Successfully retrieved HPI-O Identifier Type from HPIOValidator')
                .addTag('Identifier Config Success');
            
            return options;
            
        } catch (AuraHandledException e) {
            Nebula.Logger.error('Failed to fetch identifier types with handled exception: ' + e.getMessage())
                .addTag('Identifier Config Error');
            throw e;
            
        } catch (Exception e) {
            Nebula.Logger.error('Failed to fetch identifier types with unexpected exception: ' + e.getMessage(), e)
                .addTag('Identifier Config Error')
                .addTag('Unexpected Exception');
            AuraHandledException ahe = new AuraHandledException('An unexpected error occurred while fetching identifier types. Please contact your administrator.');
            ahe.setMessage('An unexpected error occurred while fetching identifier types. Please contact your administrator.');
            throw ahe;
            
        } finally {
            Nebula.Logger.saveLog();
        }
    }
    
    /**
     * @description Creates a new Identifier record with proper validation and error handling.
     *              
     *              This method handles the complete identifier creation workflow:
     *              1. Retrieves IdentifierConfiguration using HPIOValidator.getHPIOConfig()
     *              2. Validates HPI-O format using HPIOValidator (blank, 16 digits, numeric)
     *              3. Validates HPI-O prefix using HPIOValidator (must start with 800362)
     *              4. Validates for duplicates using HPIOValidator
     *              5. Validates parentRecordId is not blank
     *              6. Validates user permissions (before making any external callouts)
     *              7. For HPIO type, verifies with HI Service via HIFacade.validateHPIO
     *              8. Gets General record type for Identifier
     *              9. Creates and inserts Identifier record
     *              10. Returns result with record ID and auto-generated Name
     * 
     * @param parentRecordId Account Id (ParentRecordId) for the Identifier
     * @param identifierType Identifier type name (e.g., 'HPI-O')
     * @param identifierValue The identifier value (16 digits)
     * @return IdentifierResult The structured result containing record ID and Name
     * @throws AuraHandledException If validation fails or creation errors occur
     */
    @AuraEnabled
    public static IdentifierResult createIdentifier(
        String parentRecordId,
        String identifierType,
        String identifierValue
    ) {
        try {
            // Test hook to force exception for testing generic exception handling
            TstUtil.forceException('createIdentifierGenericException');
            
            // Log method entry
            Nebula.Logger.info('Starting Identifier creation from LWC - ParentRecordId: ' + parentRecordId + ', Type: ' + identifierType)
                .addTag('Identifier LWC Creation');
            
            // Step 1: Check if this is HPIO type and get appropriate IdentifierConfiguration
            IdentifierConfiguration__c idConfig;
            if (identifierType == 'HPI-O') {
                idConfig = HPIOValidator.getHPIOConfig('Organisation');
            } else {
                // For non-HPIO types, we would need different logic here
                // Currently only HPIO is supported
                AuraHandledException e = new AuraHandledException('Identifier type "' + identifierType + '" is not currently supported.');
                e.setMessage('Identifier type "' + identifierType + '" is not currently supported.');
                throw e;
            }
            
            if (idConfig == null) {
                AuraHandledException e = new AuraHandledException('HPI-O Identifier Configuration not found for Organisation. Please contact your administrator.');
                e.setMessage('HPI-O Identifier Configuration not found for Organisation. Please contact your administrator.');
                throw e;
            }
            
            Id codeSetBundleId = idConfig.IdTypeCode__c;
            String identifierTypeName = idConfig.Name;
            
            if (codeSetBundleId == null) {
                AuraHandledException e = new AuraHandledException('IdTypeCode is not configured for this Identifier Type. Please contact your administrator.');
                e.setMessage('IdTypeCode is not configured for this Identifier Type. Please contact your administrator.');
                throw e;
            }
            
            Nebula.Logger.debug('Retrieved HPI-O Config - CodeSetBundle Id: ' + codeSetBundleId + ', Type Name: ' + identifierTypeName)
                .addTag('IdentifierConfig Retrieval');
            
            // Step 2: Validate HPI-O format using HPIOValidator (16 digits, numeric)
            if (!HPIOValidator.validateFormat(identifierValue)) {
                AuraHandledException e = new AuraHandledException(System.Label.AddIdentifierInvalidLength);
                e.setMessage(System.Label.AddIdentifierInvalidLength);
                Nebula.Logger.error('HPI-O format validation failed for value: ' + identifierValue)
                    .addTag('Format Validation Error');
                throw e;
            }
            
            // Step 3: Validate HPI-O prefix using HPIOValidator (must start with 800362)
            if (!HPIOValidator.validatePrefix(identifierValue)) {
                AuraHandledException e = new AuraHandledException(System.Label.AddIdentifierInvalidLength);
                e.setMessage(System.Label.AddIdentifierInvalidLength);
                Nebula.Logger.error('HPI-O prefix validation failed for value: ' + identifierValue)
                    .addTag('Prefix Validation Error');
                throw e;
            }

            // Step 4a: Validate Luhn check digit (checksum)
            if (!HIServiceCommon.validateLuhnCheck(identifierValue)) {
                AuraHandledException e = new AuraHandledException(System.Label.AddIdentifierInvalidChecksum);
                e.setMessage(System.Label.AddIdentifierInvalidChecksum);
                Nebula.Logger.error('HPI-O checksum validation failed for value: ' + identifierValue)
                    .addTag('Checksum Validation Error');
                throw e;
            }
            
            // Step 4b: Validate for duplicates using HPIOValidator
            Set<String> idNumbersToValidate = new Set<String>{ identifierValue };
            Map<String, Boolean> duplicateResults = HPIOValidator.validateDuplicateBulk(idNumbersToValidate, idConfig);
            
            if (duplicateResults.containsKey(identifierValue) && !duplicateResults.get(identifierValue)) {
                // false means duplicate exists
                AuraHandledException e = new AuraHandledException(System.Label.AddIdentifierDuplicateIdentifier);
                e.setMessage(System.Label.AddIdentifierDuplicateIdentifier);
                Nebula.Logger.error('Duplicate HPI-O identifier detected: ' + identifierValue)
                    .addTag('Duplicate Validation Error');
                throw e;
            }
            
            // Step 5: Validate parentRecordId is not blank before making any callouts
            if (String.isBlank(parentRecordId)) {
                AuraHandledException e = new AuraHandledException(System.Label.AddIdentifierCompleteField);
                e.setMessage(System.Label.AddIdentifierCompleteField);
                throw e;
            }
            
            // Step 6: Validate user has necessary permissions (before making any external callouts)
            validateUserPermissions();
            
            // Step 7: Verify HPIO with HI Service based on identifier type
            // Use case statement for future-proofing when other identifier types need verification
            switch on identifierTypeName {
                when 'HPI-O' {
                    verifyHPIOWithHIService(identifierValue);
                }
                // Future identifier types can be added here (use literal string values in when clauses)
            }
            
            // Step 8: Get "General" RecordType for Identifier
            Schema.RecordTypeInfo rtInfo = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName().get(GENERAL_RECORD_TYPE);
            if (rtInfo == null) {
                AuraHandledException e = new AuraHandledException('General Record Type not found for Identifier object. Please contact your administrator.');
                e.setMessage('General Record Type not found for Identifier object. Please contact your administrator.');
                throw e;
            }
            Id recordTypeId = rtInfo.getRecordTypeId();
            
            // Step 9: Create Identifier record
            Id identifierId = createIdentifierRecord(
                parentRecordId,
                recordTypeId,
                codeSetBundleId,
                identifierValue,
                identifierTypeName
            );
            
            // Step 10: Query the created record to get the auto-number Name field
            Identifier createdIdentifier = [
                SELECT Id, Name
                FROM Identifier
                WHERE Id = :identifierId
                WITH USER_MODE
                LIMIT 1
            ];
            
            Nebula.Logger.info('Identifier creation completed successfully - IdentifierId: ' + identifierId + ', Name: ' + createdIdentifier.Name)
                .addTag('Identifier Success');
            
            return new IdentifierResult(createdIdentifier.Id, createdIdentifier.Name);
            
        } catch (AuraHandledException e) {
            Nebula.Logger.error('Identifier creation failed with handled exception: ' + e.getMessage())
                .addTag('Identifier AuraHandled Error');
            throw e;
            
        } catch (DmlException e) {
            // Handle DML exceptions with detailed error message
            String errorMessage = System.Label.AddIdentifierCreateFailed;
            if (e.getNumDml() > 0) {
                errorMessage += ' ' + e.getDmlMessage(0);
            } else {
                errorMessage += ' ' + e.getMessage();
            }
            AuraHandledException ahe = handleAndThrowAuraException(errorMessage, e, 'Identifier DML Error');
            throw ahe;
            
        } catch (AddIdentifierFormControllerException e) {
            // Custom permission exception - use exception message directly
            String errorMessage = System.Label.AddIdentifierCreateFailed + ' ' + e.getMessage();
            AuraHandledException ahe = handleAndThrowAuraException(errorMessage, e, 'Identifier Permission Error');
            throw ahe;
            
        } catch (Exception e) {
            // Handle any other unexpected exceptions
            String errorMessage = System.Label.AddIdentifierCreateFailed + ' ' + e.getMessage();
            AuraHandledException ahe = handleAndThrowAuraException(errorMessage, e, 'Identifier Creation Error');
            throw ahe;

        } finally {
            Nebula.Logger.saveLog();
        }
    }
    
    /**
     * @description Validates that the user has necessary permissions to create Identifier records.
     * @throws AddIdentifierFormControllerException If user lacks required permissions
     */
    @TestVisible
    private static void validateUserPermissions() {
        // Check if user has create access to Identifier object
        if (!Schema.sObjectType.Identifier.isCreateable()) {
            throw new AddIdentifierFormControllerException('Insufficient permissions to create Identifier records.');
        }
        
        // Check field-level security for required fields
        if (!Schema.sObjectType.Identifier.fields.RecordTypeId.isCreateable() ||
            !Schema.sObjectType.Identifier.fields.ParentRecordId.isCreateable() ||
            !Schema.sObjectType.Identifier.fields.IdTypeId.isCreateable() ||
            !Schema.sObjectType.Identifier.fields.IdValue.isCreateable() ||
            !Schema.sObjectType.Identifier.fields.Type__c.isCreateable()) {
            AuraHandledException e = new AuraHandledException('Insufficient permissions to access required Identifier fields.');
            e.setMessage('Insufficient permissions to access required Identifier fields.');
            throw e;
        }
        
        Nebula.Logger.debug('User permissions validated successfully')
            .addTag('Permission Validation');
    }
    
    /**
     * @description Verifies HPIO with HI Service via HIFacade.validateHPIO
     *              Only creates the Identifier if status is "A" (Active)
     *              For other statuses or errors, throws appropriate exception
     * 
     * @param identifierValue The HPIO value to verify
     * @throws AuraHandledException If verification fails or status is not Active
     */
    @TestVisible
    private static void verifyHPIOWithHIService(String identifierValue) {
        try {
            // Build cache key based on current user ID
            String sessionCacheKey = TENANT_CACHE_KEY_PREFIX + UserInfo.getUserId().right(8);
            // Get tenant sharing cache from session, there is already a check in the duplicate verification for blank tenant ID
            TenantSharingCacheWrapper tenantCache = RecordSharingUtility.getCurrentUserSessionCache(sessionCacheKey);
            String tenantId  = tenantCache?.getTenantId();
            
            // Build request header and body following the pattern from AnonApexClassP1
            Map<String,Object> mapRequestHeader = new Map<String,Object>();
            mapRequestHeader.put(HPIOServiceHandler.REQUEST_HEADER_HPIO, identifierValue);
            mapRequestHeader.put(HPIOServiceHandler.REQUEST_HEADER_TENANT_ID, tenantId);
            
            Map<String,Object> mapRequestBody = new Map<String,Object>();
            mapRequestBody.put(HPIOServiceHandler.REQUEST_ATTRIBUTE_HPIO_NUMBER, identifierValue);
            
            Nebula.Logger.info('Calling HIFacade.validateHPIO for HPIO: ' + identifierValue)
                .addTag('HPIO Verification');
            
            // Call HIFacade to validate HPIO
            HIService.ServiceResponse response = HIFacade.validateHPIO(mapRequestHeader, mapRequestBody);
            
            // Check if the request was successful
            if (!response.isSuccess) {
                // Handle failure response
                String errorReason = 'Unknown error';
                if (response.failureResponse != null && String.isNotBlank(response.failureResponse.errorReason)) {
                    errorReason = response.failureResponse.errorReason;
                }
                
                Nebula.Logger.error('HPIO verification failed - Error: ' + errorReason)
                    .addTag('HPIO Verification Failed');
                
                AuraHandledException e = new AuraHandledException('HPIO_VERIFICATION_API_ERROR: ' + errorReason);
                e.setMessage('HPIO_VERIFICATION_API_ERROR: ' + errorReason);
                throw e;
            }
            
            // Cast the success response to HPIOServiceHandler.Response
            HPIOServiceHandler.Response hpioResponse = (HPIOServiceHandler.Response) response.hiSuccessResponse;
            
            if (hpioResponse == null) {
                AuraHandledException e = new AuraHandledException('HPIO_VERIFICATION_API_ERROR: Invalid response from HI Service.');
                e.setMessage('HPIO_VERIFICATION_API_ERROR: Invalid response from HI Service.');
                throw e;
            }
            
            // Check the status - only "A" (Active) is allowed
            if (hpioResponse.status == 'A') {
                Nebula.Logger.info('HPIO verification successful - Status: Active')
                    .addTag('HPIO Verification Success');
                // Continue with identifier creation
                return;
            } else if (hpioResponse.status == 'R') {
                // Retired status
                Nebula.Logger.error('HPIO verification failed - Status: Retired')
                    .addTag('HPIO Verification Failed');
                AuraHandledException e = new AuraHandledException(System.Label.AddIdentifierHPIORetired);
                e.setMessage(System.Label.AddIdentifierHPIORetired);
                throw e;
            } else if (hpioResponse.status == 'D') {
                // Deactivated status
                Nebula.Logger.error('HPIO verification failed - Status: Deactivated')
                    .addTag('HPIO Verification Failed');
                AuraHandledException e = new AuraHandledException(System.Label.AddIdentifierHPIODeactivated);
                e.setMessage(System.Label.AddIdentifierHPIODeactivated);
                throw e;
            } else {
                // Other status
                Nebula.Logger.error('HPIO verification failed - Status: ' + hpioResponse.status)
                    .addTag('HPIO Verification Failed');
                AuraHandledException e = new AuraHandledException(System.Label.AddIdentifierHPIOInvalidStatus);
                e.setMessage(System.Label.AddIdentifierHPIOInvalidStatus);
                throw e;
            }
            
        } catch (HIService.HIServiceException e) {
            // Handle HI Service exceptions
            // Wrap all HIServiceExceptions as AuraHandledExceptions so they can be properly caught by caller
            if (e.getMessage() != null && e.getMessage().contains('Failed to connect to HI Service')) {
                // Connection error - wrap with user-friendly code for LWC
                Nebula.Logger.error('HPIO verification connection error: ' + e.getMessage(), e)
                    .addTag('HPIO Verification Connection Error');
                AuraHandledException ahe = new AuraHandledException(System.Label.AddIdentifierHPIOConnectionError);
                ahe.setMessage(System.Label.AddIdentifierHPIOConnectionError);
                throw ahe;
            } else {
                // Other HI Service errors - wrap as AuraHandledException (e.g., validation errors, invalid format)
                Nebula.Logger.error('HPIO verification HI Service error: ' + e.getMessage(), e)
                    .addTag('HPIO Verification Error');
                AuraHandledException ahe = new AuraHandledException('HPIO_VERIFICATION_API_ERROR: ' + e.getMessage());
                ahe.setMessage('HPIO_VERIFICATION_API_ERROR: ' + e.getMessage());
                throw ahe;
            }
        } catch (AuraHandledException e) {
            // Re-throw AuraHandledExceptions (includes our wrapped ones and status-based ones)
            throw e;
        } catch (Exception e) {
            // Handle truly unexpected exceptions
            Nebula.Logger.error('HPIO verification unexpected error: ' + e.getMessage(), e)
                .addTag('HPIO Verification Unexpected Error');
            AuraHandledException ahe = new AuraHandledException(System.Label.AddIdentifierHPIOGenericError);
            ahe.setMessage(System.Label.AddIdentifierHPIOGenericError);
            throw ahe;
        }
    }
    
    /**
     * @description Creates and inserts an Identifier record.
     * @param parentRecordId Account Id (ParentRecordId)
     * @param recordTypeId General record type Id
     * @param codeSetBundleId CodeSetBundle Id (IdTypeCode)
     * @param identifierValue The identifier value
     * @return Id The ID of the created Identifier record
     * @throws AuraHandledException If Identifier creation fails
     */
    @TestVisible
    private static Id createIdentifierRecord(
        String parentRecordId,
        Id recordTypeId,
        Id codeSetBundleId,
        String identifierValue,
        String identifierType
    ) {
        try {
            Identifier newIdentifier = new Identifier(
                RecordTypeId = recordTypeId,
                ParentRecordId = parentRecordId,
                IdTypeId = codeSetBundleId,
                IdValue = identifierValue,
                Type__c = identifierType,
                Status__c = IDENTIFIER_STATUS_ACTIVE
            );
            
            // Insert the Identifier record with user mode to enforce field-level security
            insert as user newIdentifier;
            
            Nebula.Logger.info('Identifier record created successfully - IdentifierId: ' + newIdentifier.Id)
                .addTag('Identifier Creation');
            
            return newIdentifier.Id;
            
        } catch (DmlException e) {
            // Handle DML exceptions with detailed error message
            String errorMessage = System.Label.AddIdentifierCreateFailed + ' ' + e.getDmlMessage(0);
            
            Nebula.Logger.error(errorMessage, e)
                .addTag('Identifier DML Error');
            AuraHandledException ahe = new AuraHandledException(errorMessage);
            ahe.setMessage(errorMessage);
            throw ahe;
        }
    }
    
    /**
     * @description Generic method to handle exceptions by logging them and throwing an AuraHandledException.
     *              This centralizes the error handling logic for consistent logging and error messaging.
     * 
     * @param errorMessage The error message to log and display to the user
     * @param e The exception to log
     * @param logTag The tag to add to the logger for categorization
     * @throws AuraHandledException Always throws with the provided error message
     */
    private static AuraHandledException handleAndThrowAuraException(String errorMessage, Exception e, String logTag) {
        Nebula.Logger.error(errorMessage, e)
            .addTag(logTag);
        AuraHandledException ahe = new AuraHandledException(errorMessage);
        ahe.setMessage(errorMessage);
        return ahe;
    }
}