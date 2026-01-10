/**
 * @description Helper class for validating Australian Healthcare Identifiers
 */
public with sharing class IdentifierValidationHelper {
    // Constants for IHI validation
    private static final Integer IHI_LENGTH = 16;
    private static final String IHI_PREFIX = '800360';
    
    // Error messages
    private static final String ERROR_IHI_BLANK = 'IHI cannot be blank';
    private static final String ERROR_IHI_LENGTH = 'IHI must be exactly 16 digits';
    private static final String ERROR_IHI_PREFIX = 'IHI must start with 800360';
    private static final String ERROR_IHI_NUMERIC = 'IHI must contain only numeric characters';
    private static final String ERROR_IHI_LUHN = 'IHI failed Luhn algorithm check';
    
    // ========================================
    // PUBLIC API METHODS
    // ========================================
    
    /**
     * @description Comprehensive IHI validation including format and Luhn check
     * @param ihi The IHI number to validate
     * @return Boolean true if IHI passes all validation checks
     */
    public static Boolean validateIHI(String ihi) {
        return ihiValidationCheck(ihi) && luhnAlgoCheck(ihi);
    }
    
    /**
     * @description Validates IHI and returns detailed validation result
     * @param ihi The IHI number to validate
     * @return ValidationResult object containing validation status and error messages
     */
    public static ValidationResult validateIHIDetailed(String ihi) {
        ValidationResult result = new ValidationResult();
        result.isValid = true;
        result.errorMessages = new List<String>();
        
        if (String.isBlank(ihi)) {
            result.isValid = false;
            result.errorMessages.add(ERROR_IHI_BLANK);
            return result;
        }
        
        String cleanedIhi = ihi.replaceAll(ConstantsUtil.REGEX_NON_DIGITS, '');
        
        // Format validation
        if (cleanedIhi.length() != IHI_LENGTH) {
            result.isValid = false;
            result.errorMessages.add(ERROR_IHI_LENGTH);
        }
        if (!cleanedIhi.startsWith(IHI_PREFIX)) {
            result.isValid = false;
            result.errorMessages.add(ERROR_IHI_PREFIX);
        }
        if (!cleanedIhi.isNumeric()) {
            result.isValid = false;
            result.errorMessages.add(ERROR_IHI_NUMERIC);
        }
        
        // Luhn validation (only if format is valid)
        if (result.isValid && !luhnAlgoCheck(cleanedIhi)) {
            result.isValid = false;
            result.errorMessages.add(ERROR_IHI_LUHN);
        }
        
        return result;
    }
    
    /**
     * @description Parse and set date field on Identifier record
     * @param identifier The Identifier__c record to update
     * @param field The IdentifierConfigurationField__c metadata
     * @param fieldValue The field value to parse
     */
    public static void parseAndSetDateField(
        SObject identifier, 
        IdentifierConfigurationField__c field, 
        String fieldValue
    ) {
        Date endDate = null;
        
        // Check if value is in MM/YYYY format
        if (String.isNotBlank(field.DisplayFormat__c) && field.DisplayFormat__c.containsIgnoreCase(ConstantsUtil.DATE_FORMAT_MM_YYYY)) {
            // Parse MM/YYYY and get last day of month
            endDate = calculateEndDate(fieldValue);
            
            if (endDate != null) {
                // Keep original format in ExpiryDate__c
                try {
                    identifier.put('ExpiryDate__c', fieldValue);
                } catch (Exception ex) {
                    throw new AuraHandledException(
                        'Error setting ExpiryDate__c for ' + field.Name + 
                        '. Value: ' + fieldValue + ', Error: ' + ex.getMessage()
                    );
                }
            } else {
                throw new AuraHandledException(
                    'Invalid ' + field.DisplayFormat__c + ' format for ' + field.Name + ': ' + fieldValue
                );
            }
        } else {
            // Try to parse as a Date value (YYYY-MM-DD or other date format)
            try {
                endDate = Date.valueOf(fieldValue);
            } catch (Exception dateEx) {
                // If parsing fails, try MM/YYYY as fallback
                endDate = calculateEndDate(fieldValue);
                if (endDate == null) {
                    throw new AuraHandledException(
                        'Invalid date format for ' + field.Name + 
                        '. Value: ' + fieldValue + 
                        '. Expected YYYY-MM-DD or MM/YYYY format.'
                    );
                }
            }
        }
        
        // Store calculated Date in EndDate
        if (endDate != null) {
            try {
                identifier.put('EndDate', endDate);
            } catch (Exception ex) {
                throw new AuraHandledException(
                    'Error setting EndDate for ' + field.Name + 
                    '. Date value: ' + endDate + ', Error: ' + ex.getMessage()
                );
            }
        }
    }
    
    /**
     * @description Calculate end date from MM/YYYY format (last day of month)
     * @param expiryDate Date in MM/YYYY format
     * @return Date object representing the last day of the specified month
     */
    public static Date calculateEndDate(String expiryDate) {
        if (String.isBlank(expiryDate)) {
            return null;
        }
        
        try {
            // Parse MM/YYYY format
            List<String> parts = expiryDate.split('/');
            if (parts.size() != 2) {
                return null;
            }
            
            Integer month = Integer.valueOf(parts[0]);
            Integer year = Integer.valueOf(parts[1]);
            
            // Validate month range
            if (month < 1 || month > 12) {
                return null;
            }
            
            // Validate year (reasonable range)
            if (year < 1900 || year > 2100) {
                return null;
            }
            
            // Get last day of month
            return Date.newInstance(year, month, Date.daysInMonth(year, month));
            
        } catch (Exception e) {
            return null;
        }
    }
    
    // ========================================
    // PRIVATE HELPER METHODS
    // ========================================
    
    /**
     * @description Validates Individual Healthcare Identifier (IHI) format
     * @param ihi The IHI number to validate
     * @return Boolean true if IHI passes format validation
     */
    private static Boolean ihiValidationCheck(String ihi) {
        // Check for null or empty
        if (String.isBlank(ihi)) {
            return false;
        }
        
        // Remove any spaces or special characters
        String cleanedIhi = ihi.replaceAll(ConstantsUtil.REGEX_NON_DIGITS, '');
        
        // Check 1: Must be exactly 16 numeric characters
        if (cleanedIhi.length() != IHI_LENGTH) {
            return false;
        }
        
        // Check 2: Must start with '800360'
        if (!cleanedIhi.startsWith(IHI_PREFIX)) {
            return false;
        }
        
        // Check 3: Must be all numeric (already validated by replaceAll, but double-checking)
        if (!cleanedIhi.isNumeric()) {
            return false;
        }
        
        return true;
    }
    
    /**
     * @description Validates a number using the Luhn algorithm (mod 10)
     * The Luhn algorithm is used to validate IHI and other healthcare identifiers
     * @param identifier The numeric identifier to validate
     * @return Boolean true if identifier passes Luhn check
     */
    private static Boolean luhnAlgoCheck(String identifier) {
        // Check for null or empty
        if (String.isBlank(identifier)) {
            return false;
        }
        
        // Remove any spaces or special characters
        String cleanedIdentifier = identifier.replaceAll(ConstantsUtil.REGEX_NON_DIGITS, '');
        
        // Must be numeric
        if (!cleanedIdentifier.isNumeric()) {
            return false;
        }
        
        Integer sum = 0;
        Boolean alternate = false;
        
        // Process digits from right to left
        for (Integer i = cleanedIdentifier.length() - 1; i >= 0; i--) {
            Integer digit = Integer.valueOf(cleanedIdentifier.substring(i, i + 1));
            
            // Double every second digit from right to left
            if (alternate) {
                digit *= 2;
                // If doubling results in a two-digit number, add the digits together
                if (digit > 9) {
                    digit = Math.mod(digit, 10) + 1; // Equivalent to adding the two digits
                }
            }
            
            sum += digit;
            alternate = !alternate;
        }
        
        // Valid if sum is divisible by 10
        return Math.mod(sum, 10) == 0;
    }
    
    // ========================================
    // INNER CLASSES
    // ========================================
    
    /**
     * @description Inner class to hold validation results
     */
    public class ValidationResult {
        public Boolean isValid { get; private set; }
        public List<String> errorMessages { get; private set; }
        
        public ValidationResult() {
            this.isValid = true;
            this.errorMessages = new List<String>();
        }
    }
}