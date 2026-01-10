/**
 * @description Reusable component for displaying records in a sortable datatable with customizable columns. Supports nested field display and pre-formatted data.
 * 
 * @api records - Array of records to display (should be pre-formatted)
 * @api fieldToTitleMapping - Object mapping field property names to column labels
 * @api relatedListTitle - Title displayed in card header
 * @api relatedListIcon - SLDS icon name for the card header
 * @api showRowNumberColumn - Boolean to show/hide row numbers
 */

import { LightningElement, api } from 'lwc';
import { createLogger } from 'nebula/logger';

export default class ReusableRecordListComponent extends LightningElement {
    // PUBLIC API PROPERTIES
    @api records = [];
    @api fieldToTitleMapping = {};
    @api relatedListTitle = '';
    @api relatedListIcon = 'standard:related_list';
    @api showRowNumberColumn = false;

    // PRIVATE PROPERTIES FOR SORTING
    _sortedBy;
    _sortDirection = 'asc';
    _sortedRecords;

    /**
     * Getter for sortedBy used by the datatable
     */
    @api
    get sortedBy() {
        return this._sortedBy;
    }

    /**
     * Getter for sortDirection used by the datatable
     */
    @api
    get sortDirection() {
        return this._sortDirection;
    }

    async logNebulaErrorLogs(errorMessage) {
        this.logger = await createLogger();
        this.logger.error(errorMessage);
        this.logger.saveLog();
    }

    /**
     * Computed property: Return the related list title with record count
     * @returns {string} Related list title with count (e.g., "Medicare Provider Numbers (3)")
     */
    get titleWithCount() {
        const count = this.records ? this.records.length : 0;
        return `${this.relatedListTitle} (${count})`;
    }

    /**
     * Computed property: Check if data exists
     * @returns {boolean} True if records exist and length > 0
     */
    get hasData() {
        return this.records && this.records.length > 0;
    }

    /**
     * Computed property: Build column definitions for lightning-datatable
     * All fields are rendered as read-only text columns
     * 
     * @returns {Array} Array of column definitions
     */
    get columns() {
        if (!this.fieldToTitleMapping || typeof this.fieldToTitleMapping !== 'object') {
            return [];
        }
        
        try {
            return Object.entries(this.fieldToTitleMapping).map(([fieldName, label]) => {
                return {
                    label: label,
                    fieldName: fieldName,
                    type: 'text',
                    sortable: true
                };
            });
        } catch (error) {
            console.error('Error building columns:', error);
            return [];
        }
    }

    /**
     * Computed property: Process and flatten records for datatable display
     * Handles:
     * - Nested field values (e.g., object.propertyName)
     * - Pre-formatted data from Apex
     * 
     * Note: Data should be pre-formatted in Apex. This component only handles
     * nested object access and basic display.
     * 
     * @returns {Array} Array of processed records ready for display
     */
    get tableData() {
        const dataToUse = this._sortedRecords || this.records;
        if (!dataToUse) return [];
        
        return dataToUse.map(record => {
            const row = { Id: record.identifierId || record.Id };
            
            // Process each field in the mapping
            Object.keys(this.fieldToTitleMapping).forEach(fieldName => {
                const fieldPath = fieldName.split('.');
                let value = record;
                
                // Navigate through nested objects (e.g., object.propertyName)
                for (const segment of fieldPath) {
                    value = value ? value[segment] : null;
                }
                
                row[fieldName] = value || '';
            });
            
            return row;
        });
    }

    /**
     * Handle column sorting in datatable
     * @param {Event} event - The sort event from lightning-datatable
     */
    handleSort(event) {
        const { fieldName, sortDirection } = event.detail;
        this._sortedBy = fieldName;
        this._sortDirection = sortDirection;
        
        // Sort the data
        this._sortedRecords = this.sortData(fieldName, sortDirection);
    }

    /**
     * Sort data based on field name and direction
     * @param {String} fieldName - Field to sort by
     * @param {String} sortDirection - 'asc' or 'desc'
     * @returns {Array} Sorted records
     */
    sortData(fieldName, sortDirection) {
        const data = [...this.records];
        const reverse = sortDirection === 'asc' ? 1 : -1;
        
        data.sort((a, b) => {
            let aVal = this.getFieldValue(a, fieldName);
            let bVal = this.getFieldValue(b, fieldName);
            
            // Handle null/undefined values
            if (aVal === null || aVal === undefined) return 1;
            if (bVal === null || bVal === undefined) return -1;
            
            // Convert to strings for comparison
            aVal = String(aVal).toLowerCase();
            bVal = String(bVal).toLowerCase();
            
            return reverse * ((aVal > bVal) - (bVal > aVal));
        });
        
        return data;
    }

    /**
     * Get field value supporting nested field paths (e.g., 'ParentRecord.Name')
     * @param {Object} record - Record object
     * @param {String} fieldName - Field name (can include dots for nested fields)
     * @returns {*} Field value
     */
    getFieldValue(record, fieldName) {
        const fieldPath = fieldName.split('.');
        let value = record;
        
        for (const segment of fieldPath) {
            value = value ? value[segment] : null;
        }
        
        return value;
    }
}