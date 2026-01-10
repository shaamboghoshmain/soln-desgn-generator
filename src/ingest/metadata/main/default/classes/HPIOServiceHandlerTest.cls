/**
 * @description Test class for HPIOServiceHandler
 * 
 *              NOTE: Tests use the same HPI-O number for both body (hpioNumber) and 
 *              header (hpio) parameters, as this represents the identifier manually 
 *              entered by the user in the LWC form.
 * 
 * @group HI Service Integration
 * @see HPIOServiceHandler
 */
@IsTest
private class HPIOServiceHandlerTest {
    
    // Test data constants
    private static final String VALID_HPIO_NUMBER = '8003601234567894';
    private static final String VALID_HPIO_NUMBER_ALT = '8003628233288784'; // Alternative valid HPIO for mismatch testing
    private static final String INVALID_HPIO_NUMBER = '8003601234567891'; // Invalid - fails Luhn check
    private static final String INVALID_HPIO_NUMBER_ALT = '8003628233288781'; // Alternative invalid HPIO
    private static final String TEST_TENANT_ID = 'abc123';
    
    @IsTest
    static void testValidateValidRequest() {
        HPIOServiceHandler handler = new HPIOServiceHandler();
        // Same HPIO value used for both body and header (as entered in LWC)
        HIService.ServiceRequest request = createHPIORequest(VALID_HPIO_NUMBER, TEST_TENANT_ID, VALID_HPIO_NUMBER);
        
        Test.startTest();
        try {
            handler.validate(request);
            Assert.isTrue(true, 'Valid request should not throw exception');
        } catch (Exception e) {
            Assert.fail('Valid request should not throw exception: ' + e.getMessage());
        }
        Test.stopTest();
    }
    
    @IsTest
    static void testValidateMissingHPIONumber() {
        HPIOServiceHandler handler = new HPIOServiceHandler();
        // Testing missing HPIO in body, but header HPIO would be valid if body was present
        HIService.ServiceRequest request = createHPIORequest(null, TEST_TENANT_ID, VALID_HPIO_NUMBER);
        
        Test.startTest();
        try {
            handler.validate(request);
            Assert.fail('Should throw exception for missing HPIO Number');
        } catch (HIService.HIServiceException e) {
            Assert.isTrue(e.getMessage().contains('is required') || e.getMessage().contains('mandatory'), 
                'Exception should mention missing HPIO Number');
        }
        Test.stopTest();
    }
    
    @IsTest
    static void testValidateInvalidHPIONumber() {
        HPIOServiceHandler handler = new HPIOServiceHandler();
        // Testing invalid HPIO (fails Luhn check) - same value in both body and header
        HIService.ServiceRequest request = createHPIORequest(INVALID_HPIO_NUMBER, TEST_TENANT_ID, INVALID_HPIO_NUMBER);

        Test.startTest();
        try {
            handler.validate(request);
            Assert.fail('Should throw exception for invalid HPIO Number');
        } catch (HIService.HIServiceException e) {
            Assert.isTrue(e.getMessage().contains('Invalid HPI-O Number'), 
                'Exception should mention invalid HPI-O Number');
        }
        Test.stopTest();
    }
    
    @IsTest
    static void testValidateMissingTenantId() {
        HPIOServiceHandler handler = new HPIOServiceHandler();
        // Same HPIO value used for both body and header
        HIService.ServiceRequest request = createHPIORequest(VALID_HPIO_NUMBER, null, VALID_HPIO_NUMBER);
        
        Test.startTest();
        try {
            handler.validate(request);
            Assert.fail('Should throw exception for missing Tenant ID');
        } catch (HIService.HIServiceException e) {
            Assert.isTrue(e.getMessage().contains('is required') || e.getMessage().contains('mandatory'), 
                'Exception should mention missing Tenant ID');
        }
        Test.stopTest();
    }
    
    @IsTest
    static void testValidateMissingRequestorHPIONumber() {
        HPIOServiceHandler handler = new HPIOServiceHandler();
        // Testing missing HPIO in header (body has valid HPIO)
        HIService.ServiceRequest request = createHPIORequest(VALID_HPIO_NUMBER, TEST_TENANT_ID, null);
        
        Test.startTest();
        try {
            handler.validate(request);
            Assert.fail('Should throw exception for missing Requestor HPI-O Number');
        } catch (HIService.HIServiceException e) {
            Assert.isTrue(e.getMessage().contains('is required') || e.getMessage().contains('mandatory'), 
                'Exception should mention missing Requestor HPI-O Number');
        }
        Test.stopTest();
    }
    
    @IsTest
    static void testValidateInvalidRequestorHPIONumber() {
        HPIOServiceHandler handler = new HPIOServiceHandler();
        // Testing invalid HPIO (fails Luhn check) - same value in both body and header
        HIService.ServiceRequest request = createHPIORequest(INVALID_HPIO_NUMBER_ALT, TEST_TENANT_ID, INVALID_HPIO_NUMBER_ALT);
        
        Test.startTest();
        try {
            handler.validate(request);
            Assert.fail('Should throw exception for invalid HPI-O Number');
        } catch (HIService.HIServiceException e) {
            Assert.isTrue(e.getMessage().contains('Invalid HPI-O Number'), 
                'Exception should mention invalid HPI-O Number');
        }
        Test.stopTest();
    }
    
    @IsTest
    static void testValidateMismatchedHPIONumbers() {
        HPIOServiceHandler handler = new HPIOServiceHandler();
        // Testing mismatched HPIO values - body has one valid HPIO, header has a different valid HPIO
        // Both are valid HPIOs individually, but they should match
        HIService.ServiceRequest request = createHPIORequest(VALID_HPIO_NUMBER, TEST_TENANT_ID, VALID_HPIO_NUMBER_ALT);
        
        Test.startTest();
        try {
            handler.validate(request);
            Assert.fail('Should throw exception when HPIO in body does not match HPIO in header');
        } catch (HIService.HIServiceException e) {
            Assert.isTrue(e.getMessage().contains('Invalid HPI-O Number'), 
                'Exception should mention invalid HPI-O Number');
        }
        Test.stopTest();
    }
    
    @IsTest
    static void testBuildPayload() {
        HPIOServiceHandler handler = new HPIOServiceHandler();
        // Same HPIO value used for both body and header
        HIService.ServiceRequest request = createHPIORequest(VALID_HPIO_NUMBER, TEST_TENANT_ID, VALID_HPIO_NUMBER);
        
        Test.startTest();
        String payload = handler.buildPayload(request);
        Test.stopTest();
        
        Assert.isNotNull(payload, 'Payload should not be null');
        Assert.isTrue(payload.contains('"hpioNumber":"' + VALID_HPIO_NUMBER + '"'), 
            'Payload should contain HPIO number');
    }
    
    @IsTest
    static void testBuildHeaders() {
        HPIOServiceHandler handler = new HPIOServiceHandler();
        // Same HPIO value used for both body and header
        HIService.ServiceRequest request = createHPIORequest(VALID_HPIO_NUMBER, TEST_TENANT_ID, VALID_HPIO_NUMBER);
        
        ServicesSettings__mdt setting = new ServicesSettings__mdt(
            ProductName__c = 'SFHC',
            ProductVersion__c = '1.7',
            VendorId__c = 'TEL00001'
        );
        
        Test.startTest();
        Map<String, String> headers = handler.buildHeaders(request, setting);
        Test.stopTest();
        
        Assert.isNotNull(headers, 'Headers should not be null');
        Assert.areEqual(VALID_HPIO_NUMBER, headers.get('hpio'), 
            'hpio header should match the HPIO entered in LWC');
        Assert.areEqual(TEST_TENANT_ID, headers.get('x-tenant-id'), 
            'x-tenant-id should match');
    }
    
    @IsTest
    static void testProcessResponseSuccess() {
        HPIOServiceHandler handler = new HPIOServiceHandler();
        
        // Mock success response
        String successBody = '{"hpioNumber":"' + VALID_HPIO_NUMBER + '","status":"A"}';
        
        HttpResponse mockResponse = createMockResponse(200, successBody);
        
        Test.startTest();
        HIService.ServiceResponse result = handler.processResponse(mockResponse);
        Test.stopTest();
        
        Assert.isTrue(result.isSuccess, 'Response should be successful');
        Assert.isNotNull(result.hiSuccessResponse, 'Success response should not be null');
        Assert.isNull(result.failureResponse, 'Failure response should be null');
        Assert.areEqual(200, result.header.httpStatus, 'HTTP status should be 200');
        
        HPIOServiceHandler.Response hpioResponse = (HPIOServiceHandler.Response) result.hiSuccessResponse;
        Assert.areEqual(VALID_HPIO_NUMBER, hpioResponse.hpioNumber, 
            'HPIO number should match');
        Assert.areEqual('A', hpioResponse.status, 
            'Status should be A (Active)');
        Assert.areEqual('test-correlation-123', result.header.xCorrelationId, 
            'Correlation ID should match');
    }
    
    @IsTest
    static void testProcessResponseFailure() {
        HPIOServiceHandler handler = new HPIOServiceHandler();
        
        // Mock failure response
        String failureBody = '{"timestamp":"2025-07-03T23:45:19Z","statusCode":422,' +
            '"errorReason":"HPI-O Number must be 16 digits",' +
            '"details":[{"code":"01675",' +
            '"message":"HPI-O Number must be 16 digits"}]}';
        
        HttpResponse mockResponse = createMockResponse(422, failureBody);
        
        Test.startTest();
        HIService.ServiceResponse result = handler.processResponse(mockResponse);
        Test.stopTest();
        
        Assert.isFalse(result.isSuccess, 'Response should not be successful');
        Assert.isNull(result.hiSuccessResponse, 'Success response should be null');
        Assert.isNotNull(result.failureResponse, 'Failure response should not be null');
        Assert.areEqual(422, result.header.httpStatus, 'HTTP status should be 422');
        Assert.areEqual(422, result.failureResponse.statusCode, 
            'Failure status code should be 422');
        Assert.areEqual('HPI-O Number must be 16 digits', 
            result.failureResponse.errorReason, 'Error reason should match');
        Assert.isNotNull(result.failureResponse.details, 
            'Failure details should not be null');
        Assert.areEqual(1, result.failureResponse.details.size(), 
            'Should have 1 error detail');
        Assert.areEqual('01675', result.failureResponse.details[0].code, 
            'Error code should match');
    }
    
    @IsTest
    static void testGetNamedCredentialSuffix() {
        HPIOServiceHandler handler = new HPIOServiceHandler();
        
        Test.startTest();
        String suffix = handler.getNamedCredentialSuffix();
        Test.stopTest();
        
        Assert.areEqual('/hpio/validate', suffix, 
            'Named credential suffix should be /hpio/validate');
    }
    
    @IsTest
    static void testCreateAuditLogDataSuccessResponse() {
        // Setup request - Same HPIO value used for both body and header (as entered in LWC)
        HIService.ServiceRequest request = createHPIORequest(VALID_HPIO_NUMBER, TEST_TENANT_ID, VALID_HPIO_NUMBER);
        
        String successBody = '{"hpioNumber":"' + VALID_HPIO_NUMBER + '","status":"A"}';

        // Create mock HttpResponse for successful response
        HttpResponse mockResponse = createMockResponse(200, successBody);
        
        // Create ServiceResponse using proper constructor
        HIService.ServiceResponse response = new HIService.ServiceResponse(mockResponse);
        
        // Add the HPIO-specific response data
        response.hiSuccessResponse = (HPIOServiceHandler.Response) JSON.deserialize(mockResponse.getBody(), HPIOServiceHandler.Response.class);
        
        // Setup settings
        ServicesSettings__mdt settings = new ServicesSettings__mdt(
            ProductVersion__c = '1.7',
            CSPNumber__c = 'CSP123'
        );
        
        HPIOServiceHandler handler = new HPIOServiceHandler();
        
        Test.startTest();
        ExternalServiceLoggerController.AuditLogData auditData = handler.createAuditLogData(request, response, settings);
        Test.stopTest();
        
        // Verify audit data
        Assert.areEqual('POST /hpio/validate', auditData.operationName, 
            'Operation name should be POST /hpio/validate');
        Assert.areEqual(VALID_HPIO_NUMBER, auditData.patientIdNumber, 
            'Patient ID should match HPIO number from body');
        Assert.areEqual('A', auditData.idNumberStatus, 
            'ID number status should be A (Active)');
        Assert.areEqual(VALID_HPIO_NUMBER, auditData.requestorOrganisationId, 
            'Requestor org ID should match HPIO from header (same as body)');
        Assert.areEqual(TEST_TENANT_ID, auditData.tenantId, 
            'Tenant ID should match');
    }
    
    @IsTest
    static void testCreateAuditLogDataFailureResponse() {
        // Setup request - Same HPIO value used for both body and header
        HIService.ServiceRequest request = createHPIORequest(VALID_HPIO_NUMBER, TEST_TENANT_ID, VALID_HPIO_NUMBER);
        
        String failureBody = '{"timestamp":"2025-07-03T23:45:19Z","statusCode":422,' +
            '"errorReason":"HPI-O Number must be 16 digits",' +
            '"details":[{"code":"01675","message":"HPI-O Number must be 16 digits"}]}';

        // Create mock HttpResponse for failure response
        HttpResponse mockResponse = createMockResponse(422, failureBody);
        
        // Create ServiceResponse using proper constructor
        HIService.ServiceResponse response = new HIService.ServiceResponse(mockResponse);
        
        // Setup settings
        ServicesSettings__mdt settings = new ServicesSettings__mdt(
            ProductVersion__c = '1.7',
            CSPNumber__c = 'CSP123'
        );
        
        HPIOServiceHandler handler = new HPIOServiceHandler();
        
        Test.startTest();
        ExternalServiceLoggerController.AuditLogData auditData = handler.createAuditLogData(request, response, settings);
        Test.stopTest();
        
        // Verify audit data
        Assert.areEqual('POST /hpio/validate', auditData.operationName, 
            'Operation name should be POST /hpio/validate');
        Assert.areEqual(VALID_HPIO_NUMBER, auditData.patientIdNumber, 
            'Patient ID should match HPIO number from body');
        Assert.areEqual(null, auditData.idNumberStatus, 
            'ID number status should be null as response is failure');
        Assert.areEqual(VALID_HPIO_NUMBER, auditData.requestorOrganisationId, 
            'Requestor org ID should match HPIO from header (same as body)');
        Assert.areEqual(TEST_TENANT_ID, auditData.tenantId, 
            'Tenant ID should match');
    }
    
    @IsTest
    static void testCreateAuditLogDataNullResponse() {
        // Setup request - Same HPIO value used for both body and header
        HIService.ServiceRequest request = createHPIORequest(VALID_HPIO_NUMBER, TEST_TENANT_ID, VALID_HPIO_NUMBER);
        
        // Setup settings
        ServicesSettings__mdt settings = new ServicesSettings__mdt(
            ProductVersion__c = '1.7',
            CSPNumber__c = 'CSP123'
        );
        
        HPIOServiceHandler handler = new HPIOServiceHandler();
        
        Test.startTest();
        ExternalServiceLoggerController.AuditLogData auditData = handler.createAuditLogData(request, null, settings);
        Test.stopTest();
        
        // Verify audit data
        Assert.areEqual('POST /hpio/validate', auditData.operationName, 
            'Operation name should be POST /hpio/validate');
        Assert.areEqual(VALID_HPIO_NUMBER, auditData.patientIdNumber, 
            'Patient ID should match HPIO number from body');
        Assert.areEqual(null, auditData.idNumberStatus, 
            'ID number status should be null as response is null');
        Assert.areEqual(VALID_HPIO_NUMBER, auditData.requestorOrganisationId, 
            'Requestor org ID should match HPIO from header (same as body)');
    }

    /**
     * @description Helper method to create test HPIO requests.
     *              In normal usage, hpioNumber and requestorHPIONumber should be the SAME value
     *              (the HPI-O entered in the LWC form). They are separate parameters here only
     *              to allow testing edge cases like missing or mismatched values.
     * 
     * @param hpioNumber The HPIO number for the request body (normally same as requestorHPIONumber)
     * @param tenantId The tenant ID for the request header
     * @param requestorHPIONumber The HPIO number for the request header (normally same as hpioNumber)
     * @return HIService.ServiceRequest The configured test request
     */
    public static HIService.ServiceRequest createHPIORequest(String hpioNumber, String tenantId, String requestorHPIONumber) {
        //create a new service request
        HIService.ServiceRequest request = new HIService.ServiceRequest();
        //create a new map for the header
        request.mapRequestHeader = new Map<String,Object>();
        //add the requestor HPIONumber to the header if it is not null
        if(requestorHPIONumber != null) {
            request.mapRequestHeader.put(HPIOServiceHandler.REQUEST_HEADER_HPIO, requestorHPIONumber);
        }
        //add the tenant ID to the header if it is not null
        if(tenantId != null) {
            request.mapRequestHeader.put(HPIOServiceHandler.REQUEST_HEADER_TENANT_ID, tenantId);
        }
        //create a new map for the body
        request.mapRequestBody = new Map<String,Object>();
        //add the HPIONumber to the body if it is not null
        if(hpioNumber != null) {
            request.mapRequestBody.put(HPIOServiceHandler.REQUEST_ATTRIBUTE_HPIO_NUMBER, hpioNumber);
        }
        return request;
    }

    public static HttpResponse createMockResponse(Integer statusCode, String body) {
        HttpResponse response = new HttpResponse();
        response.setStatusCode(statusCode);
        response.setHeader(HIServiceHandler.RESPONSE_HEADER_HTTP_STATUS, statusCode.toString());
        response.setHeader(HIServiceHandler.REQUEST_HEADER_CONTENT_TYPE, 'application/json');
        response.setHeader('x-correlation-id', 'test-correlation-123');
        response.setBody(body);
        return response;
    }
}