/**
 * @description Test class for HIServiceCommon utility methods
 * @group HI Service Integration
 * @see HIServiceCommon
 */
@IsTest
private class HIServiceCommonTest {
    
    @IsTest
    static void testValidateLuhnCheckValidNumber() {
        // Test with valid 16-digit Luhn numbers from the screenshots
        String validIHI = '8003608666688114';
        String validHPIO = '8003628233288784';
        
        Test.startTest();
        Boolean resultIHI = HIServiceCommon.validateLuhnCheck(validIHI);
        Boolean resultHPIO = HIServiceCommon.validateLuhnCheck(validHPIO);
        Test.stopTest();
        
        Assert.isTrue(resultIHI, 'Valid IHI number should pass Luhn validation');
        Assert.isTrue(resultHPIO, 'Valid HPIO number should pass Luhn validation');
    }
    
    @IsTest
    static void testValidateLuhnCheckInvalidNumber() {
        // Test with an invalid Luhn number (changed last digit)
        String invalidNumber = '8003608666688115';
        
        Test.startTest();
        Boolean result = HIServiceCommon.validateLuhnCheck(invalidNumber);
        Test.stopTest();
        
        Assert.isFalse(result, 'Invalid Luhn number should fail validation');
    }
    
    @IsTest
    static void testValidateLuhnCheckWrongLength() {
        // Test with wrong length
        String shortNumber = '80036080001234';
        
        Test.startTest();
        Boolean result = HIServiceCommon.validateLuhnCheck(shortNumber);
        Test.stopTest();
        
        Assert.isFalse(result, 'Number with wrong length should fail validation');
    }
    
    @IsTest
    static void testValidateLuhnCheckBlankNumber() {
        Test.startTest();
        Boolean result = HIServiceCommon.validateLuhnCheck('');
        Test.stopTest();
        
        Assert.isFalse(result, 'Blank number should fail validation');
    }
    
    @IsTest
    static void testValidateLuhnCheckNullNumber() {
        Test.startTest();
        Boolean result = HIServiceCommon.validateLuhnCheck(null);
        Test.stopTest();
        
        Assert.isFalse(result, 'Null number should fail validation');
    }
    
    @IsTest
    static void testValidateLuhnCheckNonNumeric() {
        // Test with non-numeric characters
        String nonNumeric = '800360ABCD668811';
        
        Test.startTest();
        Boolean result = HIServiceCommon.validateLuhnCheck(nonNumeric);
        Test.stopTest();
        
        Assert.isFalse(result, 'Non-numeric value should fail validation');
    }

    @IsTest
    static void testValidAHPRA() {
        // Test with valid value
        String validAPHRA = 'TES0000000012';
        
        Test.startTest();
        Boolean result = HIServiceCommon.isValidAHPRA(validAPHRA);
        Test.stopTest();
        
        Assert.isTrue(result, 'Valid AHPRA rejected');
    }

    @IsTest
    static void testInvalidAHPRA() {
        // Test with non-numeric characters
        String invalidAPHRA = 'tes00000000123';
        
        Test.startTest();
        Boolean result = HIServiceCommon.isValidAHPRA(invalidAPHRA);
        Test.stopTest();
        
        Assert.isFalse(result, 'Invalid AHPRA accepted');
    }

    @IsTest
    static void testBlankAHPRA() {
        // Test with non-numeric characters
        String invalidAPHRA = '';
        
        Test.startTest();
        Boolean result = HIServiceCommon.isValidAHPRA(invalidAPHRA);
        Test.stopTest();
        
        Assert.isFalse(result, 'Invalid AHPRA accepted');
    }

    @IsTest
    static void testValidHPII() {
        // Test with valid value
        String hpiiNumber = '8003614900029404';
        
        Test.startTest();
        Boolean result = HIServiceCommon.isValidHPII(hpiiNumber);
        Test.stopTest();
        
        Assert.isTrue(result, 'Valid HPII rejected');
    }

    @IsTest
    static void testInvalidHPII() {
        // Test with non-numeric characters
        String hpiiNumber = 'IncorrectValue';
        
        Test.startTest();
        Boolean result = HIServiceCommon.isValidHPII(hpiiNumber);
        Test.stopTest();
        
        Assert.isFalse(result, 'Invalid HPII accepted');
    }
}