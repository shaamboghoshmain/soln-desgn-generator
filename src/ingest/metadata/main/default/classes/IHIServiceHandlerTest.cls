/**
 * @description Test class for IHIServiceHandler
 * @group HI Service Integration
 * @see IHIServiceHandler
 */
@IsTest
private class IHIServiceHandlerTest {
    
    @IsTest
    static void testValidateValidRequestWithIHI() {
        IHIServiceHandler handler = new IHIServiceHandler();
        HIService.ServiceRequest request = createIHIRequest('8003608666688114', 'test-tenant-123', '8003628233288784', 'Bowen', 'Kamobi', '1980-03-22', 'male', null, null, null);

        Test.startTest();
        try {
            handler.validate(request);
            Assert.isTrue(true, 'Valid request with IHI should not throw exception');
        } catch (Exception e) {
            Assert.fail('Valid request should not throw exception: ' + e.getMessage());
        }
        Test.stopTest();
    }
    
    @IsTest
    static void testValidateValidRequestWithMedicare() {
        IHIServiceHandler handler = new IHIServiceHandler();
        HIService.ServiceRequest request = createIHIRequest(null, 'test-tenant-123', '8003628233288784', 'Heller', 'Augustus', '1996-02-28', 'male', '5950165651', '1', null);

        Test.startTest();
        try {
            handler.validate(request);
            Assert.isTrue(true, 'Valid request with Medicare should not throw exception');
        } catch (Exception e) {
            Assert.fail('Valid request should not throw exception: ' + e.getMessage());
        }
        Test.stopTest();
    }
    
    @IsTest
    static void testValidateValidRequestWithDVA() {
        IHIServiceHandler handler = new IHIServiceHandler();
        HIService.ServiceRequest request = createIHIRequest(null, 'test-tenant-123', '8003628233288784', 'Sambrano', 'Ericka', '1956-04-07', 'female', null, null, 'NX246895');

        Test.startTest();
        try {
            handler.validate(request);
            Assert.isTrue(true, 'Valid request with DVA should not throw exception');
        } catch (Exception e) {
            Assert.fail('Valid request should not throw exception: ' + e.getMessage());
        }
        Test.stopTest();
    }
    
    @IsTest
    static void testValidateLongFamilyName() {
        IHIServiceHandler handler = new IHIServiceHandler();
        HIService.ServiceRequest request = createIHIRequest('8003608666688114', 'test-tenant-123', '8003628233288784', 'ThisIsAVeryLongFamilyNameThatExceedsTheMaximumLengthAllowedByTheSystem', null, '1980-03-22', 'male', null, null, null);

        Test.startTest();
        try {
            handler.validate(request);
            Assert.fail('Should throw exception for family name exceeding 40 characters');
        } catch (HIService.HIServiceException e) {
            Assert.isTrue(e.getMessage().contains('Family Name') && e.getMessage().contains('40'), 
                'Exception should mention Family Name and 40 character limit');
        }
        Test.stopTest();
    }
    
    @IsTest
    static void testValidateLongGivenName() {
        IHIServiceHandler handler = new IHIServiceHandler();
        HIService.ServiceRequest request = createIHIRequest('8003608666688114', 'test-tenant-123', '8003628233288784', 'Bowen', 'ThisIsAVeryLongGivenNameThatExceedsTheMaximumLengthAllowedByTheSystem', '1980-03-22', 'male', null, null, null);

        Test.startTest();
        try {
            handler.validate(request);
            Assert.fail('Should throw exception for given name exceeding 40 characters');
        } catch (HIService.HIServiceException e) {
            Assert.isTrue(e.getMessage().contains('Given Name') && e.getMessage().contains('40'), 
                'Exception should mention Given Name and 40 character limit');
        }
        Test.stopTest();
    }
    
    @IsTest
    static void testValidateInvalidDateFormat() {
        IHIServiceHandler handler = new IHIServiceHandler();
        HIService.ServiceRequest request = createIHIRequest('8003608666688114', 'test-tenant-123', '8003628233288784', 'Bowen', 'Kamobi', '22/03/1980', 'male', null, null, null);
        
        Test.startTest();
        try {
            handler.validate(request);
            Assert.fail('Should throw exception for invalid date format');
        } catch (HIService.HIServiceException e) {
            Assert.isTrue(e.getMessage().contains('YYYY-MM-DD'), 
                'Exception should mention date format YYYY-MM-DD');
        }
        Test.stopTest();
    }
    
    @IsTest
    static void testValidateInvalidSex() {
        IHIServiceHandler handler = new IHIServiceHandler();
        HIService.ServiceRequest request = createIHIRequest('8003608666688114', 'test-tenant-123', '8003628233288784', 'Bowen', 'Kamobi', '1980-03-22', 'invalid', null, null, null);
        
        Test.startTest();
        try {
            handler.validate(request);
            Assert.fail('Should throw exception for invalid sex value');
        } catch (HIService.HIServiceException e) {
            Assert.isTrue(e.getMessage().contains('male') || e.getMessage().contains('female'), 
                'Exception should mention valid sex values');
        }
        Test.stopTest();
    }
    
    @IsTest
    static void testValidateInvalidHPIONumber() {
        IHIServiceHandler handler = new IHIServiceHandler();
        HIService.ServiceRequest request = createIHIRequest('8003608666688114', 'test-tenant-123', '8003628233288781', 'Bowen', 'Kamobi', '1980-03-22', 'male', null, null, null);
        
        Test.startTest();
        try {
            handler.validate(request);
            Assert.fail('Should throw exception for invalid HPIO number');
        } catch (HIService.HIServiceException e) {
            Assert.isTrue(e.getMessage().contains('Invalid HPIO'), 
                'Exception should mention invalid HPIO');
        }
        Test.stopTest();
    }
    
    @IsTest
    static void testValidateInvalidIHINumber() {
        IHIServiceHandler handler = new IHIServiceHandler();
        HIService.ServiceRequest request = createIHIRequest('8003608666688115', 'test-tenant-123', '8003628233288784', 'Bowen', 'Kamobi', '1980-03-22', 'male', null, null, null);
        
        Test.startTest();
        try {
            handler.validate(request);
            Assert.fail('Should throw exception for invalid IHI number');
        } catch (HIService.HIServiceException e) {
            Assert.isTrue(e.getMessage().contains('Invalid IHI'), 
                'Exception should mention invalid IHI');
        }
        Test.stopTest();
    }
    
    @IsTest
    static void testBuildPayloadWithIHI() {
        IHIServiceHandler handler = new IHIServiceHandler();
        HIService.ServiceRequest request = createIHIRequest('8003608666688114', 'test-tenant-123', '8003628233288784', 'Bowen', 'Kamobi', '1980-03-22', 'male', null, null, null);
        
        Test.startTest();
        String payload = handler.buildPayload(request);
        Test.stopTest();
        
        Assert.isNotNull(payload, 'Payload should not be null');
        Assert.isTrue(payload.contains('"ihiNumber":"8003608666688114"'), 'Payload should contain IHI number');
        Assert.isTrue(payload.contains('"familyName":"Bowen"'), 'Payload should contain family name');
        Assert.isTrue(payload.contains('"givenName":"Kamobi"'), 'Payload should contain given name');
        Assert.isTrue(payload.contains('"dateOfBirth":"1980-03-22"'), 'Payload should contain date of birth');
        Assert.isTrue(payload.contains('"sex":"M"'), 'Payload should contain converted sex code');
    }
    
    @IsTest
    static void testBuildPayloadWithMedicare() {
        IHIServiceHandler handler = new IHIServiceHandler();
        HIService.ServiceRequest request = createIHIRequest(null, 'test-tenant-123', '8003628233288784', 'Heller', 'Augustus', '1996-02-28', 'male', '5950165651', '1', null);

        Test.startTest();
        String payload = handler.buildPayload(request);
        Test.stopTest();
        
        Assert.isNotNull(payload, 'Payload should not be null');
        Assert.isTrue(payload.contains('"medicareCardNumber":"5950165651"'), 'Payload should contain Medicare card number');
        Assert.isTrue(payload.contains('"medicareIRN":"1"'), 'Payload should contain Medicare IRN');
        Assert.isTrue(payload.contains('"familyName":"Heller"'), 'Payload should contain family name');
        Assert.isTrue(payload.contains('"givenName":"Augustus"'), 'Payload should contain given name');
        Assert.isTrue(payload.contains('"dateOfBirth":"1996-02-28"'), 'Payload should contain date of birth');
        Assert.isTrue(payload.contains('"sex":"M"'), 'Payload should contain converted sex code');
    }
    
    @IsTest
    static void testBuildPayloadWithDVA() {
        IHIServiceHandler handler = new IHIServiceHandler();
        HIService.ServiceRequest request = createIHIRequest(null, 'test-tenant-123', '8003628233288784', 'Sambrano', 'Ericka', '1956-04-07', 'female', null, null, 'NX246895');
        
        Test.startTest();
        String payload = handler.buildPayload(request);
        Test.stopTest();
        
        Assert.isNotNull(payload, 'Payload should not be null');
        Assert.isTrue(payload.contains('"dvaFileNumber":"NX246895"'), 'Payload should contain DVA file number');
        Assert.isTrue(payload.contains('"familyName":"Sambrano"'), 'Payload should contain family name');
        Assert.isTrue(payload.contains('"givenName":"Ericka"'), 'Payload should contain given name');
        Assert.isTrue(payload.contains('"dateOfBirth":"1956-04-07"'), 'Payload should contain date of birth');
        Assert.isTrue(payload.contains('"sex":"F"'), 'Payload should contain converted sex code for female');
    }
    
    @IsTest
    static void testProcessResponseSuccess() {
        IHIServiceHandler handler = new IHIServiceHandler();
        
        // Mock success response
        String successBody = '{"ihiNumber":"8003608666688114","medicareCardNumber":"5950165651",' +
            '"medicareIRN":"1","familyName":"HELLER","givenName":"AUGUSTUS",' +
            '"dateOfBirth":"1996-02-28","sex":"M","ihiRecordStatus":"Verified",' +
            '"ihiStatus":"Active","audit":{"operation":"ConsumerSearchIHI",' +
            '"productVersion":"1.0","messageId":"urn:uuid:15cd2c7d-00b2-40dc-a3bd-65556c194f9e"}}';
        
        HttpResponse mockResponse = createMockResponse(200, successBody);

        Test.startTest();
        HIService.ServiceResponse result = handler.processResponse(mockResponse);
        Test.stopTest();
        
        Assert.isTrue(result.isSuccess, 'Response should be successful');
        Assert.isNotNull(result.hiSuccessResponse, 'Success response should not be null');
        IHIServiceHandler.SuccessResponse successResponse=(IHIServiceHandler.SuccessResponse)result.hiSuccessResponse;
        Assert.isNull(result.failureResponse, 'Failure response should be null');
        Assert.areEqual(200, result.header.httpStatus, 'HTTP status should be 200');
        Assert.areEqual('8003608666688114', successResponse.ihiNumber, 'IHI number should match');
        Assert.areEqual('HELLER', successResponse.familyName, 'Family name should match');
        Assert.areEqual('Verified', successResponse.ihiRecordStatus, 'IHI record status should match');
        Assert.isNotNull(successResponse.audit, 'Audit info should not be null');
        Assert.areEqual('ConsumerSearchIHI', successResponse.audit.operation, 'Audit operation should match');
    }
    
    @IsTest
    static void testProcessResponseFailure() {
        IHIServiceHandler handler = new IHIServiceHandler();
        
        // Mock failure response
        String failureBody = '{"timestamp":"2025-11-05T09:06:49Z","statusCode":422,' +
            '"errorReason":"BUSINESS ERROR Please contact Help Desk to resolve the unknown error",' +
            '"details":[{"code":"01474_BUSINESS_ERROR",' +
            '"message":"BUSINESS ERROR Please contact Help Desk to resolve the unknown error"}]}';
        
        HttpResponse mockResponse = createMockResponse(422, failureBody);
        
        Test.startTest();
        HIService.ServiceResponse result = handler.processResponse(mockResponse);
        Test.stopTest();
        
        Assert.isFalse(result.isSuccess, 'Response should not be successful');
        Assert.isNull(result.hiSuccessResponse, 'Success response should be null');
        Assert.isNotNull(result.failureResponse, 'Failure response should not be null');
        Assert.areEqual(422, result.header.httpStatus, 'HTTP status should be 422');
        Assert.areEqual(422, result.failureResponse.statusCode, 'Failure status code should be 422');
        Assert.areEqual('BUSINESS ERROR Please contact Help Desk to resolve the unknown error', 
            result.failureResponse.errorReason, 'Error reason should match');
        Assert.isNotNull(result.failureResponse.details, 'Failure details should not be null');
        Assert.areEqual(1, result.failureResponse.details.size(), 'Should have 1 error detail');
        Assert.areEqual('01474_BUSINESS_ERROR', result.failureResponse.details[0].code, 'Error code should match');
    }
    
    
    @IsTest
    static void testConvertSexToHICode() {
        IHIServiceHandler handler = new IHIServiceHandler();
        
        Test.startTest();
        // Test all valid sex values
        String male = handler.convertSexToHICode('male');
        String female = handler.convertSexToHICode('female');
        String other = handler.convertSexToHICode('other');
        String unknown = handler.convertSexToHICode('unknown');
        
        // Test case insensitivity
        String maleUpper = handler.convertSexToHICode('MALE');
        String femaleMixed = handler.convertSexToHICode('Female');
        
        // Test null and blank
        String nullValue = handler.convertSexToHICode(null);
        String blankValue = handler.convertSexToHICode('');
        String invalidValue = handler.convertSexToHICode('invalid');
        Test.stopTest();
        
        Assert.areEqual('M', male, 'male should convert to M');
        Assert.areEqual('F', female, 'female should convert to F');
        Assert.areEqual('I', other, 'other should convert to I');
        Assert.areEqual('N', unknown, 'unknown should convert to N');
        Assert.areEqual('M', maleUpper, 'MALE should convert to M (case insensitive)');
        Assert.areEqual('F', femaleMixed, 'Female should convert to F (case insensitive)');
        Assert.isNull(nullValue, 'null should return null');
        Assert.isNull(blankValue, 'blank should return null');
        Assert.isNull(invalidValue, 'invalid value should return null');
    }
    
    public static HIService.ServiceRequest createIHIRequest(String ihiNumber, String tenantId, String hpio, String familyName, String givenName, String dob, String sex, String medicareNumber, String medicareIRN, String fileNumber) {
        HIService.ServiceRequest request=new HIService.ServiceRequest();
        request.mapRequestHeader=new Map<String,Object>{
            IHIServiceHandler.REQUEST_HEADER_HPIO => hpio,
            IHIServiceHandler.REQUEST_HEADER_TENANT_ID => tenantId
        };

        request.mapRequestBody=new Map<String,Object>{
            IHIServiceHandler.REQUEST_ATTRIBUTE_FAMILY_NAME => familyName,
            IHIServiceHandler.REQUEST_ATTRIBUTE_DOB => dob,
            IHIServiceHandler.REQUEST_ATTRIBUTE_SEX => sex
        };

        if(givenName != null) {
            request.mapRequestBody.put(IHIServiceHandler.REQUEST_ATTRIBUTE_GIVEN_NAME, givenName);
        }

        if(ihiNumber != null) {
            request.mapRequestBody.put(IHIServiceHandler.REQUEST_ATTRIBUTE_IHI_NUMBER, ihiNumber);
        }

        if(medicareNumber != null && medicareIRN != null) {
            request.mapRequestBody.put(IHIServiceHandler.REQUEST_ATTRIBUTE_MEDICARE_NUMBER, medicareNumber);
            request.mapRequestBody.put(IHIServiceHandler.REQUEST_ATTRIBUTE_MEDICARE_IRN, medicareIRN);
        }

        if(fileNumber != null) {
            request.mapRequestBody.put(IHIServiceHandler.REQUEST_ATTRIBUTE_FILE_NUMBER, fileNumber);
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