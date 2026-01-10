import { LightningElement, track } from 'lwc';
import { loadStyle } from 'lightning/platformResourceLoader';
import NoHeader from '@salesforce/resourceUrl/NoHeader';

const CONTENT_SIZE_COLLAPSED = 11,
CONTENT_SIZE_EXPANDED = 9,
NAVIGATION_SIZE_COLLAPSED = 1,
NAVIGATION_SIZE_EXPANDED = 3;


export default class AdminConsoleContainer extends LightningElement {
    // Navigation size constants
   
    connectedCallback() {   
        loadStyle(this, NoHeader);
    }
    @track isNavigationCollapsed = false;
    @track selectedMenuItemId;
    @track contentComponentData;
    //@track baseClasses = 'slds-col slds-h-full slds-grid slds-grid_vertical';
        
    // Getter to dynamically set CSS classes for the navigation area
    // This controls the width and visibility based on `isNavigationCollapsed`
    get navigationClasses() {
        // Custom class for styling, SLDS padding
        if (this.isNavigationCollapsed) {
            return 'admin-console-navigation-collapsed slds-border_right';
        }
        return 'admin-console-navigation slds-border_right';
    }
    // Getter to dynamically set the size attribute for lightning-layout-item for navigation
    get navigationSize() {
        // 1/12 when collapsed (small space for toggle button), 3/12 (3 out of 12 columns) when expanded
        if (this.isNavigationCollapsed) {
            return NAVIGATION_SIZE_COLLAPSED;
        }
        return NAVIGATION_SIZE_EXPANDED;
    }
    // Getter to dynamically set CSS classes for the toggle button
    // This positions the button absolutely when collapsed
    get toggleButtonClasses() {
        if (this.isNavigationCollapsed) {
            return 'toggle-button-absolute';
        }
        return 'toggle-button-container';
    }
    // Getter to dynamically set CSS classes for the navigation content area
    // This controls visibility and styling based on collapse state
    get navigationContentClasses() {
        const baseClasses = 'slds-col slds-h-full slds-grid slds-grid_vertical';
        if (this.isNavigationCollapsed) {
            return `${baseClasses} slds-hide`;
        }
        return `${baseClasses} slds-grow`;
    }
    // Getter to dynamically set the size attribute for lightning-layout-item for content area
    get contentAreaSize() {
        // 11/12 when navigation is collapsed, 9/12 when navigation is expanded
        if (this.isNavigationCollapsed) {
            return CONTENT_SIZE_COLLAPSED;
        }
        return CONTENT_SIZE_EXPANDED;
    }
    // Getter to dynamically set the icon for the collapse/expand button
    get toggleNavigationIcon() {
        if (this.isNavigationCollapsed) {
            return 'utility:justify_text';
            ;
        }
       return 'utility:close';
    }
    // Getter to dynamically set the alternative text/title for the collapse/expand button
    get toggleNavigationLabel() {
        if (this.isNavigationCollapsed) {
            return 'Expand Navigation';
        }
        return 'Collapse Navigation';
    }
    /**
     * Handles the click event for the collapse/expand button.
     * Toggles the `isNavigationCollapsed` property.
     */
    handleToggleNavigation() {
        this.isNavigationCollapsed = !this.isNavigationCollapsed;
    }
    /**
     * Handles the custom 'menuitemselected' event dispatched by the c-admin-navigation component.
     * Updates the `selectedMenuItemId` property with the ID of the clicked menu item.
     * @param {CustomEvent} event - The custom event containing the selected menu item ID.
     */
    handleMenuItemSelected(event) {
        this.selectedMenuItemId = event.detail.menuItemId;
        this.contentComponentData = event.detail;
        if(this.selectedMenuItemId && this.contentComponentData){
            const contentArea = this.template.querySelector('c-admin-content-area');
            if(contentArea) {
            contentArea.contentComponentData(this.contentComponentData);
            }
        }
      
        // In a real application, you might also want to scroll the content into view or perform other actions here.
    }

}