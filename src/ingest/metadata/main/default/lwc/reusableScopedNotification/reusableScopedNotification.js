import { LightningElement, api } from 'lwc';

/**
 * Reusable scoped notification component for displaying contextual messages
 * Supports screen flows and custom LWC implementations
 */
export default class ReusableScopedNotification extends LightningElement {
    /**
     * The template/type of notification
     * @type {string}
     * @default 'info'
     * @description Valid values: info, warning, error, success
     */
    @api template = 'info';

    /**
     * The message text of the notification
     * @type {string}
     */
    @api message = '';

    /**
     * The message text of the notification
     * @type {string}
     */
    @api modalMessage = '';

    /**
     * The size of the icon
     * @type {string}
     * @default 'small'
     * @description Valid values: xx-small, x-small, small, medium, large
     */
    @api iconSize = 'small';

    /**
     * Optional action label for clickable link (e.g., "View duplicate")
     * @type {string}
     */
    @api actionLabel = '';

    /**
     * Optional action type for event dispatch
     * @type {string}
     */
    @api actionType = '';

    /**
     * Optional action data to pass with the event
     * @type {object}
     */
    @api actionData = null;

    /**
     * Whether to display action link on a new line (true) or inline with message (false)
     * @type {boolean}
     * @default false
     */
    @api actionInNewLine = false;

    /**
     * Getter to check if action link should be displayed
     */
    get hasAction() {
        return this.actionLabel && this.actionLabel.trim() !== '';
    }

    /**
     * Handle action link click
     */
    handleActionClick(event) {
        event.preventDefault();
        
        // Dispatch custom event to parent
        this.dispatchEvent(new CustomEvent('notificationaction', {
            detail: {
                actionType: this.actionType,
                actionData: this.actionData,
                modalMessage: this.modalMessage
            },
            bubbles: true,
            composed: true
        }));
    }

    /**
     * Getter to determine the icon name based on template
     */
    get iconName() {
        switch (this.template) {
            case 'error':
                return 'utility:error';
            case 'warning':
                return 'utility:warning';
            case 'success':
                return 'utility:success';
            case 'info':
            default:
                return 'utility:info';
        }
    }

    /**
     * Getter to determine the icon alternative text based on template
     */
    get iconAlternativeText() {
        switch (this.template) {
            case 'error':
                return 'Error';
            case 'warning':
                return 'Warning';
            case 'success':
                return 'Success';
            case 'info':
            default:
                return 'Info';
        }
    }

    /**
     * Compute the container CSS class based on template
     */
    get containerClass() {
        const baseClass = 'slds-scoped-notification';
        const themeClass = 'slds-scoped-notification_light';
        
        // Add template-based theme class for background color
        const templateClass = `slds-theme_${this.template}`;
        
        return `${baseClass} ${themeClass} ${templateClass}`;
    }
}