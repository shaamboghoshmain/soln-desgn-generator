import { LightningElement, api, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { createLogger } from 'nebula/logger';
import updateAccount from '@salesforce/apex/OrganisationDetailsViewController.updateAccount';

export default class OrganisationGeneralInfo extends LightningElement {
    @api accountData;
    @api sectionsExpanded;
    @api recordId;    
    @track isEditMode = false;
    @track editData = {};
    @track isLoading = false;
    @api hasViewOnlyPermission;
    @track isInValidInput = false;

    
    async logNebulaErrorLogs(errorMessage) {
        this.logger = await createLogger();
        this.logger.error(errorMessage);
        this.logger.saveLog();
    }
    get isEditModeState() {
        return this.isEditMode;
    }
    get isReadOnly() {
        return !this.isEditModeState || this.hasViewOnlyPermission;
    }
    // Edit functionality methods

    @api handleEditClick() {
        this.isEditMode = true;
        // Create a copy of accountData for editing
        this.editData = { ...this.accountData };
        this.dispatchEvent(new CustomEvent('handlebuttonvisibility', {
                    detail: { isEditMode: this.isEditMode }
                }));
    }
    
    handleCancelClick() {
       
        this.isEditMode = false;
        this.editData = {};
        this.dispatchEvent(new CustomEvent('accountupdated', {
                    detail: { accountId: this.recordId }
                }));
        this.dispatchEvent(new CustomEvent('handlebuttonvisibility', {
            detail: { isEditMode: this.isEditMode }
        }));
    }
    //can one time after child rendered
    handleChildReady(event) {
        // Called once by the child after it renders
        // const child = this.template.querySelector('c-terminology-selector');
        const childId = event.target.dataset.field;
        // Query the correct child instance
        const childCmp = this.template.querySelector(`[data-field="${childId}"]`);
        if (childCmp  && (childId == "organisationType")) {
            childCmp.selectOption(this.accountData.organisationType, this.accountData.organisationTypeName);
        }
        if (childCmp && (childId == "organisationCountry")) {
            childCmp.selectOption(this.accountData.organisationCountry, this.accountData.organisationCountryName);
        }
    }
    // check Terminilogy Seletor Input value has the valid value or not
    handlePicklistValidation(event){
        this.isInValidInput = event.detail.isInValid;
    }
    handleFieldChange(event) {
        const inputField = event.target;
        const { dataset: { field }, value } = event.target;
        // Handle lightning-input-address which returns an object with address components
        if (field === 'billingAddress' || field === 'shippingAddress') {
            this.editData[field] = event.detail;
        }else {
            this.editData[field] = value;
        }
        if(field === 'businessName' || field === 'legalName'){
            inputField.setCustomValidity('');
           inputField.reportValidity();
        }
        
    }
    prepareBillingAddress() { 
        return {
            BillingCity: this.editData.billingAddress?.city  || '',
            BillingCountry: this.editData.billingAddress?.country  || '',
            BillingPostalCode: this.editData.billingAddress?.postalCode || '',
            BillingState: this.editData.billingAddress?.province || '',
            BillingStreet: this.editData.billingAddress?.street || ''
        };
    }

// Prepare shipping address for update
    prepareShippingAddress() {
        return {
            ShippingCity: this.editData.shippingAddress?.city || '',
            ShippingCountry: this.editData.shippingAddress?.country || '',
            ShippingPostalCode: this.editData.shippingAddress?.postalCode || '',
            ShippingState: this.editData.shippingAddress?.province || '',
            ShippingStreet: this.editData.shippingAddress?.street || ''
        };
    }

    // Prepare account record for update
    prepareAccountRecord() {
        return {
            Id: this.editData.thOrganisationId,
            Name: this.editData.businessName,
            "th_dev__LegalName__c": this.editData.legalName,
            Phone: this.editData.phone,
            Fax: this.editData.fax,
            "th_dev__Email__c": this.editData.email,
            "th_dev__OrganisationCountry__c": this.editData.organisationCountry,
            "th_dev__OrganisationType__c": this.editData.organisationType,
            Website: this.editData.website,
            ...this.prepareBillingAddress(),
            ...this.prepareShippingAddress()
        };
    }
    handleSaveClick() {
        
        // Prepare the account record for update
        let isValidation = true;
        const accountRecord = this.prepareAccountRecord();
        
        const inputField = this.template.querySelector('[data-field="businessName"]');
        const legalNameInputField = this.template.querySelector('[data-field="legalName"]');
        
        // Check if businessName is missing or empty
        if (!accountRecord.Name || accountRecord.Name.trim() === '') {
            inputField.setCustomValidity('Complete this field.');
            inputField.reportValidity();
             // Stop save process
            isValidation = false;
        }
        if (!accountRecord["th_dev__LegalName__c"] || accountRecord["th_dev__LegalName__c"].trim() === '') {
            legalNameInputField.setCustomValidity('Complete this field.');
            legalNameInputField.reportValidity();
             // Stop save process
            isValidation = false;
        }
        if (!accountRecord["th_dev__OrganisationCountry__c"] || accountRecord["th_dev__OrganisationCountry__c"].trim() === '') {
            this.template.querySelector(`[data-field="organisationCountry"]`).setCustomValidity('Complete this field.');
             // Stop save process
            isValidation = false;
        }

        if(!isValidation){
            return;
        }
        this.isLoading = true;
        updateAccount({ accountRecord: accountRecord })
            .then(() => {
                this.showToast('Success', 'Organisation Details updated successfully', 'success');
                this.isEditMode = false;
                this.editData = {...accountRecord};
                
                // Dispatch event to parent to refresh data
                this.dispatchEvent(new CustomEvent('accountupdated', { 
                    detail: { accountId: this.recordId }
                }));
            })
            .catch(error => {
                this.logNebulaErrorLogs(error.body?.message || error.message);
                this.showToast('Error', 'Failed to update account: ' + (error.body?.message || error.message), 'error');
            })
            .finally(() => {
                this.isLoading = false;
                this.dispatchEvent(new CustomEvent('handlebuttonvisibility', {
                    detail: { isEditMode: this.isEditMode }
                }));
            });
    }

    showToast(title, message, variant) {
        const event = new ShowToastEvent({
            title: title,
            message: message,
            variant: variant
        });
        this.dispatchEvent(event);
    }
}