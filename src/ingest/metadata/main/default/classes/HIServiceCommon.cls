/**
 * @description Common utility methods shared across all HI Service handlers.
 *              Contains helper methods for validation operations used by multiple HI services (IHI, HPI-I, HPI-O).
 * 
 * @group HI Service Integration
 */
@NamespaceAccessible
public with sharing class HIServiceCommon {

    private static final String AHPRA_REGEX='\\A[A-Z]{3}\\d{10}\\Z';
    private static final String HPII_REGEX='^800361\\d{10}$';
    private static final String HPII_PREFIX='800361';
    private static final Integer HPII_LENGTH=16;

    /** Added as part of HZCM-467
     * @description Validates AHPRA Number to ensure Number is Alpha numeric 13 characters, First 3 uppercase letters + up to 10 numeric digit.
     * @param ahpraNumber The AHPRA Number to validate
     * @return Boolean
     */
    public static Boolean isValidAHPRA(String ahpraNumber){
        if(String.isBlank(ahpraNumber)){
            return false;
        }
        return Pattern.compile(AHPRA_REGEX).matcher(ahpraNumber).matches();
    }

    /** Added as part of HZCM-467
     * @description Validates HPI-I Number:
     *          Validate If Number is Numerical
     *          16 digit starting with 800361
     *          Validate using luhn algorithm.
     * @param numberString The HPI-I Number to validate
     * @return Boolean
     */
    public static Boolean isValidHPII(String numberString){
        if(String.isBlank(numberString)){
            return false;
        }
        if(Pattern.compile(HPII_REGEX).matcher(numberString).matches()) {
            return validateLuhnCheck(numberString);
        } else {
            return false;
        }
    }
    
    /**
     * @description Validates a 16-digit number using the Luhn (Mod 10) algorithm.
     *              Used for validating IHI, HPI-I, and HPI-O numbers.
     *              Checks for 16 numeric digits, then applies Luhn checksum validation.
     * @param idNumber The number to validate (must be exactly 16 digits with no spaces)
     * @return Boolean True if the number passes Luhn check, false otherwise
     */
    public static Boolean validateLuhnCheck(String idNumber) {
        // Validate that it's all digits and 16 characters
        if (String.isBlank(idNumber) || idNumber.length() != 16 || !idNumber.isNumeric()) {
            return false;
        }
        
        Integer sum = 0;
        Boolean alternate = false;
        
        // Process digits from right to left
        for (Integer i = idNumber.length() - 1; i >= 0; i--) {
            Integer digit = Integer.valueOf(idNumber.substring(i, i + 1));
            
            if (alternate) {
                digit *= 2;
                if (digit > 9) {
                    digit -= 9;
                }
            }
            
            sum += digit;
            alternate = !alternate;
        }
        
        return Math.mod(sum, 10) == 0;
    }

    /** HZCM-345 - Added as part of HZCM-345
     * @description Exposes both AHPRA and HPI-I prefix regex patterns for client-side consumers (e.g., LWC).
     * Returns a simple JSON string with keys: ahpraRegex, hpiiRegex.
     */
    @AuraEnabled(cacheable=true)
    public static String getRegexeValues() {
        Map<String, String> regexes = new Map<String, String>{
            'ahpraRegex' => AHPRA_REGEX,
            'hpiiRegex'  => HPII_REGEX
        };
        return JSON.serialize(regexes);
    }
}