/**
 * @description Test class for ExternalServiceLoggerController
 * @group HI Service Integration
 * @see ExternalServiceLoggerController
 */
@IsTest
private class ExternalServiceLoggerControllerTest {
    
    @IsTest
    static void testCreateAuditLog_Success() {
        // Setup audit data
        ExternalServiceLoggerController.AuditLogData auditData = new ExternalServiceLoggerController.AuditLogData();
        auditData.serviceType = 'IHI';
        auditData.operationName = 'POST /ihi/search';
        auditData.status = 'Success';
        auditData.updateTimestamp = System.now();
        auditData.patientIdNumber = '8003608666688114';
        auditData.idNumberStatus = 'Active';
        auditData.idSystemStatus = 'Verified';
        auditData.requestorOrganisationId = '8003628233288784';
        auditData.tenantId = 'test-tenant-123';
        auditData.userId = UserInfo.getUserId();
        auditData.correlationId = 'test-correlation-123';
        auditData.serviceVersion = '1.0';
        auditData.serviceMessageId = 'msg-123';
        auditData.cspNumber = 'CSP123';
        
        Test.startTest();
        Id auditLogId = ExternalServiceLoggerController.createAuditLog(auditData, 'HIService');
        Test.stopTest();
        
        // Verify audit log was created
        Assert.isNotNull(auditLogId, 'Audit log ID should not be null');
        
        // Query and verify the created record
        ExternalServiceAuditLogger__c log = [
            SELECT OperationName__c, Status__c, PatientIDNumber__c, 
                   IDNumberStatus__c, IDSystemStatus__c, RequestorOrganisationID__c,
                   TenantID__c, UserID__c, CorrelationID__c, ServiceVersion__c,
                   ServiceMessageID__c, CspNumber__c, UpdateTimestamp__c
            FROM ExternalServiceAuditLogger__c 
            WHERE Id = :auditLogId
        ];
        
        Assert.areEqual('POST /ihi/search', log.OperationName__c, 'Operation name should match');
        Assert.areEqual('Success', log.Status__c, 'Status should be Success');
        Assert.areEqual('8003608666688114', log.PatientIDNumber__c, 'Patient ID should match');
        Assert.areEqual('Active', log.IDNumberStatus__c, 'ID number status should match');
        Assert.areEqual('Verified', log.IDSystemStatus__c, 'ID system status should match');
        Assert.areEqual('8003628233288784', log.RequestorOrganisationID__c, 'Requestor org ID should match');
        Assert.areEqual('test-tenant-123', log.TenantID__c, 'Tenant ID should match');
        Assert.areEqual('test-correlation-123', log.CorrelationID__c, 'Correlation ID should match');
        Assert.areEqual('1.0', log.ServiceVersion__c, 'Service version should match');
        Assert.areEqual('msg-123', log.ServiceMessageID__c, 'Service message ID should match');
        Assert.areEqual('CSP123', log.CspNumber__c, 'CSP number should match');
        Assert.isNotNull(log.UpdateTimestamp__c, 'Update timestamp should be set');
    }
    
    @IsTest
    static void testCreateAuditLog_PartialData() {
        // Setup audit data with minimal fields
        ExternalServiceLoggerController.AuditLogData auditData = new ExternalServiceLoggerController.AuditLogData();
        auditData.serviceType = 'IHI';
        auditData.operationName = 'POST /ihi/search';
        auditData.status = 'Failure';
        auditData.updateTimestamp = System.now();
        auditData.requestorOrganisationId = '8003628233288784';
        auditData.tenantId = 'test-tenant-456';
        
        Test.startTest();
        Id auditLogId = ExternalServiceLoggerController.createAuditLog(auditData, 'HIService');
        Test.stopTest();
        
        // Verify audit log was created
        Assert.isNotNull(auditLogId, 'Audit log ID should not be null');
        
        // Query and verify the created record
        ExternalServiceAuditLogger__c log = [
            SELECT OperationName__c, Status__c, RequestorOrganisationID__c, 
                   TenantID__c, PatientIDNumber__c
            FROM ExternalServiceAuditLogger__c 
            WHERE Id = :auditLogId
        ];
        
        Assert.areEqual('POST /ihi/search', log.OperationName__c, 'Operation name should match');
        Assert.areEqual('Failure', log.Status__c, 'Status should be Failure');
        Assert.areEqual('8003628233288784', log.RequestorOrganisationID__c, 'Requestor org ID should match');
        Assert.areEqual('test-tenant-456', log.TenantID__c, 'Tenant ID should match');
        Assert.isNull(log.PatientIDNumber__c, 'Patient ID should be null when not provided');
    }
    
    @IsTest
    static void testCreateAuditLog_NullData() {
        Test.startTest();
        Id auditLogId = ExternalServiceLoggerController.createAuditLog(null, 'HIService');
        Test.stopTest();
        
        // Verify null data returns null ID
        Assert.isNull(auditLogId, 'Audit log ID should be null when data is null');
        
        // Verify no record was created
        List<ExternalServiceAuditLogger__c> logs = [
            SELECT Id FROM ExternalServiceAuditLogger__c
        ];
        Assert.areEqual(0, logs.size(), 'No audit log should be created for null data');
    }
    
    @IsTest
    static void testCreateAuditLog_AllFields() {
        // Setup audit data with all possible fields populated
        ExternalServiceLoggerController.AuditLogData auditData = new ExternalServiceLoggerController.AuditLogData();
        auditData.serviceType = 'HPII';
        auditData.operationName = 'POST /hpii/search';
        auditData.status = 'Success';
        auditData.updateTimestamp = System.now();
        auditData.patientIdNumber = '8003615833334118';
        auditData.patientSystemId = 'PAT-SYS-123';
        auditData.idNumberStatus = 'Active';
        auditData.idSystemStatus = 'Verified';
        auditData.requestorOrganisationId = '8003628233288784';
        auditData.requestorPractitionerId = '8003615833334118';
        auditData.tenantId = 'test-tenant-789';
        auditData.userId = UserInfo.getUserId();
        auditData.correlationId = 'corr-123';
        auditData.serviceVersion = '2.0';
        auditData.serviceMessageId = 'svc-msg-456';
        auditData.cspNumber = 'CSP789';
        
        Test.startTest();
        Id auditLogId = ExternalServiceLoggerController.createAuditLog(auditData, 'HIService');
        Test.stopTest();
        
        // Verify audit log was created with all fields
        Assert.isNotNull(auditLogId, 'Audit log ID should not be null');
        
        // Query and verify all fields
        ExternalServiceAuditLogger__c log = [
            SELECT OperationName__c, Status__c, PatientIDNumber__c, PatientSystemId__c,
                   IDNumberStatus__c, IDSystemStatus__c, RequestorOrganisationID__c,
                   RequestorPractitionerID__c, TenantID__c, UserID__c, CorrelationID__c, 
                   ServiceVersion__c, ServiceMessageID__c, CspNumber__c
            FROM ExternalServiceAuditLogger__c 
            WHERE Id = :auditLogId
        ];
        
        Assert.areEqual('POST /hpii/search', log.OperationName__c, 'Operation name should match');
        Assert.areEqual('Success', log.Status__c, 'Status should match');
        Assert.areEqual('8003615833334118', log.PatientIDNumber__c, 'Patient ID should match');
        Assert.areEqual('PAT-SYS-123', log.PatientSystemId__c, 'Patient system ID should match');
        Assert.areEqual('Active', log.IDNumberStatus__c, 'ID number status should match');
        Assert.areEqual('Verified', log.IDSystemStatus__c, 'ID system status should match');
        Assert.areEqual('8003628233288784', log.RequestorOrganisationID__c, 'Requestor org ID should match');
        Assert.areEqual('8003615833334118', log.RequestorPractitionerID__c, 'Requestor practitioner ID should match');
        Assert.areEqual('test-tenant-789', log.TenantID__c, 'Tenant ID should match');
        Assert.areEqual('corr-123', log.CorrelationID__c, 'Correlation ID should match');
        Assert.areEqual('2.0', log.ServiceVersion__c, 'Service version should match');
        Assert.areEqual('svc-msg-456', log.ServiceMessageID__c, 'Service message ID should match');
        Assert.areEqual('CSP789', log.CspNumber__c, 'CSP number should match');
    }
    
    @IsTest
    static void testCreateAuditLog_MissingRecordType() {
        // Setup audit data
        ExternalServiceLoggerController.AuditLogData auditData = new ExternalServiceLoggerController.AuditLogData();
        auditData.serviceType = 'IHI';
        auditData.operationName = 'POST /ihi/search';
        auditData.status = 'Success';
        auditData.updateTimestamp = System.now();
        auditData.patientIdNumber = '8003608666688114';
        auditData.tenantId = 'test-tenant-null-rt';
        
        Test.startTest();
        // Call the method with a non-existent record type to test null handling
        Id auditLogId = ExternalServiceLoggerController.createAuditLog(auditData, 'NonExistentRecordType');
        Test.stopTest();
        
        // Verify audit log was still created (with default record type)
        Assert.isNotNull(auditLogId, 'Audit log should be created even when record type is not found');
        
        // Query and verify the record was created
        ExternalServiceAuditLogger__c log = [
            SELECT Id, OperationName__c, Status__c, PatientIDNumber__c, TenantID__c
            FROM ExternalServiceAuditLogger__c 
            WHERE Id = :auditLogId
        ];
        
        Assert.areEqual('POST /ihi/search', log.OperationName__c, 'Operation name should match');
        Assert.areEqual('Success', log.Status__c, 'Status should match');
        Assert.areEqual('8003608666688114', log.PatientIDNumber__c, 'Patient ID should match');
        Assert.areEqual('test-tenant-null-rt', log.TenantID__c, 'Tenant ID should match');
        
        // Note: When recordTypeId is null, Salesforce assigns the default record type
        // A warning is logged in Nebula Logger (verified by the code path execution)
    }
}