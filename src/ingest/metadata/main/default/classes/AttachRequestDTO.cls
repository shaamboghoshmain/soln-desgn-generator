/**
 * @description Data Transfer Object for Attach Request
 * Extends BaseDTO to leverage key-value storage for request attributes
 */
public class AttachRequestDTO extends BaseDTO {
    // Constants for map keys
    private static final String KEY_REFERENCE_ID = 'referenceId';
    private static final String KEY_GIVEN_NAME = 'givenName';
    private static final String KEY_FAMILY_NAME = 'familyName';
    private static final String KEY_EMAIL = 'email';
    private static final String KEY_PHONE = 'phone';
    private static final String KEY_TENANT_ID = 'tenantId';
    private static final String KEY_ACTIVE = 'active';
    private static final String KEY_PERSONA = 'persona';
    private static final String KEY_CAN_MANAGE_USERS = 'canManageUsers';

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
     * @description Gets the given name
     * @return String The given name
     */
    public String getGivenName() {
        return (String) getValue(KEY_GIVEN_NAME);
    }

    /**
     * @description Sets the given name
     * @param givenName The given name to set
     */
    public void setGivenName(String givenName) {
        addValue(KEY_GIVEN_NAME, givenName);
    }

    /**
     * @description Gets the family name
     * @return String The family name
     */
    public String getFamilyName() {
        return (String) getValue(KEY_FAMILY_NAME);
    }

    /**
     * @description Sets the family name
     * @param familyName The family name to set
     */
    public void setFamilyName(String familyName) {
        addValue(KEY_FAMILY_NAME, familyName);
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
     * @description Gets the phone number
     * @return String The phone number
     */
    public String getPhone() {
        return (String) getValue(KEY_PHONE);
    }

    /**
     * @description Sets the phone number
     * @param phone The phone number to set
     */
    public void setPhone(String phone) {
        addValue(KEY_PHONE, phone);
    }

    /**
     * @description Gets the tenant ID
     * @return String The tenant ID
     */
    public String getTenantId() {
        return (String) getValue(KEY_TENANT_ID);
    }

    /**
     * @description Sets the tenant ID
     * @param tenantId The tenant ID to set
     */
    public void setTenantId(String tenantId) {
        addValue(KEY_TENANT_ID, tenantId);
    }

    /**
     * @description Gets the active status
     * @return Boolean The active status
     */
    public Boolean getActive() {
        return (Boolean) getValue(KEY_ACTIVE);
    }

    /**
     * @description Sets the active status
     * @param active The active status to set
     */
    public void setActive(Object active) {
        addValue(KEY_ACTIVE, active);
    }

    /**
     * @description Gets the persona
     * @return String The persona
     */
    public String getPersona() {
        return (String) getValue(KEY_PERSONA);
    }

    /**
     * @description Sets the persona
     * @param persona The persona to set
     */
    public void setPersona(String persona) {
        addValue(KEY_PERSONA, persona);
    }

    /**
     * @description Gets the canManageUsers flag
     * @return Boolean The canManageUsers flag
     */
    public Boolean getCanManageUsers() {
        return (Boolean) getValue(KEY_CAN_MANAGE_USERS);
    }

    /**
     * @description Sets the canManageUsers flag
     * @param canManageUsers The canManageUsers flag to set
     */
    public void setCanManageUsers(Object canManageUsers) {
        addValue(KEY_CAN_MANAGE_USERS, canManageUsers);
    }

    /**
     * @description Validates that all mandatory fields are present
     */
    public override void validateMandatoryFields() {
        List<String> missingFields = new List<String>();

        if (String.isBlank(getReferenceId())) {
            missingFields.add('referenceId');
        }
        if (String.isBlank(getTenantId())) {
            missingFields.add('tenantId');
        }
        if (String.isBlank(getFamilyName())) {
            missingFields.add('familyName');
        }
        if (String.isBlank(getEmail())) {
            missingFields.add('email');
        }
        if (String.isBlank(getPersona())) {
            missingFields.add('persona');
        }
        if (!missingFields.isEmpty()) {
            throw new IllegalArgumentException('Mandatory fields missing: ' + String.join(missingFields, ', '));
        }
    }
}