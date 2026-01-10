/*
 * reusableRelatedList.js
 * DESCRIPTION:
 * Enhanced JavaScript controller implementing with comprehensive
 * page header functionality and modern list view features. This controller
 * demonstrates proper integration.
 * 
 * SLDS v2 FEATURES IMPLEMENTED:
 * - slds-page-header with full action support
 * - Dynamic column generation with proper ARIA attributes
 * - Modern pagination controls
 * - Error handling with user-friendly messages
 *  
 * DEPENDENCIES:
 * - Lightning/uiObjectInfoApi: Object and field metadata
 * - Lightning/navigation: Record navigation
 * - Lightning/platformShowToastEvent: User notifications
 * - Lightning/pageReferenceUtils: Default field values
 * - Lightning/encodeDefaultFieldValues: Default field values
 */
 
import { LightningElement, api, track, wire } from 'lwc';
import getRelatedRecords from '@salesforce/apex/ReusableRelatedListController.getRelatedRecords';
import { getObjectInfo } from 'lightning/uiObjectInfoApi';
import { NavigationMixin } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { encodeDefaultFieldValues } from 'lightning/pageReferenceUtils';

export default class ReusableRelatedList extends NavigationMixin(LightningElement) {
    // PUBLIC API PROPERTIES
    @api recordId; // provided by Lightning on Record Pages
    @api objectApiName ;
    @api relationshipField = '';
    @api fieldsToDisplay ;
    @api childObjectApiName ;
    @api recordTypeId='';
    _recordsPerPage = 5;
    @api
    get recordsPerPage() {
        return this._recordsPerPage;
    }
    set recordsPerPage(value) {
        const parsed = parseInt(value, 10);
        this._recordsPerPage = isNaN(parsed) ? 5 : parsed;
    }
    @api enableNewRecord = false;
    @api orderByClause = 'Name ASC';
    @api title;
    @api iconName = 'standard:related_list';
    @api showObjectLabel = false;
    @api recordTypeFilter;    
    // REACTIVE PROPERTIES
    @track data = [];
    @track error;
    @track columns = [];
    @track filteredData = [];
    @track paginatedData = [];
    @track selectedRecords = [];    
    @track sortBy;
    @track sortDirection = 'asc';
    @track isLoading = true;    
    @track currentPage = 1;
    @track totalPages = 1;
    @track totalRecords = 0;  
    @track initialized = false;
    @track showAll = false;
    // WIRE SERVICES    
    @wire(getObjectInfo, { objectApiName: '$objectApiName' })
    wiredObjectInfo({ error, data }) {
        if (data) {
            this.objectInfo = data;
            if (!this.initialized) {
                this.initializeComponent();
            }
        } else if (error) {
            this.handleError('Failed to load object metadata', error);
        }
    }

    @wire(getObjectInfo, { objectApiName: '$childObjectApiName' })
    wiredChildObjectInfo({ error, data }) {
        if (data && this.childObjectApiName) {
            this.objectInfo = data;
            if (!this.initialized) {
                this.initializeComponent();
            }
        }else if (error && this.childObjectApiName) {
            this.handleError('Failed to load child object metadata', error);
        }
    }

    // LIFECYCLE HOOKS    
    connectedCallback() {
        this.updateLastRefreshed();
    }

    disconnectedCallback() {}

    // INITIALIZATION    
    @api async initializeComponent() {
        try {
            this.isLoading = true;
            this.error = null;
            
            await this.buildColumns();
            await this.loadData();            
        } catch (error) {
            this.handleError('Failed to initialize component', error);
        } finally {
            this.isLoading = false;
            this.initialized = true;
        }
    }

_cleanFieldApiName(fieldApiName) {
    if (!fieldApiName) return '';
    let cleanField = fieldApiName;
    const doubleUnderscoreIndex = cleanField.indexOf('__');
    if (doubleUnderscoreIndex !== -1) {
        cleanField = cleanField.substring(doubleUnderscoreIndex + 2); // Result: 'Amount__c'
    }
    cleanField = cleanField.replace(/__c$/i, ''); // Result: 'Amount'
    cleanField = cleanField.replace(/_/g, ' ');     
    return cleanField; // Returns 'Amount'
}

_capitalizeWords(str) {
    return str.toLowerCase().split(' ').map(word => {
        if (!word) return '';
        return word.charAt(0).toUpperCase() + word.slice(1);
    }).join(' ');
}
getCleanRelationshipLabel(fieldName, relationshipPrefix) {
    if (!fieldName.includes('.')) { return fieldName; }
    const fieldPart = fieldName.substring(fieldName.indexOf('.') + 1);
    const cleanPrefix = relationshipPrefix.replace(/__r$/i, '');
    const capitalizedPrefix = this._capitalizeWords(cleanPrefix);
    const cleanedField = this._cleanFieldApiName(fieldPart);
    const capitalizedField = this._capitalizeWords(cleanedField);
    return capitalizedPrefix + ' ' + capitalizedField;
}

// --------------------------------------------------------------------------
    async buildColumns() {
        if (!this.objectInfo?.fields) {
            return;
        }
    
        const fields = this.fieldsToDisplay.split(',').map(f => f.trim());
        const objectFields = this.objectInfo.fields;        
        this.columns = [];
        
        // Convert objectFields map to an iterable array for easy searching
        const allFieldsArray = Object.values(objectFields);
    
        for (const fieldName of fields) {
            const isRelationshipField = fieldName.includes('.');
            if (isRelationshipField) {
                const relationshipPrefix = fieldName.substring(0, fieldName.indexOf('.')); 
                const lookupFieldMetadata = allFieldsArray.find(field => {
                    return field.relationshipName === relationshipPrefix;
                });

                if (!lookupFieldMetadata) continue;

                const friendlyLabel = this.getCleanRelationshipLabel(fieldName, relationshipPrefix);
                const column = {
                    fieldName: fieldName, 
                    label: friendlyLabel, 
                    type: 'text',
                    isLookupField: true,
                    sortable: true,
                    showSortIcon: this.sortBy === fieldName,
                    sortIcon: this.getSortIcon(),
                    sortDirection: this.sortDirection,
                    sortAriaLabel: `Sort by ${lookupFieldMetadata.label}`,
                    ariaSortValue: this.getAriaSortValue(fieldName),
                };
                this.columns.push(column);
                continue; 
            }
    
            // --- Handle Direct Fields (Existing Logic) ---
            const fieldInfo = objectFields[fieldName];
            if (!fieldInfo) {
                continue;
            }

            const column = {
                fieldName: fieldName,
                label: fieldInfo.label,
                type: this.getColumnType(fieldInfo),
                sortable: true,
                isEditable: this.isEditableField(fieldInfo),
                showSortIcon: this.sortBy === fieldName,
                sortIcon: this.getSortIcon(),
                sortDirection: this.sortDirection,
                sortAriaLabel: `Sort by ${fieldInfo.label}`,
                ariaSortValue: this.getAriaSortValue(fieldName),
                
                // Type flags for template rendering
                isNameField: fieldName === 'Name' || fieldName.endsWith('Name'),
                isCurrency: fieldInfo.dataType === 'Currency',
                isDate: fieldInfo.dataType === 'Date' || fieldInfo.dataType === 'DateTime',
                isEmail: fieldInfo.dataType === 'Email',
                isPhone: fieldInfo.dataType === 'Phone',
                isUrl: fieldInfo.dataType === 'Url',
                isBoolean: fieldInfo.dataType === 'Boolean'
            };
            this.columns.push(column);
        }        
    }

    getColumnType(fieldInfo) {
        const typeMap = {
            'Currency': 'currency',
            'Date': 'date',
            'DateTime': 'date',
            'Email': 'email',
            'Phone': 'phone',
            'Url': 'url',
            'Boolean': 'boolean',
            'Double': 'number',
            'Int': 'number',
            'Percent': 'percent'
        };        
        return typeMap[fieldInfo.dataType] || 'text';
    }

    isEditableField(fieldInfo) {
        return fieldInfo.updateable && !fieldInfo.calculated && !fieldInfo.autoNumber;
    }

    // DATA LOADING AND PROCESSING
    async loadData() {
        this.data = await this.fetchRecords();
        this.processData();
    }

    async fetchRecords() {
        try {
            const parentId = this.recordId ? this.recordId : null;
            //const [sortField, sortDirRaw] = (this.orderByClause || '').split(/\s+/);
            //const sortBy = sortField || this.sortBy;
            //const sortDirection = (sortDirRaw || this.sortDirection || 'asc').toUpperCase();
            let records = await getRelatedRecords({
                parentId,
                childObjectApiName: this.childObjectApiName,
                relationshipField: this.relationshipField,
                fields: this.fieldsToDisplay,
                sortBy: null,
                sortDirection: null,                
                recordTypeFilter: this.recordTypeFilter
            });           
            // Flatten nested fields like Owner.Name into keys matching fieldsToDisplay
            records = records.map(r => this.flattenRecord(r));
             return records;
        } catch (e) {
            // Fallback to empty array on error
            this.handleError('Failed to fetch records', e);
            return [];
        }
    }

     // In reusableRelatedList.js, replace your existing flattenRecord method:
     flattenRecord(record) {
        const flat = { Id: record.Id };
        const fields = this.fieldsToDisplay.split(',').map(f => f.trim());
        
        for (const apiName of fields) {
            const path = apiName.split('.');
            let value = record;
            let relatedId = null;
    
            // Traverse the path to get the final name/value and capture the related ID
            for (let i = 0; i < path.length; i++) {
                const segment = path[i];
                if (i === path.length - 2 && path.length > 1) { 
                    if (value && value[segment] && value[segment].Id) {
                        relatedId = value[segment].Id;
                    }
                }    
                value = value ? value[segment] : null;
            }
            
            flat[apiName] = value;
    
            if (relatedId && apiName.includes('.')) {
                const lookupFieldKey = apiName.substring(0, apiName.lastIndexOf('.')) + '.Id';
                flat[lookupFieldKey] = relatedId;
            }
        }
        return flat;
    }

    processData() {
        let processedData = [...this.data];        
        // Apply sorting
        if (this.sortBy) {
            processedData = this.sortData(processedData);
        }        
        this.filteredData = processedData;
        this.totalRecords = processedData.length;
        this.calculatePagination();
        this.updatePaginatedData();
        this.updateColumnSortIcons();
    }

    sortData(data) {
        const isReverse = this.sortDirection === 'desc' ? -1 : 1;
        return data.sort((a, b) => {
            let valueA = a[this.sortBy];
            let valueB = b[this.sortBy];
            // Handle null/undefined values
            if (valueA == null && valueB == null) return 0;
            if (valueA == null) return isReverse;
            if (valueB == null) return -isReverse;
            
            // Type-specific comparison
            const column = this.columns.find(col => col.fieldName === this.sortBy);
            if (column?.type === 'date') {
                valueA = new Date(valueA);
                valueB = new Date(valueB);
            } else if (column?.type === 'number' || column?.type === 'currency') {
                valueA = new Number(valueA);
                valueB = new Number(valueB);                
            } else {
                valueA = String(valueA).toLowerCase();
                valueB = String(valueB).toLowerCase();
            }            
            if (valueA > valueB) return isReverse;
            if (valueA < valueB) return -isReverse;
        });
    }

    calculatePagination() {
        if (this.showAll) {
            this.totalPages = 1;
            this.currentPage = 1;
            return;
        }
        this.totalPages = Math.ceil(this.totalRecords / this.recordsPerPage) || 1;
        this.currentPage = Math.min(this.currentPage, this.totalPages);
        this.currentPage = Math.max(this.currentPage, 1);
    }

    updatePaginatedData() {
        const source = this.showAll ? this.filteredData : this.filteredData.slice(
            (this.currentPage - 1) * this.recordsPerPage,
            (this.currentPage - 1) * this.recordsPerPage + this.recordsPerPage
        );
        
        this.paginatedData = source
            .map((record, index) => {
                const enhancedRecord = {
                    ...record,
                    rowNumber: (this.showAll ? 0 : (this.currentPage - 1) * this.recordsPerPage) + index + 1,
                    checkboxId: `checkbox-${record.Id}`,
                    selected: this.isRecordSelected(record.Id),
                    selectAriaLabel: `Select ${record.Name || 'record'}`,
                    emailHref: record.Email ? `mailto:${record.Email}` : '',
                    phoneHref: record.Phone ? `tel:${record.Phone}` : ''
                };

                // Build cells for template rendering to avoid computed property access
                enhancedRecord.cells = this.columns.map(col => {
                    const rawValue = record[col.fieldName];
                    const isLookupField = col.fieldName.includes('.');
                    let relatedId = null;

                    if (isLookupField) {
                        // Retrieve the related ID stored in the flattening step (e.g., 'Owner.Id')
                        const lookupFieldKey = col.fieldName.substring(0, col.fieldName.lastIndexOf('.')) + '.Id';
                        relatedId = record[lookupFieldKey]; 
                    }
                    const isRelationshipNameField = isLookupField && (
                        col.fieldName.toLowerCase().endsWith('.name') || 
                        col.fieldName.toLowerCase().endsWith('__r.name') ||
                        col.fieldName.toLowerCase().endsWith('__c') // For custom lookup fields used as the name field
                    );
                    return {
                        fieldName: col.fieldName,
                        label: col.label,
                        value: rawValue,
                        isNameField: col.isNameField,
                        isCurrency: col.isCurrency,
                        isDate: col.isDate,
                        isEmail: col.isEmail,
                        isPhone: col.isPhone,
                        isUrl: col.isUrl,
                        isBoolean: col.isBoolean,
                        sortAriaLabel: col.sortAriaLabel,
                        sortDirection: col.sortDirection,
                        ariaSortValue: col.ariaSortValue,
                        emailHref: rawValue && col.isEmail ? `mailto:${rawValue}` : '',
                        phoneHref: rawValue && col.isPhone ? `tel:${rawValue}` : '',
                        booleanIcon: col.isBoolean ? (rawValue ? 'utility:check' : 'utility:close') : null,
                        isLookupField: isLookupField, // Also needs to be returned to be used in the debug log
                        relatedRecordId: relatedId,
                        isRelationshipNameField: isRelationshipNameField
                    };
                });       
             return enhancedRecord;
            });
    }

    handleNewRecord() {
        const childApi = this.childObjectApiName;
        if (!childApi) return;
        const lookupField = this.relationshipField;
        const defaultFieldValues = encodeDefaultFieldValues({ [lookupField]: this.recordId });
        this[NavigationMixin.Navigate]({
            type: 'standard__objectPage',
            attributes: {
                objectApiName: childApi,
                actionName: 'new'
            },
            state: {
                defaultFieldValues : defaultFieldValues,                
                recordTypeId: this.recordTypeId
            }
        });
    }
    async refreshData() {
            this.isLoading = true;
            await this.loadData();
            await this.showToast('Success', 'Data refreshed successfully', 'success');
            this.isLoading = false;        
    }

    handleSort(event) {
        const fieldName = event.currentTarget.dataset.fieldName;    
        
        if (this.sortBy === fieldName) {
            this.sortDirection = this.sortDirection === 'asc' ? 'desc' : 'asc';
        } else {
            this.sortBy = fieldName;
            this.sortDirection = 'asc';
        }        
        this.processData();
    }

    handleRecordClick(event) {
        event.preventDefault();
        const recordId = event.currentTarget.dataset.recordId;
        this.navigateToRecord(recordId, 'view');
    }
    
    handleFirst() {
        this.currentPage = 1;
        this.updatePaginatedData();
    }

    handlePrevious() {
        if (this.currentPage > 1) {
            this.currentPage -= 1;
            this.updatePaginatedData();
        }
    }

    handleNext() {
        if (this.currentPage < this.totalPages) {
            this.currentPage += 1;
            this.updatePaginatedData();
        }
    }

    handleLast() {
        this.currentPage = this.totalPages;
        this.updatePaginatedData();
    }

    handleRecordsPerPageChange(event) {
        if (event.target.value === 'none') {
           this._recordsPerPage = 5;//this.recordsPerPage;
           this.currentPage = 1;
           this.showAll = false;
           this.processData();
        }else{            
            this._recordsPerPage = parseInt(event.target.value);
            this.currentPage = 1;
            this.showAll = false;
            this.processData();
        }        
    }

    navigateToRecord(recordId, actionName) {
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: {
                recordId: recordId,
                objectApiName: this.objectApiName,
                actionName: actionName
            }
        });
    }

    get buttonLabel() {
        return this.showAll ? 'Show Less' : 'View All';    
    }

    handleToggle() {
        this.showAll = !this.showAll;       
        // When toggled, we must re-calculate pagination and re-process data.
        this.calculatePagination();
        this.updatePaginatedData();   
     }

    get shouldShowButton() {
        // Show the button only if total records exceeds the pagination limit
        return this.totalRecords > this.recordsPerPage;
    }
    handleViewAll() {
        // Expand inline to show all related records on the same page
        this.showAll = true;
        this.currentPage = 1;
        this.calculatePagination();
        this.updatePaginatedData();
    }

    updateColumnSortIcons() {
        this.columns = this.columns.map(col => ({
            ...col,
            showSortIcon: col.fieldName === this.sortBy,
            sortIcon: this.getSortIcon(),
            sortDirection: this.sortDirection,
            sortAriaLabel: `Sort by ${col.label}`,
            ariaSortValue: this.getAriaSortValue(col.fieldName)
        }));
    }

    getSortIcon() {
        return this.sortDirection === 'asc' ? 'utility:arrowup' : 'utility:arrowdown';
    }

    getAriaSortValue(fieldName) {
        if (this.sortBy !== fieldName) return 'none';
        return this.sortDirection === 'asc' ? 'ascending' : 'descending';
    }

    isRecordSelected(recordId) {
        return this.selectedRecords.some(record => record.Id === recordId);
    }

    updateLastRefreshed() {
        this.lastRefreshed = new Date().toLocaleString();
    }

    showToast(title, message, variant) {        
        if (!import.meta.env.SSR) {
            this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
        }
    }

    handleError(title, error) {
        this.error = error.message || error.body?.message || 'An unknown error occurred';
        this.showToast('Error', this.error, 'error');
    }
  
    get displayTitle() {
        return this.title || `${this.objectLabel} List`;
    }

    get objectLabel() {
        return this.objectInfo?.label || this.objectApiName;
    }

    get tableAriaLabel() {
        return `${this.objectLabel} data table`;
    }

    get titleWithCount() {
        const count = this.totalRecords || 0;
        return `${this.displayTitle} (${count})`;
    }

    get hasData() {
        return this.paginatedData && this.paginatedData.length > 0;
    }

    get paginationInfo() {
        if (this.showAll) {
            return `1-${this.totalRecords} of ${this.totalRecords}`;
        }
        const startRecord = (this.currentPage - 1) * this.recordsPerPage + 1;
        const endRecord = Math.min(this.currentPage * this.recordsPerPage, this.totalRecords);
        return `${startRecord}-${endRecord} of ${this.totalRecords}`;
    }

    /*get shouldShowPaginationControls() {
        // 1. Check if the list is NOT expanded (i.e., we are in paginated mode)
        // 2. Check if the total records are greater than the smallest option (10)      
        return !this.showAll && this.totalRecords > 10;
    }*/
    get shouldShowRecordsPerPageSelect() {       
        return !this.showAll && this.totalRecords > 10;
    }

    get isFirstPage() {
        return this.currentPage <= 1;
    }

    get isLastPage() {
        return this.currentPage >= this.totalPages;
    }    
    
    get shouldShowToggle() {
        // Only show the button if total records exceed the recordsPerPage limit.
        return this.totalRecords > this.recordsPerPage;
    }
    @api
    async refresh() {
        await this.refreshData();
    }        
}