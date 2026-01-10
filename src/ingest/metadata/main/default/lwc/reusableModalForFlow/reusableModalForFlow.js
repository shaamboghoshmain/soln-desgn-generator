/**
 * Reusable LWC for Flow Modal
 * Uses LightningModal interface for modal functionality
 * Can be used with any screen flow by passing flowApiName and inputVariables
 */
import LightningModal from 'lightning/modal';
import { api } from 'lwc';

export default class ReusableModalForFlow extends LightningModal {
    // Public API properties that can be passed from parent component
    @api flowApiName; // Flow API name to be executed in the modal
    @api inputVariables; // Array of input variables to pass to the flow
    @api modalHeaderLabel; // Header label for the modal

    /**
     * Computed property to get flow input variables
     * Returns the inputVariables array or empty array if not provided
     * @returns {Array} Array of input variable objects for the flow
     */
    get flowInputVariables() {
        // Return inputVariables if provided and is an array, otherwise return empty array
        return (this.inputVariables && Array.isArray(this.inputVariables)) 
            ? this.inputVariables 
            : [];
    }

    /**
     * Handle status change of the flow
     * @param {Event} event - Status change event
     */
    handleStatusChange(event) {
        if (event.detail.status === 'FINISHED') {
            // Close the modal when flow is finished and return success status
            this.close('success');
        }
    }

    /**
     * Handle modal close
     */
    @api
    handleModalClose() {
        this.close();
    }
}