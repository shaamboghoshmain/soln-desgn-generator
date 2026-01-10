/**
 * @description Data Transfer Object for User Status Response
 * Extends BaseDTO to leverage key-value storage for response attributes
 */
public class UserStatusResponseDTO extends BaseDTO {
    // Constants for map keys
    private static final String KEY_MESSAGE = 'message';
    private static final String KEY_ERROR_CODE = 'errorCode';
    private static final String KEY_STATUS_CODE = 'StatusCode';

    /**
     * @description Gets the message
     * @return String The message
     */
    public String getMessage() {
        return (String) getValue(KEY_MESSAGE);
    }

    /**
     * @description Sets the message
     * @param message The message to set
     */
    public void setMessage(String message) {
        addValue(KEY_MESSAGE, message);
    }

    /**
     * @description Gets the error code
     * @return String The error code
     */
    public String getErrorCode() {
        return (String) getValue(KEY_ERROR_CODE);
    }

    /**
     * @description Sets the error code
     * @param errorCode The error code to set
     */
    public void setErrorCode(String errorCode) {
        addValue(KEY_ERROR_CODE, errorCode);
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
     * @description Validates that response contains required fields
     * @throws IllegalArgumentException if mandatory fields are missing
     */
    public override void validateMandatoryFields() {
        Boolean hasMessage = String.isNotBlank(getMessage());
        Boolean hasErrorCode = String.isNotBlank(getErrorCode());

        if (!hasMessage && !hasErrorCode) {
            throw new IllegalArgumentException('Response must contain either message or errorCode');
        }
    }
}