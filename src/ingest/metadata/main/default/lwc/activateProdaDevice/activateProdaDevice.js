/**
 * @description LWC component for PRODA device activation
 * @author Telstra Health
 * @date 2024
 */
import { LightningElement, api } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin } from 'lightning/navigation';
import activateDevice from '@salesforce/apex/ActivateProdaDeviceController.activateDevice';

export default class ActivateProdaDevice extends NavigationMixin(LightningElement) {

    // API properties for reusability
    @api parentRecordId = '';
    showModal = false;
    @api modalTitle = 'New Device';
    @api buttonLabel = 'Add New Device';
    @api buttonVariant = 'brand';
    @api modalSubmitButtonLabel = 'Add';
    @api modalSubmitButtonTitle = 'Add Device';
    @api showButton = false;

    // Reactive properties
    isLoading = false;
    errorMessage = '';
    formData = {
        parentRecordId: '',
        raNumber: '',
        idValue: '',
        activationCode: ''
    };

    /**
     * @description Component lifecycle hook that initializes the component with parentRecordId if provided.
     *              This method is called when the component is inserted into the DOM and sets up
     *              the initial form data with the parent record ID for device activation.
     */
    connectedCallback() {
        if (this.parentRecordId) {
            this.formData.parentRecordId = this.parentRecordId;
        }
    }

    /**
     * @description Handles the click event for the "Add New Device" button.
     *              Opens the modal dialog and resets the form to its initial state.
     */
    @api
    handleAddNewDevice() {
        this.showModal = true;
        this.resetForm();
    }

    /**
     * @description Handles the click event for the modal close button (X icon).
     *              Delegates to the closeModal method to close the modal and reset form state.
     */
    handleCloseModal() {
        this.closeModal();
    }

    /**
     * @description Handles the click event for the Cancel button in the modal footer.
     *              Delegates to the closeModal method to close the modal and reset form state.
     */
    handleCancel() {
        this.closeModal();
    }

    /**
     * @description Closes the modal dialog and resets the form to its initial state.
     *              This method is called by both close and cancel actions to ensure
     *              consistent cleanup behavior.
     */
    closeModal() {
        this.showModal = false;
        this.resetForm();
    }

    /**
     * @description Resets the form data to its initial state and clears the record picker selection.
     *              This method is called when opening the modal or closing it to ensure
     *              a clean state for each new device activation attempt.
     */
    resetForm() {
        this.formData = {
            parentRecordId: this.parentRecordId || '',
            raNumber: '',
            idValue: '',
            activationCode: ''
        };
        
        // Clear error message
        this.errorMessage = '';
        
        // Reset the record picker
        const recordPicker = this.template.querySelector('lightning-record-picker');
        if (recordPicker) {
            recordPicker.clearSelection();
        }
    }

    /**
     * @description Displays a toast notification with the specified parameters.
     *              Includes a safety check for server-side rendering (SSR) environments.
     * @param {string} title - The title displayed in the toast notification
     * @param {string} message - The message content of the toast notification
     * @param {string} variant - The visual variant of the toast (success, error, warning, info)
     */
    showToast(title, message, variant = 'info') {
        // Check if we're in a browser environment (not SSR)
        if (typeof window !== 'undefined' && this.dispatchEvent) {
            this.dispatchEvent(
                new ShowToastEvent({
                    title: title,
                    message: message,
                    variant: variant
                })
            );
        }
    }

    /**
     * @description Handles input field changes and updates the form data accordingly.
     *              Also clears validation errors for the current field if it becomes valid.
     * @param {Event} event - The input change event containing field name and value
     */
    handleInputChange(event) {
        const fieldName = event.target.dataset.field || event.target.name;
        const value = event.target.value;
        
        this.formData = {
            ...this.formData,
            [fieldName]: value
        };

        // Clear error message when user starts typing
        this.errorMessage = '';

        // Clear validation errors only for the current field if it has an error
        if (event.target.checkValidity && event.target.checkValidity()) {
            event.target.reportValidity();
        }
    }

    /**
     * @description Handles changes to the record picker (Account selection) and updates
     *              the parentRecordId in the form data. Also clears validation errors
     *              for the current field if it becomes valid.
     * @param {Event} event - The record picker change event containing the selected record ID
     */
    handleRecordPickerChange(event) {
        const recordId = event.detail.recordId;
        
        this.formData = {
            ...this.formData,
            parentRecordId: recordId || ''
        };

        // Clear error message when user selects a record
        this.errorMessage = '';

        // Clear validation errors only for the current field if it has an error
        if (event.target.checkValidity && event.target.checkValidity()) {
            event.target.reportValidity();
        }
    }

    /**
     * @description Handles form submission by preventing the default browser form submission
     *              and delegating to the handleAdd method for custom validation and processing.
     * @param {Event} event - The form submit event to be prevented
     */
    handleFormSubmit(event) {
        event.preventDefault();
        this.handleAdd();
    }

    /**
     * @description Handles the Add button click event by validating the form and submitting
     *              the device activation request to the Apex controller. Manages loading state
     *              and delegates success/error handling to appropriate methods.
     */
    handleAdd() {
        // Clear any previous error message
        this.errorMessage = '';
        
        // Validate required fields
        if (!this.validateForm()) {
            this.errorMessage = 'We couldn\'t add this device. Please fix the errors below.';
            return;
        }

        this.isLoading = true;

        // Call Apex method to activate device
        activateDevice({
            parentRecordId: this.formData.parentRecordId,
            raNumber: this.formData.raNumber,
            idValue: this.formData.idValue,
            activationCode: this.formData.activationCode
        })
        .then(result => {
            this.handleSuccess(result);
        })
        .catch(error => {
            this.handleError(error);
        })
        .finally(() => {
            this.isLoading = false;
        });
    }

    /**
     * @description Validates all form fields to ensure required data is present and valid.
     *              Performs client-side validation for required fields and custom business rules.
     * @returns {boolean} True if all form fields are valid, false otherwise
     */
    validateForm() {
        // Get all required lightning-input fields using data-required attribute
        const requiredInputs = this.template.querySelectorAll('lightning-input[data-required="true"]');
        let isValid = true;
        requiredInputs.forEach(input => {
            const value = input.value;
            if (!value || value.trim() === '') {
                input.reportValidity();
                isValid = false;
            }
        });

        // Check record picker using data-required attribute
        const recordPicker = this.template.querySelector('lightning-record-picker[data-required="true"]');
        if (recordPicker && (!this.formData.parentRecordId || this.formData.parentRecordId.trim() === '')) {
            recordPicker.reportValidity();
            isValid = false;
        }

        // Custom validation for activation code length
        if ((this.formData.activationCode || '').length > 40) {
            const activationCodeInput = this.template.querySelector('lightning-input[data-id="activationCode"]');
            if (activationCodeInput) {
                activationCodeInput.setCustomValidity('Device Activation Code cannot exceed 40 characters.');
                activationCodeInput.reportValidity();
            }
            isValid = false;
        }

        return isValid;
    }

    /**
     * @description Handles successful device activation by displaying a success toast,
     *              closing the modal, dispatching a custom event, and navigating to the created Identifier record.
     * @param {Object} result - The success result object from the Apex controller
     * @param {string} result.message - Success message to display
     * @param {string} result.identifierId - ID of the created Identifier record
     */
    handleSuccess(result) {
        // Show success toast
        this.showToast('Success', result.message || 'PRODA device activated successfully.', 'success');

        // Dispatch custom event for parent components to handle
        if (typeof window !== 'undefined' && this.dispatchEvent) {
            this.dispatchEvent(new CustomEvent('deviceactivated', {detail: {identifierId: result.identifierId}}));
        }

        // Close modal
        this.closeModal();

        // Navigate to the identifierId record
        if (result.identifierId) {
            // In Salesforce console, open the record in a new subtab
            this[NavigationMixin.Navigate](
                {
                    type: 'standard__recordPage',
                    attributes: {
                        recordId: result.identifierId,
                        actionName: 'view'
                    }
                },
                {
                    // Open in a new subtab (console navigation)
                    target: '_blank'
                }
            );
        }
    }

    /**
     * @description Handles errors during device activation by extracting meaningful error messages
     *              from various error formats and displaying them to the user via error message display.
     * @param {Object} error - The error object from the Apex controller or HTTP request
     * @param {Object} [error.body] - Error body containing detailed error information
     * @param {string} [error.body.message] - Primary error message
     * @param {Array} [error.body.pageErrors] - Array of page-level errors
     * @param {Object} [error.body.fieldErrors] - Object containing field-specific errors
     * @param {string} [error.message] - Fallback error message
     */
    handleError(error) {
        let errorMessage = 'We couldn\'t add this device. ';
        
        if (error && error.body) {
            if (error.body.message) {
                errorMessage += error.body.message;
            } else if (error.body.pageErrors && error.body.pageErrors.length > 0) {
                errorMessage += error.body.pageErrors[0].message;
            } else if (error.body.fieldErrors) {
                const fieldErrorMessages = [];
                Object.keys(error.body.fieldErrors).forEach(field => {
                    error.body.fieldErrors[field].forEach(fieldError => {
                        fieldErrorMessages.push(fieldError.message);
                    });
                });
                if (fieldErrorMessages.length > 0) {
                    errorMessage += fieldErrorMessages.join(', ');
                }
            }
        } else if (error && error.message) {
            errorMessage += error.message;
        }

        // Set error message to display in the error message display
        this.errorMessage = errorMessage;
    }

    /**
     * @description Computed property that determines if the submit button should be disabled.
     *              The button is disabled when loading or when activation code is empty.
     * @returns {boolean} True if button should be disabled, false otherwise
     */
    get isSubmitButtonDisabled() {
        return this.isLoading || !this.formData.activationCode || this.formData.activationCode.trim() === '';
    }
}