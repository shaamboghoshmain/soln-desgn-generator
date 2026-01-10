/**
 * LWC for Create New User Modal
 * Uses LightningModal interface for modal functionality
 */
import LightningModal from 'lightning/modal';
import { createLogger } from 'nebula/logger';

export default class CreateNewUserModal extends LightningModal {
    logger;

    /**
     * Log error messages to Nebula Logger
     * @param {string} errorMessage - The error message to log
     */
    async logNebulaErrorLogs(errorMessage) {
        this.logger = await createLogger();
        this.logger.error(errorMessage);
        this.logger.saveLog();
    }

    /**
     * Handle status change of the flow
     * @param {Event} event - Status change event
     */
    handleStatusChange(event) {
        if (event.detail.status === 'FINISHED') {
            // Get output variables from the flow
            const outputVariables = event.detail.outputVariables ? event.detail.outputVariables : [];
            
            // Extract the person account ID from flow output
            const accountIdVariable = outputVariables.find(variable => variable.name === 'vPersonAccountId');
            
            if (!accountIdVariable) {
                this.logNebulaErrorLogs('vPersonAccountId not found in flow output variables');
            }
            
            const accountId = accountIdVariable ? accountIdVariable.value : null;
            
            // Close the modal and pass created user data
            this.close({
                status: 'userCreated',
                accountId: accountId
            });
        }
    }

    /**
     * Handle modal close
     */
    handleModalClose() {
        this.close();
    }
}