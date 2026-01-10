import { LightningElement, api, track } from 'lwc';
import { createLogger } from 'nebula/logger';
import getNestedHierarchy from '@salesforce/apex/AdminConsoleService.createNestedHierarchyMap';
const DEFAULT_LABEL = 'Unknown',
      DEFAULT_LEVEL_CHILD = 'child',
      DEFAULT_LEVEL_GRANDPARENT = 'grandparent',
      DEFAULT_LEVEL_PARENT = 'parent',
      DEFAULT_NAME = 'unknown',
      ZERO_VALUE = 0;

export default class AdminNavigation extends LightningElement {
    logger;
    @track treeItems = new Array(ZERO_VALUE);
    @track filteredTreeItems = new Array(ZERO_VALUE);
    @track isLoading = true;
    @track selectedItemName = '';
    @track searchTerm = '';
    @api isCollapsed = false;
    @track searchPlaceholder = 'Search...';
    @track searchInputClasses = 'search-input';
    connectedCallback() {
        this.loadNavigationData();       
    }
    async logNebulaErrorLogs(errorMessage) {
        this.logger = await createLogger();
        this.logger.error(errorMessage);
        this.logger.saveLog();
    }
    loadNavigationData() {
        this.isLoading = true;
        this.treeItems = new Array(ZERO_VALUE);
        this.filteredTreeItems = new Array(ZERO_VALUE);
        getNestedHierarchy()
            .then(hierarchyData => {
                if (hierarchyData && typeof hierarchyData === 'object') {
                    this.treeItems = this.convertToTreeItems(hierarchyData);
                    this.filteredTreeItems = [...this.treeItems];
                    // Find and dispatch the default component
                    if (!import.meta.env.SSR) {
                    this.dispatchDefaultComponent();
                    }
                }
            })
            .catch(error => {
                this.logNebulaErrorLogs(error.message);               
                this.treeItems = new Array(ZERO_VALUE);
                this.filteredTreeItems = new Array(ZERO_VALUE);
            })
            .finally(() => {
                this.isLoading = false; 
            });
    }
    convertToTreeItems(hierarchyData) {
        const treeItems = new Array(ZERO_VALUE);
        if (!hierarchyData || typeof hierarchyData !== 'object') {
            return treeItems;
        }
       
        this.processGrandparentItems(hierarchyData, treeItems);
            return this.sortTreeItems(treeItems);
    }
    processGrandparentItems(hierarchyData, treeItems) {
        for (const [grandparentKey, grandparentData] of Object.entries(hierarchyData)) {
            if (grandparentData && typeof grandparentData === 'object') {
                const grandparentItem = this.createGrandparentItem(grandparentKey, grandparentData);
                this.processParentItems(grandparentData, grandparentItem);
                treeItems.push(grandparentItem);
            }
        }
    }
    sortTreeItems(items) {
        if (Array.isArray(items)) {
            // Sort items by order property if available
            items.sort((firstItem, secondItem) => {
                let orderFirst = ZERO_VALUE,
                    orderSecond = ZERO_VALUE;
                
                if (firstItem && firstItem.order !== null) {
                    orderFirst = firstItem.order;
                }
                if (secondItem && secondItem.order !== null) {
                    orderSecond = secondItem.order;
                }
                
                return orderFirst - orderSecond;
            });

            // Recursively sort child items
            items.forEach(item => {
                if (item && item.items && Array.isArray(item.items) && item.items.length > ZERO_VALUE) {
                    item.items = this.sortTreeItems(item.items);
                }
            });
            return items;
        }
        return new Array(ZERO_VALUE);
    }
    handleSelect(event) {
        try {
            if (!event || !event.detail) {
                return;
            }
            const item = this.findItemByName(this.filteredTreeItems, event.detail.name),
                  selectedItemName = event.detail.name;
            if (selectedItemName) {
            this.selectedItemName = selectedItemName;
            if (item) {
                this.dispatchMenuItemEvents(item);
                }
            }
        } catch (error) {
            this.logNebulaErrorLogs(error.message);
        }
    }
    dispatchMenuItemEvents(item) {
        console.log('item', item);
        const eventDetail = {
            isDefault: item.defaultSelected || false,
            componentAPIName: item.componentAPIName || '',
            description: item.description || '',
            developerName: item.developerName || '',
            label: item.label || '',
            level: item.level || '',
            menuItemId: item.name || '',
            name: item.name || '',
            parametersJson: item.parametersJson || '',
            requiredPermission: item.requiredPermission || ''
        };
        this.dispatchEvent(new CustomEvent('menuitemselected', { detail: eventDetail }));
    }

    dispatchDefaultComponent() {
        const defaultItem = this.findDefaultItem(this.treeItems);
        if (defaultItem) {
            this.dispatchMenuItemEvents(defaultItem);
            this.selectedItemName = defaultItem.name;
        }
    }

    findDefaultItem(items) {
        for (const item of items) {
            if (item && item.defaultSelected === true) {
                return item;
            }
            if (AdminNavigation.hasChildItems(item)) {
                const found = this.findDefaultItem(item.items);
                if (found) {
                    return found;
                }
            }
        }
        return null;
    }
    findItemByName(items, name) {
       
        const result = this.searchItemsRecursively(items, name);
        return result;
    }
    searchItemsRecursively(items, name) {
        for (const item of items) {
            if (item && item.name === name) {
                return item;
            }
            if (AdminNavigation.hasChildItems(item)) {
                const found = this.searchItemsRecursively(item.items, name);
                if (found) {
                    return found;
                }
            }
        }
        return null;
    }
    static hasChildItems(item) {
        return item && item.items && Array.isArray(item.items) && item.items.length > ZERO_VALUE;
    }
    handleToggle(event) {
        try {
            if (!event || !event.detail) {
                return;
            }
            const isExpanded = event.detail.expanded,
                  itemName = event.detail.name;
            if (itemName) {
                this.updateItemExpandedState(this.filteredTreeItems, itemName, isExpanded);
            }
            
        } catch (error) {
            this.logNebulaErrorLogs(error.message);
        }
    }
    updateItemExpandedState(items, name, expanded) {
        try {
            if (Array.isArray(items) && name) {
            for (const item of items) {
                if (item && item.name === name) {
                    item.expanded = expanded;
                    return;
                }
                if (item && item.items && Array.isArray(item.items) && item.items.length > ZERO_VALUE) {
                    this.updateItemExpandedState(item.items, name, expanded);
                    }
                }
            }
        } catch (error) {
            this.logNebulaErrorLogs(error.message);
        }
    }
    createGrandparentItem(grandparentKey, grandparentData) {
        const grandparentItem = {
            expanded: true,
            items: [],
            label: AdminNavigation.getLabel(grandparentData, grandparentKey),
            level: grandparentData.level || DEFAULT_LEVEL_GRANDPARENT,
            name: grandparentKey || DEFAULT_NAME
        };

        this.addMetadataProperties(grandparentItem, grandparentData);
        return grandparentItem;
    }
    createParentItem(parentKey, parentData) {
        const parentItem = {
            expanded: true,
            items: [],
            label: AdminNavigation.getLabel(parentData, parentKey),
            level: parentData.level || DEFAULT_LEVEL_PARENT,
            name: parentKey || DEFAULT_NAME
        };

        this.addMetadataProperties(parentItem, parentData);
        return parentItem;
    }
    createChildItem(childKey, childData) {
        const childItem = {
            label: AdminNavigation.getLabel(childData, childKey),
            level: childData.level || DEFAULT_LEVEL_CHILD,
            name: childKey || DEFAULT_NAME
        };

        this.addMetadataProperties(childItem, childData);
        return childItem;
    }
    addMetadataProperties(item, data) {
        this.addCoreMetadataProperties(item, data);
        this.addExtendedMetadataProperties(item, data);
    }
    addCoreMetadataProperties(item, data) {
        if (data.DeveloperName) {
            item.developerName = data.DeveloperName;
        }
        if (data.Order !== null) {
            item.order = data.Order;
        }
        if (data.ParametersJson) {
            item.parametersJson = data.ParametersJson;
        }
        if (data.RequiredPermission) {
            item.requiredPermission = data.RequiredPermission;
        }
        return this;
    }
    addExtendedMetadataProperties(item, data) {
        if (data.DefaultSelected !== null) {
            item.defaultSelected = data.DefaultSelected;
        }
        if (data.IsActive !== null) {
            item.isActive = data.IsActive;
        }
        if (data.ComponentAPIName) {
            item.componentAPIName = data.ComponentAPIName;
        }
        if (data.Description) {
            item.description = data.Description;
        }
        return this;
    }
    processParentItems(grandparentData, grandparentItem) {
        if (!grandparentData.children || typeof grandparentData.children !== 'object') {
            return;
        }

        for (const [parentKey, parentData] of Object.entries(grandparentData.children)) {
            if (parentData && typeof parentData === 'object') {
                const parentItem = this.createParentItem(parentKey, parentData);
                this.processChildItems(parentData, parentItem);
                grandparentItem.items.push(parentItem);
            }
        }
    }
    processChildItems(parentData, parentItem) {
        if (!parentData.children || typeof parentData.children !== 'object') {
            return;
        }

        for (const [childKey, childData] of Object.entries(parentData.children)) {
            if (childData && typeof childData === 'object') {
                const childItem = this.createChildItem(childKey, childData);
                parentItem.items.push(childItem);
            }
        }
    }
    static getLabel(obj, objkey){
        return obj.label || objkey || DEFAULT_LABEL;
    }
    get navigationContainerClasses() {
        if (this.isCollapsed) {
            return 'admin-navigation collapsed';
        }
        return 'admin-navigation';
    }
    handleSearchInput(event) {
    try { 
        const searchValue = event.target.value;
        this.searchTerm = searchValue;
        
        // If search is empty or too short, show all items immediately
        if (!searchValue) {
            this.filteredTreeItems = [...this.treeItems];
            return;
        }
        
        // Perform simple search
        this.performSearch(searchValue);
        } catch (error) {
            this.logNebulaLogs(`Search error: ${error.message}`);
            this.filteredTreeItems = [...this.treeItems];
        }
    }
    
    performSearch(searchTerm) {
            const searchResults = this.searchItemsRecursivelyForSearch(this.treeItems, searchTerm.toLowerCase());
            this.filteredTreeItems = searchResults;      
    }
    
    searchItemsRecursivelyForSearch(items, searchTerm) {
        const results = [];
        
        for (const item of items) {
            
            // Check if current item matches search
            const isMatch = AdminNavigation.isItemMatch(item, searchTerm);
            
            // Create a copy of the item for filtered results
            const filteredItem = { ...item };
            
            // Recursively search children
            if (AdminNavigation.hasChildItems(item)) {
                const childResults = this.searchItemsRecursivelyForSearch(item.items, searchTerm);
                if (childResults.length > ZERO_VALUE) {
                    filteredItem.items = childResults;
                    // If children match, include parent even if it doesn't match directly
                    // Expand parent items to show matching children
                    filteredItem.expanded = true;
                    results.push(filteredItem);
                    continue;
                }
            }
            
            // If current item matches or has matching children, include it
            if (isMatch) {
                // Expand matching items to show their content
                filteredItem.expanded = true;
                results.push(filteredItem);
            }
        }
        
        return results;
    }
    
    static isItemMatch(item, searchTerm) {
        if (!item || !searchTerm) return false;
        
        // Search only in label field
        const label = (item.label || '').toLowerCase();
        
        return label.includes(searchTerm);
    }

    get hasOriginalItems() {
        return Array.isArray(this.treeItems) && this.treeItems.length > ZERO_VALUE ;
    }
    
    get hasItems() {
        return Array.isArray(this.filteredTreeItems) && this.filteredTreeItems.length > ZERO_VALUE;
    }
}