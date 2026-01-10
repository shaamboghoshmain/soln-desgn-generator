import { LightningElement, api, track } from 'lwc';
import { createLogger } from 'nebula/logger';
import getCodeSetBundleOptions from '@salesforce/apex/TerminologyPicklistController.getCodeSetBundleOptions';
import searchCodeSetBundleOptions from '@salesforce/apex/TerminologyPicklistController.searchCodeSetBundleOptions';
import validateUserAccess from '@salesforce/apex/TerminologyPicklistController.validateUserAccess';

const CONSTANTS = {
    EMPTY_STRING: 0,
    FIRST_PAGE: 1,
    MIN_SEARCH_LENGTH: 2,
    MODAL_LIMIT: 50,
    MODAL_OFFSET: 0,
    ONE: 1,
    TOTAL_PAGES: 1,
    TOTAL_RECORDS: 0,
    ZERO_INDEX: 0,
    COLUMNS: [{ fieldName: 'Name', label: 'Name', type: 'text' }]
};

export default class TerminologySelector extends LightningElement {
    // Public API properties
    @api label = 'Select Terminology';
    @api placeholder = 'Search or select...';
    @api required = false;
    @api variant = 'standard'; // standard, label-hidden, label-inline
    @api disabled = false;
    @api helpText = '';
    // Private value set ID with getter/setter
    _valueSetId = '';
    renderedOnce = false;
    // Tracked properties
    @track options = [];
    @track filteredOptions = [];
    @track selectedValue = '';
    @track selectedLabel = '';
    @track searchTerm = '';
    @track isLoading = false;
    @track error = '';
    @track showDropdown = false;
    @track hasMoreResults = false;
    @track validationError = '';
    @track showValidationError = false;
    
    // Flag to prevent dropdown from reopening during clear action
    isClearing = false;
    
    // Keyboard navigation
    @track highlightedIndex = -1;
    // Generate a unique component ID using timestamp and random string for unique DOM element identification
    // This ensures multiple instances of the component can coexist without ID conflicts
    componentId = `terminology-selector-${Date.now()}-${Math.random().toString(36).substr(2, 9)}`;

    // Modal properties
    @track showModal = false;
    @track modalSearchTerm = '';
    @track modalResults = [];
    @track selectedModalValue = null;
    @track modalLoading = false;
    @track currentPage = CONSTANTS.FIRST_PAGE;
    @track totalPages = CONSTANTS.TOTAL_PAGES;
    @track totalRecords = CONSTANTS.TOTAL_RECORDS;
    @track modalOffset = CONSTANTS.MODAL_OFFSET;

    // Logger
    logger;


    @api
    get valueSetId() {
        return this._valueSetId;
    }

    set valueSetId(value) {
        this._valueSetId = value;
        if (value && value.trim() !== '') {
            this.loadOptions();
        } else {
            this.resetOptions();
        }
    }

    @api
    get value() {
        return this.selectedValue;
    }

    set value(val) {
        if (val !== this.selectedValue) {
            this.setValue(val);
        }
    }

    @api
    get term() {
        return !this.selectedValue ? this.searchTerm : null;
    }

    // Computed properties
    get inputDisplayValue() {
        return this.selectedLabel || this.searchTerm ;
    }

    get shouldShowDropdown() {
        return !this.selectedValue && this.showDropdown &&
               (this.filteredOptions.length > CONSTANTS.EMPTY_STRING || this.hasMoreResults);
    }
    
    get activeDescendantId() {
        if (!this.shouldShowDropdown || this.highlightedIndex === -1) {
            return '';
        }
        
        // Regular option highlighted
        if (this.highlightedIndex >= 0 && this.highlightedIndex < this.filteredOptions.length) {
            return this.filteredOptions[this.highlightedIndex].optionId;
        }
        
        return '';
    }

   /* get labelForInput() {
        // When required, we show custom label above, so hide the lightning-input label
        //return this.required ? '' : this.label;
     return this.label;
    }*/

   /* get requiredtrue() {
        return this.required;
    }*/

    get variantForInput() {
        // When required, hide the lightning-input label since we show custom one
          //return this.required ? 'label-hidden' : this.variant;
         return this.variant;
    }

    get helpTextForInput() {
        // When required, show help in custom label, not in lightning-input
        return this.required ? '' : this.helpText;
    }

    get modalColumns() {
        return CONSTANTS.COLUMNS;
    }

    get selectedRows() {
        if (this.selectedModalValue && this.selectedModalValue.Id) {
            return [this.selectedModalValue.Id];
        }
        return [];
    }

    get canGoToPreviousPage() {
        return this.currentPage > CONSTANTS.FIRST_PAGE;
    }

    get canGoToNextPage() {
        return this.currentPage < this.totalPages;
    }

    get paginationInfo() {
        const endRecord = Math.min(this.currentPage * CONSTANTS.MODAL_LIMIT, this.totalRecords);
        const startRecord = (this.currentPage - CONSTANTS.ONE) * CONSTANTS.MODAL_LIMIT + CONSTANTS.ONE;
        return `Showing ${startRecord}-${endRecord} of ${this.totalRecords} results`;
    }

    get isPreviousDisabled() {
        return !this.canGoToPreviousPage;
    }

    get isNextDisabled() {
        return !this.canGoToNextPage;
    }

    get hasNoResults() {
        return this.modalResults.length === CONSTANTS.EMPTY_STRING && this.modalSearchTerm.trim() !== '';
    }

    get noResultsMessage() {
        return `No results found for "${this.modalSearchTerm}"`;
    }

    get isSelectDisabled() {
        return this.selectedModalValue === null;
    }

    get shouldShowModalLoading() {
        return this.modalSearchTerm.length > CONSTANTS.MIN_SEARCH_LENGTH;
    }

    // Lifecycle methods
    async connectedCallback() {
        this.logger = await createLogger();
        if (this._valueSetId && this._valueSetId.trim() !== '') {
            this.loadOptions();
        }
    }

    disconnectedCallback() {
        // Cleanup any event listeners if needed
    }

    // Event handlers
    handleSearchInput(event) {
        // Don't process if we're in the middle of clearing
        if (this.isClearing) {
            return;
        }
        
        if (this.selectedValue && event.target.value !== this.selectedLabel) {
            this.clearSelection();
        }

        this.searchTerm = event.target.value;
        this.highlightedIndex = -1;
        this.filterOptions();

        // Always show dropdown when there are options available (either filtered or all)
        if (this.filteredOptions.length > CONSTANTS.EMPTY_STRING || this.hasMoreResults) {
            this.showDropdown = true;
        } else {
            this.showDropdown = false;
        }
    }

    handleInputFocus() {
        // Don't show dropdown if we're in the middle of clearing
        if (this.isClearing) {
            return;
        }
        
        // Show all options when focused (if not already selected)
        if (!this.selectedValue && this.options.length > 0) {
            this.filterOptions();
            this.showDropdown = true;
        }
    }

    handleInputBlur(event) {
        // Check if the blur is due to clicking within our component
        const dropdown = this.template.querySelector('.terminology-dropdown-container');
        if (dropdown && event.relatedTarget && dropdown.contains(event.relatedTarget)) {
            // Don't hide if clicking within dropdown
            return;
        }
        // Hide dropdown when focus moves outside component
        this.showDropdown = false;
        this.highlightedIndex = -1;
        
        // Validate on blur if required
        this.validateOnBlur();
    }
    
    validateOnBlur() {
        if (this.required && !this.selectedValue) {
            this.validationError = 'Please select a value';
            this.showValidationError = true;
        }
    }

    handleOptionSelect(event) {
        // Find the data-value from currentTarget or closest parent with data-value
        let target = event.currentTarget;
        let dataValue = target.dataset.value;

        // If not found on currentTarget, search up the DOM tree
        if (!dataValue) {
            target = event.target.closest('[data-value]');
            dataValue = target ? target.dataset.value : null;
        }

        if (dataValue) {
            const selectedOption = this.options.find(option =>
                option.value === dataValue
            );

            if (selectedOption) {
                this.selectOption(selectedOption.value, selectedOption.label);
            }
        }
    }

    handleClearSelection() {
        this.clearSelection();
    }

    handleOptionMouseDown(event) {
        // Prevent the input from losing focus when clicking dropdown options
        event.preventDefault();
    }

    handleInputKeyDown(event) {
        // Handle keyboard navigation on the input field
        if (!this.shouldShowDropdown) {
            return;
        }
        
        const totalOptions = this.filteredOptions.length;
        
        switch (event.key) {
            case 'ArrowDown':
                event.preventDefault();
                // Move down in the list
                if (this.highlightedIndex < totalOptions - 1) {
                    this.highlightedIndex++;
                    this.updateHighlightedOption();
                }
                break;
                
            case 'ArrowUp':
                event.preventDefault();
                // Move up in the list
                if (this.highlightedIndex > 0) {
                    this.highlightedIndex--;
                    this.updateHighlightedOption();
                } else if (this.highlightedIndex === -1 && totalOptions > 0) {
                    // If no option highlighted, start from first
                    this.highlightedIndex = 0;
                    this.updateHighlightedOption();
                }
                break;
                
            case 'Enter':
                event.preventDefault();
                // Select the highlighted option
                if (this.highlightedIndex >= 0 && this.highlightedIndex < totalOptions) {
                    const selectedOption = this.filteredOptions[this.highlightedIndex];
                    if (selectedOption) {
                        this.selectOption(selectedOption.value, selectedOption.label);
                    }
                }
                break;
                
            case 'Escape':
                event.preventDefault();
                // Close dropdown
                this.showDropdown = false;
                this.highlightedIndex = -1;
                break;
        }
    }
    
    handleOptionKeyDown(event) {
        // Handle keyboard navigation for options
        if (event.key === 'Enter' || event.key === ' ') {
            event.preventDefault();
            this.handleOptionSelect(event);
        }
    }
    
    updateHighlightedOption() {
        // Update the isSelected flag for each option
        this.filteredOptions = this.filteredOptions.map((option, optionIndex) => ({
            ...option,
            isSelected: this.highlightedIndex === optionIndex
        }));
    }

    // Modal handlers
    showAdvancedSearch() {
        this.initializeModal();
        this.loadModalResults();
    }

    closeModal() {
        this.showModal = false;
        this.resetModal();
    }

    handleModalSearchChange(event) {
        this.modalSearchTerm = event.target.value;
        this.resetModalPagination();
        this.loadModalResults();
    }

    handleRowSelection(event) {
        const { selectedRows } = event.detail;
        this.selectedModalValue = selectedRows.length > CONSTANTS.ZERO_INDEX ?
            selectedRows[CONSTANTS.ZERO_INDEX].Id : null;
    }

    confirmModalSelection() {
        if (this.selectedModalValue) {
            const selectedOption = this.modalResults.find(option =>
                option.Id === this.selectedModalValue
            );
            if (selectedOption) {
                this.selectOption(selectedOption.Id, selectedOption.Name);
            }
        }
        this.closeModal();
    }

    goToPreviousPage() {
        if (this.canGoToPreviousPage) {
            this.currentPage -= CONSTANTS.ONE;
            this.modalOffset = (this.currentPage - CONSTANTS.ONE) * CONSTANTS.MODAL_LIMIT;
            this.loadModalResults();
        }
    }

    goToNextPage() {
        if (this.canGoToNextPage) {
            this.currentPage += CONSTANTS.ONE;
            this.modalOffset = (this.currentPage - CONSTANTS.ONE) * CONSTANTS.MODAL_LIMIT;
            this.loadModalResults();
        }
    }

    // Helper methods
    async loadOptions() {
        if (!this.shouldLoadOptions()) {
            this.resetOptions();
            return;
        }

        this.prepareForLoad();

        try {
            const hasAccess = await validateUserAccess();
            if (!hasAccess) {
                this.handleAccessError();
                return;
            }

            const options = await getCodeSetBundleOptions({
                valueSetId: this._valueSetId
            });

            this.options = options || [];
            this.filterOptions();
        } catch (error) {
            this.handleLoadError(error);
        } finally {
            this.isLoading = false;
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
            this.hasMoreResults = this.searchTerm.trim().length > CONSTANTS.EMPTY_STRING;
        }
        
        // Add unique IDs and isSelected flag for keyboard navigation
        this.filteredOptions = this.filteredOptions.map((option, optionIndex) => ({
            ...option,
            optionId: `${this.componentId}-option-${optionIndex}`,
            isSelected: this.highlightedIndex === optionIndex
        }));
    }
    renderedCallback() {
        if (this.renderedOnce) return;
        this.renderedOnce = true;

        // Notify parent that child is ready
        if (!import.meta.env.SSR) {
            this.dispatchEvent(new CustomEvent('ready'));
        }
    }


    @api
    setCustomValidity(message) {
       const inputField = this.template.querySelector('lightning-input');
        if (inputField) {
            inputField.setCustomValidity(message);
            inputField.reportValidity();
        }
    }

    @api
    selectOption(value, label) {
        this.selectedValue = value;
        this.selectedLabel = label;
        this.searchTerm = '';
        this.filterOptions();
        this.showDropdown = false;
        
        // Clear validation error when value is selected
        this.validationError = '';
        this.showValidationError = false;

        // Trigger validation by updating the input field programmatically
        const inputField = this.template.querySelector('lightning-input');
        if (inputField) {
            // Set the value and trigger validation
            inputField.value = label;
            inputField.reportValidity();

            // Fire input events to trigger any parent validation
            if (!import.meta.env.SSR) {
                inputField.dispatchEvent(new CustomEvent('change', {
                    detail: { value: label },
                    bubbles: true
                }));
            }
            inputField.setCustomValidity('');
            inputField.reportValidity();
            if (!import.meta.env.SSR) {
                this.dispatchEvent(new CustomEvent('picklistvalidation', {
                    detail: { isInValid: false }
                }));
            }
        }

        this.dispatchSelectionEvent();
    }

    clearSelection() {
        // Set flag to prevent handleSearchInput from reopening dropdown
        this.isClearing = true;
        
        this.selectedValue = '';
        this.selectedLabel = '';
        this.searchTerm = '';
        this.filterOptions();
        this.showDropdown = false;

        // Show validation error if required
        if (this.required) {
            this.validationError = 'Please select a value';
            this.showValidationError = true;
        }

        // Trigger validation by clearing the input field programmatically
        const inputField = this.template.querySelector('lightning-input');
        if (inputField) {
            // Clear the value and trigger validation
            inputField.value = '';
            inputField.reportValidity();

            // Fire input events to trigger any parent validation
            if (!import.meta.env.SSR) {
                inputField.dispatchEvent(new CustomEvent('change', {
                    detail: { value: '' },
                    bubbles: true
                }));
            }
        }

        this.dispatchSelectionEvent();
        
        // Reset flag after all events have been processed
        // Use Promise to ensure this runs after the event handlers
        Promise.resolve().then(() => {
            this.isClearing = false;
        });
    }

    dispatchSelectionEvent() {
        const selectionEvent = new CustomEvent('selectionchange', {
            detail: {
                label: this.selectedLabel,
                value: this.selectedValue
            }
        });
        if (!import.meta.env.SSR) {
            this.dispatchEvent(selectionEvent);
        }
    }

    shouldLoadOptions() {
        return this._valueSetId && this._valueSetId.trim() !== '';
    }

    prepareForLoad() {
        this.isLoading = true;
        this.error = '';
    }

    resetOptions() {
        this.options = [];
        this.filteredOptions = [];
        this.showDropdown = false;
    }

    handleAccessError() {
        this.logError('Insufficient access. Please contact your System Administrator.');
        this.error = 'Insufficient access. Please contact your System Administrator.';
        this.resetOptions();
    }

    handleLoadError(error) {
        const errorMessage = `Error loading options: ${error.message}`;
        this.logError(errorMessage);
        this.error = (error.body && error.body.message) || 'Error loading options';
        this.resetOptions();
    }


    // Modal helper methods
    initializeModal() {
        this.showModal = true;
        this.modalSearchTerm = this.searchTerm;
        this.modalResults = [];
        this.selectedModalValue = null;
        this.resetModalPagination();
        this.showDropdown = false;
    }

    resetModal() {
        this.modalSearchTerm = '';
        this.modalResults = [];
        this.selectedModalValue = null;
        this.modalLoading = false;
        this.resetModalPagination();
    }

    resetModalPagination() {
        this.modalOffset = CONSTANTS.MODAL_OFFSET;
        this.currentPage = CONSTANTS.FIRST_PAGE;
        this.totalPages = CONSTANTS.TOTAL_PAGES;
        this.totalRecords = CONSTANTS.TOTAL_RECORDS;
    }

    async loadModalResults() {
        if (!this._valueSetId || this._valueSetId.trim() === '') {
            return;
        }

        if (this.shouldShowModalLoading) {
            this.modalLoading = true;
        }

        this.error = '';

        try {
            const hasAccess = await validateUserAccess();
            if (!hasAccess) {
                this.handleModalAccessError();
                return;
            }

            const result = await searchCodeSetBundleOptions({
                limitCount: CONSTANTS.MODAL_LIMIT,
                offset: this.modalOffset,
                searchTerm: this.buildModalSearchTerm(),
                valueSetId: this._valueSetId
            });

            this.processModalResults(result);
        } catch (error) {
            this.handleModalLoadError(error);
        } finally {
            this.modalLoading = false;
        }
    }

    buildModalSearchTerm() {
        return this.modalSearchTerm && this.modalSearchTerm.trim() !== '' ?
            `%${this.modalSearchTerm.trim()}%` : '%';
    }

    processModalResults(result) {
        const newResults = (result.options || []).map(option => ({
            Id: option.value,
            Name: option.label
        }));

        this.modalResults = newResults;

        if (result.totalCount !== null) {
            this.totalRecords = result.totalCount;
        } else if (result.hasMore) {
            this.totalRecords = this.modalResults.length + CONSTANTS.MODAL_LIMIT;
        } else {
            this.totalRecords = this.modalResults.length;
        }

        this.totalPages = Math.ceil(this.totalRecords / CONSTANTS.MODAL_LIMIT);
    }

    handleModalAccessError() {
        this.logError('Insufficient access for modal search. Please contact your System Administrator.');
        this.error = 'Insufficient access. Please contact your System Administrator.';
        this.modalResults = [];
    }

    handleModalLoadError(error) {
        const errorMessage = `Error loading modal results: ${error.message}`;
        this.logError(errorMessage);
        this.error = (error.body && error.body.message) || 'Error loading modal results';
        this.modalResults = [];
    }

    logError(message) {
        if (this.logger) {
            this.logger.error(message);
            this.logger.saveLog();
        }
    }

    // Public API methods
    @api
    reset() {
        this.selectedValue = '';
        this.selectedLabel = '';
        this.searchTerm = '';
        this.resetOptions();
        this._valueSetId = '';
        this.error = '';
        this.clearValidationError();
    }

    @api
    get selectedOption() {
        return {
            value: this.selectedValue,
            label: this.selectedLabel
        };
    }


    @api
    setValue(value) {
        if (!value) {
            this.clearSelection();
            return;
        }

        // Find the option with matching value
        const matchingOption = this.options.find(option => option.value === value);
        if (matchingOption) {
            this.selectOption(matchingOption.value, matchingOption.label);
        } else {
            // If options not loaded yet, store the value and set when loaded
            this._pendingValue = value;
            // If we have a valueSetId but no options, try loading them
            if (this._valueSetId && this.options.length === 0) {
                this.loadOptions().then(() => {
                    // After loading, try to find and set the value again
                    const foundOption = this.options.find(option => option.value === this._pendingValue);
                    if (foundOption) {
                        this.selectOption(foundOption.value, foundOption.label);
                    }
                    this._pendingValue = null;
                }).catch(error => {
                    this.logError('Error loading options for setValue: ' + error.message);
                    this._pendingValue = null;
                });
            }
        }
    }

    @api
    validate() {
        // Check if required and no value selected
        if (this.required && !this.selectedValue) {
            this.validationError = 'Please select a value';
            this.showValidationError = true;
            return false;
        }

        // Clear validation error if valid
        this.validationError = '';
        this.showValidationError = false;
        return true;
    }

    @api
    reportValidity() {
        return this.validate();
    }

    @api
    checkValidity() {
        if (this.required && !this.selectedValue) {
            return false;
        }
        return true;
    }
    
    clearValidationError() {
        this.validationError = '';
        this.showValidationError = false;
    }
}