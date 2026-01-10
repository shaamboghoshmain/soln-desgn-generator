/**
 * @description Common validation utility methods for data validation across the application
 * @group Shared Code
 */
@namespaceAccessible
public without sharing class ValidationUtility {
    
    /**
     * @description Validates email address format
     * @param email Email address to validate
     * @return Boolean True if valid email format, false otherwise
     */
    @namespaceAccessible
    public static Boolean isValidEmail(String email) {
        if (String.isBlank(email)) {
            return false;
        }
        String emailRegex = '^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\\.[a-zA-Z]{2,}$';
        Pattern emailPattern = Pattern.compile(emailRegex);
        return emailPattern.matcher(email).matches();
    }
}