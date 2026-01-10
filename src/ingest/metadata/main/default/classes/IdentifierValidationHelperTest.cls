/**
 * @description Test class for IdentifierValidationHelper
 * Tests IHI validation including format checks and Luhn algorithm
 */
@isTest
private class IdentifierValidationHelperTest {
    
    // Valid IHI numbers for testing (16 digits, starts with 800360, passes Luhn check)
    private static final String VALID_IHI_1 = '8003608833357361'; // Valid IHI
    private static final String VALID_IHI_WITH_SPACES = '8003 6088 3335 7361'; // Valid with spaces
    private static final String VALID_IHI_WITH_DASHES = '8003-6088-3335-7361'; // Valid with dashes
    private static final String VALID_IHI_MIXED_FORMAT = '8003 6088-3335 7361'; // Mixed formatting
    private static final String VALID_IHI_WITH_DOTS = '8003.6088.3335.7361'; // With dots
    
    // Invalid IHI numbers for testing
    private static final String INVALID_IHI_WRONG_LENGTH_SHORT = '80036088333573'; // Only 14 digits
    private static final String INVALID_IHI_WRONG_LENGTH_LONG = '80036088333573611'; // 17 digits
    private static final String INVALID_IHI_WRONG_PREFIX = '9003608833357361'; // Doesn't start with 800360
    private static final String INVALID_IHI_NON_NUMERIC = '800360ABC3357361'; // Contains letters
    private static final String INVALID_IHI_LUHN_FAIL = '8003608833357360'; // Fails Luhn check
    
    // ========================================
    // TESTS FOR validateIHI() METHOD
    // ========================================
    
    /**
     * Test validateIHI with valid IHI numbers in various formats
     */
    @isTest
    static void testValidateIHI_ValidFormats_ReturnsTrue() {
        Test.startTest();
        Boolean result1 = IdentifierValidationHelper.validateIHI(VALID_IHI_1);
        Boolean result2 = IdentifierValidationHelper.validateIHI(VALID_IHI_WITH_SPACES);
        Boolean result3 = IdentifierValidationHelper.validateIHI(VALID_IHI_WITH_DASHES);
        Boolean result4 = IdentifierValidationHelper.validateIHI(VALID_IHI_MIXED_FORMAT);
        Boolean result5 = IdentifierValidationHelper.validateIHI(VALID_IHI_WITH_DOTS);
        Test.stopTest();
        
        Assert.isTrue(result1, 'Valid IHI should pass validation');
        Assert.isTrue(result2, 'Valid IHI with spaces should pass validation');
        Assert.isTrue(result3, 'Valid IHI with dashes should pass validation');
        Assert.isTrue(result4, 'Valid IHI with mixed formatting should pass validation');
        Assert.isTrue(result5, 'Valid IHI with dots should pass validation');
    }
    
    /**
     * Test validateIHI with blank, null, and whitespace inputs
     */
    @isTest
    static void testValidateIHI_BlankInputs_ReturnsFalse() {
        Test.startTest();
        Boolean result1 = IdentifierValidationHelper.validateIHI('');
        Boolean result2 = IdentifierValidationHelper.validateIHI(null);
        Boolean result3 = IdentifierValidationHelper.validateIHI('   ');
        Test.stopTest();
        
        Assert.isFalse(result1, 'Empty string should fail validation');
        Assert.isFalse(result2, 'Null should fail validation');
        Assert.isFalse(result3, 'Whitespace only should fail validation');
    }
    
    /**
     * Test validateIHI with wrong length (too short and too long)
     */
    @isTest
    static void testValidateIHI_WrongLength_ReturnsFalse() {
        Test.startTest();
        Boolean resultShort = IdentifierValidationHelper.validateIHI(INVALID_IHI_WRONG_LENGTH_SHORT);
        Boolean resultLong = IdentifierValidationHelper.validateIHI(INVALID_IHI_WRONG_LENGTH_LONG);
        Test.stopTest();
        
        Assert.isFalse(resultShort, 'IHI with 14 digits should fail validation');
        Assert.isFalse(resultLong, 'IHI with 17 digits should fail validation');
    }
    
    /**
     * Test validateIHI with wrong prefix
     */
    @isTest
    static void testValidateIHI_WrongPrefix_ReturnsFalse() {
        Test.startTest();
        Boolean result = IdentifierValidationHelper.validateIHI(INVALID_IHI_WRONG_PREFIX);
        Test.stopTest();
        
        Assert.isFalse(result, 'IHI with wrong prefix should fail validation');
    }
    
    /**
     * Test validateIHI with non-numeric characters
     */
    @isTest
    static void testValidateIHI_NonNumeric_ReturnsFalse() {
        Test.startTest();
        Boolean result = IdentifierValidationHelper.validateIHI(INVALID_IHI_NON_NUMERIC);
        Test.stopTest();
        
        Assert.isFalse(result, 'IHI with non-numeric characters should fail validation');
    }
    
    /**
     * Test validateIHI with Luhn algorithm failure
     */
    @isTest
    static void testValidateIHI_LuhnFail_ReturnsFalse() {
        Test.startTest();
        Boolean result = IdentifierValidationHelper.validateIHI(INVALID_IHI_LUHN_FAIL);
        Test.stopTest();
        
        Assert.isFalse(result, 'IHI that fails Luhn check should fail validation');
    }
    
    // ========================================
    // TESTS FOR validateIHIDetailed() METHOD
    // ========================================
    
    /**
     * Test validateIHIDetailed with valid IHI numbers in various formats
     */
    @isTest
    static void testValidateIHIDetailed_ValidFormats_ReturnsSuccess() {
        Test.startTest();
        IdentifierValidationHelper.ValidationResult result1 = 
            IdentifierValidationHelper.validateIHIDetailed(VALID_IHI_1);
        IdentifierValidationHelper.ValidationResult result2 = 
            IdentifierValidationHelper.validateIHIDetailed(VALID_IHI_WITH_SPACES);
        IdentifierValidationHelper.ValidationResult result3 = 
            IdentifierValidationHelper.validateIHIDetailed(VALID_IHI_WITH_DASHES);
        Test.stopTest();
        
        Assert.isTrue(result1.isValid, 'Valid IHI should pass detailed validation');
        Assert.isTrue(result1.errorMessages.isEmpty(), 'Valid IHI should have no error messages');
        
        Assert.isTrue(result2.isValid, 'Valid IHI with spaces should pass validation');
        Assert.isTrue(result2.errorMessages.isEmpty(), 'Valid IHI with spaces should have no errors');
        
        Assert.isTrue(result3.isValid, 'Valid IHI with dashes should pass validation');
        Assert.isTrue(result3.errorMessages.isEmpty(), 'Valid IHI with dashes should have no errors');
    }
    
    /**
     * Test validateIHIDetailed with blank, null, and whitespace inputs
     */
    @isTest
    static void testValidateIHIDetailed_BlankInputs_ReturnsBlankError() {
        Test.startTest();
        IdentifierValidationHelper.ValidationResult result1 = 
            IdentifierValidationHelper.validateIHIDetailed('');
        IdentifierValidationHelper.ValidationResult result2 = 
            IdentifierValidationHelper.validateIHIDetailed(null);
        IdentifierValidationHelper.ValidationResult result3 = 
            IdentifierValidationHelper.validateIHIDetailed('     ');
        Test.stopTest();
        
        // All should fail with blank error
        Assert.isFalse(result1.isValid, 'Empty string should fail validation');
        Assert.areEqual(1, result1.errorMessages.size(), 'Should have one error message');
        Assert.isTrue(result1.errorMessages[0].contains('cannot be blank'), 
            'Error message should mention blank input');
        
        Assert.isFalse(result2.isValid, 'Null should fail validation');
        Assert.areEqual(1, result2.errorMessages.size(), 'Should have one error message');
        Assert.isTrue(result2.errorMessages[0].contains('cannot be blank'), 
            'Error message should mention blank input');
        
        Assert.isFalse(result3.isValid, 'Whitespace only should fail validation');
        Assert.areEqual(1, result3.errorMessages.size(), 'Should have one error message');
        Assert.isTrue(result3.errorMessages[0].contains('cannot be blank'), 
            'Error message should mention blank input');
    }
    
    /**
     * Test validateIHIDetailed with wrong length (too short and too long)
     */
    @isTest
    static void testValidateIHIDetailed_WrongLength_ReturnsLengthError() {
        Test.startTest();
        IdentifierValidationHelper.ValidationResult resultShort = 
            IdentifierValidationHelper.validateIHIDetailed(INVALID_IHI_WRONG_LENGTH_SHORT);
        IdentifierValidationHelper.ValidationResult resultLong = 
            IdentifierValidationHelper.validateIHIDetailed(INVALID_IHI_WRONG_LENGTH_LONG);
        Test.stopTest();
        
        Assert.isFalse(resultShort.isValid, 'IHI with 14 digits should fail validation');
        Assert.isFalse(resultShort.errorMessages.isEmpty(), 'Should have error messages');
        Assert.isTrue(resultShort.errorMessages[0].contains('16 digits'), 
            'Error message should mention required length');
        
        Assert.isFalse(resultLong.isValid, 'IHI with 17 digits should fail validation');
        Assert.isFalse(resultLong.errorMessages.isEmpty(), 'Should have error messages');
        Assert.isTrue(resultLong.errorMessages[0].contains('16 digits'), 
            'Error message should mention required length');
    }
    
    /**
     * Test validateIHIDetailed with wrong prefix
     */
    @isTest
    static void testValidateIHIDetailed_WrongPrefix_ReturnsPrefixError() {
        Test.startTest();
        IdentifierValidationHelper.ValidationResult result = 
            IdentifierValidationHelper.validateIHIDetailed(INVALID_IHI_WRONG_PREFIX);
        Test.stopTest();
        
        Assert.isFalse(result.isValid, 'IHI with wrong prefix should fail validation');
        Assert.isFalse(result.errorMessages.isEmpty(), 'Should have error messages');
        Assert.isTrue(result.errorMessages[0].contains('800360'), 
            'Error message should mention required prefix');
    }
    
    /**
     * Test validateIHIDetailed with non-numeric characters
     * Note: The cleanedIhi.isNumeric() check happens AFTER replaceAll removes non-digits,
     * so this path is only hit if the string is empty after cleaning (which would also fail length check)
     * This test verifies that non-numeric input fails validation (via length check after cleaning)
     */
    @isTest
    static void testValidateIHIDetailed_NonNumeric_ReturnsErrors() {
        Test.startTest();
        IdentifierValidationHelper.ValidationResult result = 
            IdentifierValidationHelper.validateIHIDetailed(INVALID_IHI_NON_NUMERIC);
        Test.stopTest();
        
        Assert.isFalse(result.isValid, 'IHI with non-numeric characters should fail validation');
        Assert.isFalse(result.errorMessages.isEmpty(), 'Should have error messages');
        Assert.isTrue(result.errorMessages.size() >= 1, 'Should have at least one error');
        // After removing non-digits 'ABC', the IHI becomes too short, so it fails length validation
    }
    
    /**
     * Test validateIHIDetailed with only non-numeric characters (covers isNumeric check on empty string)
     * This specifically tests the cleanedIhi.isNumeric() code path
     */
    @isTest
    static void testValidateIHIDetailed_OnlyNonNumeric_ReturnsNumericError() {
        Test.startTest();
        // IHI with only letters - after cleaning, becomes empty string
        IdentifierValidationHelper.ValidationResult result = 
            IdentifierValidationHelper.validateIHIDetailed('ABCDEFGHIJKLMNOP');
        Test.stopTest();
        
        Assert.isFalse(result.isValid, 'IHI with only non-numeric characters should fail validation');
        Assert.isFalse(result.errorMessages.isEmpty(), 'Should have error messages');
        // Should have both length and numeric errors since cleanedIhi is empty string
        Boolean hasNumericError = false;
        for (String msg : result.errorMessages) {
            if (msg.contains('numeric')) {
                hasNumericError = true;
                break;
            }
        }
        Assert.isTrue(hasNumericError, 'Should contain numeric validation error for empty cleaned string');
    }
    
    /**
     * Test validateIHIDetailed with Luhn algorithm failure
     */
    @isTest
    static void testValidateIHIDetailed_LuhnFail_ReturnsLuhnError() {
        Test.startTest();
        IdentifierValidationHelper.ValidationResult result = 
            IdentifierValidationHelper.validateIHIDetailed(INVALID_IHI_LUHN_FAIL);
        Test.stopTest();
        
        Assert.isFalse(result.isValid, 'IHI that fails Luhn check should fail validation');
        Assert.isFalse(result.errorMessages.isEmpty(), 'Should have error messages');
        Assert.isTrue(result.errorMessages[0].contains('Luhn'), 
            'Error message should mention Luhn algorithm');
    }
    
    /**
     * Test validateIHIDetailed with multiple validation errors
     */
    @isTest
    static void testValidateIHIDetailed_MultipleErrors_ReturnsAllErrors() {
        // IHI that's too short and doesn't start with 800360
        String invalidIhi = '12345678901234';
        
        Test.startTest();
        IdentifierValidationHelper.ValidationResult result = 
            IdentifierValidationHelper.validateIHIDetailed(invalidIhi);
        Test.stopTest();
        
        Assert.isFalse(result.isValid, 'Invalid IHI should fail validation');
        Assert.isTrue(result.errorMessages.size() > 1, 
            'Should have multiple error messages for multiple validation failures');
    }
    
    // ========================================
    // VALIDATION RESULT WRAPPER TESTS
    // ========================================
    
    /**
     * Test ValidationResult wrapper class initialization and properties
     */
    @isTest
    static void testValidationResult_Initialization_SetsDefaults() {
        Test.startTest();
        IdentifierValidationHelper.ValidationResult result = 
            new IdentifierValidationHelper.ValidationResult();
        Test.stopTest();
        
        Assert.isTrue(result.isValid, 'New ValidationResult should be valid by default');
        Assert.isNotNull(result.errorMessages, 'Error messages list should be initialized');
        Assert.isTrue(result.errorMessages.isEmpty(), 'Error messages should be empty initially');
    }
    
    // ========================================
    // TESTS FOR calculateEndDate() METHOD
    // ========================================
    
    /**
     * Test calculateEndDate with valid MM/YYYY formats
     * Tests various months including edge cases (January, February, December)
     */
    @isTest
    static void testCalculateEndDate() {
        Test.startTest();
        // Test blank/null
        Date nullResult = IdentifierValidationHelper.calculateEndDate(null);
        Assert.isNull(nullResult, 'Null should return null');
        
        Date emptyResult = IdentifierValidationHelper.calculateEndDate('');
        Assert.isNull(emptyResult, 'Empty string should return null');
        
        // Test valid MM/YYYY - January (31 days)
        Date janResult = IdentifierValidationHelper.calculateEndDate('01/2024');
        Assert.areEqual(Date.newInstance(2024, 1, 31), janResult, 'January should have 31 days');
        
        // Test valid MM/YYYY - February non-leap year (28 days)
        Date febResult = IdentifierValidationHelper.calculateEndDate('02/2023');
        Assert.areEqual(Date.newInstance(2023, 2, 28), febResult, 'Feb 2023 should have 28 days');
        
        // Test valid MM/YYYY - February leap year (29 days)
        Date febLeapResult = IdentifierValidationHelper.calculateEndDate('02/2024');
        Assert.areEqual(Date.newInstance(2024, 2, 29), febLeapResult, 'Feb 2024 should have 29 days');
        
        // Test valid MM/YYYY - December (31 days)
        Date decResult = IdentifierValidationHelper.calculateEndDate('12/2024');
        Assert.areEqual(Date.newInstance(2024, 12, 31), decResult, 'December should have 31 days');
        Test.stopTest();
    }
    
    /**
     * Test calculateEndDate with invalid formats and edge cases
     * Tests month out of range, year out of range, and invalid format strings
     */
    @isTest
    static void testCalculateEndDate_InvalidFormat() {
        Test.startTest();
        // Test with month > 12 - should return null
        Date result1 = IdentifierValidationHelper.calculateEndDate('13/2025');
        Assert.isNull(result1, 'Should return null for invalid month > 12');
        
        // Test with month = 0 - should return null
        Date result2 = IdentifierValidationHelper.calculateEndDate('00/2025');
        Assert.isNull(result2, 'Should return null for month = 0');
        
        // Test with completely invalid format - should return null
        Date result3 = IdentifierValidationHelper.calculateEndDate('invalid');
        Assert.isNull(result3, 'Should return null for invalid format');
        
        // Test with null - should return null
        Date result = IdentifierValidationHelper.calculateEndDate(null);
        Assert.isNull(result, 'Should return null for null input');
        
        // Test with blank - should return null
        Date resultBlank = IdentifierValidationHelper.calculateEndDate('');
        Assert.isNull(resultBlank, 'Should return null for blank input');
        
        // Test with year out of range
        Date result4 = IdentifierValidationHelper.calculateEndDate('01/1899');
        Assert.isNull(result4, 'Should return null for year < 1900');
        
        Date result5 = IdentifierValidationHelper.calculateEndDate('01/2101');
        Assert.isNull(result5, 'Should return null for year > 2100');
        Test.stopTest();
    }
    
    // ========================================
    // TESTS FOR parseAndSetDateField() METHOD
    // ========================================
    
    /**
     * Test parseAndSetDateField with YYYY-MM-DD format (standard date format)
     * Tests the try block where Date.valueOf succeeds
     */
    @isTest
    static void testParseAndSetDateField_StandardDateFormat() {
        Test.startTest();
        
        // Create mock Identifier record
        Identifier identifier = new Identifier();
        
        // Create mock field metadata (without MM/YYYY display format)
        IdentifierConfigurationField__c field = new IdentifierConfigurationField__c(
            Name = 'Test Date Field',
            DisplayFormat__c = null // Not MM/YYYY format
        );
        
        // Test with valid YYYY-MM-DD format
        String dateValue = '2024-12-31';
        IdentifierValidationHelper.parseAndSetDateField(identifier, field, dateValue);
        
        // Verify EndDate was set correctly
        Date expectedDate = Date.newInstance(2024, 12, 31);
        Assert.areEqual(expectedDate, identifier.EndDate, 'EndDate should be set to 2024-12-31');
        Test.stopTest();
    }
    
    /**
     * Test parseAndSetDateField with MM/YYYY fallback when YYYY-MM-DD parsing fails
     * Tests the catch block where Date.valueOf fails but MM/YYYY parsing succeeds
     */
    @isTest
    static void testParseAndSetDateField_FallbackToMMYYYY() {
        Test.startTest();
        
        // Create mock Identifier record
        Identifier identifier = new Identifier();
        
        // Create mock field metadata (without MM/YYYY display format)
        IdentifierConfigurationField__c field = new IdentifierConfigurationField__c(
            Name = 'Test Date Field',
            DisplayFormat__c = 'Custom Date' // Not MM/YYYY
        );
        
        // Test with MM/YYYY format (should fail Date.valueOf but succeed with calculateEndDate)
        String dateValue = '12/2024';
        IdentifierValidationHelper.parseAndSetDateField(identifier, field, dateValue);
        
        // Verify EndDate was set to last day of December 2024
        Date expectedDate = Date.newInstance(2024, 12, 31);
        Assert.areEqual(expectedDate, identifier.EndDate, 'EndDate should be set to last day of month');
        Test.stopTest();
    }
    
    /**
     * Test parseAndSetDateField with invalid format that fails both parsing methods
     * Tests the exception thrown when both Date.valueOf and calculateEndDate fail
     */
    @isTest
    static void testParseAndSetDateField_InvalidFormat_ThrowsException() {
        Test.startTest();
        
        // Create mock Identifier record
        Identifier identifier = new Identifier();
        
        // Create mock field metadata
        IdentifierConfigurationField__c field = new IdentifierConfigurationField__c(
            Name = 'Test Date Field',
            DisplayFormat__c = null
        );
        
        // Test with completely invalid format
        String invalidDateValue = 'invalid-date-format';
        Boolean exceptionCaught = false;
        String exceptionMessage = '';
        
        try {
            IdentifierValidationHelper.parseAndSetDateField(identifier, field, invalidDateValue);
        } catch (Exception e) {
            exceptionCaught = true;
            exceptionMessage = e.getMessage();
        }
        
        Assert.isTrue(exceptionCaught, 'Should throw exception for invalid date format');
        Assert.isNotNull(exceptionMessage, 'Exception message should not be null');
        // The exception might be a generic "Script-thrown exception" or contain "Invalid"
        // Just verify an exception was caught since calculateEndDate returns null for invalid input
        Test.stopTest();
    }
    
    /**
     * Test parseAndSetDateField with MM/YYYY display format
     * Tests the if block where DisplayFormat__c contains 'MM/YYYY'
     */
    @isTest
    static void testParseAndSetDateField_WithMMYYYYDisplayFormat() {
        Test.startTest();
        
        // Create mock Identifier record
        Identifier identifier = new Identifier();
        
        // Create mock field metadata with MM/YYYY display format
        IdentifierConfigurationField__c field = new IdentifierConfigurationField__c(
            Name = 'Expiry Date',
            DisplayFormat__c = ConstantsUtil.DATE_FORMAT_MM_YYYY
        );
        
        // Test with valid MM/YYYY format
        String dateValue = '06/2025';
        IdentifierValidationHelper.parseAndSetDateField(identifier, field, dateValue);
        
        // Verify EndDate was set to last day of June 2025
        Date expectedDate = Date.newInstance(2025, 6, 30);
        Assert.areEqual(expectedDate, identifier.EndDate, 'EndDate should be last day of June 2025');
        
        // Verify ExpiryDate__c was set with original format
        Assert.areEqual('06/2025', identifier.ExpiryDate__c, 
            'ExpiryDate__c should preserve original MM/YYYY format');
        Test.stopTest();
    }
}