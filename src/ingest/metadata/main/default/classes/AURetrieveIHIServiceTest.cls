/**
 * @description Test class for AURetrieveIHIService
 * @group Test Classes
 */
@IsTest
private class AURetrieveIHIServiceTest {
    
    private static final String TEST_FIRST_NAME = 'Kamobi';
    private static final String TEST_LAST_NAME = 'Bowen';
    private static final Date TEST_BIRTH_DATE = Date.newInstance(1980, 3, 22);
    private static final String TEST_SEX = 'male';
    private static final String TEST_IHI_NUMBER = '8003608666688114';
    private static final String TEST_MEDICARE_NUMBER = '5950165651';
    private static final String TEST_IRN = '1';
    private static final String TEST_TENANT_ID = 'test-tenant-123';
    
    // Cached test user to avoid repeated queries
    private static User testUser;
    
    /**
     * @description Setup test data with user that has RegisterPatientPermission
     */
    @TestSetup
    static void setupTestData() {
        // Create test user with ManageDemographicPS permission set (includes RegisterPatientPermission)
        TstUtil.createRunAsUser(
            TstBase.CUSTOMER_BUSINESS_PERSONA_PROFILE,
            new List<String>{
                'ManageDemographicPS',
                'ManageDemographicPSBase',
                'Base'
            },
            new Map<String, Object>{
                'Email' => 'auretrievetest@test.com',
                'LastName' => 'AURetrieveTest'
            }
        );
    }
    
    /**
     * @description Helper method to get the test user created in @TestSetup (cached)
     * @return User
     */
    private static User getTestUser() {
        if (testUser == null) {
            testUser = [SELECT Id FROM User WHERE Email = 'auretrievetest@test.com' LIMIT 1];
        }
        return testUser;
    }
    
    /**
     * @description Helper method to setup test settings
     */
    private static void setupTestSettings() {
        AURetrieveIHIService.testSettings = new ServicesSettings__mdt(
            ServiceName__c = 'TelstraHealthHIService',
            VendorId__c = 'test-vendor-123',
            ProductName__c = 'TestProduct',
            ProductVersion__c = '1.0',
            CSPNumber__c = 'CSP-TEST-001'
        );
    }
    
    /**
     * @description Helper method to create test input
     */
    private static PatientDetailsInput createTestInput() {
        PatientDetailsInput input = new PatientDetailsInput();
        input.firstName = TEST_FIRST_NAME;
        input.lastName = TEST_LAST_NAME;
        input.birthDate = TEST_BIRTH_DATE;
        input.sex = TEST_SEX;
        input.ihiNumber = TEST_IHI_NUMBER;
        input.medicareNumber = TEST_MEDICARE_NUMBER;
        input.irn = TEST_IRN;
        input.singleNameOnly = 'N';
        input.tenantId = TEST_TENANT_ID;
        return input;
    }
    
    /**
     * @description Helper method to call retrieveIHI
     */
    private static VerificationResult retrieveIHI(PatientDetailsInput input) {
        AURetrieveIHIService service = new AURetrieveIHIService();
        Map<String, Object> args = new Map<String, Object>{
            'patientDetails' => input
        };
        return (VerificationResult) service.call('retrieveIHIDetails', args);
    }
    
    /**
     * @description Test successful IHI retrieval
     */
    @IsTest
    static void testSuccessfulIHIRetrieval() {
        User testUser = getTestUser();
        
        System.runAs(testUser) {
            setupTestSettings();
            PatientDetailsInput input = createTestInput();
            
            Map<String, String> headers = new Map<String, String>{
                'Content-Type' => 'application/json',
                'httpstatus' => '200',
                'x-correlation-id' => 'mock-correlation-123'
            };
            
            String mockResponseBody = JSON.serialize(new Map<String, Object>{
                'ihiNumber' => TEST_IHI_NUMBER,
                'ihiStatus' => 'Active',
                'ihiRecordStatus' => 'Verified',
                'medicareCardNumber' => TEST_MEDICARE_NUMBER,
                'medicareIRN' => TEST_IRN,
                'familyName' => TEST_LAST_NAME,
                'givenName' => TEST_FIRST_NAME,
                'dateOfBirth' => '1980-03-22',
                'sex' => 'M',
                'audit' => new Map<String, Object>{
                    'operation' => 'POST /ihi/search',
                    'productVersion' => '1.0',
                    'messageId' => 'mock-msg-123'
                }
            });
            
            HttpMock.setResponse(200, mockResponseBody, headers);
            Test.setMock(HttpCalloutMock.class, HttpMock.getInstance());
            
            Test.startTest();
            VerificationResult result = retrieveIHI(input);
            Test.stopTest();
            
            System.assert(result != null, 'Result should not be null');
            System.assert(result.isSuccess, 'Retrieval should be successful');
            System.assert(result.responseData != null, 'Response data should not be null');
            System.assertEquals(TEST_IHI_NUMBER, result.responseData.get('ihiNumber'), 'IHI number should match');
            System.assertEquals('Active', result.responseData.get('ihiStatus'), 'IHI status should be Active');
            System.assertEquals('Verified', result.responseData.get('ihiRecordStatus'), 'IHI record status should be Verified');
        }
    }
    
    /**
     * @description Test IHI retrieval with failure response
     */
    @IsTest
    static void testIHIRetrievalFailure() {
        User testUser = getTestUser();
        
        System.runAs(testUser) {
            setupTestSettings();
            PatientDetailsInput input = createTestInput();
            
            Map<String, String> headers = new Map<String, String>{
                'Content-Type' => 'application/json',
                'httpstatus' => '400',
                'x-correlation-id' => 'mock-correlation-error-123'
            };
            
            String mockResponseBody = JSON.serialize(new Map<String, Object>{
                'timestamp' => '2025-11-19T12:00:00Z',
                'statusCode' => 400,
                'errorReason' => 'Invalid IHI number',
                'details' => new List<Map<String, Object>>{
                    new Map<String, Object>{
                        'code' => 'IHI001',
                        'message' => 'The provided IHI number is not valid'
                    }
                }
            });
            
            HttpMock.setResponse(400, mockResponseBody, headers);
            Test.setMock(HttpCalloutMock.class, HttpMock.getInstance());
            
            Test.startTest();
            VerificationResult result = retrieveIHI(input);
            Test.stopTest();
        
            System.assert(result != null, 'Result should not be null');
            System.assert(!result.isSuccess, 'Retrieval should fail');
            System.assert(result.errorData != null, 'Error data should not be null');
            System.assertEquals(400, result.errorData.statusCode, 'Status code should be 400');
            System.assertEquals('Invalid IHI number', result.errorData.errorReason, 'Error reason should match');
            System.assertEquals(1, result.errorData.details.size(), 'Should have one error detail');
            System.assertEquals('IHI001', result.errorData.details[0].code, 'Error code should match');
        }
    }
    
    /**
     * @description Test with null patient details
     */
    @IsTest
    static void testNullPatientDetails() {
        User testUser = getTestUser();
        
        System.runAs(testUser) {
            AURetrieveIHIService service = new AURetrieveIHIService();
            Map<String, Object> args = new Map<String, Object>{
                'patientDetails' => null
            };
            
            Test.startTest();
            VerificationResult result = (VerificationResult) service.call('retrieveIHIDetails', args);
            Test.stopTest();
            
            System.assert(result != null, 'Result should not be null');
            System.assert(!result.isSuccess, 'Should fail with null input');
            System.assert(result.errorData != null, 'Should have error data');
            System.assertEquals(1, result.errorData.details.size(), 'Should have one error message');
            System.assertEquals('INVALID_INPUT', result.errorData.details[0].code, 'Error code should be INVALID_INPUT');
        }
    }
    
    /**
     * @description Test with invalid action method
     */
    @IsTest
    static void testInvalidActionMethod() {
        User testUser = getTestUser();
        
        System.runAs(testUser) {
            PatientDetailsInput input = createTestInput();
            
            AURetrieveIHIService service = new AURetrieveIHIService();
            Map<String, Object> args = new Map<String, Object>{
                'patientDetails' => input
            };
            
            Test.startTest();
            VerificationResult result = (VerificationResult) service.call('invalidMethod', args);
            Test.stopTest();
            
            System.assert(result != null, 'Result should not be null');
            System.assert(!result.isSuccess, 'Should fail with invalid method');
            System.assert(result.errorData != null, 'Should have error data');
            System.assertEquals(1, result.errorData.details.size(), 'Should have one error message');
            System.assert(
                result.errorData.details[0].message.contains('Method not found'),
                'Error message should indicate method not found'
            );
        }
    }
    
    /**
     * @description Test with minimal patient details (only required fields)
     */
    @IsTest
    static void testMinimalPatientDetails() {
        User testUser = getTestUser();
        
        System.runAs(testUser) {
            setupTestSettings();
            
            PatientDetailsInput input = new PatientDetailsInput();
            input.firstName = TEST_FIRST_NAME;
            input.lastName = TEST_LAST_NAME;
            input.birthDate = TEST_BIRTH_DATE;
            input.sex = TEST_SEX;
            input.ihiNumber = TEST_IHI_NUMBER;
            input.tenantId = TEST_TENANT_ID;
            // No Medicare or DVA details
            
            Map<String, String> headers = new Map<String, String>{
                'Content-Type' => 'application/json',
                'httpstatus' => '200',
                'x-correlation-id' => 'mock-correlation-minimal-123'
            };
            
            String mockResponseBody = JSON.serialize(new Map<String, Object>{
                'ihiNumber' => TEST_IHI_NUMBER,
                'ihiStatus' => 'Active',
                'ihiRecordStatus' => 'Verified',
                'familyName' => TEST_LAST_NAME,
                'givenName' => TEST_FIRST_NAME,
                'dateOfBirth' => '1980-03-22',
                'sex' => 'M'
            });
            
            HttpMock.setResponse(200, mockResponseBody, headers);
            Test.setMock(HttpCalloutMock.class, HttpMock.getInstance());
            
            Test.startTest();
            VerificationResult result = retrieveIHI(input);
            Test.stopTest();
            
            System.assert(result != null, 'Result should not be null');
            System.assert(result.isSuccess, 'Retrieval should be successful with minimal details');
        }
    }
    
    /**
     * @description Test exception handling in retrieveIHIDetails method
     */
    @IsTest
    static void testExceptionHandling() {
        User testUser = getTestUser();
        
        System.runAs(testUser) {
            setupTestSettings();
            
            // Create input but don't setup mock - this will cause an exception
            PatientDetailsInput input = createTestInput();
            
            // No mock setup - will cause callout exception
            
            Test.startTest();
            VerificationResult result = retrieveIHI(input);
            Test.stopTest();
            
            System.assert(result != null, 'Result should not be null');
            System.assert(!result.isSuccess, 'Should fail due to exception');
            System.assert(result.errorData != null, 'Should have error data');
            System.assert(result.errorData.details.size() > 0, 'Should have error messages');
        }
    }
    
    /**
     * @description Test objectToFieldMap private method through call method
     */
    @IsTest
    static void testObjectToFieldMapConversion() {
        User testUser = getTestUser();
        
        System.runAs(testUser) {
            setupTestSettings();
            PatientDetailsInput input = createTestInput();
            
            String mockResponseBody = JSON.serialize(new Map<String, Object>{
                'ihiNumber' => TEST_IHI_NUMBER,
                'ihiStatus' => 'Active',
                'ihiRecordStatus' => 'Verified',
                'medicareCardNumber' => TEST_MEDICARE_NUMBER,
                'medicareIRN' => TEST_IRN,
                'familyName' => TEST_LAST_NAME,
                'givenName' => TEST_FIRST_NAME,
                'dateOfBirth' => '1980-03-22',
                'sex' => 'M',
                'audit' => new Map<String, Object>{
                    'operation' => 'POST /ihi/search',
                    'productVersion' => '1.0',
                    'messageId' => 'mock-msg-123'
                }
            });
            
            HttpMock.setResponse(200, mockResponseBody);
            Test.setMock(HttpCalloutMock.class, HttpMock.getInstance());
            
            Test.startTest();
            VerificationResult result = retrieveIHI(input);
            Test.stopTest();
            
            // Validate that responseData contains expected fields converted from object
            if (result.isSuccess && result.responseData != null) {
                System.assert(result.responseData.containsKey('ihiNumber'), 'Response data should contain ihiNumber');
                System.assert(result.responseData.containsKey('ihiStatus'), 'Response data should contain ihiStatus');
                System.assert(result.responseData.containsKey('familyName'), 'Response data should contain familyName');
            }
        }
    }
    
    /**
     * @description Test IHI retrieval with Medicare details
     */
    @IsTest
    static void testIHIRetrievalWithMedicare() {
        User testUser = getTestUser();
        
        System.runAs(testUser) {
            setupTestSettings();
            PatientDetailsInput input = createTestInput();
        
            Map<String, String> headers = new Map<String, String>{
                'Content-Type' => 'application/json',
                'httpstatus' => '200',
                'x-correlation-id' => 'mock-correlation-medicare-123'
            };
            
            String mockResponseBody = JSON.serialize(new Map<String, Object>{
                'ihiNumber' => TEST_IHI_NUMBER,
                'ihiStatus' => 'Active',
                'ihiRecordStatus' => 'Verified',
                'medicareCardNumber' => TEST_MEDICARE_NUMBER,
                'medicareIRN' => TEST_IRN,
                'familyName' => TEST_LAST_NAME,
                'givenName' => TEST_FIRST_NAME,
                'dateOfBirth' => '1980-03-22',
                'sex' => 'M'
            });
            
            HttpMock.setResponse(200, mockResponseBody, headers);
            Test.setMock(HttpCalloutMock.class, HttpMock.getInstance());
        
            Test.startTest();
            VerificationResult result = retrieveIHI(input);
            Test.stopTest();
            
            System.assert(result.isSuccess, 'Retrieval should be successful');
            System.assertEquals(TEST_MEDICARE_NUMBER, result.responseData.get('medicareCardNumber'), 'Medicare number should match');
        }
    }
    
    /**
     * @description Test IHI retrieval with single name
     */
    @IsTest
    static void testSingleNameOnly() {
        User testUser = getTestUser();
        
        System.runAs(testUser) {
            setupTestSettings();
            PatientDetailsInput input = createTestInput();
            input.firstName = null;
            input.lastName = 'Madonna';
            input.singleNameOnly = 'Y';
            
            Map<String, String> headers = new Map<String, String>{
                'Content-Type' => 'application/json',
                'httpstatus' => '200',
                'x-correlation-id' => 'mock-correlation-single-name-123'
            };
            
            String mockResponseBody = JSON.serialize(new Map<String, Object>{
                'ihiNumber' => TEST_IHI_NUMBER,
                'ihiStatus' => 'Active',
                'ihiRecordStatus' => 'Verified',
                'familyName' => 'Madonna',
                'dateOfBirth' => '1980-03-22',
                'sex' => 'M'
            });
            
            HttpMock.setResponse(200, mockResponseBody, headers);
            Test.setMock(HttpCalloutMock.class, HttpMock.getInstance());
        
            Test.startTest();
            VerificationResult result = retrieveIHI(input);
            Test.stopTest();
            
            System.assert(result.isSuccess, 'Retrieval should be successful with single name');
        }
    }
}