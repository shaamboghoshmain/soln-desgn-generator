public with sharing class IdentifiersCalloutController {
    /**
     * @description LWC-callable method to verify identifier details
     * @param identifierName The identifier type (e.g., 'IHI', 'Medicare', 'DVA')
     * @param action The action to perform (e.g., 'verify', 'retrieve')
     * @param patientDetails Patient demographic and identifier information
     * @return VerificationResult Structured result from the verification service
     */

    private static final String VERIFY_ACTION = 'Verify';
    private static final String MEDICARE_VERIFIED = 'Verified';
    private static final String TENANT_CACHE_KEY_PREFIX = 'CurrentContextUserTenantSharingCache';

    @AuraEnabled
    public static VerificationResult verifyIdentifier(String identifierName, String action, PatientDetailsInput patientDetails) {
        try {
            Nebula.Logger.info('Starting identifier verification: ' + identifierName + ' - ' + action)
                .addTag('Identifier Verification');
            
            if (String.isBlank(identifierName)) {
                throw new IdentifiersCalloutException('Identifier name is required');
            }
            if (String.isBlank(action)) {
                throw new IdentifiersCalloutException('Action is required');
            }
            if (patientDetails == null) {
                throw new IdentifiersCalloutException('Patient details are required');
            }
            
            if (action.equalsIgnoreCase(VERIFY_ACTION)) {
                IdentifierOperationResponse dupCheck = performDuplicateCheck(identifierName, patientDetails);
                if (dupCheck.status == ConstantsUtil.DUPLICATE_IDENTIFIER) {
                    Nebula.Logger.info('Duplicates found - returning without API call')
                        .addTag('Duplicate Check');
                    return convertToVerificationResult(dupCheck, identifierName); 
                }
            }
            VerificationResult result = identifierCalloutOrchestrator(identifierName, action, patientDetails);
            
            // Log result - access data from appropriate location
            String resultLog = '';
            if (result.isSuccess != null && result.isSuccess && result.responseData != null) {
                resultLog = 'Response received with data';
                Nebula.Logger.info('Verification completed - With Success: ' + result.isSuccess + ', ' + resultLog)
                .addTag('Identifier Verification');
            } else if (result.isSuccess != null && !result.isSuccess && result.errorData != null) {
                resultLog = 'StatusCode: ' + result.errorData.statusCode + ', ErrorReason: ' + result.errorData.errorReason;
                Nebula.Logger.info('Verification completed - With Failure: ' + result.isSuccess + ', ' + resultLog)
                .addTag('Identifier Verification');
            }
            
            
            
            return result;
        } catch (Exception e) {
            return VerificationResult.createError('SYSTEM_ERROR', e, 'Identifier Verification Error');
        } finally {
            Nebula.Logger.saveLog();
        }
    }

    private static Id getTenantId() {
        String cacheKey = TENANT_CACHE_KEY_PREFIX + UserInfo.getUserId().right(8);

        TenantSharingCacheWrapper tenantCache = RecordSharingUtility.getCurrentUserSessionCache(cacheKey);
        Id tenantId = tenantCache.getTenantRecordSFId();
        return tenantId;
    }
    
    
    private static IdentifierOperationResponse performDuplicateCheck(
        String identifierType,
        PatientDetailsInput patientDetails
    ) {
        String identifierValue;
        String irnNumber = null;
        Id tenantId = getTenantId();
        if (identifierType.equalsIgnoreCase(ConstantsUtil.IDENTIFIER_TYPE_MEDICARE)) {
            identifierValue = patientDetails.medicareNumber;
            irnNumber = patientDetails.irn;
        } else if (identifierType.equalsIgnoreCase(ConstantsUtil.IDENTIFIER_TYPE_IHI)) {
            identifierValue = patientDetails.ihiNumber;
        } else if (identifierType.equalsIgnoreCase(ConstantsUtil.IDENTIFIER_TYPE_DVA)) {
            identifierValue = patientDetails.dvaNumber;
        } else {
            return IdentifierOperationResponse.createSuccess();
        }
        return DuplicateIdentifierChecker.checkDuplicate(
            identifierType,
            identifierValue,
            irnNumber,
            tenantId,//tenantRecords[0].id,
            null
        );
    }
    /**
     * ADAPTER METHOD - Convert service response to transport format
     */
    private static VerificationResult convertToVerificationResult(IdentifierOperationResponse serviceResponse, String identifierType) {
        VerificationResult result = new VerificationResult();
        result.isDuplicate = true;
        if (serviceResponse.status == ConstantsUtil.DUPLICATE_IDENTIFIER && !serviceResponse.duplicateCards.isEmpty()) {
            result.duplicateData = new Map<String, Object>();
            result.duplicateData.put('duplicateMatches', serviceResponse.duplicateCards);
            result.duplicateData.put('identifierType', identifierType);
        }
        return result;
    }
    /**
     * @description Orchestrates identifier verification by dynamically calling the configured service
     * @param identifierName The identifier type
     * @param action The action to perform
     * @param patientDetails Patient information
     * @return VerificationResult Result from the service
     */
    public static VerificationResult identifierCalloutOrchestrator(String identifierName, String action, PatientDetailsInput patientDetails) {
        
        // HZPM-268: PRE-RETRIEVAL DUPLICATE CHECKS
        // ============================================================
        // Execute duplicate checks BEFORE calling external services
        // Hierarchy: Medicare Verified → Medicare Unverified → DVA → IHI
        // ============================================================
        // Get tenant ID from tenant record
        Id tenantId = getTenantId();

        // Determine search criteria and check hierarchy
        String searchIdentifierType;
        String normalizedIdentifierValue;
        String irnNumber = null;
        Boolean skipDuplicateCheck = false;
        // Hierarchy: Medicare Verified → Medicare Unverified → DVA → IHI
        if (String.isNotBlank(patientDetails.medicareNumber)) {
            String medicareStatus = patientDetails.medicareStatus; // 'Verified' or 'Unverified'
            if (medicareStatus == MEDICARE_VERIFIED) {
                // Medicare Verified → Skip duplicate check, proceed to HI Service
                skipDuplicateCheck = true;
                Nebula.Logger.info('Medicare is verified - skipping duplicate check')
                    .addTag('Identifier Duplicate Check');
            } else {
                // Medicare Not Verified → Check Medicare9 + IRN
                searchIdentifierType = ConstantsUtil.IDENTIFIER_TYPE_MEDICARE;
                normalizedIdentifierValue = patientDetails.medicareNumber;
                irnNumber = patientDetails.irn;
                Nebula.Logger.info('Medicare unverified - checking duplicates')
                    .addTag('Identifier Duplicate Check');
            }
        } else if (String.isNotBlank(patientDetails.dvaNumber)) {
            // DVA present → Check DVA
            searchIdentifierType = ConstantsUtil.IDENTIFIER_TYPE_DVA;
            normalizedIdentifierValue = patientDetails.dvaNumber;
            Nebula.Logger.info('DVA present - checking duplicates')
                .addTag('Identifier Duplicate Check');
        } else if (String.isNotBlank(patientDetails.ihiNumber)) {
            // IHI present → Check IHI
            searchIdentifierType = ConstantsUtil.IDENTIFIER_TYPE_IHI;
            normalizedIdentifierValue = patientDetails.ihiNumber;
            Nebula.Logger.info('IHI present - checking duplicates')
                .addTag('Identifier Duplicate Check');
        } else {
            Nebula.Logger.warn('No search criteria provided for duplicate check')
                .addTag('Identifier Duplicate Check');
            return VerificationResult.createError(
                'VALIDATION_ERROR',
                'No search criteria provided',
                'Validation Error'
            );
        }
        // Execute PRE-retrieval duplicate check (if not skipped)
        if (!skipDuplicateCheck) {
            // Call HZPM-428 duplicate checker
            IdentifierOperationResponse dupResult =
                DuplicateIdentifierChecker.checkDuplicate(
                    searchIdentifierType,
                    normalizedIdentifierValue,
                    irnNumber,
                    tenantId,
                    patientDetails.patientId
                );
            // If duplicate found, BLOCK HI Service call
            if (dupResult.status == ConstantsUtil.DUPLICATE_IDENTIFIER) {
                // Use adapter method to convert service response to transport format
                return convertToVerificationResult(dupResult, searchIdentifierType);
            }
            Nebula.Logger.info('No PRE-retrieval duplicates - proceeding with HI Service call')
                .addTag('Identifier Duplicate Check');
        }
        
        Nebula.Logger.debug('Querying custom metadata for: ' + identifierName + ' - ' + action)
            .addTag('Metadata Query');
        
        // Query custom metadata for class and method names
        // Using WITH SYSTEM_MODE to bypass sharing and field-level security
        List<IdentifierIntegrationMap__mdt> configs = [
            SELECT ApexClassName__c, ApexMethodName__c, NamespacePrefix
            FROM IdentifierIntegrationMap__mdt
            WHERE IdentifierName__c = :identifierName
            AND IdentifierAction__c = :action
            WITH SYSTEM_MODE
            LIMIT 1
        ];
        
        Nebula.Logger.debug('Metadata query result: Found ' + configs.size() + ' configuration(s)')
            .addTag('Metadata Query');
        if (configs.isEmpty()) {
            return VerificationResult.createError(
                'CONFIG_ERROR',
                'No configuration found for identifier: ' + identifierName + ', action: ' + action,
                'Config Error'
            );
        }
        IdentifierIntegrationMap__mdt config = configs[0];
        Map<String, Object> params = new Map<String, Object>();
        params.put('patientDetails', patientDetails);
        String namespacePrefix = config.NamespacePrefix;
        String className = config.ApexClassName__c;
        String methodName = config.ApexMethodName__c;
        String fullyQualifiedClassName = String.isNotBlank(namespacePrefix) 
            ? namespacePrefix + '.' + className 
            : className;
        
        Nebula.Logger.debug('Calling service: ' + fullyQualifiedClassName + '.' + methodName)
            .addTag('Service Call');
        // Dynamically instantiate the class with namespace support
        Type classType;
        Object instance;
        try {
            // Test framework exception hook
            TstUtil.forceException('identifierCallout_classInstantiation');
            
            classType = Type.forName(namespacePrefix, className);
            if (classType == null) {
                return VerificationResult.createError(
                    'CLASS_ERROR',
                    'Class not found: ' + fullyQualifiedClassName,
                    'Class Error'
                );
            }
            instance = classType.newInstance();
        } catch (Exception e) {
            Nebula.Logger.error('Failed to instantiate class: ' + e.getMessage() + ' - ' + fullyQualifiedClassName, e)
                .addTag('Class Instantiation Error');
            return VerificationResult.createError(
                'CLASS_ERROR',
                'Failed to instantiate class: ' + fullyQualifiedClassName + ' - ' + e.getMessage(),
                'Class Error'
            );
        }
        // Call the method using Callable interface
        Callable callableInstance = (Callable) instance;
        
        Nebula.Logger.debug('Calling method via Callable interface: ' + methodName)
            .addTag('Callable Invocation');
        
        Object result = callableInstance.call(methodName, params);
        
        Nebula.Logger.debug('Method call completed - ResultType: ' + String.valueOf(result))
            .addTag('Callable Invocation');
        
        // Cast result to VerificationResult (services should return VerificationResult)
        if (result instanceof VerificationResult) {
            
            VerificationResult vResult = (VerificationResult) result;
            
            if(vResult.isSuccess) {
                String returnedIHI = (String) vResult.responseData.get('ihiNumber');       
           
                IdentifierOperationResponse dupCheck=  DuplicateIdentifierChecker.checkDuplicate(ConstantsUtil.IDENTIFIER_TYPE_IHI,returnedIHI,null,tenantId,patientDetails.patientId);
                
                if(dupCheck.status == ConstantsUtil.DUPLICATE_IDENTIFIER){               
                    Nebula.Logger.info('Duplicates found - returning duplicate records')
                        .addTag('Duplicate Check');
                    VerificationResult duplicateResult = convertToVerificationResult(dupCheck, identifierName);
                    duplicateResult.isSuccess = true;
                    duplicateResult.responseData = vResult.responseData;
                    return duplicateResult;
                }
            }

            Nebula.Logger.debug('Returning VerificationResult : ' + vResult.isSuccess)
                .addTag('Service Response');
            return vResult;
        } 
         else {
            return VerificationResult.createError(
                'INVALID_RESPONSE',
                'Service returned invalid response type. Expected VerificationResult.',
                'Service Response'
            );
        }
    }
    public class IdentifiersCalloutException extends Exception {}
}