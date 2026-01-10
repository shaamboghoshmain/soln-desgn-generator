/**
 * @description Australian IHI Retrieve service
 * Handles retrieval of IHI
 */
public with sharing class AURetrieveIHIService implements Callable{
    
    // Error Codes
    private static final String ERROR_CODE_INVALID_INPUT = 'INVALID_INPUT';
    private static final String ERROR_CODE_INSUFFICIENT_PERMISSIONS = 'INSUFFICIENT_PERMISSIONS';
    private static final String ERROR_CODE_METHOD_NOT_FOUND = 'METHOD_NOT_FOUND';
    private static final String ERROR_CODE_EXCEPTION = 'EXCEPTION';
    private static final String ERROR_CODE_MISSING_IHI = 'MISSING_IHI';
    private static final String ERROR_CODE_IHI_RETRIEVE_ERROR = 'IHI_RETRIEVE_ERROR';

    // Error messages
    private static final String MSG_PATIENT_DETAILS_REQUIRED = 'Patient details are required';
    private static final String MSG_METHOD_NOT_FOUND = 'Method not found: ';
    private static final String MSG_INSUFFICIENT_PERMISSIONS = 'Insufficient permissions to verify identifiers - User does not have RegisterPatientPermission';
    private static final String MSG_IHI_NUMBER_REQUIRED = 'IHI number is required';
    // Log tags
    private static final String LOG_TAG_AU_RETRIEVE_SERVICE = 'AU IHI Retrieve Service';
    private static final String LOG_TAG_PERMISSION_CHECK = 'Permission Check';
    private static final String LOG_TAG_IHI_RETRIEVE = 'IHI Retireve';
    private static final String LOG_TAG_AU_RETRIEVE_SERVICE_ERROR = 'AU Retrieve Service Error';
    private static final String LOG_TAG_IHI_RETRIEVE_ERROR = 'IHI Retrieve Error';
    public static final String SERVICE_SETTINGS_TELSTRA_HEALTH_HI_SERVICE = 'TelstraHealthHIService';

    /**
     * @description Test-visible settings override for unit testing.
     *              When set in test context, bypasses SOQL query for custom metadata.
     */
    @TestVisible
    private static ServicesSettings__mdt testSettings;
    /**
     * @description Callable interface implementation for dynamic method invocation
     * @param action The method name to invoke
     * @param args Parameters for the method
     * @return VerificationResult from the verification service
     */
    public Object call(String action, Map<String, Object> args) {
        Nebula.Logger.info('AURetrieveIHIService.call invoked - Action: ' + action)
            .addTag(LOG_TAG_AU_RETRIEVE_SERVICE);
        
        // Check custom permission before proceeding
        if (!FeatureManagement.checkPermission('th_dev__RegisterPatientPermission')) {
            return VerificationResult.createError(
                ERROR_CODE_INSUFFICIENT_PERMISSIONS,
                MSG_INSUFFICIENT_PERMISSIONS,
                LOG_TAG_PERMISSION_CHECK
            );
        }
        
        try {
            PatientDetailsInput patientDetails = (PatientDetailsInput) args.get('patientDetails');
            
            Nebula.Logger.debug('Patient details received: ' + (patientDetails != null))
                .addTag(LOG_TAG_AU_RETRIEVE_SERVICE);
            
            if (patientDetails == null) {
                return VerificationResult.createError(
                    ERROR_CODE_INVALID_INPUT,
                    MSG_PATIENT_DETAILS_REQUIRED,
                    LOG_TAG_AU_RETRIEVE_SERVICE
                );
            }
            
            switch on action {
                when 'retrieveIHIDetails' {
                    Nebula.Logger.debug('Calling retrieveIHIDetails')
                        .addTag(LOG_TAG_AU_RETRIEVE_SERVICE);
                    VerificationResult result = retrieveIHIDetails(patientDetails);
                    Nebula.Logger.debug('retrieveIHIDetails completed - Success: ' + result.isSuccess)
                        .addTag(LOG_TAG_AU_RETRIEVE_SERVICE);
                    return result;
                }
                when else {
                    return VerificationResult.createError(
                        ERROR_CODE_METHOD_NOT_FOUND,
                        MSG_METHOD_NOT_FOUND + action,
                        LOG_TAG_AU_RETRIEVE_SERVICE
                    );
                }
            }
        } catch (Exception e) {
            return VerificationResult.createError(ERROR_CODE_EXCEPTION, e, LOG_TAG_AU_RETRIEVE_SERVICE_ERROR);
        } finally {
            Nebula.Logger.saveLog();
        }
    }

    /**
     * @description Verify Medicare details via OPVService
     * @param patientDetails Patient demographic and Medicare information
     * @return VerificationResult from OPVService
     */
    @TestVisible
    private VerificationResult retrieveIHIDetails(PatientDetailsInput patientDetails) {
        try {
            // initializing response wrapper
            VerificationResult finalResponse = new VerificationResult();
            Map<String,Object> mapRequestHeader = new Map<String,Object>();
            Map<String,Object> mapRequestBody = new Map<String,Object>();

            Nebula.Logger.info('Starting IHI Retrieve - IHINumber: ' + patientDetails.ihiNumber)
                .addTag(LOG_TAG_IHI_RETRIEVE);
            
            // Populate request body with patient details
            mapRequestBody.put('ihiNumber', patientDetails.ihiNumber);
            mapRequestBody.put('medicareCardNumber', patientDetails.medicareNumber);
            mapRequestBody.put('medicareIRN', patientDetails.irn);
            mapRequestBody.put('dvaFileNumber', patientDetails.dvaNumber);
            mapRequestBody.put('familyName', patientDetails.lastName);
            mapRequestBody.put('firstName', patientDetails.firstName);
            mapRequestBody.put('dateOfBirth', String.valueOf(patientDetails.birthDate));
            mapRequestBody.put('sex', patientDetails.sex);
            mapRequestBody.put('singleNameOnly', patientDetails.singleNameOnly);

            // Get service settings for header population
            ServicesSettings__mdt setting = getServiceSettings();
            
            // Populate request header
            mapRequestHeader.put('Content-Type', 'application/json');
            mapRequestHeader.put('hpio', Label.HPIONumber);
            mapRequestHeader.put('product-name', setting.ProductName__c);
            mapRequestHeader.put('product-version', setting.ProductVersion__c);
            mapRequestHeader.put('user-id', UserInfo.getUserId());
            mapRequestHeader.put('vendor-id', setting.VendorId__c);
            mapRequestHeader.put('x-tenant-id', Label.TenantIdForIHI);
            
            // Call OPVService to verify patient
            Nebula.Logger.debug('Calling OPVService.verifyPatient')
                .addTag(LOG_TAG_IHI_RETRIEVE);

            //{"firstName":"David","lastName":"RYDER","birthDate":"1972-02-15","sex":"Male","singleNameOnly":"N","tenantId":"","medicareNumber":"2950356311","irn":"1"}
             
            HIService.ServiceResponse result  = HIFacade.findIHI(mapRequestHeader, mapRequestBody);

            if(result.isSuccess) {
                
                Map<String, Object> dynamicFields = objectToFieldMap(result.hiSuccessResponse);
                finalResponse.isSuccess = true;
                finalResponse.responseData = dynamicFields;
                
                Nebula.Logger.info('HIFacade findIHI call completed - Success: ' + result.isSuccess + ', StatusCode: ' + result.header.httpStatus)
                .addTag(LOG_TAG_IHI_RETRIEVE);

            } else {

                // Populate error data from failureResponse
                finalResponse.isSuccess = false;
                finalResponse.errorData = new VerificationResult.ErrorDetails();
                
                // Set fields with null checks - use header.httpStatus as fallback for statusCode
                finalResponse.errorData.timestamp = result.failureResponse != null ? result.failureResponse.timestamp : null;
                finalResponse.errorData.statusCode = result.failureResponse != null && result.failureResponse.statusCode != null 
                    ? result.failureResponse.statusCode 
                    : (result.header != null ? result.header.httpStatus : null);
                finalResponse.errorData.errorReason = result.failureResponse != null ? result.failureResponse.errorReason : 'IHI retrieval failed';
                
                // Map failureResponse details to errorData details
                if (result.failureResponse != null && result.failureResponse.details != null && !result.failureResponse.details.isEmpty()) {
                    finalResponse.errorData.details = new List<VerificationResult.ErrorDetail>();
                    for (HIService.ServiceFailureResponseDetail detail : result.failureResponse.details) {
                        VerificationResult.ErrorDetail errorDetail = new VerificationResult.ErrorDetail(
                            detail.code != null ? detail.code : '',
                            detail.message != null ? detail.message : ''
                        );
                        finalResponse.errorData.details.add(errorDetail);
                    }
                }

                Nebula.Logger.info('HIFacade findIHI call completed - Success: ' + result.isSuccess + ', StatusCode: ' + (result.header != null ? result.header.httpStatus : null))
                .addTag(LOG_TAG_IHI_RETRIEVE);
            }
            
            return finalResponse;
            
        } catch (Exception e) {
            return VerificationResult.createError(ERROR_CODE_IHI_RETRIEVE_ERROR, e, LOG_TAG_IHI_RETRIEVE_ERROR);
        }
    }

    /**
     * @description Retrieves active service settings from Custom Metadata.
     *              In test context, uses testSettings if provided to avoid SOQL dependency.
     * @return ServicesSettings__mdt The active service settings
     * @throws HIService.HIServiceException if settings not found or inactive
     */
    private static ServicesSettings__mdt getServiceSettings() {
        // In test context, use injected test settings if available
        if (Test.isRunningTest() && testSettings != null) {
            return testSettings;
        }
        
        List<ServicesSettings__mdt> settings = [
            SELECT ServiceName__c, VendorId__c, ProductName__c, ProductVersion__c, CSPNumber__c
            FROM ServicesSettings__mdt
            WHERE IsActive__c = true AND DeveloperName = :SERVICE_SETTINGS_TELSTRA_HEALTH_HI_SERVICE
            WITH SYSTEM_MODE LIMIT 1];
        
        if (settings.isEmpty()) {
            throw new HIService.HIServiceException('Active ' + SERVICE_SETTINGS_TELSTRA_HEALTH_HI_SERVICE + ' service settings not found');
        }
        return settings[0];
    }

    private Map<String, Object> objectToFieldMap(Object obj) {
        if (obj == null) {
            return new Map<String, Object>();
        }
        
        String jsonString = JSON.serialize(obj);
        return (Map<String, Object>) JSON.deserializeUntyped(jsonString);
    }
}