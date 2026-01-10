/**
 * @description Test class for OPVService
 * @group Test Classes
 */
@isTest
private class OPVServiceTest {
    
    private static final String TEST_FIRST_NAME = 'John';
    private static final String TEST_LAST_NAME = 'Smith';
    private static final Date TEST_BIRTH_DATE = Date.newInstance(1980, 5, 15);
    private static final String TEST_SEX = 'male';
    private static final String TEST_MEDICARE_NUMBER = '2428309111';
    private static final String TEST_IRN = '1';
    private static final String TEST_TENANT_ID = 'MAT00099';
    
    // Test successful verification
    @isTest
    static void testSuccessfulVerification() {
        PatientDetailsInput input = createTestInput();
        
        String mockResponseBody = '{"medicareStatus":{"status":{"code":0,"text":"Patient is eligible to claim for Medicare with details provided."}}}';
        
        HttpMock.setResponse(200, mockResponseBody);
        Test.setMock(HttpCalloutMock.class, HttpMock.getInstance());
        
        Test.startTest();
        VerificationResult result = OPVService.verifyPatient(input);
        Test.stopTest();
        
        System.assert(result.isSuccess, 'Verification should be successful');
        System.assertNotEquals(null, result.responseData, 'Should have response data');
        Map<String, Object> medicareStatus = (Map<String, Object>) result.responseData.get('medicareStatus');
        Map<String, Object> status = (Map<String, Object>) medicareStatus.get('status');
        System.assertEquals(0, status.get('code'), 'Status code should be 0');
        System.assertEquals('Patient is eligible to claim for Medicare with details provided.', status.get('text'), 'Status text should match');
    }
    
    // Test verification with suggestions
    @isTest
    static void testVerificationWithSuggestions() {
        PatientDetailsInput input = createTestInput();
        
        String mockResponseBody = '{"medicareStatus":{"status":{"code":1,"text":"Active with Discrepancy"}},"currentMember":{"givenName":"Jonathan"},"currentMembership":{"memberNumber":"' + TEST_MEDICARE_NUMBER + '","memberRefNumber":"' + TEST_IRN + '"}}';
        
        HttpMock.setResponse(200, mockResponseBody);
        Test.setMock(HttpCalloutMock.class, HttpMock.getInstance());
        
        Test.startTest();
        VerificationResult result = OPVService.verifyPatient(input);
        Test.stopTest();
        
        System.assert(result.isSuccess, 'Verification should be successful');
        System.assertNotEquals(null, result.responseData, 'Should have response data');
        Map<String, Object> medicareStatus = (Map<String, Object>) result.responseData.get('medicareStatus');
        Map<String, Object> status = (Map<String, Object>) medicareStatus.get('status');
        System.assertEquals(1, status.get('code'), 'Status code should be 1');
        
        Map<String, Object> currentMember = (Map<String, Object>) result.responseData.get('currentMember');
        System.assertEquals('Jonathan', currentMember.get('givenName'), 'Should have suggested name');
        
        Map<String, Object> currentMembership = (Map<String, Object>) result.responseData.get('currentMembership');
        System.assertEquals(TEST_MEDICARE_NUMBER, currentMembership.get('memberNumber'), 'Should have member number');
    }
    
    // Test verification with single name only
    @isTest
    static void testSingleNameOnly() {
        PatientDetailsInput input = createTestInput();
        input.firstName = null;
        input.lastName = 'Madonna';
        input.singleNameOnly = 'Y';
        
        String mockResponseBody = '{"medicareStatus":{"status":{"code":0,"text":"Patient is eligible to claim for Medicare with details provided."}}}';
        
        HttpMock.setResponse(200, mockResponseBody);
        Test.setMock(HttpCalloutMock.class, HttpMock.getInstance());
        
        Test.startTest();
        VerificationResult result = OPVService.verifyPatient(input);
        Test.stopTest();
        
        System.assert(result.isSuccess, 'Verification should be successful');
    }
    
    // Test verification failure with error response
    @isTest
    static void testVerificationFailure() {
        PatientDetailsInput input = createTestInput();
        
        String mockResponseBody = JSON.serialize(new Map<String, Object>{
            'highestSeverity' => 'Error',
            'serviceMessage' => new List<Object>{
                new Map<String, Object>{
                    'code' => '9002',
                    'message' => 'Invalid Medicare number format'
                }
            }
        });
        
        HttpMock.setResponse(400, mockResponseBody);
        Test.setMock(HttpCalloutMock.class, HttpMock.getInstance());
        
        Test.startTest();
        VerificationResult result = OPVService.verifyPatient(input);
        Test.stopTest();
        
        System.assert(!result.isSuccess, 'Verification should fail');
        System.assertNotEquals(null, result.errorData, 'Should have error data');
        System.assertEquals(400, result.errorData.statusCode, 'Should have 400 status code');
        System.assertNotEquals(null, result.errorData.details, 'Should have error details');
        System.assertEquals(1, result.errorData.details.size(), 'Should have one error');
        System.assertEquals('9002', result.errorData.details[0].code, 'Error code should match');
    }
    
    // Test verification failure with multiple errors
    @isTest
    static void testMultipleErrors() {
        PatientDetailsInput input = createTestInput();
        
        String mockResponseBody = JSON.serialize(new Map<String, Object>{
            'highestSeverity' => 'Error',
            'serviceMessage' => new List<Object>{
                new Map<String, Object>{
                    'code' => '9001',
                    'message' => 'Missing required field'
                },
                new Map<String, Object>{
                    'code' => '9002',
                    'message' => 'Invalid format'
                }
            }
        });
        
        HttpMock.setResponse(400, mockResponseBody);
        Test.setMock(HttpCalloutMock.class, HttpMock.getInstance());
        
        Test.startTest();
        VerificationResult result = OPVService.verifyPatient(input);
        Test.stopTest();
        
        System.assert(!result.isSuccess, 'Verification should fail');
        System.assertNotEquals(null, result.errorData, 'Should have error data');
        System.assertEquals(2, result.errorData.details.size(), 'Should have two errors');
    }
    
    // Test exception handling
    @isTest
    static void testExceptionHandling() {
        PatientDetailsInput input = createTestInput();
        
        HttpMock.setResponse(500, 'Internal Server Error');
        Test.setMock(HttpCalloutMock.class, HttpMock.getInstance());
        
        Test.startTest();
        VerificationResult result = OPVService.verifyPatient(input);
        Test.stopTest();
        
        System.assert(!result.isSuccess, 'Should handle exception');
        System.assertNotEquals(null, result.errorData, 'Should have error data');
        System.assertEquals(500, result.errorData.statusCode, 'Should have 500 status code');
    }
    
    // Test with custom transaction ID
    @isTest
    static void testCustomTransactionId() {
        PatientDetailsInput input = createTestInput();
        input.transactionId = 'CUSTOM12345678901234';
        
        String mockResponseBody = '{"medicareStatus":{"status":{"code":0,"text":"Patient is eligible to claim for Medicare with details provided."}}}';
        
        HttpMock.setResponse(200, mockResponseBody);
        Test.setMock(HttpCalloutMock.class, HttpMock.getInstance());
        
        Test.startTest();
        VerificationResult result = OPVService.verifyPatient(input);
        Test.stopTest();
        
        System.assert(result.isSuccess, 'Verification should be successful');
    }
    
    // Helper method to create test input
    private static PatientDetailsInput createTestInput() {
        PatientDetailsInput input = new PatientDetailsInput();
        input.firstName = TEST_FIRST_NAME;
        input.lastName = TEST_LAST_NAME;
        input.birthDate = TEST_BIRTH_DATE;
        input.sex = TEST_SEX;
        input.medicareNumber = TEST_MEDICARE_NUMBER;
        input.irn = TEST_IRN;
        input.singleNameOnly = 'N';
        input.tenantId = TEST_TENANT_ID;
        return input;
    }
    
}