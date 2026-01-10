import { LightningElement, api } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';

export default class DuplicateRecordModal extends NavigationMixin(LightningElement) {
    
    @api isOpen = false;
    @api title = 'View Duplicates';
    @api errorMessage = '';
    
    _duplicateRecords = [];

    @api fieldLabels;
    @api fieldOrder;
    
    /**
     * @api duplicateRecords - List<DuplicateRecordCard> from Apex
     * Structure: { recordId, objectType, fields: { firstName, lastName, dateOfBirth, etc. } }
     */
    @api 
    get duplicateRecords() {
        return this._duplicateRecords;
    }
    set duplicateRecords(value) {
        this._duplicateRecords = value || [];
        this.processRecords();
    }
    
    processedRecords = [];
    
    /**
     * Get count of duplicate records
     */
    get recordCount() {
        return this._duplicateRecords ? this._duplicateRecords.length : 0;
    }

    /**
     * Get section header with count (e.g., "PERSON ACCOUNTS (9)")
     */
    get sectionHeader() {
        const count = this.recordCount;
        const objectType = this._duplicateRecords && this._duplicateRecords.length > 0 
            ? (this._duplicateRecords[0].objectType || 'PERSON ACCOUNTS').toUpperCase()
            : 'PERSON ACCOUNTS';
        return `${objectType} (${count})`;
    }

    /**
     * Check if error message should be displayed
     */
    get hasErrorMessage() {
        return this.errorMessage && this.errorMessage.trim() !== '';
    }
    
    /**
     * Transform DTOs into display-ready format
     */
    processRecords() {
        if (!this._duplicateRecords || this._duplicateRecords.length === 0) {
            this.processedRecords = [];
            return;
        }
        
        this.processedRecords = this._duplicateRecords.map(record => {
            // Build display name from fields
            const firstName = record.fields?.firstName || '';
            const lastName = record.fields?.lastName || '';
            const displayName = `${firstName} ${lastName}`.trim() || 'Unknown';
            
            // Transform fields into display array with proper labels
            const displayFields = [];
            
            // Add fields in order
            this.fieldOrder.forEach(fieldName => {
                const value = record.fields?.[fieldName];
                displayFields.push({
                    key: fieldName,
                    label: this.fieldLabels[fieldName] || fieldName,
                    value: value
                });
            });
            
            // Add any remaining fields not in the order
            Object.keys(record.fields || {}).forEach(fieldName => {
                if (!this.fieldOrder.includes(fieldName)) {
                    const value = record.fields[fieldName];
                    displayFields.push({
                        key: fieldName,
                        label: this.fieldLabels[fieldName] || fieldName,
                        value: value
                    });
                }
            });
            
            return {
                id: record.recordId,
                recordId: record.recordId,
                objectType: record.objectType,
                displayName: displayName,
                fields: displayFields
            };
        });
    }
    
    handleOpenRecord(event) {
        const recordId = event.currentTarget.dataset.recordId;
        
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: {
                recordId: recordId,
                actionName: 'view'
            }
        });
        
        this.handleClose();
    }
    
    handleClose() {
        if (!import.meta.env.SSR){
        this.dispatchEvent(new CustomEvent('close'));
        }
    }
}