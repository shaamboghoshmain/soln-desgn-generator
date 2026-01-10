/**
 * @description LWC component to display Professional Information card on Account record page
 * Shows the assigned role (Persona) for the user associated with the Account
 * This version uses inline SLDS v2 styling instead of separate CSS file
 */
import { LightningElement, api } from 'lwc';
import getUserPersonaRole from '@salesforce/apex/RoleCardService.getUserRoleInformation';
import getUserHPT from '@salesforce/apex/ProfessionalInformationController.getHealthcareProfessionalType';
import LOADING from '@salesforce/label/c.Loading';

/**
 * Role Card Inline Component Class
 */
export default class RoleCard extends LightningElement {
    /**
     * @description Account record ID from record page
     */
    @api recordId;

    /**
     * @description Role/Persona name to display
     */
    roleValue = 'Loading...';

    /**
     * @description Error state
     */
    error;

    /**
     * @description Flag to show/hide component
     */
    showComponent = false;

    /**
     * @description Error message for display
     */
    errorMessage = 'Unable to load professional information. Please try again later.';

    /**
     * @description Placeholder text for healthcare professional type field
     */
    healthcareTypePlaceholder;

    /**
     * @description Lifecycle hook called when component is inserted into DOM
     */
    connectedCallback() {
        this.loadUserPersonaRole();
        this.loadUserHTP();
    }

    /**
     * @description Load user Healthcare Professional Type
     */
    async loadUserHTP() {
        if(!this.recordId) {
            this.showComponent = false;
            return;
        }

        this.error = null;
        this.showComponent = true;
    
        try {
            const result = await getUserHPT({ personAccountId: this.recordId });
            this.healthcareTypePlaceholder = result;
        } catch (error) {
            this.handleError(error);
        }
    }

    /**
     * @description Load user persona role from Apex
     */
    async loadUserPersonaRole() {
        if (!this.recordId) {
            this.showComponent = false;
            return;
        }

        this.error = null;
        this.showComponent = true;

        try {
            const result = await getUserPersonaRole({ personAccountId: this.recordId });
            this.roleValue = result ? result : LOADING;
        } catch (error) {
            this.handleError(error);
        }
    }

    /**
     * @description Handle errors from wire adapter or imperative calls
     * @param {Object} error - Error object
     */
    handleError(error) {
        this.error = true;
        
        // Handle specific error types
        if (error && error.body && error.body.message) {
            // Apex method error
            this.errorMessage = error.body.message;
        }
    }
}