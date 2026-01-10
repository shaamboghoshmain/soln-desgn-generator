import { LightningElement, api, wire, track } from 'lwc';
import { refreshApex } from "@salesforce/apex";
import { publish, createMessageContext } from 'lightning/messageService';
import { getObjectInfo } from 'lightning/uiObjectInfoApi';
import LIST_VIEW_CHANNEL from '@salesforce/messageChannel/ListViewSelector__c';
import getActiveListViews from '@salesforce/apex/ListViewSelectorController.getActiveListViews';
import { createLogger } from 'nebula/logger';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import SELECT_LIST_VIEW from '@salesforce/label/c.SelectListView';
import NO_LIST_VIEW from '@salesforce/label/c.NoListView';


export default class ListViewSelector extends LightningElement {
    @api objectName;    
    @api recordType;
    @api appName;
    messageContext = createMessageContext();
    disabled = false;
    @track isDropdownOpen = false;

    params;
    listViews = [];
    selectedId = null;
    objectPluralLabel = '';
    objectIconName = '';
    isLoading = true;
    @track wiredListViews;
    hasRendered = false;
    @track noListViewLabel = NO_LIST_VIEW;



    async logNebulaErrorLogs(errorMessage) {
        this.logger = await createLogger();
        this.logger.error(errorMessage);
        this.logger.saveLog();
    }

    showToast(title, message, variant) {
        const event = new ShowToastEvent({
            title: title,
            message: message,
            variant: variant
        });
        this.dispatchEvent(event);
    }
    
    connectedCallback() {
        this.params = {
            objectName: this.objectName || '',
            recordType: this.recordType || '',
            appName: this.appName || ''
        };
        
        // Bind click outside handler for dropdown closure
        this._handleClickOutside = this.handleClickOutside.bind(this);
    }

    disconnectedCallback() {
        // Clean up event listener
        if (typeof document !== 'undefined') {
            document.removeEventListener('click', this._handleClickOutside, true);
        }
    }

    @wire(getObjectInfo, { objectApiName: '$objectName' })
    objectInfo({ data, error }) {
        if (data) {
            this.objectPluralLabel = data.labelPlural;
        } else if (error) {
            this.logNebulaErrorLogs(error.message); 
            this.objectPluralLabel = this.objectName;
        }
    }


    @wire(getActiveListViews, { params: "$params" })
    wiredListViewsResult(results) {
      this.wiredListViews = results;
      this.isLoading = true;

      if (results.data) {
        const baseClasses = 'anchor-item slds-media slds-listbox__option slds-media_center slds-media_small slds-listbox__option_plain slds-text-link_reset';
        this.listViews = results.data.map(item => ({
            id: item.Id,
            title: item["th_dev__Title__c"],
            developerName: item.DeveloperName,
            objectName: item["th_dev__ObjectApiName__c"],
            fieldsToDisplay: item["th_dev__FieldstoDisplay__c"],
            filterCriteria: item["th_dev__FilterCriteria__c"],
            orderCriteria: item["th_dev__OrderCriteria__c"],
            recordsPerPage: item["th_dev__RecordsPerPage__c"],
            enableSearch: item["th_dev__EnableSearch__c"],
            enableRowSelection: item["th_dev__EnableRowSelection__c"],
            rowActions: item["th_dev__RowActions__c"],
            iconName: item["th_dev__IconName__c"],
            isDefault: item["th_dev__Default__c"] === true,
            isSelected: false,
            ariaSelected: 'false', // String value for ARIA
            tabIndex: '-1',
            itemClass: baseClasses
        }));

        // Get icon from first list view (assuming all list views for same object)
        if (this.listViews.length > 0 && this.listViews[0].iconName) {
            this.objectIconName = this.listViews[0].iconName;
        }

        if (this.listViews.length > 0) {
            const defaultItem = this.listViews.find(item => item.isDefault);
            if (defaultItem) {
                this.selectedId = defaultItem.id;
                this.updateSelection();
                // Defer initial publish so subscribers in sibling components are ready
                Promise.resolve().then(() => this.publishSelection());
            } else {
                // No default item, turn off loader
                this.isLoading = false;
            }
        } else {
            // No list views, turn off loader
            this.isLoading = false;
        }
        }
        else if (results.error) {
            this.showToast('Error', results.error.body?.message, 'error');
            this.logNebulaErrorLogs(results.error.body?.message); 
            this.isLoading = false; 
        }
    }

    refreshListViews() {
        refreshApex(this.wiredListViews);
    }

    renderedCallback() {
        if(this.hasRendered) {
          this.refreshListViews();
          this.hasRendered = false; 
        }else{
          this.hasRendered = true;   
        }
      }

          /**
     * UI Actions
     */
    toggleDropdown(event) {
        if (this.disabled) {
            return;
        }
        
        // Stop event propagation to prevent immediate close from same click
        if (event) {
            event.stopPropagation();
        }
        
        this.isDropdownOpen = !this.isDropdownOpen;
        
        if (this.isDropdownOpen) {
            // Add click outside listener when opening dropdown
            // Use capture phase to catch clicks before they bubble
            if (typeof document !== 'undefined') {
                document.addEventListener('click', this._handleClickOutside, true);
            }
            
            // Focus selected item after dropdown opens
            Promise.resolve().then(() => {
                this.focusSelectedItem();
            });
        } else {
            // Remove click outside listener when closing dropdown
            if (typeof document !== 'undefined') {
                document.removeEventListener('click', this._handleClickOutside, true);
            }
        }
    }

    /**
     * Close dropdown and clean up event listeners
     */
    closeDropdown() {
        if (!this.isDropdownOpen) return;
        this.isDropdownOpen = false;
        if (typeof document !== 'undefined') {
            document.removeEventListener('click', this._handleClickOutside, true);
        }
    }

    /**
     * Handle clicks outside the dropdown to close it
     */
    handleClickOutside(event) {
        if (!this.isDropdownOpen) return;

        // Get the dropdown trigger container
        const dropdownTrigger = this.template.querySelector('.slds-dropdown-trigger');
        
        // Check if the click is outside the dropdown component
        if (dropdownTrigger && !dropdownTrigger.contains(event.target)) {
            this.closeDropdown();
        }
    }
    /**
     * Accessibility: keyboard support on trigger
     */
    handleTriggerKeydown(event) {
        if (this.disabled) return;
        
        switch (event.key) {
            case 'Escape':
            case 'Esc':
                if (this.isDropdownOpen) {
                    event.preventDefault();
                    this.closeDropdown();
                }
                break;
            case 'ArrowDown':
            case 'Down':
                event.preventDefault();
                if (!this.isDropdownOpen) {
                    this.isDropdownOpen = true;
                }
                this.focusFirstItem();
                break;
            case 'ArrowUp':
            case 'Up':
                event.preventDefault();
                if (!this.isDropdownOpen) {
                    this.isDropdownOpen = true;
                }
                this.focusLastItem();
                break;
            default:
                break;
        }
    }

    /**
     * Handle mouse hover to focus menu item
     */
    handleMenuFocus(event) {
        const item = event.currentTarget;
        // Focus the item when mouse enters
        item.focus();
        // Update focus class to show visual focus
        this.updateFocusClass(item);
    }

    
    handleListViewSelect(event) {
        const id = event.currentTarget.dataset.id;
        
        // Early return if same item selected - avoids unnecessary updates and duplicate message publishing
        if (id === this.selectedId) {
            this.closeDropdown();
           
                this.focusTriggerButton();
          
            return;
        }
        
        // Update selection for new item
        this.selectedId = id;
        this.closeDropdown();
        this.updateSelection();
        this.publishSelection();
        
        // Return focus to trigger button after selection
       
            this.focusTriggerButton();
      
    }

    /**
     * Focus the dropdown trigger button
     */
    focusTriggerButton() {
        const trigger = this.template.querySelector('lightning-button-icon');
        if (trigger) {
            trigger.focus();
        }
    }

    updateSelection() {
        const items = this.getMenuItems();
        const baseClasses = 'anchor-item slds-media slds-listbox__option slds-media_center slds-media_small slds-listbox__option_plain slds-text-link_reset';
        const activeElement = this.template.activeElement;
        
        this.listViews = this.listViews.map(item => {
            const isSelected = item.id === this.selectedId;
            const itemElement = items.find(el => el.dataset.id === item.id);
            const isFocused = itemElement === activeElement;
            
            // Focus class is managed by keyboard/mouse navigation, not selection
            const focusClass = isFocused ? ' slds-has-focus' : '';
            
            return {
                ...item,
                isSelected: isSelected,
                ariaSelected: isSelected ? 'true' : 'false', // String value for ARIA
                tabIndex: isSelected ? '0' : '-1',
                itemClass: baseClasses + focusClass
            };
        });
    }

    publishSelection() {
        const item = this.listViews.find(lv => lv.id === this.selectedId);
        if (!item) {
            this.isLoading = false;
            return;
        }

        const payload = {
            messageToSend: {
                listViewId: item.id,
                listViewName: item.developerName,
                title: item.title,
                objectName: item.objectName,
                fieldsToDisplay: item.fieldsToDisplay,
                filterCriteria: item.filterCriteria,
                orderCriteria: item.orderCriteria,
                recordsPerPage: item.recordsPerPage,
                enableSearch: item.enableSearch,
                enableRowSelection: item.enableRowSelection,
                rowActions: item.rowActions,
                iconName: item.iconName,
                hideTitle: false,
                hideButtons: false,
                isChildComponent: false,
                isDefault: item.isDefault,
                isActive: item.IsActive
            },
            source: 'listViewSelector'
        };

        publish(this.messageContext, LIST_VIEW_CHANNEL, payload);
        // Turn off loader after publishing
        this.isLoading = false;
    }

    get selectedTitle() {
        const selected = this.listViews.find(item => item.isSelected);
        return selected ? selected.title : SELECT_LIST_VIEW;
    }



    get hasObjectIcon() {
        return this.objectIconName && this.objectIconName.length > 0;
    }

    get displayTitle() {
        return this.objectPluralLabel || this.objectName;
    }

    get listViewAriaLabel() {
        return `${SELECT_LIST_VIEW} ${this.objectName}`;
    }

    get triggerAriaLabel() {
        const selected = this.listViews.find(item => item.isSelected);
        if (selected) {
            return `Selected List View: ${selected.title}`;
        }
        return this.listViewAriaLabel;
    }



    get hasNoListViews() {
        return this.listViews.length === 0;
    }

    get dropdownTriggerClass() {
        return this.isDropdownOpen
            ? 'slds-dropdown-trigger slds-dropdown-trigger_click slds-is-open'
            : 'slds-dropdown-trigger slds-dropdown-trigger_click';
    }

    /**
     * Accessibility: keyboard navigation in menu
     */
    handleMenuKeydown(event) {
        const items = this.getMenuItems();
        if (!items.length) return;
        const currentIndex = this.getFocusedItemIndex(items);
        switch (event.key) {
            case 'Escape':
            case 'Esc':
                event.preventDefault();
                this.closeAndFocusTrigger();
                break;
            case 'ArrowDown':
            case 'Down':
                event.preventDefault();
                this.focusNextItem(items, currentIndex);
                break;
            case 'ArrowUp':
            case 'Up':
                event.preventDefault();
                this.focusPrevItem(items, currentIndex);
                break;
            case 'Tab':
                this.closeDropdown();
                break;
            default:
                break;
        }
    }

    /**
     * Helper methods for focus management
     */
    getMenuItems() {
        return Array.from(this.template.querySelectorAll('.anchor-item'));
    }

    /**
     * Update focus class on menu items based on currently focused element
     */
    updateFocusClass(focusedElement) {
        const items = this.getMenuItems();
        const baseClasses = 'anchor-item slds-media slds-listbox__option slds-media_center slds-media_small slds-listbox__option_plain slds-text-link_reset';
        
        // Update listViews array with new focus classes
        this.listViews = this.listViews.map(item => {
            const itemElement = items.find(el => el.dataset.id === item.id);
            const isFocused = itemElement === focusedElement;
            
            // Only add slds-has-focus if it's the focused element (not just selected)
            const focusClass = isFocused ? ' slds-has-focus' : '';
            
            return {
                ...item,
                itemClass: baseClasses + focusClass
            };
        });
    }

    getFocusedItemIndex(items) {
        const activeElement = this.template.activeElement;
        const index = items.findIndex(item => item === activeElement);
        return index;
    }

    focusFirstItem() {
        const items = this.getMenuItems();
        if (items.length > 0) {
            items[0].focus();
            this.updateFocusClass(items[0]);
        }
    }

    focusLastItem() {
        const items = this.getMenuItems();
        if (items.length > 0) {
            items[items.length - 1].focus();
            this.updateFocusClass(items[items.length - 1]);
        }
    }

    focusSelectedItem() {
        const items = this.getMenuItems();
        const selectedItem = items.find(item => item.getAttribute('aria-selected') === 'true');
        if (selectedItem) {
            selectedItem.focus();
            this.updateFocusClass(selectedItem);
        } else if (items.length > 0) {
            items[0].focus();
            this.updateFocusClass(items[0]);
        }
    }

    focusNextItem(items, currentIndex) {
        
        let nextItem;
        
        // If no item is focused (-1), start at first item
        if (currentIndex < 0) {
            nextItem = items[0];
        } 
        // If not at the end, focus next item
        else if (currentIndex < items.length - 1) {
            nextItem = items[currentIndex + 1];
        } 
        // Wrap to first item
        else {
            nextItem = items[0];
        }
        
        if (nextItem) {
            nextItem.focus();
            this.updateFocusClass(nextItem);
        }
    }

    focusPrevItem(items, currentIndex) {
        
        let prevItem;
        
        // If no item is focused (-1), start at last item
        if (currentIndex < 0) {
            prevItem = items[items.length - 1];
        }
        // If not at the start, focus previous item
        else if (currentIndex > 0) {
            prevItem = items[currentIndex - 1];
        }
        // Wrap to last item
        else {
            prevItem = items[items.length - 1];
        }
        
        if (prevItem) {
            prevItem.focus();
            this.updateFocusClass(prevItem);
        }
    }

    closeAndFocusTrigger() {
        this.closeDropdown();
        
        // Return focus to trigger button
       
            this.focusTriggerButton();
        
    }
}