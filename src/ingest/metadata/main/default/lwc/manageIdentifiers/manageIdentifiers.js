/* eslint-disable max-lines */
import { LightningElement, api, track, wire } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { createLogger } from 'nebula/logger';
import getIdentifierConfigurations from '@salesforce/apex/ManageIdentifiersController.getIdentifierConfigurations';
import getPatientIdentifiers from '@salesforce/apex/ManageIdentifiersController.getPatientIdentifiers';
import verifyIdentifier from '@salesforce/apex/IdentifiersCalloutController.verifyIdentifier';
import * as ValidationUtils from './identifierValidationUtils';
import * as ResponseHelper from './identifiersResponseHelper';
import { VALIDATION_MESSAGES, INFO_MESSAGES, SUCCESS_MESSAGES, MANAGE_IDENTIFIER_MESSAGES } from 'c/labelUtils';

export default class ManageIdentifiers extends LightningElement {
    @api patientData = {
        recordId: '',
        firstName: '',
        lastName: '',
        dob: '',
        sex: '',
        singleNameOnly: false
    };
    
    @track identifierConfigs = [];
    @track identifierData = {};
    @track validationErrors = {};
    // Track last known values for delete detection
    lastInputValues = {};
    @track isLoading = false;
    // Track verification results per identifier configuration
    @track verificationResults = {};
    // Track verification metadata for saving to Identifier records
    @track verifiedIdentifiersMetadata = {};
    // Variable to check if identifier is duplicate
    @track isDuplicate = false;
    // Track existing identifier record IDs for edit mode (configId -> recordId)
    existingIdentifierIds = {};
    // Track if identifiers have been loaded (to prevent duplicate loads)
    hasLoadedIdentifiers = false;
    // Flag to trigger identifier loading once configs are ready
    shouldLoadIdentifiers = false;
    // TODO: Make dynamic in future sprint - control icon visibility for status fields
    showIcon = false;

    labels = {
        ihiVerified: SUCCESS_MESSAGES.IHI_VERIFIED,
        ihiNotVerifiedMsg: INFO_MESSAGES.IHI_NOT_VERIFIED_MSG,
        hasBeenVerifiedMsg: INFO_MESSAGES.HAS_BEEN_VERIFIED_MSG,
        insufficientDetailsForIHI: VALIDATION_MESSAGES.INSUFFICIENT_DETAILS_FOR_IHI
    };
    
    /**
     * Handle notification action click (e.g., "View duplicate", "Update record")
     * @param {Event} event - Custom event from notification component
     */
    handleNotificationAction(event) {
        const { actionType, actionData, modalMessage } = event.detail;
        
        if (actionType === 'view-duplicate') {
            // Dispatch event to parent component to handle duplicate view
            // Parent component can open a modal or navigate to duplicate records
            this.dispatchEvent(new CustomEvent('viewduplicate', {
                detail: {actionData: actionData, message: modalMessage},
                bubbles: true,
                composed: true
            }));
        } else if (actionType === 'update-record') {
            // Dispatch event to parent component to handle record update with suggestions
            this.dispatchEvent(new CustomEvent('updaterecord', {
                detail: {suggestions: actionData},
                bubbles: true,
                composed: true
            }));
        }
    }
    
    /**
     * Log messages to Nebula Logger with specified log level
     * @param {string} message - The message to log
     * @param {string} level - Log level: 'error', 'warn', 'info', or 'debug'
     */
    async logMessage(message, level = 'info') {
        try {
            this.logger = await createLogger();
            
            switch (level.toLowerCase()) {
                case 'error':
                    this.logger.error(message).addTag('manageIdentifiers');
                    break;
                case 'warn':
                    this.logger.warn(message).addTag('manageIdentifiers');
                    break;
                case 'debug':
                    this.logger.debug(message).addTag('manageIdentifiers');
                    break;
                case 'info':
                default:
                    this.logger.info(message).addTag('manageIdentifiers');
                    break;
            }
            
            this.logger.saveLog();
        } catch {
            // Fail silently - logging should not break functionality
        }
    }
    
    @wire(getIdentifierConfigurations)
    wiredConfigurations({ error, data }) {
        if (data) {
            this.identifierConfigs = data;
            this.initializeIdentifierData();
            this.logMessage(`Loaded ${data.length} identifier configuration(s)`, 'info');
        } else if (error) {
            const errorMessage = error.body?.message || error.message || MANAGE_IDENTIFIER_MESSAGES.FAILED_TO_LOAD_IDENTIFIER_CONFIGURATIONS;
            this.logMessage(`Failed to load identifier configurations: ${errorMessage}`, 'error');
            this.showToast('Error', MANAGE_IDENTIFIER_MESSAGES.FAILED_TO_LOAD_IDENTIFIER_CONFIGURATIONS, 'error');
        }
    }
    
    initializeIdentifierData() {
        const data = {};
        this.identifierConfigs.forEach(config => {
            data[config.Id] = {};
            const fields = config.fields || [];
            fields.forEach(field => {
                data[config.Id][field.Id] = '';
            });
            
            // Initialize selectedSubType for configs with sub-types
            if (config.hasSubTypes) {
                data[config.Id].selectedSubType = '';
            }
        });
        this.identifierData = data;
    }
    
    /**
     * Handle input event for real-time formatting (fires on every keystroke)
     */
    handleFieldInput(event) {
        // Get field identifier from event.target.name (which should be field.Id)
        const fieldId = event.target.name;
        let value = event.target.value;
        
        // Try to get from dataset first (HTML data-* attributes)
        const displayFormat = event.currentTarget.dataset.displayFormat;
        const maxLength = event.currentTarget.dataset.maxlength ? parseInt(event.currentTarget.dataset.maxlength, 10) : null;
        
        // Find the configId by searching through sortedConfigurations
        let configId = null;
        for (const config of this.sortedConfigurations) {
            const field = config.fields?.find(f => f.Id === fieldId);
            if (field) {
                configId = config.Id;
                break;
            }
        }
        
        if (!configId) {
            return;
        }
        
        // Prevent changes if fields are disabled
        if (this.shouldDisableFields(configId)) {
            return;
        }
        
        // Get previous value from lastInputValues tracking object
        // This is more reliable than identifierData which may be reactive
        const trackingKey = `${configId}-${fieldId}`;
        const previousValue = this.lastInputValues[trackingKey] || '';
        
        // If the value hasn't changed, skip processing to avoid infinite loops
        if (value === previousValue) {
            return;
        }
        
        // Check if display format contains "/" separator (typically date formats like MM/YYYY)
        // Skip auto-formatting for these fields to avoid UI issues with slash auto-insertion
        const hasSlashSeparator = displayFormat && displayFormat.includes('/');
        
        // Remove formatting from both to compare digit count accurately
        const cleanPrevious = previousValue.replace(/\D/g, '');
        const cleanCurrent = value.replace(/\D/g, '');
        const isDeleting = cleanCurrent.length < cleanPrevious.length;
        
        
        // Apply generic auto-formatting ONLY when adding characters, not when deleting
        // Skip auto-formatting for fields with slash separator (date fields)
        if (displayFormat && !isDeleting && !hasSlashSeparator) {
            const formattedValue = ValidationUtils.applyAutoFormat(value, displayFormat);
            if (formattedValue !== value) {
                value = formattedValue;
                // Set the value directly without triggering another input event
                event.target.value = value;
                // Update cursor position to end (wrapped in try-catch for Jest compatibility)
                try {
                    const length = value.length;
                    event.target.setSelectionRange(length, length);
                } catch {
                    // setSelectionRange not supported in test environment, ignore
                }
            }
        } else {
            // When deleting or for fields with slash separator, just use the raw value without formatting
            // Don't modify event.target.value to avoid triggering another event
        }
        
        // Enforce maxlength (already includes separator length if format is defined)
        if (maxLength && value.length > maxLength) {
            value = value.substring(0, maxLength);
            event.target.value = value;
        }
        
        // Update the data model with formatted/validated value
        if (!this.identifierData[configId]) {
            this.identifierData[configId] = {};
        }
        
        this.identifierData = {
            ...this.identifierData,
            [configId]: {
                ...this.identifierData[configId],
                [fieldId]: value
            }
        };
        
        // Store current value for next comparison
        this.lastInputValues[trackingKey] = value;
        
    }
    
    handleFieldChange(event) {
        const configId = event.target.dataset.configId;
        const fieldId = event.target.dataset.fieldId;
        const value = event.target.value;
        
        // Prevent changes if fields are disabled
        if (this.shouldDisableFields(configId)) {
            return;
        }
        
        // Update data
        this.identifierData = {
            ...this.identifierData,
            [configId]: {
                ...this.identifierData[configId],
                [fieldId]: value
            }
        };
        
        // Clear error on change
        const errorKey = `${configId}-${fieldId}`;
        if (this.validationErrors[errorKey]) {
            this.validationErrors = {
                ...this.validationErrors,
                [errorKey]: null
            };
        }
        
        // Clear verification result when user changes field
        this.clearVerificationResult(configId);
        
        // Remove IHI error verification results
        this.verificationResults = ValidationUtils.removeIHIErrorVerificationResults(
            this.identifierConfigs,
            this.verificationResults
        );
        
        // Clear duplicate flag and enable save button based on identifier type
        if (this.isDuplicate) {
            const config = this.identifierConfigs.find(c => c.Id === configId);
            const identifierType = config ? (config.IdentifierType || '').toLowerCase() : '';
            
            // Check if this identifier type should enable save button on duplicate change
            if (ValidationUtils.shouldEnableSaveOnDuplicateChange(identifierType)) {
                this.isDuplicate = false;
                 
                // Dispatch event to parent to re-enable save button
                this.dispatchEvent(new CustomEvent('duplicatecheck', {
                    detail: {
                        identifierType: identifierType,
                        configId: configId,
                        duplicateData: false
                    },
                    bubbles: true,
                    composed: true
                }));
            }
        }
        
        this.dispatchDataChangeEvent();
    }
    
    handleFieldBlur(event) {
        const configId = event.target.dataset.configId;
        const fieldId = event.target.dataset.fieldId;
        const value = event.target.value;
        
        // Prevent validation if fields are disabled
        if (this.shouldDisableFields(configId)) {
            return;
        }
        
        // Validate on blur
        // Note: Demographics validation is not checked here - it will be validated
        // when user attempts to verify/retrieve/save (shows toast at that time)
        this.validateField(configId, fieldId, value);
    }
    
    /**
     * Check if demographics are complete for a specific identifier type
     * @param {string} identifierType - Optional identifier type to check specific requirements
     * @returns {boolean} - True if demographics are complete for the identifier type
     */
    areDemographicsComplete(identifierType) {
        if (!this.patientData) {
            return false;
        }
        
        // Get required demographics fields for the specific identifier type
        // Pass patientData context so config can determine required fields based on singleNameOnly
        const requiredFields = identifierType 
            ? ValidationUtils.getRequiredDemographics(identifierType, this.patientData)
            : [];
        
        // If no fields are required, demographics are complete
        if (requiredFields.length === 0) {
            return true;
        }
        
        // Check each required field dynamically
        for (const fieldName of requiredFields) {
            const fieldValue = this.patientData[fieldName];
            if (!fieldValue || fieldValue.trim() === '') {
                return false;
            }
        }
        
        return true;
    }
    // ========================================
    // GETTER/SETTER: Patient Demographics
    // ========================================
    
    @api
    get demographics() {
        return this.patientData;
    }
    
    set demographics(value) {
        if (!value) return;
        
        // Update @api property individually to avoid reassignment violation
        this.patientData.recordId = value.recordId || '';
        this.patientData.firstName = value.firstName || '';
        this.patientData.lastName = value.lastName || '';
        this.patientData.dob = value.dob || '';
        this.patientData.sex = value.sex || '';
        this.patientData.singleNameOnly = value.singleNameOnly || false;
        // Auto-load existing identifiers when recordId is provided (edit mode)
        // Set flag to trigger load in renderedCallback once configs are ready
        if (value.recordId && !this.hasLoadedIdentifiers) {
            this.shouldLoadIdentifiers = true;
        }
    }
    
    // ========================================
    // GETTER/SETTER: Identifier Data
    // ========================================
    
    @api
    get identifiers() {
        // Return identifier data in Apex-compatible format
        // Transform: { configId: { fieldId: value, selectedSubType: ... } }
        // To: { configId: { fieldValues: { fieldId: value } } }
        const apexFormatData = {};
        Object.keys(this.identifierData).forEach(configId => {
            const configData = this.identifierData[configId];
            
            // Find the config to check if it has sub-types
            const config = this.identifierConfigs.find(c => c.Id === configId);
            
            // Use activeSubTypeConfigId if it exists, otherwise use configId
            const effectiveConfigId = config?.activeSubTypeConfigId || configId;
            
            // Get identifier type for validation utils
            const identifierType = (config?.IdentifierType || '').toLowerCase();
            
            // Filter out selectedSubType and process field values
            const fieldValues = {};
            let hasAnyFieldValue = false;
            
            Object.keys(configData).forEach(fieldId => {
                if (fieldId !== 'selectedSubType') {
                    let value = configData[fieldId];
                    
                    // Check if this field has a non-empty value
                    if (value && value.trim && value.trim() !== '') {
                        hasAnyFieldValue = true;
                    }
                    
                    // Remove formatting if configured for this field
                    if (value && config) {
                        // Find the field configuration to get the field name/key
                        const field = config.fields?.find(f => f.Id === fieldId);
                        if (field) {
                            // Map field name to field key (e.g., "IHI Number" -> "number")
                            const fieldKey = this.getFieldKeyFromName(field.Name || field.Identifier_Config_Field_Name, identifierType);
                            
                            // Check if formatting should be removed
                            if (ValidationUtils.shouldRemoveFormattingForSave(identifierType, fieldKey)) {
                                value = ValidationUtils.removeFormatting(value);
                            }
                        }
                    }
                    
                    fieldValues[fieldId] = value;
                }
            });
            
            // Only include this config if at least one field has a value
            // Note: Sub-type selection alone (without field values) triggers validation
            // but should not be sent to Apex until actual data is entered
            if (hasAnyFieldValue) {
                // Wrap in fieldValues structure for Apex
                const identifierWrapper = {
                    fieldValues: fieldValues
                };
                
                // Add existing identifier ID if this is an edit (for direct update)
                const existingId = this.existingIdentifierIds[effectiveConfigId];
                if (existingId) {
                    identifierWrapper.identifierId = existingId;
                }
                
                // Add verification metadata if this identifier was verified, otherwise default to "Unverified"
                const verificationMetadata = this.verifiedIdentifiersMetadata[effectiveConfigId];
                if (verificationMetadata) {
                    // Identifier was verified - use verification metadata
                    identifierWrapper.status = verificationMetadata.status;
                    identifierWrapper.statusCode = verificationMetadata.statusCode;
                    identifierWrapper.statusMessage = verificationMetadata.statusMessage;
                    identifierWrapper.systemStatus = verificationMetadata.systemStatus;
                    // Note: verificationTimestamp (LastVerificationDate__c) is set in Apex to avoid timezone issues
                    
                    // Check if this identifier type requires verified status for save
                    // If configured and systemStatus is not "Verified", skip saving
                    const config = this.sortedConfigurations.find(c => c.Id === effectiveConfigId);
                    const identifierType = config?.IdentifierType;
                    const requiresVerified = ValidationUtils.requiresVerifiedForSave(identifierType);
                    const shouldSkipSave = requiresVerified && 
                                          verificationMetadata.status && 
                                          verificationMetadata.status !== 'Verified';
                    
                    if (!shouldSkipSave) {
                        // Add to save data if verification requirements are met
                        apexFormatData[effectiveConfigId] = identifierWrapper;
                    }
                    // Note: If shouldSkipSave is true, we skip adding this identifier to save data
                } else {
                    const requiresVerified = ValidationUtils.requiresVerifiedForSave(identifierType);
                    
                    if (!requiresVerified) {
                        // Add to save data if verification requirements are met
                    // Identifier not verified - default to "Unverified"
                    identifierWrapper.status = 'Unverified';
                apexFormatData[effectiveConfigId] = identifierWrapper;
                    }
                }
            }
        });
        
        return apexFormatData;
    }
    
    set identifiers(value) {
        if (!value) return;
        
        // Merge provided data with initialized data
        Object.keys(value).forEach(configId => {
            if (this.identifierData[configId]) {
                // Apply formatting to field values when loading
                const formattedData = this.applyFormattingToFields(configId, value[configId]);
                
                this.identifierData[configId] = {
                    ...this.identifierData[configId],
                    ...formattedData
                };
            }
        });
        
        // Trigger re-render
        this.identifierData = { ...this.identifierData };
    }
    
    // ========================================
    // API: Validate Identifier Data
    // ========================================
    
    /**
     * Validate identifier data and return validation status
     * This should be called by parent BEFORE getting the data
     * Returns: { isValid: boolean, hasData: boolean, message: string, errors: [] }
     */
    @api
    validate() {
        // Check if any identifier data has been entered
        const hasAnyData = this.hasAnyIdentifierData();
        
        // If no data entered, return info (not an error, just info)
        if (!hasAnyData) {
            return {
                isValid: true,
                hasData: false,
                message: 'No identifier data provided',
                errors: []
            };
        }
        
        // Has data - run validations
        // Separate demographics errors from field errors (demographics takes priority)
        const demographicsErrors = [];
        const fieldErrors = [];
        
        // Validate each configuration
        this.identifierConfigs.forEach(config => {
            const configId = config.Id;
            const configData = this.identifierData[configId] || {};
            const identifierType = (config.IdentifierType || '').toLowerCase();
            
            // Check if this config has any data (including selectedSubType)
            const hasSubTypeSelected = configData.selectedSubType && configData.selectedSubType.trim() !== '';
            const hasFieldData = Object.entries(configData).some(([key, value]) => {
                if (key === 'selectedSubType') return false;
                return value && value.trim && value.trim() !== '';
            });
            const hasConfigData = hasSubTypeSelected || hasFieldData;
            
            if (!hasConfigData) {
                return; // Skip if no data for this config
            }
            
            // Check demographics requirement (highest priority)
            if (ValidationUtils.requiresDemographics(identifierType) && !this.areDemographicsComplete(identifierType)) {
                demographicsErrors.push({
                    configId: configId,
                    identifierType: identifierType,
                    error: ValidationUtils.getDemographicsToastError(identifierType)
                });
                // Skip identifier field validation when demographics are missing
                // Only show demographics error, don't highlight identifier fields
                return;
            }
            
            // Perform cross-field validation
            const validationResult = this.validateCompleteIdentifier(configId);
            
            if (!validationResult.isValid) {
                fieldErrors.push({
                    configId: configId,
                    identifierType: identifierType,
                    error: validationResult.error
                });
            }
            
            // Check individual field validations
            // Skip if cross-field validation already failed to avoid duplicate error messages
            if (validationResult.isValid) {
                this.collectFieldValidationErrors(config, configId, identifierType, fieldErrors);
            }
        });
        
        // Combine errors with demographics first (priority)
        const validationErrors = [...demographicsErrors, ...fieldErrors];
        
        
        // Return validation result
        if (validationErrors.length > 0) {
            // Only highlight identifier fields when there are NO demographics errors
            // (i.e., when we're showing the generic identifier error, not demographics error)
            if (demographicsErrors.length === 0 && fieldErrors.length > 0) {
                this.applyFieldErrorsForHighlighting(fieldErrors);
            }
            
            const errorMessage = this.formatValidationErrors(validationErrors);
            this.logMessage(`Identifier validation failed: ${errorMessage}`, 'warn');
            return {
                isValid: false,
                hasData: true,
                message: errorMessage,
                errors: validationErrors
            };
        }
        
        this.logMessage('All identifier validations passed', 'debug');
        return {
            isValid: true,
            hasData: true,
            message: 'All validations passed',
            errors: []
        };
    }
    
    // ========================================
    // GETTER: Validated Identifier Data
    // ========================================
    
    @api
    get validatedIdentifiers() {
        // Check if all fields are empty
        const hasAnyData = this.hasAnyIdentifierData();
        
        // If no data entered, return success (identifiers are optional)
        if (!hasAnyData) {
            return {
                success: true,
                data: {},
                errors: [],
                message: 'No identifier data provided'
            };
        }
        
        // Run all validations
        // Separate demographics errors from field errors (demographics takes priority)
        const demographicsErrors = [];
        const fieldErrors = [];
        
        // Validate each configuration
        this.identifierConfigs.forEach(config => {
            const configId = config.Id;
            const configData = this.identifierData[configId] || {};
            const identifierType = (config.IdentifierType || '').toLowerCase();
            
            // Check if this config has any data (including selectedSubType)
            const hasSubTypeSelected = configData.selectedSubType && configData.selectedSubType.trim() !== '';
            const hasFieldData = Object.entries(configData).some(([key, value]) => {
                if (key === 'selectedSubType') return false;
                return value && value.trim && value.trim() !== '';
            });
            const hasConfigData = hasSubTypeSelected || hasFieldData;
            
            if (!hasConfigData) {
                return; // Skip if no data for this config
            }
            
            // Check demographics requirement (highest priority)
            if (ValidationUtils.requiresDemographics(identifierType) && !this.areDemographicsComplete(identifierType)) {
                demographicsErrors.push({
                    configId: configId,
                    identifierType: identifierType,
                    error: ValidationUtils.getDemographicsToastError(identifierType)
                });
                // Skip identifier field validation when demographics are missing
                // Only show demographics error, don't highlight identifier fields
                return;
            }
            
            // Perform cross-field validation
            const validationResult = this.validateCompleteIdentifier(configId);
            if (!validationResult.isValid) {
                fieldErrors.push({
                    configId: configId,
                    identifierType: identifierType,
                    error: validationResult.error
                });
            }
            
            // Check individual field validations
            // Skip if cross-field validation already failed to avoid duplicate error messages
            if (validationResult.isValid) {
                this.collectFieldValidationErrors(config, configId, identifierType, fieldErrors);
            }
        });
        
        // Combine errors with demographics first (priority)
        const validationErrors = [...demographicsErrors, ...fieldErrors];
        
        // If there are validation errors, show toast and return failure
        if (validationErrors.length > 0) {
            // Only highlight identifier fields when there are NO demographics errors
            // (i.e., when we're showing the generic identifier error, not demographics error)
            if (demographicsErrors.length === 0 && fieldErrors.length > 0) {
                this.applyFieldErrorsForHighlighting(fieldErrors);
            }
            
            const errorMessage = this.formatValidationErrors(validationErrors);
            this.logMessage(`Validated identifiers check failed: ${errorMessage}`, 'warn');
            
            return {
                success: false,
                data: null,
                errors: validationErrors,
                message: errorMessage
            };
        }
        
        // All validations passed, return the data in Apex-compatible format
        return {
            success: true,
            data: this.identifiers,  // Use getter to get properly formatted data with fieldValues wrapper
            errors: [],
            message: 'All validations passed'
        };
    }
    
    /**
     * Check if any identifier data has been entered
     */
    hasAnyIdentifierData() {
        
        const result = Object.values(this.identifierData).some(configData => {
            if (!configData) return false;
            
            
            // Check if selectedSubType is set (e.g., DVA type selected)
            if (configData.selectedSubType && configData.selectedSubType.trim() !== '') {
                return true;
            }
            
            // Check if any field value is set
            const hasFieldValue = Object.entries(configData).some(([key, value]) => {
                // Ignore selectedSubType in field value check (already checked above)
                if (key === 'selectedSubType') return false;
                const hasValue = value && value.trim && value.trim() !== '';
                // Return hasValue to indicate if this field has data
                return hasValue;
            });
            
            return hasFieldValue;
        });
        
        return result;
    }
    
    /**
     * Format validation errors for display
     * Note: This is used for logging; individual toasts are shown in parent component
     */
    formatValidationErrors(errors) {
        if (errors.length === 0) return '';
        
        // Format for logging purposes
        const errorMessages = errors.map((err, idx) => `${idx + 1}. ${err.error}`);
        return errorMessages.join('; ');
    }
    
    handleSubTypeChange(event) {
        const configId = event.target.dataset.configId;
        const selectedSubType = event.detail.value;
        
        const configIndex = this.identifierConfigs.findIndex(c => c.Id === configId);
        if (configIndex === -1) return;
        
        const config = this.identifierConfigs[configIndex];
        if (!config || !config.hasSubTypes) return;
        
        // Handle "-- None --" selection (reset)
        if (!selectedSubType || selectedSubType === '') {
            // Reset to initial state with first sub-type's fields
            const updatedConfigs = [...this.identifierConfigs];
            const firstSubTypeConfig = config.subTypeConfigs[0];
            
            updatedConfigs[configIndex] = {
                ...config,
                fields: firstSubTypeConfig?.fields || [],
                activeSubTypeConfigId: null,
                selectedSubType: ''
            };
            
            this.identifierConfigs = updatedConfigs;
            
            // Clear all data for this config
            const newConfigData = {};
            (firstSubTypeConfig?.fields || []).forEach(field => {
                newConfigData[field.Id] = '';
            });
            
            this.identifierData = {
                ...this.identifierData,
                [configId]: {
                    ...newConfigData,
                    selectedSubType: ''
                }
            };
            
            // Clear validation errors for this config
            const updatedErrors = { ...this.validationErrors };
            Object.keys(updatedErrors).forEach(key => {
                if (key.startsWith(configId + '-')) {
                    delete updatedErrors[key];
                }
            });
            this.validationErrors = updatedErrors;
            
            // Clear custom validity on sub-type combobox
            this.clearSubTypeError(configId);
            
            this.dispatchDataChangeEvent();
            return;
        }
        
        // Find the selected sub-type config
        const subTypeConfig = config.subTypeConfigs.find(sc => 
            sc.subType.toLowerCase() === selectedSubType.toLowerCase()
        );
        
        if (subTypeConfig) {
            // Update the configuration to use the selected sub-type's fields
            const updatedConfigs = [...this.identifierConfigs];
            updatedConfigs[configIndex] = {
                ...config,
                fields: subTypeConfig.fields || [],
                activeSubTypeConfigId: subTypeConfig.Id,
                selectedSubType: selectedSubType
            };
            
            this.identifierConfigs = updatedConfigs;
            
            // Clear existing data for this config and reinitialize with new fields
            const newConfigData = {};
            (subTypeConfig.fields || []).forEach(field => {
                newConfigData[field.Id] = '';
            });
            
            this.identifierData = {
                ...this.identifierData,
                [configId]: {
                    ...newConfigData,
                    selectedSubType: selectedSubType
                }
            };
            
            // Clear validation errors for this config
            const updatedErrors = { ...this.validationErrors };
            Object.keys(updatedErrors).forEach(key => {
                if (key.startsWith(configId + '-')) {
                    delete updatedErrors[key];
                }
            });
            this.validationErrors = updatedErrors;
            
            // Clear custom validity on sub-type combobox
            this.clearSubTypeError(configId);
            
            this.dispatchDataChangeEvent();
        }
    }
    
    async handleVerify(event) {
        const configId = event.target.dataset.configId;
        const config = this.identifierConfigs.find(c => c.Id === configId);
        
        if (!config) return;
        
        const identifierType = (config.IdentifierType || '').toLowerCase();
        const displayName = ValidationUtils.getIdentifierConfig(identifierType)?.displayName || identifierType;
        
        // Check demographics requirement
        if (ValidationUtils.requiresDemographics(identifierType) && !this.areDemographicsComplete(identifierType)) {
            const toastError = ValidationUtils.getDemographicsToastError(identifierType);
            this.logMessage(`${displayName} verification blocked: Demographics incomplete`, 'warn');
            this.showToast('Error', toastError, 'error');
            return;
        }
        
        // Validate identifier data before verification
        const validationResult = this.validateCompleteIdentifier(configId);
        if (!validationResult.isValid) {
            this.logMessage(`${displayName} verification blocked: ${validationResult.error}`, 'warn');
            this.showToast('Error', validationResult.error, 'error');
            
            // Force component re-render to show field-level errors
            // by triggering a reactive property update
            this.validationErrors = { ...this.validationErrors };
            
            return;
        }
        
        // Check if identifier data exists
        const configData = this.identifierData[configId];
        const hasData = Object.entries(configData || {}).some(([key, value]) => {
            if (key === 'selectedSubType') return false;
            return value && value.trim && value.trim() !== '';
        });
        
        if (!hasData) {
            this.logMessage(`${displayName} verification blocked: No data entered`, 'warn');
            const errorMessage = MANAGE_IDENTIFIER_MESSAGES.PLEASE_ENTER_IDENTIFIER_DETAILS_TO_VERIFY.replace('{0}', displayName);
            this.showToast('Error', errorMessage, 'error');
            
            // Trigger cross-field validation with empty data to get required field types
            // This ensures we only highlight truly required fields, not optional ones
            const validationConfig = ValidationUtils.getIdentifierConfig(identifierType);
            if (validationConfig && validationConfig.crossFieldValidation) {
                // Simulate having "some info" by providing an empty string for one field
                // This will trigger the cross-field validation to return missingFieldTypes
                const simulatedData = {};
                const fieldTypes = Object.keys(validationConfig.validation || {});
                if (fieldTypes.length > 0) {
                    simulatedData[fieldTypes[0]] = ' '; // Space to trigger hasAnyInfo
                }
                
                const crossFieldResult = validationConfig.crossFieldValidation(simulatedData);
                if (!crossFieldResult.isValid && crossFieldResult.missingFieldTypes) {
                    this.setMissingFieldErrors(config, crossFieldResult.missingFieldTypes, identifierType);
                }
            }
            
            return;
        }
        
        this.logMessage(`Starting ${displayName} verification`, 'info');
        
        this.isLoading = true;
        
        try {
            // Prepare PatientDetailsInput wrapper
            const patientDetailsInput = ValidationUtils.preparePatientDetailsInput(
                configId,
                this.identifierConfigs,
                this.identifierData,
                this.patientData,
                null
            );
            
            // Call Apex method
            const result = await verifyIdentifier({
                identifierName: config.IdentifierType,
                action: 'Verify',
                patientDetails: patientDetailsInput
            });
            
            if(result.isDuplicate) {
                this.isDuplicate = true;
                // Store duplicate notification with clickable link
                this.storeDuplicateResult(configId, result, identifierType);
            } else {
                this.isDuplicate = false;
                // Store verification result for display in UI
                this.storeVerificationResult(configId, result);
            }
            
            
            
            // Log results with appropriate level
            if (result && result.isSuccess) {
                const statusText = ResponseHelper.extractStatusText(result.responseData, identifierType) || 'Verification successful';
                await this.logMessage(`${displayName} verification successful: ${statusText}`, 'info');
            } else {
                const errorMessages = this.formatVerificationErrors(result);
                await this.logMessage(`${displayName} verification failed: ${errorMessages}`, 'warn');
            }
            
        } catch (error) {
            const errorMessage = error.body?.message || error.message || 'An error occurred during verification';
            
            // Store exception as error notification using new structure
            const exceptionResult = {
                isSuccess: false,
                errorData: {
                    timestamp: new Date().toISOString(),
                    statusCode: 500,
                    errorReason: errorMessage,
                    details: [{
                    code: 'EXCEPTION',
                    message: errorMessage
                }]
                }
            };
            this.storeVerificationResult(configId, exceptionResult);
            
            await this.logMessage(`${displayName} verification exception: ${errorMessage}`, 'error');
        } finally {

            this.isLoading = false;

            // Dispatch custom event to parent component to handle duplicate view
            this.dispatchEvent(new CustomEvent('duplicatecheck', {
                detail: {
                    identifierType: identifierType,
                    configId: configId,
                    duplicateData: this.isDuplicate
                },
                bubbles: true,
                composed: true
            }));
            
        }
    }

    async handleRetrieve(event) {
        const configId = event.target.dataset.configId;
        const config = this.identifierConfigs.find(c => c.Id === configId);
        
        // Exit early if config not found
        if (!config) {
            this.logMessage('Retrieve blocked: Config not found', 'warn');
            return;
        }
        // Prevent re-retrieval if already successfully retrieved (non-error response)
        const metadata = this.verifiedIdentifiersMetadata[configId];
        if (metadata && metadata.status && metadata.status !== 'Error') {
            const identifierType = (config.IdentifierType || '').toLowerCase();
            const displayName = ValidationUtils.getIdentifierConfig(identifierType)?.displayName || identifierType;
            this.logMessage(`${displayName} retrieval blocked: Already retrieved`, 'info');
            return;
        }
        
        try {
                
            const identifierType = (config.IdentifierType || '').toLowerCase();
            const displayName = ValidationUtils.getIdentifierConfig(identifierType)?.displayName || identifierType;

            // Check demographics requirement
            if (ValidationUtils.requiresDemographics(identifierType) && !this.areDemographicsComplete(identifierType)) {
                // const toastError = ValidationUtils.getDemographicsToastError(identifierType);
                this.logMessage(`${displayName} retrieval blocked: Demographics incomplete`, 'warn');
                this.showToast('Error', this.labels.insufficientDetailsForIHI , 'error');
                return;
            }

            // Check if all identifier fields are empty across all identifiers
            const hasAnyIdentifierValue = this.identifierConfigs.some(cfg => {
                const cfgData = this.identifierData[cfg.Id];
                if (!cfgData) return false;
                
                // Check if any field in this identifier has a non-empty value
                return Object.entries(cfgData).some(([key, value]) => {
                    if (key === 'selectedSubType') return false;
                    return value && value.trim && value.trim() !== '';
                });
            });

            if (!hasAnyIdentifierValue) {
                this.showToast('Error', this.labels.insufficientDetailsForIHI, 'error');
                this.logMessage(`${displayName} retrieval blocked: No identifier data entered`, 'warn');
                return;
            }

            // Validate format of all entered identifier fields
            let hasValidationError = false;
            const validationErrorMessages = [];
            
            for (const cfg of this.identifierConfigs) {
                const cfgData = this.identifierData[cfg.Id];
                if (!cfgData) continue;
                
                const identType = (cfg.IdentifierType || '').toLowerCase();
                
                // Check each field in this identifier
                for (const field of (cfg.fields || [])) {
                    const fieldValue = cfgData[field.Id];
                    if (!fieldValue || !fieldValue.trim || fieldValue.trim() === '') continue;
                    
                    const fieldName = (field.Identifier_Config_Field_Name || '').toLowerCase();
                    const mappedFieldType = ValidationUtils.mapFieldNameToType(identType, fieldName);
                    
                    if (mappedFieldType) {
                        const fieldValidation = ValidationUtils.validateField(identType, mappedFieldType, fieldValue);
                        if (!fieldValidation.isValid) {
                            hasValidationError = true;
                            const cfgDisplayName = ValidationUtils.getIdentifierConfig(identType)?.displayName || identType;
                            validationErrorMessages.push(`${cfgDisplayName} : ${fieldValidation.error}`);
                        }
                    }
                }
            }

            if (hasValidationError) {
                const errorMsg = validationErrorMessages.join('; ');
                this.showToast('Error', errorMsg, 'error');
                this.logMessage(`${displayName} retrieval blocked: Invalid field format - ${errorMsg}`, 'warn');
                return;
            }

            // Check if at least one identifier has a value and find it
            const identifierWithValue = this.identifierConfigs.find(cfg => {
                const cfgData = this.identifierData[cfg.Id];
                return cfgData && Object.entries(cfgData).some(([key, value]) => {
                    if (key === 'selectedSubType') return false;
                    return value && value.trim && value.trim() !== '';
                });
            });
            
            if (!identifierWithValue) {
                this.logMessage(`${displayName} retrieval blocked: No identifier data entered`, 'warn');
                return;
            }

            // Validate the identifier that has a value
            const validationResult = this.validateCompleteIdentifier(identifierWithValue.Id);
            if (!validationResult.isValid) {
                const identType = (identifierWithValue.IdentifierType || '').toLowerCase();
                const dispName = ValidationUtils.getIdentifierConfig(identType)?.displayName || identType;
                this.logMessage(`${dispName} retrieval blocked: ${validationResult.error}`, 'warn');
                return;
            }

            
            
            this.logMessage(`Starting ${displayName} verification`, 'info');
            
            this.isLoading = true;
    
            // Prepare PatientDetailsInput wrapper
            const patientDetailsInput = ValidationUtils.preparePatientDetailsInput(
                identifierWithValue.Id,
                this.identifierConfigs,
                this.identifierData,
                this.patientData,
                this.verifiedIdentifiersMetadata[configId]?.status || null
            );
            // Call Apex method
            const result = await verifyIdentifier({
                identifierName: config.IdentifierType,
                action: 'Retrieve',
                patientDetails: patientDetailsInput
            });

            this.isDuplicate = result.isDuplicate;
            if(result.isDuplicate && !result.isSuccess) {
                //this.isDuplicate = true;
                this.storeDuplicateResult(configId, result, identifierType);
            } else {
                //this.isDuplicate = false;
                // Store retrieval result for display in UI (scoped notifications)
                this.storeRegistrationResult(configId, result, identifierType);
            }
            
        } catch (error) {
            const errorMessage = error.body?.message || error.message || 'An error occurred during verification';
            const identifierType = (config?.IdentifierType || '').toLowerCase();
            const displayName = ValidationUtils.getIdentifierConfig(identifierType)?.displayName || identifierType;
            
            // Store exception as error notification using new structure
            const exceptionResult = {
                isSuccess: false,
                errorData: {
                    timestamp: new Date().toISOString(),
                    statusCode: 500,
                    errorReason: errorMessage,
                    details: [{
                    code: 'EXCEPTION',
                    message: errorMessage
                }]
                }
            };
            this.storeRegistrationResult(configId, exceptionResult, identifierType);
            
            await this.logMessage(`${displayName} retrieve exception: ${errorMessage}`, 'error');
        } finally {

            this.isLoading = false;
            const identifierType = (config.IdentifierType || '').toLowerCase();

            // Dispatch Custom event to parent component to handle duplicate check
            this.dispatchEvent(new CustomEvent('duplicatecheck', {
                detail: {
                    identifierType: identifierType,
                    configId: configId,
                    duplicateData: this.isDuplicate
                },
                bubbles: true,
                composed: true
            }));
        }
        
    }

    /**
     * Store verification result for display in UI
     * @param {string} configId - Identifier configuration ID
     * @param {object} result - VerificationResult from Apex
     */
    async storeRegistrationResult(configId, result, identifierTypeStr) {
        if (!result) return;
        
        const notifications = [];

        const identifierType = (identifierTypeStr || '').toLowerCase();
        const displayName = ValidationUtils.getIdentifierConfig(identifierType)?.displayName || identifierType;
        
        // Check if this is an error result (no statusCode or isSuccess = false)
        if (!result.isSuccess) {
            // Error notifications - create one for each error in serviceMessage
            if (result.errorData && result.errorData.details) {
                result.errorData.details.forEach(error => {
                    notifications.push({
                        template: 'warning',
                        message: error.code ? `[${error.code}] ${error.message}` : error.message,
                        iconSize: 'small'
                    });
                });
            }

            // Store metadata even for errors to disable fields
            this.verifiedIdentifiersMetadata = {
                ...this.verifiedIdentifiersMetadata,
                [configId]: {
                    status: 'Error',
                    statusCode: result.errorData?.statusCode,
                    statusMessage: result.errorData?.errorReason || 'Retrieval failed'
                }
            };
            
            const errorMessages = this.formatVerificationErrors(result);
            await this.logMessage(`${displayName} verification failed: ${errorMessages}`, 'warn');
        } else {
            let template = '';
            const statusCode = '200';
            let formattedMessage = '';
            
            // Store metadata for ALL successful responses
            // Status can be: "Verified", "Unverified", or "Provisional"
            // All statuses will make the field readonly
            if(result.isDuplicate) {
                // Store duplicate notification with clickable link
                this.storeDuplicateResult(configId, result, identifierType);
            } else {
                this.verifiedIdentifiersMetadata = {
                    ...this.verifiedIdentifiersMetadata,
                    [configId]: {
                        systemStatus: result.responseData.ihiStatus,
                        status: result.responseData.ihiRecordStatus
                    }
                };
            }
            // Populate identifierData with IHI details from responseData (for all status types)
            if (result.responseData.ihiNumber) {
                const config = this.identifierConfigs.find(c => c.Id === configId);
                if (config && config.fields) {
                    // Find the IHI Number field
                    const ihiNumberField = config.fields.find(f => 
                        (f.Name || f.Identifier_Config_Field_Name || '').toLowerCase().includes('ihi')
                    );
                    
                    if (ihiNumberField) {
                        // Update identifierData with the retrieved IHI number
                        // Apply formatting to IHI number based on display format
                        let ihiNumber = result.responseData.ihiNumber;
                        const displayFormat = ihiNumberField.Display_Format;
                        if (displayFormat && !displayFormat.includes('/')) {
                            ihiNumber = ValidationUtils.applyAutoFormat(ihiNumber, displayFormat);
                        }
                        
                        // Update identifierData with the formatted IHI number
                        this.identifierData = {
                            ...this.identifierData,
                            [configId]: {
                                ...this.identifierData[configId],
                                [ihiNumberField.Id]: ihiNumber
                            }
                        };
                    }
                }
            }

            // Determine notification type and message based on status
            if(result.responseData.ihiRecordStatus === 'Verified') {
                // Format message with status code prefix
                template = 'success';
                formattedMessage = `${statusCode}: ${this.labels.ihiVerified}`;
                await this.logMessage(`${displayName} ${this.labels.hasBeenVerifiedMsg}`, 'info');
            } else {
                // Unverified, Provisional, or other status - show warning
                template = 'warning';
                formattedMessage = this.labels.ihiNotVerifiedMsg;
                await this.logMessage(this.labels.ihiNotVerifiedMsg, 'info');
            }
            // Main notification
            notifications.push({
                template: template,
                message: formattedMessage,
                iconSize: 'small'
            });
        }
        
        // Update verification results - append to existing notifications instead of overriding
        this.verificationResults = {
            ...this.verificationResults,
            [configId]: [
                ...notifications,
                ...(this.verificationResults[configId] || [])
            ]
        };
    }
    
    /**
     * Store duplicate result for display in UI with clickable link
     * @param {string} configId - Identifier configuration ID
     * @param {object} result - VerificationResult from Apex with duplicate data
     * @param {string} identifierTypeStr - Identifier type string
     */
    storeDuplicateResult(configId, result, identifierTypeStr) {
        if (!result || !result.isDuplicate) return;
        
        const identifierType = (result.duplicateData?.identifierType || identifierTypeStr || '').toLowerCase();
        const displayName = ValidationUtils.getIdentifierConfig(identifierType)?.displayName || identifierType;
        
        const notifications = [];
        
        // Get duplicate message from identifier configuration
        const duplicateMessage = ValidationUtils.getErrorMessage(identifierType, 'duplicate') || 
            `${displayName} details match another patient record in the system. Please update the ${displayName} and try again, or`;
            
        const duplicateMsgForModal = ValidationUtils.getErrorMessageForDuplicateModal(identifierType, 'modalDuplicateErr') || 
        `${displayName} details match another patient record in the system. Please update the ${displayName} and try again.`;
        // Create notification with embedded link
        // The link will be handled by the parent component or a custom event
        notifications.push({
            template: 'error',
            message: duplicateMessage,
            actionLabel: 'View duplicate',
            actionType: 'view-duplicate',
            actionData: result.duplicateData,
            modalMessage: duplicateMsgForModal,
            iconSize: 'small'
        });
        
        // Store metadata to disable fields for duplicate result
        this.verifiedIdentifiersMetadata = {
            ...this.verifiedIdentifiersMetadata,
            [configId]: {
                systemStatus: result.responseData?.ihiStatus,
                status: result.responseData?.ihiRecordStatus,
                isDuplicate: true
            }
        };
        
        // Update verification results
        this.verificationResults = {
            ...this.verificationResults,
            [configId]: notifications
        };
        
        // Log duplicate detection
        this.logMessage(`${displayName} duplicate detected: ${duplicateMessage}`, 'warn');
        
    }
    
    /**
     * Format verification error messages from VerificationResult
     * @param {object} result - VerificationResult from Apex
     * @returns {string} Formatted error message
     */
    formatVerificationErrors(result) {
        if (!result) {
            return 'Unknown error occurred';
        }
        
        // Check for error data in new structure
        if (result.errorData) {
            // If error reason is available, use it
            if (result.errorData.errorReason) {
                return result.errorData.errorReason;
            }
        
            // If error details are available, format them
            if (result.errorData.details && Array.isArray(result.errorData.details) && result.errorData.details.length > 0) {
                const messages = result.errorData.details
                .filter(error => error && (error.message || error.code)) // Filter out null/undefined items
                .map(error => {
                    return error.code ? `[${error.code}] ${error.message || ''}` : (error.message || 'Unknown error');
                });
            
            if (messages.length > 0) {
                return messages.join('; ');
                }
            }
        }
        
        return 'Verification failed';
    }
    
    /**
     * Store verification result for display in UI
     * @param {string} configId - Identifier configuration ID
     * @param {object} result - VerificationResult from Apex
     */
    storeVerificationResult(configId, result) {
        if (!result) return;
        
        // Get identifier type for configuration-driven processing
        const config = this.identifierConfigs.find(c => c.Id === configId);
        const identifierType = config ? (config.IdentifierType || '').toLowerCase() : '';
        
        // Use ResponseHelper to process verification result
        const notifications = ResponseHelper.processVerificationResult(result, identifierType);
        
        // Update verification results
        this.verificationResults = {
            ...this.verificationResults,
            [configId]: notifications
        };
        
        // Use ResponseHelper to extract verification metadata
        const metadata = ResponseHelper.extractVerificationMetadata(result, identifierType);
        
        if (metadata) {
            this.verifiedIdentifiersMetadata = {
                ...this.verifiedIdentifiersMetadata,
                [configId]: metadata
            };
        }
    }
    
    /**
     * Clear verification result for a specific identifier
     * @param {string} configId - Identifier configuration ID
     */
    clearVerificationResult(configId) {
        const updatedResults = { ...this.verificationResults };
        delete updatedResults[configId];
        this.verificationResults = updatedResults;
        
        // Also clear verification metadata
        const updatedMetadata = { ...this.verifiedIdentifiersMetadata };
        delete updatedMetadata[configId];
        this.verifiedIdentifiersMetadata = updatedMetadata;
    }
    
    /**
     * @description Show re-verification notification below identifier fields
     * @param {string} identifierType - Type of identifier (e.g., 'medicare')
     */
    @api
    showReverificationNotification(identifierType) {
        if (!identifierType) return;
        
        // Find the configuration for this identifier type
        const config = this.identifierConfigs.find(c => 
            (c.IdentifierType || '').toLowerCase() === identifierType.toLowerCase()
        );
        
        if (!config) {
            return;
        }
        
        const configId = config.Id;
        
        // Get reverification message from ResponseHelper (configuration-driven)
        const message = ResponseHelper.getReverificationMessage(identifierType);
        
        // Add warning notification prompting user to re-verify
        const notification = {
            template: 'warning',
            message: message,
            iconSize: 'small'
        };
        
        // Update verification results with the re-verification notification
        this.verificationResults = {
            ...this.verificationResults,
            [configId]: [notification]
        };
    }
    
    /**
     * @description Update identifier field values and clear verification status (for Medicare OPV suggestions)
     * @param {string} identifierType - Type of identifier (e.g., 'medicare')
     * @param {Object} fieldUpdates - Object with field names and new values {number: 'xxx', irn: 'x'}
     */
    @api
    updateIdentifierFields(identifierType, fieldUpdates) {
        if (!identifierType || !fieldUpdates) {
            return;
        }
        
        // Find the configuration for this identifier type
        const config = this.identifierConfigs.find(c => 
            (c.IdentifierType || '').toLowerCase() === identifierType.toLowerCase()
        );
        
        if (!config) {
            return;
        }
        
        const configId = config.Id;
        
        // Update identifier data
        const updatedIdentifierData = { ...this.identifierData[configId] || {} };
        
        // Map field names to field IDs and update values
        if (!config.fields || config.fields.length === 0) {
            return;
        }
        
        config.fields.forEach(field => {
            const fieldName = (field.Identifier_Config_Field_Name || '').toLowerCase();
            
            // Check if we have an update for this field
            Object.keys(fieldUpdates).forEach(updateKey => {
                if (fieldName.includes(updateKey.toLowerCase())) {
                    const newValue = fieldUpdates[updateKey];
                    if (newValue !== null && newValue !== undefined) {
                        updatedIdentifierData[field.Id] = newValue;
                    }
                }
            });
        });
        
        // Update the identifierData reactively
        this.identifierData = {
            ...this.identifierData,
            [configId]: updatedIdentifierData
        };
        
        // Clear verification results and metadata for this identifier
        this.clearVerificationResult(configId);
    }
    
    validateField(configId, fieldId, value) {
        // Get field from sortedConfigurations (not identifierConfigs) to get effective lengths
        const sortedConfig = this.sortedConfigurations.find(c => c.Id === configId);
        if (!sortedConfig || !sortedConfig.fields) return;
        
        const field = sortedConfig.fields.find(f => f.Id === fieldId);
        if (!field) return;
        
        // Also get the raw config for identifier type
        const config = this.identifierConfigs.find(c => c.Id === configId);
        if (!config) return;
        
        const errorKey = `${configId}-${fieldId}`;
        let error = null;
        
        // Get identifier type for validation (Apex always provides IdentifierType)
        const identifierType = (config.IdentifierType || '').toLowerCase();
        const fieldName = field.Identifier_Config_Field_Name || '';
        
        // Try configuration-driven validation first
        const validationConfig = ValidationUtils.getIdentifierConfig(identifierType);
        if (validationConfig) {
            // Map field name to validation field type
            const fieldType = ValidationUtils.mapFieldNameToType(identifierType, fieldName);
            
            if (fieldType) {
                const result = ValidationUtils.validateField(identifierType, fieldType, value);
                if (!result.isValid) {
                    error = result.error;
                }
            }
        }
        
        // Fallback to basic validation if no specific validation found
        if (!error) {
            error = this.performBasicFieldValidation(field, value);
        }
        
        // Log validation errors at debug level for troubleshooting
        if (error) {
            this.logMessage(`Field validation error - ${identifierType}.${fieldName}: ${error}`, 'debug');
        }
        
        this.validationErrors = {
            ...this.validationErrors,
            [errorKey]: error
        };
    }
    
    performBasicFieldValidation(field, value) {
        if (field.Mandatory_Validation === true && (!value || value.trim() === '')) {
            return VALIDATION_MESSAGES.MANDATORY_FIELD_ERROR;
        }
        
        // For validation, use effective length (with format separators from sortedConfigurations)
        const effectiveMinLength = field.MinLength;
        const effectiveMaxLength = field.MaxLength;
        
        if (effectiveMinLength && value && value.length < effectiveMinLength) {
            return VALIDATION_MESSAGES.INVALID_FORMAT;
        }
        
        if (effectiveMaxLength && value && value.length > effectiveMaxLength) {
            return VALIDATION_MESSAGES.INVALID_FORMAT;
        }
        
        if (value) {
            const dataType = field.DataType ? field.DataType.toLowerCase() : '';
            
            if ((dataType === 'number' || dataType === 'numeric') && !ValidationUtils.isValidNumber(value)) {
                return `${field.Identifier_Config_Field_Name} must be a valid number`;
            } else if (dataType === 'date' && !ValidationUtils.isValidDate(value)) {
                return `${field.Identifier_Config_Field_Name} must be a valid date`;
            } else if (dataType === 'email' && !ValidationUtils.isValidEmail(value)) {
                return `${field.Identifier_Config_Field_Name} must be a valid email`;
            }
        }
        
        return null;
    }
    
    /**
     * Build column class name from numeric column size
     * Uses 12-column grid system (1-10 columns supported)
     * 
     * @param {number} columnSize - Numeric column size (1-10), or null/undefined for auto-sizing
     * @returns {string} - SLDS column class
     *   - If size provided: 'slds-col slds-size_{size}-of-12' (e.g., 'slds-col slds-size_3-of-12')
     *   - If not provided: 'slds-col' (auto-sizes based on content/layout)
     */
    buildColumnClass(columnSize) {
        // If no size specified or out of range (1-10), return base class for auto-sizing
        if (!columnSize || columnSize < 1 || columnSize > 10) {
            return 'slds-col';
        }
        
        // Return sized column class (columnSize is already an integer from Apex)
        return `slds-col slds-size_${columnSize}-of-12`;
    }
    
    /**
     * Apply formatting to loaded field values based on display format
     * Uses the existing auto-formatting logic from identifierValidationUtils.js
     * 
     * @param {string} configId - Configuration ID
     * @param {object} fieldData - Object with field values
     * @returns {object} - Field data with formatting applied
     */
    applyFormattingToFields(configId, fieldData) {
        if (!fieldData || !this.identifierConfigs) {
            return fieldData;
        }
        
        // Find the configuration for this identifier
        const config = this.identifierConfigs.find(c => c.Id === configId);
        if (!config) {
            return fieldData;
        }
        
        // Get all fields for this config (including sub-type fields)
        let allFields = config.fields || [];
        if (config.hasSubTypes && config.subTypeConfigs) {
            // Collect all fields from all sub-type configs
            config.subTypeConfigs.forEach(subTypeConfig => {
                if (subTypeConfig.fields) {
                    allFields = [...allFields, ...subTypeConfig.fields];
                }
            });
        }
        
        // Create a copy to avoid mutating input
        const formattedData = { ...fieldData };
        
        // Apply formatting to each field using existing ValidationUtils.applyAutoFormat
        Object.keys(formattedData).forEach(fieldId => {
            // Skip selectedSubType and other non-field properties
            if (fieldId === 'selectedSubType') {
                return;
            }
            
            const fieldValue = formattedData[fieldId];
            if (!fieldValue || typeof fieldValue !== 'string') {
                return;
            }
            
            // Find the field configuration
            const fieldConfig = allFields.find(f => f.Id === fieldId);
            if (!fieldConfig) {
                return;
            }
            
            // Apply display format if present (skip date formats with /)
            const displayFormat = fieldConfig.Display_Format;
            if (displayFormat && !displayFormat.includes('/')) {
                // Use existing ValidationUtils.applyAutoFormat (same logic as handleFieldInput)
                const formattedValue = ValidationUtils.applyAutoFormat(fieldValue, displayFormat);
                if (formattedValue !== fieldValue) {
                    formattedData[fieldId] = formattedValue;
                }
            }
        });
        
        return formattedData;
    }
    
    @api
    getIdentifierData() {
        return {
            data: this.identifierData,
            configurations: this.identifierConfigs,
            hasErrors: Object.values(this.validationErrors).some(error => error !== null)
        };
    }
    
    @api
    resetIdentifiers() {
        this.identifierData = {};
        this.validationErrors = {};
        this.verificationResults = {};
        this.verifiedIdentifiersMetadata = {};
        this.existingIdentifierIds = {};
        this.hasLoadedIdentifiers = false;
        this.shouldLoadIdentifiers = false;
        this.initializeIdentifierData();
        this.dispatchDataChangeEvent();
    }
    
    /**
     * Load existing identifier data for a patient (edit mode)
     * @param {string} patientId - The patient record ID
     * @returns {Promise<Object>} - Object with success status and message
     */
    @api
    async loadIdentifiers(patientId) {
        if (!patientId) {
            return {
                success: false,
                message: 'Patient ID is required'
            };
        }
        
        this.isLoading = true;
        
        try {
            // Call Apex method to get patient identifiers
            const result = await getPatientIdentifiers({ patientId });
            
            if (!result || Object.keys(result).length === 0) {
                this.logMessage('No existing identifiers found for patient', 'info');
                this.isLoading = false;
                return {
                    success: true,
                    message: 'No existing identifiers found'
                };
            }
            
            // Transform Apex response to match LWC identifiers setter format
            // Apex returns: { configId: { identifierId: '...', fieldValues: {...}, selectedSubType: '...', status: '...', ... } }
            // LWC expects: { configId: { fieldId: value, selectedSubType: '...' } }
            const transformedData = {};
            const verificationMetadata = {};
            const identifierIds = {};
            
            Object.keys(result).forEach(configId => {
                const identifierData = result[configId];
                
                // Store existing identifier record ID for updates
                if (identifierData.identifierId) {
                    identifierIds[configId] = identifierData.identifierId;
                }
                
                // Flatten the structure
                transformedData[configId] = {
                    ...identifierData.fieldValues
                };
                
                // Add selectedSubType if present
                if (identifierData.selectedSubType) {
                    transformedData[configId].selectedSubType = identifierData.selectedSubType;
                }
                
                // Store verification metadata if present
                if (identifierData.status || identifierData.statusCode || identifierData.statusMessage || 
                    identifierData.systemStatus || identifierData.lastVerificationDate || identifierData.lastSearchDate) {
                    verificationMetadata[configId] = {
                        status: identifierData.status || '',
                        statusCode: identifierData.statusCode || '',
                        statusMessage: identifierData.statusMessage || '',
                        systemStatus: identifierData.systemStatus || '',
                        lastVerificationDate: identifierData.lastVerificationDate || null,
                        lastSearchDate: identifierData.lastSearchDate || null
                    };
                }
            });
            
            // Populate identifier data directly (bypassing setter for loaded data)
            Object.keys(transformedData).forEach(configId => {
                // Always create/update the entry, even if it doesn't exist yet
                // This ensures DVA Gold, Orange, etc. are loaded even if not pre-initialized
                this.identifierData[configId] = {
                    ...(this.identifierData[configId] || {}),
                    ...transformedData[configId]
                };
            });
            
            // Trigger re-render
            this.identifierData = { ...this.identifierData };
            
            // Set activeSubTypeConfigId for loaded subtypes and remap identifier IDs
            const remappedIdentifierIds = {};
            const updatedConfigs = this.identifierConfigs.map(config => {
                const loadedData = transformedData[config.Id];
                if (loadedData && loadedData.selectedSubType && config.hasSubTypes) {
                    const subTypeConfig = config.subTypeConfigs?.find(sc => 
                        sc.subType.toLowerCase() === loadedData.selectedSubType.toLowerCase()
                    );
                    if (subTypeConfig) {
                        // Remap identifier ID to use subtype config ID as key
                        if (identifierIds[config.Id]) {
                            remappedIdentifierIds[subTypeConfig.Id] = identifierIds[config.Id];
                        }
                        // Return updated config with active subtype info
                        return {
                            ...config,
                            activeSubTypeConfigId: subTypeConfig.Id,
                            selectedSubType: loadedData.selectedSubType,
                            fields: subTypeConfig.fields || []
                        };
                    }
                } else if (identifierIds[config.Id]) {
                    // No subtype - use original mapping
                    remappedIdentifierIds[config.Id] = identifierIds[config.Id];
                }
                return config;
            });
            
            // Update configs array (triggers reactivity)
            this.identifierConfigs = updatedConfigs;
            
            // Store existing identifier IDs for edit mode
            this.existingIdentifierIds = remappedIdentifierIds;
            
            // Restore verification metadata (so it's preserved when saving)
            if (Object.keys(verificationMetadata).length > 0) {
                this.verifiedIdentifiersMetadata = {
                    ...this.verifiedIdentifiersMetadata,
                    ...verificationMetadata
                };
                this.logMessage(`Restored verification metadata for ${Object.keys(verificationMetadata).length} identifier(s)`, 'debug');
            }
            
            this.logMessage(`Loaded ${Object.keys(identifierIds).length} existing identifier record(s)`, 'debug');
            
            this.logMessage(`Loaded identifier data for ${Object.keys(result).length} identifier type(s)`, 'info');
            this.isLoading = false;
            
            return {
                success: true,
                message: 'Identifiers loaded successfully',
                count: Object.keys(result).length
            };
            
        } catch (error) {
            const errorMessage = error.body?.message || error.message || MANAGE_IDENTIFIER_MESSAGES.FAILED_TO_LOAD_IDENTIFIERS;
            this.logMessage(`Failed to load identifiers: ${errorMessage}`, 'error');
            this.showToast('Error', errorMessage, 'error');
            this.isLoading = false;
            
            return {
                success: false,
                message: errorMessage
            };
        }
    }
    
    @api
    hasIdentifierData() {
        return Object.values(this.identifierData).some(configData => 
            Object.values(configData || {}).some(value => value && value.trim() !== '')
        );
    }
    
    dispatchDataChangeEvent() {
        if (!import.meta.env.SSR) {
            this.dispatchEvent(new CustomEvent('identifierdatachange', {
                detail: this.getIdentifierData()
            }));
        }
    }
    
    /**
     * Map field name to field key for validation utils
     * Delegates to ValidationUtils to keep logic centralized
     * @param {string} fieldName - Field name from Salesforce
     * @param {string} identifierType - Identifier type
     * @returns {string} - Field key
     */
    getFieldKeyFromName(fieldName, identifierType) {
        return ValidationUtils.getFieldKeyFromName(fieldName, identifierType);
    }
    
    getFieldValue(configId, fieldId) {
        return this.identifierData[configId]?.[fieldId] || '';
    }
    
    getFieldError(configId, fieldId) {
        const errorKey = `${configId}-${fieldId}`;
        return this.validationErrors[errorKey];
    }
    
    hasFieldError(configId, fieldId) {
        const errorKey = `${configId}-${fieldId}`;
        const error = this.validationErrors[errorKey];
        return error !== null && error !== undefined;
    }
    
    showToast(title, message, variant) {
        if (!import.meta.env.SSR) {
            this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
        }
    }
    
    get hasConfigurations() {
        return this.identifierConfigs && this.identifierConfigs.length > 0;
    }
    
    get sortedConfigurations() {
        return [...this.identifierConfigs].sort((a, b) => 
            (a.DisplayOrder || 0) - (b.DisplayOrder || 0)
        ).map(config => {
            // Get verification results for this config
            const verificationNotifications = this.verificationResults[config.Id] || [];
            
            // Determine if this config has sub-types
            const hasSubTypes = Boolean(config.hasSubTypes && config.subTypeOptions?.length);
            
            // Get the selected sub-type from identifierData (for loaded/saved state)
            // Falls back to config.selectedSubType (for newly selected value)
            const identifierDataForConfig = this.identifierData[config.Id] || {};
            const selectedSubType = identifierDataForConfig.selectedSubType || config.selectedSubType;
            
            let currentFields = config.fields || [];
            
            // For configs with sub-types (like DVA), determine which fields to show
            if (hasSubTypes) {
                if (selectedSubType) {
                    // Sub-type is selected - show fields for that sub-type
                    const selectedSubTypeConfig = config.subTypeConfigs.find(sc => 
                        sc.subType.toLowerCase() === selectedSubType.toLowerCase()
                    );
                    
                    if (selectedSubTypeConfig) {
                        currentFields = selectedSubTypeConfig.fields || [];
                    }
                } else {
                    // No sub-type selected - show fields from first sub-type (common fields)
                    // This allows users to see and enter data, which will trigger validation
                    const firstSubTypeConfig = config.subTypeConfigs && config.subTypeConfigs[0];
                    if (firstSubTypeConfig) {
                        currentFields = firstSubTypeConfig.fields || [];
                    }
                }
            }
            
            // Determine the sub-type label (e.g., "DVA Type")
            const subTypeLabel = hasSubTypes ? `${config.IdentifierType} Type` : '';
            
            // Add a blank "-- None --" option to sub-type options for reset capability
            const subTypeOptionsWithNone = hasSubTypes && config.subTypeOptions 
                ? [{ label: '-- None --', value: '' }, ...config.subTypeOptions]
                : config.subTypeOptions;
            
            // Check if sub-type has an error
            const subTypeErrorKey = `${config.Id}-subtype`;
            const subTypeError = this.validationErrors[subTypeErrorKey];
            const hasSubTypeError = subTypeError !== null && subTypeError !== undefined;
            
            return {
                ...config,
                selectedSubType,
                hasSubTypes,
                subTypeLabel,
                subTypePlaceholder: 'Select Type',
                subTypeDropdownId: `subtype-${config.Id}`,
                subTypeOptions: subTypeOptionsWithNone,
                subTypeHasError: hasSubTypeError,
                subTypeErrorMessage: subTypeError,
                subTypeFormElementClass: hasSubTypeError ? 'slds-form-element slds-has-error' : 'slds-form-element',
                subTypeColumnClass: this.buildColumnClass(4),  // Picklists - 3 columns (25%)
                showActionButtons: Boolean(config.ValidateOnRegistration || config.RetrieveOnRegistration),
                buttonColumnClass: this.buildColumnClass(2),  // Buttons - 2 columns (16.67%, reserved)

                verificationNotifications,
                hasVerificationResults: verificationNotifications.length > 0,
                fields: currentFields.map(field => {
                    // Apex always returns standardized property names (Display_Format, Max_Length_Validation, etc.)
                    const displayFormat = field.Display_Format;
                    const baseMaxLength = field.Max_Length_Validation;
                    const baseMinLength = field.Min_Length_Validation;
                    const isMandatory = field.Mandatory_Validation === true;
                    
                    // If display format is defined, use format length as effective length
                    // Otherwise use base length from Salesforce config
                    const effectiveMaxLength = displayFormat ? displayFormat.length : baseMaxLength;
                    const effectiveMinLength = displayFormat ? displayFormat.length : baseMinLength;
                    
                    // Determine if field is a picklist
                    const isPicklist = field.DataType === 'Picklist' || field.DataType === 'picklist';
                    const isDateType = field.DataType === 'Date' || field.DataType === 'date';
                    
                    const hasError = this.hasFieldError(config.Id, field.Id);
                    const isDisabled = this.shouldDisableFields(config.Id);
                    
                    // For picklists, use disabled when Read_Only is true (combobox doesn't support readonly)
                    const isFieldDisabled = isDisabled || (isPicklist && field.Read_Only);
                    
                    const fieldValue = this.getFieldValue(config.Id, field.Id);
                    
                    // Build column class from numeric size or use default
                    const columnClass = this.buildColumnClass(field.Column_Size);
                    
                    return {
                        ...field,
                        value: fieldValue,
                        hasError: hasError,
                        errorMessage: this.getFieldError(config.Id, field.Id),
                        inputType: this.getInputType(field.DataType),
                        formElementClass: hasError ? 'slds-form-element slds-has-error' : 'slds-form-element',
                        inputClass: hasError ? 'slds-has-error' : '',
                        labelClass: isMandatory ? 'slds-form-element__label slds-required' : 'slds-form-element__label',
                        errorId: `error-${config.Id}-${field.Id}`,
                        isPicklist,
                        isDateType,
                        isDisabled: isFieldDisabled,
                        picklistOptions: isPicklist ? (field.picklistOptions || []) : [],
                        DisplayFormat: displayFormat,
                        MaxLength: effectiveMaxLength,
                        MinLength: effectiveMinLength,
                        MandatoryValidation: isMandatory,
                        Read_Only: field.Read_Only,
                        columnClass: columnClass  // Dynamic column size
                    };
                }).sort((a, b) => (a.Display_Order || 0) - (b.Display_Order || 0))
            };
        });
    }

    /**
     * Check if fields should be disabled based on verification/retrieval status
     * 
     * Fields are disabled when ALL of these conditions are met:
     * 1. Identifier type is configured to disable fields after retrieval (from ValidationUtils)
     * 2. Identifier has been verified/retrieved (has status in metadata)
     * 3. Status is not blank (ANY API response disables fields)
     * 
     * Once the API returns ANY response, the field becomes read-only to prevent modification after retrieval.
     * 
     * @param {string} configId - Identifier configuration ID
     * @returns {boolean} - True if fields should be disabled
     */
    shouldDisableFields(configId) {
        const metadata = this.verifiedIdentifiersMetadata[configId];
        
        // If no metadata or no status, fields are editable
        if (!metadata || !metadata.status) {
            return false;
        }
        
        // Get the config to check identifier type
        const config = this.identifierConfigs.find(c => c.Id === configId);
        if (!config) {
            return false;
        }
        
        const identifierType = (config.IdentifierType || '').toLowerCase();
        
        // Check if this identifier type should disable fields after retrieval
        // This uses the configuration from identifierValidationUtils.js
        if (!ValidationUtils.shouldDisableFieldsAfterRetrieval(identifierType)) {
            return false;
        }
        
        // Disable fields when status is not blank (ANY API response disables fields)
        // Possible status values: "Verified", "Unverified", "Provisional", "Error"
        return metadata.status.trim() !== '';
    }

    // Validate complete identifier data (cross-field validation)
    validateCompleteIdentifier(configId) {
        const config = this.identifierConfigs.find(c => c.Id === configId);
        if (!config) return { isValid: true, error: null };
        
        const identifierType = (config.IdentifierType || '').toLowerCase();
        const configData = this.identifierData[configId] || {};
        
        // Check if validation config exists for this type
        const validationConfig = ValidationUtils.getIdentifierConfig(identifierType);
        if (!validationConfig) {
            return { isValid: true, error: null };
        }
        
        // Map Salesforce field data to validation data structure
        const mappedData = {};
        
        // For configs with sub-types, get fields from the selected sub-type
        let fieldsToMap = config.fields || [];
        if (config.hasSubTypes && configData.selectedSubType) {
            const selectedSubTypeConfig = config.subTypeConfigs?.find(sc => 
                sc.subType.toLowerCase() === configData.selectedSubType.toLowerCase()
            );
            if (selectedSubTypeConfig && selectedSubTypeConfig.fields) {
                fieldsToMap = selectedSubTypeConfig.fields;
            }
        }
        
        // Map each field's data
        fieldsToMap.forEach(field => {
            const fieldName = field.Identifier_Config_Field_Name || '';
            const fieldType = ValidationUtils.mapFieldNameToType(identifierType, fieldName);
            if (fieldType) {
                mappedData[fieldType] = configData[field.Id] || '';
            }
        });
        
        // CRITICAL: For sub-type configs (like DVA), if a sub-type is selected,
        // we need to tell the validation that "some DVA info was provided" even if fields are empty
        // This ensures cross-field validation triggers properly
        if (config.hasSubTypes && configData.selectedSubType && configData.selectedSubType.trim() !== '') {
            // Add a marker to indicate sub-type was selected
            // This will make hasAnyInfo = true in cross-field validation
            mappedData._subTypeSelected = configData.selectedSubType;
        }
        
        // Perform cross-field validation
        const result = ValidationUtils.validateComplete(identifierType, mappedData);
        
        // If validation failed and missingFieldTypes are specified, set field-specific errors
        if (!result.isValid && result.missingFieldTypes && result.missingFieldTypes.length > 0) {
            this.setMissingFieldErrors(config, result.missingFieldTypes, identifierType);
        }
        
        // Special case: If error mentions "type must be selected", set sub-type error for UI display
        if (!result.isValid && result.error && result.error.toLowerCase().includes('type must be selected')) {
            const subTypeErrorKey = `${config.Id}-subtype`;
            this.validationErrors = {
                ...this.validationErrors,
                [subTypeErrorKey]: `${config.IdentifierType} Type is required`
            };
            // Note: Highlighting will be applied in renderedCallback
        }
        
        return result;
    }
    
    /**
     * Set field-specific validation errors for missing required fields
     * @param {object} config - Identifier configuration
     * @param {Array} missingFieldTypes - Array of missing field types (e.g., ['number', 'irn'])
     * @param {string} identifierType - Type of identifier
     */
    setMissingFieldErrors(config, missingFieldTypes, identifierType) {
        const updatedErrors = { ...this.validationErrors };
        
        // Get fields to check based on current configuration
        const fieldsToCheck = this.getFieldsToValidate(config, config.Id);
        
        // Set errors for missing fields
        fieldsToCheck.forEach(field => {
            const fieldName = field.Identifier_Config_Field_Name || '';
            const fieldType = ValidationUtils.mapFieldNameToType(identifierType, fieldName);
            
            // Check if this field type is in the missing fields list
            if (fieldType && missingFieldTypes.includes(fieldType)) {
                const errorKey = `${config.Id}-${field.Id}`;
                updatedErrors[errorKey] = `${fieldName} is required`;
            }
        });
        
        this.validationErrors = updatedErrors;
        // Field highlighting will happen in renderedCallback after component re-renders
    }
    
    // Get input type from ValidationUtils
    getInputType(dataType) {
        if (!dataType) return 'text';
        const mapping = ValidationUtils.getInputTypeMapping();
        return mapping[dataType.toLowerCase()] || 'text';
    }
    
    /**
     * Lifecycle hook - called after component renders
     * Used to apply custom validity to sub-type comboboxes
     */
    renderedCallback() {
        // Auto-load identifiers when conditions are met
        if (this.shouldLoadIdentifiers && 
            !this.hasLoadedIdentifiers && 
            this.identifierConfigs && 
            this.identifierConfigs.length > 0 &&
            this.patientData.recordId) {
            
            this.hasLoadedIdentifiers = true;
            this.shouldLoadIdentifiers = false;
            
            // Load identifiers asynchronously (don't await to avoid blocking render)
            this.loadIdentifiers(this.patientData.recordId)
                .catch(error => {
                    // Silently handle errors - this is an automatic background operation
                    this.logMessage(`Auto-load identifiers failed: ${error.message || error}`, 'warn');
                });
        }
        
        // Apply custom validity to sub-type dropdowns that have errors
        if (this.validationErrors && Object.keys(this.validationErrors).length > 0) {
            Object.keys(this.validationErrors).forEach(errorKey => {
                if (errorKey.endsWith('-subtype')) {
                    const configId = errorKey.replace('-subtype', '');
                    this.applySubTypeValidity(configId, true);
                }
            });
        }
    }
    
    /**
     * Apply or clear validity state on sub-type combobox
     * @param {string} configId - Configuration ID
     * @param {boolean} hasError - Whether to apply error state
     */
    applySubTypeValidity(configId, hasError) {
        const combobox = this.template.querySelector(`lightning-combobox[data-config-id="${configId}"]`);
        if (combobox) {
            if (hasError) {
                // Use a space character to trigger invalid state (red border)
                // but avoid showing browser's default validation tooltip
                combobox.setCustomValidity(' ');
            } else {
                combobox.setCustomValidity('');
            }
            combobox.reportValidity();
        }
    }
    
    /**
     * Clear sub-type error
     */
    clearSubTypeError(configId) {
        this.applySubTypeValidity(configId, false);
    }
    
    // ==================== Helper Methods ====================
    
    /**
     * Get fields to check for validation based on config type (regular or sub-type)
     * @param {object} config - Identifier configuration
     * @param {string} configId - Configuration ID
     * @returns {Array} - Array of fields to validate
     */
    getFieldsToValidate(config, configId) {
        let fieldsToCheck = config.fields || [];
        
        // For configs with sub-types, get fields based on selected sub-type
        if (config.hasSubTypes && config.subTypeConfigs && config.subTypeConfigs.length > 0) {
            const configData = this.identifierData[configId] || {};
            const selectedSubType = configData.selectedSubType;
            
            if (selectedSubType) {
                // Sub-type selected - check only its fields
                const selectedSubTypeConfig = config.subTypeConfigs.find(sc => 
                    sc.subType.toLowerCase() === selectedSubType.toLowerCase()
                );
                if (selectedSubTypeConfig && selectedSubTypeConfig.fields) {
                    fieldsToCheck = selectedSubTypeConfig.fields;
                }
            } else {
                // No sub-type selected - check all fields from all sub-types
                fieldsToCheck = [];
                config.subTypeConfigs.forEach(subTypeConfig => {
                    if (subTypeConfig.fields) {
                        fieldsToCheck = fieldsToCheck.concat(subTypeConfig.fields);
                    }
                });
                
                // Remove duplicates by field name (not ID, since IDs differ per sub-type)
                const uniqueFields = [];
                const fieldNames = new Set();
                fieldsToCheck.forEach(field => {
                    const fieldName = field.Identifier_Config_Field_Name;
                    if (fieldName && !fieldNames.has(fieldName)) {
                        fieldNames.add(fieldName);
                        uniqueFields.push(field);
                    }
                });
                fieldsToCheck = uniqueFields;
            }
        }
        
        return fieldsToCheck;
    }
    
    /**
     * Collect individual field validation errors and add to validationErrors array
     * @param {object} config - Identifier configuration
     * @param {string} configId - Configuration ID
     * @param {string} identifierType - Type of identifier
     * @param {Array} validationErrors - Array to push errors into
     */
    collectFieldValidationErrors(config, configId, identifierType, validationErrors) {
        const fieldsToCheck = this.getFieldsToValidate(config, configId);
        
        fieldsToCheck.forEach(field => {
            const fieldId = field.Id;
            const errorKey = `${configId}-${fieldId}`;
            
            if (this.validationErrors[errorKey]) {
                validationErrors.push({
                    configId: configId,
                    fieldId: fieldId,
                    fieldName: field.Identifier_Config_Field_Name,
                    identifierType: identifierType,
                    error: this.validationErrors[errorKey]
                });
            }
        });
    }
    
    /**
     * Apply field errors to reactive property for UI highlighting
     * @param {Array} fieldErrors - Array of field errors
     */
    applyFieldErrorsForHighlighting(fieldErrors) {
        if (!fieldErrors || fieldErrors.length === 0) return;
        
        const updatedErrors = { ...this.validationErrors };
        
        // Set each field error in the reactive property
        fieldErrors.forEach(err => {
            if (err.fieldId && err.error) {
                const errorKey = `${err.configId}-${err.fieldId}`;
                updatedErrors[errorKey] = err.error;
            }
        });
        
        // Update reactive property to trigger UI highlighting
        this.validationErrors = updatedErrors;
    }
}