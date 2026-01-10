/**
 * @description Data Transfer Object for Detach Response
 * Extends BaseDTO to leverage key-value storage for response attributes
 */
public class DetachResponseDTO extends BaseDTO {
    // Constant for map key
    private static final String KEY_MESSAGE = 'message';
    private static final String KEY_ERROR = 'errorCode';
    private static final String KEY_ERROR_MESSAGE = 'errorMessage';
    private static final String KEY_STATUS_CODE = 'StatusCode';

    /**
     * @description Gets the message
     * @return String The response message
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
    public String getErrorMessage() {
        return (String) getValue(KEY_ERROR_MESSAGE);
    }

    /**
     * @description Sets the error message
     * @param errorMessage The error message to set
     */
    public void setErrorMessage(String errorMessage) {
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
     * @description Validates that all mandatory fields are present
     * Response must have a message
     * @throws IllegalArgumentException if message is not present
     */
    public override void validateMandatoryFields() {
        if (String.isBlank(getMessage()) && String.isBlank(getError()) && String.isBlank(getMessage())) {
            throw new IllegalArgumentException('Response must contain either message (success) or errorCode+message (error)');
        }
    }
}