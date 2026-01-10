/**
 * LWC for User Management Page of Administrator Console
 */
// LWC fetches User and Account data from Apex and displays it in a datatable
import { LightningElement, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getUserManagementData from '@salesforce/apex/UserManagementController.getUserManagementData';
import refreshUserManagementData from '@salesforce/apex/UserManagementController.refreshUserManagementData';
import hasRequiredPermission from '@salesforce/apex/UserManagementController.hasRequiredPermission';
import CreateNewUserModal from 'c/createNewUserModal';
import ERROR_LOADING_USERS from '@salesforce/label/c.UserManagementErrorLoadingUsers';
import NO_USERS_FOUND from '@salesforce/label/c.UserManagementNoUsersFound';
import USER_CREATED_SUCCESS from '@salesforce/label/c.UserManagementUserCreatedSuccess';
import { handleTableSort } from 'c/commonTableFunctions';

/**
 * Columns for the datatable
 */
const columns = [
    {
        label: 'Account Name',
        fieldName: 'accountUrl',
        type: 'url',
        sortable: true,
        typeAttributes: {
            label: { fieldName: 'accountName' },
            target: '_self'
        }
    },
    {
        label: 'Preferred Name',
        fieldName: 'preferred_name',
        type: 'text',
        sortable: true
    },
    {
        label: 'Role',
        fieldName: 'role',
        type: 'text',
        sortable: true
    },
    {
        label: 'Email',
        fieldName: 'email',
        type: 'email',
        sortable: true
    },
    {
        label: 'Mobile',
        fieldName: 'mobile',
        type: 'phone',
        sortable: true
    },
    {
        label: 'Status',
        fieldName: 'status',
        type: 'text',
        sortable: true
    },
    {
        label: 'Last Login',
        fieldName: 'lastLogin',
        type: 'date',
        sortable: true,
        typeAttributes: {
            year: 'numeric',
            month: 'short',
            day: '2-digit',
            hour: '2-digit',
            minute: '2-digit'
        }
    }
];

/**
 * User Management Component Class
 */
export default class UserManagementComponent extends LightningElement {
    /**
     * variables for the component
     */
    @track __data = [];
    @track error;
    @track loadComponent = false;
    @track isLoading = true;

    errorMessage = ERROR_LOADING_USERS;
    emptyStateMessage = NO_USERS_FOUND;
    columns = columns;
    
    // Sort state - tracks current sort column and direction for datatable
    sortedBy = 'accountUrl';
    sortDirection = 'asc';
    
    // Field mapping for sorting - maps display field names to actual data field names
    fieldMapping = {
        accountUrl: 'accountName'
    };
    
    // Date fields that require special date sorting
    dateFields = ['lastLogin'];

    get data() {
        return this.__data;
    }
    set data(value) {
        this.__data = value;
    }

    /**
     * Connected callback to load data imperatively
     */
    connectedCallback() {
        this.loadUserData();
    }

    /**
     * Load user data imperatively with permission check
     */
    async loadUserData() {
        try {
            // First check permissions
            const hasPermission = await hasRequiredPermission({permissionName:'th_dev__ManageUsersAndAccess'});
            
            if (!hasPermission) {
                this.loadComponent = false;
                this.isLoading = false;
                return;
            }
            
            // Only proceed with data loading if permission check passed
            this.loadComponent = true;
            
            // Get user management data
            const data = await getUserManagementData();
            this.__data = this.processData(data);
            this.applyDefaultSort();
            this.isLoading = false;
            
        } catch (error) {
            this.error = error;
            this.__data = [];
            this.isLoading = false;
        }
    }
  

    /**
     * Process the raw data from Apex to format for datatable
     * @param {Array} rawData - Raw data from Apex service
     * @returns {Array} Processed data for datatable
     */
    processData(rawData) {
        return rawData.map(item => {
            const result = {
                Id: item.userPersonaId || '',
                accountId: item.accountId || '',
                accountName: item.accountName || '',
                accountUrl: item.accountId ? this.constructAccountUrl(item.accountId) : '',
                preferred_name: item.preferredName || '',
                role: item.personaName || '',
                email: item.email || '',
                mobile: item.mobile || '',
                status: item.status || '',
                lastLogin: item.lastLoginDate || null
            };
            return result;
        });
    }

    /**
     * Handle New button click
     * Opens the CreateNewUserModal using LightningModal
     */
    async handleNewButtonClick() {
        const result = await CreateNewUserModal.open({
            size: 'medium',
            description: 'Create New User'
        });
        
        // If user was created successfully, refresh the data and show success toast
        if (result && result.status === 'userCreated') {
            await this.handleRefreshButtonClick();
            this.showSuccessToast(result.accountId);
        }
    }

    /**
     * Handle Refresh button click
     * Refreshes the data by calling refreshUserManagementData without cache
     * Preserves the current sort order selected by the user
     */
    async handleRefreshButtonClick() {
        try {
            this.isLoading = true;
            this.error = null;
            
            // Store current sort state to preserve user selection
            const currentSortedBy = this.sortedBy;
            const currentSortDirection = this.sortDirection;
            
            // Call refreshUserManagementData to bypass cache and get fresh data
            const data = await refreshUserManagementData();
            this.__data = this.processData(data);
            
            // Reapply the previous sort order if one existed
            if (currentSortedBy && currentSortDirection) {
                this.__data = handleTableSort(
                    this.__data,
                    currentSortedBy,
                    currentSortDirection,
                    this.fieldMapping,
                    this.dateFields
                );
                // Maintain sort state for visual indicator
                this.sortedBy = currentSortedBy;
                this.sortDirection = currentSortDirection;
            } else {
                // If no previous sort, apply default
                this.applyDefaultSort();
            }
            
            this.isLoading = false;
            
        } catch (error) {
            this.error = error;
            this.__data = [];
            this.isLoading = false;
        }
    }


    /**
     * Apply default sort to data (Account Name A-Z)
     * Called after data is loaded from a full browser refresh
     */
    applyDefaultSort() {
        if (!this.__data || this.__data.length === 0) {
            return;
        }
        
        // Sort by accountName (A-Z) which corresponds to accountUrl column
        // Note: We sort by 'accountUrl' (column fieldName) which maps to 'accountName' via fieldMapping
        this.__data = handleTableSort(
            this.__data,
            'accountUrl',
            'asc',
            this.fieldMapping,
            this.dateFields
        );
        
        // Set the visual indicator on the datatable
        this.sortedBy = 'accountUrl';
        this.sortDirection = 'asc';
    }

    /**
     * Handle datatable sort
     * Uses common table sorting function for reusability
     * @param {Event} event - Sort event
     */
    handleSort(event) {
        const { fieldName: sortedByField, sortDirection } = event.detail;
        
        // Use common sorting function with field mapping and date field configuration
        this.__data = handleTableSort(
            this.__data,
            sortedByField,
            sortDirection,
            this.fieldMapping,
            this.dateFields
        );
        
        this.sortDirection = sortDirection;
        this.sortedBy = sortedByField;
    }
    
    /**
     * Validates and constructs secure URLs
     * @param {string} accountId - Account ID to construct URL for
     * @returns {string|null} Valid URL or null
     * @private
     */
    constructAccountUrl(accountId) {
        if (!accountId || typeof accountId !== 'string') {
            return null;
        }

        // Construct secure relative URL
        return `/lightning/r/Account/${accountId}/view`;
    }

    /**
     * Get record count for display
     */
    get recordCount() {
        return this.data ? this.data.length : 0;
    }

    /**
     * Show record count in header
     */
    get showRecordCount() {
        return true;
    }

    /**
     * Check if data is available
     */
    get hasData() {
        return this.__data && this.__data.length > 0;
    }

    /**
     * Check if we should show User Data Empty state
     */
    get isEmptyState() {
        return !this.isLoading && !this.error && !this.hasData;
    }

    /**
     * Show success toast after user creation
     * Displays the newly created user's account name
     * @param {string} accountId - The ID of the created account
     */
    showSuccessToast(accountId) {
        // Find the specific user by accountId
        let accountName = 'New User';
        
        if (accountId && this.__data && this.__data.length > 0) {
            const createdUser = this.__data.find(user => user.accountId === accountId);
            accountName = createdUser ? createdUser.accountName : 'New User';
        }
        
        // Validate label is loaded
        if (!USER_CREATED_SUCCESS) {
            console.error('USER_CREATED_SUCCESS label not loaded');
            // Fallback to generic message
            const fallbackToast = new ShowToastEvent({
                title: 'Success',
                message: 'User was created successfully.',
                variant: 'success',
                mode: 'dismissible'
            });
            if (typeof window !== 'undefined') {
                this.dispatchEvent(fallbackToast);
            }
            return;
        }
        
        // Format the success message with the account name
        const successMessage = USER_CREATED_SUCCESS.replace('{0}', accountName);
        
        const toastEvent = new ShowToastEvent({
            title: 'Success',
            message: successMessage,
            variant: 'success',
            mode: 'dismissible'
        });
        
        // Guard against SSR environment
        if (typeof window !== 'undefined') {
            this.dispatchEvent(toastEvent);
        }
    }
}