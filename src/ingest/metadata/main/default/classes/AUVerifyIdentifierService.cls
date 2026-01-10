/**
 * @description Australian identifier verification service
 * Handles verification of Medicare, IHI, and other Australian identifiers via OPVService
 */
public with sharing class AUVerifyIdentifierService implements Callable {

    // Error codes
    private static final String ERROR_CODE_INSUFFICIENT_PERMISSIONS = 'INSUFFICIENT_PERMISSIONS';
    private static final String ERROR_CODE_INVALID_INPUT = 'INVALID_INPUT';
    private static final String ERROR_CODE_METHOD_NOT_FOUND = 'METHOD_NOT_FOUND';
    private static final String ERROR_CODE_EXCEPTION = 'EXCEPTION';
    private static final String ERROR_CODE_MISSING_MEDICARE = 'MISSING_MEDICARE';
    private static final String ERROR_CODE_MEDICARE_VERIFICATION_ERROR = 'MEDICARE_VERIFICATION_ERROR';
    
    // Error messages
    private static final String MSG_INSUFFICIENT_PERMISSIONS = 'Insufficient permissions to verify identifiers - User does not have RegisterPatientPermission';
    private static final String MSG_PATIENT_DETAILS_REQUIRED = 'Patient details are required';
    private static final String MSG_METHOD_NOT_FOUND = 'Method not found: ';
    private static final String MSG_MEDICARE_NUMBER_REQUIRED = 'Medicare number is required';
    
    // Log tags
    private static final String LOG_TAG_AU_VERIFY_SERVICE = 'AU Verify Service';
    private static final String LOG_TAG_PERMISSION_CHECK = 'Permission Check';
    private static final String LOG_TAG_MEDICARE_VERIFICATION = 'Medicare Verification';
    private static final String LOG_TAG_AU_VERIFY_SERVICE_ERROR = 'AU Verify Service Error';
    private static final String LOG_TAG_MEDICARE_VERIFICATION_ERROR = 'Medicare Verification Error';

    /**
     * @description Callable interface implementation for dynamic method invocation
     * @param action The method name to invoke
     * @param args Parameters for the method
     * @return VerificationResult from the verification service
     */
    public Object call(String action, Map<String, Object> args) {
        Nebula.Logger.info('AUVerifyIdentifierService.call invoked - Action: ' + action)
            .addTag(LOG_TAG_AU_VERIFY_SERVICE);
        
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
                .addTag(LOG_TAG_AU_VERIFY_SERVICE);
            
            if (patientDetails == null) {
                return VerificationResult.createError(
                    ERROR_CODE_INVALID_INPUT,
                    MSG_PATIENT_DETAILS_REQUIRED,
                    LOG_TAG_AU_VERIFY_SERVICE
                );
            }
            
            switch on action {
                when 'verifyMedicareDetails' {
                    Nebula.Logger.debug('Calling verifyMedicareDetails')
                        .addTag(LOG_TAG_AU_VERIFY_SERVICE);
                    VerificationResult result = verifyMedicareDetails(patientDetails);
                    Nebula.Logger.debug('verifyMedicareDetails completed - Success: ' + result.isSuccess)
                        .addTag(LOG_TAG_AU_VERIFY_SERVICE);
                    return result;
                }
                when else {
                    return VerificationResult.createError(
                        ERROR_CODE_METHOD_NOT_FOUND,
                        MSG_METHOD_NOT_FOUND + action,
                        LOG_TAG_AU_VERIFY_SERVICE
                    );
                }
            }
        } catch (Exception e) {
            return VerificationResult.createError(ERROR_CODE_EXCEPTION, e, LOG_TAG_AU_VERIFY_SERVICE_ERROR);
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
    private VerificationResult verifyMedicareDetails(PatientDetailsInput patientDetails) {
        try {
            Nebula.Logger.info('Starting Medicare verification - MedicareNumber: ' + patientDetails.medicareNumber)
                .addTag(LOG_TAG_MEDICARE_VERIFICATION);
            
            // Validate required fields
            if (String.isBlank(patientDetails.medicareNumber)) {
                return VerificationResult.createError(
                    ERROR_CODE_MISSING_MEDICARE,
                    MSG_MEDICARE_NUMBER_REQUIRED,
                    LOG_TAG_MEDICARE_VERIFICATION
                );
            }
            
            // Call OPVService to verify patient
            Nebula.Logger.debug('Calling OPVService.verifyPatient')
                .addTag(LOG_TAG_MEDICARE_VERIFICATION);
            
            VerificationResult result = OPVService.verifyPatient(patientDetails);
            
            // Log result - access statusCode from appropriate location
            String statusCodeLog = '';
            if (result.isSuccess && result.responseData != null) {
                statusCodeLog = 'Response received';
            } else if (!result.isSuccess && result.errorData != null) {
                statusCodeLog = 'StatusCode: ' + result.errorData.statusCode + ', ErrorReason: ' + result.errorData.errorReason;
            }
            
            Nebula.Logger.info('OPVService call completed - Success: ' + result.isSuccess + ', ' + statusCodeLog)
                .addTag(LOG_TAG_MEDICARE_VERIFICATION);
            
            return result;
            
        } catch (Exception e) {
            return VerificationResult.createError(ERROR_CODE_MEDICARE_VERIFICATION_ERROR, e, LOG_TAG_MEDICARE_VERIFICATION_ERROR);
        }
    }
}