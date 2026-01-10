/**
 * @description Parent component for displaying Professional Identifiers related list. Loads data via Apex and delegates display to reusableRecordListComponent.
 */

import { LightningElement, api } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import getIdentifierRecords from '@salesforce/apex/ProfessionalIdentifierRLController.getIdentifierRecords';
import { createLogger } from 'nebula/logger';
import UPDATE_PROFESSIONAL_IDENTIFIER_HEADER from '@salesforce/label/c.UpdateProfessionalIdentifiersFlowHeader';

export default class ProfessionalIdentifiersRelatedList extends NavigationMixin(LightningElement) {
    // PUBLIC API PROPERTIES
    @api recordId; // Account (User) record ID from Lightning Record Page
    isModalOpen = false;

    // INTERNAL PROPERTIES
    identifiers = [];
    error;
    isLoading = false;

    // Expose the custom label to the template
    label = {
        UPDATE_PROFESSIONAL_IDENTIFIER_HEADER
    };

    async logNebulaErrorLogs(errorMessage) {
        this.logger = await createLogger();
        this.logger.error(errorMessage);
        this.logger.saveLog();
    }

    /**
     * Computed property: Field to title mapping for the reusable component
     * Maps wrapper class property names to column labels
     * Note: Data is pre-formatted in Apex, no LWC formatting needed
     * 
     * @returns {Object} Field to title mapping object
     */
    get fieldToTitleMapping() {
        return {
            'identifierType': 'Identifier Type',
            'identifierValue': 'Identifier Value',
            'status': 'Status'
        };
    }

    /**
     * Lifecycle hook - called when component is inserted into DOM
     * Loads Professional Identifier records when recordId is available
     */
    connectedCallback() {
        if (this.recordId !== null && this.recordId !== undefined && this.recordId !== '' && this.recordId !== 0) {
            this.loadIdentifierRecords();
        }
    }

    /**
     * Load Identifier wrapper records from Apex controller
     * Receives pre-formatted data ready for display
     */
    async loadIdentifierRecords() {
        this.isLoading = true;
        this.error = undefined;
        
        try {
            // Validate accountId is not null or blank before calling Apex
            if (!this.recordId || this.recordId.trim() === '') {
                this.identifiers = [];
                this.isLoading = false;
                return;
            }

            const data = await getIdentifierRecords({ accountId: this.recordId });
            
            // Data is already formatted in Apex, just assign it
            this.identifiers = data;
            this.isLoading = false;
            
        } catch (error) {
            this.error = error;
            this.identifiers = [];
            this.isLoading = false;
            
            // Safely extract error message using optional chaining
            const errorMessage = error?.message 
                || error?.body?.message 
                || 'Unknown error';
            
            await this.logNebulaErrorLogs('Error loading Professional Identifiers: ' + errorMessage);
        }
    }

    /**
     * Handle Update button click
     * Enables modal pop-up to render hosting updateProfessionalIdentifier component
     */
    async handleUpdateRecord() {
        this.isModalOpen = true;
    }

    /**
     * Handle Update button click
     * Closes modal pop-up hosting updateProfessionalIdentifier component
     */
    closeModal() {
        this.isModalOpen = false;
    }

    /**
     * Handles close modal event from updateProfessionalIdentifier component
     * Closes modal pop-up hosting updateProfessionalIdentifier component
     */
    handleCloseModal() {
        // Refresh identifiers after modal closes to reflect latest changes
        this.loadIdentifierRecords();
        // Close modal when child dispatches 'closeModal'
        this.isModalOpen = false;
    }

}