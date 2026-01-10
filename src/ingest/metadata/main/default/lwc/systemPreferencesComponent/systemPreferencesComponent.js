import { LightningElement, api } from 'lwc';

/**
 * @description Container LWC component that manages System Preferences view and edit modes.
 *              Switches between viewSystemPreferencesComponent and editSystemPreferencesComponent.
 * @see HZCM-730
 */
export default class SystemPreferencesComponent extends LightningElement {
    @api recordId;
    
    // Component state
    isEditMode = false;
    
    // Flags for post-render operations
    shouldFocusEditComponent = false;
    shouldFocusViewHeader = false;
    shouldRefreshViewData = false;
    
    /**
     * @description Lifecycle hook to handle post-render operations
     */
    renderedCallback() {
        // Handle focus on edit component
        if (this.shouldFocusEditComponent) {
            this.shouldFocusEditComponent = false;
            const editComponent = this.template.querySelector('c-edit-system-preferences-component');
            if (editComponent) {
                editComponent.setFocusOnFirstField();
            }
        }
        
        // Refresh view component data after save
        // View component stays in DOM (hidden with CSS), so wire results are preserved
        // We can now successfully call refreshApex() to fetch updated data
        if (this.shouldRefreshViewData) {
            this.shouldRefreshViewData = false;
            const viewComponent = this.template.querySelector('c-view-system-preferences-component');
            if (viewComponent) {
                viewComponent.refreshData();
            }
        }
        
        // Handle focus on view header after save
        if (this.shouldFocusViewHeader) {
            this.shouldFocusViewHeader = false;
            const headerTitle = this.template.querySelector('.slds-card__header-title');
            if (headerTitle) {
                // Set tabindex to make it focusable and focus
                headerTitle.setAttribute('tabindex', '-1');
                headerTitle.focus();
            }
        }
    }
    
    /**
     * @description Computed CSS class for view mode container
     */
    get viewModeClass() {
        return this.isEditMode ? 'slds-hide' : '';
    }
    
    /**
     * @description Computed CSS class for edit mode container
     */
    get editModeClass() {
        return this.isEditMode ? '' : 'slds-hide';
    }
    
    /**
     * @description Handler for edit button click
     * @api
     */
    @api
    handleEdit() {
        this.isEditMode = true;
        this.shouldFocusEditComponent = true;
    }
    
    /**
     * @description Handler for cancel button click
     * @api
     */
    @api
    handleCancel() {
        this.isEditMode = false;
        this.shouldFocusViewHeader = true;
    }
    
    /**
     * @description Handler for save success - switches back to view mode
     * @param {Event} event - Custom event with detail indicating if refresh is needed
     * @api
     */
    @api
    handleSaveSuccess(event) {
        this.isEditMode = false;
        // Only refresh view data if changes were actually saved
        // When no changes were made, event.detail.shouldRefresh will be false
        this.shouldRefreshViewData = event?.detail?.shouldRefresh !== false;
        this.shouldFocusViewHeader = true;
    }
}