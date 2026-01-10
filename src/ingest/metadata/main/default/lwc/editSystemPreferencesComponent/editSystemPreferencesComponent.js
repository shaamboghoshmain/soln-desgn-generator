import { LightningElement, api, wire, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { createLogger } from 'nebula/logger';
import updateAccountPreferenceDetails from '@salesforce/apex/SystemPreferenceController.updateAccountPreferenceDetails';
import getGlobalTimeZoneOptions from '@salesforce/apex/SystemPreferenceController.getGlobalTimeZoneOptions';
import getAccountPreferenceDetails from '@salesforce/apex/SystemPreferenceController.getAccountPreferenceDetails';
import hasRequiredPermission from '@salesforce/apex/UserManagementController.hasRequiredPermission';
import ErrorSystemPreferencesLabel from '@salesforce/label/c.ErrorSystemPreferences';
import PreferencesError from '@salesforce/label/c.PreferencesError';
import PreferenceUpdateSuccess from '@salesforce/label/c.PreferenceUpdateSuccess';

/**
 * @description LWC component to edit system preferences (Timezone, Gender Identity).
 *              This component is used within SystemPreferencesComponent container.
 */
export default class EditSystemPreferencesComponent extends LightningElement {
    @api recordId;

    // Data fields
    timeZone;
    selectedTimeZone;
    genderIdentity = '';
    selectedGenderIdentity = '';
    errorMessage = '';
    @track saveError = '';
    
    // Permission check
    hasPermission = false;
    showPermissionError = false;

    // Loading state
    isLoading = true;
    isSaving = false;
    isTimeZoneOptionsLoaded = false;
    isPreferenceDetailsLoaded = false;
    isPermissionChecked = false;
    shouldFocusOnFirstField = false;

    // Data Storage
    timeZoneOptions = [];
    logger;

    /**
     * @description Wire to fetch timezone options
     */
    @wire(getGlobalTimeZoneOptions)
    wiredTimeZoneOptions({ data, error }) {
        if (data) {
            this.timeZoneOptions = data;
        } else if (error) {
            this.logNebulaWarningLogs('Error loading timezone options: ' + JSON.stringify(error));
        }
        this.isTimeZoneOptionsLoaded = true;
        this.checkAllDataLoaded();
    }

    /**
     * @description Wire to fetch Account Preference Details (Gender Identity, TimeZone, etc.)
     */
    @wire(getAccountPreferenceDetails, { personAccountId: '$recordId' })
    wiredAccountPreferenceDetails({ data, error }) {
        if (data) {
            // getAccountPreferenceDetails returns wrapper object with timezone and gender identity
            if (data.errorMessage) {
                this.logNebulaWarningLogs('Account Preference Details Error: ' + data.errorMessage);
                this.errorMessage = data.errorMessage;
                this.genderIdentity = '';
                this.selectedGenderIdentity = '';
                this.timeZone = '';
                this.selectedTimeZone = '';
            } else {
                // Handle Gender Identity (ID for terminology selector)
                this.genderIdentity = data.genderIdentity || '';
                this.selectedGenderIdentity = data.genderIdentity || '';
                
                // Handle TimeZone
                if (data.timeZoneSidKey && data.timeZoneSidKey.indexOf('Not Found') === -1) {
                    this.timeZone = data.timeZoneSidKey;
                    this.selectedTimeZone = data.timeZoneSidKey;
                    this.errorMessage = '';
                } else if (data.timeZoneSidKey) {
                    this.errorMessage = data.timeZoneSidKey;
                    this.timeZone = data.timeZoneSidKey;
                }
            }
        } else if (error) {
            this.logNebulaWarningLogs('Error loading Account Preference Details: ' + JSON.stringify(error));
            this.genderIdentity = '';
            this.selectedGenderIdentity = '';
            this.timeZone = '';
            this.selectedTimeZone = '';
        }
        this.isPreferenceDetailsLoaded = true;
        this.checkAllDataLoaded();
    }

    /**
     * @description Initialize Nebula Logger and check permissions
     */
    async connectedCallback() {
        try {
            this.logger = await createLogger();
        } catch (error) {
            this.logNebulaWarningLogs('Failed to initialize Nebula Logger: ' + error.message);
        }

        // Check if user has ManageUsersAndAccess permission
        try {
            const hasPermission = await hasRequiredPermission({
                permissionName: 'th_dev__ManageUsersAndAccess'
            });
            
            this.hasPermission = hasPermission;
            this.showPermissionError = !hasPermission;
            
            if (!hasPermission) {
                this.logNebulaWarningLogs('User does not have ManageUsersAndAccess permission');
            }
        } catch (error) {
            this.logNebulaWarningLogs('Error checking permissions: ' + JSON.stringify(error));
            this.showPermissionError = true;
        }
        
        this.isPermissionChecked = true;
        this.checkAllDataLoaded();
    }

    /**
     * @description Lifecycle hook to handle DOM operations after render.
     * Used for accessibility: moves focus to first interactive field when entering edit mode.
     */
    renderedCallback() {
        if (this.shouldFocusOnFirstField && !this.isLoading) {
            this.shouldFocusOnFirstField = false;
            // Focus on the Gender Identity field for screen reader accessibility
            Promise.resolve().then(() => {
                const editFormHeader = this.template.querySelector('.edit-form-heading');
                if (editFormHeader) {
                editFormHeader.focus();
                this.shouldFocusOnFirstField = false; // Reset flag after focusing
            }
            });
        }
    }

    /**
     * @description Getter for permission error message
     */
    get permissionErrorMessage() {
        return PreferencesError;
    }

    /**
     * @description Public method to set focus on the first interactive field.
     * Called by parent component when switching to edit mode.
     * For accessibility, focuses on the label of the first field (Gender Identity)
     * @api
     */
    @api
    setFocusOnFirstField() {
        if (!this.isLoading) {
            // Focus on Gender Identity field for screen reader accessibility
            Promise.resolve().then(() => {
                const editFormHeader = this.template.querySelector('.edit-form-heading');
                if (editFormHeader) {
                editFormHeader.focus();
                this.shouldFocusOnFirstField = false;
                }
            });
        } else {
            // If still loading, set flag to focus after render
            this.shouldFocusOnFirstField = true;
        }
    }

    /**
     * @description Handler for save button click
     * Saves both Gender Identity and Timezone only if values have changed
     * @api
     */
    @api
    async handleSave() {
        // Validate required fields
        if (!this.selectedTimeZone) {
            this.saveError = 'Please select a timezone.';
            return;
        }

        // Check if any values have changed
        const hasGenderIdentityChanged = this.genderIdentity !== this.selectedGenderIdentity;
        const hasTimeZoneChanged = this.timeZone !== this.selectedTimeZone;

        // If no changes, show success toast and close edit mode
        if (!hasGenderIdentityChanged && !hasTimeZoneChanged) {
            // Show success toast
            const successToast = new ShowToastEvent({
                message: PreferenceUpdateSuccess,
                variant: 'success'
            });
            this.dispatchEvent(successToast);
            
            // Dispatch success event to parent container to switch to view mode
            // Pass detail to indicate no refresh needed since no data changed
            this.dispatchEvent(new CustomEvent('savesuccess', {
                detail: { shouldRefresh: false }
            }));
            return;
        }
        else {

            this.isSaving = true;
            this.saveError = '';

            try {
                // Call controller with both parameters as a wrapper
                const updateSuccess = await updateAccountPreferenceDetails({
                    personAccountId: this.recordId,
                    genderIdentityId: this.selectedGenderIdentity,
                    newTimeZoneKey: this.selectedTimeZone 
                });

                if (!updateSuccess) {
                    // Check if it's a permission error by trying to determine error type
                    // The controller will return false for permission errors
                    this.saveError = ErrorSystemPreferencesLabel;
                    this.logNebulaWarningLogs('Failed to update preferences - possible permission issue');
                    this.isSaving = false;
                    return;
                }

                // Show success toast
                const successToast = new ShowToastEvent({
                    message: PreferenceUpdateSuccess,
                    variant: 'success'
                });
                this.dispatchEvent(successToast);
                
                // Dispatch success event to parent container
                // Pass detail to indicate refresh needed since data changed
                this.dispatchEvent(new CustomEvent('savesuccess', {
                    detail: { shouldRefresh: true }
                }));

            } catch (error) {
                // Handle exception errors (likely permission or network issues)
                if (error.body && error.body.message && error.body.message.includes('permission')) {
                    this.saveError = PreferencesError;
                } else {
                    this.saveError = ErrorSystemPreferencesLabel;
                }
                this.logNebulaWarningLogs('Save error: ' + JSON.stringify(error));
            } finally {
                this.isSaving = false;
            }
        }
    }

    /**
     * @description Handler for Gender Identity change from terminology selector
     * Pattern copied from PatientRegistration component
     */
    handleGenderIdentityChange(event) {
        // Terminology selector returns { value, label } in event.detail
        const { value } = event.detail;
        
        // Store the CodeSetBundle ID
        this.selectedGenderIdentity = value || '';
    }

    /**
     * @description Handler for timezone change
     */
    handleTimeZoneChange(event) {
        this.selectedTimeZone = event.detail.value;
    }
    
    /**
     * @description Handler for cancel button click
     */
    handleCancel() {
        // Dispatch custom event to parent container
        this.dispatchEvent(new CustomEvent('canceledit'));
    }

    /**
     * @description Checks if all data has been loaded
     */
    checkAllDataLoaded() {
        if (this.isTimeZoneOptionsLoaded && this.isPreferenceDetailsLoaded && this.isPermissionChecked) {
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