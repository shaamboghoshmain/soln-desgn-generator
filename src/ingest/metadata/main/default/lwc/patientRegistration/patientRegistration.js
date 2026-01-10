/* eslint-disable max-lines */ // Component requires refactoring into smaller modules - tracked as technical debt
import { LightningElement, track, api, wire } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin } from 'lightning/navigation';
import { getObjectInfo, getPicklistValues } from 'lightning/uiObjectInfoApi';
import { closeTab, getFocusedTabInfo, openTab } from 'lightning/platformWorkspaceApi';
import { createLogger } from 'nebula/logger';
import { publish, subscribe, MessageContext, unsubscribe } from 'lightning/messageService';
import UNSAVED_CHANGES_CHANNEL from '@salesforce/messageChannel/UnsavedChanges__c';
import savePatientRegistration from '@salesforce/apex/PatientRegistrationController.savePatientRegistration';
import checkUserAccess from '@salesforce/apex/PatientRegistrationController.checkUserAccess';
import savePatientIdentifiers from '@salesforce/apex/ManageIdentifiersController.savePatientIdentifiers';
import getCodeSetBundleOptions from '@salesforce/apex/TerminologyPicklistController.getCodeSetBundleOptions';
import { VALIDATION_MESSAGES, SUCCESS_MESSAGES, ERROR_MESSAGES, INFO_MESSAGES, PATIENT_REGISTRATION_MESSAGES } from 'c/labelUtils';

// Import Schema references
import CONTACT_OBJECT from '@salesforce/schema/Contact';
import CONTACT_SALUTATION_FIELD from '@salesforce/schema/Contact.Salutation';
import CONTACT_GENDER_FIELD from '@salesforce/schema/Contact.Gender';
import CONTACT_INDIGENOUS_STATUS_FIELD from '@salesforce/schema/Contact.IndigenousStatus__c';

export default class PatientRegistration extends NavigationMixin(LightningElement) {
    @api recordId;
    // Private property to track patient ID (separate from @api recordId to avoid reassignment issues)
    patientId;
    @track patientData = {};
    @track contactData = {};
    @track culturalData = {};
    @track isLoading = false;
    @track disableSaveButton = false;
    // Unsaved Changes Management via Lightning Message Channel
    autoDetectChanges = true; // Automatically detect and publish unsaved changes (internal - always enabled)
    @track hasUnsavedChanges = false;
    @track savedRecordId = null;
    subscription = null;
    
    // Store original form data for intelligent change detection
    originalFormData = {};

    @wire(MessageContext)
    messageContext;

    // Nebula Logger instance
    logger;

    // Address handling
    @track useSameAddress = true; // Default to same address
    @track homeAddressData = {
        parentId: '',
        addressType: 'Both', // Start with "Both" when checkbox is checked
        street: '',
        city: '',
        state: '',
        postalCode: '',
        country: ''
    };
    @track postalAddressData = {
        parentId: '',
        addressType: 'Postal',
        street: '',
        city: '',
        state: '',
        postalCode: '',
        country: ''
    };

    // Related Contact handling
    @track useSameContact = true; // Default to use same contact as Next of Kin
    @track primaryContactData = {
        parentId: '',
        contactType: 'Both', // Start with "Both" when checkbox is checked
        firstName: '',
        lastName: '',
        relationship: '',
        phone: '',
        email: '',
        isEmergencyContact: false,
        isActive: true
    };
    @track nokContactData = {
        parentId: '',
        contactType: 'NextOfKin',
        firstName: '',
        lastName: '',
        relationship: '',
        phone: '',
        email: '',
        isEmergencyContact: false,
        isActive: true
    };

    // Access control - start with false to prevent flash
    hasAccess = false;
    accessError = '';
    accessCheckComplete = false;

    // Pseudonym permission tracking
    hasPseudonymPermission = false;
    hasDuplicateData = false;

    // Duplicate record modal tracking
    @track showDuplicateModal = false;
    @track duplicateRecords = [];
    @track duplicateFieldLabels = {
        'lastName': 'Last Name',
        'firstName': 'First Name',
        'middleName': 'Middle Name',
        'preferredName': 'Preferred Name',
        'dateOfBirth': 'Date of Birth',
        'sex': 'Sex',
        'mobileNumber': 'Mobile Number',
        'homeAddress': 'Home Address',
        'nationalIdentifier': 'National Identifier',
        'patientId': 'Patient ID'
    };

    @track duplicateFieldOrder = ['lastName', 'firstName', 'middleName', 'preferredName', 
        'dateOfBirth', 'sex', 'mobileNumber', 'homeAddress', 
        'nationalIdentifier', 'patientId'];

    // Determine if pseudonymous fields should be read-only
    get isPseudonymousReadOnly() {
        return !this.hasPseudonymPermission;
    }

    // CSS class for pseudonymous name checkbox div
    get pseudonymousCheckboxClass() {
        return this.patientData.pseudonymousName 
            ? 'slds-col slds-size_1-of-3 slds-m-top_large' 
            : 'slds-col slds-size_1-of-3 slds-m-top_large slds-m-bottom_large';
    }

    // Picklist options
    @track salutationOptions = [];
    @track sexOptions = [];
    @track indigenousStatusOptions = [];
    // CodeSetBundle options are handled by terminologyPicklist components


    // Wire methods to get picklist values from schema
    @wire(getPicklistValues, { recordTypeId: '$contactRecordTypeId', fieldApiName: CONTACT_SALUTATION_FIELD })
    salutationPicklistValues({ data, error }) {
        if (data) {
            this.salutationOptions = data.values.map(item => ({
                label: item.label,
                value: item.value
            }));
        } else if (error) {
            this.logWarning('Could not load salutation picklist: ' + (error.body?.message || error.message || 'Unknown error'));
            this.saveLog();
            // Keep default values
        }
    }

    @wire(getPicklistValues, { recordTypeId: '$contactRecordTypeId', fieldApiName: CONTACT_GENDER_FIELD })
    genderPicklistValues({ data, error }) {
        if (data) {
            this.sexOptions = data.values.map(item => ({
                label: item.label,
                value: item.value
            }));
        } else if (error) {
            this.logWarning('Could not load gender picklist: ' + (error.body?.message || error.message || 'Unknown error'));
            this.saveLog();
            // Keep default values
        }
    }

    @wire(getPicklistValues, { recordTypeId: '$contactRecordTypeId', fieldApiName: CONTACT_INDIGENOUS_STATUS_FIELD })
    indigenousStatusPicklistValues({ data, error }) {
        if (data) {
            this.indigenousStatusOptions = data.values.map(item => ({
                label: item.label,
                value: item.value
            }));
        } else if (error) {
            this.logWarning('Could not load indigenous status picklist: ' + (error.body?.message || error.message || 'Unknown error'));
            this.saveLog();
        }
    }

    @wire(getObjectInfo, { objectApiName: CONTACT_OBJECT })
    contactObjectInfo({ data, error }) {
        if (data) {
            this.contactRecordTypeId = data.defaultRecordTypeId;
        } else if (error) {
            this.logWarning('Could not load contact object info: ' + (error.body?.message || error.message || 'Unknown error'));
            this.saveLog();
        }
    }

    // Event handlers for terminologyPicklist components
    handleGenderIdentityChange(event) {
        const { value, label } = event.detail;
        this.culturalData = {
            ...this.culturalData,
            genderIdentity: value
        };

        // Mark form as having unsaved changes
        this.markAsUnsaved();

        // Apply pronoun defaulting logic based on gender identity
        this.applyPronounDefaulting(value);

        this.logInfo(`Gender Identity selected: ${label} (${value})`);
    }

    handlePronounChange(event) {
        const { value, label } = event.detail;
        this.culturalData = {
            ...this.culturalData,
            pronoun: value
        };
        
        // Mark form as having unsaved changes
        this.markAsUnsaved();
        
        this.logInfo(`Pronoun selected: ${label} (${value})`);
    }

    handleIndigenousStatusChange(event) {
        const { value, label } = event.detail;
        this.culturalData = {
            ...this.culturalData,
            indigenousStatus: value
        };
        
        // Mark form as having unsaved changes
        this.markAsUnsaved();
        
        this.logInfo(`Indigenous Status selected: ${label} (${value})`);
    }

    handlePreferredLanguageChange(event) {
        const { value, label } = event.detail;
        this.culturalData = {
            ...this.culturalData,
            preferredLanguage: value
        };
        
        // Mark form as having unsaved changes
        this.markAsUnsaved();
        
        this.logInfo(`Preferred Language selected: ${label} (${value})`);
    }

    handleCountryOfBirthChange(event) {
        const { value, label } = event.detail;
        this.culturalData = {
            ...this.culturalData,
            countryOfBirth: value
        };
        
        // Mark form as having unsaved changes
        this.markAsUnsaved();
        
        this.logInfo(`Country of Birth selected: ${label} (${value})`);
    }

    /**
     * @description Handle viewduplicate event from manageIdentifiers component
     * Opens the duplicate record modal with the provided duplicate records
     * @param {Event} event - Custom event containing duplicate records in detail
     */
    handleViewDuplicate(event) {
        try {
            this.logInfo('View duplicate event received');
            
            // Extract duplicate records from event detail
            const duplicateData = event.detail.actionData;
            
            if (duplicateData && duplicateData.duplicateMatches) {
                this.duplicateRecords = duplicateData.duplicateMatches;
                this.duplicateErrorMessage = event.detail.message;
                this.showDuplicateModal = true;
                
                this.logInfo(`Opening duplicate modal with ${this.duplicateRecords.length} duplicate record(s)`);
            } else {
                this.logWarning('No duplicate records found in event detail');
            }
        } catch (error) {
            this.logError('Error handling view duplicate event: ' + (error?.message || 'Unknown error'));
            this.saveLog();
            this.showToast('Error', PATIENT_REGISTRATION_MESSAGES.UNABLE_TO_DISPLAY_DUPLICATE_RECORDS, 'error');
        }
    }

        /**
     * @description Handle duplicates found from manageIdentifiers
     * Disables the save button
     */
    handleDuplicateFound(event){
        if(event.detail.duplicateData) {
            this.disableSaveButton = true;
            this.hasDuplicateData = true;
        } else {
            this.disableSaveButton = false;
            this.hasDuplicateData = false;
        }
    }

    /**
     * @description Handle update record event from manageIdentifiers (OPV Medicare suggestions)
     * Updates patient demographics and Medicare identifier fields with suggested values from OPV
     * @param {Event} event - Custom event containing suggestions data
     */
    handleUpdateRecord(event) {
        try {
            this.logInfo('Update record event received from OPV suggestions');
            
            // Validate event structure
            if (!event || !event.detail) {
                this.logError('Invalid event structure in handleUpdateRecord');
                this.showToast('Error', PATIENT_REGISTRATION_MESSAGES.INVALID_EVENT_DATA_RECEIVED, 'error');
                return;
            }
            
            const { suggestions } = event.detail;
            
            if (!suggestions) {
                this.logWarning('No suggestions data found in event detail');
                this.showToast('Warning', PATIENT_REGISTRATION_MESSAGES.NO_SUGGESTION_DATA_AVAILABLE_TO_UPDATE, 'warning');
                return;
            }
            
            this.logInfo(`Suggestions received: ${JSON.stringify(suggestions)}`);
            
            // Update patient's First Name if givenName is provided
            if (suggestions.givenName) {
                this.patientData = {
                    ...this.patientData,
                    firstName: suggestions.givenName
                };
                this.logInfo(`Updated firstName to: ${suggestions.givenName}`);
            }
            
            // Update Medicare identifier fields via the identifiers component
            const identifiersComponent = this.refs.identifiersComponent;
            
            if (!identifiersComponent) {
                this.logError('Identifiers component not found');
                this.showToast('Error', PATIENT_REGISTRATION_MESSAGES.UNABLE_TO_FIND_IDENTIFIERS_COMPONENT, 'error');
                return;
            }
            
            this.logInfo('Identifiers component found, proceeding with updates');
            
            const medicareUpdates = {};
            
            if (suggestions.memberNumber) {
                medicareUpdates.number = suggestions.memberNumber;
                this.logInfo(`Updating Medicare number to: ${suggestions.memberNumber}`);
            }
            
            if (suggestions.memberRefNumber) {
                medicareUpdates.irn = suggestions.memberRefNumber;
                this.logInfo(`Updating Medicare IRN to: ${suggestions.memberRefNumber}`);
            }
            
            if (Object.keys(medicareUpdates).length > 0) {
                this.logInfo(`Calling updateIdentifierFields with: ${JSON.stringify(medicareUpdates)}`);
                identifiersComponent.updateIdentifierFields('medicare', medicareUpdates);
                this.logInfo('updateIdentifierFields completed successfully');
            } else {
                this.logInfo('No Medicare field updates needed');
            }
            
            // Mark form as having unsaved changes
            this.markAsUnsaved();
            
            // Add scoped notification below Medicare fields prompting user to re-verify
            if (identifiersComponent) {
                identifiersComponent.showReverificationNotification('medicare');
            }
            
            this.logInfo('Successfully updated patient details with OPV suggestions');
            
        } catch (error) {
            const errorMessage = error?.message || error?.toString() || 'Unknown error';
            const errorStack = error?.stack || 'No stack trace available';
            this.logError('Error handling update record event: ' + errorMessage);
            this.logError('Error stack: ' + errorStack);
            this.saveLog();
            this.showToast('Error', PATIENT_REGISTRATION_MESSAGES.UNABLE_TO_UPDATE_PATIENT_DETAILS.replace('{0}', errorMessage), 'error');
        }
    }

    /**
     * @description Handle close event from duplicate record modal
     * Closes the modal and clears duplicate records
     */
    handleCloseDuplicateModal() {
        try {
            this.logInfo('Closing duplicate record modal');
            this.showDuplicateModal = false;
            this.duplicateRecords = [];
        } catch (error) {
            this.logError('Error closing duplicate modal: ' + (error?.message || 'Unknown error'));
            this.saveLog();
        }
    }

    // Property to hold record type ID
    contactRecordTypeId;

    // Wire method to check user access and permissions
    @wire(checkUserAccess)
    userAccessCheck({ data, error }) {
        if (data !== undefined) {
            // User access check completed - data is now a map
            this.hasAccess = data.hasRegisterAccess;
            this.hasPseudonymPermission = data.hasPseudonymAccess;
            this.accessCheckComplete = true;
            
            if (!this.hasAccess) {
                this.accessError = ERROR_MESSAGES.ACCESS_DENIED_REGISTER_PATIENTS;
            }
        } else if (error) {
            this.logError('Error checking user access: ' + (error.body?.message || error.message || 'Unknown error'));
            this.saveLog();
            this.hasAccess = false;
            this.hasPseudonymPermission = false;
            this.accessCheckComplete = true;
            this.accessError = ERROR_MESSAGES.PERMISSION_VERIFICATION_ERROR;
        }
    }

    // Field mapping configuration - maps LWC field names to Contact API names
    fieldMapping = {
        // Patient Information fields (keys match the field names in HTML)
        'salutation': 'Salutation',
        'singleNameOnly': 'SingleNameOnly__c',
        'firstName': 'FirstName',
        'middleName': 'MiddleName',
        'lastName': 'LastName',
        'preferredName': 'PreferredName__c',
        'pseudonymousName': 'PseudonymousName__c',
        'dateOfBirth': 'Birthdate',
        'estimated': 'BirthdateAccuracyIndicator__c',
        'sex': 'Gender',
        'genderIdentity': 'GenderIdentity__c', //1
        'pronouns': 'Pronoun__c',//2
        // Contact Details fields
        'email': 'Email',
        'mobilePhone': 'MobilePhone',
        'homePhone': 'HomePhone',
        'workPhone': 'WorkPhone',
        // Cultural Background fields
        'indigenousStatus': 'IndigenousStatus__c', // 3
        'preferredLanguage': 'PreferredLanguage__c',//4
        'interpreterRequired': 'InterpreterRequired__c',
        'countryOfBirth': 'CountryOfBirth__c', // 5
        'yearOfArrival': 'DateOfArrival__c'
    };

    async connectedCallback() {
        try {
            this.template.querySelector('c-manage-related-contact').refreshMethod();
            // Initialize Nebula Logger
            this.logger = await createLogger();

            this.resetForm();

            // Subscribe to message channel for save/discard actions
            this.subscribeToMessageChannel();

            // Initialize address parentIds
            this.initializeAddressData();
            
            // Capture initial form snapshot for change detection
            this.captureFormSnapshot();
        } catch (error) {
            this.logError('Error in PatientRegistration.connectedCallback: ' + (error?.message || 'Unknown error'));
            this.saveLog();
        }
    }

    disconnectedCallback() {
        this.unsubscribeToMessageChannel();
    }

    // ========================================================================
    // Lightning Message Channel Methods
    // ========================================================================

    subscribeToMessageChannel() {
        if (!this.subscription) {
            this.subscription = subscribe(
                this.messageContext,
                UNSAVED_CHANGES_CHANNEL,
                (message) => this.handleMessage(message)
            );
            this.logInfo('Subscribed to unsaved changes channel');
        }
    }

    unsubscribeToMessageChannel() {
        if (this.subscription) {
            unsubscribe(this.subscription);
            this.subscription = null;
            this.logInfo('Unsubscribed from unsaved changes channel');
        }
    }

    handleMessage(message) {
        try {
            this.logInfo('Received message from channel');
            
            if (message.Outcome === 'Save') {
                this.handleSaveOutcome(message);
            } else if (message.Outcome === 'Discard') {
                this.handleDiscardOutcome(message);
            }
        } catch (error) {
            this.logError('[UnsavedChanges] Error in handleMessage: ' + (error?.message || 'Unknown error'));
            this.saveLog();
        }
    }

    handleSaveOutcome() {
        this.logInfo('Save action triggered from navigation');
        this.handleSave();
    }

    handleDiscardOutcome() {
        this.logInfo('Discard action triggered from navigation');
        this.closeForm();
        this.showToast('Info', INFO_MESSAGES.CHANGES_DISCARDED, 'info');
    }

    publishUnsavedChangesState() {
        const payload = {
            hasUnsaved: this.hasUnsavedChanges,
            Title: this.hasUnsavedChanges ? 'Patient Registration - Unsaved Changes' : '',
            savedRecordId: this.savedRecordId || this.patientId,
            customData: {
                formType: 'patientRegistration',
                timestamp: new Date().toISOString()
            }
        };
        
        publish(this.messageContext, UNSAVED_CHANGES_CHANNEL, payload);
        this.logInfo(`Published unsaved changes state - hasUnsaved: ${this.hasUnsavedChanges}`);
    }

    // Capture current form state as a snapshot
    captureFormSnapshot() {
        this.originalFormData = {
            patientData: JSON.parse(JSON.stringify(this.patientData)),
            contactData: JSON.parse(JSON.stringify(this.contactData)),
            culturalData: JSON.parse(JSON.stringify(this.culturalData)),
            homeAddressData: JSON.parse(JSON.stringify(this.homeAddressData)),
            postalAddressData: JSON.parse(JSON.stringify(this.postalAddressData)),
            primaryContactData: JSON.parse(JSON.stringify(this.primaryContactData)),
            nokContactData: JSON.parse(JSON.stringify(this.nokContactData)),
            useSameAddress: this.useSameAddress,
            useSameContact: this.useSameContact
        };
    }

    // Check if current form state differs from original snapshot
    hasActualChanges() {
        try {
            // Deep compare current state with original snapshot
            const currentSnapshot = {
                patientData: this.patientData,
                contactData: this.contactData,
                culturalData: this.culturalData,
                homeAddressData: this.homeAddressData,
                postalAddressData: this.postalAddressData,
                primaryContactData: this.primaryContactData,
                nokContactData: this.nokContactData,
                useSameAddress: this.useSameAddress,
                useSameContact: this.useSameContact
            };

            // Compare each data section
            const hasChanges = !this.isDeepEqual(currentSnapshot, this.originalFormData);
            return hasChanges;
        } catch (error) {
            this.logError('Error checking for changes: ' + (error?.message || 'Unknown error'));
            this.saveLog();
            // If comparison fails, assume there are changes to be safe
            return true;
        }
    }

    // Deep equality check for objects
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

    // Intelligent change detection - marks as unsaved only if actual changes exist
    markAsUnsaved() {
        if (this.autoDetectChanges) {
            const actuallyHasChanges = this.hasActualChanges();
            
            if (actuallyHasChanges && !this.hasUnsavedChanges) {
                // Changes detected, mark as unsaved
                this.hasUnsavedChanges = true;
                this.publishUnsavedChangesState();
                this.logInfo('Form marked as having unsaved changes');
            } else if (!actuallyHasChanges && this.hasUnsavedChanges) {
                // Changes were reverted, clear unsaved state
                this.hasUnsavedChanges = false;
                this.publishUnsavedChangesState();
                this.logInfo('Form changes reverted - marked as saved (no changes)');
            }
        }
    }

    markAsSaved() {
        if (this.hasUnsavedChanges) {
            this.hasUnsavedChanges = false;
            this.publishUnsavedChangesState();
            this.logInfo('Form marked as saved');
            // Capture new snapshot after save
            this.captureFormSnapshot();
        }
    }

    // ========================================================================
    // Helper Methods
    // ========================================================================

    // Generic logging helper methods for Nebula Logger
    // Note: These methods accumulate log entries without persisting
    // Call saveLog() explicitly at the end of operations or in catch blocks
    @api
    logInfo(message) {
        if (this.logger) {
            this.logger.info(message);
        }
    }

    @api
    logError(message) {
        if (this.logger) {
            this.logger.error(message);
        }
    }

    @api
    logWarning(message) {
        if (this.logger) {
            this.logger.warn(message);
        }
    }

    // Persist all accumulated log entries to database
    @api
    saveLog() {
        if (this.logger) {
            this.logger.saveLog();
        }
    }

    // Initialize address data with parentId
    @api
    initializeAddressData() {
        const parentId = this.computedParentId;

        this.homeAddressData = {
            ...this.homeAddressData,
            parentId: parentId,
            addressType: this.useSameAddress ? 'Both' : 'Home'
        };

        this.postalAddressData = {
            ...this.postalAddressData,
            parentId: parentId,
            addressType: 'Postal'
        };

        // Initialize contact data
        this.primaryContactData = {
            ...this.primaryContactData,
            parentId: parentId,
            contactType: this.useSameContact ? 'Both' : 'Primary'
        };

        this.nokContactData = {
            ...this.nokContactData,
            parentId: parentId,
            contactType: 'NextOfKin'
        };
    }

    // Patient information input change handler
    handlePatientInputChange(event) {
        try {
            if (!event || !event.target) {
                this.logWarning('[PatientRegistration] Invalid event in handlePatientInputChange');
                return;
            }

            const field = event.target.name;
            const value = event.target.type === 'checkbox' ? event.target.checked : event.target.value;

            if (!field) {
                this.logWarning('[PatientRegistration] No field name in handlePatientInputChange');
                return;
            }

            if(!this.hasDuplicateData) {
                this.disableSaveButton = false;
            } else {
                this.disableSaveButton = true;
            }
            

            // Update the patient data
            this.patientData = { ...this.patientData, [field]: value };

            // Mark form as having unsaved changes
            this.markAsUnsaved();

            if (field === 'dateOfBirth' || field === 'culturalData.yearOfArrival') {
                this.validateDateFieldOnChange(field, event.target);
            }

            // Real-time name validation for firstName, middleName, lastName, pseudonymousFirstName, pseudonymousLastName
            if (['firstName', 'middleName', 'lastName', 'pseudonymousFirstName', 'pseudonymousLastName'].includes(field)) {
                this.validateNameFieldOnChange(field, value, event.target);
            }

            // Handle special logic for Single Name Only checkbox
            if (field === 'singleNameOnly' && value) {
                this.patientData.firstName = '';
                this.patientData.middleName = '';
            }

            // Handle special logic for Pseudonymous Name checkbox
            if (field === 'pseudonymousName' && !value) {
                this.patientData.pseudonymousFirstName = '';
                this.patientData.pseudonymousLastName = '';
            }

            // Handle pronoun logic based on gender identity
            if (field === 'genderIdentity') {
                this.applyPronounDefaulting(value);
            }

            // Field updated successfully
        } catch (error) {
            const errorMsg = error?.message || error?.name || 'Unknown error in handlePatientInputChange';
            this.logError('Error in PatientRegistration.handlePatientInputChange: ' + errorMsg);
            this.saveLog();
        }
    }

    // Contact details input change handler
    handleContactInputChange(event) {
        try {
            if (!event || !event.target) {
                this.logWarning('[PatientRegistration] Invalid event in handleContactInputChange');
                return;
            }

            const field = event.target.name;
            const value = event.target.type === 'checkbox' ? event.target.checked : event.target.value;

            if (!field) {
                this.logWarning('[PatientRegistration] No field name in handleContactInputChange');
                return;
            }

            // Update the contact data
            this.contactData = { ...this.contactData, [field]: value };

            // Mark form as having unsaved changes
            this.markAsUnsaved();

            // Contact field updated successfully
        } catch (error) {
            const errorMsg = error?.message || error?.name || 'Unknown error in handleContactInputChange';
            this.logError('Error in PatientRegistration.handleContactInputChange: ' + errorMsg);
            this.saveLog();
        }
    }

    // Cultural background input change handler
    handleCulturalInputChange(event) {
        try {
            if (!event || !event.target) {
                this.logWarning('[PatientRegistration] Invalid event in handleCulturalInputChange');
                return;
            }

            const field = event.target.name;
            const value = event.target.type === 'checkbox' ? event.target.checked : event.target.value;

            if (!field) {
                this.logWarning('[PatientRegistration] No field name in handleCulturalInputChange');
                return;
            }

            // Update the cultural data
            this.culturalData = { ...this.culturalData, [field]: value };

            // Mark form as having unsaved changes
            this.markAsUnsaved();

            // Cultural field updated successfully
        } catch (error) {
            const errorMsg = error?.message || error?.name || 'Unknown error in handleCulturalInputChange';
            this.logError('Error in PatientRegistration.handleCulturalInputChange: ' + errorMsg);
            this.saveLog();
        }
    }

    // Computed properties for date constraints
    get todayDate() {
        return new Date().toISOString().split('T')[0];
    }

    get minBirthDate() {
        const date = new Date();
        date.setFullYear(date.getFullYear() - 130);
        return date.toISOString().split('T')[0];
    }

    get currentYear() {
        return new Date().getFullYear();
    }

    // Handle address checkbox change
    handleAddressCheckboxChange(event) {
        try {
            this.useSameAddress = event.target.checked;

            // Get current address data from the home address component to preserve user input
            const homeAddressComponent = this.refs.homeAddressComponent;
            let currentHomeAddressData = this.homeAddressData;

            if (homeAddressComponent && homeAddressComponent.addressData) {
                // Preserve the current address data that user has entered
                currentHomeAddressData = { ...homeAddressComponent.addressData };
            }

            if (this.useSameAddress) {
                // Set home address type to "Both" while preserving existing data
                this.homeAddressData = {
                    ...currentHomeAddressData,
                    addressType: 'Both'
                };

                // Clear postal address data when using same address
                this.postalAddressData = {
                    parentId: '',
                    addressType: 'Postal',
                    street: '',
                    city: '',
                    state: '',
                    postalCode: '',
                    country: ''
                };
            } else {
                // Set home address type to "Home" when separate addresses while preserving data
                this.homeAddressData = {
                    ...currentHomeAddressData,
                    addressType: 'Home'
                };

                // Initialize postal address with empty data if not already set
                if (!this.postalAddressData || !this.hasPostalAddressData()) {
                    this.postalAddressData = {
                        parentId: '',
                        addressType: 'Postal',
                        street: '',
                        city: '',
                        state: '',
                        postalCode: '',
                        country: ''
                    };
                }
            }

            // Address checkbox updated successfully
        } catch (error) {
            this.logError('Error handling address checkbox change: ' + (error?.message || 'Unknown error'));
            this.saveLog();
        }
    }

    // Handle related contact checkbox change
    handleContactCheckboxChange(event) {
        try {
            this.useSameContact = event.target.checked;

            // Get current contact data from the primary contact component to preserve user input
            const primaryContactComponent = this.refs.primaryContactComponent;
            let currentPrimaryContactData = this.primaryContactData;

            if (primaryContactComponent && primaryContactComponent.contactData) {
                // Preserve the current contact data that user has entered
                currentPrimaryContactData = { ...primaryContactComponent.contactData };
            }

            if (this.useSameContact) {
                // Set primary contact type to "Both" (Primary + Next of Kin) while preserving data
                this.primaryContactData = {
                    ...currentPrimaryContactData,
                    contactType: 'Both'
                };

                // Clear Next of Kin contact data when using same contact
                this.nokContactData = {
                    parentId: '',
                    contactType: 'NextOfKin',
                    firstName: '',
                    lastName: '',
                    relationship: '',
                    phone: '',
                    email: '',
                    isEmergencyContact: false,
                    isActive: true
                };
            } else {
                // Set primary contact type to "Primary" when separate contacts while preserving data
                this.primaryContactData = {
                    ...currentPrimaryContactData,
                    contactType: 'Primary'
                };

                // Initialize Next of Kin with empty data if not already set
                if (!this.nokContactData || !this.hasNokContactData()) {
                    this.nokContactData = {
                        parentId: '',
                        contactType: 'NextOfKin',
                        firstName: '',
                        lastName: '',
                        relationship: '',
                        phone: '',
                        email: '',
                        isEmergencyContact: false,
                        isActive: true
                    };
                }
            }

            // Contact checkbox updated successfully
        } catch (error) {
            this.logError('Error handling contact checkbox change: ' + (error?.message || 'Unknown error'));
            this.saveLog();
        }
    }

    // Get computed parentId for address components
    get computedParentId() {
        return this.recordId || 'temp-patient-id';
    }

    // Get address data for saving
    // Note: This should only be called AFTER validation has passed
    @api
    getAddressesForSave() {
        const addresses = [];

        // Get home address data from the component using child's exposed API
        const homeAddressComponent = this.refs.homeAddressComponent;
        if (homeAddressComponent && homeAddressComponent.hasAddressData()) {
            const homeData = homeAddressComponent.getAddressData();
            if (homeData) {
                addresses.push({
                    ...homeData,
                    parentId: this.computedParentId,
                    addressType: this.useSameAddress ? 'Both' : 'Home'
                });
            }
        }

        // Get postal address data if using separate addresses
        if (!this.useSameAddress) {
            const postalAddressComponent = this.refs.postalAddressComponent;
            if (postalAddressComponent && postalAddressComponent.hasAddressData()) {
                const postalData = postalAddressComponent.getAddressData();
                if (postalData) {
                    addresses.push({
                        ...postalData,
                        parentId: this.computedParentId,
                        addressType: 'Postal'
                    });
                }
            }
        }

        return addresses;
    }

    // Helper to check if postal address has data (used in checkbox logic)
    hasPostalAddressData() {
        if (!this.postalAddressData) return false;
        const { street, city, state, postalCode, country } = this.postalAddressData;
        return [street, city, state, postalCode, country].some(value =>
            value && typeof value === 'string' && value.trim() !== ''
        );
    }

    // Helper to check if Next of Kin contact has data (used in checkbox logic)
    hasNokContactData() {
        if (!this.nokContactData) return false;
        const { lastName } = this.nokContactData;
        return lastName && lastName.trim() !== '';
    }

    // Get related contacts for saving
    // Note: This should only be called AFTER validation has passed
    @api
    getContactsForSave() {
        const contacts = [];

        // Get primary contact data from the component using child's exposed API
        const primaryContactComponent = this.refs.primaryContactComponent;
        if (primaryContactComponent && primaryContactComponent.hasContactData()) {
            const primaryData = primaryContactComponent.getContactData();
            if (primaryData && primaryData.contactData) {
                const contactData = primaryData.contactData;
                // Map frontend field names to backend field names
                const mappedContactData = {
                    firstName: contactData.firstName,
                    lastName: contactData.lastName,
                    relationship: contactData.relationship,
                    phone: contactData.primaryPhone, // Map primaryPhone to phone
                    alternatePhone: contactData.alternatePhone,
                    email: contactData.email,
                    isEmergencyContact: contactData.isEmergencyContact || false,
                    isActive: contactData.isActive !== false, // Default to true
                    parentId: this.computedParentId,
                    contactType: this.useSameContact ? 'Both' : 'Primary',
                    addressData: primaryData.addressData || {}
                };

                contacts.push(mappedContactData);
            }
        }

        // Get Next of Kin contact data if using separate contacts
        if (!this.useSameContact) {
            const nokContactComponent = this.refs.nokContactComponent;
            if (nokContactComponent && nokContactComponent.hasContactData()) {
                const nokData = nokContactComponent.getContactData();
                if (nokData && nokData.contactData) {
                    const contactData = nokData.contactData;
                    // Map frontend field names to backend field names
                    const mappedContactData = {
                        firstName: contactData.firstName,
                        lastName: contactData.lastName,
                        relationship: contactData.relationship,
                        phone: contactData.primaryPhone, // Map primaryPhone to phone
                        alternatePhone: contactData.alternatePhone,
                        email: contactData.email,
                        isEmergencyContact: contactData.isEmergencyContact || false,
                        isActive: contactData.isActive !== false, // Default to true
                        parentId: this.computedParentId,
                        contactType: 'NextOfKin',
                        addressData: nokData.addressData || {}
                    };
                    contacts.push(mappedContactData);
                }
            }
        }

        return contacts;
    }

    // Get identifiers for saving
    // Note: This should only be called AFTER validation has passed
    @api
    getIdentifiersForSave() {
        const identifiersComponent = this.refs.identifiersComponent;
        if (!identifiersComponent) {
            this.logInfo('No identifiers component found');
            return {};
        }

        // Use the 'identifiers' getter (not 'validatedIdentifiers') to avoid double validation
        // Validation should already be done via validate() method before calling this
        const identifierData = identifiersComponent.identifiers;
        
        this.logInfo('Retrieved identifier data for save');
        return identifierData || {};
    }

    // Get all form data for saving (addresses + contacts + patient data + identifiers)
    @api
    getAllFormDataForSave() {
        const formData = {
            patientData: this.patientData,
            contactDetails: this.contactData,
            culturalBackground: this.culturalData,
            addresses: this.getAddressesForSave(),
            relatedContacts: this.getContactsForSave(),
            identifiers: this.getIdentifiersForSave(),
            formSettings: {
                useSameAddress: this.useSameAddress,
                useSameContact: this.useSameContact
            }
        };
        
        return formData;
    }

    // Apply pronoun defaulting logic based on gender identity per JIRA requirements
    async applyPronounDefaulting(genderIdentityId) {
        try {
            // Only set pronouns if pronouns field is empty (per JIRA requirement)
            if (!this.culturalData.pronoun && genderIdentityId) {

                this.logInfo(`Attempting to default pronoun for gender identity: ${genderIdentityId}`);

                // Get the pronoun based on client-side mapping logic
                const defaultPronounId = await this.getDefaultPronounForGender(genderIdentityId);

                if (defaultPronounId) {
                    // Set the pronoun to the CodeSetBundle ID
                    this.culturalData = {
                        ...this.culturalData,
                        pronoun: defaultPronounId
                    };

                    this.logInfo(`Pronoun defaulted from client-side mapping: ${genderIdentityId} -> ${defaultPronounId}`);

                    // Force update the pronoun terminology selector after next tick
                    Promise.resolve().then(() => {
                        this.forceUpdatePronounSelector();
                    });
                } else {
                    this.logInfo(`No default pronoun mapping found for gender identity: ${genderIdentityId}`);
                }
            }
        } catch (error) {
            this.logError('Error in pronoun defaulting: ' + (error?.message || 'Unknown error'));
            this.saveLog();
        }
    }

    // Client-side pronoun defaulting based on gender identity
    async getDefaultPronounForGender(genderIdentityId) {
        try {
            if (!genderIdentityId) {
                return null;
            }

            this.logInfo(`Starting pronoun mapping for gender ID: ${genderIdentityId}`);

            // Get gender bundles to find the name
            let genderOptions;
            try {
                genderOptions = await getCodeSetBundleOptions({
                    valueSetId: 'GenderIdentity' // Correct valueSetId for gender
                });
            } catch (error) {
                this.logWarning('Could not load gender options, trying alternative approach: ' + error.message);
                // Fallback: try to get from the gender selector component if available
                const genderSelector = this.template.querySelector('c-terminology-selector[data-field="genderIdentity"]');
                if (genderSelector && genderSelector.options) {
                    genderOptions = genderSelector.options;
                } else {
                    this.logError('Cannot access gender options for mapping');
                    return null;
                }
            }

            // Find the gender option by ID
            const genderOption = genderOptions.find(option => option.value === genderIdentityId);
            if (!genderOption) {
                this.logInfo(`Gender option not found for ID: ${genderIdentityId}`);
                return null;
            }

            const genderName = genderOption.label?.toLowerCase() || '';
            this.logInfo(`Found gender name: "${genderName}" for ID: ${genderIdentityId}`);

            // Simple mapping: Female → She/Her/Hers, Male → He/Him/His
            let targetPronounName = null;
            if (genderName.includes('female')) {
                targetPronounName = 'She/Her/Hers';
            } else if (genderName.includes('male') && !genderName.includes('female')) {
                targetPronounName = 'He/Him/His';
            }

            if (!targetPronounName) {
                this.logInfo(`No pronoun mapping for gender: "${genderName}"`);
                return null;
            }

            this.logInfo(`Target pronoun name: ${targetPronounName}`);

            // Get pronoun bundles to find the matching ID
            let pronounOptions;
            try {
                pronounOptions = await getCodeSetBundleOptions({
                    valueSetId: 'Pronoun' // Correct valueSetId for pronouns
                });
            } catch {
                this.logWarning('Could not load pronoun options, trying alternative approach');
                // Fallback: try to get from the pronoun selector component if available
                const pronounSelector = this.template.querySelector('c-terminology-selector[data-field="pronoun"]');
                if (pronounSelector && pronounSelector.options) {
                    pronounOptions = pronounSelector.options;
                } else {
                    this.logError('Cannot access pronoun options for mapping');
                    return null;
                }
            }

            // Find the matching pronoun option (case-insensitive)
            const pronounOption = pronounOptions.find(option =>
                option.label?.toLowerCase() === targetPronounName.toLowerCase()
            );

            if (pronounOption) {
                this.logInfo(`Successfully mapped gender "${genderName}" to pronoun "${targetPronounName}" (ID: ${pronounOption.value})`);
                return pronounOption.value;
            } else {
                this.logInfo(`Pronoun option "${targetPronounName}" not found in available options`);
                // Log available pronoun options for debugging
                this.logInfo(`Available pronoun options: ${pronounOptions.map(opt => opt.label).join(', ')}`);
                return null;
            }

        } catch (error) {
            this.logError('Error in client-side pronoun mapping: ' + (error?.message || 'Unknown error'));
            this.saveLog();
            return null;
        }
    }

    // Force update the pronoun terminology selector to reflect the defaulted value
    forceUpdatePronounSelector() {
        try {
            // Find the pronoun terminology selector component
            const pronounSelector = this.template.querySelector('c-terminology-selector[data-field="pronoun"]');
            if (pronounSelector && typeof pronounSelector.setValue === 'function') {
                    pronounSelector.setValue(this.culturalData.pronoun);
            }
        } catch (error) {
            this.logError('Error updating pronoun selector: ' + (error?.message || 'Unknown error'));
            this.saveLog();
        }
    }

    // Helper methods for child components (removed as per requirements)
    // getHomeAddressData and getRelatedContactData removed as addresses and related contacts
    // will be handled in separate user stories


    // Save handler
    async handleSave(event) {
        try {
            // Prevent default form submission to avoid page refresh
            if (event) {
                event.preventDefault();
            }

            this.isLoading = true;
            this.disableSaveButton = true;
            // Patient save initiated

            // Validate addresses first (if components exist and have data)
            const homeAddressComponent = this.refs.homeAddressComponent;
            if (homeAddressComponent && homeAddressComponent.hasAddressData()) {
                if (!homeAddressComponent.validateAddress()) {
                    // Validation failed - lightning-input-address will show native validation errors
                    // No toast needed - the required fields will show inline validation messages
                    this.logError('Home address validation failed - required fields not completed');
                    this.isLoading = false;
                    this.disableSaveButton = false;
                    return;
                }
                this.logInfo('Home address validation passed');
            }

            // Validate postal address if using separate addresses
            if (!this.useSameAddress) {
                const postalAddressComponent = this.refs.postalAddressComponent;
                if (postalAddressComponent && postalAddressComponent.hasAddressData()) {
                    if (!postalAddressComponent.validateAddress()) {
                        // Validation failed - lightning-input-address will show native validation errors
                        // No toast needed - the required fields will show inline validation messages
                        this.logError('Postal address validation failed - required fields not completed');
                        this.isLoading = false;
                        this.disableSaveButton = false;
                        return;
                    }
                    this.logInfo('Postal address validation passed');
                }
            }

            // Validate related contacts (if components exist and have data)
            const primaryContactComponent = this.refs.primaryContactComponent;
            if (primaryContactComponent && primaryContactComponent.hasContactData()) {
                if (!primaryContactComponent.validateContact()) {
                    // Get detailed error message from child component or use custom label
                    const errorMessage = primaryContactComponent.getValidationErrorMessage() || VALIDATION_MESSAGES.MANDATORY_FIELD_ERROR;
                    this.showToast('Error', errorMessage, 'error');
                    this.logError('Primary contact validation failed: ' + errorMessage);
                    this.isLoading = false;
                    this.disableSaveButton = false;
                    return;
                }
                this.logInfo('Primary contact validation passed');
            }

            // Validate Next of Kin if using separate contacts
            if (!this.useSameContact) {
                const nokContactComponent = this.refs.nokContactComponent;
                if (nokContactComponent && nokContactComponent.hasContactData()) {
                    if (!nokContactComponent.validateContact()) {
                        // Get detailed error message from child component or use custom label
                        const errorMessage = nokContactComponent.getValidationErrorMessage() || VALIDATION_MESSAGES.MANDATORY_FIELD_ERROR;
                        this.showToast('Error', errorMessage, 'error');
                        this.logError('Next of Kin contact validation failed: ' + errorMessage);
                        this.isLoading = false;
                        this.disableSaveButton = false;
                        return;
                    }
                    this.logInfo('Next of Kin contact validation passed');
                }
            }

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
                            this.showToast('Error', PATIENT_REGISTRATION_MESSAGES.PLEASE_FIX_IDENTIFIER_VALIDATION_ERRORS_BEFORE_SAVING, 'error');
                        }
                    } else {
                        // Fallback to generic message
                        this.showToast('Error', PATIENT_REGISTRATION_MESSAGES.PLEASE_FIX_IDENTIFIER_VALIDATION_ERRORS_BEFORE_SAVING, 'error');
                    }
                    this.logError('Identifier validation failed: ' + identifierValidation.message);
                    this.isLoading = false;
                    this.disableSaveButton = false;
                    return;
                }
                
                this.logInfo('Identifier validation passed or no data provided');
            }

            // Prepare all form data for save
            // Note: All child components now use exposed getters to avoid double validation
            const allFormData = this.getAllFormDataForSave();

            // Proceed with save - validation handled by real-time onChange + Apex validation
            try {
                // Prepare Contact record for save - map LWC field names to API field names
                const contactRecord = this.mapFieldsToApiNames();

                // Basic validation - ensure we have required fields
                if (!contactRecord || Object.keys(contactRecord).length === 0) {
                    this.showToast('Error', PATIENT_REGISTRATION_MESSAGES.NO_DATA_TO_SAVE_PLEASE_FILL_IN_FORM_FIELDS, 'error');
                    return;
                }

                // Contact record prepared for save

                // Prepare data for Apex call

                // Clean data to remove undefined values and ensure JSON serialization works
                let cleanedFormData;
                try {
                    cleanedFormData = JSON.parse(JSON.stringify(allFormData));
                } catch (stringifyError) {
                    this.logError('Error serializing form data: ' + (stringifyError?.message || 'Unknown error'));
                    this.saveLog();
                    this.showToast('Error', PATIENT_REGISTRATION_MESSAGES.UNABLE_TO_PREPARE_FORM_DATA_FOR_SAVE, 'error');
                    return;
                }

                // Convert empty strings to null for date fields (Apex Date fields cannot deserialize empty strings)
                if (cleanedFormData.patientData && cleanedFormData.patientData.dateOfBirth === '') {
                    cleanedFormData.patientData.dateOfBirth = null;
                }
                if (cleanedFormData.culturalBackground && cleanedFormData.culturalBackground.yearOfArrival === '') {
                    cleanedFormData.culturalBackground.yearOfArrival = null;
                }

                // Use the robust save method with complete data
                const registrationDataJson = JSON.stringify(cleanedFormData);

                const result = await savePatientRegistration({ registrationDataJson: registrationDataJson });

                // Process Apex response

                // Check if result exists and has expected structure
                if (result && result.success) {
                    // Set the patientId for future operations (avoid reassigning @api recordId)
                    if (result.patientId) {
                        this.patientId = result.patientId;
                        this.savedRecordId = result.patientId;
                        
                        // Save identifiers separately if any exist
                        await this.saveIdentifiersForPatient(result.patientId, allFormData.identifiers);
                        
                        // Mark form as saved and publish state
                        this.markAsSaved();
                        
                        // Build patient full name for success message
                        const patientName = this.getPatientFullName();
                        
                        // Format success message using custom label - replace {0} with patient name
                        const successMessage = SUCCESS_MESSAGES.ACCOUNT_RECORD_CREATED.replace('{0}', patientName);
                        
                        this.showToast('Success', successMessage, 'success');
                        
                        // Navigate to the saved patient record and close current tab
                        await this.navigateToRecordAndCloseTab(result.patientId);
                    }

                    // Patient save completed successfully
                } else {
                    // Handle case where result is null/undefined or success is false
                    const errorMessage = result && result.error ? result.error : 'An unexpected error occurred while saving the patient';
                    this.showToast('Error', errorMessage, 'error');
                    this.logError('Patient save failed: ' + errorMessage);
                    this.saveLog();

                }
            } catch (apexError) {
                // Handle Apex call exceptions
                const errorMessage = apexError.body && apexError.body.message ? apexError.body.message : 'Failed to save patient. Please try again.';
                this.showToast('Error', errorMessage, 'error');
                this.logError('Apex call exception in PatientRegistration.handleSave: ' + errorMessage);
                this.saveLog();

            }
        } catch (error) {
            this.logError('Error in PatientRegistration.handleSave: ' + (error?.message || 'Unknown error'));
            this.saveLog();
            this.showToast('Error', PATIENT_REGISTRATION_MESSAGES.AN_ERROR_OCCURRED_WHILE_SAVING, 'error');

        } finally {
            this.isLoading = false;
            this.disableSaveButton = false;
        }
    }

    /**
     * Save identifiers for the patient using ManageIdentifiersController
     * @param {String} patientId - ID of the created patient
     * @param {Object} identifiersData - Identifier data from the form
     */
    async saveIdentifiersForPatient(patientId, identifiersData) {
        try {
            // Check if we have identifier data to save
            if (!identifiersData || Object.keys(identifiersData).length === 0) {
                this.logInfo('No identifier data to save');
                return;
            }

            this.logInfo('Saving identifiers for patient: ' + patientId);
            
            // Call ManageIdentifiersController.savePatientIdentifiers
            const identifierResult = await savePatientIdentifiers({
                patientId: patientId,
                identifiers: identifiersData
            });

            if (identifierResult) {
                this.logInfo('Identifiers saved successfully: ' + identifierResult);
            }

        } catch (identifierError) {
            // Log the error but don't block the main save flow
            const errorMessage = identifierError.body?.message || identifierError.message || 'Failed to save identifiers';
            this.logError('Error saving identifiers: ' + errorMessage);
            this.saveLog();
            
            // Show warning toast but don't stop the process
            this.showToast('Warning', PATIENT_REGISTRATION_MESSAGES.PATIENT_SAVED_BUT_IDENTIFIERS_FAILED_TO_SAVE.replace('{0}', errorMessage), 'warning');
        }
    }

    // Cancel handler - shows confirmation if there are unsaved changes
    handleCancel() {
        try {
            this.logInfo('Cancel button clicked');
            
            if (this.hasUnsavedChanges) {
                // Show confirmation dialog
                // Note: lightning:unsavedChanges can only be triggered by actual browser navigation
                // (tab close, back button, etc.) - NOT programmatically via LWC/Aura
                // SSR guard: confirm() is not available during server-side rendering
                const userChoice = globalThis.confirm?.(
                    '⚠︝  UNSAVED CHANGES\n\n' +
                    'You have unsaved changes in the Patient Registration form.\n\n' +
                    '• Click OK to DISCARD changes and close\n' +
                    '• Click Cancel to CONTINUE EDITING\n\n' +
                    '💡 Tip: Click "Save Patient" to keep your changes.'
                );
                
                if (userChoice) {
                    // User chose to discard - publish Discard outcome
                    const payload = {
                        Outcome: 'Discard',
                        hasUnsaved: false,
                        Title: '',
                        customData: {
                            source: 'cancelButton',
                            componentName: 'patientRegistration'
                        }
                    };
                    
                    publish(this.messageContext, UNSAVED_CHANGES_CHANNEL, payload);
                    
                    // Clear state and close
                    this.hasUnsavedChanges = false;
                    this.logInfo('User discarded changes via cancel button');
                    this.closeForm();
                    this.showToast('Info', INFO_MESSAGES.CHANGES_DISCARDED, 'info');
                } else {
                    // User chose to keep editing
                    this.logInfo('User chose to continue editing');
                    this.showToast(
                        'Editing Resumed',
                        'You can continue editing. Click "Save Patient" when ready.',
                        'info'
                    );
                }
            } else {
                // No unsaved changes, close immediately
                this.closeForm();
            }
        } catch (error) {
            this.logError('Error in PatientRegistration.handleCancel: ' + (error?.message || 'Unknown error'));
            this.saveLog();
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

    // Form validation with custom business rules
    @api
    validateForm() {
        let isValid = true;
        const allFields = [...this.template.querySelectorAll('lightning-input, lightning-combobox')];

        // Standard field validation
        allFields.forEach(field => {
            if (!field.checkValidity()) {
                field.reportValidity();
                isValid = false;
            }
        });

        // Custom name field validation with regex
        isValid = this.validateNameFields() && isValid;

        // Date validation
        isValid = this.validateDates() && isValid;

        return isValid;
    }

    // Validate name fields with regex pattern
    @api
    validateNameFields() {
        // Original regex pattern - do not change
        const nameRegex = /^(?=.*[a-zA-Z0-9])[a-zA-Z0-9\s'-]+$/;
        let isValid = true;

        // Handle singleNameOnly case - only validate lastName
        if (this.patientData.singleNameOnly) {
            const lastName = this.patientData.lastName;
            if (this.isNotBlank(lastName) && !nameRegex.test(lastName)) {
                isValid = false;
            }
        } else {
            // Validate all name fields for normal case
            const nameFields = ['firstName', 'middleName', 'lastName'];
            nameFields.forEach(fieldName => {
                const fieldValue = this.patientData[fieldName];
                if (fieldValue && fieldValue.trim() !== '' && !nameRegex.test(fieldValue)) {
                    isValid = false;
                }
            });
        }

        // Validate pseudonymous name fields if checkbox is checked
        if (this.patientData.pseudonymousName) {
            const pseudonymousFields = ['pseudonymousFirstName', 'pseudonymousLastName'];
            pseudonymousFields.forEach(fieldName => {
                const fieldValue = this.patientData[fieldName];
                if (fieldValue && fieldValue.trim() !== '' && !nameRegex.test(fieldValue)) {
                    isValid = false;
                }
            });
        }

        return isValid;
    }

    // Helper method to check if string is not blank (mimics Apex String.isNotBlank)
    @api
    isNotBlank(str) {
        return str != null && str.trim().length > 0;
    }

    // Validate date field using existing validateDates logic
    validateDateFieldOnChange(field, inputElement) {
        try {
            // Clear any previous custom validity
            inputElement.setCustomValidity('');

            // Call your existing validateDates method to check overall validity
            const isValid = this.validateDates();

            // If validation failed, show field-specific error
            if (!isValid) {
                if (field === 'dateOfBirth' && this.patientData.dateOfBirth) {
                    // Re-check just the birth date to confirm it's the issue
                    const birthDate = new Date(this.patientData.dateOfBirth);
                    const today = new Date();
                    const minDate = new Date();
                    minDate.setFullYear(today.getFullYear() - 130);

                    if (birthDate > today || birthDate < minDate) {
                        inputElement.setCustomValidity('Date of Birth must be between today and 130 years ago');
                    }
                } else if (field === 'culturalData.yearOfArrival' && this.culturalData.yearOfArrival) {
                    // Re-check just the arrival date to confirm it's the issue
                    const arrivalDate = new Date(this.culturalData.yearOfArrival);
                    const today = new Date();

                    if (arrivalDate > today) {
                        inputElement.setCustomValidity('Arrival date cannot be in the future');
                    }
                }
            }

            inputElement.reportValidity();
        } catch (error) {
            this.logError('Error validating date field: ' + (error?.message || 'Unknown error'));
            this.saveLog();
            inputElement.setCustomValidity(VALIDATION_MESSAGES.INVALID_FORMAT);
            inputElement.reportValidity();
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
            this.logError(`Error validating ${fieldName}: ` + (error?.message || 'Unknown error'));
            this.saveLog();
        }
    }

    // Validate date fields
    @api
    validateDates() {
        let isValid = true;

        // Date validation for birthdate
        if (this.patientData.dateOfBirth) {
            const birthDate = new Date(this.patientData.dateOfBirth);
            const today = new Date();
            const minDate = new Date();
            minDate.setFullYear(today.getFullYear() - 130);

            if (birthDate > today || birthDate < minDate) {
                isValid = false;
            }
        }

        // Validate arrival date
        if (this.culturalData.yearOfArrival) {
            const arrivalDate = new Date(this.culturalData.yearOfArrival);
            const today = new Date();

            if (arrivalDate > today) {
                isValid = false;
            }
        }

        return isValid;
    }

    // Map form fields to API field names
    mapFieldsToApiNames() {
        const contactRecord = {};

        // Map patient data
        Object.keys(this.patientData).forEach(key => {
            const apiField = this.fieldMapping[key];
            if (apiField) {
                contactRecord[apiField] = this.patientData[key];
            }
        });

        // Map contact data
        Object.keys(this.contactData).forEach(key => {
            const apiField = this.fieldMapping[key];
            if (apiField) {
                contactRecord[apiField] = this.contactData[key];
            }
        });

        // Map cultural data
        Object.keys(this.culturalData).forEach(key => {
            const apiField = this.fieldMapping[key];
            if (apiField) {
                contactRecord[apiField] = this.culturalData[key];
            }
        });

        return contactRecord;
    }

    // Get user-friendly field labels
    getFieldLabel(fieldName) {
        const labels = {
            firstName: 'First Name',
            middleName: 'Middle Name',
            lastName: 'Last Name',
            pseudonymousFirstName: 'Pseudonymous First Name',
            pseudonymousLastName: 'Pseudonymous Last Name'
        };
        return labels[fieldName] || fieldName;
    }

    // Get patient full name for display
    getPatientFullName() {
        if (!this.patientData) {
            return 'Patient';
        }

        // Handle Single Name Only case
        if (this.patientData.singleNameOnly) {
            return this.patientData.lastName || 'Patient';
        }

        // Build full name from parts
        const nameParts = [];
        
        if (this.patientData.firstName) {
            nameParts.push(this.patientData.firstName);
        }
        if (this.patientData.middleName) {
            nameParts.push(this.patientData.middleName);
        }
        if (this.patientData.lastName) {
            nameParts.push(this.patientData.lastName);
        }

        return nameParts.length > 0 ? nameParts.join(' ') : 'Patient';
    }

    // Reset form
    resetForm() {
        try {
            // Reset all data objects to empty state
            this.patientData = {
                salutation: '',
                singleNameOnly: false,
                firstName: '',
                middleName: '',
                lastName: '',
                preferredName: '',
                pseudonymousName: false,
                pseudonymousFirstName: '',
                pseudonymousLastName: '',
                dateOfBirth: '',
                estimated: false,
                sex: ''
            };

            this.contactData = {
                email: '',
                mobilePhone: '',
                homePhone: '',
                workPhone: ''
            };

            this.culturalData = {
                genderIdentity: '',
                pronoun: '',
                indigenousStatus: '',
                preferredLanguage: '',
                interpreterRequired: false,
                countryOfBirth: '',
                yearOfArrival: ''
            };

            // Reset address data
            this.homeAddressData = {
                parentId: '',
                addressType: 'Both',
                street: '',
                city: '',
                state: '',
                postalCode: '',
                country: ''
            };

            this.postalAddressData = {
                parentId: '',
                addressType: 'Postal',
                street: '',
                city: '',
                state: '',
                postalCode: '',
                country: ''
            };

            // Reset contact data
            this.primaryContactData = {
                parentId: '',
                contactType: 'Both',
                firstName: '',
                lastName: '',
                relationship: '',
                phone: '',
                email: '',
                isEmergencyContact: false,
                isActive: true
            };

            this.nokContactData = {
                parentId: '',
                contactType: 'NextOfKin',
                firstName: '',
                lastName: '',
                relationship: '',
                phone: '',
                email: '',
                isEmergencyContact: false,
                isActive: true
            };

            // Reset checkboxes to default state
            this.useSameAddress = true;
            this.useSameContact = true;

            // Reset child components
            this.resetChildComponents();
            
            // Capture form snapshot after reset
            this.captureFormSnapshot();

            // Form reset completed
        } catch (error) {
            this.logError('Error resetting form: ' + (error?.message || 'Unknown error'));
            this.saveLog();
        }
    }

    // Reset child components
    resetChildComponents() {
        try {
            // Reset address components
            const homeAddressComponent = this.refs.homeAddressComponent;
            if (homeAddressComponent && typeof homeAddressComponent.resetAddress === 'function') {
                homeAddressComponent.resetAddress();
            }

            const postalAddressComponent = this.refs.postalAddressComponent;
            if (postalAddressComponent && typeof postalAddressComponent.resetAddress === 'function') {
                postalAddressComponent.resetAddress();
            }

            // Reset related contact components
            const primaryContactComponent = this.refs.primaryContactComponent;
            if (primaryContactComponent && typeof primaryContactComponent.resetContact === 'function') {
                primaryContactComponent.resetContact();
            }

            const nokContactComponent = this.refs.nokContactComponent;
            if (nokContactComponent && typeof nokContactComponent.resetContact === 'function') {
                nokContactComponent.resetContact();
            }

            // Reset identifiers component
            const identifiersComponent = this.refs.identifiersComponent;
            if (identifiersComponent && typeof identifiersComponent.resetIdentifiers === 'function') {
                identifiersComponent.resetIdentifiers();
            }
        } catch (error) {
            this.logError('Error resetting child components: ' + (error?.message || 'Unknown error'));
            this.saveLog();
        }
    }

    // Navigate to created record and close current tab
    async navigateToRecordAndCloseTab(recordId) {
        try {
            this.logInfo('Starting navigation to patient record: ' + recordId);
            
            // Get the current focused tab info before navigation
            const { tabId } = await getFocusedTabInfo();
            this.logInfo('Current PatientRegistration tab ID: ' + tabId);
            
            // Open the Person Account record in a new tab using workspace API
            // Person Accounts are Account objects in Salesforce
            const newTab = await openTab({
                recordId: recordId,
                focus: true  // Focus on the newly opened tab
            });
            
            this.logInfo('Opened new tab for patient record: ' + newTab.tabId);
            
            // Close the PatientRegistration tab after the new tab is opened
            if (tabId) {
                await closeTab(tabId);
                this.logInfo('Successfully closed PatientRegistration tab');
            }
        } catch (error) {
            this.logError('Navigation or tab close error: ' + (error?.message || 'Unknown error'));
            this.saveLog();
            
            // Fallback: Try NavigationMixin if workspace API fails
            try {
                this.logInfo('Attempting fallback navigation using NavigationMixin');
                
                await this[NavigationMixin.Navigate]({
                    type: 'standard__recordPage',
                    attributes: {
                        recordId: recordId,
                        objectApiName: 'Account',  // Person Accounts are Account objects
                        actionName: 'view'
                    }
                });
                
                // Try to close the current tab
                const { tabId } = await getFocusedTabInfo();
                if (tabId) {
                    await closeTab(tabId);
                }
            } catch (fallbackError) {
                this.logError('Fallback navigation failed: ' + (fallbackError?.message || 'Unknown error'));
                this.saveLog();
                this.showToast('Info', PATIENT_REGISTRATION_MESSAGES.PATIENT_SAVED_SUCCESSFULLY_PLEASE_NAVIGATE_MANUALLY, 'info');
            }
        }
    }
    
    // Legacy method kept for backward compatibility (unused)
   

    // Navigate to home or close tab
    @api
    navigateToHome() {
        try {
            // If opened in a workspace tab, close the current tab
            if (this.isInConsoleTab()) {
                this.closeCurrentTab();
            }
        } catch (error) {
            this.logError('Navigation error on cancel: ' + (error?.message || 'Unknown error'));
            this.saveLog();
            // Show a toast message to inform the user
            this.showToast('Info', PATIENT_REGISTRATION_MESSAGES.PLEASE_CLOSE_TAB_MANUALLY_OR_NAVIGATE_USING_APP, 'info');
        }
    }

    // Check if component is running in a console tab
    isInConsoleTab() {
        try {
            return typeof window !== 'undefined' &&
                typeof globalThis?.sforce !== 'undefined' &&
                globalThis.sforce.console &&
                globalThis.sforce.console.isInConsole();
        } catch {
            return false;
        }
    }

    // Close current console tab (legacy method for backward compatibility)
    closeCurrentTab() {
        try {
            if (globalThis?.sforce?.console) {
                globalThis.sforce.console.getEnclosingTabId(function (result) {
                    if (result.success) {
                        globalThis.sforce.console.closeTab(result.id);
                    }
                });
            }
        } catch (error) {
            this.logError('Error closing tab: ' + (error?.message || 'Unknown error'));
            this.saveLog();
        }
    }

    // Show toast message
    @api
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
    get showFirstName() {
        return !this.patientData.singleNameOnly;
    }

    get showMiddleName() {
        return !this.patientData.singleNameOnly;
    }

    // Demographics data for identifiers component
    get demographicsData() {
        // Add null check for patientData
        if (!this.patientData) {
            return {
                recordId: this.recordId || this.patientId || '',
                firstName: '',
                lastName: '',
                dob: '',
                sex: '',
                singleNameOnly: false
            };
        }
        
        return {
            recordId: this.recordId || this.patientId || '',
            firstName: this.patientData.firstName || '',
            lastName: this.patientData.lastName || '',
            dob: this.patientData.dateOfBirth || '',
            sex: this.patientData.sex || '',
            singleNameOnly: this.patientData.singleNameOnly || false
        };
    }


    // Date constraint getters - removed duplicate todayDate and minBirthDate getters
}