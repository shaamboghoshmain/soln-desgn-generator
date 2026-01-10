/**
 * @description Data Transfer Object for Attach Response
 * Extends BaseDTO to leverage key-value storage for response attributes
 */
public class AttachResponseDTO extends BaseDTO {
    // Constant for map key
    private static final String KEY_USERNAME = 'username';
    private static final String KEY_ERROR = 'errorCode';
    private static final String KEY_ERROR_MESSAGE = 'message';
    private static final String KEY_STATUS_CODE = 'StatusCode';

    /**
     * @description Gets the login name
     * @return String The login name
     */
    public String getUsername() {
        return (String) getValue(KEY_USERNAME);
    }

    /**
     * @description Sets the username
     * @param username The username to set
     */
    public void setUsername(String username) {
        addValue(KEY_USERNAME, username);
    }

    /**
     * @description Gets the error
     * @return String The error
     */
    public String getError() {
        return (String) getValue(KEY_ERROR);
    }

    /**
     * @description Sets the error
     * @param error The error to set
     */
    public void setError(String error) {
        addValue(KEY_ERROR, error);
    }

    /**
     * @description Gets the error message
     * @return String The error message
     */
    public String getMessage() {
        return (String) getValue(KEY_ERROR_MESSAGE);
    }

    /**
     * @description Sets the error message
     * @param errorMessage The error message to set
     */
    public void setMessage(String errorMessage) {
        addValue(KEY_ERROR_MESSAGE, errorMessage);
    }

    /**
     * @description Gets the status code
     * @return Integer The status code
     */
    public Integer getStatusCode() {
        return (Integer) getValue(KEY_STATUS_CODE);
    }

    /**
     * @description Sets the status code
     * @param statusCode The status code to set
     */
    public void setStatusCode(Integer statusCode) {
        addValue(KEY_STATUS_CODE, statusCode);
    }

    /**
     * @description Validates that response contains either success or error fields
     * Success response must have username
     * Error response must have errorCode and message
     * @throws IllegalArgumentException if neither success nor error fields are present
     */
    public override void validateMandatoryFields() {
        Boolean hasUsername = String.isNotBlank(getUsername());
        Boolean hasError = String.isNotBlank(getError());
        Boolean hasMessage = String.isNotBlank(getMessage());

        if(!hasUsername && !hasError && !hasMessage) {
            throw new IllegalArgumentException('Response must contain either username (success) or errorCode+message (error)');
        }
        
    }
}