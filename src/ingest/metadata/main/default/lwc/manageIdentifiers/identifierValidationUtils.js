/* eslint-disable max-lines */
import { VALIDATION_MESSAGES, ERROR_MESSAGES, MANAGE_IDENTIFIER_MESSAGES } from 'c/labelUtils';

/**
 * ========================================
 * IDENTIFIER VALIDATION UTILITY
 * ========================================
 * 
 * Configuration-driven validation system for healthcare identifiers.
 * All validation logic, patterns, and mappings are centralized here.
 * 
 * ========================================
 * KEY DESIGN PRINCIPLES
 * ========================================
 * 
 * 1. EXACT FIELD MAPPINGS
 *    - Field mappings use EXACT matches (case-insensitive)
 *    - No pattern arrays or fuzzy matching
 *    - One field name = one mapping
 *    - When you create new Salesforce config records, update fieldMappings here
 * 
 * 2. CONFIGURATION-DRIVEN
 *    - All identifier types defined in IDENTIFIER_CONFIGS
 *    - Component automatically picks up new configurations
 *    - No hardcoding in main component
 * 
 * 3. REUSABLE & GENERIC
 *    - To make demographics required for any type: set requiresDemographics: true
 *    - To add new identifier type: add new config object
 *    - To update validation: modify validation methods in config
 * 
 * 4. AUTO-FORMATTING
 *    - Generic format parsing engine handles common patterns
 *    - Supported: MM/YYYY, MM/DD/YYYY, DD/MM/YYYY, xxxx-xxxx-xxxx-xxxx, etc.
 *    - Automatically adjusts maxLength to account for separators
 *    - Only applies when DisplayFormat__c is defined in Salesforce config
 * 
 * ========================================
 * HOW TO ADD A NEW IDENTIFIER TYPE
 * ========================================
 * 
 * STEP 1: CREATE SALESFORCE CONFIG RECORDS
 * - Create IdentifierConfiguration__c record with IdType__c = 'Your Type'
 * - Create IdentifierConfigurationField__c records for each field
 * - Note the exact field names (e.g., "Passport Number", "Country Code")
 * 
 * STEP 2: ADD CONFIGURATION BELOW
 * Add new object to IDENTIFIER_CONFIGS (see template at bottom):
 * 
 * yourtype: {
 *     displayName: 'Your Type',
 *     
 *     // Save behavior configuration
 *     requireVerifiedForSave: false, // Set true to skip saving when systemStatus is not "Verified"
 *     
 *     // Validation methods for each field
 *     validation: {
 *         fieldName: (value) => {
 *             if (!value || value.trim() === '') {
 *                 return { isValid: true, error: null }; // Optional field
 *             }
 *             // Your validation logic here
 *             if (invalid) {
 *                 return { isValid: false, error: 'Error message' };
 *             }
 *             return { isValid: true, error: null };
 *         }
 *     },
 *     
 *     // Cross-field validation (e.g., if field A provided, field B required)
 *     crossFieldValidation: (data) => {
 *         const { field1, field2 } = data || {};
 *         const hasAnyInfo = field1 || field2;
 *         
 *         if (hasAnyInfo && !field1) {
 *             return { isValid: false, error: 'Field1 is required when type info provided' };
 *         }
 *         return { isValid: true, error: null };
 *     },
 *     
 *     // Regex patterns (used for additional validation)
 *     regex: {
 *         field_name: { pattern: '^pattern$', errorMessage: 'Error message' }
 *     },
 *     
 *     // Error messages
 *     errorMessages: {
 *         required: 'Information is incomplete',
 *         invalidFormat: 'Invalid format'
 *     },
 *     
 *     // EXACT field mappings (must match Salesforce field names exactly, case-insensitive)
 *     fieldMappings: {
 *         fieldName: 'exact field name from salesforce'
 *     },
 *     
 *     // Demographics requirements
 *     requiresDemographics: false,
 *     demographicsFields: ['firstName', 'lastName', 'dob', 'sex'] // If required
 * }
 * 
 * STEP 3: THAT'S IT!
 * The component will automatically:
 * - Load the new configuration
 * - Apply validation methods
 * - Map fields correctly
 * - Show appropriate errors
 * 
 * ========================================
 * EXAMPLES & CURRENT CONFIGURATIONS
 * ========================================
 * See below for Medicare, DVA, and IHI configurations as reference examples.
 */

// ========================================
// CONFIGURATION REGISTRY
// ========================================
const IDENTIFIER_CONFIGS = {
    
    // ========================================
    // MEDICARE CONFIGURATION
    // ========================================
    medicare: {
        displayName: 'Medicare',
        
        // Field-level validation methods
        validation: {
            number: (value) => {
                // Optional field - only validate if value is provided
                if (!value) {
                    return { isValid: true, error: null };
                }
                
                if (typeof value !== 'string') {
                    return { isValid: false, error: VALIDATION_MESSAGES.MEDICARE_NUMBER_LENGTH };
                }
                
                if (value.trim() === '') {
                    return { isValid: true, error: null };
                }
                
                const cleanNumber = value.replace(/\s/g, '');
                
                // Must be 10 digits
                if (!/^\d{10}$/.test(cleanNumber)) {
                    return { isValid: false, error: VALIDATION_MESSAGES.MEDICARE_NUMBER_LENGTH };
                }
                
                // First digit must be 2-6
                const firstDigit = parseInt(cleanNumber.charAt(0), 10);
                if (firstDigit < 2 || firstDigit > 6) {
                    return { isValid: false, error: VALIDATION_MESSAGES.INVALID_FORMAT };
                }
                
                // Validate check digit
                const eightDigitNumber = cleanNumber.substring(0, 8);
                const providedCheckDigit = parseInt(cleanNumber.charAt(8), 10);
                const calculatedCheckDigit = calculateMedicareCheckDigit(eightDigitNumber);
                
                if (calculatedCheckDigit !== providedCheckDigit) {
                    return { isValid: false, error: VALIDATION_MESSAGES.INVALID_FORMAT };
                }
                
                return { isValid: true, error: null };
            },
            
            irn: (value) => {
                // Optional field - only validate if value is provided
                if (!value) {
                    return { isValid: true, error: null };
                }
                
                if (typeof value !== 'string') {
                    return { isValid: false, error: VALIDATION_MESSAGES.MEDICARE_IRN_LENGTH };
                }
                
                if (value.trim() === '') {
                    return { isValid: true, error: null };
                }
                
                if (!/^\d{1}$/.test(value.trim())) {
                    return { isValid: false, error: VALIDATION_MESSAGES.MEDICARE_IRN_LENGTH };
                }
                
                return { isValid: true, error: null };
            },
            
            expiryDate: (value) => {
                if (!value || value.trim() === '') {
                    return { isValid: true, error: null }; // Optional
                }
                
                const datePattern = /^(0[1-9]|1[0-2])\/\d{4}$/;
                if (!datePattern.test(value.trim())) {
                    return { isValid: false, error: VALIDATION_MESSAGES.INVALID_FORMAT };
                }
                
                const [month, year] = value.trim().split('/');
                const monthNum = parseInt(month, 10);
                const yearNum = parseInt(year, 10);
                
                if (monthNum < 1 || monthNum > 12) {
                    return { isValid: false, error: VALIDATION_MESSAGES.INVALID_FORMAT };
                }
                
                // Validate year is reasonable (between 1900 and 100 years in the future)
                const currentYear = new Date().getFullYear();
                if (yearNum < 1900 || yearNum > currentYear + 100) {
                    return { isValid: false, error: VALIDATION_MESSAGES.YEAR_RANGE_ERROR.replace('{0}', '1900').replace('{1}', (currentYear + 100)) };
                }
                
                return { isValid: true, error: null };
            }
        },
        
        // Cross-field validation
        crossFieldValidation: (data) => {
            const { number, irn, expiryDate } = data || {};
            const hasAnyInfo = number || irn || expiryDate;
            
            if (hasAnyInfo) {
                // Check for missing required fields and provide specific error messages
                const missingFields = [];
                const missingFieldTypes = []; // Field types for programmatic access
                
                if (!number || number.trim() === '') {
                    missingFields.push('Medicare number');
                    missingFieldTypes.push('number');
                }
                
                if (!irn || irn.trim() === '') {
                    missingFields.push('IRN');
                    missingFieldTypes.push('irn');
                }
                
                if (missingFields.length > 0) {
                    const fieldList = missingFields.join(' and ');
                    const verb = missingFields.length === 1 ? 'is' : 'are';
                    return {
                        isValid: false,
                        error: MANAGE_IDENTIFIER_MESSAGES.MEDICARE_FIELDS_REQUIRED_WHEN_PROVIDED.replace('{0}', fieldList).replace('{1}', verb),
                        missingFieldTypes: missingFieldTypes // Use field types for mapping
                    };
                }
            }
            
            return { isValid: true, error: null };
        },
        
        // Regex patterns per field
        regex: {
            medicare_number: { pattern: '^\\d{10}$', errorMessage: 'Medicare number must be 10 digits' },
            irn: { pattern: '^\\d{1,2}$', errorMessage: 'IRN must be 1-2 digits' },
            expiry_date: { pattern: '^(0[1-9]|1[0-2])/\\d{4}$', errorMessage: VALIDATION_MESSAGES.DATE_FORMAT_MMYYYY }
        },
        
        // Error messages
        errorMessages: {
            required: 'Medicare information is incomplete',
            invalidFormat: VALIDATION_MESSAGES.INVALID_FORMAT,
            checkDigitFailed: VALIDATION_MESSAGES.INVALID_FORMAT,
            duplicate: ERROR_MESSAGES.DUPLICATE_MEDICARE_RECORD_FOUND_ERROR,
            modalDuplicateErr: ERROR_MESSAGES.DUPLICATE_MEDICARE_ERROR_MSG
        },
        
        // Field mappings (exact field name to validation method)
        // When adding new config, update these exact mappings
        fieldMappings: {
            number: 'medicare number',
            irn: 'irn',
            expiryDate: 'expiry date'
        },
        
        // Field-specific configurations
        fieldConfig: {
            number: {
                removeFormattingForSave: false  // Medicare number doesn't have formatting
            },
            irn: {
                removeFormattingForSave: false
            },
            expiryDate: {
                removeFormattingForSave: false
            }
        },
        
        // Demographics requirements
        requiresDemographics: true,
        demographicsFields: ['firstName', 'lastName', 'dob', 'sex']
    },
    
    // ========================================
    // DVA CONFIGURATION
    // ========================================
    dva: {
        displayName: 'DVA',
        
        // Field-level validation methods
        validation: {
            cardType: (value) => {
                const validTypes = ['white', 'gold', 'orange'];
                
                // Optional field - only validate if value is provided
                if (!value) {
                    return { isValid: true, error: null };
                }
                
                if (typeof value !== 'string') {
                    return { isValid: false, error: VALIDATION_MESSAGES.DVA_CARD_TYPE_INVALID };
                }
                
                if (value.trim() === '') {
                    return { isValid: true, error: null };
                }
                
                if (!validTypes.includes(value.toLowerCase())) {
                    return { isValid: false, error: VALIDATION_MESSAGES.DVA_CARD_TYPE_INVALID };
                }
                
                return { isValid: true, error: null };
            },
            
            number: (value) => {
                // Optional field - only validate if value is provided
                if (!value) {
                    return { isValid: true, error: null };
                }
                
                if (typeof value !== 'string') {
                    return { isValid: false, error: VALIDATION_MESSAGES.INVALID_FORMAT };
                }
                
                if (value.trim() === '') {
                    return { isValid: true, error: null };
                }
                
                const cleanNumber = value.trim();
        
        // Check length (8-9 characters)
        if (cleanNumber.length < 8 || cleanNumber.length > 9) {
                    return { isValid: false, error: VALIDATION_MESSAGES.INVALID_FORMAT };
        }
        
        // Check 8th character is a number
        const eighthChar = cleanNumber.charAt(7);
        if (!/^\d$/.test(eighthChar)) {
                    return { isValid: false, error: VALIDATION_MESSAGES.INVALID_FORMAT };
        }
        
        // If 9th character exists, it must be a letter
        if (cleanNumber.length === 9) {
            const ninthChar = cleanNumber.charAt(8);
            if (!/^[A-Za-z]$/.test(ninthChar)) {
                        return { isValid: false, error: VALIDATION_MESSAGES.INVALID_FORMAT };
                    }
                }
                
                return { isValid: true, error: null };
            },
            
            expiryDate: (value) => {
                if (!value || value.trim() === '') {
                    return { isValid: true, error: null }; // Optional
        }
        
        const datePattern = /^(0[1-9]|1[0-2])\/\d{4}$/;
                if (!datePattern.test(value.trim())) {
                    return { isValid: false, error: VALIDATION_MESSAGES.INVALID_FORMAT };
                }
                
                const [month, year] = value.trim().split('/');
        const monthNum = parseInt(month, 10);
        const yearNum = parseInt(year, 10);
        
        if (monthNum < 1 || monthNum > 12) {
                    return { isValid: false, error: VALIDATION_MESSAGES.INVALID_FORMAT };
        }
        
        // Validate year is reasonable (between 1900 and 100 years in the future)
        const currentYear = new Date().getFullYear();
        if (yearNum < 1900 || yearNum > currentYear + 100) {
                    return { isValid: false, error: VALIDATION_MESSAGES.YEAR_RANGE_ERROR.replace('{0}', '1900').replace('{1}', (currentYear + 100)) };
                }
                
                return { isValid: true, error: null };
            }
        },
        
        // Cross-field validation
        crossFieldValidation: (data) => {
            const { number, expiryDate, _subTypeSelected } = data || {};
            
            // DVA Type is selected via IdSubType__c, not a field
            // Validation rules (check in priority order):
            // 1. If number or expiry provided, DVA type is required (highest priority)
            // 2. If type is selected, number is required
            
            // RULE 1: If number or expiry provided, DVA type must be selected
            // This must be checked FIRST to ensure type dropdown is highlighted
            if ((number || expiryDate) && !_subTypeSelected) {
                return {
                    isValid: false,
                    error: MANAGE_IDENTIFIER_MESSAGES.DVA_TYPE_MUST_BE_SELECTED,
                    missingFieldTypes: [] // Sub-type error, not a field error
                };
            }
            
            // RULE 2: If type is selected, number is required
            if (_subTypeSelected && !number) {
                return {
                    isValid: false,
                    error: MANAGE_IDENTIFIER_MESSAGES.DVA_NUMBER_REQUIRED_WHEN_PROVIDED,
                    missingFieldTypes: ['number']
                };
            }
            
            return { isValid: true, error: null };
        },
        
        // Regex patterns per field
        regex: {
            dva_type: { pattern: '^[A-Za-z]+$', errorMessage: 'DVA type must contain only letters' },
            dva_number: { pattern: '^.{8,9}$', errorMessage: 'DVA number must be 8-9 characters' },
            expiry_date: { pattern: '^(0[1-9]|1[0-2])/\\d{4}$', errorMessage: VALIDATION_MESSAGES.DATE_FORMAT_MMYYYY }
        },
        
        // Error messages
        errorMessages: {
            required: 'DVA information is incomplete',
            invalidFormat: VALIDATION_MESSAGES.INVALID_FORMAT,
            invalidCardType: VALIDATION_MESSAGES.DVA_CARD_TYPE_INVALID,
            duplicate: ERROR_MESSAGES.DUPLICATE_DVA_RECORD_FOUND_ERROR,
            modalDuplicateErr: ERROR_MESSAGES.DUPLICATE_DVA_ERROR_MSG
        },
        
        // Field mappings (exact field name to validation method)
        // When adding new config, update these exact mappings
        // NOTE: DVA Type is selected via IdSubType__c (Gold/White/Orange), not a field
        fieldMappings: {
            number: 'dva number',       // Matches actual field name "DVA Number"
            expiryDate: 'expiry date'   // Matches actual field name "Expiry Date"
        },
        
        // Field-specific configurations
        fieldConfig: {
            number: {
                removeFormattingForSave: false  // DVA number is alphanumeric, no formatting
            },
            expiryDate: {
                removeFormattingForSave: false
            }
        },
        
        // Demographics requirements
        requiresDemographics: false
    },
    
    // ========================================
    // IHI CONFIGURATION
    // ========================================
    ihi: {
        displayName: 'IHI',
        
        // Save behavior configuration
        // Set to true to skip saving when systemStatus is not "Verified"
        requireVerifiedForSave: true,
        
        // Field-level validation methods
        validation: {
            number: (value) => {
                // IHI is optional - only validate if value is provided
                if (!value) {
                    return { isValid: true, error: null };
                }
                
                if (typeof value !== 'string') {
                    return { isValid: false, error: VALIDATION_MESSAGES.IHI_NUMBER_LENGTH };
                }
                
                if (value.trim() === '') {
                    return { isValid: true, error: null };
                }
                
                // Remove all non-digit characters (spaces, dashes, etc.) for validation
                const cleanNumber = value.replace(/\D/g, '');
                
                // inv-ihi-value-0: Must be exactly 16 digits
                if (!/^\d{16}$/.test(cleanNumber)) {
                    return { isValid: false, error: VALIDATION_MESSAGES.IHI_NUMBER_LENGTH };
                }
                
                // inv-ihi-value-1: Must start with 800360
                if (!cleanNumber.startsWith('800360')) {
                    return { isValid: false, error: MANAGE_IDENTIFIER_MESSAGES.IHI_MUST_START_WITH_800360 };
                }
                
                // inv-ihi-value-2: Must pass Luhn algorithm check
                if (!validateLuhn(cleanNumber)) {
                    return { isValid: false, error: MANAGE_IDENTIFIER_MESSAGES.INVALID_IHI_NUMBER_CHECKSUM };
                }
                
                return { isValid: true, error: null };
            }
        },
        
        // Cross-field validation
        crossFieldValidation: (data) => {
            const { number } = data || {};
            
            if (number && number.trim() !== '') {
                const result = IDENTIFIER_CONFIGS.ihi.validation.number(number);
                // Add missingFieldTypes to enable field highlighting when validation fails
                if (!result.isValid) {
                    return {
                        ...result,
                        missingFieldTypes: ['number']
                    };
                }
                return result;
            }
            
            return { isValid: true, error: null };
        },
        
        // Regex patterns per field
        regex: {
            ihi_number: { pattern: '^\\d{16}$', errorMessage: 'IHI must be 16 digits' }
        },
        
        // Error messages
        errorMessages: {
            required: 'IHI is required',
            invalidFormat: VALIDATION_MESSAGES.INVALID_FORMAT,
            duplicate: ERROR_MESSAGES.DUPLICATE_IHI_RECORD_FOUND_ERROR,
            modalDuplicateErr: ERROR_MESSAGES.DUPLICATE_IHI_ERROR_MSG
        },
        
        // Field mappings (exact field name to validation method)
        // When adding new config, update these exact mappings
        fieldMappings: {
            number: 'ihi number'  // Matches actual field name "IHI Number"
        },
        
        // Field-specific configurations
        fieldConfig: {
            number: {
                // IHI uses format: xxxx-xxxx-xxxx-xxxx but should save as 16 digits only
                removeFormattingForSave: true
            }
        },
        
        // Demographics requirements
        requiresDemographics: true,
        demographicsFields: ['lastName', 'dob', 'sex'],
        // Special handling (maps to PersonAccount)
        mapsToPersonAccount: true,

        // Disable fields after retrieval (fields become read-only once retrieved)
        disableFieldsAfterRetrieval: true
    },
    
    // ========================================
    // HEALTHCARE CARD CONFIGURATION
    // ========================================
    'healthcare card': {
        displayName: 'Healthcare Card',
        
        // Field-level validation methods
        validation: {
            number: (value) => {
                // Optional field - only validate if value is provided
                if (!value) {
                    return { isValid: true, error: null };
                }
                
                if (typeof value !== 'string') {
                    return { isValid: false, error: VALIDATION_MESSAGES.INVALID_FORMAT };
                }
                
                if (value.trim() === '') {
                    return { isValid: true, error: null };
                }
                
                const cleanNumber = value.trim();
        
                // Format validation: 10 characters (9 digits followed by 1 letter)
                if (cleanNumber.length !== 10) {
                    return { isValid: false, error: VALIDATION_MESSAGES.INVALID_FORMAT };
                }
        
                // Check first 9 characters are digits
                const firstNine = cleanNumber.substring(0, 9);
                if (!/^\d{9}$/.test(firstNine)) {
                    return { isValid: false, error: VALIDATION_MESSAGES.INVALID_FORMAT };
                }
        
                // Check 10th character is a letter
                const tenthChar = cleanNumber.charAt(9);
                if (!/^[A-Za-z]$/.test(tenthChar)) {
                    return { isValid: false, error: VALIDATION_MESSAGES.INVALID_FORMAT };
                }
                
                return { isValid: true, error: null };
            },
            
            expiryDate: () => {
                // Optional field - no format validation, just accept any value
                return { isValid: true, error: null };
            }
        },
        
        // Cross-field validation
        // All fields are optional, but if provided, must follow these rules:
        // 1. Cannot save healthcare card number without selecting the type
        // 2. Cannot save expiry date without type AND number
        crossFieldValidation: (data) => {
            const { number, expiryDate, _subTypeSelected } = data || {};
            
            // Rule 1: If healthcare card number is provided, type must be selected
            if (number && number.trim() !== '' && !_subTypeSelected) {
                return {
                    isValid: false,
                    error: VALIDATION_MESSAGES.MANDATORY_FIELD_ERROR
                };
            }
            
            // Rule 2: If expiry date is provided, both type and number are required
            if (expiryDate && expiryDate.trim() !== '') {
                if (!_subTypeSelected) {
                    return {
                        isValid: false,
                        error: VALIDATION_MESSAGES.MANDATORY_FIELD_ERROR
                    };
                }
                if (!number || number.trim() === '') {
                    return {
                        isValid: false,
                        error: VALIDATION_MESSAGES.MANDATORY_FIELD_ERROR
                    };
                }
            }
            
            return { isValid: true, error: null };
        },
        
        // Regex patterns per field
        regex: {
            healthcare_card_number: { pattern: '^\\d{9}[A-Za-z]{1}$', errorMessage: VALIDATION_MESSAGES.INVALID_FORMAT }
            // expiry_date: No format validation required
        },
        
        // Error messages
        errorMessages: {
            required: VALIDATION_MESSAGES.MANDATORY_FIELD_ERROR,
            invalidFormat: VALIDATION_MESSAGES.INVALID_FORMAT,
            duplicate: ERROR_MESSAGES.DUPLICATE_IHI_RECORD_FOUND_ERROR,
            modalDuplicateErr: ERROR_MESSAGES.DUPLICATE_IHI_ERROR_MSG
        },
        
        // Field mappings (exact field name to validation method)
        // When adding new config, update these exact mappings
        // NOTE: Healthcare Card Type is selected via IdSubType__c (base/Commonwealth Seniors/Pensioner Concession), not a field
        fieldMappings: {
            number: 'healthcare card number',       // Matches actual field name "Healthcare Card Number"
            expiryDate: 'expiry date'               // Matches actual field name "Expiry Date"
        },
        
        // Field-specific configurations
        fieldConfig: {
            number: {
                removeFormattingForSave: false  // Healthcare Card number is alphanumeric, no formatting
            },
            expiryDate: {
                removeFormattingForSave: false
            }
        },
        
        // Demographics requirements
        requiresDemographics: false
    },
};

// ========================================
// HELPER FUNCTIONS
// ========================================

/**
 * Calculate Medicare check digit according to official algorithm
 */
function calculateMedicareCheckDigit(eightDigitNumber) {
        const digits = eightDigitNumber.split('').map(d => parseInt(d, 10));
        const weights = [1, 3, 7, 9, 1, 3, 7, 9];
        
        let sum = 0;
        for (let i = 0; i < 8; i++) {
            sum += digits[i] * weights[i];
        }
        
        return sum % 10;
    }

/**
 * Validate using Luhn algorithm (mod 10 check)
 * Based on FHIR invariant inv-ihi-value-2
 */
function validateLuhn(input) {
    const digits = input.split('').map(d => parseInt(d, 10));
    let sum = 0;
    
    // Apply Luhn algorithm: double every odd position (0, 2, 4, ...) and subtract 9 if result >= 10
    for (let i = 0; i < digits.length; i++) {
        let digit = digits[i];
        
        // Double digits at odd positions (0-based indexing: 0, 2, 4, 6, 8, 10, 12, 14)
        if (i % 2 === 0) {
            digit *= 2;
            // If result is >= 10, subtract 9 (equivalent to adding digits: 10->1, 11->2, etc.)
            if (digit >= 10) {
                digit -= 9;
            }
        }
        
        sum += digit;
    }
    
    // Valid if sum is divisible by 10
    return sum % 10 === 0;
}
    
// ========================================
// PUBLIC API
// ========================================

/**
 * Get configuration for a specific identifier type
 * @param {string} identifierType - Type of identifier (e.g., 'medicare', 'dva', 'ihi')
 * @returns {Object} - Configuration object
 */
export function getIdentifierConfig(identifierType) {
    if (!identifierType) return null;
    return IDENTIFIER_CONFIGS[identifierType.toLowerCase()] || null;
}

/**
 * Get all available identifier types
 * @returns {Array} - Array of identifier type names
 */
export function getAvailableIdentifierTypes() {
    return Object.keys(IDENTIFIER_CONFIGS);
}

/**
 * Check if formatting should be removed before saving for a specific field
 * @param {string} identifierType - Type of identifier (e.g., 'medicare', 'dva', 'ihi')
 * @param {string} fieldKey - Field key (e.g., 'number', 'irn', 'expiryDate')
 * @returns {boolean} - True if formatting should be removed, false otherwise
 */
export function shouldRemoveFormattingForSave(identifierType, fieldKey) {
    const config = getIdentifierConfig(identifierType);
    if (!config || !config.fieldConfig || !config.fieldConfig[fieldKey]) {
        return false;
    }
    return config.fieldConfig[fieldKey].removeFormattingForSave || false;
}

/**
 * Check if identifier type should disable fields after retrieval
 * @param {string} identifierType - Type of identifier
 * @returns {boolean} - True if fields should be disabled after retrieval
 */
export function shouldDisableFieldsAfterRetrieval(identifierType) {
    const config = getIdentifierConfig(identifierType);
    return config ? config.disableFieldsAfterRetrieval === true : false;
}

/**
 * Remove formatting characters (spaces, dashes, etc.) from a value
 * @param {string} value - Value to clean
 * @returns {string} - Cleaned value with only alphanumeric characters
 */
export function removeFormatting(value) {
    if (!value || typeof value !== 'string') return value;
    return value.replace(/[\s-]/g, '');
}

/**
 * Validate a specific field for an identifier type
 * @param {string} identifierType - Type of identifier
 * @param {string} fieldName - Name of the field
 * @param {*} value - Value to validate
 * @returns {Object} - Validation result { isValid, error }
 */
export function validateField(identifierType, fieldName, value) {
    const config = getIdentifierConfig(identifierType);
    
    if (!config) {
            return {
                isValid: false,
            error: VALIDATION_MESSAGES.UNKNOWN_IDENTIFIER_TYPE.replace('{0}', identifierType)
        };
    }
    
    const validator = config.validation[fieldName];
    
    if (!validator) {
        return { isValid: true, error: null };
    }
    
    return validator(value);
}

/**
 * Validate complete identifier data (cross-field validation)
 * @param {string} identifierType - Type of identifier
 * @param {Object} data - Complete identifier data
 * @returns {Object} - Validation result { isValid, error }
 */
export function validateComplete(identifierType, data) {
    const config = getIdentifierConfig(identifierType);
    
    if (!config) {
            return {
                isValid: false,
            error: VALIDATION_MESSAGES.UNKNOWN_IDENTIFIER_TYPE.replace('{0}', identifierType)
        };
    }
    
    // Handle null/undefined data gracefully
    if (!data) {
        data = {};
    }
    
    // Run cross-field validation
    const crossFieldResult = config.crossFieldValidation(data);
    if (!crossFieldResult.isValid) {
        return crossFieldResult;
    }
    
    // Run individual field validations
    for (const [fieldName, validator] of Object.entries(config.validation)) {
        const fieldValue = data[fieldName];
        
        // Skip if field not provided and not in cross-field check
        if (fieldValue === undefined || fieldValue === null) {
            continue;
        }
        
        const result = validator(fieldValue);
        if (!result.isValid) {
            return result;
        }
    }
    
    return { isValid: true, error: null };
}

/**
 * Get regex pattern for a specific field
 * @param {string} identifierType - Type of identifier
 * @param {string} fieldName - Name of the field (regex key format)
 * @returns {Object} - { pattern, errorMessage } or null
 */
export function getRegexPattern(identifierType, fieldName) {
    const config = getIdentifierConfig(identifierType);
    
    if (!config || !config.regex) {
        return null;
    }
    
    return config.regex[fieldName] || null;
}

/**
 * Validate field with regex pattern
 * @param {string} identifierType - Type of identifier
 * @param {string} fieldName - Name of the field (regex key format)
 * @param {string} value - Value to validate
 * @returns {Object} - { isValid, error }
 */
export function validateFieldWithRegex(identifierType, fieldName, value) {
    if (!value || value.trim() === '') {
        return { isValid: true, error: null };
    }
    
    const regexConfig = getRegexPattern(identifierType, fieldName);
    
    if (!regexConfig || !regexConfig.pattern) {
        return { isValid: true, error: null };
    }
    
    try {
        const regex = new RegExp(regexConfig.pattern);
        const isValid = regex.test(value.trim());
        
                return {
            isValid: isValid,
            error: isValid ? null : regexConfig.errorMessage
        };
    } catch {
        return { isValid: true, error: null };
    }
}

/**
 * Get field mappings for an identifier type
 * @param {string} identifierType - Type of identifier
 * @returns {Object} - Field mappings object
 */
export function getFieldMappings(identifierType) {
    const config = getIdentifierConfig(identifierType);
    return config ? config.fieldMappings : {};
}

/**
 * Map generic field name to specific field type using exact matching
 * @param {string} identifierType - Type of identifier
 * @param {string} genericFieldName - Generic field name from configuration
 * @returns {string} - Mapped field type or null
 */
export function mapFieldNameToType(identifierType, genericFieldName) {
    const mappings = getFieldMappings(identifierType);
    const lowerFieldName = genericFieldName.toLowerCase().trim();
    
    // Find exact match in field mappings
    for (const [fieldType, exactFieldName] of Object.entries(mappings)) {
        if (lowerFieldName === exactFieldName.toLowerCase()) {
            return fieldType;
        }
    }
    
    return null;
}

/**
 * Check if identifier type requires demographics
 * @param {string} identifierType - Type of identifier
 * @returns {boolean} - True if demographics required
 */
export function requiresDemographics(identifierType) {
    const config = getIdentifierConfig(identifierType);
    return config ? config.requiresDemographics === true : false;
}

/**
 * Get required demographics fields for an identifier type
 * @param {string} identifierType - Type of identifier
 * @param {Object} patientData - Optional patient data context (e.g., { singleNameOnly: true })
 * @returns {Array} - Array of required demographics field names
 */
export function getRequiredDemographics(identifierType, patientData = {}) {
    const config = getIdentifierConfig(identifierType);
    let requiredFields = config && config.requiresDemographics ? (config.demographicsFields || []) : [];
    
    // If singleNameOnly is true, exclude firstName from required fields
    if (patientData.singleNameOnly && requiredFields.includes('firstName')) {
        requiredFields = requiredFields.filter(field => field !== 'firstName');
    }
    
    return requiredFields;
}

/**
 * Get demographics field error message (short version for under field)
 * @returns {string} - Short error message to display under field
 */
export function getDemographicsFieldError() {
    return MANAGE_IDENTIFIER_MESSAGES.DEMOGRAPHICS_INFORMATION_INCOMPLETE;
}

/**
 * Check if identifier type should enable save button when field changes after duplicate detection
 * @param {string} identifierType - Type of identifier (e.g., 'medicare', 'ihi', 'dva')
 * @returns {boolean} - True if save button should be enabled on field change
 */
export function shouldEnableSaveOnDuplicateChange(identifierType) {
    if (!identifierType) return false;
    
    const type = identifierType.toLowerCase();
    
    // IHI keeps save button disabled after duplicate detection
    // All other identifier types (Medicare, DVA, etc.) allow enabling save button
    return type !== 'ihi';
}

/**
 * Remove error verification results for IHI identifier
 * @param {Array} identifierConfigs - Array of identifier configurations
 * @param {Object} verificationResults - Current verification results object
 * @returns {Object} - Updated verification results with IHI errors removed
 */
export function removeIHIErrorVerificationResults(identifierConfigs, verificationResults) {
    if (!identifierConfigs || !verificationResults) {
        return verificationResults;
    }
    
    // Find IHI configuration
    const ihiConfig = identifierConfigs.find(c => 
        c.IdentifierType && c.IdentifierType.toLowerCase() === 'ihi'
    );
    
    // If no IHI config or no verification results for IHI, return as is
    if (!ihiConfig || !verificationResults[ihiConfig.Id]) {
        return verificationResults;
    }
    
    // Filter out error notifications for IHI
    const filteredNotifications = verificationResults[ihiConfig.Id].filter(
        notification => notification.template !== 'error'
    );
    
    // Return updated verification results
    return {
        ...verificationResults,
        [ihiConfig.Id]: filteredNotifications
    };
}

/**
 * Get demographics toast error message (detailed version for toast)
 * @param {string} identifierType - Type of identifier
 * @returns {string} - Detailed error message for toast notification
 */
export function getDemographicsToastError(identifierType) {
    const config = getIdentifierConfig(identifierType);
    const displayName = config ? config.displayName : identifierType;
    const requiredFields = getRequiredDemographics(identifierType);
    
    // Format field names for display (e.g., ['firstName', 'lastName'] -> 'First Name, Last Name')
    const fieldNames = requiredFields.map(field => {
        // Convert camelCase to Title Case
        return field.replace(/([A-Z])/g, ' $1')
                   .replace(/^./, str => str.toUpperCase())
                   .trim();
    }).join(', ');
    
    return MANAGE_IDENTIFIER_MESSAGES.DEMOGRAPHICS_MUST_BE_ENTERED_BEFORE_ADDING.replace('{0}', fieldNames).replace('{1}', displayName);
}

/**
 * Check if identifier type maps to PersonAccount
 * @param {string} identifierType - Type of identifier
 * @returns {boolean} - True if maps to PersonAccount
 */
export function mapsToPersonAccount(identifierType) {
    const config = getIdentifierConfig(identifierType);
    return config ? config.mapsToPersonAccount === true : false;
}

/**
 * Check if identifier requires verified status for save
 * @param {string} identifierType - Type of identifier (e.g., 'ihi', 'medicare')
 * @returns {boolean} - True if verification is required before saving
 */
export function requiresVerifiedForSave(identifierType) {
    const config = getIdentifierConfig(identifierType);
    return config ? config.requireVerifiedForSave === true : false;
}

/**
 * Get error message for an identifier type and error key
 * @param {string} identifierType - Type of identifier
 * @param {string} errorKey - Error message key
 * @returns {string} - Error message or generic message
 */
export function getErrorMessage(identifierType, errorKey) {
    const config = getIdentifierConfig(identifierType);
    
    if (!config || !config.errorMessages) {
        return VALIDATION_MESSAGES.GENERIC_VALIDATION_ERROR.replace('{0}', errorKey);
    }
    
    return config.errorMessages[errorKey] || VALIDATION_MESSAGES.GENERIC_VALIDATION_ERROR.replace('{0}', errorKey);
}

/**
 * Get error message for an identifier type and error key
 * @param {string} identifierType - Type of identifier
 * @param {string} errorKey - Error message key
 * @returns {string} - Error message or generic message
 */
export function getErrorMessageForDuplicateModal(identifierType, errorKey) {
    const config = getIdentifierConfig(identifierType);
    
    return config.errorMessages[errorKey] || VALIDATION_MESSAGES.GENERIC_VALIDATION_ERROR.replace('{0}', errorKey);
}

/**
 * Format Medicare number with spaces for display
     * @param {string} medicareNumber - Raw Medicare number
     * @returns {string} - Formatted Medicare number (XXXX XXXXX X)
     */
export function formatMedicareNumber(medicareNumber) {
        if (!medicareNumber) return '';
        
        const cleanNumber = medicareNumber.replace(/\s/g, '');
        if (cleanNumber.length === 10) {
            return `${cleanNumber.substring(0, 4)} ${cleanNumber.substring(4, 9)} ${cleanNumber.substring(9)}`;
        }
        
        return medicareNumber;
    }

// ========================================
// LEGACY SUPPORT (for backward compatibility)
// ========================================

/**
 * @deprecated Use validateField instead
 */
export function validateMedicareNumber(medicareNumber) {
    return validateField('medicare', 'number', medicareNumber);
}

/**
 * @deprecated Use validateField instead
 */
export function validateMedicareIRN(irn) {
    return validateField('medicare', 'irn', irn);
}

/**
 * @deprecated Use validateComplete instead
 */
export function validateMedicareComplete(medicareData) {
    return validateComplete('medicare', medicareData);
}

/**
 * @deprecated Use validateField instead
 */
export function validateDVANumber(dvaNumber) {
    return validateField('dva', 'number', dvaNumber);
}

/**
 * @deprecated Use validateField instead
 */
export function validateDVACardType(cardType) {
    return validateField('dva', 'cardType', cardType);
}

/**
 * @deprecated Use validateComplete instead
 */
export function validateDVAComplete(dvaData) {
    return validateComplete('dva', dvaData);
}

/**
 * @deprecated Use validateField instead
 */
export function validateIHINumber(ihi) {
    return validateField('ihi', 'number', ihi);
}

/**
 * @deprecated Use validateComplete instead
 */
export function validateIHIComplete(ihiData) {
    return validateComplete('ihi', ihiData);
}

// ========================================
// UTILITY PATTERNS (for main component)
// ========================================

/**
 * Get default regex patterns (fallback)
 */
export function getDefaultRegexPatterns() {
            return {
        'medicare': { pattern: '^\\d{10}$', errorMessage: 'Medicare number must be 10 digits' },
        'dva': { pattern: '^.{8,9}$', errorMessage: 'DVA number must be 8-9 characters' },
        'ihi': { pattern: '^\\d{16}$', errorMessage: 'IHI must be 16 digits' },
        'irn': { pattern: '^\\d{1,2}$', errorMessage: 'IRN must be 1-2 digits' },
        'expiry': { pattern: '^(0[1-9]|1[0-2])/\\d{4}$', errorMessage: VALIDATION_MESSAGES.DATE_FORMAT_MMYYYY }
    };
}

/**
 * Get error keywords for field validation
 */
export function getErrorKeywordsForField(fieldKey) {
    const errorKeywords = {
        'cardType': ['type', 'card'],
        'number': ['number', 'format', 'invalid'],
        'irn': ['irn', 'reference', 'individual'],
        'expiryDate': ['expiry', 'date', 'invalid'],
        'identifier': ['identifier', 'format', 'invalid', 'number']
    };
    
    return errorKeywords[fieldKey] || [];
}

/**
 * Get PersonAccount identifier patterns
 */
export function getPersonAccountIdentifierPatterns() {
    return ['person', 'account', 'primary', 'main', 'ihi'];
}

/**
 * Get input type mapping
 */
export function getInputTypeMapping() {
            return {
        'number': 'number',
        'numeric': 'number',
        'date': 'date',
        'email': 'email',
        'phone': 'tel',
        'telephone': 'tel',
        'url': 'url',
        'text': 'text'
    };
}

/**
 * Validate email format
 * @param {string} email - Email address to validate
 * @returns {boolean} - True if valid email format
 */
export function isValidEmail(email) {
    if (!email || typeof email !== 'string') return false;
    const emailPattern = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
    return emailPattern.test(email.trim());
}

/**
 * Validate date format (supports ISO YYYY-MM-DD and MM/YYYY formats)
 * @param {string} dateString - Date string to validate
 * @returns {boolean} - True if valid date format
 */
export function isValidDate(dateString) {
    if (!dateString || typeof dateString !== 'string') return true; // Allow empty
    
    const trimmedDate = dateString.trim();
    
    // ISO format: YYYY-MM-DD
    const isoPattern = /^\d{4}-\d{2}-\d{2}$/;
    if (isoPattern.test(trimmedDate)) {
        const date = new Date(trimmedDate);
        return date instanceof Date && !isNaN(date);
    }
    
    // MM/YYYY format (commonly used for expiry dates)
    const mmYyyyPattern = /^(0[1-9]|1[0-2])\/\d{4}$/;
    if (mmYyyyPattern.test(trimmedDate)) {
        const [month, year] = trimmedDate.split('/');
        const monthNum = parseInt(month, 10);
        const yearNum = parseInt(year, 10);
        const currentYear = new Date().getFullYear();
        
        // Check if month is valid and year is within reasonable range
        return monthNum >= 1 && monthNum <= 12 && 
               yearNum >= currentYear - 10 && 
               yearNum <= currentYear + 10;
    }
    
    // Try parsing as generic date
    const date = new Date(trimmedDate);
    return date instanceof Date && !isNaN(date);
}

/**
 * Validate numeric value
 * @param {string} value - Value to validate as number
 * @returns {boolean} - True if valid number
 */
export function isValidNumber(value) {
    if (!value || typeof value !== 'string') return false;
    return !isNaN(value.trim());
}

// ========================================
// FIELD KEY MAPPING UTILITY
// ========================================

/**
 * Maps field names from Salesforce to generic field keys used in validation
 * This centralizes all field name mappings so the main component doesn't need updates
 * 
 * @param {string} fieldName - Field name from Salesforce (e.g., "Medicare Number", "Passport Number")
 * @param {string} identifierType - Identifier type (e.g., "medicare", "passport")
 * @returns {string} - Generic field key (e.g., "number", "expiryDate")
 */
export function getFieldKeyFromName(fieldName, identifierType) {
    if (!fieldName) return '';
    
    const lowerFieldName = fieldName.toLowerCase().trim();
    const lowerType = identifierType ? identifierType.toLowerCase() : '';
    
    // Get the config for this identifier type
    const config = IDENTIFIER_CONFIGS[lowerType];
    if (!config || !config.fieldMappings) {
        // If no config found, try common patterns
        return getCommonFieldKey(lowerFieldName);
    }
    
    // Check exact matches first (case-insensitive)
    for (const [fieldKey, sfFieldName] of Object.entries(config.fieldMappings)) {
        if (sfFieldName.toLowerCase() === lowerFieldName) {
            return fieldKey;
        }
    }
    
    // No exact match found, try common patterns
    return getCommonFieldKey(lowerFieldName);
}

/**
 * Get field key based on common patterns across all identifier types
 * @param {string} lowerFieldName - Lowercase field name
 * @returns {string} - Generic field key
 */
function getCommonFieldKey(lowerFieldName) {
    // Common patterns
    if (lowerFieldName.includes('expiry') || lowerFieldName.includes('expiration')) {
        return 'expiryDate';
    }
    
    if (lowerFieldName.includes('irn')) {
        return 'irn';
    }
    
    if (lowerFieldName.includes('number')) {
        return 'number';
    }
    
    if (lowerFieldName.includes('type')) {
        return 'cardType';
    }
    
    return '';
}

// ========================================
// IDENTIFIER-TO-PATIENTDETAILS MAPPING UTILITY
// ========================================

/**
 * Keyword-based mapping for identifier fields to PatientDetailsInput properties
 * Maps field names to PatientDetailsInput property names using keywords
 * This is configuration-driven - field names come from Salesforce IdentifierConfigurationField__c
 * 
 * NOTE: Only add properties that exist in PatientDetailsInput.cls
 * When new integrations are added, update PatientDetailsInput first, then add mappings here
 */
const KEYWORD_BASED_MAPPING = [
    // Current mappings (in PatientDetailsInput)
    { keywords: ['medicare', 'number'], targetProperty: 'medicareNumber' },
    { keywords: ['irn'], targetProperty: 'irn' },  // IRN field - matches "IRN" or "Individual Reference Number"
    {keywords: ['ihi'], targetProperty: 'ihiNumber'},
    { keywords: ['dva', 'number'], targetProperty: 'dvaNumber' }
    
    // Future integrations - uncomment and add to PatientDetailsInput.cls when implementing:
    // { keywords: ['ihi', 'number'], targetProperty: 'ihiNumber' },
    // { keywords: ['dva', 'number'], targetProperty: 'dvaNumber' },
    // { keywords: ['passport', 'number'], targetProperty: 'passportNumber' },
    // { keywords: ['expiry', 'date'], targetProperty: 'expiryDate' }
];

/**
 * Maps an identifier field to its corresponding PatientDetailsInput property
 * This provides a generic, configuration-driven approach for all identifier types
 * 
 * @param {object} field - Identifier configuration field object with Identifier_Config_Field_Name
 * @param {string} fieldValue - Value of the field
 * @param {string} identifierType - Type of identifier (for validation)
 * @returns {object} - { propertyName: string, value: string } or null if no mapping found
 */
export function mapIdentifierFieldToPatientDetails(field, fieldValue, identifierType) {
    if (!field || !fieldValue) {
        return null;
    }
    
    // Use keyword-based mapping from field name
    const targetProperty = getPropertyFromKeywords(field.Identifier_Config_Field_Name || field.Name);
    
    // If we found a mapping, return the property-value pair
    if (targetProperty) {
        // Remove formatting if needed for this specific identifier type and field
        const fieldKey = getFieldKeyFromName(field.Identifier_Config_Field_Name || field.Name, identifierType);
        const shouldRemoveFormat = shouldRemoveFormattingForSave(identifierType, fieldKey);
        
        return {
            propertyName: targetProperty,
            value: shouldRemoveFormat ? removeFormatting(fieldValue) : fieldValue
        };
    }
    
    return null;
}

/**
 * Gets target property name based on field name keywords
 * @param {string} fieldName - The field name to analyze (from Salesforce config)
 * @returns {string|null} Target property name or null if no match
 */
function getPropertyFromKeywords(fieldName) {
    if (!fieldName) {
        return null;
    }
    
    const lowerFieldName = fieldName.toLowerCase();
    
    // Find the first keyword mapping that matches
    for (const mapping of KEYWORD_BASED_MAPPING) {
        const allKeywordsMatch = mapping.keywords.every(keyword => 
            lowerFieldName.includes(keyword.toLowerCase())
        );
        
        if (allKeywordsMatch) {
            return mapping.targetProperty;
        }
    }
    
    return null;
}

/**
 * Adds a keyword-based mapping for extending the keyword mapping at runtime
 * @param {string[]} keywords - Array of keywords to match
 * @param {string} targetProperty - The target property name
 */
export function addPatientDetailsKeywordMapping(keywords, targetProperty) {
    KEYWORD_BASED_MAPPING.push({ keywords, targetProperty });
}

/**
 * Prepare PatientDetailsInput wrapper from component data
 * This function is used to prepare data for verification API calls
 * 
 * @param {string} configId - The identifier configuration ID
 * @param {array} identifierConfigs - Array of identifier configurations
 * @param {object} identifierData - Object containing identifier field values
 * @param {object} patientData - Patient demographics data
 * @returns {object} PatientDetailsInput wrapper object
 */
export function preparePatientDetailsInput(configId, identifierConfigs, identifierData, patientData, status) {
    const config = identifierConfigs.find(c => c.Id === configId);
    const configData = identifierData[configId] || {};
    
    // Map patient demographics
    const patientDetails = {
        firstName: patientData?.firstName || '',
        lastName: patientData?.lastName || '',
        birthDate: patientData?.dob || null,
        sex: patientData?.sex || '',
        singleNameOnly: patientData?.singleNameOnly ? 'Y' : 'N',
        tenantId: patientData?.tenantId || '',
        patientId: patientData?.recordId || null
    };
    
    // Map identifier-specific fields using generic utility
    if (config && config.fields) {
        config.fields.forEach(field => {
            const fieldValue = configData[field.Id] || '';
            
            // Skip empty fields
            if (!fieldValue) {
                return;
            }
            
            // Use generic mapping utility to map field to PatientDetailsInput property
            const mapping = mapIdentifierFieldToPatientDetails(
                field, 
                fieldValue, 
                config.IdentifierType
            );
            
            // If mapping found, add to patient details
            if (mapping) {
                patientDetails[mapping.propertyName] = mapping.value;
            }
            // Note: singleNameOnly is now sourced from patientData (passed from parent)
        });
    }
    
    // Add medicareStatus if this is a Medicare identifier that has been verified
    if (config && config.IdentifierType && config.IdentifierType.toLowerCase() === 'medicare') {
        patientDetails.medicareStatus = status;
    }

    return patientDetails;
}

// ========================================
// GENERIC AUTO-FORMATTING UTILITIES
// ========================================

/**
 * Parse a display format string and return formatting metadata
 * 
 * Supported formats:
 * - Date formats: MM/YYYY, MM/DD/YYYY, DD/MM/YYYY, YYYY-MM-DD
 * - Card formats: xxxx-xxxx-xxxx-xxxx, xxxx xxxx xxxx xxxx
 * - Phone formats: (xxx) xxx-xxxx, xxx-xxx-xxxx
 * - Any pattern with separators: /, -, space, ()
 * 
 * @param {string} format - Display format string (e.g., "MM/YYYY", "xxxx-xxxx-xxxx-xxxx")
 * @returns {object} - Format metadata
 * 
 * Example returns:
 * - "MM/YYYY" → { hasFormat: true, separator: '/', segments: [2, 4], totalDigits: 6, totalLength: 7 }
 * - "xxxx-xxxx-xxxx-xxxx" → { hasFormat: true, separator: '-', segments: [4,4,4,4], totalDigits: 16, totalLength: 19 }
 * - "123456" → { hasFormat: false }
 */
export function parseDisplayFormat(format) {
    if (!format || typeof format !== 'string') {
        return { hasFormat: false };
    }
    
    const trimmedFormat = format.trim();
    
    // Detect separator (/, -, space, or other)
    const separatorMatch = trimmedFormat.match(/[/\s().-]/);
    if (!separatorMatch) {
        return { hasFormat: false }; // No separator found
    }
    
    const separator = separatorMatch[0];
    
    // Split by separator and analyze segments
    const parts = trimmedFormat.split(separator).filter(part => part.length > 0);
    
    if (parts.length < 2) {
        return { hasFormat: false }; // Need at least 2 parts for formatting
    }
    
    // Calculate segment lengths
    // For patterns like MM, DD, YYYY → use pattern length
    // For patterns like xxxx → use pattern length
    const segments = parts.map(part => part.length);
    
    // Calculate total digits (without separators)
    const totalDigits = segments.reduce((sum, length) => sum + length, 0);
    
    // Calculate total length (with separators)
    // Number of separators = number of parts - 1
    const separatorCount = parts.length - 1;
    const totalLength = totalDigits + separatorCount;
        
        return {
        hasFormat: true,
        separator: separator,
        segments: segments,
        totalDigits: totalDigits,
        totalLength: totalLength,
        originalFormat: trimmedFormat
        };
    }
    
    /**
 * Apply auto-formatting to input value based on display format
 * 
 * This function:
 * 1. Removes all non-digit characters from input
 * 2. Applies separators at appropriate positions
 * 3. Enforces maximum length
 * 
 * @param {string} value - Current input value
 * @param {string} displayFormat - Display format (e.g., "MM/YYYY", "xxxx-xxxx-xxxx-xxxx")
 * @returns {string} - Formatted value
 * 
 * Examples:
 * - applyAutoFormat("122025", "MM/YYYY") → "12/2025"
 * - applyAutoFormat("1234567890123456", "xxxx-xxxx-xxxx-xxxx") → "1234-5678-9012-3456"
 * - applyAutoFormat("5551234567", "(xxx) xxx-xxxx") → "(555) 123-4567"
 */
export function applyAutoFormat(value, displayFormat) {
    if (!value || !displayFormat) {
        return value || '';
    }
    
    const formatMeta = parseDisplayFormat(displayFormat);
    
    if (!formatMeta.hasFormat) {
        return value; // No formatting needed
    }
    
    // Step 1: Clean input - remove all non-digit characters
    const cleaned = value.replace(/\D/g, '');
    
    if (cleaned.length === 0) {
        return '';
    }
    
    // Step 2: Apply formatting based on segments
    const { separator, segments, totalDigits } = formatMeta;
    
    // Limit input to total digits expected
    const limitedInput = cleaned.substring(0, totalDigits);
    
    // Step 3: Build formatted string
    let formatted = '';
    let inputIndex = 0;
    
    for (let i = 0; i < segments.length; i++) {
        const segmentLength = segments[i];
        const segmentValue = limitedInput.substring(inputIndex, inputIndex + segmentLength);
        
        if (segmentValue.length === 0) {
            break; // No more input
        }
        
        formatted += segmentValue;
        
        // Add separator ONLY if:
        // 1. Not the last segment
        // 2. Current segment is complete (has all its digits)
        // 3. There are MORE digits after this segment (user is continuing to type)
        const remainingDigits = limitedInput.substring(inputIndex + segmentLength);
        if (i < segments.length - 1 && segmentValue.length === segmentLength && remainingDigits.length > 0) {
            formatted += separator;
        }
        
        inputIndex += segmentLength;
    }
    
    return formatted;
}

/**
 * Calculate the effective max length for a formatted field
 * 
 * This accounts for separator characters in the format.
 * 
 * @param {number} baseMaxLength - Original max length (digit count)
 * @param {string} displayFormat - Display format string
 * @returns {number} - Effective max length (including separators)
 * 
 * Examples:
 * - getEffectiveMaxLength(6, "MM/YYYY") → 7 (6 digits + 1 separator)
 * - getEffectiveMaxLength(16, "xxxx-xxxx-xxxx-xxxx") → 19 (16 digits + 3 separators)
 */
export function getEffectiveMaxLength(baseMaxLength, displayFormat) {
    if (!displayFormat || !baseMaxLength) {
        return baseMaxLength;
    }
    
    const formatMeta = parseDisplayFormat(displayFormat);
    
    if (!formatMeta.hasFormat) {
        return baseMaxLength; // No format, return base length
    }
    
    // If base length matches expected digit count, return total length with separators
    if (baseMaxLength === formatMeta.totalDigits) {
        return formatMeta.totalLength;
    }
    
    // Otherwise, calculate based on proportion
    // This handles cases where base length might not exactly match format
    const separatorCount = formatMeta.segments.length - 1;
    return baseMaxLength + separatorCount;
}

/**
 * Validate if a formatted value matches the expected format
 * 
 * @param {string} value - Formatted value to validate
 * @param {string} displayFormat - Expected display format
 * @returns {object} - { isValid: boolean, error: string|null }
 * 
 * Examples:
 * - validateFormat("12/2025", "MM/YYYY") → { isValid: true, error: null }
 * - validateFormat("13/2025", "MM/YYYY") → { isValid: false, error: "Month must be 01-12" }
 * - validateFormat("1234-5678", "xxxx-xxxx-xxxx-xxxx") → { isValid: false, error: "Incomplete format" }
 */
export function validateFormat(value, displayFormat) {
    if (!value || !displayFormat) {
        return { isValid: true, error: null };
    }
    
    const formatMeta = parseDisplayFormat(displayFormat);
    
    if (!formatMeta.hasFormat) {
        return { isValid: true, error: null }; // No specific format to validate
    }
    
    // Remove separators and count digits
    const cleaned = value.replace(/\D/g, '');
    
    // Check if length matches expected
    if (cleaned.length < formatMeta.totalDigits) {
                return {
                    isValid: false,
            error: `Incomplete format. Expected ${formatMeta.totalDigits} digits.` 
        };
    }
    
    // Special validation for date formats
    const upperFormat = displayFormat.toUpperCase();
    
    if (upperFormat.includes('MM')) {
        // Extract month value
        const parts = value.split(formatMeta.separator);
        let monthStr = null;
        
        if (upperFormat.startsWith('MM')) {
            monthStr = parts[0];
        } else if (upperFormat.startsWith('DD')) {
            monthStr = parts[1]; // DD/MM/YYYY format
        }
        
        if (monthStr) {
            const month = parseInt(monthStr, 10);
            if (month < 1 || month > 12) {
                return { 
                    isValid: false, 
                    error: 'Month must be between 01 and 12' 
                };
            }
        }
    }
    
    if (upperFormat.includes('DD')) {
        // Extract day value
        const parts = value.split(formatMeta.separator);
        let dayStr = null;
        
        if (upperFormat.startsWith('DD')) {
            dayStr = parts[0];
        } else if (upperFormat.startsWith('MM/DD')) {
            dayStr = parts[1];
        }
        
        if (dayStr) {
            const day = parseInt(dayStr, 10);
            if (day < 1 || day > 31) {
        return {
                    isValid: false, 
                    error: 'Day must be between 01 and 31' 
                };
            }
        }
    }
    
    return { isValid: true, error: null };
}