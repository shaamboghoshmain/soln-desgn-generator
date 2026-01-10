import { LightningElement, api } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { FlowNavigationNextEvent } from 'lightning/flowSupport';
import { FlowNavigationFinishEvent } from 'lightning/flowSupport';

/**
 * @description LWC component to display toast messages within Flow screens.
 * Shows a toast message, waits for configured duration, then closes flow and reloads the page.
 */
export default class ShowToastInFlow extends LightningElement {
    /**
     * @description Record ID (for future use with navigation)
     * @type {String}
     */
    @api recordId;

    /**
     * @description Message content to display in the toast
     * @type {String}
     */
    @api toastMessage;

    /**
     * @description Toast variant/type (success, error, warning, info)
     * @type {String}
     */
    @api toastVariant;

    /**
     * @description Title text for the toast notification
     * @type {String}
     */
    @api toastTitle;

    /**
     * @description Toast display mode (dismissible, pester, sticky)
     * @type {String}
     */
    @api toastMode;

    /**
     * @description it will be NextElement or FinishElement based on the flow scenario
     * @type {String}
     */
    @api flowNavigationType;

    /**
     * @description Lifecycle hook called when component is inserted into the DOM
     */
    connectedCallback() {
        this.showToastAndClose();
    }

    /**
     * @description Shows toast, waits for configured duration, then closes flow and reloads page
     */
    showToastAndClose() {
        // Show toast immediately
        this.handleShowToast();
        // Then close flow and reload page
        this.handleClose();

        // Guard against SSR environment
        if (!import.meta.env.SSR) {
            window.location.reload();
        }
    }

    /**
     * @description Displays a toast notification with the configured properties
     */
    handleShowToast() {
        const toastEvent = new ShowToastEvent({
            title: this.toastTitle,
            message: this.toastMessage,
            variant: this.toastVariant,
            mode: this.toastMode
        });
        
        // Guard against SSR environment
        if (!import.meta.env.SSR) {
            this.dispatchEvent(toastEvent);
        }
    }

    /**
     * @description Closes the flow and reloads the page to refresh record data
     */
    handleClose() {

        let flowNavigationEvent;
        if(this.flowNavigationType == 'FinishElement') {
            flowNavigationEvent = new FlowNavigationFinishEvent();
        } else {
            flowNavigationEvent = new FlowNavigationNextEvent();
        }

        // Guard against SSR environment
        if (!import.meta.env.SSR) {
            this.dispatchEvent(flowNavigationEvent);
        }
    }
}