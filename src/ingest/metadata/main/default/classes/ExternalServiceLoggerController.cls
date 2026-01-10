/**
 * @description Controller class for logging HI Service audit records.
 *              Creates audit log entries from ExternalServiceLoggerController.AuditLogData.
 *              Handles DML operations and Nebula Logger integration.
 * 
 * @group HI Service Integration
 * @see ExternalServiceAuditLogger__c
 * @see HIService
 * @see ExternalServiceLoggerController.AuditLogData
 * 
 * @changelog
 * 2024-11-04 - Simplified to handle only logging functionality
 * 2024-11-07 - Updated to accept ExternalServiceLoggerController.AuditLogData wrapper
 */
@NamespaceAccessible
public with sharing class ExternalServiceLoggerController {
    
    /**
     * @description Creates an audit log entry for HI Service API calls from AuditLogData wrapper.
     *              Maps all fields from the data wrapper to ExternalServiceAuditLogger__c object.
     *              Uses HIService record type and logs the operation via Nebula Logger.
     * 
     * @param auditData The audit log data wrapper containing all field values
     * @return Id of the created audit log record, or null if creation fails
     * @note to create audit for a different service or record type, create another public method.
     */
    @NamespaceAccessible
    public static Id createAuditLog(AuditLogData auditData, String recordTypeName) {
        Id recordTypeId = null;
        if (auditData == null) {
            Nebula.Logger.error('Audit log data is null, cannot create audit log')
                .addTag('HI Service')
                .addTag('Audit Log')
                .addTag('Error');
            return null;
        }
        
        try {
            if(!String.isBlank(recordTypeName)) {
                // Get record type
                recordTypeId = Schema.SObjectType.ExternalServiceAuditLogger__c
                    .getRecordTypeInfosByDeveloperName()
                    .get(recordTypeName)
                    ?.getRecordTypeId();
                
                if (recordTypeId == null) {
                    Nebula.Logger.warn(recordTypeName + ' record type not found for ExternalServiceAuditLogger__c. Record will be created with default record type.')
                        .addTag('HI Service')
                        .addTag('Audit Log')
                        .addTag('Configuration Warning');
                }
            }
            
            // Map all fields from AuditLogData to ExternalServiceAuditLogger__c
            ExternalServiceAuditLogger__c log = new ExternalServiceAuditLogger__c();
            if(!String.isBlank(recordTypeId)) {
                log.RecordTypeId = recordTypeId;
            }
            
            // Service identification and status
            log.OperationName__c = auditData.operationName;
            log.Status__c = auditData.status;
            log.UpdateTimestamp__c = auditData.updateTimestamp;
            
            // Identifiers and system references
            log.PatientIDNumber__c = auditData.patientIdNumber;
            log.PatientSystemId__c = auditData.patientSystemId;
            log.IDNumberStatus__c = auditData.idNumberStatus;
            log.IDSystemStatus__c = auditData.idSystemStatus;
            
            // Request context
            log.RequestorOrganisationID__c = auditData.requestorOrganisationId;
            log.RequestorPractitionerID__c = auditData.requestorPractitionerId;
            log.TenantID__c = auditData.tenantId;
            log.UserID__c = auditData.userId;
            
            // Service configuration and tracking
            log.CorrelationID__c = auditData.correlationId;
            log.ServiceVersion__c = auditData.serviceVersion;
            log.ServiceMessageID__c = auditData.serviceMessageId;
            log.CspNumber__c = auditData.cspNumber;
            
            // Insert audit record
            insert as system log;
            
            Nebula.Logger.info('Created HI Service audit log')
                .addTag('HI Service')
                .addTag('Audit Log')
                .addTag(auditData.serviceType)
                .setField(ExternalServiceAuditLogger__c.Id, log.Id)
                .setField(ExternalServiceAuditLogger__c.Status__c, auditData.status)
                .setField(ExternalServiceAuditLogger__c.OperationName__c, auditData.operationName);
            
            return log.Id;
            
        } catch (DmlException e) {
            Nebula.Logger.error('Failed to create HI Service audit log for ' + auditData.serviceType + ' - ' + auditData.operationName + ': ' + e.getMessage(), e)
                .addTag('HI Service')
                .addTag('Audit Log')
                .addTag('Error');
            return null;
        }
    }

    /**
     * @description Data wrapper for audit log information.
     *              Contains all fields that can be logged to ExternalServiceAuditLogger__c.
     *              Each service handler populates only the fields relevant to its service type.
     */
    @NamespaceAccessible
    public class AuditLogData {
        // Service identification and status
        @AuraEnabled public String serviceType { get; set; }
        @AuraEnabled public String operationName { get; set; }
        @AuraEnabled public String status { get; set; }
        @AuraEnabled public Datetime updateTimestamp { get; set; }
        
        // Identifiers and system references
        @AuraEnabled public String patientIdNumber { get; set; }
        @AuraEnabled public String patientSystemId { get; set; }
        @AuraEnabled public String idNumberStatus { get; set; }
        @AuraEnabled public String idSystemStatus { get; set; }
        
        // Request context
        @AuraEnabled public String requestorOrganisationId { get; set; }
        @AuraEnabled public String requestorPractitionerId { get; set; }
        @AuraEnabled public String tenantId { get; set; }
        @AuraEnabled public String userId { get; set; }
        
        // Service configuration and tracking
        @AuraEnabled public String correlationId { get; set; }
        @AuraEnabled public String serviceVersion { get; set; }
        @AuraEnabled public String serviceMessageId { get; set; }
        @AuraEnabled public String cspNumber { get; set; }
    }
}