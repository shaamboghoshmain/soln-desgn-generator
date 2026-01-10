/**
 * @description Data Transfer Object for User Status Request
 * Extends BaseDTO to leverage key-value storage for request attributes
 */
public class UserStatusRequestDTO extends BaseDTO {
    // Constants for map keys
    private static final String KEY_REFERENCE_ID = 'referenceId';
    private static final String KEY_EMAIL = 'email';

    /**
     * @description Gets the reference ID
     * @return String The reference ID
     */
    public String getReferenceId() {
        return (String) getValue(KEY_REFERENCE_ID);
    }

    /**
     * @description Sets the reference ID
     * @param referenceId The reference ID to set
     */
    public void setReferenceId(String referenceId) {
        addValue(KEY_REFERENCE_ID, referenceId);
    }

    /**
     * @description Gets the email
     * @return String The email address
     */
    public String getEmail() {
        return (String) getValue(KEY_EMAIL);
    }

    /**
     * @description Sets the email
     * @param email The email address to set
     */
    public void setEmail(String email) {
        addValue(KEY_EMAIL, email);
    }

    /**
     * @description Validates that all mandatory fields are present
     */
    public override void validateMandatoryFields() {
        List<String> missingFields = new List<String>();

        if (String.isBlank(getReferenceId())) {
            missingFields.add('referenceId');
        }
        if (String.isBlank(getEmail())) {
            missingFields.add('email');
        }
        if (!missingFields.isEmpty()) {
            throw new IllegalArgumentException('Mandatory fields missing: ' + String.join(missingFields, ', '));
        }
    }
}