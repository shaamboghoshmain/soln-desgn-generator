/**
 * addIdentifierForm.js
 * Simple modal popup with form fields
 */
import { LightningElement, api, wire } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin } from 'lightning/navigation';
import { publish, MessageContext } from 'lightning/messageService';
import REUSABLE_LIST_VIEW_REFRESH_REQUEST from '@salesforce/messageChannel/ReusableListViewRefreshRequest__c';
import getIdentifierTypes from '@salesforce/apex/AddIdentifierFormController.getIdentifierTypes';
import createIdentifier from '@salesforce/apex/AddIdentifierFormController.createIdentifier';

// Import custom labels
import LABEL_INVALID_LENGTH from '@salesforce/label/c.AddIdentifierInvalidLength';
import LABEL_INVALID_CHECKSUM from '@salesforce/label/c.AddIdentifierInvalidChecksum';
import LABEL_VALIDATION_ERROR from '@salesforce/label/c.AddIdentifierValidationError';
import LABEL_FIX_ERRORS_BELOW from '@salesforce/label/c.AddIdentifierFixErrorsBelow';
import LABEL_DUPLICATE_TYPE from '@salesforce/label/c.AddIdentifierDuplicateType';
import LABEL_DUPLICATE_VALUE from '@salesforce/label/c.AddIdentifierDuplicateValue';
import LABEL_DUPLICATE_IDENTIFIER from '@salesforce/label/c.AddIdentifierDuplicateIdentifier';
import LABEL_HPIO_RETIRED from '@salesforce/label/c.AddIdentifierHPIORetired';
import LABEL_HPIO_DEACTIVATED from '@salesforce/label/c.AddIdentifierHPIODeactivated';
import LABEL_HPIO_CONNECTION_ERROR from '@salesforce/label/c.AddIdentifierHPIOConnectionError';
import LABEL_HPIO_GENERIC_ERROR from '@salesforce/label/c.AddIdentifierHPIOGenericError';
import LABEL_IDN_CREATE_FAILED from '@salesforce/label/c.AddIdentifierCreateFailed';

export default class AddIdentifierForm extends NavigationMixin(LightningElement) {
    isOpen = false;
    @api parentRecordId; // Parent Account/Organization record ID
    showValidationError = false; // Flag to show validation error banner
    isLoading = false;
    
    // Form data
    formData = {
        parentRecordId: '',
        identifierType: '',
        identifierValue: ''
    };

    // Identifier Type picklist options (loaded from Apex)
    identifierTypeOptions = [];

    // Expose custom labels to template
    label = {
        validationError: LABEL_VALIDATION_ERROR,
        fixErrorsBelow: LABEL_FIX_ERRORS_BELOW,
        invalidLength: LABEL_INVALID_LENGTH,
        invalidChecksum: LABEL_INVALID_CHECKSUM,
        duplicateType: LABEL_DUPLICATE_TYPE,
        duplicateValue: LABEL_DUPLICATE_VALUE,
        duplicateIdentifier: LABEL_DUPLICATE_IDENTIFIER,
        hpioRetired: LABEL_HPIO_RETIRED,
        hpioDeactivated: LABEL_HPIO_DEACTIVATED,
        hpioConnectionError: LABEL_HPIO_CONNECTION_ERROR,
        hpioGenericError: LABEL_HPIO_GENERIC_ERROR,
        createFailed: LABEL_IDN_CREATE_FAILED
    };
    
    // Dynamic validation error message
    validationErrorMessage = this.label.validationError;

    // Wire MessageContext for LMS
    @wire(MessageContext) messageContext;

    /**
     * Wire to load Identifier Types from Apex controller
     * Returns HPI-O configuration for Organisation display object
     */
    @wire(getIdentifierTypes)
    wiredIdentifierTypes({ data, error }) {
        if (data) {
            // Build picklist options from IdentifierTypeOption wrapper
            // Use name as value since we need it for type checking in Apex
            this.identifierTypeOptions = data.map(option => ({
                label: option.name,
                value: option.name
            }));
        } else if (error) {
            this.showToast('Error', 'Failed to load identifier types', 'error');
        }
    }

    /**
     * Public method to open the modal and add a new identifier
     * @param {String} parentId - Optional parent record ID to pre-populate the Parent Record field
     */
    @api
    handleAddNewIdentifier(parentId) {
        this.isOpen = true;
        this.resetForm();
        
        // Pre-populate the Parent Record field if a parent record ID is provided
        if (parentId) {
            this.formData = {
                ...this.formData,
                parentRecordId: parentId
            };
        }
    }

    /**
     * Public method to close the modal
     */
    @api
    close() {
        this.isOpen = false;
        this.resetForm();
    }

    /**
     * Handle record picker change (Parent Record field)
     */
    handleRecordPickerChange(event) {
        const recordId = event.detail.recordId;
        this.formData = {
            ...this.formData,
            parentRecordId: recordId || ''
        };

        this.showValidationError = false;
        this.validationErrorMessage = this.label.validationError;
    }

    /**
     * Handle Identifier Type change
     */
    handleIdentifierTypeChange(event) {
        this.formData = {
            ...this.formData,
            identifierType: event.detail.value
        };

        // Clear custom validity when user changes the field
        const combobox = this.template.querySelector('lightning-combobox');
        if (combobox) {
            combobox.setCustomValidity('');
        }

        this.showValidationError = false;
        this.validationErrorMessage = this.label.validationError;
    }

    /**
     * Handle Identifier Value change
     */
    handleIdentifierValueChange(event) {
        this.formData = {
            ...this.formData,
            identifierValue: event.target.value
        };

        // Clear custom validity and validation error banner when user starts typing
        if (event.target && event.target.setCustomValidity) {
            event.target.setCustomValidity('');
        }

        this.showValidationError = false;
        this.validationErrorMessage = this.label.validationError;
    }

    /**
     * Handle form submit (prevent default)
     */
    handleFormSubmit(event) {
        event.preventDefault();
    }

    /**
     * Handle cancel button click
     */
    handleCancel() {
        this.close();
    }

    /**
     * Handle Add button click
     */
    async handleAdd() {
        // Validate form
        if (!this.validateForm()) {
            return;
        }

        this.isLoading = true;

        try {
            // Call Apex to create Identifier record with HPIO verification
            const result = await createIdentifier({
                parentRecordId: this.formData.parentRecordId,
                identifierType: this.formData.identifierType,
                identifierValue: this.formData.identifierValue
            });
            
            // Show success toast with the auto-number Name
            this.showToast('', 'Identifier "' + result.recordName + '" was created.', 'success');
            
            // Dispatch custom event for parent components to handle
            if (!import.meta.env.SSR) {
                this.dispatchEvent(new CustomEvent('success', {
                    detail: { recordId: result.recordId }
                }));
            }
            
            // Publish LMS message to refresh any list views showing identifiers
            if (this.messageContext) {
                publish(this.messageContext, REUSABLE_LIST_VIEW_REFRESH_REQUEST, { silent: true });
            }
            
            // Close modal
            this.close();
            
            // Navigate to the created Identifier record using the FlexiPage
            if (result.recordId) {
                this[NavigationMixin.Navigate]({
                    type: 'standard__recordPage',
                    attributes: {
                        recordId: result.recordId,
                        actionName: 'view',
                        pageName: 'IdentifierGeneralRecordPage'
                    }
                });
            }
            
        } catch (error) {
            const errorMessage = this.handleError(error);
            
            // Handle all errors with validation banner (includes duplicate and HPIO verification errors)
            this.showHPIOVerificationError(errorMessage);
        } finally {
            this.isLoading = false;
        }
    }

    /**
     * Show duplicate identifier errors on both Type and Value fields
     */
    showDuplicateFieldErrors() {
        // Set error on Identifier Type field
        const combobox = this.template.querySelector('lightning-combobox');
        if (combobox) {
            combobox.setCustomValidity(this.label.duplicateType);
            combobox.reportValidity();
        }

        // Set error on Identifier Value field
        const input = this.template.querySelector('lightning-input');
        if (input) {
            input.setCustomValidity(this.label.duplicateValue);
            input.reportValidity();
        }

        // Show validation error banner
        this.showValidationError = true;
        this.validationErrorMessage = this.label.validationError + ' ' + this.label.fixErrorsBelow;
    }

    /**
     * Validate form fields
     */
    validateForm() {
        let isValid = true;

        // Validate required fields
        const recordPicker = this.template.querySelector('lightning-record-picker');
        if (recordPicker && !this.formData.parentRecordId) {
            recordPicker.reportValidity();
            isValid = false;
        }

        const combobox = this.template.querySelector('lightning-combobox');
        if (combobox && !this.formData.identifierType) {
            combobox.reportValidity();
            isValid = false;
        } else if (combobox) {// Clear any previous validation errors
            combobox.setCustomValidity('');
            combobox.reportValidity();
        }

        const input = this.template.querySelector('lightning-input');
        if (input && !this.formData.identifierValue) {
            input.reportValidity();
            isValid = false;
        } else if (input) {// Clear any previous validation errors
            input.setCustomValidity('');
            input.reportValidity();
        }

        // Custom validation for Identifier Value format (16 numeric digits) and prefix (800362)
        if (this.formData.identifierValue && (!this.validateFormat() || !this.validatePrefix())) {
            const identifierInput = this.template.querySelector('lightning-input');
            if (identifierInput) {
                identifierInput.setCustomValidity(this.label.invalidLength);
                identifierInput.reportValidity();
            }
            isValid = false;
        }

        // Custom validation for Luhn algorithm (check digit)
        if (this.formData.identifierValue && this.validateFormat() && this.validatePrefix() && !this.validateCheckDigit()) {
            const identifierInput = this.template.querySelector('lightning-input');
            if (identifierInput) {
                identifierInput.setCustomValidity(this.label.invalidChecksum);
                identifierInput.reportValidity();
            }
            isValid = false;
        }

        // Clear custom validity if all validations pass
        if (isValid && this.formData.identifierValue) {
            const identifierInput = this.template.querySelector('lightning-input');
            if (identifierInput) {
                identifierInput.setCustomValidity('');
            }
        }

        // Show or hide validation error banner based on validation result
        this.showValidationError = !isValid;
        if (this.showValidationError) {
            this.validationErrorMessage = this.label.validationError + ' ' + this.label.fixErrorsBelow;
        }

        return isValid;
    }

    /**
     * Validate format: Check if Identifier Value is exactly 16 numeric digits
     * @returns {boolean} True if valid format, false otherwise
     */
    validateFormat() {
        const value = this.formData.identifierValue;
        
        if (!value) {
            return false;
        }

        // Check if exactly 16 digits
        if (value.length !== 16) {
            return false;
        }

        // Check if all characters are numeric
        const numericPattern = /^\d{16}$/;
        return numericPattern.test(value);
    }

    /**
     * Validate prefix: Verify 800362 prefix
     * @returns {boolean} True if valid prefix, false otherwise
     */
    validatePrefix() {
        const value = this.formData.identifierValue;
        
        if (!value) {
            return false;
        }

        // Check if starts with 800362
        return value.startsWith('800362');
    }

    /**
     * Validate check digit using Luhn algorithm (Mod 10)
     * @returns {boolean} True if valid checksum, false otherwise
     */
    validateCheckDigit() {
        const value = this.formData.identifierValue;
        
        if (!value || value.length !== 16) {
            return false;
        }

        let sum = 0;
        let shouldDouble = false;

        // Loop through values starting from the rightmost digit
        for (let i = value.length - 1; i >= 0; i--) {
            let digit = parseInt(value.charAt(i), 10);

            if (shouldDouble) {
                digit *= 2;
                if (digit > 9) {
                    digit -= 9;
                }
            }

            sum += digit;
            shouldDouble = !shouldDouble;
        }

        return (sum % 10) === 0;
    }

    /**
     * Handles errors by extracting meaningful error messages from various error formats
     * @param {Object} error - The error object from the Apex controller or HTTP request
     * @param {Object} [error.body] - Error body containing detailed error information
     * @param {string} [error.body.message] - Primary error message
     * @param {Array} [error.body.pageErrors] - Array of page-level errors
     * @param {Object} [error.body.fieldErrors] - Object containing field-specific errors
     * @param {string} [error.message] - Fallback error message
     * @returns {string} - The formatted error message
     */
    handleError(error) {
        let errorMessage = '';
        
        if (error && error.body) {
            if (error.body.message) {
                errorMessage = error.body.message;
            } else if (error.body.pageErrors && error.body.pageErrors.length > 0) {
                errorMessage = error.body.pageErrors[0].message;
            } else if (error.body.fieldErrors) {
                const fieldErrorMessages = [];
                Object.keys(error.body.fieldErrors).forEach(field => {
                    error.body.fieldErrors[field].forEach(fieldError => {
                        fieldErrorMessages.push(fieldError.message);
                    });
                });
                if (fieldErrorMessages.length > 0) {
                    errorMessage = fieldErrorMessages.join(', ');
                }
            }
        } else if (error && error.message) {
            errorMessage = error.message;
        } else {
            errorMessage = 'An unexpected error occurred.';
        }

        return errorMessage;
    }

    /**
     * Show HPIO verification error with validation banner
     * Handles all error types: duplicate, HPIO verification, and generic errors
     */
    showHPIOVerificationError(errorMessage) {
        // Parse the error from the message and display appropriate custom label
        let customErrorMessage = '';
        // Check if error message matches custom label values
        // Check if this is a duplicate identifier error using the controller's custom label
        if (errorMessage.includes(this.label.duplicateIdentifier)) {
            // Show inline field errors for duplicates
            this.showDuplicateFieldErrors();
            return;
        } else if (errorMessage.includes(this.label.hpioRetired)) {
            customErrorMessage = this.label.hpioRetired;
        } else if (errorMessage.includes(this.label.hpioDeactivated)) {
            customErrorMessage = this.label.hpioDeactivated;
        } else if (errorMessage.includes(this.label.hpioConnectionError)) {
            customErrorMessage = this.label.hpioConnectionError;
        } else if (errorMessage.includes(this.label.createFailed)) {
            // Check if there's a meaningful message after the prefix
            const messageAfterPrefix = errorMessage.substring(this.label.createFailed.length + 1).trim();
            if (messageAfterPrefix.length > 0) {
                customErrorMessage = errorMessage;
            } else {
                // Fall back to generic error when no detailed message is present
                customErrorMessage = this.label.hpioGenericError;
            }
        } else if (errorMessage.includes('HPIO_VERIFICATION_API_ERROR:')) {
            // Extract the API error message after the colon
            const apiError = errorMessage.substring(errorMessage.indexOf('HPIO_VERIFICATION_API_ERROR:') + 29).trim();
            customErrorMessage = apiError;
        } else {
            // invalid length, invalid checksum, invalid parent record are handled in the front end
            // so we will just show the generic error message if this ever comes from the backend
            customErrorMessage = this.label.hpioGenericError;
        }
        
        this.validationErrorMessage = this.label.validationError + ' ' + customErrorMessage;
        this.showValidationError = true;
    }

    /**
     * Reset form to initial state
     */
    resetForm() {
        this.formData = {
            parentRecordId: '',
            identifierType: '',
            identifierValue: ''
        };
        this.showValidationError = false;
        this.validationErrorMessage = this.label.validationError;
    }

    /**
     * Show toast notification
     */
    showToast(title, message, variant) {
        if (!import.meta.env.SSR) {
            this.dispatchEvent(new ShowToastEvent({
                title,
                message,
                variant
            }));
        }
    }
}