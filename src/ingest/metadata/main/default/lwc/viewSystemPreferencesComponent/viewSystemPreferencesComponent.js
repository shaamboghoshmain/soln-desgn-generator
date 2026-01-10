import { LightningElement, api, wire } from 'lwc';
import { createLogger } from 'nebula/logger';
import { refreshApex } from '@salesforce/apex';
import getAccountPreferenceDetails from '@salesforce/apex/SystemPreferenceController.getAccountPreferenceDetails';
import getGlobalTimeZoneOptions from '@salesforce/apex/SystemPreferenceController.getGlobalTimeZoneOptions';

/**
 * @description LWC component to display system preferences (Timezone, Gender Identity) in view mode.
 *              This component is used within SystemPreferencesComponent container.
 * @see HZCM-730
 */
export default class ViewSystemPreferencesComponent extends LightningElement {
    @api recordId;

    // Data fields
    timeZone;
    genderIdentity = ''; // Stores ID
    genderIdentityName = ''; // Stores Name for display
    errorMessage = '';
    
    // Loading state
    isLoading = true;
    isPreferenceDetailsLoaded = false;

    // Data Storage
    timeZoneOptions = [];
    logger;
    
    // Wire results for refresh capability
    wiredPreferenceDetailsResult;

    /**
     * @description Wire to fetch timezone options
     */
    @wire(getGlobalTimeZoneOptions)
    wiredTimeZoneOptions({ data }) {
        if (data) {
            this.timeZoneOptions = data;
        }
    }

    /**
     * @description Wire to fetch Account Preference Details (Gender Identity, TimeZone, etc.)
     */
    @wire(getAccountPreferenceDetails, { personAccountId: '$recordId' })
    wiredAccountPreferenceDetails(result) {
        // Store the wire result for refresh capability
        this.wiredPreferenceDetailsResult = result;
        
        const { data, error } = result;
        if (data) {
            // getAccountPreferenceDetails returns wrapper object with timezone and gender identity
            if (data.errorMessage) {
                this.logNebulaWarningLogs('Account Preference Details Error: ' + data.errorMessage);
                this.errorMessage = data.errorMessage;
                this.genderIdentity = '';
                this.genderIdentityName = '';
                this.timeZone = '';
            } else {
                // Handle Gender Identity (ID and Name)
                this.genderIdentity = data.genderIdentity || '';
                this.genderIdentityName = data.genderIdentityName || '';
                
                // Handle TimeZone
                if (data.timeZoneSidKey && data.timeZoneSidKey.indexOf('Not Found') === -1) {
                    this.timeZone = data.timeZoneSidKey;
                    this.errorMessage = '';
                } else if (data.timeZoneSidKey) {
                    // Handle expected error strings from Apex
                    this.errorMessage = data.timeZoneSidKey;
                    this.timeZone = data.timeZoneSidKey;
                }
            }
        } else if (error) {
            this.logNebulaWarningLogs('Error loading Account Preference Details: ' + JSON.stringify(error));
            this.genderIdentity = '';
            this.genderIdentityName = '';
            this.timeZone = '';
        }
        this.isPreferenceDetailsLoaded = true;
        this.checkAllDataLoaded();
    }

    /**
     * @description Initialize Nebula Logger
     */
    async connectedCallback() {
        try {
            this.logger = await createLogger();
        } catch (error) {
            this.logNebulaWarningLogs('Failed to initialize Nebula Logger: ' + error.message);
        }    
    }

    /**
     * @description Getter to determine if there's an error to display
     */
    get hasError() {
        return !this.isLoading && this.errorMessage && this.errorMessage.trim() !== '';
    }

    /**
     * @description Getter to display the formatted time zone name
     */
    get timeZoneDisplay() {
        const currentOption = this.timeZoneOptions.find(opt => opt.value === this.timeZone);
        return currentOption ? currentOption.label : this.timeZone || '';
    }
    
    /**
     * @description Public method to refresh the component data after updates.
     *              Called by parent component after successful save operations.
     * @api
     */
    @api
    async refreshData() {
        // Set loading state
        this.isLoading = true;
        
        try {
            // Refresh wire adapter containing both timezone and preference details
            await refreshApex(this.wiredPreferenceDetailsResult);
        } catch (error) {
            this.logNebulaWarningLogs('Error refreshing preference data: ' + JSON.stringify(error));
        } finally {
            // Always reset loading state after refresh completes
            this.isLoading = false;
        }
    }

    /**
     * @description Checks if all data has been loaded
     */
    checkAllDataLoaded() {
        if (this.isPreferenceDetailsLoaded) {
            this.isLoading = false;
        }
    }

    /**
     * @description Log warning messages to Nebula Logger
     * @param {string} message - The warning message to log
     */
    async logNebulaWarningLogs(message) {
        if (this.logger) {
            this.logger.warn(message);
            this.logger.saveLog();
        }
    }
}