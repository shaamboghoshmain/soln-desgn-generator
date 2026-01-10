/**
 * @description Wrapper class for returning identifier verification results from OPVService
 * This class is serializable and can be returned to LWC components
 */
@SuppressWarnings('PMD.AvoidBooleanMethodParameters')
public class VerificationResult {
    
    // Response and Error Data
    @AuraEnabled public Boolean isSuccess { get; set; } // Set to true for successful API calls, false for errors
    @AuraEnabled public Map<String, Object> responseData { get; set; } // Contains API response data for successful calls
    @AuraEnabled public ErrorDetails errorData { get; set; } // Contains error details when isSuccess = false

    @AuraEnabled public Boolean isDuplicate { get; set; } // Set to true if duplicate found, false for no duplicate found.
    @AuraEnabled public Map<String, Object> duplicateData { get; set; } // Contains duplicate data if duplicate found
    // ========================================
    // INNER CLASSES
    // ========================================
    
    /**
     * @description Error details wrapper for structured error information
     */
    public class ErrorDetails {
        @AuraEnabled public String timestamp { get; set; } // e.g., '2025-11-10T08:36:31Z'
        @AuraEnabled public Integer statusCode { get; set; }
        @AuraEnabled public String errorReason { get; set; }
        @AuraEnabled public List<ErrorDetail> details { get; set; }
        
        /**
         * @description Default constructor for ErrorDetails
         * Initializes details list
         */
        public ErrorDetails() {
            this.details = new List<ErrorDetail>();
        }
    }
    
    /**
     * @description Error detail wrapper for individual error information
     */
    public class ErrorDetail {
        @AuraEnabled public String code { get; set; } // e.g., '9002'
        @AuraEnabled public String message { get; set; } // e.g., 'Invalid patient details'
        
        /**
         * @description Default constructor for ErrorDetail
         * Initializes fields to empty strings
         */
        public ErrorDetail() {
            this.code = '';
            this.message = '';
        }
        
        /**
         * @description Parameterized constructor for ErrorDetail
         * @param code Error code
         * @param message Error message
         */
        public ErrorDetail(String code, String message) {
            this.code = code;
            this.message = message;
        }
    }
    
    /**
     * @description Create an error result from an Exception
     * @param errorCode The error code to use (e.g., 'SYSTEM_ERROR')
     * @param ex The exception that occurred
     * @param logTag The tag to use for logging
     * @return VerificationResult with error details
     * 
     * @example
     * createError('SYSTEM_ERROR', exception, 'OPV Error');
     */
    public static VerificationResult createError(String errorCode, Exception ex, String logTag) {
        String message = ex.getMessage();
        
        // Log exception
        if (String.isNotBlank(logTag)) {
            Nebula.Logger.error('Verification error: ' + message, ex)
                .addTag(logTag);
        }
        
        return buildErrorResult(errorCode, message, 'Error: ' + message, null, null);
    }
    
    /**
     * @description Create an error result from a String message
     * @param errorCode The error code to use (e.g., 'INVALID_INPUT')
     * @param message The error message
     * @param logTag The tag to use for logging
     * @return VerificationResult with error details
     * 
     * @example
     * createError('INVALID_INPUT', 'Patient details are required', 'AU Verify Service');
     */
    public static VerificationResult createError(String errorCode, String message, String logTag) {
        // Log validation error as warning
        if (String.isNotBlank(logTag)) {
            Nebula.Logger.warn(message)
                .addTag(logTag);
        }
        
        return buildErrorResult(errorCode, message, message, null, null);
    }
    
    /**
     * @description Private helper to build error result with common logic
     * @param errorCode The error code
     * @param message The error message
     * @param statusText The status text to display (used for errorReason)
     * @param timestamp The error timestamp
     * @param statusCode The HTTP status code
     * @return VerificationResult with error details
     */
    private static VerificationResult buildErrorResult(
        String errorCode, 
        String message, 
        String statusText,
        String timestamp,
        Integer statusCode
    ) {
        VerificationResult result = new VerificationResult();
        result.isSuccess = false;
        
        // Populate errorData with structured error information
        result.errorData = new ErrorDetails();
        result.errorData.timestamp = timestamp;
        result.errorData.statusCode = statusCode;
        result.errorData.errorReason = statusText;
        result.errorData.details.add(new ErrorDetail(errorCode, message));
        
        return result;
    }
    
    /**
     * @description Create error result with specific timestamp and status code
     * Used when error information comes from API response
     * @param errorCode The error code
     * @param message The error message
     * @param statusText The status text to display (used for errorReason)
     * @param timestamp The error timestamp from API
     * @param statusCode The HTTP status code from API
     * @return VerificationResult with error details
     */
    public static VerificationResult createErrorWithDetails(
        String errorCode, 
        String message, 
        String statusText,
        String timestamp,
        Integer statusCode
    ) {
        return buildErrorResult(errorCode, message, statusText, timestamp, statusCode);
    }
}