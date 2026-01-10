/**
 * @description Parent component for displaying Medicare Provider Numbers related list. Loads data via Apex and delegates display to reusableRecordListComponent.
 */

import { LightningElement, api } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import getIdentifierRecords from '@salesforce/apex/MedicareProviderNumbersRLController.getIdentifierRecords';
import { createLogger } from 'nebula/logger';
import ReusableModalForFlow from 'c/reusableModalForFlow';
import addMedicareProviderNumberFlowHeader from '@salesforce/label/c.AddMedicareProviderNumberFlowHeader';
export default class MedicareProviderNumbersRelatedList extends NavigationMixin(LightningElement) {
    // PUBLIC API PROPERTIES
    @api recordId; // Account (User) record ID from Lightning Record Page
    
    // INTERNAL PROPERTIES
    identifiers = [];
    error;
    isLoading = false;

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
            'identifierValue': 'Identifier Value',
            'practiceName': 'Practice',
            'effectiveDate': 'Effective Date',
            'status': 'Status'
        };
    }

    /**
     * Lifecycle hook - called when component is inserted into DOM
     * Loads Medicare Provider Number records when recordId is available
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
            
            await this.logNebulaErrorLogs('Error loading Medicare Provider Numbers: ' + errorMessage);
        }
    }

    /**
     * Handle New button click
     * Opens the Create Medicare Provider Number modal and passes the flow API name and input variables
     */
    async handleNewRecord() {
        try {
            // Open the modal and pass the flow API name with recordId in inputVariables
            const result = await ReusableModalForFlow.open({
                size: 'medium', // Options: 'small' (320px), 'medium' (640px), 'large' (960px)
                flowApiName: 'th_dev__Screen_CreateMedicareProviderNumber',
                modalHeaderLabel: addMedicareProviderNumberFlowHeader,
                inputVariables: [
                    {
                        name: 'recordId',
                        type: 'String',
                        value: this.recordId
                    }
                ]
            });

            // If modal closed with success status, refresh the list
            if (result === 'success') {
                await this.loadIdentifierRecords();
            }
        } catch (error) {
            // Handle any errors during modal operation
            const errorMessage = error?.message 
                || error?.body?.message 
                || 'Unknown error opening modal';
            
            await this.logNebulaErrorLogs('Error opening Create Medicare Provider Number modal: ' + errorMessage);
        }
    }
}