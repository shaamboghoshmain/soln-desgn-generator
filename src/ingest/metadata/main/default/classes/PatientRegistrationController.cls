/**
 * @description Controller for Patient Registration LWC
 * Handles patient registration with proper security and validation
 * @author Telstra Health
 * @date 2024
 */
public with sharing class PatientRegistrationController {

    // Constants for better maintainability and PMD compliance
    private static final String PERMISSION_REGISTER_PATIENT = 'RegisterPatientPermission';
    private static final String PERMISSION_MANAGE_PSEUDONYM = 'ManagePseudonymPermission';
    private static final String SUCCESS_MESSAGE = 'Patient registered successfully';

    /**
     * @description Checks if current user has required permissions (public method for LWC)
     * @return Map with permission names as keys and boolean access as values
     */
    @AuraEnabled(cacheable=true)
    public static Map<String, Boolean> checkUserAccess() {
        Map<String, Boolean> permissionCheck = AccessCheckerService.customPermissionCheck(
            new Set<String>{PERMISSION_REGISTER_PATIENT, PERMISSION_MANAGE_PSEUDONYM}
        );
        
        Map<String, Boolean> result = new Map<String, Boolean>();
        result.put('hasRegisterAccess', permissionCheck.get(PERMISSION_REGISTER_PATIENT));
        result.put('hasPseudonymAccess', permissionCheck.get(PERMISSION_MANAGE_PSEUDONYM));
        
        return result;
    }

    /**
     * @description Comprehensive patient registration using wrapper classes and robust service
     * @param registrationDataJson JSON string containing complete registration data
     * @return Map containing success status and created record information
     */
    @AuraEnabled(cacheable=false)
    public static Map<String, Object> savePatientRegistration(String registrationDataJson) {
        // Use the robust service for comprehensive save
        Map<String, Object> response = new Map<String, Object>();
        PatientRegistrationWrapper.SaveResult saveResult =
            PatientRegistrationService.savePatientRegistration(registrationDataJson);

        // Convert to map format for LWC compatibility
        response.put('success', saveResult.success);

        if (saveResult.success) {
            response.put('patientId', saveResult.recordId);
            response.put('createdRecordIds', saveResult.createdRecordIds);
            response.put('recordTypeMap', saveResult.recordTypeMap);
            response.put('message', SUCCESS_MESSAGE);
        } else {
            response.put('error', saveResult.error);
        }

        // Always save logs (previously in finally block)
        Nebula.Logger.saveLog();

        return response;
    }

}