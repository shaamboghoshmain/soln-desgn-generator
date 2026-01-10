/**
 * @description Test class for HPIIServiceHandler
 * @group HI Service Integration
 * @see HPIIServiceHandler
 */
@IsTest
private class HPIIServiceHandlerTest {
    
    @IsTest
    static void testCalloutHIValidateRetired() {
        HIService.ServiceRequest request=HPIICalloutMock.getSuccessRequest();

        Test.setMock(HttpCalloutMock.class, new HPIICalloutMock.RetiredSuccess());

        Test.startTest();
        HIService.ServiceResponse response= new HIService().calloutHI(request);
        Test.stopTest();

        Assert.isTrue(response.isSuccess, 'Response should be successful');
        HPIIServiceHandler.Response result= (HPIIServiceHandler.Response)response.hiSuccessResponse;
        Assert.areEqual('Crawford', result.familyName, 'HPII number not matching');
        Assert.areEqual('Retired', result.providerStatus, 'Status not computed properly');
        List<ExternalServiceAuditLogger__c> logs= [SELECT Status__c, PatientIDNumber__c, TenantID__c FROM ExternalServiceAuditLogger__c WHERE CorrelationID__c='mock-correlation-123'];
        System.Assert.areEqual(1, logs.size(), 'Audit log should be created');
        System.Assert.areEqual('8003614900029404', logs[0].PatientIDNumber__c, 'Patient Id not set');
    }

    @IsTest
    static void testCalloutHIValidateDeactivated() {
        HIService.ServiceRequest request=HPIICalloutMock.getSuccessRequest();

        Test.setMock(HttpCalloutMock.class, new HPIICalloutMock.DeactivatedSuccess());

        Test.startTest();
        HIService.ServiceResponse response= new HIService().calloutHI(request);
        Test.stopTest();

        Assert.isTrue(response.isSuccess, 'Response should be successful');
        HPIIServiceHandler.Response result= (HPIIServiceHandler.Response)response.hiSuccessResponse;
        Assert.areEqual('Crawford', result.familyName, 'HPII number not matching');
        Assert.areEqual('Deactivated', result.providerStatus, 'Status not computed properly');
        Assert.areEqual('TES0000000012', result.registrationId, 'Registration Id mismatch');
        Assert.areEqual('something', result.givenName, 'Given name mismatch');
        Assert.isTrue(result.onlyNameIndicator, 'Only name indicator not set');
        List<ExternalServiceAuditLogger__c> logs= [SELECT Status__c, PatientIDNumber__c, TenantID__c FROM ExternalServiceAuditLogger__c WHERE CorrelationID__c='mock-correlation-123'];
        System.Assert.areEqual(1, logs.size(), 'Audit log should be created');
        System.Assert.areEqual('8003614900029404', logs[0].PatientIDNumber__c, 'Patient Id not set');
    }

    @IsTest
    static void testCalloutHIValidateActive() {
        HIService.ServiceRequest request=HPIICalloutMock.getSuccessRequest();

        Test.setMock(HttpCalloutMock.class, new HPIICalloutMock.ActiveSuccess());

        Test.startTest();
        HIService.ServiceResponse response= new HIService().calloutHI(request);
        Test.stopTest();

        Assert.isTrue(response.isSuccess, 'Response should be successful');
        HPIIServiceHandler.Response result= (HPIIServiceHandler.Response)response.hiSuccessResponse;
        Assert.areEqual('Crawford', result.familyName, 'HPII number not matching');
        Assert.areEqual('Active', result.providerStatus, 'Status not computed properly');
        List<ExternalServiceAuditLogger__c> logs= [SELECT Status__c, PatientIDNumber__c, TenantID__c FROM ExternalServiceAuditLogger__c WHERE CorrelationID__c='mock-correlation-123'];
        System.Assert.areEqual(1, logs.size(), 'Audit log should be created');
        System.Assert.areEqual('8003614900029404', logs[0].PatientIDNumber__c, 'Patient Id not set');
    }

    @IsTest
    static void testValidateAttributes() {
        HIService.ServiceRequest request=HPIICalloutMock.getSuccessRequest();
        request.mapRequestBody= new Map<String,Object>{
            HPIIServiceHandler.REQUEST_ATTRIBUTE_REGISTRATION_ID => 'Blah',
            HPIIServiceHandler.REQUEST_ATTRIBUTE_FAMILY_NAME => 'Crawford'
        };
        try{
            new HPIIServiceHandler().validate(request);
        }catch(Exception e){
            System.Assert.isTrue(e instanceOf HIService.HIServiceException, 'Exception should be HIService.HIServiceException');
            System.Assert.areEqual(System.Label.ErrorInvalidAHPRANumber,e.getMessage(), 'Wrong error message for AHPRA Validation');
        }

        request.mapRequestBody= new Map<String,Object>{
            HPIIServiceHandler.REQUEST_ATTRIBUTE_HPII_NUMBER => 'Blah',
            HPIIServiceHandler.REQUEST_ATTRIBUTE_FAMILY_NAME => 'Crawford'
        };
        try{
            new HPIIServiceHandler().validate(request);
        }catch(Exception e){
            System.Assert.isTrue(e instanceOf HIService.HIServiceException, 'Exception should be HIService.HIServiceException');
            System.Assert.areEqual(System.Label.ErrorInvalidHPIINumber,e.getMessage(), 'Wrong error message for AHPRA Validation');
        }
    }

    @IsTest
    static void testFailedResponse() {
        HIService.ServiceRequest request=HPIICalloutMock.getFailRequest();

        Test.setMock(HttpCalloutMock.class, new HPIICalloutMock.Failed());

        Test.startTest();
        HIService.ServiceResponse response= new HIService().calloutHI(request);
        Test.stopTest();

        Assert.isFalse(response.isSuccess, 'Response should not be successful');
        List<ExternalServiceAuditLogger__c> logs= [SELECT Status__c, PatientIDNumber__c, TenantID__c FROM ExternalServiceAuditLogger__c WHERE CorrelationID__c='mock-correlation-123'];
        System.Assert.areEqual(1, logs.size(), 'Audit log should be created');
        System.Assert.areEqual('TES0000000012', logs[0].PatientIDNumber__c, 'Patient Id not set');
    }
}