/**
 * @description Comprehensive wrapper classes for Patient Registration data structures
 * Provides type-safe, robust handling of complex patient registration data
 * @author Telstra Health
 * @date 2024
 */
@SuppressWarnings('PMD.AvoidBooleanMethodParameters') // Boolean properties required for LWC data binding, UI flags, and operation status
public with sharing class PatientRegistrationWrapper {

    /**
     * @description Main wrapper class containing all patient registration data
     */
    public class RegistrationData {
        @AuraEnabled public PatientData patientData { get; set; }
        @AuraEnabled public ContactDetails contactDetails { get; set; }
        @AuraEnabled public CulturalBackground culturalBackground { get; set; }
        @AuraEnabled public List<AddressData> addresses { get; set; }
        @AuraEnabled public List<RelatedContactData> relatedContacts { get; set; }
        @AuraEnabled public FormSettings formSettings { get; set; }

        public RegistrationData() {
            this.patientData = new PatientData();
            this.contactDetails = new ContactDetails();
            this.culturalBackground = new CulturalBackground();
            this.addresses = new List<AddressData>();
            this.relatedContacts = new List<RelatedContactData>();
            this.formSettings = new FormSettings();
        }

        /**
         * @description Validates all data within the registration
         * @return ValidationResult containing validation status and messages
         */
        public ValidationResult validate() {
            ValidationResult result = new ValidationResult();

            // Initialize objects if they're null (can happen during JSON deserialization)
            if (this.patientData == null) {
                this.patientData = new PatientData();
            }
            if (this.contactDetails == null) {
                this.contactDetails = new ContactDetails();
            }
            if (this.culturalBackground == null) {
                this.culturalBackground = new CulturalBackground();
            }
            if (this.addresses == null) {
                this.addresses = new List<AddressData>();
            }
            if (this.relatedContacts == null) {
                this.relatedContacts = new List<RelatedContactData>();
            }
            if (this.formSettings == null) {
                this.formSettings = new FormSettings();
            }

            // Validate patient data
            ValidationResult patientValidation = this.patientData.validate();
            result.addResult(patientValidation);

            // Validate addresses
            for (AddressData address : this.addresses) {
                if (address != null) {
                    ValidationResult addressValidation = address.validate();
                    result.addResult(addressValidation);
                }
            }

            // Validate related contacts
            for (RelatedContactData contact : this.relatedContacts) {
                if (contact != null) {
                    ValidationResult contactValidation = contact.validate();
                    result.addResult(contactValidation);
                }
            }
            return result;
        }

        /**
         * @description Checks if the registration data has meaningful content
         * @return Boolean indicating if data is present
         */
        public Boolean hasData() {
            return (this.patientData != null && this.patientData.hasData()) ||
                   (this.contactDetails != null && this.contactDetails.hasData()) ||
                   (this.culturalBackground != null && this.culturalBackground.hasData()) ||
                   (this.addresses != null && !this.addresses.isEmpty()) ||
                   (this.relatedContacts != null && !this.relatedContacts.isEmpty());
        }
    }

    /**
     * @description Patient personal information wrapper
     */
    public class PatientData {
        @AuraEnabled public String salutation { get; set; }
        @AuraEnabled public Boolean singleNameOnly { get; set; }
        @AuraEnabled public String firstName { get; set; }
        @AuraEnabled public String middleName { get; set; }
        @AuraEnabled public String lastName { get; set; }
        @AuraEnabled public String preferredName { get; set; }
        @AuraEnabled public Boolean pseudonymousName { get; set; }
        @AuraEnabled public String pseudonymousFirstName { get; set; }
        @AuraEnabled public String pseudonymousLastName { get; set; }
        @AuraEnabled public Date dateOfBirth { get; set; }
        @AuraEnabled public Boolean estimated { get; set; }
        @AuraEnabled public String sex { get; set; }

        public PatientData() {
            this.singleNameOnly = false;
            this.pseudonymousName = false;
        }

        public ValidationResult validate() {
            ValidationResult result = new ValidationResult();

            // Validate required fields
            if (String.isBlank(this.lastName) && this.singleNameOnly != true) {
                result.addError('Last Name is required when not using single name only');
            }

            if (this.singleNameOnly == true && String.isBlank(this.lastName)) {
                result.addError('Name is required for single name only patients');
            }

            if (this.dateOfBirth == null) {
                result.addError('Date of Birth is required');
            } else {
                // Validate date constraints
                if (this.dateOfBirth > Date.today()) {
                    result.addError('Date of Birth cannot be in the future');
                }
                if (this.dateOfBirth < Date.today().addYears(-130)) {
                    result.addError('Date of Birth cannot be more than 130 years ago');
                }
            }

            if (String.isBlank(this.sex)) {
                result.addError('Sex is required');
            }

            // Validate name patterns
            if (this.singleNameOnly != true) {
                if (String.isNotBlank(this.firstName) && !isValidName(this.firstName)) {
                    result.addError('First Name contains invalid characters');
                }
            }

            if (String.isNotBlank(this.lastName) && !isValidName(this.lastName)) {
                result.addError('Last Name contains invalid characters');
            }

            if (String.isNotBlank(this.middleName) && !isValidName(this.middleName)) {
                result.addError('Middle Name contains invalid characters');
            }

            return result;
        }

        public Boolean hasData() {
            return String.isNotBlank(this.firstName) ||
                   String.isNotBlank(this.lastName) ||
                   String.isNotBlank(this.middleName) ||
                   this.dateOfBirth != null ||
                   String.isNotBlank(this.sex);
        }

        private Boolean isValidName(String name) {
            String nameRegex = '^(?=.*[a-zA-Z0-9])[a-zA-Z0-9\\s\'\\-]+$';
            Pattern namePattern = Pattern.compile(nameRegex);
            return namePattern.matcher(name).matches();
        }
    }

    /**
     * @description Contact details wrapper
     */
    public class ContactDetails {
        @AuraEnabled public String email { get; set; }
        @AuraEnabled public String mobilePhone { get; set; }
        @AuraEnabled public String homePhone { get; set; }
        @AuraEnabled public String workPhone { get; set; }

        public ContactDetails() {
            this.email = '';
            this.mobilePhone = '';
            this.homePhone = '';
            this.workPhone = '';
        }

        public ValidationResult validate() {
            ValidationResult result = new ValidationResult();

            // Validate email format if provided
            if (String.isNotBlank(this.email) && !isValidEmail(this.email)) {
                result.addError('Please enter a valid email address');
            }

            return result;
        }

        public Boolean hasData() {
            return String.isNotBlank(this.email) ||
                   String.isNotBlank(this.homePhone) ||
                   String.isNotBlank(this.mobilePhone) ||
                   String.isNotBlank(this.workPhone);
        }

        private Boolean isValidEmail(String email) {
            String emailRegex = '^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\\.[a-zA-Z]{2,}$';
            Pattern emailPattern = Pattern.compile(emailRegex);
            return emailPattern.matcher(email).matches();
        }
    }

    /**
     * @description Cultural background information wrapper
     */
    public class CulturalBackground {
        @AuraEnabled public String genderIdentity { get; set; }
        @AuraEnabled public String pronoun { get; set; }
        @AuraEnabled public String preferredLanguage { get; set; }
        @AuraEnabled public String indigenousStatus { get; set; }
        @AuraEnabled public Boolean interpreterRequired { get; set; }
        @AuraEnabled public String countryOfBirth { get; set; }
        @AuraEnabled public Date yearOfArrival { get; set; }

        public CulturalBackground() {
            this.interpreterRequired = false;
        }

        public ValidationResult validate() {
            ValidationResult result = new ValidationResult();

            // Validate arrival date constraints
            if (this.yearOfArrival != null && this.yearOfArrival > Date.today()) {
                result.addError('Year of Arrival cannot be in the future');
            }

            return result;
        }

        public Boolean hasData() {
            return String.isNotBlank(this.genderIdentity) ||
                   String.isNotBlank(this.pronoun) ||
                   String.isNotBlank(this.preferredLanguage) ||
                   String.isNotBlank(this.indigenousStatus) ||
                   String.isNotBlank(this.countryOfBirth) ||
                   this.yearOfArrival != null;
        }
    }

    /**
     * @description Address information wrapper
     */
    public class AddressData {
        @AuraEnabled public String parentId { get; set; }
        @AuraEnabled public String addressType { get; set; }
        @AuraEnabled public String street { get; set; }
        @AuraEnabled public String city { get; set; }
        @AuraEnabled public String state { get; set; }
        @AuraEnabled public String postalCode { get; set; }
        @AuraEnabled public String country { get; set; }

        public ValidationResult validate() {
            ValidationResult result = new ValidationResult();

            // Only validate if this address has any data
            if (this.hasData()) {
                if (String.isBlank(this.street)) {
                    result.addError('Street address is required');
                }
                if (String.isBlank(this.city)) {
                    result.addError('City is required');
                }
                if (String.isBlank(this.state)) {
                    result.addError('State is required');
                }
                if (String.isBlank(this.postalCode)) {
                    result.addError('Postal Code is required');
                }
                if (String.isBlank(this.country)) {
                    result.addError('Country is required');
                }
                if (String.isBlank(this.addressType)) {
                    result.addError('Address type is required');
                }
            }

            return result;
        }

        public Boolean hasData() {
            return String.isNotBlank(this.street) ||
                   String.isNotBlank(this.city) ||
                   String.isNotBlank(this.state) ||
                   String.isNotBlank(this.postalCode) ||
                   String.isNotBlank(this.country);
        }
    }

    /**
     * @description Related contact information wrapper
     */
    public class RelatedContactData {
        @AuraEnabled public String firstName { get; set; }
        @AuraEnabled public String lastName { get; set; }
        @AuraEnabled public String relationship { get; set; }
        @AuraEnabled public String phone { get; set; }
        @AuraEnabled public String alternatePhone { get; set; }
        @AuraEnabled public String email { get; set; }
        @AuraEnabled public Boolean isEmergencyContact { get; set; }
        @AuraEnabled public Boolean isActive { get; set; }
        @AuraEnabled public AddressData addressData { get; set; }
        @AuraEnabled public String parentId { get; set; }
        @AuraEnabled public String contactType { get; set; }

        public RelatedContactData() {
            this.isEmergencyContact = false;
            this.isActive = true;
            this.addressData = new AddressData();
        }

        public ValidationResult validate() {
            ValidationResult result = new ValidationResult();

            // Only validate if this contact has any data
            if (this.hasData()) {
                // First name is optional for related contacts
                if (String.isBlank(this.lastName)) {
                    result.addError('Related contact last name is required');
                }
                if (String.isBlank(this.relationship)) {
                    result.addError('Relationship is required');
                }
                if (String.isBlank(this.contactType)) {
                    result.addError('Contact type is required');
                }

                // Validate email if provided
                if (String.isNotBlank(this.email) && !isValidEmail(this.email)) {
                    result.addError('Related contact email format is invalid');
                }

                // Validate embedded address
                if (this.addressData != null) {
                    ValidationResult addressResult = this.addressData.validate();
                    result.addResult(addressResult);
                }
            }

            return result;
        }

        public Boolean hasData() {
            return String.isNotBlank(this.firstName) ||
                   String.isNotBlank(this.lastName) ||
                   String.isNotBlank(this.relationship) ||
                   String.isNotBlank(this.phone) ||
                   String.isNotBlank(this.email) ||
                   (this.addressData != null && this.addressData.hasData());
        }

        private Boolean isValidEmail(String email) {
            String emailRegex = '^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\\.[a-zA-Z]{2,}$';
            Pattern emailPattern = Pattern.compile(emailRegex);
            return emailPattern.matcher(email).matches();
        }
    }

    /**
     * @description Form settings wrapper
     */
    public class FormSettings {
        @AuraEnabled public Boolean useSameAddress { get; set; }
        @AuraEnabled public Boolean useSameContact { get; set; }

        public FormSettings() {
            this.useSameAddress = true;
            this.useSameContact = false;
        }
    }

    /**
     * @description Validation result container
     */
    public class ValidationResult {
        @AuraEnabled public Boolean isValid { get; set; }
        @AuraEnabled public List<String> errors { get; set; }
        @AuraEnabled public List<String> warnings { get; set; }

        public ValidationResult() {
            this.isValid = true;
            this.errors = new List<String>();
            this.warnings = new List<String>();
        }

        public void addError(String error) {
            this.errors.add(error);
            this.isValid = false;
        }

        public void addWarning(String warning) {
            this.warnings.add(warning);
        }

        public void addResult(ValidationResult other) {
            if (other != null) {
                this.errors.addAll(other.errors);
                this.warnings.addAll(other.warnings);
                if (!other.isValid) {
                    this.isValid = false;
                }
            }
        }

        public String getErrorMessage() {
            return String.join(this.errors, '; ');
        }

        public String getWarningMessage() {
            return String.join(this.warnings, '; ');
        }
    }

    /**
     * @description Save result container
     */
    public class SaveResult {
        @AuraEnabled public Boolean success { get; set; }
        @AuraEnabled public String recordId { get; set; }
        @AuraEnabled public String error { get; set; }
        @AuraEnabled public List<String> createdRecordIds { get; set; }
        @AuraEnabled public Map<String, String> recordTypeMap { get; set; }

        public SaveResult() {
            this.success = false;
            this.createdRecordIds = new List<String>();
            this.recordTypeMap = new Map<String, String>();
        }

        public SaveResult(Boolean success, String recordId) {
            this();
            this.success = success;
            this.recordId = recordId;
        }

        public SaveResult(String error) {
            this();
            this.error = error;
        }
    }
}