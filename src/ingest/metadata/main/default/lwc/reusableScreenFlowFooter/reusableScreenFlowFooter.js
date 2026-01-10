import { LightningElement, api } from 'lwc';
import { FlowNavigationNextEvent, FlowNavigationFinishEvent } from 'lightning/flowSupport';
import { NavigationMixin } from 'lightning/navigation';

/**
 * @description Reusable Screen Flow Footer component with Save and Cancel buttons.
 * Automatically handles navigation based on screen position in the flow.
 * The Cancel button closes the modal/quick action screen regardless of position.
 * @see https://developer.salesforce.com/docs/component-library/bundle/lightning-flow-support/documentation
 */
export default class ReusableScreenFlowFooter extends NavigationMixin(LightningElement) {
    /**
     * @description Available actions in the flow to determine current screen position
     * @type {Array}
     */
    @api availableActions = [];

    /**
     * @description Configurable label for the Save button (default: 'Save')
     * @type {String}
     */
    @api saveButtonLabel = 'Save';

    /**
     * @description Record ID to navigate to on Cancel
     * @type {String}
     */
    @api recordId;


    /**
     * @description Handles Save button click event.
     * Fires FlowNavigationFinishEvent if on last screen, otherwise fires FlowNavigationNextEvent.
     */
    handleSave() {
        // Check if FINISH action is available (indicates last screen)
        // Handle null/undefined availableActions by treating as empty array
        const isLastScreen = this.availableActions?.includes('FINISH') || false;

        let navigationEvent;
        if (isLastScreen) {
            // Last screen - finish the flow
            navigationEvent = new FlowNavigationFinishEvent();
        } else {
            // Not last screen - navigate to next screen
            navigationEvent = new FlowNavigationNextEvent();
        }

        // Fire the navigation event - guard against SSR
        if (!import.meta.env.SSR) {
            this.dispatchEvent(navigationEvent);
        }
    }

    /**
     * @description Handle Cancel button click
     * Closes the modal/flow and refreshes the current record page
     */
    handleCancel() {
        // Get recordId from API property or URL parameter
        let targetRecordId = this.recordId;
        
        // Try to get recordId from URL if not provided - use optional chaining for SSR compatibility
        if (!targetRecordId && !import.meta.env.SSR) {
            const locationHref = globalThis.location?.href;
            if (locationHref) {
                const url = new URL(locationHref);
                const params = url.searchParams;
                targetRecordId = params.get('recordId');
            }
        }
        
        if (targetRecordId) {
            // Navigate to the record page, which will close the modal and refresh
            this.navigateToRecordPage(targetRecordId);
        } else if (!import.meta.env.SSR) {
            // Fallback: reload the current page - only in browser environment
            globalThis.location?.reload();
        }
    }

    /**
     * @description Navigate to the record page
     * @param {String} recId - Record ID to navigate to
     */
    navigateToRecordPage(recId) {
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: {
                recordId: recId,
                actionName: 'view'
            }
        });
    }

}