/**
 * @description Validator class for Provider Number validation logic
 * @group Shared Code
 */
@namespaceAccessible
public with sharing class ProviderNumberValidator {

    // Location character to PLV (Position Location Value) mapping
    private static final Map<String, Integer> LOCATION_PLV = new Map<String, Integer>{
        '0' => 0, '1' => 1, '2' => 2, '3' => 3, '4' => 4,
        '5' => 5, '6' => 6, '7' => 7, '8' => 8, '9' => 9,
        'A' => 10, 'B' => 11, 'C' => 12, 'D' => 13, 'E' => 14,
        'F' => 15, 'G' => 16, 'H' => 17, 'J' => 18, 'K' => 19,
        'L' => 20, 'M' => 21, 'N' => 22, 'P' => 23, 'Q' => 24,
        'R' => 25, 'T' => 26, 'U' => 27, 'V' => 28, 'W' => 29,
        'X' => 30, 'Y' => 31
    };

    // Checksum result to check character mapping
    private static final Map<Integer, String> CHECKSUM_MAP = new Map<Integer, String>{
        0 => 'Y', 1 => 'X', 2 => 'W', 3 => 'T', 4 => 'L',
        5 => 'K', 6 => 'J', 7 => 'H', 8 => 'F', 9 => 'B', 10 => 'A'
    };

    // Weights for the first 6 digits
    private static final List<Integer> WEIGHTS = new List<Integer>{3, 5, 8, 4, 2, 1};

    //Total 8 characters
    //The first 6 digits are in the range 0–9 (know as the provider stem).
    //The next character is the practice location character, an alphanumeric character (0–9 and A–Z) excluding I, O, S and Z.
    //The final character is the check character, one of A, B, F, H, J, K, L, T, W, X or Y
    private static final String PATTERN_REGEX = '^[0-9]{6}[0-9A-HJ-NP-RTU-WX-Y][ABFHJKLTWXY]$';

    /**
     * @description Validates a provider number using the Medicare Provider Number format validation algorithm
     * @param providerNumber The provider number to validate
     * @return Boolean True if the provider number is valid, false otherwise
     */
    @namespaceAccessible
    public static Boolean isValidProviderNumber(Identifier identifier) {

        String providerNumber = identifier.IdValue != null ? identifier.IdValue : '';
        
        if (String.isBlank(providerNumber)) {
            String errorMsg = 'Provider number is blank.';
            identifier.addError(System.Label.ValidateMedicareProviderNumberError);
            Nebula.Logger.warn(errorMsg)
                .addTag('Input Validation')
                .addTag('Medicare Provider Identifier Validation');
            return false;
        }
        
        // Step 1: Format validation using regex
        if (!Pattern.matches(PATTERN_REGEX, providerNumber.toUpperCase())) {
            String errorMsg = 'Format validation failed for provider number: ' + providerNumber;
            identifier.addError(System.Label.ValidateMedicareProviderNumberError);
            Nebula.Logger.warn(errorMsg)
                .addTag('Format Validation')
                .addTag('Provider Number Validation');
            return false;
        }
        
        providerNumber = providerNumber.toUpperCase();
        
        // Step 2: Extract components
        String providerStem = providerNumber.substring(0, 6);
        String locationChar = providerNumber.substring(6, 7);
        String checkChar = providerNumber.substring(7, 8);
        
        // Step 3: Calculate checksum
        Integer sum = 0;
        
        // Add weighted sum of provider stem digits
        for (Integer i = 0; i < 6; i++) {
            Integer digit = Integer.valueOf(providerStem.substring(i, i + 1));
            sum += digit * WEIGHTS[i];
        }
        
        // Add location character value * 6
        Integer locationValue = LOCATION_PLV.get(locationChar);
        if (locationValue == null) {
            String errorMsg = 'Invalid location character: ' + locationChar + ' for provider number: ' + providerNumber;
            identifier.addError(System.Label.ValidateMedicareProviderNumberError);
            Nebula.Logger.warn(errorMsg)
              .addTag('Location Character Validation')
              .addTag('Provider Number Validation');
            return false;
        }
        sum += locationValue * 6;
        
        // Calculate checksum
        Integer checksumResult = Math.mod(sum, 11);
        String expectedCheckChar = CHECKSUM_MAP.get(checksumResult);
        
        // Step 4: Validate check character
        Boolean isValid = checkChar == expectedCheckChar;

        if (!isValid) {
            String errorMsg = 'Check character validation failed for provider number: ' + providerNumber;
            identifier.addError(System.Label.ValidateMedicareProviderNumberError);
            Nebula.Logger.warn(errorMsg)
                .addTag('Check Character Validation')
                .addTag('Provider Number Validation');
        }

        return isValid;

    }

}