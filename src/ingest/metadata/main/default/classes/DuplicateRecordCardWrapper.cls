/**
 * @description Generic DTO for duplicate record display
 * HIGHLY REUSABLE - Works for Patients (Account), Contacts, Leads, ANY SObject
 * recordId + objectType + generic fields Map makes this infinitely extensible
 */
public class DuplicateRecordCardWrapper {
    @AuraEnabled 
    public String recordId { get; set; }
    @AuraEnabled 
    public String objectType { get; set; } // 'Account', 'Contact', 'Lead', etc.
    @AuraEnabled 
    public Map<String, Object> fields { get; set; } // Generic field data
    public DuplicateRecordCardWrapper() {
        this.fields = new Map<String, Object>();
    }
    public DuplicateRecordCardWrapper(String recordId, String objectType, Map<String, Object> fields) {
        this.recordId = recordId;
        this.objectType = objectType;
        this.fields = fields != null ? fields : new Map<String, Object>();
    }
}