/*
 * reusableListView.js
 * DESCRIPTION:
 * Configurable data table component for displaying records with comprehensive
 * list view functionality including search, sorting, row selection, and actions.
 * 
 * SLDS v2 FEATURES IMPLEMENTED:
 * - slds-page-header with title and action buttons
 * - Search input with real-time filtering
 * - lightning-datatable with sortable columns
 * - Row selection (single and multi-select)
 * - Action menus for row-level operations
 * - Pagination controls
 * 
 * DEPENDENCIES:
 * - Lightning/navigation: Record navigation
 * - Lightning/platformShowToastEvent: User notifications
 */
import { LightningElement, api, track, wire } from 'lwc';
import { publish, subscribe, MessageContext, APPLICATION_SCOPE, unsubscribe } from 'lightning/messageService';
import REUSABLE_LIST_VIEW_DATA_LOADED from '@salesforce/messageChannel/ReusableListViewDataLoaded__c';
import REUSABLE_LIST_VIEW_SELECTED_RECORDS from '@salesforce/messageChannel/ReusableListViewSelectedRecords__c';
import REUSABLE_LIST_VIEW_ERROR_OCCURRED from '@salesforce/messageChannel/ReusableListViewErrorOccurred__c';
import REUSABLE_LIST_VIEW_RECORD_NAVIGATION from '@salesforce/messageChannel/ReusableListViewRecordNavigation__c';
import REUSABLE_LIST_VIEW_REFRESH_REQUEST from '@salesforce/messageChannel/ReusableListViewRefreshRequest__c';
import REUSABLE_LIST_VIEW_BULK_DELETE from '@salesforce/messageChannel/ReusableListViewBulkDelete__c';
import REUSABLE_LIST_VIEW_BULK_UPDATE from '@salesforce/messageChannel/ReusableListViewBulkUpdate__c';
import LIST_VIEW_SELECTOR from '@salesforce/messageChannel/ListViewSelector__c';
import { NavigationMixin } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { getObjectInfo } from 'lightning/uiObjectInfoApi';
import getRecords from '@salesforce/apex/ReusableListViewController.getRecords';
import { getRecord } from 'lightning/uiRecordApi';
import deleteRecords from '@salesforce/apex/ReusableListViewController.deleteRecords';
import getObjectFieldMetadata from '@salesforce/apex/ReusableListViewController.getObjectFieldMetadata';
import getFieldLabelApex from '@salesforce/apex/ReusableListViewController.getFieldLabel';
import { createLogger } from 'nebula/logger';
import { buildColumns as buildColumnsHelper, resolveRelationshipLabel as resolveRelationshipLabelHelper, resolveRelatedObjectApi as resolveRelatedObjectApiHelper, getFieldMetadata as getFieldMetadataHelper, getColumnType as getColumnTypeHelper, getFieldLabelSync as getFieldLabelHelper, getFieldTypeByName, filterData as filterDataHelper, sortData as sortDataHelper, buildDisplayRecord as buildDisplayRecordHelper, computeLastRefreshedText, getHeaderSortedByText, getHeaderFilteredByText, computeRowCount, computeTableHeightPx, ensureFilterFieldLabel as ensureFilterFieldLabelHelper, fetchRecordsForListView as fetchRecordsForListViewHelper } from './reusableListViewHelper';
export default class ReusableListView extends NavigationMixin(LightningElement) {
    static MESSAGE_VERSION = '1.0.0';
    // PUBLIC API PROPERTIES - List View Parameters
    @api sourceObjectApiName ; _sourceObjectApiName ; // backing field
    @api recordsPerPage = 10; _recordsPerPage = 10;
    @api title = 'Records'; _title = 'Records';
    @api iconName = 'standard:identifier'; _iconName = 'standard:identifier';
    @api whereClause = ''; _whereClause = '';
    @api orderByClause = 'Name ASC'; _orderByClause = 'Name ASC';
    @api rowActions = []; _rowActions = [];
    @api hideButtons = false; _hideButtons = false;
    @api hideTitle = false; _hideTitle = false;
    @api isChildComponent = false; _isChildComponent = false;
    @api recordTypeId = ''; _recordTypeId = null;
    _enableSearch = true;  
    @api  set enableSearch(value) { this._enableSearch = Boolean(value); }
    get enableSearch() { return this._enableSearch; }
    _enableRowSelection = true; 
    @api set enableRowSelection(value) { this._enableRowSelection = Boolean(value);}
    get enableRowSelection() {  return this._enableRowSelection; }
    _fieldsToDisplay = [];
    @api
    set fieldsToDisplay(value) {
        const fields = Array.isArray(value) ? value : String(value || '').split(',');
        const trimmed = fields.map(f => String(f).trim()).filter(Boolean);
        this._fieldsToDisplay = trimmed.length ? trimmed : ['Name'];
    }
    get fieldsToDisplay() {
        return (this._fieldsToDisplay && this._fieldsToDisplay.length > 0) ? this._fieldsToDisplay.join(',') : ['Name'];
    } 
    _pageSize; _actionItems = []; _waitForLms = true; _initStarted = false; editingRecordId; awaitingEditSave = false; sawInitialFetch = false;
    // REACTIVE PROPERTIES
    @track data = [];
    @track filteredData = [];
    @track processedColumns = [];
    @track selectedRows = [];
    @track searchKey = '';
    @track sortBy;
    @track sortDirection = 'asc';
    @track totalRecords = 0;
    @track isLoading = true;
    @track error;   
    @track lastRefreshed = '';
    @track visibleCount = 0;
    @track objectInfo;
    @track _tick = 0;
    _fieldMetadataCache = {};            
    _lmsSubscriptions = [];
    _isSubscribed = false;
    _configApplied = false;
    _initTimerId;
    @api lmsInitTimeoutMs = 1500; _lmsInitTimeoutMs = 1500;
    @api set waitForLms(value) { this._waitForLms = Boolean(value); }
    get waitForLms() { return this._waitForLms; }
    // LIFECYCLE HOOKS
    connectedCallback() {
        this._sourceObjectApiName = this.sourceObjectApiName;
        this._title = this.title;
        this._iconName = this.iconName;
        this._whereClause = this.whereClause;
        this._orderByClause = this.orderByClause;
        this._rowActions = this.rowActions;
        if (typeof this.enableRowSelection !== 'undefined') {
            this._enableRowSelection = Boolean(this.enableRowSelection);
        }
        this._hideButtons = this.hideButtons;
        this._hideTitle = this.hideTitle;
        this._isChildComponent = this.isChildComponent;
        this._recordTypeId = this.recordTypeId;
        if (typeof this.enableSearch !== 'undefined') {
            this._enableSearch = Boolean(this.enableSearch);
        }
        this._pageSize = Number(this.recordsPerPage) || 10;
        // Do not force default fields while waiting for LMS config to avoid flicker
        if ((!this._fieldsToDisplay || this._fieldsToDisplay.length === 0) && !this._waitForLms) {
            this._fieldsToDisplay = ['Name'];
        }
        // Parse rowActions string into array               
        if (typeof this._rowActions === 'string' && this._rowActions.trim()) {
            this._actionItems = this._rowActions.split(',').map(action => ({ 
                label: action.trim(), 
                value: action.trim().toLowerCase() 
            }));            
        }                
        this.updateLastRefreshed();// Initialize last refreshed state        
        if (this._isChildComponent) { this.isLoading = false; }// suppress initial spinner for child mode
        // Subscribe to LMS before initialization to avoid missing initial selection message
        this.subscribeLms();
        // Wait briefly for LMS config; if none arrives, initialize standalone
        const ms = Number(this.lmsInitTimeoutMs) || 1500;
        this._lmsInitTimeoutMs = ms;
        // Avoid timers to comply with LWC lint rules; do a microtask fallback init
        if (!this._waitForLms) {
            this.initializeComponent();
        } else {
            Promise.resolve().then(() => {
                if (!this._configApplied) { this.initializeComponent(); }
            });
        }
    }    
    async logNebulaWarningLogs(message) {
        if (this.logger) {
            this.logger.warn(message);
            this.logger.saveLog();
        }
    }
    async logNebulaErrorLogs(errorMessage) {
        this.logger = await createLogger();
        this.logger.error(errorMessage);
        this.logger.saveLog();
    }
    // INITIALIZATION
    @api async initializeComponent() {
        try {
            this._initStarted = true;
            if (!this._isChildComponent) { this.isLoading = true; }
            this.error = null;            
            await this.buildColumns();            
            await this.loadData();            
        } catch (error) {this.handleError('Failed to initialize component', error);
        } finally { if (!this._isChildComponent) {this.isLoading = false;} }
    }

    // WIRE SERVICES - Object Metadata
    @wire(getObjectInfo, { objectApiName: '$_sourceObjectApiName' })
    wiredObjectInfo({ error, data }) {
        if (data) {
            this.objectInfo = data;
            if (this._initStarted) { this.buildColumns();}
        } else if (error) { this.objectInfo = null;}
    }
    
    // COLUMN BUILDING
    async buildColumns() {    
        const columns = await buildColumnsHelper({
            fieldsToDisplay: this._fieldsToDisplay,
            objectInfoFields: this.objectInfo?.fields,
            sourceObjectApiName: this._sourceObjectApiName,
            actionItems: this._actionItems || [],
            cache: this._fieldMetadataCache,
            apexGetObjectFieldMetadata: getObjectFieldMetadata,
            apexGetFieldLabel: getFieldLabelApex,
            getFieldTypeFn: (f) => getFieldTypeByName(f)
        });
        this.processedColumns = [...columns];
    }

    async resolveRelationshipLabel(fieldPath, fallback) {
        return resolveRelationshipLabelHelper(fieldPath, fallback, this._fieldMetadataCache, getObjectFieldMetadata);
    }

    resolveRelatedObjectApi(relationshipName) { return resolveRelatedObjectApiHelper(relationshipName); }

    async getFieldMetadata(objectName) {
        return getFieldMetadataHelper(objectName, this._fieldMetadataCache, getObjectFieldMetadata);
    }
    
    // Ensure label for a field path is fetched from Apex and cached (used by header filter text)
    ensureFilterFieldLabel(fieldPath) {
        try {
            ensureFilterFieldLabelHelper(
                fieldPath,
                this._sourceObjectApiName,
                this._fieldMetadataCache,
                getFieldLabelApex,
                () => this.ping()
            );
        } catch (e) {
            this.handleError('Failed to ensure filter field label', e);
        }
    }
    
    getColumnType(fieldInfo) { return getColumnTypeHelper(fieldInfo); }    
    // DATA LOADING
    async loadData() {        
        try {            
            this.data = await this.fetchRecords();            
            this.processData();            
            this.selectedRows = [];
            this.dispatchSelectionChange();
            this._lastLoadedAt = Date.now();
            this.updateLastRefreshed();            
            this.publishChannel(REUSABLE_LIST_VIEW_DATA_LOADED, { count: this.totalRecords });
        } catch (error) { this.handleError('Failed to load data', error); }
    }
    
    async fetchRecords() {
        try {
            const { records, resolvedObjectApiName } = await fetchRecordsForListViewHelper({
                sourceObjectApiName: this._sourceObjectApiName,
                fieldsToDisplay: this._fieldsToDisplay,
                whereClause: this._whereClause,
                recordTypeId: this._recordTypeId,
                searchKey: this.searchKey,
                orderByClause: this._orderByClause,
                getRecordsApex: getRecords
            });
            if (resolvedObjectApiName && resolvedObjectApiName !== this._sourceObjectApiName) {
                this.logNebulaWarningLogs('[reusableListView] Fallback objectApiName used:', resolvedObjectApiName);
                this._sourceObjectApiName = resolvedObjectApiName;
            }
            return Array.isArray(records) ? records : [];
        } catch (error) {
            this.handleError('Failed to fetch records', error);
            return [];
        }
    }    
    getFieldLabel(fieldName) {
        // Synchronous version for computed properties - uses cached labels from columns
        // For async version with Apex, labels are already resolved in buildColumns
        const column = this.processedColumns?.find(col => 
            col.originalFieldPath === fieldName || 
            col.fieldName === fieldName ||
            col.flatFieldName === fieldName
        );
        if (column && column.label) {
            return column.label;
        }
        // Fallback to helper (synchronous, uses cache)
        return getFieldLabelHelper(fieldName, this.objectInfo?.fields, this._fieldMetadataCache, this._sourceObjectApiName);
    }        
    // DATA PROCESSING
    processData() {        
        let processedData = [...this.data];                
        if (this.searchKey) {// Apply client-side search if needed
            processedData = filterDataHelper(processedData, this.searchKey, this.processedColumns);
        }        
        if (this.sortBy) {// Apply sorting
            processedData = sortDataHelper(processedData, this.sortBy, this.sortDirection, this.processedColumns);
        }
        this.filteredData = processedData;
        this.totalRecords = processedData.length;        
        this.visibleCount = Math.min(this._pageSize, this.totalRecords);// Initialize visible rows for infinite scroll display
    }    
    // Data provided to lightning-datatable (flattened for relationship fields)
    get displayData() {
        const endIndex = Math.min(this.visibleCount, this.filteredData.length);
        return this.filteredData.slice(0, endIndex).map(r => buildDisplayRecordHelper(r, this.processedColumns));
    }

    loadMoreVisible() {
        if (this.visibleCount < this.totalRecords) {
            this.visibleCount = Math.min(this.visibleCount + this._pageSize, this.totalRecords);
        }
    }            
    // EVENT HANDLERS
    handleSearch(event) {
        this.searchKey = event.target.value;
        this.processData();
    }
    
    preventClearButtonFocus(event) {   event.preventDefault();  }
    
    async clearSearch() {
        try {
            this.searchKey = '';
            if (!this._isChildComponent) {  this.isLoading = true; }
            await this.loadData();
        } finally {
            if (!this._isChildComponent) { this.isLoading = false;}
            // After clearing, restore focus to the search input
            Promise.resolve().then(() => {
                const input = this.template.querySelector('input[data-id="search-input"]');
                if (input) { input.focus(); }
            });
        }
    }
    
    async handleRefresh(showToast = true) {
        this.searchKey = '';
        if (!this._isChildComponent) { this.isLoading = true; }
        await this.loadData();
        if (showToast) {
            this.showToast('Success', 'Data refreshed successfully', 'success');
        }
        if (!this._isChildComponent) { this.isLoading = false; }
    }
    
    handleDatatableSort(event) {
        const fieldName = event.detail.fieldName;
        const sortDirection = event.detail.sortDirection;
        this.sortBy = fieldName;
        this.sortDirection = sortDirection;
        this.processData();
    }
    
    handleDatatableRowSelection(event) {
        const rows = event.detail.selectedRows || [];
        this.selectedRows = rows.map(r => r.Id);
        this.dispatchSelectionChange();
        this.publishChannel(REUSABLE_LIST_VIEW_SELECTED_RECORDS, { recordIds: this.selectedRows });
    }
        
    async handleDatatableRowAction(event) {
        const actionName = event.detail.action?.name;
        const row = event.detail.row;
        const recordId = row?.Id;       
        if (actionName === 'edit') { this.navigateToRecord(recordId, 'edit');
        } else if (actionName === 'delete') { await this.deleteRecord(recordId); }
    }
    
     // NAVIGATION
     navigateToRecord(recordId, actionName) {
        this.editingRecordId = recordId;
        this.awaitingEditSave = true;
        this.sawInitialFetch = false;

        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: {
                recordId: recordId,
                objectApiName: this._sourceObjectApiName,
                actionName: actionName
            }
        });
        this.publishChannel(REUSABLE_LIST_VIEW_RECORD_NAVIGATION, { recordId });
    }
    
    @wire(getRecord, {
        recordId: '$editingRecordId',
        layoutTypes: ['Compact'],
        modes: ['View']
    })    
    wiredEditedRecord({ data }) {
        if (!this.awaitingEditSave || !data) return;
        // First emission is the initial fetch; second emission indicates save completed
        if (!this.sawInitialFetch) {
            this.sawInitialFetch = true;
            return;
        }
        this.awaitingEditSave = false;
        this.handleEditSaved();
    }

    handleEditSaved() {        
        this.awaitingEditSave = true;
        this.sawInitialFetch= false;
        this.editingRecordId = null;
        this.handleRefresh();
    }

    handleNew() {
        this[NavigationMixin.Navigate]({
            type: 'standard__objectPage',
            attributes: {objectApiName: this._sourceObjectApiName, actionName: 'new' }
        });
    }           
    
    // UTILITY METHODS
    dispatchSelectionChange() {
        if (!import.meta.env.SSR) {
        this.dispatchEvent(new CustomEvent('selectionchange', {
            detail: {selectedRows: this.selectedRows, selectedRecords: this.filteredData.filter(r => this.selectedRows.includes(r.Id))
            }
        }));
     }
    }
    
    updateLastRefreshed() {        
        if (!this._lastLoadedAt) { this._lastLoadedAt = Date.now(); }
        this.lastRefreshed = computeLastRefreshedText(this._lastLoadedAt);
    }
    
    showToast(title, message, variant) {
        if (!import.meta.env.SSR) { this.dispatchEvent(new ShowToastEvent({ title, message, variant })); }
    }
        
    handleError(title, error) {
        this.error = error.message || error.body?.message || 'An unknown error occurred';
        this.showToast('Error', this.error, 'error');
        if (!this._isChildComponent) { this.isLoading = false; }
        try {   this.publishChannel(REUSABLE_LIST_VIEW_ERROR_OCCURRED, { error: this.error }); 
        } catch (e) {this.logNebulaErrorLogs('[reusableListView] Failed to publish error message via LMS: ' + e.message); }
    }
    
    async deleteRecord(recordId) {
        try {
            this.isLoading = true;
            const result = await deleteRecords({ recordIds: [recordId] });
            if (result === true) {
                this.showToast('Success', 'Record deleted successfully', 'success');
                await this.loadData();
            } else {  this.showToast('Error', 'Failed to delete record', 'error');  }
        } catch (error) {  this.handleError('Failed to delete record', error);
        } finally {   this.isLoading = false;}
    }
    
    // COMPUTED PROPERTIES
    get displayTitle() {
        return this._title || `${this._sourceObjectApiName} List`;
    }
    
    get objectLabel() {
        return this.objectInfo?.label || this._sourceObjectApiName;
    }
    
    get hasData() {
        return this.displayData && this.displayData.length > 0;
    }
    
    get tableAriaLabel() {
        return `${this.objectLabel} data table`;
    }
        
    get lastRefreshedText() {
        this._tick;
        return computeLastRefreshedText(this._lastLoadedAt || Date.now());
    }
    get lastLoadedDate() {
        const ts = this._lastLoadedAt || Date.now();
        return new Date(ts);
    }
    
    get headerSortedByText() {
        return getHeaderSortedByText(this.sortBy, this._orderByClause, this.processedColumns, (f) => this.getFieldLabel(f));
    }

    get headerFilteredByText() {
        return getHeaderFilteredByText(this._whereClause, (f) => {
            // Attempt background fetch to populate label cache for relationship fields
            this.ensureFilterFieldLabel(f);
            return this.getFieldLabel(f);
        });
    }    
    
    @api
    async refresh() {
        await this.handleRefresh();
    }

    @api
    ping() {    
        this._tick = (this._tick + 1) % 1000000;
    }

    @api
    getSelectedRows() {
        return this.selectedRows;
    }

    // Selection state for header UI
    get hasSelection() {
        return Array.isArray(this.selectedRows) && this.selectedRows.length > 0;
    }

    get selectedCountText() {
        const n = Array.isArray(this.selectedRows) ? this.selectedRows.length : 0;
        return `${n} selected`;
    }        
    // DATATABLE INFINITE LOADING
    handleLoadMore(event) {
        const dt = event?.target;
        if (!dt) return;
        if (this.visibleCount >= this.totalRecords) {
            dt.isLoading = false;
            dt.enableInfiniteLoading = false;
            return;
        }
        dt.isLoading = true;
        // Simulate async load to update slice
        Promise.resolve().then(() => {
            this.loadMoreVisible();
            dt.isLoading = false;
            if (this.visibleCount >= this.totalRecords) {  dt.enableInfiniteLoading = false; }
        });
    }

    // UI CONTROL
    get hideCheckbox() {
        return !this._enableRowSelection;
    }
    get enableInfiniteLoading() {
        return this.visibleCount < this.totalRecords;
    }
    get computedEnableSearch() {
        return this._enableSearch;
    }
    // Dynamic sizing based on number of rows
    get _computedRowCount() {
        const total = this.filteredData ? this.filteredData.length : 0;
        return computeRowCount(this.visibleCount, total);
    }
    get _computedTableHeightPx() {
        return computeTableHeightPx(this._computedRowCount);
    }
    // Prevent UI flicker: only render datatable once columns are available
    get columnsReady() {
        const cols = this.processedColumns || [];
        return cols.some(col => col && col.type !== 'action');
    }
   
    renderedCallback() {     
            const container = this.template.querySelector('div.list-view-content');
            const dt = this.template.querySelector('lightning-datatable');
            if (container) {
                if (dt) { container.style.height = `${this._computedTableHeightPx}px`; } 
                else { container.style.height = '60vh'; }
                container.style.maxHeight = '60vh';
            }
            if (dt) {
                dt.style.height = `${this._computedTableHeightPx}px`;
                dt.style.maxHeight = '60vh';
            }        
            this.subscribeLms();
    }    
    // LMS
    @wire(MessageContext) messageContext;

    subscribeLms() {        
        if (!this.messageContext) { return; }
        if(this._isChildComponent){ this._lmsSubscriptions = []; return; }
        if (this._isSubscribed || (this._lmsSubscriptions && this._lmsSubscriptions.length > 0)) return;
        this._lmsSubscriptions.push(
            subscribe(this.messageContext, REUSABLE_LIST_VIEW_REFRESH_REQUEST, (msg) => this.handleRefreshRequest(msg), { scope: APPLICATION_SCOPE })
        );
        this._lmsSubscriptions.push(
            subscribe(this.messageContext, REUSABLE_LIST_VIEW_BULK_DELETE, (msg) => this.handleBulkDeleteRequest(msg), { scope: APPLICATION_SCOPE })
        );
        this._lmsSubscriptions.push(
            subscribe(this.messageContext, REUSABLE_LIST_VIEW_BULK_UPDATE, (msg) => this.handleBulkUpdateNotification(msg), { scope: APPLICATION_SCOPE })
        );
        this._lmsSubscriptions.push(
            subscribe(this.messageContext, LIST_VIEW_SELECTOR, (msg) => this.handleListViewSelectorMessage(msg), { scope: APPLICATION_SCOPE })
        );
        this._isSubscribed = true;
    }

    disconnectedCallback() {
        if (Array.isArray(this._lmsSubscriptions)) {
            this._lmsSubscriptions.forEach((s) => {
                try { if (s) unsubscribe(s); } catch (e) { this.handleError('Failed to unsubscribe from message channel', e); }
            });
            this._lmsSubscriptions = [];
        }
        if (this._initTimerId) {
            try { clearTimeout(this._initTimerId); } catch (e) {this.handleError('Failed to clear timeout', e);}
            this._initTimerId = null;
        }
        this._isSubscribed = false;       
    }
    // this is used to refresh the list view when a refresh request is received from the parent component
    handleRefreshRequest(message) {            
        if (!message)  return;
        const showToast = !message.silent;
        this.handleRefresh(showToast);
    }

    handleBulkDeleteRequest(message) {
        if (message && message.objectName && message.objectName !== this._sourceObjectApiName) return;
        const ids = message && message.recordIds ? message.recordIds : [];
        if (Array.isArray(ids) && ids.length > 0) { this.bulkDeleteRecords(ids); }
    }

    handleBulkUpdateNotification(message) {
        if (message && message.objectName && message.objectName !== this.sourceObjectApiName) return;
        this.handleRefresh();
    }

    publishChannel(channel, payload) {
        try {
            publish(this.messageContext, channel, {
                objectName: this._sourceObjectApiName,
                recordTypeId: this.recordTypeId || null,
                ...payload,
                source: 'reusableListView',
                timestamp: new Date().toISOString(),
                version: ReusableListView.MESSAGE_VERSION
            });
        } catch (e) {this.handleError('Failed to publish channel', e);}
    }

    // Handle configuration coming from ListViewSelector LMS channel
    handleListViewSelectorMessage(message) {
        try {
            if (!message || !message.messageToSend) return;
            const cfg = message.messageToSend || {};
            if (this._initTimerId) {
                clearTimeout(this._initTimerId);
                this._initTimerId = null;
            }
            this._configApplied = true;
            // Basic config                    
            if (typeof cfg.title !== 'undefined') this._title = cfg.title;
            if (typeof cfg.iconName !== 'undefined') this._iconName = cfg.iconName;
            if (typeof cfg.enableSearch !== 'undefined') this._enableSearch = cfg.enableSearch;
            if (typeof cfg.enableRowSelection !== 'undefined') this._enableRowSelection = cfg.enableRowSelection;
            if (typeof cfg.hideButtons !== 'undefined') this._hideButtons = cfg.hideButtons;
            if (typeof cfg.hideTitle !== 'undefined') this._hideTitle = cfg.hideTitle;
            if (typeof cfg.isChildComponent !== 'undefined') this._isChildComponent = cfg.isChildComponent;
            // Sorting/order
            if (typeof cfg.orderCriteria === 'string' && cfg.orderCriteria.trim()) {  this._orderByClause = cfg.orderCriteria.trim();}
            // Pagination
            if (typeof cfg.recordsPerPage !== 'undefined' && cfg.recordsPerPage !== null) {
                this._recordsPerPage = cfg.recordsPerPage;
                this._pageSize = Number(cfg.recordsPerPage) || 10;
            }
            // Row actions parsing
            if (typeof cfg.rowActions !== 'undefined' && cfg.rowActions !== null) {
                const actionsStr = Array.isArray(cfg.rowActions) ? cfg.rowActions.join(',') : String(cfg.rowActions);
                this._rowActions = actionsStr;
                if (actionsStr && actionsStr.trim()) {
                    this._actionItems = actionsStr.split(',').map(action => ({
                        label: action.trim(),
                        value: action.trim().toLowerCase()
                    }));
                } else {  this._actionItems = []; }               
            }
            // Object and fields
            if (typeof cfg.objectName === 'string' && cfg.objectName.trim()) {
                this._sourceObjectApiName = cfg.objectName.trim();
            }
            if (typeof cfg.fieldsToDisplay !== 'undefined' && cfg.fieldsToDisplay !== null) {
                const fields = Array.isArray(cfg.fieldsToDisplay) ? cfg.fieldsToDisplay : String(cfg.fieldsToDisplay).split(',');
                this._fieldsToDisplay = fields.map(f => String(f).trim()).filter(Boolean);
            }
            // Filters
            {
                const hasFilter = Object.prototype.hasOwnProperty.call(cfg, 'filterCriteria');
                // If filterCriteria is provided (even as empty string), use it; otherwise clear any previous filter
                this._whereClause = hasFilter && typeof cfg.filterCriteria === 'string' ? cfg.filterCriteria : '';
            }
            // Record type mapping (support recordType or recordTypeId)
            if (cfg.recordType || cfg.recordTypeId) { this._recordTypeId = cfg.recordType || cfg.recordTypeId || null; }
            // Force a clean re-initialization to avoid stale data/UI state
            this.data = [];
            this.filteredData = [];
            this.selectedRows = [];
            this.visibleCount = 0;
            if (!this._isChildComponent) { this.isLoading = true; }
            Promise.resolve()
                .then(() => this.initializeComponent())
                .then(() => this.ping())
                .catch(e => this.handleError('Failed to apply ListViewSelector configuration', e));
        } catch (e) { this.handleError('Failed to process ListViewSelector message', e); }
    }

    // Bulk operations
    async bulkDeleteRecords(recordIds) {
        try {
            if (!Array.isArray(recordIds) || recordIds.length === 0) return;
            this.isLoading = true;
            const success = await deleteRecords({ recordIds });
            if (success === true) {
                this.showToast('Success', `Deleted ${recordIds.length} record(s)`, 'success');
                await this.loadData();
            } else { this.showToast('Error', 'Failed to delete records', 'error');}
        } catch (error) { this.handleError('Failed to bulk delete records', error);
        } finally { this.isLoading = false; }
    }
    // Reactive setters    
    @api
    set filterCriteria(value) {
        this._whereClause = value || '';
        this.handleRefresh();
    }
    get filterCriteria() { return this.whereClause; }

    @api
    set objectName(value) {
        if (value && value !== this._sourceObjectApiName) {
            this._sourceObjectApiName = value;
            if (this._initStarted) { this.buildColumns(); }
            this.handleRefresh();
        }
    }
    get objectName() { return this._sourceObjectApiName; }    
}