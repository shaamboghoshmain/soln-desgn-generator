/**
 * @description Application-wide constants
 * @group Utilities
 */
public class ConstantsUtil {
    // Record Type constants
    public static final String IDENTIFIER_RECORD_TYPE_GENERAL = 'General';
    
    // Verification constants
    public static final String VERIFICATION_TYPE = 'PVM';

    public static final String DUPLICATE_IDENTIFIER = 'DUPLICATE_IDENTIFIER';
    
    // Identifier Types
    public static final String IDENTIFIER_TYPE_MEDICARE = 'Medicare';
    public static final String IDENTIFIER_TYPE_IHI = 'IHI';
    public static final String IDENTIFIER_TYPE_DVA = 'DVA';
    
    // Date format constants
    public static final String DATE_FORMAT_DD_MM_YYYY = 'dd/MM/yyyy';
    public static final String DATE_FORMAT_MM_YYYY = 'MM/YYYY';
    
    // Regex pattern constants
    public static final String REGEX_NON_DIGITS = '[^0-9]';
    
    // Generic error message constants
    public static final String ERROR_INSUFFICIENT_PERMISSIONS = 'Insufficient permissions to access ';
    public static final String ERROR_RETRIEVING_DATA = 'Error retrieving ';
    public static final String ERROR_SAVING_DATA = 'Error saving data: ';
    public static final String ERROR_UPDATING_DATA = 'Error updating ';
    public static final String ERROR_UNEXPECTED = 'Unexpected error ';
}