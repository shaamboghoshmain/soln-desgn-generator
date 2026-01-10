import { LightningElement, track, api } from 'lwc';

export default class ManageAddress extends LightningElement {
    // Public property for the component title
    @api title = '';

    // Public property to suppress inline validation errors (for embedded use in other components)
    @api suppressInlineErrors = false;
    
    // Public property to hide card wrapper when embedded (set to true for embedded use)
    @api hideCard = false;

    // Track if any field has been touched/has data - determines if required validation should be applied
    @track hasAnyData = false;

    // Private property to store address data
    @track _addressData = {
        parentId: '',
        addressType: '',
        street: '',
        city: '',
        state: '',
        postalCode: '',
        country: ''
    };

    // Define required fields once - used by both validation and error reporting
    requiredFieldsMap = {
        street: 'Street',
        city: 'City',
        state: 'State',
        postalCode: 'Postal Code',
        country: 'Country'
    };

    // Track validation errors for display
    @track showValidationErrors = false;
    @track validationErrorMessage = '';

    // Computed property to determine if validation errors should be shown
    // Respects the suppressInlineErrors flag when address is embedded in another component
    get shouldShowValidationErrors() {
        return this.showValidationErrors && !this.suppressInlineErrors;
    }

    // Getter to determine if address fields should be required
    // Fields become required only if the user has started entering ANY data in the address section
    get isAddressRequired() {
        return this.hasAnyData;
    }

    @api
    get showTitle() {
        return Boolean(this.title && this.title.trim() !== '');
    }

    // Watch for changes to addressData
    @api
    get addressData() {
        return this._addressData;
    }
    set addressData(value) {
        if (value) {
            this._addressData = {...value};
            // Update hasAnyData flag when address data is set programmatically
            this.updateHasAnyData();
        }
    }

    // Handle lightning-input-address change (handles both lookup and manual entry)
    @api
    handleAddressLookupChange(event) {
        // Defensive programming - validate event structure
        if (!event || !event.detail) {
            return;
        }

        const addressDetails = event.detail;

        // Update local data while preserving parentId and addressType
        this._addressData = {
            ...this._addressData,
            street: addressDetails.street || '',
            city: addressDetails.city || '',
            state: addressDetails.province || '',
            postalCode: addressDetails.postalCode || '',
            country: addressDetails.country || ''
        };

        // Check if any address data has been entered to determine if validation should be applied
        this.updateHasAnyData();

        // Clear validation errors when user makes changes
        this.clearValidationErrors();
    }

    // API method to validate address
    @api
    validateAddress() {
        // Only validate if user has entered ANY data in the address section
        // If no data entered at all, validation passes (address is optional)
        if (!this.hasAnyData) {
            return true; // No data entered, so validation passes
        }

        // If user HAS entered some data, then required fields must be completed
        // Use the built-in reportValidity() method on lightning-input-address
        // This triggers the native validation UI instead of custom toasts
        const addressInput = this.template.querySelector('lightning-input-address');
        if (addressInput) {
            return addressInput.reportValidity();
        }
        
        // Fallback to manual validation if component not found
        const missingFields = this.getMissingFields();
        return missingFields.length === 0;
    }

    // API method to get missing required fields with user-friendly labels
    @api
    getMissingFields() {
        const missingFields = [];
        for (const [field, label] of Object.entries(this.requiredFieldsMap)) {
            const value = this.addressData[field];
            if (!value || typeof value !== 'string' || value.trim() === '') {
                missingFields.push(label);
            }
        }
        return missingFields;
    }

    // API method to clear validation errors (useful for parent components)
    @api
    clearValidationErrors() {
        this.showValidationErrors = false;
        this.validationErrorMessage = '';
    }

    /**
     * @description Check if any address data has been entered
     * Sets hasAnyData flag which determines if required field validation should be applied
     * Exposed as API method so parent components can trigger it manually if needed
     */
    @api
    updateHasAnyData() {
        // Check if any address field has data
        const { street, city, state, postalCode, country } = this.addressData;
        this.hasAnyData = [street, city, state, postalCode, country].some(value =>
            value && typeof value === 'string' && value.trim() !== ''
        );
    }

    // API method to check if address has data
    @api
    hasAddressData() {
        const { street, city, state, postalCode, country } = this.addressData;
        return [street, city, state, postalCode, country].some(value =>
            value && typeof value === 'string' && value.trim() !== ''
        );
    }

    // API method to get address data - needed by manageRelatedContact component
    @api
    getAddressData() {
        return this.addressData;
    }

    // API method to reset address data
    @api
    resetAddress() {
        this._addressData = {
            parentId: '',
            addressType: '',
            street: '',
            city: '',
            state: '',
            postalCode: '',
            country: ''
        };
        this.hasAnyData = false; // Reset the hasAnyData flag
        this.clearValidationErrors();
    }
}