/* eslint-disable no-unused-vars, @lwc/lwc/no-api-reassignments */
import { LightningElement, api } from 'lwc';
import { createLogger } from 'nebula/logger';

export default class CancelModal extends LightningElement {
    @api modalHeader = 'Confirmation'; // Dynamic header passed from parent
    @api modalMessage = 'You have unsaved changes. What would you like to do?'; // Dynamic message
    @api continueButtonLabel = 'Continue'; // Customizable button labels
    @api discardButtonLabel = 'Discard';
    @api saveButtonLabel = 'Save';

    // Internal state for modal visibility
    _showModal = false;

    // @api property with getter/setter to avoid direct reassignment issues
    @api
    get showModal() {
        return this._showModal;
    }

    set showModal(value) {
        this._showModal = value;
    }

    // Logger instance
    logger;

    async connectedCallback() {
        this.logger = await createLogger();
    }

    // Handle Continue button click
    handleContinue() {
        this.logger?.info('Generic Modal: Continue button clicked');
        this.fireModalEvent('continue');
        this.closeModal();
    }

    // Handle Discard button click
    handleDiscard() {
        this.logger?.info('Generic Modal: Discard button clicked');
        this.fireModalEvent('discard');
        this.closeModal();
    }

    // Handle Save button click
    handleSave() {
        this.logger?.info('Generic Modal: Save button clicked');
        this.fireModalEvent('save');
        this.closeModal();
    }

    // Fire custom event to parent
    fireModalEvent(action) {
        const modalEvent = new CustomEvent('modalaction', {
            detail: {
                action: action
            }
        });
        if (typeof window !== 'undefined') {
            this.dispatchEvent(modalEvent);
        }
    }

    // Close modal (also fires continue event)
    closeModal() {
        const closeEvent = new CustomEvent('modalclose');
        if (typeof window !== 'undefined') {
            this.dispatchEvent(closeEvent);
        }
    }

    // Handle backdrop click to close modal
    handleBackdropClick(event) {
        if (event.target.classList.contains('slds-backdrop')) {
            this.closeModal();
        }
    }

    // Handle ESC key to close modal
    handleKeyDown(event) {
        if (event.key === 'Escape') {
            this.closeModal();
        }
    }

    // Public method to open modal from parent
    @api
    openModal() {
        this._showModal = true;
    }

    // Public method to close modal from parent
    @api
    closeModalFromParent() {
        this._showModal = false;
    }
}