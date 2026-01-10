/**
 * Common utility functions for table operations
 * Provides reusable functions for sorting, filtering, and other table operations
 */

/**
 * Comparison function for sorting table data
 * @param {string} field - Field name to sort by
 * @param {number} reverse - 1 for ascending, -1 for descending
 * @param {Array} dateFields - Array of field names that should be treated as dates
 * @returns {Function} Comparison function for Array.sort()
 */
export function sortBy(field, reverse, dateFields = []) {
    return (a, b) => {
        let valueA = a[field] || '';
        let valueB = b[field] || '';
        
        // Handle date sorting
        if (dateFields.includes(field)) {
            valueA = valueA ? new Date(valueA).getTime() : 0;
            valueB = valueB ? new Date(valueB).getTime() : 0;
        } else {
            // Convert to string for comparison
            valueA = String(valueA).toLowerCase();
            valueB = String(valueB).toLowerCase();
        }
        
        // Return comparison result
        if (valueA > valueB) {
            return 1 * reverse;
        } else if (valueA < valueB) {
            return -1 * reverse;
        }
        return 0;
    };
}

/**
 * Handle table sorting with field mapping support
 * @param {Array} data - The data array to sort
 * @param {string} sortedByField - The field name from the event (column field name)
 * @param {string} sortDirection - Sort direction ('asc' or 'desc')
 * @param {Object} fieldMapping - Optional mapping of display fields to data fields (e.g., {accountUrl: 'accountName'})
 * @param {Array} dateFields - Array of field names that should be treated as dates
 * @returns {Array} Sorted data array
 */
export function handleTableSort(data, sortedByField, sortDirection, fieldMapping = {}, dateFields = []) {
    const cloneData = [...data];
    
    // Map fieldName to actual data field for sorting using field mapping
    const sortField = fieldMapping[sortedByField] || sortedByField;
    
    // Sort using the sortBy comparison function
    cloneData.sort(sortBy(sortField, sortDirection === 'asc' ? 1 : -1, dateFields));
    
    return cloneData;
}