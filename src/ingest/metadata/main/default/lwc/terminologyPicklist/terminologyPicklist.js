import { LightningElement, api, track } from 'lwc';
import { createLogger } from 'nebula/logger';
import getCodeSetBundleOptions from '@salesforce/apex/TerminologyPicklistController.getCodeSetBundleOptions';
import searchCodeSetBundleOptions from '@salesforce/apex/TerminologyPicklistController.searchCodeSetBundleOptions';
import validateUserAccess from '@salesforce/apex/TerminologyPicklistController.validateUserAccess';
const COLUMNS = [{ fieldName: 'Name', label: 'Name',  type: 'text'}], EMPTY_STRING = 0, FIRST_PAGE = 1, MIN_SEARCH_LENGTH_FOR_LOADING = 2, MODAL_LIMIT = 50, MODAL_OFFSET = 0,   ONE = 1, TOTAL_PAGES = 1, TOTAL_RECORDS = 0, ZERO_INDEX = 0; 
export default class TerminologyPicklist extends LightningElement {
    @api required = false;
    @api label = 'Terminology Selection';
    @track valueSetId = '';
    @track options = [];
    @track filteredOptions = [];
    @track selectedValue = '';
    @track selectedLabel = '';
    @track searchTerm = '';
    @track isLoading = false;
    @track error = '';
    @track showPicklist = false;
    @track hasMoreResults = false;
    @track showModal = false;
    @track modalSearchTerm = '';
    @track modalResults = [];
    @track selectedModalValue = null;
    @track modalHasMore = false;
    @track modalOffset = MODAL_OFFSET;
    @track modalLimit = MODAL_LIMIT;
    @track modalLoading = false;
    @track currentPage = FIRST_PAGE;
    @track totalPages = TOTAL_PAGES;
    @track totalRecords = TOTAL_RECORDS;
    
    logger;
    async connectedCallback() {
        this.logger = await createLogger();
    }
    logNebulaLogs(errorMessage) {
        if (this.logger) {
            this.logger.error(errorMessage);
            this.logger.saveLog();
        }
    }
    get isSelectDisabled() {
        return this.selectedModalValue === null;
    }
    get shouldShowLoading() {
        return this.modalSearchTerm.length > MIN_SEARCH_LENGTH_FOR_LOADING;
    }
    get inputDisplayValue() {
        return this.selectedLabel || this.searchTerm;
    }
    get shouldShowDropdown() {
        return !this.selectedValue && this.showPicklist && (this.filteredOptions.length > EMPTY_STRING || this.hasMoreResults);
    }
    get modalColumns() {
        return this.constructor.COLUMNS || COLUMNS;
    }
    get selectedRows() {
        if (this.selectedModalValue) {
            return [this.selectedModalValue];
        }
        return [];
    }
    get canGoToPreviousPage() {
        return this.currentPage > FIRST_PAGE;
    }
    get canGoToNextPage() {
        return this.currentPage < this.totalPages;
    }
    get paginationInfo() {
        const endRecord = Math.min(this.currentPage * this.modalLimit, this.totalRecords),
        startRecord = (this.currentPage - ONE) * this.modalLimit + ONE;
        return `Showing ${startRecord}-${endRecord} of ${this.totalRecords} results`;
    }
    get isPreviousDisabled() {
        return !this.canGoToPreviousPage;
    }
    get isNextDisabled() {
        return !this.canGoToNextPage;
    }
    get hasNoResults() {
        return this.modalResults.length === EMPTY_STRING && this.modalSearchTerm.trim() !== '';
    }
    get noResultsMessage() {
        return `No Results for "${this.modalSearchTerm}"`;
    }
    handleValueSetIdChange(event) {
        this.valueSetId = event.target.value;
        this.clearSelection();
        this.loadOptions();
    }
    handleSearchInput(event) {
        if (this.selectedValue && event.target.value !== this.selectedLabel) {
            this.clearSelection();
        }
        this.searchTerm = event.target.value;
        this.filterOptions();
        
        if (this.searchTerm.trim().length > EMPTY_STRING || this.options.length > EMPTY_STRING) {
            this.showPicklist = true;
        }
    }
    handleInputFocus() {
        if (!this.selectedValue && this.options.length > EMPTY_STRING) {
            this.showPicklist = true;
            this.filterOptions();
        }
    }
    filterOptions() {
        if (!this.searchTerm || this.searchTerm.trim() === '') {
            this.filteredOptions = [...this.options];
            this.hasMoreResults = false;
        } else {
            const searchLower = this.searchTerm.toLowerCase();
            this.filteredOptions = this.options.filter(option => 
                option.label.toLowerCase().includes(searchLower)
            );
            this.hasMoreResults = this.searchTerm.trim().length > EMPTY_STRING;
        }
    }
    async loadOptions() {
        if (!this.shouldLoadOptions()) {
            this.resetOptions();
            return;
        }
        this.prepareForLoad();
        await this.tryLoadOptions();
        this.isLoading = false;
    }
    async tryLoadOptions() {
        try {
            const hasAccess = await validateUserAccess();
            if (!hasAccess) {
                this.handleAccessError();
                return;
            }
            await this.loadAndFinalizeOptions();
        } catch (error) {
            this.handleLoadError(error);
        }
    }
    async loadAndFinalizeOptions() {
        await this.loadCodeSetOptions();
        this.finalizeOptions();
    }
    shouldLoadOptions() {
        return this.valueSetId && this.valueSetId.trim() !== '';
    }
    prepareForLoad() {
        this.isLoading = true;
        this.error = '';
    }
    async loadCodeSetOptions() {
        this.options = await getCodeSetBundleOptions({
            valueSetId: this.valueSetId
        }) || [];
    }
    finalizeOptions() {
        this.filterOptions();
        this.showPicklist = this.options.length > EMPTY_STRING;
    }
    resetOptions() {
        this.options = [];
        this.filteredOptions = [];
        this.showPicklist = false;
    }
    handleAccessError() {
        this.logNebulaLogs('Insufficient access. Please contact your System Administrator.');
        this.error = 'Insufficient access. Please contact your System Administrator.';
        this.resetOptions();
    }
    handleLoadError(error) {
        this.logNebulaLogs(`Error loading options: ${error.message}`);
        this.error = (error.body && error.body.message) || 'Error loading options';
        this.resetOptions();
    }
    handleOptionSelect(event) {
        const selectedOption = this.options.find(option => option.value === event.currentTarget.dataset.value);
        if (selectedOption) {
            this.selectedValue = selectedOption.value;
            this.selectedLabel = selectedOption.label;
            this.searchTerm = ''; 
            this.filterOptions();
            this.showPicklist = false; 
            this.dispatchSelectionEvent();
        }
    }
    clearSelection() {
        this.selectedValue = '';
        this.selectedLabel = '';
        this.searchTerm = '';
        this.filterOptions();
        this.showPicklist = this.options.length > EMPTY_STRING;
        this.dispatchSelectionEvent();
    }
    dispatchSelectionEvent() {
        const selectionEvent = new CustomEvent('selectionchange', {
            detail: {
                label: this.selectedLabel,
                value: this.selectedValue
            }
        });
        this.dispatchEvent(selectionEvent);
    }
    showLookupModal() {
        this.showModal = true;
        this.modalSearchTerm = this.searchTerm; 
        this.modalResults = [];
        this.selectedModalValue = null;
        this.modalOffset = MODAL_OFFSET;
        this.currentPage = FIRST_PAGE;
        this.totalPages = TOTAL_PAGES;
        this.totalRecords = TOTAL_RECORDS;
        this.showPicklist = false; 
        this.loadModalResults();
    }
    closeModal() {
        this.showModal = false;
        this.modalSearchTerm = '';
        this.modalResults = [];
        this.selectedModalValue = null;
        this.modalLoading = false;
        this.currentPage = FIRST_PAGE;
        this.totalPages = TOTAL_PAGES;
        this.totalRecords = TOTAL_RECORDS;
        if (!this.selectedValue && this.options.length > EMPTY_STRING) {
            this.showPicklist = true;
        }
    }
    handleBackdropClick(event) {
        if (event.target.classList.contains('slds-backdrop')) {
            this.closeModal();
        }
    }
    handleModalSearchChange(event) {
        this.modalSearchTerm = event.target.value;
        if (this.shouldShowLoading) {
            this.modalLoading = true;
        }
        this.modalOffset = MODAL_OFFSET;
        this.currentPage = FIRST_PAGE;
        this.totalPages = TOTAL_PAGES;
        this.totalRecords = TOTAL_RECORDS;
        this.loadModalResults();
    }
    loadModalResults() {
        if (!this.valueSetId || this.valueSetId.trim() === '') {
            return;
        }        
        if (this.shouldShowLoading) {
            this.modalLoading = true;
        }
        this.error = '';
        validateUserAccess()
            .then(hasAccess => {
                if (hasAccess) {
                    return searchCodeSetBundleOptions({
                        limitCount: this.modalLimit,
                        offset: this.modalOffset,
                        searchTerm: this.buildSearchTerm(),
                        valueSetId: this.valueSetId
                    });
                }
                this.handleModalAccessError();
                throw new Error('Access denied');
            })
            .then(result => {
                this.processModalResults(result);
            })
            .catch(error => {
                if (error.message !== 'Access denied') {
                    this.handleModalLoadError(error);
                }
            })
            .finally(() => {
                this.modalLoading = false;
            });
    }
    buildSearchTerm() {
        if (this.modalSearchTerm && this.modalSearchTerm.trim() !== '') {
            return `%${this.modalSearchTerm.trim()}%`;
        }
        return '%';
    }
    processModalResults(result) {
        let newResults = result.options || [];
        newResults = newResults.map(option => ({
            Id: option.value,
            Name: option.label
        }));
        this.modalResults = newResults;
        this.modalHasMore = result.hasMore;
        if (result.totalCount !== null) {
            this.totalRecords = result.totalCount;
        } else if (result.hasMore) {
            this.totalRecords = this.modalResults.length + this.modalLimit;
        } else {
            this.totalRecords = this.modalResults.length;
        }
        this.totalPages = Math.ceil(this.totalRecords / this.modalLimit);
    }
    handleModalAccessError() {
        this.logNebulaLogs('Insufficient access for modal search. Please contact your System Administrator.');
        this.error = 'Insufficient access. Please contact your System Administrator.';
        this.modalResults = [];
    }
    handleModalLoadError(error) {
        this.logNebulaLogs(`Error loading modal results: ${error.message}`);
        this.error = (error.body && error.body.message) || 'Error loading modal results';
        this.modalResults = []; 
    }
    goToPreviousPage() {
        if (this.canGoToPreviousPage) {
            this.currentPage -= ONE;
            this.modalOffset = (this.currentPage - ONE) * this.modalLimit;
            this.loadModalResults();
        }
    }
    goToNextPage() {
        if (this.canGoToNextPage) {
            this.currentPage += ONE;
            this.modalOffset = (this.currentPage - ONE) * this.modalLimit;
            this.loadModalResults();
        }
    }
    handleRowSelection(event) {
        const { selectedRows } = event.detail;
        if (selectedRows.length > ZERO_INDEX) {
            this.selectedModalValue = selectedRows[ZERO_INDEX].Id;
        } else {
            this.selectedModalValue = null;
        }
    }
    confirmModalSelection() {
        if (this.selectedModalValue) {
            const selectedOption = this.modalResults.find(option => option.Id === this.selectedModalValue);
            if (selectedOption) {
                this.selectedValue = selectedOption.Id;
                this.selectedLabel = selectedOption.Name;
                this.searchTerm = ''; 
                this.filterOptions();
                this.dispatchSelectionEvent();
            }
        }
        this.closeModal();
    }
    @api
    reset() {
        Object.assign(this, {error: '', filteredOptions: [], options: [], searchTerm: '', selectedLabel: '', selectedValue: '', showPicklist: false, valueSetId: ''});
    } 
}