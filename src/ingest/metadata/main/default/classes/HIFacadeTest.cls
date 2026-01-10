/**
 * @description Test class for HIFacade
 * 
 * @group HI Service Integration
 * @see HIFacade
 */
@IsTest
private class HIFacadeTest {
    
    /**
     * @description Test successful IHI search with audit log creation
     */
    @IsTest
    static void testFindIHISuccessCreatesAuditLog() {

        //set the headers
        Map<String,Object> mapRequestHeader= new Map<String,Object>{
            IHIServiceHandler.REQUEST_HEADER_HPIO => '8003628233288784',
            IHIServiceHandler.REQUEST_HEADER_TENANT_ID => 'test-tenant-123'
        };
        //set the body
        Map<String,Object> mapRequestBody= new Map<String,Object>{
            IHIServiceHandler.REQUEST_ATTRIBUTE_IHI_NUMBER => '8003608666688114',
            IHIServiceHandler.REQUEST_ATTRIBUTE_FAMILY_NAME => 'Bowen',
            IHIServiceHandler.REQUEST_ATTRIBUTE_GIVEN_NAME => 'Kamobi',
            IHIServiceHandler.REQUEST_ATTRIBUTE_DOB => '1980-03-22',
            IHIServiceHandler.REQUEST_ATTRIBUTE_SEX => 'male'
        };
        
        // Setup mock HTTP response
        createSuccessfulIHIResponse();
        
        Test.startTest();
        HIService.ServiceResponse response = HIFacade.findIHI(mapRequestHeader,mapRequestBody);
        Test.stopTest();
        
        // Verify response
        Assert.isNotNull(response, 'Response should not be null');
        Assert.isTrue(response.isSuccess, 'Response should be successful');
        Assert.areEqual(200, response.header.httpStatus, 'HTTP status should be 200');
        
        // Verify audit log was created
        List<ExternalServiceAuditLogger__c> auditLogs = [
            SELECT OperationName__c, Status__c, PatientIDNumber__c, 
                   IDNumberStatus__c, IDSystemStatus__c, RequestorOrganisationID__c,
                   TenantID__c, CorrelationID__c, ServiceMessageID__c
            FROM ExternalServiceAuditLogger__c
        ];
        
        Assert.areEqual(1, auditLogs.size(), 'One audit log should be created');
        ExternalServiceAuditLogger__c log = auditLogs[0];
        Assert.areEqual('POST /ihi/search', log.OperationName__c, 'Operation name should be POST /ihi/search');
        Assert.areEqual('Success', log.Status__c, 'Status should be Success');
        Assert.areEqual('8003608666688114', log.PatientIDNumber__c, 'Patient ID should match IHI number');
        Assert.areEqual('test-tenant-123', log.TenantID__c, 'Tenant ID should match');
        Assert.areEqual('8003628233288784', log.RequestorOrganisationID__c, 'Requestor org ID should match');
    }
    
    /**
     * @description Test IHI search failure with audit log creation
     */
    @IsTest
    static void testFindIHIFailureCreatesAuditLog() {
        //set the headers
        Map<String,Object> mapRequestHeader= new Map<String,Object>{
            IHIServiceHandler.REQUEST_HEADER_HPIO => '8003628233288784',
            IHIServiceHandler.REQUEST_HEADER_TENANT_ID => 'test-tenant-456'
        };
        //set the body
        Map<String,Object> mapRequestBody= new Map<String,Object>{
            IHIServiceHandler.REQUEST_ATTRIBUTE_IHI_NUMBER => '8003608666688114',
            IHIServiceHandler.REQUEST_ATTRIBUTE_FAMILY_NAME => 'Bowen',
            IHIServiceHandler.REQUEST_ATTRIBUTE_GIVEN_NAME => 'Kamobi',
            IHIServiceHandler.REQUEST_ATTRIBUTE_DOB => '1980-03-22',
            IHIServiceHandler.REQUEST_ATTRIBUTE_SEX => 'male'
        };
        
        // Setup mock HTTP response for failure
        createFailureIHIResponse();
        
        Test.startTest();
        HIService.ServiceResponse response = HIFacade.findIHI(mapRequestHeader,mapRequestBody);
        Test.stopTest();
        
        // Verify response
        Assert.isNotNull(response, 'Response should not be null');
        Assert.isFalse(response.isSuccess, 'Response should not be successful');
        Assert.areEqual(422, response.header.httpStatus, 'HTTP status should be 422');
        
        // Verify audit log was created
        List<ExternalServiceAuditLogger__c> auditLogs = [
            SELECT Status__c, PatientIDNumber__c, TenantID__c
            FROM ExternalServiceAuditLogger__c
        ];
        
        Assert.areEqual(1, auditLogs.size(), 'One audit log should be created');
        ExternalServiceAuditLogger__c log = auditLogs[0];
        Assert.areEqual('Failure', log.Status__c, 'Status should be Failure');
        Assert.areEqual('8003608666688114', log.PatientIDNumber__c, 'Patient ID should match request');
        Assert.areEqual('test-tenant-456', log.TenantID__c, 'Tenant ID should match');
    }
    
    /**
     * @description Test IHI search with validation error
     */
    @IsTest
    static void testFindIHIValidationError() {
        //set the headers
        Map<String,Object> mapRequestHeader= new Map<String,Object>{
            IHIServiceHandler.REQUEST_HEADER_TENANT_ID => 'test-tenant-789'
        };
        //set the body
        Map<String,Object> mapRequestBody= new Map<String,Object>{
            IHIServiceHandler.REQUEST_ATTRIBUTE_SEX => 'male'
        };
        
        Test.startTest();
        try {
            HIFacade.findIHI(mapRequestHeader,mapRequestBody);
            Assert.fail('Should have thrown HIServiceException');
        } catch (HIService.HIServiceException e) {
            Assert.isTrue(e.getMessage().contains(System.Label.ErrorMissingMandatoryAttribute), 'Exception should mention missing fields but got: '+e.getMessage()+'\n'+e.getStackTraceString());
        }
        Test.stopTest();
    }
    
    /**
     * @description Test IHI search without IHI number in request (demographic search)
     */
    @IsTest
    static void testFindIHIDemographicSearchCreatesAuditLog() {
        //set the headers
        Map<String,Object> mapRequestHeader= new Map<String,Object>{
            IHIServiceHandler.REQUEST_HEADER_HPIO => '8003628233288784',
            IHIServiceHandler.REQUEST_HEADER_TENANT_ID => 'test-tenant-999'
        };
        //set the body
        Map<String,Object> mapRequestBody= new Map<String,Object>{
            IHIServiceHandler.REQUEST_ATTRIBUTE_IHI_NUMBER => '8003608666688114',
            IHIServiceHandler.REQUEST_ATTRIBUTE_MEDICARE_NUMBER => '5950165651',
            IHIServiceHandler.REQUEST_ATTRIBUTE_FAMILY_NAME => 'Heller',
            IHIServiceHandler.REQUEST_ATTRIBUTE_GIVEN_NAME => 'Augustus',
            IHIServiceHandler.REQUEST_ATTRIBUTE_DOB => '1996-02-28',
            IHIServiceHandler.REQUEST_ATTRIBUTE_SEX => 'male'
        };
        
        // Setup mock HTTP response
        createSuccessfulIHIResponse();
        
        Test.startTest();
        HIService.ServiceResponse response = HIFacade.findIHI(mapRequestHeader, mapRequestBody);
        Test.stopTest();
        
        // Verify response
        Assert.isNotNull(response, 'Response should not be null');
        Assert.isTrue(response.isSuccess, 'Response should be successful');
        
        // Verify audit log was created with response IHI number
        List<ExternalServiceAuditLogger__c> auditLogs = [
            SELECT PatientIDNumber__c, TenantID__c
            FROM ExternalServiceAuditLogger__c
        ];
        
        Assert.areEqual(1, auditLogs.size(), 'One audit log should be created');
        ExternalServiceAuditLogger__c log = auditLogs[0];
        // Should have IHI number from response, not request
        Assert.areEqual('8003608666688114', log.PatientIDNumber__c, 'Patient ID should be from response');
        Assert.areEqual('test-tenant-999', log.TenantID__c, 'Tenant ID should match');
    }

    /**
     * @description Test successful HPI-O validation with audit log creation
     */
    @IsTest
    static void testValidateHPIOSuccessCreatesAuditLog() {
        // Setup request headers and body
        Map<String,Object> mapRequestHeader = new Map<String,Object>{
            HPIOServiceHandler.REQUEST_HEADER_HPIO => '8003628233288784',
            HPIOServiceHandler.REQUEST_HEADER_TENANT_ID => 'abc123'
        };
        Map<String,Object> mapRequestBody = new Map<String,Object>{
            HPIOServiceHandler.REQUEST_ATTRIBUTE_HPIO_NUMBER => '8003628233288784'
        };
        
        // Setup mock HTTP response
        createSuccessfulHPIOResponse();
        
        Test.startTest();
        HIService.ServiceResponse response = HIFacade.validateHPIO(mapRequestHeader, mapRequestBody);
        Test.stopTest();
        
        // Verify response
        Assert.isNotNull(response, 'Response should not be null');
        Assert.isTrue(response.isSuccess, 'Response should be successful');
        Assert.areEqual(200, response.header.httpStatus, 'HTTP status should be 200');
        
        // Verify audit log was created
        List<ExternalServiceAuditLogger__c> auditLogs = [
            SELECT OperationName__c, Status__c, PatientIDNumber__c, 
                   IDNumberStatus__c, RequestorOrganisationID__c,
                   TenantID__c, CorrelationID__c
            FROM ExternalServiceAuditLogger__c
        ];
        
        Assert.areEqual(1, auditLogs.size(), 'One audit log should be created');
        ExternalServiceAuditLogger__c log = auditLogs[0];
        Assert.areEqual('POST /hpio/validate', log.OperationName__c, 'Operation name should be POST /hpio/validate');
        Assert.areEqual('Success', log.Status__c, 'Status should be Success');
        Assert.areEqual('8003628233288784', log.PatientIDNumber__c, 'Patient ID should match HPIO number');
        Assert.areEqual('abc123', log.TenantID__c, 'Tenant ID should match');
        Assert.areEqual('8003628233288784', log.RequestorOrganisationID__c, 'Requestor org ID should match');
    }
    
    /**
     * @description Test HPI-O validation failure with audit log creation
     */
    @IsTest
    static void testValidateHPIOFailureCreatesAuditLog() {
        // Setup request headers and body
        Map<String,Object> mapRequestHeader = new Map<String,Object>{
            HPIOServiceHandler.REQUEST_HEADER_HPIO => '8003601234567894',
            HPIOServiceHandler.REQUEST_HEADER_TENANT_ID => 'abc456'
        };
        Map<String,Object> mapRequestBody = new Map<String,Object>{
            HPIOServiceHandler.REQUEST_ATTRIBUTE_HPIO_NUMBER => '8003601234567894'
        };
        
        // Setup mock HTTP response for failure
        createFailureHPIOResponse();
        
        Test.startTest();
        HIService.ServiceResponse response = HIFacade.validateHPIO(mapRequestHeader, mapRequestBody);
        Test.stopTest();
        
        // Verify response
        Assert.isNotNull(response, 'Response should not be null');
        Assert.isFalse(response.isSuccess, 'Response should not be successful');
        Assert.areEqual(422, response.header.httpStatus, 'HTTP status should be 422');
        
        // Verify audit log was created
        List<ExternalServiceAuditLogger__c> auditLogs = [
            SELECT Status__c, PatientIDNumber__c, TenantID__c
            FROM ExternalServiceAuditLogger__c
        ];
        
        Assert.areEqual(1, auditLogs.size(), 'One audit log should be created');
        ExternalServiceAuditLogger__c log = auditLogs[0];
        Assert.areEqual('Failure', log.Status__c, 'Status should be Failure');
        Assert.areEqual('8003601234567894', log.PatientIDNumber__c, 'Patient ID should match request');
        Assert.areEqual('abc456', log.TenantID__c, 'Tenant ID should match');
    }
    
    /**
     * @description Test HPI-O validation with validation error
     */
    @IsTest
    static void testValidateHPIOValidationError() {
        // Setup invalid request (missing required fields)
        Map<String,Object> mapRequestHeader = new Map<String,Object>{
            HPIOServiceHandler.REQUEST_HEADER_TENANT_ID => 'abc789'
        };
        Map<String,Object> mapRequestBody = new Map<String,Object>();
        // Missing HPIO number and requestor HPIO
        
        Test.startTest();
        try {
            HIFacade.validateHPIO(mapRequestHeader, mapRequestBody);
            Assert.fail('Should have thrown HIServiceException');
        } catch (HIService.HIServiceException e) {
            Assert.isTrue(e.getMessage().contains('is required') || e.getMessage().contains('mandatory'), 'Exception should mention missing fields');
        }
        Test.stopTest();
    }

    // Helper methods for creating mock responses
    public static void createSuccessfulIHIResponse() {

        Map<String, String> headers = new Map<String, String> {
            'Content-Type' => 'application/json',
            'httpstatus' => '200',
            'x-correlation-id' => 'mock-correlation-123'
        };
        
        String responseBody = JSON.serialize(new Map<String, Object>{
            'ihiNumber' => '8003608666688114',
            'ihiStatus' => 'Active',
            'ihiRecordStatus' => 'Verified',
            'familyName' => 'Bowen',
            'givenName' => 'Kamobi',
            'dateOfBirth' => '1980-03-22',
            'sex' => 'M',
            'audit' => new Map<String, Object>{
                'operation' => 'POST /ihi/search',
                'productVersion' => '1.0',
                'messageId' => 'mock-msg-123'
            }
        });

        HttpMock.setResponse(200, responseBody, headers);

        Test.setMock(HttpCalloutMock.class, HttpMock.getInstance());
    }
    
    public static void createFailureIHIResponse() {

        Map<String, String> headers = new Map<String, String> {
            'Content-Type' => 'application/json',
            'httpstatus' => '422',
            'x-correlation-id' => 'mock-correlation-456'
        };
        
        String responseBody = JSON.serialize(new Map<String, Object>{
            'timestamp' => '2024-11-07T10:00:00Z',
            'statusCode' => 422,
            'errorReason' => 'Validation failed',
            'details' => new List<Map<String, Object>>{
                new Map<String, Object>{
                    'code' => '01474_BUSINESS_ERROR',
                    'message' => 'Invalid demographics'
                }
            }
        });

        HttpMock.setResponse(422, responseBody, headers);

        Test.setMock(HttpCalloutMock.class, HttpMock.getInstance());
    }
    
    public static void createSuccessfulHPIOResponse() {

        Map<String, String> headers = new Map<String, String> {
            'Content-Type' => 'application/json',
            'httpstatus' => '200',
            'x-correlation-id' => 'mock-correlation-hpio-123'
        };
        
        String responseBody = JSON.serialize(new Map<String, Object>{
            'hpioNumber' => '8003601234567894',
            'status' => 'A'
        });

        HttpMock.setResponse(200, responseBody, headers);

        Test.setMock(HttpCalloutMock.class, HttpMock.getInstance());
    }
    
    public static void createFailureHPIOResponse() {

        Map<String, String> headers = new Map<String, String> {
            'Content-Type' => 'application/json',
            'httpstatus' => '422',
            'x-correlation-id' => 'mock-correlation-hpio-456'
        };
        
        String responseBody = JSON.serialize(new Map<String, Object>{
            'timestamp' => '2025-07-03T23:45:19Z',
            'statusCode' => 422,
            'errorReason' => 'HPI-O Number must be 16 digits',
            'details' => new List<Map<String, Object>>{
                new Map<String, Object>{
                    'code' => '01675',
                    'message' => 'HPI-O Number must be 16 digits'
                }
            }
        });

        HttpMock.setResponse(422, responseBody, headers);

        Test.setMock(HttpCalloutMock.class, HttpMock.getInstance());
    }

    
    @IsTest
    static void testCalloutHIValidateSuccess() {
        Test.setMock(HttpCalloutMock.class, new HPIICalloutMock.RetiredSuccess());

        Test.startTest();
        HIService.ServiceResponse response=callHPIIFacadeValidate('8003621566684083', 'd7e8f9a0-b1c2-3d4e-5f6a-7b8c9d0e1f2g','8003614900029404','Crawford',null);
        Test.stopTest();

        Assert.isTrue(response.isSuccess, 'Response should be successful');
        HPIIServiceHandler.Response result= (HPIIServiceHandler.Response) response.hiSuccessResponse;
        Assert.areEqual('Crawford', result.familyName, 'HPII number not matching');
        Assert.areEqual('Retired', result.providerStatus, 'Status not computed properly');
        List<ExternalServiceAuditLogger__c> logs= [SELECT Status__c, PatientIDNumber__c, TenantID__c FROM ExternalServiceAuditLogger__c WHERE CorrelationID__c='mock-correlation-123'];
        System.Assert.areEqual(1, logs.size(), 'Audit log should be created');
        System.Assert.areEqual('8003614900029404', logs[0].PatientIDNumber__c, 'Patient Id not set');
    }

    @IsTest
    static void testCalloutHIValidateFail() {
        Test.setMock(HttpCalloutMock.class, new HPIICalloutMock.InvalidStateSuccess());

        Test.startTest();
        try{
            callHPIIFacadeValidate('8003621566684083', 'd7e8f9a0-b1c2-3d4e-5f6a-7b8c9d0e1f2g','8003614900029404','Crawford',null);
            Assert.Fail('Exception should be thrown');
        }
        catch(Exception e){
            Assert.isTrue(e instanceof HIService.HIServiceException, 'Exception should be HIService.HIServiceException. Instead it is: '+e.getMessage()+'\n'+e.getStackTraceString());
            Assert.isTrue(e.getMessage().contains(System.Label.ErrorInvalidHPIIServiceResponseStatus), 'Exception should have the message: '+ System.Label.ErrorInvalidHPIIServiceResponseStatus);
        }
        Test.stopTest();
    }

    /**
     * @description Temporary method to call the HIFacade.validateHPII Apex class method from Anon Apex and will be removed later
     * @param hpioNumber HPIO number
     * @param tenantId Tenant ID
     * @param hpiiNumber HPII number
     * @param familyName Family name
     * @param registrationId Registration ID 
     * @return HIService.ServiceResponse response from HIFacade.validateHPII
     */
    private static HIService.ServiceResponse callHPIIFacadeValidate(String hpio, String tenantId, String hpiiNumber, String familyName, String registrationId) {
        //set the headers
        Map<String,Object> mapRequestHeader= new Map<String,Object>{
            HPIIServiceHandler.REQUEST_HEADER_HPIO => hpio,
            HPIIServiceHandler.REQUEST_HEADER_TENANT_ID => tenantId
        };
        //set the body
        Map<String,Object> mapRequestBody= new Map<String,Object>{
            HPIIServiceHandler.REQUEST_ATTRIBUTE_HPII_NUMBER => hpiiNumber,
            HPIIServiceHandler.REQUEST_ATTRIBUTE_FAMILY_NAME => familyName,
            HPIIServiceHandler.REQUEST_ATTRIBUTE_REGISTRATION_ID => registrationId
        };
        return HIFacade.findHPII(mapRequestHeader,mapRequestBody);
    }
}