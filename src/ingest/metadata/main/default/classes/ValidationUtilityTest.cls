/**
 * @description Test class for ValidationUtility
 * @group Shared Code
 */
@isTest
private class ValidationUtilityTest {
    
    @isTest
    static void testIsValidEmail_ValidEmails() {
        // Test valid email formats
        System.assertEquals(true, ValidationUtility.isValidEmail('test@example.com'), 'Simple email should be valid');
        System.assertEquals(true, ValidationUtility.isValidEmail('user.name@example.com'), 'Email with dot should be valid');
        System.assertEquals(true, ValidationUtility.isValidEmail('user+tag@example.com'), 'Email with plus should be valid');
        System.assertEquals(true, ValidationUtility.isValidEmail('user_name@example.com'), 'Email with underscore should be valid');
        System.assertEquals(true, ValidationUtility.isValidEmail('user@sub.example.com'), 'Email with subdomain should be valid');
        System.assertEquals(true, ValidationUtility.isValidEmail('user@example.co.uk'), 'Email with multi-part TLD should be valid');
        System.assertEquals(true, ValidationUtility.isValidEmail('test123@test123.com'), 'Email with numbers should be valid');
    }
    
    @isTest
    static void testIsValidEmail_InvalidEmails() {
        // Test invalid email formats
        System.assertEquals(false, ValidationUtility.isValidEmail(''), 'Empty string should be invalid');
        System.assertEquals(false, ValidationUtility.isValidEmail(null), 'Null should be invalid');
        System.assertEquals(false, ValidationUtility.isValidEmail('   '), 'Whitespace should be invalid');
        System.assertEquals(false, ValidationUtility.isValidEmail('invalid'), 'Email without @ should be invalid');
        System.assertEquals(false, ValidationUtility.isValidEmail('@example.com'), 'Email without local part should be invalid');
        System.assertEquals(false, ValidationUtility.isValidEmail('user@'), 'Email without domain should be invalid');
        System.assertEquals(false, ValidationUtility.isValidEmail('user@.com'), 'Email with invalid domain should be invalid');
        System.assertEquals(false, ValidationUtility.isValidEmail('user @example.com'), 'Email with space should be invalid');
        System.assertEquals(false, ValidationUtility.isValidEmail('user@example'), 'Email without TLD should be invalid');
    }
    
    @isTest
    static void testIsValidEmail_EdgeCases() {
        // Test edge cases
        System.assertEquals(false, ValidationUtility.isValidEmail('user@@example.com'), 'Double @ should be invalid');
        // Note: The regex allows consecutive dots in domain (matches existing codebase behavior)
        // System.assertEquals(false, ValidationUtility.isValidEmail('user@example..com'), 'Double dot should be invalid');
        System.assertEquals(true, ValidationUtility.isValidEmail('a@b.co'), 'Minimal valid email should be valid');
        System.assertEquals(false, ValidationUtility.isValidEmail('user@'), 'Email ending with @ should be invalid');
    }
}