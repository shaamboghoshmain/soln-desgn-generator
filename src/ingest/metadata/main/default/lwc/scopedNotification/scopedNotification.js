import { LightningElement, api } from 'lwc';

/**
 * @description Reusable LWC component to display scoped notification messages.
 * Supports multiple notification types (base, info, success, warning, error) with appropriate
 * SLDS theme styling and icons. Can be used in LWC parent components and Flow screens.
 * 
 * @component scopedNotification
 * @reference https://v1.lightningdesignsystem.com/components/scoped-notifications/
 */
export default class ScopedNotification extends LightningElement {
    /**
     * @description Notification type/template (base, info, success, warning, error)
     * @type {String}
     * @default 'info'
     */
    @api template = 'info';

    /**
     * @description Notification message text to display (supports Custom Labels)
     * @type {String}
     */
    @api message;

    /**
     * @description Icon size for the notification icon
     * @type {String}
     * @default 'small'
     */
    @api iconSize = 'small';

    /**
     * @description Map of notification templates to SLDS theme classes
     * @type {Object}
     * @private
     */
    themeClassMap = {
        base: 'slds-scoped-notification slds-scoped-notification_light',
        info: 'slds-scoped-notification slds-theme_info',
        success: 'slds-scoped-notification slds-theme_success',
        warning: 'slds-scoped-notification slds-theme_warning',
        error: 'slds-scoped-notification slds-theme_error'
    };

    /**
     * @description Map of notification templates to icon names
     * @type {Object}
     * @private
     */
    iconNameMap = {
        base: 'utility:info',
        info: 'utility:info',
        success: 'utility:success',
        warning: 'utility:warning',
        error: 'utility:error'
    };

    /**
     * @description Computed theme class based on the selected template
     * @returns {String} SLDS theme class string
     */
    get computedThemeClass() {
        const normalizedTemplate = this.template ? this.template.toLowerCase() : 'info';
        return this.themeClassMap[normalizedTemplate] || this.themeClassMap.info;
    }

    /**
     * @description Computed icon name based on the selected template
     * @returns {String} Lightning icon name
     */
    get computedIconName() {
        const normalizedTemplate = this.template ? this.template.toLowerCase() : 'info';
        return this.iconNameMap[normalizedTemplate] || this.iconNameMap.info;
    }
}