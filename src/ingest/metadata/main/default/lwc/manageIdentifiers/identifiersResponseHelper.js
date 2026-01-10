/**
 * @description Helper utilities for processing identifier verification/retrieval responses
 * Provides generic, configuration-driven approach to handle different response structures
 */

import { INFO_MESSAGES, MANAGE_IDENTIFIER_MESSAGES } from 'c/labelUtils';

// ============================================================================
// RESPONSE STRUCTURE CONFIGURATIONS
// ============================================================================

/**
 * Configuration for different identifier response structures
 * Each identifier type can define its own response structure
 */
const RESPONSE_CONFIGS = {
    medicare: {
        displayName: 'Medicare',
        statusPaths: [
            'medicareStatus.status.code',
            'healthFundStatus.status.code',
            'statusCode'
        ],
        textPaths: [
            { path: 'medicareStatus.status.text', prefix: 'Medicare' },
            { path: 'healthFundStatus.status.text', prefix: 'Health Fund' }
        ],
        suggestionPaths: {
            givenName: ['medicareStatus.currentMember.givenName', 'currentMember.givenName'],
            memberNumber: ['medicareStatus.currentMembership.memberNumber', 'currentMembership.memberNumber'],
            memberRefNumber: ['medicareStatus.currentMembership.memberRefNumber', 'currentMembership.memberRefNumber']
        },
        suggestionLabels: {
            givenName: 'First name on record',
            memberNumber: 'Medicare Number',
            memberRefNumber: 'Medicare card ref No'
        },
        successStatusCode: '0',
        reverificationMessage: INFO_MESSAGES.MEDICARE_REVERIFICATION_MSG
    },
    
    // Default fallback configuration for identifier types without specific config
    default: {
        displayName: 'Identifier',
        statusPaths: [
            'status.code',
            'statusCode'
        ],
        textPaths: [
            { path: 'status.text', prefix: null },
            { path: 'statusText', prefix: null }
        ],
        suggestionPaths: {},
        suggestionLabels: {},
        successStatusCode: '0',
        reverificationMessage: INFO_MESSAGES.DEFAULT_REVERIFICATION_MSG
    }
};

// ============================================================================
// HELPER FUNCTIONS
// ============================================================================

/**
 * Get configuration for a specific identifier type
 * @param {string} identifierType - Type of identifier (e.g., 'medicare', 'ihi')
 * @returns {Object} Configuration object
 */
function getResponseConfig(identifierType) {
    if (!identifierType) return RESPONSE_CONFIGS.default;
    
    const type = identifierType.toLowerCase();
    return RESPONSE_CONFIGS[type] || RESPONSE_CONFIGS.default;
}

/**
 * Get nested property from object using dot notation path
 * @param {Object} obj - Object to traverse
 * @param {string} path - Dot notation path (e.g., 'medicareStatus.status.code')
 * @returns {*} Value at path or undefined
 */
function getNestedProperty(obj, path) {
    if (!obj || !path) return undefined;
    
    return path.split('.').reduce((current, prop) => {
        return current?.[prop];
    }, obj);
}

/**
 * Try multiple paths and return first non-undefined value
 * @param {Object} obj - Object to search
 * @param {Array<string>} paths - Array of paths to try
 * @returns {*} First found value or undefined
 */
function getValueFromPaths(obj, paths) {
    if (!obj || !paths || !Array.isArray(paths)) return undefined;
    
    for (const path of paths) {
        const value = getNestedProperty(obj, path);
        if (value !== undefined && value !== null) {
            return value;
        }
    }
    
    return undefined;
}

// ============================================================================
// MAIN PROCESSING FUNCTIONS
// ============================================================================

/**
 * Extract status code from response data
 * @param {Object} responseData - Response data from API
 * @param {string} identifierType - Type of identifier
 * @returns {string} Status code
 */
export function extractStatusCode(responseData, identifierType) {
    if (!responseData) return '';
    
    const config = getResponseConfig(identifierType);
    const value = getValueFromPaths(responseData, config.statusPaths);
    
    return value !== undefined ? String(value) : '';
}

/**
 * Extract status text from response data
 * @param {Object} responseData - Response data from API
 * @param {string} identifierType - Type of identifier
 * @returns {string} Status text
 */
export function extractStatusText(responseData, identifierType) {
    if (!responseData) return '';
    
    const config = getResponseConfig(identifierType);
    const statusTexts = [];
    
    // Process each configured text path
    for (const textConfig of config.textPaths) {
        const text = getNestedProperty(responseData, textConfig.path);
        if (text) {
            // Only add prefix if there are multiple status types AND prefix is defined
            const shouldAddPrefix = config.textPaths.length > 1 && textConfig.prefix;
            const formattedText = shouldAddPrefix ? `${textConfig.prefix}: ${text}` : text;
            statusTexts.push(formattedText);
        }
    }
    
    // Join multiple status texts with separator
    if (statusTexts.length > 0) {
        return statusTexts.join(' | ');
    }
    
    // Fallback to direct statusText property
    return responseData.statusText || '';
}

/**
 * Extract suggestions from response data
 * @param {Object} responseData - Response data from API
 * @param {string} identifierType - Type of identifier
 * @returns {Object} Suggestions object with dynamic fields
 */
export function extractSuggestions(responseData, identifierType) {
    if (!responseData) return { hasSuggestions: false };
    
    const config = getResponseConfig(identifierType);
    const suggestions = { hasSuggestions: false };
    
    // Extract each configured suggestion field
    Object.keys(config.suggestionPaths).forEach(fieldKey => {
        const paths = config.suggestionPaths[fieldKey];
        const value = getValueFromPaths(responseData, paths);
        suggestions[fieldKey] = value || null;
    });
    
    // Check if we have any suggestions
    suggestions.hasSuggestions = Object.keys(config.suggestionPaths).some(
        key => suggestions[key] !== null && suggestions[key] !== undefined
    );
    
    return suggestions;
}

/**
 * Format suggestions into a message with labels
 * @param {Object} suggestionsData - Suggestions object from extractSuggestions
 * @param {string} identifierType - Type of identifier
 * @returns {string} Formatted message with line breaks
 */
export function formatSuggestionsMessage(suggestionsData, identifierType) {
    if (!suggestionsData || !suggestionsData.hasSuggestions) return '';
    
    const config = getResponseConfig(identifierType);
    const details = [];
    
    // Build details array using configured labels
    Object.keys(config.suggestionLabels).forEach(fieldKey => {
        const value = suggestionsData[fieldKey];
        if (value) {
            const label = config.suggestionLabels[fieldKey];
            details.push(`${label}: ${value}`);
        }
    });
    
    if (details.length === 0) return '';
    
    // Build complete message
    let message = MANAGE_IDENTIFIER_MESSAGES.PLEASE_CHECK_INFORMATION_RETURNED;
    message += '\n' + details.join('\n');
    
    return message;
}

/**
 * Extract service messages from response data
 * @param {Object} responseData - Response data from API
 * @returns {Array<Object>} Array of service message objects
 */
export function extractServiceMessages(responseData) {
    if (!responseData || !responseData.serviceMessage) return [];
    
    // Normalize service messages to consistent format
    return responseData.serviceMessage.map(msg => ({
        code: msg.code || '',
        message: msg.message || msg.reason || '',
        severity: msg.severity || 'Error'
    }));
}

/**
 * Map severity level to notification template
 * @param {string} severity - Severity level (Error, Warning, Info, etc.)
 * @returns {string} Notification template type
 */
export function mapSeverityToTemplate(severity) {
    if (!severity) return 'warning';
    
    const severityLower = severity.toLowerCase();
    
    switch (severityLower) {
        case 'error':
            return 'error';
        case 'warning':
            return 'warning';
        case 'info':
        case 'information':
            return 'info';
        case 'success':
            return 'success';
        default:
            return 'warning';
    }
}

/**
 * Check if status code indicates success
 * @param {string} statusCode - Status code from response
 * @param {string} identifierType - Type of identifier
 * @returns {boolean} True if successful
 */
export function isSuccessStatus(statusCode, identifierType) {
    const config = getResponseConfig(identifierType);
    return statusCode === config.successStatusCode;
}

/**
 * Get reverification message for identifier type
 * @param {string} identifierType - Type of identifier
 * @returns {string} Reverification message
 */
export function getReverificationMessage(identifierType) {
    const config = getResponseConfig(identifierType);
    return config.reverificationMessage;
}

/**
 * Process verification result and create notifications
 * @param {Object} result - VerificationResult from Apex
 * @param {string} identifierType - Type of identifier
 * @returns {Array<Object>} Array of notification objects
 */
export function processVerificationResult(result, identifierType) {
    if (!result) return [];
    
    const notifications = [];
    
    // Handle error results
    if (!result.isSuccess && result.errorData) {
        if (result.errorData.details && Array.isArray(result.errorData.details) && result.errorData.details.length > 0) {
            result.errorData.details.forEach(error => {
                if (error && (error.message || error.code)) {
                    notifications.push({
                        template: mapSeverityToTemplate('error'),
                        message: error.code ? `[${error.code}] ${error.message || ''}` : (error.message || MANAGE_IDENTIFIER_MESSAGES.UNKNOWN_ERROR),
                        iconSize: 'small'
                    });
                }
            });
        }
        
        // Fallback if no valid error details
        if (notifications.length === 0) {
            notifications.push({
                template: mapSeverityToTemplate('error'),
                message: result.errorData.errorReason || MANAGE_IDENTIFIER_MESSAGES.VERIFICATION_FAILED,
                iconSize: 'small'
            });
        }
    } 
    // Handle success results
    else if (result.isSuccess && result.responseData) {
        const statusCode = extractStatusCode(result.responseData, identifierType);
        const statusText = extractStatusText(result.responseData, identifierType);
        const isSuccess = isSuccessStatus(statusCode, identifierType);
        const template = mapSeverityToTemplate(isSuccess ? 'success' : 'warning');
        
        // Format message with status code prefix
        let formattedMessage = statusCode ? `${statusCode}: ${statusText}` : statusText || MANAGE_IDENTIFIER_MESSAGES.VERIFICATION_SUCCESSFUL;
        
        // Check for suggestions
        const suggestionsData = extractSuggestions(result.responseData, identifierType);
        let actionLabel = '';
        let actionType = '';
        let actionData = null;
        
        if (suggestionsData.hasSuggestions) {
            // Add suggestions to message
            const suggestionMessage = formatSuggestionsMessage(suggestionsData, identifierType);
            if (suggestionMessage) {
                formattedMessage += '\n' + suggestionMessage;
            }
            
            // Add action link
            actionLabel = MANAGE_IDENTIFIER_MESSAGES.UPDATE_RECORD;
            actionType = 'update-record';
            actionData = suggestionsData;
        }
        
        // Main notification
        notifications.push({
            template: template,
            message: formattedMessage,
            iconSize: 'small',
            actionLabel: actionLabel,
            actionType: actionType,
            actionData: actionData,
            actionInNewLine: !!actionLabel  // Show action on new line if action exists
        });
        
        // Add service messages if present
        const serviceMessages = extractServiceMessages(result.responseData);
        if (serviceMessages && serviceMessages.length > 0) {
            serviceMessages.forEach(msg => {
                if (msg && (msg.message || msg.code)) {
                    const msgTemplate = mapSeverityToTemplate(msg.severity);
                    notifications.push({
                        template: msgTemplate,
                        message: msg.code ? `[${msg.code}] ${msg.message || ''}` : (msg.message || MANAGE_IDENTIFIER_MESSAGES.UNKNOWN_MESSAGE),
                        iconSize: 'small'
                    });
                }
            });
        }
    }
    
    return notifications;
}

/**
 * Extract verification metadata for storing to Identifier record
 * @param {Object} result - VerificationResult from Apex
 * @param {string} identifierType - Type of identifier
 * @returns {Object} Metadata object with status, statusCode, statusMessage
 */
export function extractVerificationMetadata(result, identifierType) {
    if (!result) return null;
    
    let status;
    let statusCode = '';
    let statusMessage = '';
    
    if (!result.isSuccess && result.errorData) {
        // Error - verification failed
        status = 'Error';
        statusCode = result.errorData.statusCode ? String(result.errorData.statusCode) : '';
        statusMessage = result.errorData.errorReason || '';
    } else if (result.isSuccess && result.responseData) {
        // Success - extract status from responseData
        statusCode = extractStatusCode(result.responseData, identifierType) || '';
        statusMessage = extractStatusText(result.responseData, identifierType) || '';
        
        if (isSuccessStatus(statusCode, identifierType)) {
            status = 'Verified';
        } else {
            status = 'Suggestions Found';
        }
    } else {
        // Fallback for unexpected structure
        status = 'Error';
    }
    
    return {
        status: status,
        statusCode: statusCode,
        statusMessage: statusMessage
    };
}