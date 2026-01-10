/**
 * Type           : Test Class
 * Purpose        : Comprehensive unit tests for PatientRegistrationWrapper (DTO/Wrapper classes)
 *                  Tests data validation, serialization, wrapper functionality, and business rules
 * Special Notes  : Tests pure wrapper/DTO validation logic with System.runAs() for security context
 * ---------------------------------------------------------------------------------------------------------------------
 * History:
 * [2024]      [Telstra Health]    [Initial version with comprehensive wrapper testing]
 * [2025]      [Telstra Health]    [Refactored to follow enterprise best practices with improved assertions]
 */
@IsTest
private class PatientRegistrationWrapperTest {

    // ========================================
    // TEST USER SETUP
    // ========================================
    // Using custom CustomerBusinessPersona profile from TstBase for consistency with enterprise patterns
    private static final User TEST_USER = TstUtil.createRunAsUser(
        TstBase.CUSTOMER_BUSINESS_PERSONA_PROFILE,
        new List<String>{'Base'}
    );

    // ========================================
    // TEST DATA CONSTANTS
    // ========================================
    private static final String VALID_EMAIL = 'patient@healthcare.com';
    private static final String INVALID_EMAIL = 'invalid-email-format';
    private static final String VALID_PHONE = '0412345678';
    private static final Date VALID_BIRTHDATE = Date.newInstance(1990, 5, 15);
    private static final Date INVALID_FUTURE_BIRTHDATE = Date.today().addDays(1);
    private static final Date INVALID_OLD_BIRTHDATE = Date.today().addYears(-131);

    // ===========================================
    // POSITIVE TEST SCENARIOS - Data Validation
    // ===========================================

    /**
     * @description Test 1: POSITIVE - PatientData with all valid fields passes validation
     * Business Scenario: Complete patient data with all required and optional fields
     * Expected Result: Validation succeeds with no errors
     */
    @IsTest
    static void testPatientDataCompleteValidDataSuccess() {
        System.runAs(TEST_USER) {
            Test.startTest();

            // Arrange: Create complete valid patient data
            PatientRegistrationWrapper.PatientData patientData = new PatientRegistrationWrapper.PatientData();
            patientData.salutation = 'Mr.';
            patientData.firstName = 'John';
            patientData.middleName = 'Michael';
            patientData.lastName = 'Doe';
            patientData.dateOfBirth = VALID_BIRTHDATE;
            patientData.sex = 'Male';
            patientData.singleNameOnly = false;

            // Act: Validate patient data
            PatientRegistrationWrapper.ValidationResult result = patientData.validate();

            Test.stopTest();

            // Assert: Validation should pass
            Assert.isTrue(result.isValid, 'Complete valid patient data should pass validation');
            Assert.areEqual(0, result.errors.size(), 'Should have no validation errors');
            Assert.isTrue(patientData.hasData(), 'Should indicate data is present');
        }
    }

    /**
     * @description Test 2: POSITIVE - ContactDetails with valid email and phones passes validation
     * Business Scenario: Contact information with all valid formats
     * Expected Result: Validation succeeds with no errors
     */
    @IsTest
    static void testContactDetailsValidContactInfoSuccess() {
        System.runAs(TEST_USER) {
            Test.startTest();

            // Arrange: Create valid contact details
            PatientRegistrationWrapper.ContactDetails contactDetails = new PatientRegistrationWrapper.ContactDetails();
            contactDetails.email = VALID_EMAIL;
            contactDetails.homePhone = '0298765432';
            contactDetails.mobilePhone = VALID_PHONE;
            contactDetails.workPhone = '0287654321';

            // Act: Validate contact details
            PatientRegistrationWrapper.ValidationResult result = contactDetails.validate();

            Test.stopTest();

            // Assert: Validation should pass
            Assert.isTrue(result.isValid, 'Valid contact details should pass validation');
            Assert.areEqual(0, result.errors.size(), 'Should have no validation errors');
            Assert.isTrue(contactDetails.hasData(), 'Should indicate data is present');
        }
    }

    /**
     * @description Test 3: POSITIVE - CulturalBackground with complete information passes validation
     * Business Scenario: Cultural and linguistic information with all fields
     * Expected Result: Validation succeeds with no errors
     */
    @IsTest
    static void testCulturalBackgroundCompleteInfoSuccess() {
        System.runAs(TEST_USER) {
            Test.startTest();

            // Arrange: Create complete cultural background data
            PatientRegistrationWrapper.CulturalBackground culturalData = new PatientRegistrationWrapper.CulturalBackground();
            culturalData.genderIdentity = 'Male';
            culturalData.pronoun = 'He/Him';
            culturalData.preferredLanguage = 'English';
            culturalData.indigenousStatus = 'Aboriginal';
            culturalData.interpreterRequired = false;
            culturalData.countryOfBirth = 'Australia';
            culturalData.yearOfArrival = Date.newInstance(2010, 1, 1);

            // Act: Validate cultural background
            PatientRegistrationWrapper.ValidationResult result = culturalData.validate();

            Test.stopTest();

            // Assert: Validation should pass
            Assert.isTrue(result.isValid, 'Complete cultural background should pass validation');
            Assert.areEqual(0, result.errors.size(), 'Should have no validation errors');
            Assert.isTrue(culturalData.hasData(), 'Should indicate data is present');
        }
    }

    /**
     * @description Test 4: POSITIVE - AddressData with complete address information passes validation
     * Business Scenario: Complete address with all required fields
     * Expected Result: Validation succeeds with no errors
     */
    @IsTest
    static void testAddressDataCompleteAddressSuccess() {
        System.runAs(TEST_USER) {

            Test.startTest();

            // Arrange: Create complete address data
            PatientRegistrationWrapper.AddressData addressData = new PatientRegistrationWrapper.AddressData();
            addressData.addressType = 'Home';
            addressData.street = '123 Main Street';
            addressData.city = 'Sydney';
            addressData.state = 'NSW';
            addressData.postalCode = '2000';
            addressData.country = 'Australia';

            // Act: Validate address
            PatientRegistrationWrapper.ValidationResult result = addressData.validate();

            Test.stopTest();

            // Assert: Validation should pass
            Assert.isTrue(result.isValid, 'Complete address should pass validation');
            Assert.areEqual(0, result.errors.size(), 'Should have no validation errors');
        }
    }

    /**
     * @description Test 5: POSITIVE - RelatedContactData with complete information passes validation
     * Business Scenario: Related contact with complete address and contact information
     * Expected Result: Validation succeeds with no errors
     */
    @IsTest
    static void testRelatedContactDataCompleteContactSuccess() {
        System.runAs(TEST_USER) {

            Test.startTest();

            // Arrange: Create complete related contact data
            PatientRegistrationWrapper.RelatedContactData contactData = new PatientRegistrationWrapper.RelatedContactData();
            contactData.firstName = 'Emergency';
            contactData.lastName = 'Contact';
            contactData.relationship = 'Spouse';
            contactData.phone = VALID_PHONE;
            contactData.email = VALID_EMAIL;
            contactData.isEmergencyContact = true;
            contactData.contactType = 'Emergency';

            // Add complete address data (all required fields)
            contactData.addressData = new PatientRegistrationWrapper.AddressData();
            contactData.addressData.addressType = 'Home';
            contactData.addressData.street = '456 Contact Street';
            contactData.addressData.city = 'Melbourne';
            contactData.addressData.state = 'VIC';
            contactData.addressData.postalCode = '3000';
            contactData.addressData.country = 'Australia';

            // Act: Validate related contact data
            PatientRegistrationWrapper.ValidationResult result = contactData.validate();

            Test.stopTest();

            // Assert: Validation should pass
            Assert.isTrue(result.isValid, 'Complete related contact should pass validation');
            Assert.areEqual(0, result.errors.size(), 'Should have no validation errors');
            Assert.isTrue(contactData.hasData(), 'Should indicate data is present');
        }
    }

    /**
     * @description Test 6: POSITIVE - RegistrationData with all components passes validation
     * Business Scenario: Complete registration including patient, contact, cultural, address, and related contacts
     * Expected Result: Validation succeeds with no errors
     */
    @IsTest
    static void testRegistrationDataCompleteRegistrationSuccess() {
        System.runAs(TEST_USER) {
            Test.startTest();

            // Arrange: Create complete registration data
            PatientRegistrationWrapper.RegistrationData registrationData = createCompleteRegistrationData();

            // Act: Validate complete registration
            PatientRegistrationWrapper.ValidationResult result = registrationData.validate();

            Test.stopTest();

            // Assert: Validation should pass
            Assert.isTrue(result.isValid, 'Complete registration should pass validation. Errors: ' + result.getErrorMessage());
            Assert.isTrue(registrationData.hasData(), 'Should indicate data is present');
        }
    }

    /**
     * @description Test 7: POSITIVE - Single name only patient passes validation
     * Business Scenario: Patient with single name cultural requirement (e.g., Madonna, Cher)
     * Expected Result: Validation succeeds without requiring first name
     */
    @IsTest
    static void testPatientDataSingleNameOnlySuccess() {
        System.runAs(TEST_USER) {
            Test.startTest();

            // Arrange: Create single name only patient data
            PatientRegistrationWrapper.PatientData patientData = new PatientRegistrationWrapper.PatientData();
            patientData.lastName = 'Madonna';
            patientData.dateOfBirth = VALID_BIRTHDATE;
            patientData.sex = 'Female';
            patientData.singleNameOnly = true;

            // Act: Validate single name patient
            PatientRegistrationWrapper.ValidationResult result = patientData.validate();

            Test.stopTest();

            // Assert: Validation should pass
            Assert.isTrue(result.isValid, 'Single name only patient should pass validation');
            Assert.areEqual(0, result.errors.size(), 'Should have no validation errors');
        }
    }

    // ========================================
    // NEGATIVE TEST SCENARIOS - Validation Failures
    // ========================================

    /**
     * @description Test 8: NEGATIVE - PatientData missing required fields fails validation
     * Business Scenario: Incomplete patient data should be rejected
     * Expected Result: Validation fails with appropriate error messages
     */
    @IsTest
    static void testPatientDataMissingRequiredFieldsValidationErrors() {
        System.runAs(TEST_USER) {
            Test.startTest();

            // Test missing last name (when not single name only)
            PatientRegistrationWrapper.PatientData noLastName = new PatientRegistrationWrapper.PatientData();
            noLastName.firstName = 'John';
            noLastName.dateOfBirth = VALID_BIRTHDATE;
            noLastName.sex = 'Male';
            noLastName.singleNameOnly = false;

            PatientRegistrationWrapper.ValidationResult result1 = noLastName.validate();
            Assert.isFalse(result1.isValid, 'Should fail without last name');
            Assert.isTrue(result1.errors.size() > 0, 'Should have validation errors');

            // Test missing birthdate
            PatientRegistrationWrapper.PatientData noBirthdate = new PatientRegistrationWrapper.PatientData();
            noBirthdate.lastName = 'Doe';
            noBirthdate.sex = 'Male';

            PatientRegistrationWrapper.ValidationResult result2 = noBirthdate.validate();
            Assert.isFalse(result2.isValid, 'Should fail without birthdate');
            Assert.isTrue(result2.getErrorMessage().contains('Date of Birth'), 'Should indicate missing birthdate');

            // Test missing sex
            PatientRegistrationWrapper.PatientData noSex = new PatientRegistrationWrapper.PatientData();
            noSex.lastName = 'Doe';
            noSex.dateOfBirth = VALID_BIRTHDATE;

            PatientRegistrationWrapper.ValidationResult result3 = noSex.validate();
            Assert.isFalse(result3.isValid, 'Should fail without sex');
            Assert.isTrue(result3.getErrorMessage().contains('Sex'), 'Should indicate missing sex');

            Test.stopTest();
        }
    }

    /**
     * @description Test 9: NEGATIVE - Invalid date ranges fail validation
     * Business Scenario: Date boundary validation (future dates and age limits)
     * Expected Result: Validation fails for out-of-range dates
     */
    @IsTest
    static void testPatientDataInvalidDateRangesValidationErrors() {
        System.runAs(TEST_USER) {
            Test.startTest();

            // Test future birthdate
            PatientRegistrationWrapper.PatientData futureBirthdate = new PatientRegistrationWrapper.PatientData();
            futureBirthdate.lastName = 'Future';
            futureBirthdate.dateOfBirth = INVALID_FUTURE_BIRTHDATE;
            futureBirthdate.sex = 'Male';

            PatientRegistrationWrapper.ValidationResult result1 = futureBirthdate.validate();
            Assert.isFalse(result1.isValid, 'Should fail with future birthdate');
            Assert.isTrue(result1.getErrorMessage().contains('future'), 'Should indicate future date error');

            // Test too old birthdate
            PatientRegistrationWrapper.PatientData oldBirthdate = new PatientRegistrationWrapper.PatientData();
            oldBirthdate.lastName = 'Ancient';
            oldBirthdate.dateOfBirth = INVALID_OLD_BIRTHDATE;
            oldBirthdate.sex = 'Female';

            PatientRegistrationWrapper.ValidationResult result2 = oldBirthdate.validate();
            Assert.isFalse(result2.isValid, 'Should fail with too old birthdate');
            Assert.isTrue(result2.getErrorMessage().contains('130 years'), 'Should indicate age limit error');

            Test.stopTest();
        }
    }

    /**
     * @description Test 10: NEGATIVE - Invalid email format fails validation
     * Business Scenario: Email format validation with incorrect format
     * Expected Result: Validation fails with email format error
     */
    @IsTest
    static void testContactDetailsInvalidEmailValidationError() {
        System.runAs(TEST_USER) {
            Test.startTest();

            // Arrange: Create contact details with invalid email
            PatientRegistrationWrapper.ContactDetails contactDetails = new PatientRegistrationWrapper.ContactDetails();
            contactDetails.email = INVALID_EMAIL;
            contactDetails.homePhone = VALID_PHONE;

            // Act: Validate contact details
            PatientRegistrationWrapper.ValidationResult result = contactDetails.validate();

            Test.stopTest();

            // Assert: Validation should fail
            Assert.isFalse(result.isValid, 'Should fail with invalid email format');
            Assert.isTrue(result.getErrorMessage().contains('email'), 'Should indicate email format error');
        }
    }

    /**
     * @description Test 11: NEGATIVE - Invalid name characters fail validation
     * Business Scenario: Name format validation with special characters
     * Expected Result: Validation fails for names with invalid characters
     */
    @IsTest
    static void testPatientDataInvalidNameCharactersValidationErrors() {
        System.runAs(TEST_USER) {
            Test.startTest();

            // Test invalid characters in first name
            PatientRegistrationWrapper.PatientData invalidFirstName = new PatientRegistrationWrapper.PatientData();
            invalidFirstName.firstName = 'John@#$';
            invalidFirstName.lastName = 'Doe';
            invalidFirstName.dateOfBirth = VALID_BIRTHDATE;
            invalidFirstName.sex = 'Male';

            PatientRegistrationWrapper.ValidationResult result1 = invalidFirstName.validate();
            Assert.isFalse(result1.isValid, 'Should fail with invalid first name characters');
            Assert.isTrue(result1.getErrorMessage().contains('invalid characters'), 'Should indicate invalid characters');

            // Test invalid characters in last name
            PatientRegistrationWrapper.PatientData invalidLastName = new PatientRegistrationWrapper.PatientData();
            invalidLastName.firstName = 'John';
            invalidLastName.lastName = 'Doe@#$';
            invalidLastName.dateOfBirth = VALID_BIRTHDATE;
            invalidLastName.sex = 'Male';

            PatientRegistrationWrapper.ValidationResult result2 = invalidLastName.validate();
            Assert.isFalse(result2.isValid, 'Should fail with invalid last name characters');
            Assert.isTrue(result2.getErrorMessage().contains('invalid characters'), 'Should indicate invalid characters');

            Test.stopTest();
        }
    }

    /**
     * @description Test 12: NEGATIVE - Future arrival date fails validation
     * Business Scenario: Cultural background date validation with future date
     * Expected Result: Validation fails for future arrival dates
     */
    @IsTest
    static void testCulturalBackgroundFutureArrivalDateValidationError() {
        System.runAs(TEST_USER) {
            Test.startTest();

            // Arrange: Create cultural background with future arrival date
            PatientRegistrationWrapper.CulturalBackground culturalData = new PatientRegistrationWrapper.CulturalBackground();
            culturalData.countryOfBirth = 'UK';
            culturalData.yearOfArrival = Date.today().addDays(1);

            // Act: Validate cultural background
            PatientRegistrationWrapper.ValidationResult result = culturalData.validate();

            Test.stopTest();

            // Assert: Validation should fail
            Assert.isFalse(result.isValid, 'Should fail with future arrival date');
            Assert.isTrue(result.getErrorMessage().contains('future'), 'Should indicate future date error');
        }
    }

    /**
     * @description Test 13: NEGATIVE - Incomplete address fails validation
     * Business Scenario: Partial address data with missing required fields
     * Expected Result: Validation fails due to missing required address fields
     */
    @IsTest
    static void testAddressDataIncompleteAddressValidationErrors() {
        System.runAs(TEST_USER) {
            Test.startTest();

            // Arrange: Create incomplete address (has some data but missing required fields)
            PatientRegistrationWrapper.AddressData incompleteAddress = new PatientRegistrationWrapper.AddressData();
            incompleteAddress.street = '123 Main Street';
            // Missing city, state, postalCode, country, addressType

            // Act: Validate incomplete address
            PatientRegistrationWrapper.ValidationResult result = incompleteAddress.validate();

            Test.stopTest();

            // Assert: Should fail validation due to missing required fields
            Assert.isFalse(result.isValid, 'Incomplete address should fail validation');
            Assert.isTrue(result.errors.size() > 0, 'Should have validation errors');
        }
    }

    /**
     * @description Test 14: NEGATIVE - Incomplete related contact fails validation
     * Business Scenario: Related contact with partial data missing required fields
     * Expected Result: Validation fails due to missing required contact fields
     */
    @IsTest
    static void testRelatedContactDataMissingRequiredFieldsValidationErrors() {
        System.runAs(TEST_USER) {
            Test.startTest();

            // Arrange: Create related contact with some data but missing required fields
            PatientRegistrationWrapper.RelatedContactData incompleteContact = new PatientRegistrationWrapper.RelatedContactData();
            incompleteContact.firstName = 'Emergency';
            // Missing lastName, relationship, contactType

            // Act: Validate incomplete contact
            PatientRegistrationWrapper.ValidationResult result = incompleteContact.validate();

            Test.stopTest();

            // Assert: Validation should FAIL due to missing required fields
            Assert.isFalse(result.isValid, 'Should fail with incomplete contact data');
            Assert.isTrue(result.errors.size() > 0, 'Should have validation errors');
        }
    }

    // ========================================
    // EDGE CASE SCENARIOS
    // ========================================

    /**
     * @description Test 15: EDGE CASE - Default wrapper initialization behavior
     * Business Scenario: Verify all wrapper classes initialize properly with correct defaults
     * Expected Result: All properties initialized with appropriate default values
     */
    @IsTest
    static void testWrapperClassesDefaultInitializationProperDefaults() {
        System.runAs(TEST_USER) {
            Test.startTest();

            // Test RegistrationData default initialization
            PatientRegistrationWrapper.RegistrationData registrationData = new PatientRegistrationWrapper.RegistrationData();
            Assert.isNotNull(registrationData.patientData, 'PatientData should be initialized');
            Assert.isNotNull(registrationData.contactDetails, 'ContactDetails should be initialized');
            Assert.isNotNull(registrationData.culturalBackground, 'CulturalBackground should be initialized');
            Assert.isNotNull(registrationData.addresses, 'Addresses list should be initialized');
            Assert.isNotNull(registrationData.relatedContacts, 'RelatedContacts list should be initialized');
            Assert.isNotNull(registrationData.formSettings, 'FormSettings should be initialized');

            // Test PatientData default initialization
            PatientRegistrationWrapper.PatientData patientData = new PatientRegistrationWrapper.PatientData();
            Assert.isFalse(patientData.singleNameOnly, 'SingleNameOnly should default to false');

            // Test ContactDetails default initialization
            PatientRegistrationWrapper.ContactDetails contactDetails = new PatientRegistrationWrapper.ContactDetails();
            Assert.areEqual('', contactDetails.email, 'Email should default to empty string');

            // Test CulturalBackground default initialization
            PatientRegistrationWrapper.CulturalBackground culturalData = new PatientRegistrationWrapper.CulturalBackground();
            Assert.isFalse(culturalData.interpreterRequired, 'InterpreterRequired should default to false');

            // Test RelatedContactData default initialization
            PatientRegistrationWrapper.RelatedContactData contactData = new PatientRegistrationWrapper.RelatedContactData();
            Assert.isFalse(contactData.isEmergencyContact, 'IsEmergencyContact should default to false');
            Assert.isTrue(contactData.isActive, 'IsActive should default to true');
            Assert.isNotNull(contactData.addressData, 'AddressData should be initialized');

            // Test FormSettings default initialization
            PatientRegistrationWrapper.FormSettings formSettings = new PatientRegistrationWrapper.FormSettings();
            Assert.isTrue(formSettings.useSameAddress, 'UseSameAddress should default to true');
            Assert.isFalse(formSettings.useSameContact, 'UseSameContact should default to false');

            Test.stopTest();
        }
    }

    /**
     * @description Test 16: EDGE CASE - Null sub-objects graceful handling during validation
     * Business Scenario: Null object properties are auto-initialized during validation
     * Expected Result: Validation handles nulls gracefully by reinitializing objects
     */
    @IsTest
    static void testRegistrationDataNullSubObjectsGracefulHandling() {
        System.runAs(TEST_USER) {
            Test.startTest();

            // Arrange: Create registration data with null sub-objects
            PatientRegistrationWrapper.RegistrationData registrationData = new PatientRegistrationWrapper.RegistrationData();
            registrationData.patientData = null;
            registrationData.contactDetails = null;
            registrationData.culturalBackground = null;
            registrationData.addresses = null;
            registrationData.relatedContacts = null;

            // Act: Validate registration with null objects
            PatientRegistrationWrapper.ValidationResult result = registrationData.validate();

            Test.stopTest();

            // Assert: Should handle nulls gracefully and reinitialize
            Assert.isNotNull(result, 'ValidationResult should not be null');
            Assert.isNotNull(registrationData.patientData, 'PatientData should be reinitialized');
            Assert.isNotNull(registrationData.contactDetails, 'ContactDetails should be reinitialized');
            Assert.isNotNull(registrationData.addresses, 'Addresses should be reinitialized');
            Assert.isNotNull(registrationData.relatedContacts, 'RelatedContacts should be reinitialized');
        }
    }

    /**
     * @description Test 17: EDGE CASE - hasData() method with empty objects returns false
     * Business Scenario: hasData() should correctly identify empty wrapper objects
     * Expected Result: All empty wrappers return false for hasData()
     */
    @IsTest
    static void testWrapperClassesEmptyDataHasDataBehavior() {
        System.runAs(TEST_USER) {
            Test.startTest();

            // Test empty PatientData
            PatientRegistrationWrapper.PatientData emptyPatient = new PatientRegistrationWrapper.PatientData();
            Assert.isFalse(emptyPatient.hasData(), 'Empty PatientData should return false for hasData()');

            // Test empty ContactDetails
            PatientRegistrationWrapper.ContactDetails emptyContact = new PatientRegistrationWrapper.ContactDetails();
            Assert.isFalse(emptyContact.hasData(), 'Empty ContactDetails should return false for hasData()');

            // Test empty CulturalBackground
            PatientRegistrationWrapper.CulturalBackground emptyCultural = new PatientRegistrationWrapper.CulturalBackground();
            Assert.isFalse(emptyCultural.hasData(), 'Empty CulturalBackground should return false for hasData()');

            // Test empty AddressData
            PatientRegistrationWrapper.AddressData emptyAddress = new PatientRegistrationWrapper.AddressData();
            Assert.isFalse(emptyAddress.hasData(), 'Empty AddressData should return false for hasData()');

            // Test empty RelatedContactData
            PatientRegistrationWrapper.RelatedContactData emptyRelatedContact = new PatientRegistrationWrapper.RelatedContactData();
            emptyRelatedContact.addressData = new PatientRegistrationWrapper.AddressData(); // Ensure addressData is not null
            Assert.isFalse(emptyRelatedContact.hasData(), 'Empty RelatedContactData should return false for hasData()');

            Test.stopTest();
        }
    }

    /**
     * @description Test 18: EDGE CASE - ValidationResult correctly accumulates errors and warnings
     * Business Scenario: Multiple validation errors and warnings should be properly tracked
     * Expected Result: Errors invalidate result, warnings don't, and messages concatenate properly
     */
    @IsTest
    static void testValidationResultErrorAccumulationProperBehavior() {
        System.runAs(TEST_USER) {
            Test.startTest();

            // Create validation result and add errors
            PatientRegistrationWrapper.ValidationResult result = new PatientRegistrationWrapper.ValidationResult();
            Assert.isTrue(result.isValid, 'Should start as valid');

            // Add first error
            result.addError('First error');
            Assert.isFalse(result.isValid, 'Should become invalid after first error');
            Assert.areEqual(1, result.errors.size(), 'Should have one error');

            // Add warning (should not affect validity)
            result.addWarning('First warning');
            Assert.isFalse(result.isValid, 'Should remain invalid');
            Assert.areEqual(1, result.warnings.size(), 'Should have one warning');

            // Add second error
            result.addError('Second error');
            Assert.areEqual(2, result.errors.size(), 'Should have two errors');

            // Test error message concatenation
            String errorMessage = result.getErrorMessage();
            Assert.isTrue(errorMessage.contains('First error'), 'Should contain first error');
            Assert.isTrue(errorMessage.contains('Second error'), 'Should contain second error');
            Assert.isTrue(errorMessage.contains(';'), 'Should use semicolon separator');

            // Test warning message concatenation
            String warningMessage = result.getWarningMessage();
            Assert.isTrue(warningMessage.contains('First warning'), 'Should contain warning');

            Test.stopTest();
        }
    }

    /**
     * @description Test 19: EDGE CASE - SaveResult constructors initialize properly
     * Business Scenario: Different SaveResult construction patterns for various use cases
     * Expected Result: All constructors initialize with appropriate default values
     */
    @IsTest
    static void testSaveResultDifferentConstructorsProperInitialization() {
        System.runAs(TEST_USER) {
            Test.startTest();

            // Test default constructor
            PatientRegistrationWrapper.SaveResult result1 = new PatientRegistrationWrapper.SaveResult();
            Assert.isFalse(result1.success, 'Default should be unsuccessful');
            Assert.isNotNull(result1.createdRecordIds, 'CreatedRecordIds should be initialized');
            Assert.isNotNull(result1.recordTypeMap, 'RecordTypeMap should be initialized');

            // Test success constructor
            PatientRegistrationWrapper.SaveResult result2 = new PatientRegistrationWrapper.SaveResult(true, 'test-id-123');
            Assert.isTrue(result2.success, 'Should be successful');
            Assert.areEqual('test-id-123', result2.recordId, 'Should set record ID');

            // Test error constructor
            PatientRegistrationWrapper.SaveResult result3 = new PatientRegistrationWrapper.SaveResult('Test error message');
            Assert.isFalse(result3.success, 'Should be unsuccessful');
            Assert.areEqual('Test error message', result3.error, 'Should set error message');

            Test.stopTest();
        }
    }

    /**
     * @description Test 20: EDGE CASE - JSON serialization/deserialization maintains data integrity
     * Business Scenario: Data must survive JSON round-trip for LWC communication
     * Expected Result: Serialized and deserialized data matches original and remains valid
     */
    @IsTest
    static void testRegistrationDataJsonRoundTripDataIntegrity() {
        System.runAs(TEST_USER) {
            Test.startTest();

            // Arrange: Create complete registration data
            PatientRegistrationWrapper.RegistrationData originalData = createCompleteRegistrationData();

            // Act: Serialize to JSON and deserialize back
            String jsonString = JSON.serialize(originalData);
            PatientRegistrationWrapper.RegistrationData deserializedData =
                (PatientRegistrationWrapper.RegistrationData) JSON.deserialize(
                    jsonString,
                    PatientRegistrationWrapper.RegistrationData.class
                );

            Test.stopTest();

            // Assert: Data integrity maintained
            Assert.areEqual(originalData.patientData.firstName, deserializedData.patientData.firstName, 'First name should be preserved');
            Assert.areEqual(originalData.patientData.lastName, deserializedData.patientData.lastName, 'Last name should be preserved');
            Assert.areEqual(originalData.patientData.dateOfBirth, deserializedData.patientData.dateOfBirth, 'Birthdate should be preserved');
            Assert.areEqual(originalData.contactDetails.email, deserializedData.contactDetails.email, 'Email should be preserved');
            Assert.areEqual(originalData.addresses.size(), deserializedData.addresses.size(), 'Address count should be preserved');
            Assert.areEqual(originalData.relatedContacts.size(), deserializedData.relatedContacts.size(), 'Contact count should be preserved');

            // Validate deserialized data still passes validation
            PatientRegistrationWrapper.ValidationResult result = deserializedData.validate();
            Assert.isTrue(result.isValid, 'Deserialized data should still be valid');
        }
    }

    // ========================================
    // HELPER METHODS - Test Data Creation
    // ========================================

    /**
     * @description Helper method to create complete valid registration data for testing
     * @return RegistrationData with all required fields populated
     */
    private static PatientRegistrationWrapper.RegistrationData createCompleteRegistrationData() {
        PatientRegistrationWrapper.RegistrationData registrationData = new PatientRegistrationWrapper.RegistrationData();

        // Set patient data
        registrationData.patientData.firstName = 'John';
        registrationData.patientData.lastName = 'Doe';
        registrationData.patientData.dateOfBirth = VALID_BIRTHDATE;
        registrationData.patientData.sex = 'Male';
        registrationData.patientData.singleNameOnly = false;

        // Set contact details
        registrationData.contactDetails.email = VALID_EMAIL;
        registrationData.contactDetails.mobilePhone = VALID_PHONE;

        // Set cultural background
        registrationData.culturalBackground.genderIdentity = 'Male';
        registrationData.culturalBackground.preferredLanguage = 'English';

        // Add address
        PatientRegistrationWrapper.AddressData address = new PatientRegistrationWrapper.AddressData();
        address.addressType = 'Home';
        address.street = '123 Main Street';
        address.city = 'Sydney';
        address.state = 'NSW';
        address.postalCode = '2000';
        address.country = 'Australia';
        registrationData.addresses.add(address);

        // Add related contact
        PatientRegistrationWrapper.RelatedContactData relatedContact = new PatientRegistrationWrapper.RelatedContactData();
        relatedContact.firstName = 'Emergency';
        relatedContact.lastName = 'Contact';
        relatedContact.relationship = 'Spouse';
        relatedContact.phone = VALID_PHONE;
        relatedContact.contactType = 'Emergency';
        registrationData.relatedContacts.add(relatedContact);

        return registrationData;
    }
}