/**
 * @description Lightning Web Component for updating Professional Identifiers (AHPRA and HPI-I)
 * 
 * This component provides two validation modes:
 * 1. Lookup with AHPRA - Retrieves HPI-I number using AHPRA registration number
 * 2. Use HPI-I - Validates HPI-I number directly
 * 
 * Both modes interact with the HI Service through Apex controllers to validate
 * identifier formats and retrieve/verify professional identifier information.
 * 
 * Key Features:
 * - Dynamic regex validation from Apex
 * - Real-time format validation
 * - HI Service integration for identifier verification
 * - Provider status display (Active, Retired, Deactivated)
 * - Service message handling (errors and warnings)
 * - Nebula Logger integration for debugging
 */
import { LightningElement, api, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { createLogger } from 'nebula/logger';
import upsertIdentifiers from '@salesforce/apex/UpdateProfessionalIDController.upsertIdentifiers';
import findHPII from '@salesforce/apex/UpdateProfessionalIDController.findHPII';
import getRegexeValues from '@salesforce/apex/HIServiceCommon.getRegexeValues';

// Import custom labels 
import APHRA_OR_VALIDATED_HPII_REQUIRED from '@salesforce/label/c.ErrorAHPRAorValidateHPIIRequired';
import AHPRA_OR_HPII_Required from '@salesforce/label/c.AHPRAorValidatedHPIIRequired';
import ERROR_UPDATING_PROFESSIONAL_IDENTIFIERS from '@salesforce/label/c.ErrorUpdatingProfessionalIdentifiers';
import ERROR_INVALID_AHPRA from '@salesforce/label/c.ErrorInvalidAHPRANumber';
import ERROR_INVALID_HPII from '@salesforce/label/c.ErrorInvalidHPIINumber';
import ERROR_RETRIEVING_HPII from '@salesforce/label/c.ErrorRetrievingHPII';
import ERROR_VALIDATE_HPII_BEFORE_SAVING from '@salesforce/label/c.ErrorValidateHPIIBeforeSaving';
import LABEL_HPII_VALIDATION from '@salesforce/label/c.LabelHPIIValidation';
import LABEL_AHPRA from '@salesforce/label/c.LabelAHPRA';
import LABEL_ENTER_AHPRA from '@salesforce/label/c.LabelEnterAHPRA';
import LABEL_RETRIEVE_HPII from '@salesforce/label/c.LabelRetrieveHPII';
import LABEL_HPII from '@salesforce/label/c.LabelHPII';
import LABEL_ENTER_HPII from '@salesforce/label/c.LabelEnterHPII';
import LABEL_VALIDATE from '@salesforce/label/c.LabelValidate';
import LABEL_STATUS from '@salesforce/label/c.LabelStatus';
import LABEL_SAVE from '@salesforce/label/c.LabelSave';
import LABEL_CANCEL from '@salesforce/label/c.LabelCancel';
import LABEL_LOOKUP_WITH_AHPRA from '@salesforce/label/c.LabelLookupWithAHPRA';
import LABEL_USE_HPII from '@salesforce/label/c.LabelUseHPII';
import LOADING from '@salesforce/label/c.Loading';
import HELPTEXT_AHPRA from '@salesforce/label/c.HelpTextAHPRA';
import HELPTEXT_HPII from '@salesforce/label/c.HelpTextHPII';
import MESSAGE_VALIDITY_HPII from '@salesforce/label/c.MessageValidityHPII';
import MESSAGE_VALIDITATION_SUCCESS_HPII_IS from '@salesforce/label/c.MessageValidationSuccessHPIIis';
import MESSAGE_VALIDITATION_SUCCESS_HPII_HAS from '@salesforce/label/c.MessageValidationSuccessHPIIHas';
import MESSAGE_PROFESSIONAL_IDENTIFIERS_UPDATED from '@salesforce/label/c.MessageProfessionalIdentifiersUpdated';

export default class UpdateProfessionalIdentifier extends NavigationMixin(LightningElement) {

    // Expose the custom label to the template
    label = {
        LABEL_HPII_VALIDATION,
        LABEL_AHPRA,
        LABEL_ENTER_AHPRA,
        LABEL_RETRIEVE_HPII,
        LABEL_HPII,
        LABEL_ENTER_HPII,
        LABEL_VALIDATE,
        LABEL_STATUS,
        LABEL_SAVE,
        LABEL_CANCEL,
        LOADING,
        HELPTEXT_AHPRA,
        HELPTEXT_HPII
    };

    // PUBLIC API PROPERTIES
    @api recordId;                                   // Healthcare Provider record ID passed from parent component
    showAHPRASection = true;                         // Boolean to render AHPRA Retrieve section. True by default.
    showHPIISection = false;                         // Boolean to render HPI-I validation section. False by default.
    errorMessage = '';                               // Error message to be captured during Exception for Nebula 
    errorMessageMidSection = '';                     // Error message holder for warning/info in the middle section
    hasMidSectionMessage = false;                    // Boolean to check if there is an error/warning/info in the middle section
    hpiiNumber = '';                                 // Retrieved HPI-I number from validation
    hpiiStatus = '';                                 // Holds 'Active', 'Deactivated', or 'Retired'
    statusIconName = '';                             // Dynamic icon name holder for the HPI-I Status
    statusIconVariant = '';                          // Dynamic icon variant holder for the HPI-I Status (success, info, error)
    hpiiResponseStatus = '';                         // Status type for response message styling
    hpiiResponseMessage = '';                        // Dynamic message based on HPI-I Status
    hasResponseMessage = false;                      // Boolean to check if there is a response message
    computedIconClasses = 'slds-var-m-right_x-small' // Dynamic class holder for the icons representing HPI-I Status
    isLoading = false;                               // Boolean to render spinner conditionally
    serviceMessages = [];                            // Array to hold service messages from HI Service
    hasServiceMessages = false;                      // Boolean to check if there are service messages

    // PRIVATE PROPERTIES
    ahpraValue = '';                                 // AHPRA input value from user
    hpiiValue = '';                                  // HPI-I input value from user
    isAHPRAInputValidated = false;                   // Boolean to check if AHPRA format is valid
    isHPIIInputValidated = false;                    // Boolean to check if HPI-I format is valid
    selectedHpiiOption = 'lookupAHPRA';              // HPI-I Validation radio button - Chosen value ('lookupAHPRA' or 'useHPII')
    isHPIIValidated = false;                         // Boolean to check if HPI-I is validated using HI Service
    regexAHPRA;                                      // Regex pattern for AHPRA validation
    regexHPII;                                       // Regex pattern for HPI-I validation
    

    /**
     * Getter for radio button options displayed in the UI
     * Returns array of validation options: Lookup with AHPRA or Use HPI-I
     * @returns {Array} Array of option objects for lightning-radio-group
     */
    get validationOptions() {
        return [
            { label: LABEL_LOOKUP_WITH_AHPRA, value: 'lookupAHPRA', checked: true },
            { label: LABEL_USE_HPII, value: 'useHPII' },
        ];
    }

    /**
     * Retrieves regex patterns for AHPRA and HPI-I validation from Apex
     * Uses wire service to fetch regex values and sets fallback patterns if fetch fails
     */
    @wire(getRegexeValues)
    wiredHiRegexes({ error, data }) {
        if (data) {
            try {
                this.debugLog('wiredHiRegexes results: ' , data);
                const parsed = JSON.parse(data);
                // Convert Apex anchors \A and \Z to JavaScript anchors ^ and $ for AHPRA regex
                if (parsed?.ahpraRegex) {
                    const jsPattern = parsed.ahpraRegex.replace('\\A', '^').replace('\\Z', '$');
                    this.regexAHPRA = new RegExp(jsPattern);
                }
                // Set HPI-I regex pattern
                if (parsed?.hpiiRegex) {
                    this.regexHPII = new RegExp(parsed.hpiiRegex);
                }
            } catch {
                // Safe fallbacks if parsing fails
                if (!this.regexAHPRA) {
                    this.regexAHPRA = new RegExp('^[A-Z]{3}\\d{10}$'); // 3 letters + 10 digits
                }
                if (!this.regexHPII) {
                    this.regexHPII = new RegExp('^800361\\d{10}$'); // Starts with 800361 + 10 digits
                }
            }
        } else if (error) {
            // Fallbacks when Apex call fails
            this.errorLog('wiredHiRegexes error: ' , error);
            if (!this.regexAHPRA) {
                this.regexAHPRA = new RegExp('^[A-Z]{3}\\d{10}$');
            }
            if (!this.regexHPII) {
                this.regexHPII = new RegExp('^800361\\d{10}$');
            }
        }
    }

    /**
     * Lifecycle hook called when component is inserted into DOM
     * Initializes Nebula logger for tracking component activity
     */
    async connectedCallback() {
        this.logger = await createLogger();
        this.logger?.info('UpdateProfessionalIdentifier component connected');
    }

    /**
     * Lifecycle hook called when component is removed from DOM
     * Saves any pending logs before component destruction
     */
    disconnectedCallback() {
        this.logger?.info('UpdateProfessionalIdentifier component disconnected');
        this.logger?.saveLog();
    }

    /**
     * Handles validation option change event (radio button toggle)
     * Switches between AHPRA lookup and direct HPI-I entry modes
     * Parameters: event - The event object containing selected radio value
     * Returns: void
     */
    handleValidationOptionChange(event) {
        this.debugLog('handleValidationOptionChange event: ' , event);
        this.selectedHpiiOption = event.target.value;
        
        // Show AHPRA section if user selects "Lookup with AHPRA"
        if (this.selectedHpiiOption === 'lookupAHPRA') {
            this.hpiiValue = '';
            this.showAHPRASection = true;
            this.showHPIISection = false;
        } 
        // Show HPI-I section if user selects "Use HPI-I"
        else if (this.selectedHpiiOption === 'useHPII') {
            this.setMidSectionMessage();
            this.showAHPRASection = false;
            this.showHPIISection = true;
        }
        
        // Reset all validation states and messages
        this.errorMessage = '';
        this.isHPIIValidated = false;
        this.hpiiNumber = '';
        this.hpiiStatus = '';
        this.setResponseMessage();
        this.addServiceMessage();
    }

    /**
     * Handles Validate button click - Validates HPI-I through HI Service
     * Validates input format first, then calls Apex to verify with external service
     * Apex Action: findHPII
     * Parameters: recordId, HPI-I input value, AHPRA input value
     * Returns: Promise that resolves to true (success) or false (validation failed)
     */
    handleValidate() {
        // Clear previous validation results to ensure clean re-rendering
        this.clearValidationResults();
        
        // Return a promise that resolves when validation is complete
        return new Promise((resolve, reject) => {
            // Check format of both AHPRA and HPI-I inputs
            this.checkAHPRAandHPIIFormat();
            
            // Validate HPI-I input is provided when using direct HPI-I mode
            if(!this.hpiiValue && this.selectedHpiiOption === 'useHPII') {
                const hpiiInput = this.template.querySelector('[data-id="hpii-input"]');
                if(hpiiInput) {
                    hpiiInput.setCustomValidity(MESSAGE_VALIDITY_HPII);
                    this.isHPIIInputValidated = false;
                    hpiiInput.reportValidity();
                }
            }
            
            // Validate AHPRA input is provided when using AHPRA lookup mode
            if(!this.ahpraValue && !this.isAHPRAInputValidated && this.selectedHpiiOption === 'lookupAHPRA') {
                this.setMidSectionMessage(APHRA_OR_VALIDATED_HPII_REQUIRED);
                this.errorMessage = '';
                return resolve(false); // Validation failed
            } else {
                // Check if format validation passed for the selected option
                if((!this.isAHPRAInputValidated && this.selectedHpiiOption === 'lookupAHPRA') || 
                   (!this.isHPIIInputValidated && this.selectedHpiiOption === 'useHPII')) {
                    return resolve(false); // Format validation failed
                }
                
                // Call HI Service to validate identifier
                this.callFindHPIIService()
                    .then(() => resolve(true))
                    .catch((error) => reject(error));
            }
        });
    }

    /**
     * Calls findHPII Apex method to validate identifier through HI Service
     * Handles loading state and processes success/failure responses
     * Returns: Promise that resolves when validation completes
     */
    callFindHPIIService() {
        return new Promise((resolve, reject) => {
            this.isLoading = true;
            this.setMidSectionMessage();
            
            // Prepare AHPRA parameter - empty string if using direct HPI-I entry
            const ahpra = (this.isHPIIInputValidated && this.selectedHpiiOption === 'useHPII' && !this.isAHPRAInputValidated) 
                ? '' : this.ahpraValue;
            
            // Call Apex to validate with HI Service
            findHPII({ recordId: this.recordId, hpiiNumber: this.hpiiValue, ahpraNumber: ahpra })
                .then(result => {
                    this.debugLog('findHPII result: ', result);
                    
                    // Process response based on success/failure
                    if(result.isSuccess) {
                        this.processSuccessResponse(result.hiSuccessResponse);
                    } else {
                        this.processFailureResponse(result.failureResponse);
                    }
                    
                    this.isLoading = false;
                    resolve();
                })
                .catch(async (error) => {
                    this.errorLog('findHPII error: ', error);
                    this.isLoading = false;
                    this.setMidSectionMessage(ERROR_RETRIEVING_HPII);
                    const errorMessage = (error?.message || error?.body?.message || 'Unknown error');
                    this.errorLog(ERROR_RETRIEVING_HPII + ' ' + errorMessage);
                    reject(error);
                });
        });
    }

    /**
     * Processes the success response from the findHPII apex action
     * Sets HPI-I number, status, and displays appropriate success/info message
     * Parameters: result - The success response object containing hpiiNumber and providerStatus
     * Returns: void
     */
    processSuccessResponse(result) {
        this.debugLog('processSuccessResponse result: ' , result);
        this.isHPIIValidated = true;
        
        // Set HPI-I number only if it wasn't manually entered (AHPRA lookup scenario)
        this.hpiiNumber = (this.hpiiValue && this.hpiiValue.trim() !== '') ? '' : result.hpiiNumber;
        this.hpiiStatus = result.providerStatus;
        
        // Display appropriate message based on provider status
        switch (this.hpiiStatus) {
            case 'Active':
                // Show success icon and message for active providers
                this.statusIconName = 'utility:success';  
                this.statusIconVariant = 'success';
                this.setResponseMessage(MESSAGE_VALIDITATION_SUCCESS_HPII_IS+` ${this.hpiiStatus}.`, this.statusIconVariant);
                break;
            case 'Retired':
            case 'Deactivated':
                // Show info icon and message for retired/deactivated providers
                this.statusIconName = 'utility:info'; 
                this.statusIconVariant = 'info';
                this.setResponseMessage(MESSAGE_VALIDITATION_SUCCESS_HPII_HAS+` ${this.hpiiStatus}.`, this.statusIconVariant);
                this.computedIconClasses += ' slds-theme_info';
                break;
            default:
                // Log unexpected status values
                this.errorLog('processSuccessResponse default case: ' , this.hpiiStatus);
                return;
        }
    }

    /**
     * Processes the failure response from the findHPII apex action
     * Displays error messages or service messages (warnings/errors) from HI Service
     * Parameters: result - The failure response object containing details or errorReason
     * Returns: void
     */
    processFailureResponse(result) {
        this.debugLog('processFailureResponse result: ' , result);
        
        // Check if detailed service messages are available
        if(Array.isArray(result?.details) && result?.details?.length >0) {
            this.debugLog('details: ' , result.details);
            // Add each service message with its code and message
            result.details.forEach(detail => {
                this.addServiceMessage(detail.message, detail.code);
            });
        } else {
            // Display generic error message if no detailed messages available
            this.setResponseMessage(ERROR_RETRIEVING_HPII+': '+ result?.errorReason, 'error');
        }
    }

    /**
     * Handles AHPRA input field change event
     * Resets validation states and clears HPI-I fields since AHPRA changed
     * Parameters: event - Input change event
     * Returns: void
     */
    handleAHPRAChange(event){
        this.debugLog('handleAHPRAChange event: ' , event);
        this.ahpraValue = event.target.value;
        
        // Get input field references
        const hpiiInput = this.template.querySelector('[data-id="hpii-input"]');
        const ahpraInput = this.template.querySelector('[data-id="ahpra-input"]');
        
        // Clear any previous validation messages on AHPRA field
        ahpraInput.setCustomValidity('');
        ahpraInput.reportValidity('');

        // Reset AHPRA validation flag if field is empty
        if(!this.ahpraValue) {
            this.isAHPRAInputValidated = false;
        }
        
        // Clear HPI-I input field and validation since AHPRA changed
        if (hpiiInput) {
            hpiiInput.value = '';
            hpiiInput.setCustomValidity('');
            hpiiInput.reportValidity();
        }

        // Reset all validation and response states
        this.isHPIIValidated = false;
        this.errorMessage = '';
        this.setMidSectionMessage();
        this.hpiiNumber = '';
        this.hpiiStatus = '';
        this.setResponseMessage();
        this.statusIconName = '';
        this.statusIconVariant = '';
        this.addServiceMessage();
    }

    /**
     * Validates AHPRA input format using regex pattern
     * Expected format: 3 uppercase letters followed by 10 digits (e.g., MED1234567890)
     * Returns: Updates isAHPRAInputValidated flag and displays validation message
     */
    validateAHPRAFormat() {
        const ahpraInput = this.template.querySelector('[data-id="ahpra-input"]');
        // Use regex pattern provided by Apex via wiredHiRegexes
        const pattern = this.regexAHPRA;
        this.ahpraValue = ahpraInput.value;
        this.debugLog('validateAHPRAFormat ahpraValue: ' , this.ahpraValue);

        // Test input against regex pattern
        if (ahpraInput.value && pattern && !pattern.test(ahpraInput.value)) {
            // Invalid format - set custom error message
            ahpraInput.setCustomValidity(ERROR_INVALID_AHPRA);
            this.isAHPRAInputValidated = false;
        } else {
            // Valid format - clear error message
            this.isAHPRAInputValidated = true;
            ahpraInput.setCustomValidity('');
        }
        // Display validation result to user
        ahpraInput.reportValidity();
    }

    /**
     * Handles HPI-I input field change event
     * Resets validation states and clears previous validation results
     * Parameters: null
     * Returns: void
     */
    handleHPIIChange() {
        this.isHPIIValidated = false;
        const hpiiInput = this.template.querySelector('[data-id="hpii-input"]');
        this.hpiiValue = hpiiInput.value;
        this.debugLog('handleHPIIChange hpiiValue: ' , this.hpiiValue);
        
        // Clear any previous validation messages on HPI-I field
        hpiiInput.setCustomValidity('');
        hpiiInput.reportValidity('');
        
        // Reset all validation and response states
        this.errorMessage = '';
        this.setMidSectionMessage();
        this.hpiiNumber = '';
        this.hpiiStatus = '';
        this.setResponseMessage();
        this.statusIconName = '';
        this.statusIconVariant = '';
        this.addServiceMessage();
    }

    /**
     * Validates HPI-I input format using regex pattern
     * Expected format: Starts with 800361 followed by 10 more digits (total 16 digits)
     * Parameters: null
     * Returns: Updates isHPIIInputValidated flag and displays validation message
     */
    validateHPIIFormat() {
        const hpiiInput = this.template.querySelector('[data-id="hpii-input"]');
        // Use regex pattern provided by Apex via wiredHiRegexes
        const regexHPII = this.regexHPII;
        this.hpiiValue = hpiiInput.value;
        this.debugLog('validateHPIIFormat hpiiValue: ' , this.hpiiValue);

        // Test input against regex pattern
        if (hpiiInput.value && regexHPII && !regexHPII.test(hpiiInput.value)) {
            // Invalid format - set custom error message
            hpiiInput.setCustomValidity(ERROR_INVALID_HPII);
            this.isHPIIInputValidated = false;
        } else {
            // Valid format - clear error message
            hpiiInput.setCustomValidity('');
            this.isHPIIInputValidated = true;
        }
        // Display validation result to user
        hpiiInput.reportValidity();
    }

    /**
     * Handles Save button click - Upserts AHPRA and HPI-I identifiers
     * Validates all inputs before calling Apex to save identifiers
     * Apex Action: upsertIdentifiers
     * Parameters: recordId, AHPRA value, HPI-I value, HPI-I status, validation option
     * Returns: void (shows toast and closes modal on success)
     */
    async handleSave() {
        // Clear previous messages
        this.errorMessage = '';
        this.setMidSectionMessage();
        
        // Re-validate formats with fresh values
        this.checkAHPRAandHPIIFormat();
        
        // Validate that required fields are provided based on selected option
        // AHPRA is required if using AHPRA lookup mode
        if (((!this.isAHPRAInputValidated || !this.ahpraValue) && this.selectedHpiiOption === 'lookupAHPRA') || 
            (!this.isAHPRAInputValidated && !this.isHPIIValidated) || 
            (!this.isAHPRAInputValidated && !this.isHPIIInputValidated && this.selectedHpiiOption === 'useHPII')) {
            this.errorMessage = AHPRA_OR_HPII_Required;
            this.setMidSectionMessage();
            return;
        }
        
        // HPI-I must be validated before saving when using direct HPI-I entry
        if((!this.isHPIIInputValidated || !this.isHPIIValidated || !this.hpiiValue) && this.selectedHpiiOption === 'useHPII') {
            this.errorMessage = ERROR_VALIDATE_HPII_BEFORE_SAVING;
            this.setMidSectionMessage();
            return;
        }
        
        // Ensure at least one identifier is validated
        if(!this.isAHPRAInputValidated && !this.isHPIIInputValidated) {
            return;
        }

        // Prepare HPI-I number for save - use validated number or retrieved number
        const hpiiNumber = (!this.isHPIIValidated) ? '' : 
            ((this.hpiiValue && this.hpiiValue.trim() !== '') ? this.hpiiValue : this.hpiiNumber);
        
        // Call Apex to upsert identifiers
        this.callUpsertIdentifiersService(hpiiNumber);
    }

    /**
     * Calls upsertIdentifiers Apex method to save professional identifiers
     * Handles loading state, success toast, modal close, and error handling
     * Parameters: hpiiNumber - The HPI-I number to save
     * Returns: void
     */
    callUpsertIdentifiersService(hpiiNumber) {
        this.isLoading = true;
        
        upsertIdentifiers({ 
            recordId: this.recordId,
            ahpraValue: this.ahpraValue,
            hpiiValue: hpiiNumber,
            hpiiStatus: this.hpiiStatus,
            validationOption: this.selectedHpiiOption 
        })
        .then(result => {
            this.debugLog('upsertIdentifiers results: ', result);
            
            if(result.upsertStatus !== 'FAILED') {
                // Success - show toast and close modal
                this.setMidSectionMessage();
                this.isLoading = false;
                this.showToast('Success', MESSAGE_PROFESSIONAL_IDENTIFIERS_UPDATED, 'success');
                
                // Dispatch event to close modal and refresh parent
                const closemodal = new CustomEvent('closemodal', {
                    detail: { message: 'Identifier created'},
                    bubbles: true,
                    composed: true
                });
                if (!import.meta.env.SSR) {
                    this.dispatchEvent(closemodal);
                }
            } else {
                // Failed - display error message
                this.setMidSectionMessage();
                this.isLoading = false;
                this.errorMessage = ERROR_UPDATING_PROFESSIONAL_IDENTIFIERS;
            }
        })
        .catch(async (error) => {
            // Exception occurred - log error and display message
            this.isLoading = false;
            this.errorLog('upsertIdentifiers error: ', error);
            this.errorMessage = ERROR_UPDATING_PROFESSIONAL_IDENTIFIERS;
            this.setMidSectionMessage();
            try {
                const errorMessage = (error?.message || error?.body?.message || 'Unknown error');
                this.errorLog(ERROR_UPDATING_PROFESSIONAL_IDENTIFIERS + ' ' + errorMessage);
            } catch {
                this.setMidSectionMessage();
            }
        });
    }

    /**
     * Handles Cancel button click
     * Closes the modal without saving any changes
     * Parameters: null
     * Returns: Dispatches closemodal event to parent component
     */
    handleCancel() {
        const closemodal = new CustomEvent('closemodal', {
            detail: { message: 'Close modal pop-up' },
            bubbles: true,
            composed: true
        });
        if (!import.meta.env.SSR) {
            this.dispatchEvent(closemodal);
        }
    }

    /**
     * Clears all validation results and messages
     * Used before re-validating to ensure clean state and proper re-rendering
     * Parameters: none
     * Returns: void
     */
    clearValidationResults() {
        this.hpiiNumber = '';
        this.hpiiStatus = '';
        this.setMidSectionMessage();
        this.errorMessage = '';
        this.statusIconName = '';
        this.statusIconVariant = '';
        this.setResponseMessage();
        this.computedIconClasses = 'slds-var-m-right_x-small';
        this.addServiceMessage();
    }

    /**
     * @description Displays a toast notification with the specified parameters.
     *              Includes a safety check for server-side rendering (SSR) environments.
     * @param {string} title - The title displayed in the toast notification
     * @param {string} message - The message content of the toast notification
     * @param {string} variant - The visual variant of the toast (success, error, warning, info)
     */
    showToast(title, message, variant = 'info') {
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
     * Validates the format of both AHPRA and HPI-I inputs if they have values
     * Helper method to ensure format validation before processing
     * Parameters: none
     * Returns: void (updates validation flags)
     */
    checkAHPRAandHPIIFormat() {
        this.debugLog('checkAHPRAandHPIIFormat ahpraValue: ' + this.ahpraValue);
        this.debugLog('checkAHPRAandHPIIFormat hpiiValue: ' + this.hpiiValue);
        
        // Validate AHPRA format if value exists
        if(this.ahpraValue) {
            this.validateAHPRAFormat();
        }
        
        // Validate HPI-I format if value exists
        if(this.hpiiValue) {
            this.validateHPIIFormat();
        }
    }

    /**
     * Logs a debug message using Nebula Logger
     * Stringifies data objects for logging
     * @param {string} message - The debug message to be logged
     * @param {any} data - Optional data object to be stringified and logged
     */
    debugLog(message,data) {
        if(data) {
            this.logger?.debug(message + ' ' + JSON.stringify(data));
        }else{
            this.logger?.debug(message);
        }
    }

    /**
     * Logs an error message using Nebula Logger
     * Stringifies data objects for logging
     * @param {string} message - The error message to be logged
     * @param {any} data - Optional data object to be stringified and logged
     */
    errorLog(message,data) {
        if(data) {
            this.logger?.error(message + ' ' + JSON.stringify(data));
        }else{
            this.logger?.error(message);
        }
    }

    /**
     * Sets or clears the warning/info message displayed in the middle section of the component
     * Used for displaying validation errors and informational messages
     * Parameters: message - The message to display (if empty, clears the message)
     * Returns: void
     */
    setMidSectionMessage(message) {
        if(message) {
            this.errorMessageMidSection = message;
            this.hasMidSectionMessage = true;
        } else {
            // If no message is provided, reset the middle section
            this.errorMessageMidSection = '';
            this.hasMidSectionMessage = false;
        }
    }

    /**
     * Sets or clears the response message displayed after HPI-I validation
     * Includes status for styling (success, info, error)
     * Parameters: message - The message to display
     * Parameters: status - The status type (success, info, error)
     * Returns: void
     */
    setResponseMessage(message,status) {
        if(message) {
            this.hpiiResponseMessage = message;
            this.hasResponseMessage = true;
            this.hpiiResponseStatus = status;
        } else {
            this.hpiiResponseMessage = '';
            this.hasResponseMessage = false;
            this.hpiiResponseStatus = '';
        }
    }

    /**
     * Adds or clears service messages from HI Service validation
     * Determines message type (warning/error) based on code prefix
     * Codes starting with 'W' are treated as warnings, others as errors
     * Parameters: message - The service message text
     * Parameters: code - The service message code (e.g., 'W001', 'E002')
     * Returns: void
     */
    addServiceMessage(message, code) {
        if(message) {
            // Determine status based on code prefix (W = warning, others = error)
            let status = 'error';
            if(code.toUpperCase().startsWith('W')) {
                status = 'warning';
            }
            this.serviceMessages.push({message: code+': '+message, status: status});
            this.hasServiceMessages = true;
        } else {
            // Clear all service messages
            this.serviceMessages = [];
            this.hasServiceMessages = false;
        }
    }

}