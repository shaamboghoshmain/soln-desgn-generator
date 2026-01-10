//ManageRelatedContact.js
import { LightningElement, track, api } from 'lwc';
//import getPartyRoleRelationOptions from '@salesforce/apex/ManageRelatedContactController.getPartyRoleRelationOptions';
import { VALIDATION_MESSAGES } from 'c/labelUtils';


export default class ManageRelatedContact extends LightningElement {
 //  @api personAccountId; // PersonAccount ID for existing patient

   @api title = '';
   @api hideCard = false; // Hide card wrapper for embedded use

    @track contactData = {
        contactType : '',
        firstName: '',
        lastName: '',
        relationship: '',
        primaryPhone: '',
        alternatePhone: '',
        email: '',
        personAccountId: ''
    };

    // Track if any field has been touched/has data - determines if required validation should be applied
    @track hasAnyData = false;

    get showTitle() {
        return this.title && this.title.trim() !== '';
    }

    // Getter to determine if fields should be required
    // Fields become required only if the user has started entering ANY data in the contact section
    get isFieldRequired() {
        return this.hasAnyData;
    }

    @track addressData = {};
    @track hasExistingAddress = false;
    @track isLoading = false;
    @track partyRoleRelationOptions = [];
    @track showValidationErrors = false;
    @track validationErrorMessage = '';

    // Auto-load contact data when component connects or personAccountId changes
   /* connectedCallback() {
        this.loadPartyRoleRelationOptions();
    }*/

   @api
    get personAccountId() {
        return this._personAccountId;
    }

    set personAccountId(value) {
        this._personAccountId = value;
    }

    // Load PartyRoleRelation options for relationship dropdown


    @api
    validateContact() {
        let isValid = true;
        const errorMessages = [];

        // HZPM-653: Only validate if user has entered ANY data in the contact section
        // If no data entered at all, validation passes (contact is optional)
        if (!this.hasAnyData) {
            this.showValidationErrors = false;
            this.validationErrorMessage = '';
            return true; // No data entered, so validation passes
        }

        // If user HAS entered some data, then required fields must be completed
        // Validate required fields
        if (!this.contactData.lastName || this.contactData.lastName.trim() === '') {
            errorMessages.push(VALIDATION_MESSAGES.MANDATORY_FIELD_ERROR);
            isValid = false;
        }

        if (!this.contactData.primaryPhone || this.contactData.primaryPhone.trim() === '') {
            errorMessages.push(VALIDATION_MESSAGES.MANDATORY_FIELD_ERROR);
            isValid = false;
        }

        // Validate relationship - component handles its own validation internally
        // Just check if we have a value in contactData
        if (!this.contactData.relationship || this.contactData.relationship.trim() === '') {
            // Trigger validation in the terminology selector component
            const relationshipSelector = this.refs.relationshipSelector;
            if (relationshipSelector) {
                relationshipSelector.validate();
            }
            errorMessages.push(VALIDATION_MESSAGES.MANDATORY_FIELD_ERROR);
            isValid = false;
        }

        // Validate email format if provided
        if (this.contactData.email && this.contactData.email.trim() !== '') {
            const emailPattern = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
            if (!emailPattern.test(this.contactData.email)) {
                errorMessages.push(VALIDATION_MESSAGES.INVALID_FORMAT);
                isValid = false;
            }
        }

        // Validate embedded address component if it has data
        const addressComponent = this.refs.ManageAddressForm;
        if (addressComponent && addressComponent.hasAddressData()) {
            if (!addressComponent.validateAddress()) {
                // Validation failed - lightning-input-address will show native validation errors
                // No custom error message needed - the required fields will show inline validation messages
                isValid = false;
            }
        }

        // Show validation errors
        if (!isValid) {
            this.showValidationErrors = true;
            this.validationErrorMessage = errorMessages.join('; ');
        } else {
            this.showValidationErrors = false;
            this.validationErrorMessage = '';
        }
        return isValid;
    }

    /**
     * @description Get validation error message (exposed for parent components)
     * @return String containing validation error message
     */
    @api
    getValidationErrorMessage() {
        return this.validationErrorMessage;
    }
    // API method to reset contact
    @api
    resetContact() {
        this.contactData = {
            contactType : '',
            firstName: '',
            lastName: '',
            relationship: '',
            primaryPhone: '',
            alternatePhone: '',
            email: '',
            personAccountId: ''
        };
        this.hasAnyData = false; // Reset the hasAnyData flag
        this.resetAddressData();
        this.showValidationErrors = false;
        this.validationErrorMessage = '';

        // Reset child components
        const addressComponent = this.refs.ManageAddressForm;
        if (addressComponent && addressComponent.resetAddress) {
            addressComponent.resetAddress();
        }

        // Reset terminology selector component using refs
        const relationshipSelector = this.refs.relationshipSelector;
        if (relationshipSelector && relationshipSelector.reset) {
            relationshipSelector.reset();
        }
    }

    // Reset address data
    @api
    resetAddressData() {
        this.addressData = {};
        this.hasExistingAddress = false;
    }

    // API method to check if contact has data
    @api
    hasContactData() {
        const hasContactInfo = Object.values(this.contactData).some(value => value && value.trim() !== '');
        const addressComponent = this.refs.ManageAddressForm;
        const hasAddressInfo = addressComponent && addressComponent.hasAddressData ? addressComponent.hasAddressData() : false;
        return hasContactInfo || hasAddressInfo;
    }


    @api
    getContactData() {
        // Get contact data called

        const addressComponent = this.refs.ManageAddressForm;
        let addressData = {};
        if (addressComponent) {
            addressData = addressComponent.getAddressData();
            // Ensure addressType is set for related contact addresses
            if (addressData && !addressData.addressType) {
                addressData.addressType = 'Contact';
            }
        }

        const result = {
            contactData: { ...this.contactData },
            addressData: addressData,
            hasExistingAddress: this.hasExistingAddress
        };

        // Returning contact data
        return result;
    }
    // API method for parent to pull address data specifically
    @api
    getAddressData() {
        const addressComponent = this.refs.ManageAddressForm;
        return addressComponent ? addressComponent.getAddressData() : {};
    }


    // Handle contact field changes
    @api
    handleContactFieldChange(event) {
        const field = event.target.dataset.field;
        const value = event.target.value;
        this.contactData[field] = value;
        
        // HZPM-653: Check if any data has been entered to determine if validation should be applied
        this.updateHasAnyData();
        
        // Clear validation errors when user makes changes
        this.showValidationErrors = false;
        this.validationErrorMessage = '';
    }

    /**
     * @description Check if any contact or address data has been entered
     * Sets hasAnyData flag which determines if required field validation should be applied
     */
    updateHasAnyData() {
        // Check if any contact field has data
        const hasContactData = Object.values(this.contactData).some(value => 
            value && typeof value === 'string' && value.trim() !== ''
        );
        
        // Check if address component has data
        const addressComponent = this.refs.ManageAddressForm;
        const hasAddressData = addressComponent && addressComponent.hasAddressData ? 
            addressComponent.hasAddressData() : false;
        
        // Set hasAnyData to true if either contact or address has data
        this.hasAnyData = hasContactData || hasAddressData;
    }

    // Note: Removed handleRelationshipChange() to avoid event conflicts
    // Now using only handleRelationshipFieldChange() for all terminology selector events

    @api
    handleRelationshipFieldChange(event) {
        // Handle selectionchange event dispatched by terminology selector
        // This fires when user selects a value from the terminology selector

        // Relationship field change detected

        let value = '';
        // For selectionchange event from terminology selector, use event.detail.value
        if (event.detail && event.detail.value !== undefined) {
            value = event.detail.value;
        } else if (event.target && event.target.value !== undefined) {
            value = event.target.value;
        }

        // Setting relationship value
        this.contactData.relationship = value;
        // Contact data updated

        // HZPM-653: Check if any data has been entered to determine if validation should be applied
        this.updateHasAnyData();

        this.showValidationErrors = false;
        this.validationErrorMessage = '';
    }

    


}