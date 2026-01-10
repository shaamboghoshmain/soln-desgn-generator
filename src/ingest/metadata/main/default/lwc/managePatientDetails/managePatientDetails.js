/* eslint-disable max-lines */  
import { LightningElement, api, track, wire } from 'lwc';
import { createLogger } from 'nebula/logger';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { getObjectInfo, getPicklistValues } from 'lightning/uiObjectInfoApi';
import { NavigationMixin, CurrentPageReference } from 'lightning/navigation';
import getPatientDetails from '@salesforce/apex/ManagePatientDetailsController.getPatientDetails';
import updatePatientDetails from '@salesforce/apex/ManagePatientDetailsController.updatePatientDetails';
import hasActivePseudonym from '@salesforce/apex/ManagePatientDetailsController.hasActivePseudonym';
import CONTACT_INDIGENOUS_STATUS_FIELD from '@salesforce/schema/Contact.IndigenousStatus__c';
import checkUserAccess from '@salesforce/apex/ManagePatientDetailsController.checkUserAccess';
import CONTACT_OBJECT from '@salesforce/schema/Contact';
import CONTACT_SALUTATION_FIELD from '@salesforce/schema/Contact.Salutation';               
import CONTACT_GENDER_FIELD from '@salesforce/schema/Contact.Gender';
import MESSAGE_CHANNEL from '@salesforce/messageChannel/UnsavedChanges__c';
import { publish, subscribe, MessageContext, unsubscribe } from 'lightning/messageService';
import getCodeSetBundleOptions from '@salesforce/apex/TerminologyPicklistController.getCodeSetBundleOptions';
import { VALIDATION_MESSAGES, ERROR_MESSAGES, INFO_MESSAGES } from 'c/labelUtils';

export default class ManagePatientDetails extends NavigationMixin(LightningElement) {
    @api recordId; // Account ID from the record page (public property - do not reassign)
    
    // Tracked properties
    @track patientData = {};
    @track isLoading = false;
    @track hasAccess = false;
    @track accessError = '';
    @track accessCheckComplete = false;
    @track culturalData = {};
    @track contactData = {};
    @track isEditMode = false;
    @track hasUnsavedChanges = false;
    @track hasActivePseudonymName = false;
    @track showCancelModal = false;
    @track isInitializing = true; // Flag to prevent false "unsaved changes" on initial load
    @track personContactId; // Store the PersonContactId for wire service
    autoDetectChanges = true; // Automatically detect and publish unsaved changes (internal - always enabled)
    subscription = null;

    @wire(MessageContext)
    messageContext;

    @wire(CurrentPageReference)
    pageRef;

     @track savedRecordId = null;
     _internalRecordId = null; // Internal property to store the working record ID
       // Store original form data for intelligent change detection
       originalFormData = {};
    
    // Modal configuration
    @track modalConfig = {
        header: 'Save changes in Account?',
        message: 'There are unsaved changes. If you leave this tab, you\'ll lose your changes.'
    };
    
    // Validation properties
    @track validationErrors = {};
    @track showValidationErrors = false;
    
    // Logger - initialized as null for safe fallback in wire methods
    logger = null;
    
    // Contact Record Type ID for picklist values
    contactRecordTypeId;
    
    // Picklist options
    @track salutationOptions = [];
    @track genderOptions = [];
    @track indigenousStatusOptions = [];
    
    // Flag to force terminology selector re-render
    @track showTerminologySelectors = true;

    // Wire Contact object info to get record type
    @wire(getObjectInfo, { objectApiName: CONTACT_OBJECT })
    contactObjectInfo({ data, error }) {
        if (data) {
            // Get the default record type ID if needed
            const rtis = data.recordTypeInfos;
            this.contactRecordTypeId = Object.keys(rtis).find(rti => rtis[rti].master);
        } else if (error) {
            this.logger?.error('Error getting contact object info:', error);
        }
    }

    // Wire Salutation picklist values
    @wire(getPicklistValues, {
        recordTypeId: '$contactRecordTypeId',
        fieldApiName: CONTACT_SALUTATION_FIELD
    })
    wireSalutationPicklist({ data, error }) {
        if (data) {
            this.salutationOptions = data.values.map(item => ({
                label: item.label,
                value: item.value
            }));
        } else if (error) {
            this.logger?.error('Error loading salutation picklist:', error);
            this.salutationOptions = [];
        }
    }

    // Wire Gender picklist values
    @wire(getPicklistValues, {
        recordTypeId: '$contactRecordTypeId',
        fieldApiName: CONTACT_GENDER_FIELD
    })
    wireGenderPicklist({ data, error }) {
        if (data) {
            this.genderOptions = data.values.map(item => ({
                label: item.label,
                value: item.value
            }));
        } else if (error) {
            this.logger?.error('Error loading gender picklist:', error);
            this.genderOptions = [];
        }
    }

    // Wire Indigenous Status picklist values
    @wire(getPicklistValues, {
        recordTypeId: '$contactRecordTypeId',
        fieldApiName: CONTACT_INDIGENOUS_STATUS_FIELD
    })
    wireIndigenousStatusPicklist({ data, error }) {
        if (data) {
            this.indigenousStatusOptions = data.values.map(item => ({
                label: item.label,
                value: item.value
            }));
        } else if (error) {
            this.logger?.error('Error loading indigenous status picklist:', error);
            this.indigenousStatusOptions = [];
        }
    }

   
    subscribeToMessageChannel() {
        if (!this.subscription) {
            this.subscription = subscribe(
                this.messageContext,
                MESSAGE_CHANNEL,
                (message) => this.handleMessage(message)
            );
            this.logger?.info('Subscribed to unsaved changes channel');
        }
    }

    handleMessage(message) {
        try {
            this.logger?.info('Received message from channel');
            
            if (message.Outcome === 'Save') {
                this.handleSaveOutcome();
            } else if (message.Outcome === 'Discard') {
                this.handleDiscardOutcome();
            }
        } catch (error) {
            this.logger?.error('[UnsavedChanges] Error in handleMessage:', error);
        }
    }

    handleSaveOutcome() {
        this.logger?.info('Save action triggered from navigation');
        this.handleSave();
    }

    handleDiscardOutcome() {
        // Temporarily disable change detection while restoring data
        const wasInitializing = this.isInitializing;
        this.isInitializing = true;
        
        // Restore original form data to discard changes
        if (this.originalFormData) {
            this.patientData = JSON.parse(JSON.stringify(this.originalFormData.patientData));
            this.contactData = JSON.parse(JSON.stringify(this.originalFormData.contactData));
            this.culturalData = JSON.parse(JSON.stringify(this.originalFormData.culturalData));
        }
        
        // Re-enable change detection
        this.isInitializing = wasInitializing;
        
        // Clear unsaved changes flag and publish
        //this.markAsSaved();
        this.hasUnsavedChanges = false;
       this.publishUnsavedChangesState(); 
        
        this.logger?.info('Discard action triggered from navigation - changes restored and cleared');
        this.showToast('Info', INFO_MESSAGES.CHANGES_DISCARDED, 'info');
       // this.navigateToHome();
        
    }

    
  
   async connectedCallback() {
        this.logger = await createLogger();
        this.subscribeToMessageChannel();
        
        // Initialize internal record ID from @api property
        this._internalRecordId = this.recordId;
        
        // Extract recordId from URL query parameters if not already provided
        if (!this._internalRecordId) {
            // Method 1: Try to get from page state (navigation parameters)
            if (this.pageRef && this.pageRef.state && this.pageRef.state.c__recordId) {
                this._internalRecordId = this.pageRef.state.c__recordId;
            }
            
            // Method 2: Try to get from URL search parameters (browser-only)
            if (!this._internalRecordId && typeof window !== 'undefined') {
                const urlParams = new URLSearchParams(window.location.search);
                this._internalRecordId = urlParams.get('c__recordId');
            }
          
            // Method 4: Try window object as last resort (browser-only)
            if (!this._internalRecordId && typeof window !== 'undefined') {
                this._internalRecordId = window.manage_patient_recordId;
            }
        }
        
      //  this.resetForm();
        await this.checkAccessAndLoadData();
        
        // Set initializing to false only after all data has been loaded and setup is complete
        this.isInitializing = false;
    }

    unsubscribeToMessageChannel() {
        if (this.subscription) {
            unsubscribe(this.subscription);
            this.subscription = null;
            this.logger?.info('Unsubscribed from unsaved changes channel');
        }
    }
    
    disconnectedCallback() {
        this.unsubscribeToMessageChannel();
    }
    
  async checkAccessAndLoadData() {
        try {
            this.isLoading = true;
            
            // Check user access
           this.hasAccess =  await checkUserAccess();
            this.accessCheckComplete = true;
            
            if (this.hasAccess) {
                await this.loadPatientData();
            } else {
                this.accessError = 'You do not have permission to manage patient details.';
            }
        } catch (error) {
            this.logger.error('Error checking access or loading data: ' + error.message, error);
            this.accessError = 'Error loading patient data: ' + error.message;
            this.accessCheckComplete = true;
        } finally {
            this.isLoading = false;
        }
    }
    
    async loadPatientData() {
        try {
            this.isLoading = true;
            const result = await getPatientDetails({ accountId: this._internalRecordId });
            if (result.success) {
                
                this.patientData = { 
                    ...result.patientData,
                    gender: result.patientData.gender || '',
                    salutation: result.patientData.salutation || '',
                    genderIdentity: result.patientData.genderIdentity || '',
                    pronoun: result.patientData.pronoun || '',
                    sex: result.patientData.gender || '',
                    birthdate: result.patientData.birthdate || null,
                    lastName: result.patientData.lastName || '',
                    firstName: result.patientData.firstName || '',
                    middleName: result.patientData.middleName || '',
                    preferredName: result.patientData.preferredName || '',
                    pseudonymousName: result.patientData.pseudonymousName || false,
                    singleNameOnly: result.patientData.singleNameOnly || false,
                    estimated: result.patientData.estimated || false,
                    deceased: result.patientData.deceased || false,
                    deceasedDate: result.patientData.deceasedDate || null
                };
                
                // Store PersonContactId for wire service to watch Contact changes
                this.personContactId = result.patientData.personContactId;
                
                // Check for active pseudonym
                this.hasActivePseudonymName = await hasActivePseudonym({ accountId: this._internalRecordId });
                
                // Initialize culturalData with code set ID values (not names)
                // Include genderIdentity and pronoun here for setTerminologySelectorValues to find them
                this.culturalData = {
                    preferredLanguage: result.patientData.preferredLanguage || '',
                    countryOfBirth: result.patientData.countryOfBirth || '',
                    indigenousStatus: result.patientData.indigenousStatus || '',
                    interpreterRequired: result.patientData.interpreterRequired || false,
                    yearOfArrival: result.patientData.yearOfArrival || null
                };
                
                
                // Initialize contactData
                this.contactData = {
                    email: result.patientData.email || '',
                    mobilePhone: result.patientData.mobilePhone || '',
                    homePhone: result.patientData.homePhone || '',
                    workPhone: result.patientData.workPhone || ''
              
                };
                
                // Capture the loaded state as the baseline for change detection
                // This prevents the component from marking as unsaved on initial load
             //  this.captureFormSnapshot();
               
             //  this.showTerminologySelectors = false;
               if(this.patientData.genderIdentity|| this.patientData.pronoun|| this.culturalData.preferredLanguage|| this.culturalData.countryOfBirth){
                    this.shouldSetTerminologyValues = true;
                
                }

                this.captureFormSnapshot();

            } else {
                this.showToast('Error', result.error, 'error');
            }
        } catch (error) {
            this.logger.error('Error loading patient data: ' + error.message, error);
            this.showToast('Error', 'Failed to load patient data: ' + error.message, 'error');
        } finally {
            this.isLoading = false;
        }
    }
    
    renderedCallback() {
        if (this.shouldSetTerminologyValues) {
            this.shouldSetTerminologyValues = false; // Reset flag to prevent repeated calls
            this.setTerminologySelectorValues();
        }
    }
    
    // Set values for terminology selector components
    setTerminologySelectorValues() {
        try {
            // Gender Identity
            const genderSelector = this.template.querySelector('c-terminology-selector[data-field="genderIdentity"]');
            
            if (genderSelector && this.patientData.genderIdentity && typeof genderSelector.setValue === 'function') {
                genderSelector.setValue(this.patientData.genderIdentity);
            }
            
            // Pronoun
            const pronounSelector = this.template.querySelector('c-terminology-selector[data-field="pronoun"]');
            
            if (pronounSelector && this.patientData.pronoun && typeof pronounSelector.setValue === 'function') {
                pronounSelector.setValue(this.patientData.pronoun);
            }
            
            // Preferred Language
            const languageSelector = this.template.querySelector('c-terminology-selector[data-field="preferredLanguage"]');
            if (languageSelector && this.culturalData.preferredLanguage && typeof languageSelector.setValue === 'function') {
                languageSelector.setValue(this.culturalData.preferredLanguage);
            }
            
            // Country of Birth
            const countrySelector = this.template.querySelector('c-terminology-selector[data-field="countryOfBirth"]');
            if (countrySelector && this.culturalData.countryOfBirth && typeof countrySelector.setValue === 'function') {
                countrySelector.setValue(this.culturalData.countryOfBirth);
            }
        } catch (error) {
            this.logger?.error('Error setting terminology selector values: ' + error.message, error);
        }
    }
    
    // Field change handlers
    handleFieldChange(event) {
        try {
            let fieldName, value;
            
            
            // Handle custom events from terminology selector components
            if (event.detail && event.detail.value !== undefined) {
                fieldName = event.target.name;
                value = event.detail.value;
            } else {
                // Handle standard input events
                fieldName = event.target.name || event.target.name;
                value = event.target.type === 'checkbox' ? event.target.checked : event.target.value;
            }
            
            // Validate that we have a field name
            if (!fieldName) {
                this.logger?.warn('No field name found in event: ' + JSON.stringify(event));
                return;
            }
            
            // Update the appropriate data object based on field name
            if (fieldName === 'email' || fieldName === 'mobilePhone' || fieldName === 'homePhone' || fieldName === 'workPhone') {
                this.contactData[fieldName] = value;
          
            } else if (fieldName === 'preferredLanguage' || fieldName === 'countryOfBirth' || fieldName === 'indigenousStatus' || fieldName === 'interpreterRequired'|| fieldName === 'yearOfArrival') {
                this.culturalData[fieldName] = value;
            } else if (fieldName === 'salutation' || fieldName === 'genderIdentity' || fieldName === 'pronoun' || fieldName === 'birthdate' || fieldName === 'lastName' || fieldName === 'firstName' || fieldName === 'middleName' || fieldName === 'preferredName' || fieldName === 'singleNameOnly' || fieldName === 'estimated' || fieldName === 'deceased' || fieldName === 'deceasedDate' || fieldName === 'sex') {
                this.patientData[fieldName] = value;
            }
            
            // Real-time name validation for firstName, middleName, lastName
            if (['firstName', 'middleName', 'lastName'].includes(fieldName)) {
                this.validateNameFieldOnChange(fieldName, value, event.target);
            }
            
            // Handle special field logic
            this.handleSpecialFieldLogic(fieldName, value);
            if (fieldName === 'deceased') {
                this.handleDeceasedChange(value);
            }
            
            // Only mark as unsaved if not initializing
            if (!this.isInitializing) {
                this.markAsUnsaved();
            }
            
            // Clear validation error for this field
            if (this.validationErrors[fieldName]) {
                delete this.validationErrors[fieldName];
            }
            
          
            //this.handleDeceasedChange(fieldName, event);
        } catch (error) {
            this.logger.error('Error in handleFieldChange: ' + error.message, error);
        }
    }
    
    // Patient information input change handler
  

   handleDeceasedChange(value1){
       const value = value1;
     //   const value = event.target.checked;
     if (value === false) {
        this.patientData.deceasedDate = null;
    }
   

        
    }
    
    handleSpecialFieldLogic(fieldName,value){
        // If Single Name Only is checked, clear First Name and Middle Name
        if (fieldName === 'singleNameOnly' && value === true) {
            this.patientData.firstName = '';
            this.patientData.middleName = '';
        }

        // Auto-populate pronouns based on gender identity
        if (fieldName === 'genderIdentity') {
            this.applyPronounDefaulting(value);
        }
    }
    
         // Cancel handler
    handleCancel() {
        try {
            // Patient registration cancelled - showing modal

            // Always show the cancel modal regardless of form changes
            this.showCancelModal = true;
        } catch (error) {
            this.logger.error('Error in PatientRegistration.handleCancel: ' + error.message, error);

        }
    }

    // Close the form
    @api
    closeForm() {
        this.resetForm();
        this.hasUnsavedChanges = false;
        this.publishUnsavedChangesState();
        this.navigateToHome();
    }
    
    resetToReadMode() {
        this.isEditMode = false;
        this.hasUnsavedChanges = false;
        this.validationErrors = {};
        this.showValidationErrors = false;
        // Reload data to reset any changes
        this.loadPatientData();
    }
    
    async handleSave(event) {
        // Prevent default form submission to avoid page reload
        // This is critical - must always prevent default when called from form submit
        if (event) {
            event.preventDefault();
            event.stopPropagation();
        }

        this.isLoading = true;
        try {
            
            // Validate identifiers (if component exists)
            const identifiersComponent = this.refs.identifiersComponent;
            if (identifiersComponent) {
                const identifierValidation = identifiersComponent.validate();
                
                if (identifierValidation && !identifierValidation.isValid) {
                    // Identifier validation failed - show only one error at a time
                    // Demographics errors take priority
                    if (identifierValidation.errors && identifierValidation.errors.length > 0) {
                        // Find first demographics error (takes priority)
                        const demographicsError = identifierValidation.errors.find(err => 
                            err.error && err.error.toLowerCase().includes('demographics')
                        );
                        
                        if (demographicsError) {
                            // Show demographics error only
                            this.showToast('Error', demographicsError.error, 'error');
                        } else {
                            // Show generic message for identifier field errors (fields are highlighted)
                            this.showToast('Error', 'Please fix identifier validation errors before saving', 'error');
                        }
                    } else {
                        // Fallback to generic message
                        this.showToast('Error', 'Please fix identifier validation errors before saving', 'error');
                    }
                    this.logger?.error('Identifier validation failed: ' + identifierValidation.message);
                    this.isLoading = false;
                    return;
                }
                
                this.logger?.info('Identifier validation passed or no data provided');
            }

            const formData = this.getAllFormDataForSave();

            // Clean data to remove undefined values and ensure JSON serialization works
            const cleanedFormData = JSON.parse(JSON.stringify(formData));

            // Convert empty strings to null for date fields (Apex Date fields cannot deserialize empty strings)
            if (cleanedFormData.patientData && cleanedFormData.patientData.birthdate === '') {
                cleanedFormData.patientData.birthDate = null;
            }
            if (cleanedFormData.culturalData && cleanedFormData.culturalData.yearOfArrival === '') {
                cleanedFormData.culturalData.yearOfArrival = null;
            }
            if (cleanedFormData.patientData && cleanedFormData.patientData.deceasedDate === '') {
                cleanedFormData.patientData.deceasedDate = null;
            }
            const patientDataJson = JSON.stringify(cleanedFormData);

            const result = await updatePatientDetails({ patientDataJson: patientDataJson });
            
            if (result.success) {
                this.showToast('Success', result.message, 'success');
                this.isEditMode = false;
                this.hasUnsavedChanges = false;
                this.validationErrors = {};
                this.showValidationErrors = false;
                
                // Reload patient data to refresh the UI with saved values
                await this.loadPatientData();
                this.markAsSaved();
                
                // Navigate to record detail page (this is a custom LWC on Lightning page)
                // Navigation happens only on successful save
                this.navigateToRecord(this._internalRecordId);
            } else {
                // Error case - DO NOT navigate, just show error
                // User stays on the edit page with all changes preserved
                if (result.errors && result.errors.length > 0) {
                    this.showToast('Validation Error', result.errors.join(', '), 'error');
                } else {
                    this.showToast('Error', result.error || 'Failed to save patient details', 'error');
                }
                // Important: Do not call loadPatientData() or navigate on error
                // This would reset the form and lose user's changes
            }
        } catch (error) {
            this.logger.error('Error during save: ' + error.message, error);
            this.logger.error('Error details: ' + JSON.stringify(error));
            
            // Extract meaningful error message
            let errorMessage = ERROR_MESSAGES.SAVE_PATIENT_DETAILS_FAILED;
            if (error.body && error.body.message) {
                errorMessage = error.body.message;
            } else if (error.message) {
                errorMessage = error.message;
            }
            
            this.logger.error('Error saving patient detail: ' + errorMessage, error);
            this.showToast('Error', errorMessage, 'error');
        } finally {
            this.isLoading = false;
        }
    }

    @api
    getAllFormDataForSave() {
        // Ensure accountId and contactId are always present
        // Use existing values from patientData or fall back to internal recordId
        const accountId = this.patientData?.accountId || this._internalRecordId;
        const contactId = this.patientData?.contactId;
        
        // Get identifier data from manageIdentifiers component
        const identifiersComponent = this.refs.identifiersComponent;
        const identifierData = identifiersComponent?.identifiers || {};
        
        return {
            patientData: {
                ...this.patientData,
                accountId: accountId,
                contactId: contactId
            },
            contactData: this.contactData,
            culturalData: this.culturalData,
            identifierData: identifierData
        };
    }
    
    // Navigate to created record
    navigateToRecord(recordId) {
       this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: {
                recordId: recordId,
                actionName: 'view'
            }
        });
    }
    
    // Modal handlers
    handleCancelModalConfirm() {
        this.showCancelModal = false;
        this.resetToReadMode();
    }
    
    handleCancelModalCancel() {
        this.showCancelModal = false;
    }
    
    // Generic modal handlers
    handleModalAction(event) {
        const action = event.detail.action;
        if (action === 'save') {
            this.handleSave();
        } else if (action === 'discard') {
            this.resetToReadMode();
        }
        this.showCancelModal = false;
    }
    
    handleModalClose() {
        this.showCancelModal = false;
    }
    
    // Utility methods
    showToast(title, message, variant) {
        const event = new ShowToastEvent({
            title: title,
            message: message,
            variant: variant
        });
       if (typeof window !== 'undefined') {
        this.dispatchEvent(event);
       }
    }
    
    // Getters for conditional rendering
    get showContent() {
        return this.accessCheckComplete && this.hasAccess;
    }
    
    get showLoading() {
        return this.isLoading;
    }
    
    get showAccessError() {
        return this.accessCheckComplete && !this.hasAccess;
    }
  
    // Disabled state getters
    get isEditModeDisabled() {
        return !this.isEditMode;
    }
    
    // Getter for active pseudonym state (used for both hiding and making fields read-only)
    get hasActivePseudonym() {
        return this.hasActivePseudonymName;
    }

    // Computed property: Pseudonymous Name checkbox should always be disabled (visible but not editable)
    get isPseudonymousNameDisabled() {
        return true; // Always disabled as per requirements
    }

 

       // Event handlers for terminologyPicklist components
      handleGenderIdentityChange(event) {
        const value = event.detail.value;
        
        // Update both patientData (for HTML binding) and culturalData (for setTerminologySelectorValues)
        this.patientData = {
            ...this.patientData,
            genderIdentity: value
        };
        
        // Only apply pronoun defaulting if pronoun is not already set
        if (!this.patientData.pronoun) {
            this.applyPronounDefaulting(value);
        }
        this.markAsUnsaved();
    }

   


   handlePronounChange(event) {
        const value = event.detail.value;
        
        // Update both patientData (for HTML binding) and culturalData (for setTerminologySelectorValues)
        this.patientData = {
            ...this.patientData,
            pronoun: value
        };
   
        
        this.markAsUnsaved();
    }


    handleCountryOfBirthChange(event) {
        const value = event.detail.value;
        this.culturalData = {
            ...this.culturalData,
            countryOfBirth: value
        };
       
        this.markAsUnsaved();
    }
    handlePreferredLanguageChange(event) {
        const value = event.detail.value;
        this.culturalData = {
            ...this.culturalData,
            preferredLanguage: value
        };
        
        this.markAsUnsaved();
    }

    // Apply pronoun defaulting logic based on gender identity per JIRA requirements
    async applyPronounDefaulting(genderIdentityId) {
        try {
            // Only set pronouns if pronouns field is empty (per JIRA requirement)
            if (!this.culturalData.pronoun && genderIdentityId) {

                this.logger?.info(`Attempting to default pronoun for gender identity: ${genderIdentityId}`);

                // Get the pronoun based on client-side mapping logic
                const defaultPronounId = await this.getDefaultPronounForGender(genderIdentityId);

                if (defaultPronounId) {
                    // Set the pronoun to the CodeSetBundle ID
                    this.patientData = {
                        ...this.patientData,
                        pronoun: defaultPronounId
                    };

                    this.logger?.info(`Pronoun defaulted from client-side mapping: ${genderIdentityId} -> ${defaultPronounId}`);

                    // Force update the pronoun terminology selector after next tick
                    Promise.resolve().then(() => {
                        this.forceUpdatePronounSelector();
                    });
                } else {
                    this.logger?.info(`No default pronoun mapping found for gender identity: ${genderIdentityId}`);
                }
            }
        } catch (error) {
            this.logger?.error('Error in pronoun defaulting: ' + error.message, error);
        }
    }

    // Client-side pronoun defaulting based on gender identity
    async getDefaultPronounForGender(genderIdentityId) {
        try {
            if (!genderIdentityId) {
                return null;
            }

            this.logger?.info(`Starting pronoun mapping for gender ID: ${genderIdentityId}`);

            // Get gender bundles to find the name
            let genderOptions;
            try {
                genderOptions = await getCodeSetBundleOptions({
                    valueSetId: 'GenderIdentity' // Correct valueSetId for gender
                });
            } catch (error) {
                this.logger?.warn('Could not load gender options, trying alternative approach: ' + error.message);
                // Fallback: try to get from the gender selector component if available
                const genderSelector = this.template.querySelector('c-terminology-selector[data-field="genderIdentity"]');
                if (genderSelector && genderSelector.options) {
                    genderOptions = genderSelector.options;
                } else {
                    this.logger?.error('Cannot access gender options for mapping');
                    return null;
                }
            }

            // Find the gender option by ID
            const genderOption = genderOptions.find(option => option.value === genderIdentityId);
            if (!genderOption) {
                this.logger?.info(`Gender option not found for ID: ${genderIdentityId}`);
                return null;
            }

            const genderName = genderOption.label?.toLowerCase() || '';
            this.logger?.info(`Found gender name: "${genderName}" for ID: ${genderIdentityId}`);

            // Simple mapping: Female → She/Her/Hers, Male → He/Him/His
            let targetPronounName = null;
            if (genderName.includes('female')) {
                targetPronounName = 'She/Her/Hers';
            } else if (genderName.includes('male') && !genderName.includes('female')) {
                targetPronounName = 'He/Him/His';
            }

            if (!targetPronounName) {
                this.logger?.info(`No pronoun mapping for gender: "${genderName}"`);
                return null;
            }

            this.logger?.info(`Target pronoun name: ${targetPronounName}`);

            // Get pronoun bundles to find the matching ID
            let pronounOptions;
            try {
                pronounOptions = await getCodeSetBundleOptions({
                    valueSetId: 'Pronoun' // Correct valueSetId for pronouns
                });
            } catch {
                this.logger?.warn('Could not load pronoun options, trying alternative approach');
                // Fallback: try to get from the pronoun selector component if available
                const pronounSelector = this.template.querySelector('c-terminology-selector[data-field="pronoun"]');
                if (pronounSelector && pronounSelector.options) {
                    pronounOptions = pronounSelector.options;
                } else {
                    this.logger?.error('Cannot access pronoun options for mapping');
                    return null;
                }
            }

            // Find the matching pronoun option (case-insensitive)
            const pronounOption = pronounOptions.find(option =>
                option.label?.toLowerCase() === targetPronounName.toLowerCase()
            );

            if (pronounOption) {
                this.logger?.info(`Successfully mapped gender "${genderName}" to pronoun "${targetPronounName}" (ID: ${pronounOption.value})`);
                return pronounOption.value;
            } else {
                this.logger?.info(`Pronoun option "${targetPronounName}" not found in available options`);
                // Log available pronoun options for debugging
                this.logger?.info(`Available pronoun options: ${pronounOptions.map(opt => opt.label).join(', ')}`);
                return null;
            }

        } catch (error) {
            this.logger?.error('Error in client-side pronoun mapping: ' + error.message, error);
            return null;
        }
    }

    // Force update the pronoun terminology selector to reflect the defaulted value
    forceUpdatePronounSelector() {
        try {
            // Find the pronoun terminology selector component
            const pronounSelector = this.template.querySelector('c-terminology-selector[data-field="pronoun"]');
            if (pronounSelector && typeof pronounSelector.setValue === 'function') {
                    pronounSelector.setValue(this.patientData.pronoun);
            }
        } catch (error) {
            this.logger?.error('Error updating pronoun selector: ' + error.message, error);
        }
    }

    // Real-time name field validation on change
    validateNameFieldOnChange(fieldName, value, inputElement) {
        try {
            // Use the same regex pattern as in validateNameFields
            const nameRegex = /^(?=.*[a-zA-Z0-9])[a-zA-Z0-9\s'-]+$/;

            // If value is null, undefined, or empty, clear validation (no error for empty fields)
            if (!value || value.trim() === '') {
                inputElement.setCustomValidity('');
                inputElement.reportValidity();
                return;
            }

            const isValid = nameRegex.test(value);

            if (!isValid) {
                // Show error styling on the field only (no toast)
                inputElement.setCustomValidity(VALIDATION_MESSAGES.INVALID_FORMAT);
            } else {
                // Clear any previous error
                inputElement.setCustomValidity('');
            }

            // Trigger validation state update
            inputElement.reportValidity();

        } catch (error) {
            this.logger?.error(`Error validating ${fieldName}: ` + error.message, error);
        }
    }

    // Get user-friendly field labels
    getFieldLabel(fieldName) {
        const labels = {
            firstName: 'First Name',
            middleName: 'Middle Name',
            lastName: 'Last Name'
        };
        return labels[fieldName] || fieldName;
    }

    // Helper method to check if string is not blank (mimics Apex String.isNotBlank)
    @api
    isNotBlank(str) {
        return str != null && str.trim().length > 0;
    }

    isDeepEqual(obj1, obj2) {
        if (obj1 === obj2) return true;
        
        if (typeof obj1 !== 'object' || typeof obj2 !== 'object' || obj1 == null || obj2 == null) {
            return false;
        }

        const keys1 = Object.keys(obj1);
        const keys2 = Object.keys(obj2);

        if (keys1.length !== keys2.length) {
            return false;
        }

        for (const key of keys1) {
            if (!keys2.includes(key)) {
                return false;
            }

            if (!this.isDeepEqual(obj1[key], obj2[key])) {
                return false;
            }
        }

        return true;
    }

    // Check if current form state differs from original snapshot
    hasActualChanges() {
        try {
            // Deep compare current state with original snapshot
            const currentSnapshot = {
                patientData: this.patientData,
                contactData: this.contactData,
                culturalData: this.culturalData,
            };
            // Compare each data section
            const hasChanges = !this.isDeepEqual(currentSnapshot, this.originalFormData);
            return hasChanges;
        } catch (error) {
            this.logger?.error('Error checking for changes: ' + error.message, error);
            // If comparison fails, assume there are changes to be safe
            return true;
        }
    }

    // Intelligent change detection - marks as unsaved only if actual changes exist
    markAsUnsaved() {
        if (this.autoDetectChanges && !this.isInitializing) {
            const actuallyHasChanges = this.hasActualChanges();
            if (actuallyHasChanges && !this.hasUnsavedChanges) {
                // Changes detected, mark as unsaved
                this.hasUnsavedChanges = true;
                this.publishUnsavedChangesState();
                this.logger?.info('Form marked as having unsaved changes');
            } else if (!actuallyHasChanges && this.hasUnsavedChanges) {
                // Changes were reverted, clear unsaved state
                this.hasUnsavedChanges = false;
                this.publishUnsavedChangesState();
                this.logger?.info('Form changes reverted - marked as saved (no changes)');
            }
        }
    }

    markAsSaved() {
        if (this.hasUnsavedChanges) {
            this.hasUnsavedChanges = false;
            this.publishUnsavedChangesState();
            this.logger?.info('Form marked as saved');
            // Capture new snapshot after save
            this.captureFormSnapshot();
        }
    }

    publishUnsavedChangesState() {
        const payload = {
            hasUnsaved: this.hasUnsavedChanges,
            Title: this.hasUnsavedChanges ? 'Patient Registration - Unsaved Changes' : '',
            savedRecordId: this.savedRecordId || this.patientId,
            customData: {
                formType: 'managePatientDetails',
                timestamp: new Date().toISOString()
            }
        };
        publish(this.messageContext, MESSAGE_CHANNEL, payload);
        this.logger?.info(`Published unsaved changes state - hasUnsaved: ${this.hasUnsavedChanges}`);
    }

    captureFormSnapshot() {
        // Save current form state as the baseline for change detection
        this.originalFormData = {
            patientData: JSON.parse(JSON.stringify(this.patientData)),
            contactData: JSON.parse(JSON.stringify(this.contactData)),
            culturalData: JSON.parse(JSON.stringify(this.culturalData))
        };
    }

    // Demographics data for identifiers component
    get demographicsData() {
        // Add null check for patientData
        if (!this.patientData) {
            return {
                recordId: this._internalRecordId || '',
                firstName: '',
                lastName: '',
                dob: '',
                sex: '',
                singleNameOnly: false
            };
        }
        
        return {
            recordId: this._internalRecordId || '',
            firstName: this.patientData.firstName || '',
            lastName: this.patientData.lastName || '',
            dob: this.patientData.birthdate || '',
            sex: this.patientData.sex || '',
            singleNameOnly: this.patientData.singleNameOnly || false
        };
    }
}