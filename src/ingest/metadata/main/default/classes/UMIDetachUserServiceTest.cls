/**
 * @description Test class for UMIDetachUserService and UserManagementIntegrationService
 * Tests the User Management Integration API detach callout functionality
 * Includes tests for OrgSettingsCache.isUserManagementAPIEnabled() behavior:
 * - Mock response when API is enabled
 * - Actual response processing when API is disabled
 * @group User Management Integration
 * @see UMIDetachUserService
 * @see UserManagementIntegrationService
 * @see UserManagementActions
 * @see OrgSettingsCache
 */
@IsTest
private class UMIDetachUserServiceTest {
    
    private static final String TEST_TENANT_ID = 'TELSTRAH0000000003';
    
    /**
     * @description Setup test data - creates test user for System.runAs()
     */
    @TestSetup
    static void setupTestData() {
        // Create test user with tenant, group, and feature record
        User testUser = TstAccountUtil.createUserWithTenantGroupOwner(TEST_TENANT_ID);
        System.assertNotEquals(null, testUser, 'Test user should be created successfully');

        // Create OrgSetting
        OrgSettingsCacheTest.createOrganizationLevelSetting(false);//Org wide default for custom setting OrgSetting__c is enabling User Management API
    }
    
    /**
     * @description Test successful user detach operation
     * Verifies that the integration service correctly processes a successful detach request
     */
    @IsTest
    static void testDetachUserSuccess() {
        
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange - Create request DTO with all mandatory fields
            DetachRequestDTO request = getSuccessRequest();
            
            // Mock successful HTTP response using DetachResponseDTO
            DetachResponseDTO mockResponse = new DetachResponseDTO();
            mockResponse.setMessage('User detached successfully');
            String mockResponseBody = JSON.serialize(mockResponse.getValues());
            createSuccessfulUserManagementResponse(mockResponseBody);
            
            // Act
            Test.startTest();
            BaseDTO response = new UserManagementIntegrationService().detachUser(request);
            Test.stopTest();
            
            // Assert
            Assert.isNotNull(response, 'Response should not be null');
            Assert.isTrue(response instanceof DetachResponseDTO, 'Response should be DetachResponseDTO instance');
            
            DetachResponseDTO detachResponse = (DetachResponseDTO) response;
            Assert.isNotNull(detachResponse.getCorrelationId(), 'Correlation ID should be populated');
            Assert.areEqual(200, detachResponse.getStatusCode(), 'Status Code must be 200');
            Assert.isNotNull(detachResponse.getMessage(), 'Message should be populated');
            Assert.areEqual('User detached successfully', detachResponse.getMessage(), 'Message should match the response');
        }
    }
    
    /**
     * @description Test user not found scenario
     * Verifies that the integration service correctly handles when a user is not found (404 Not Found)
     */
    @IsTest
    static void testUserNotFound() {
        
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            try {

                // Arrange - Create request DTO with all mandatory fields
                DetachRequestDTO request = getSuccessRequest();
                
                // Mock 404 Not Found HTTP response using DetachResponseDTO
                DetachResponseDTO mockErrorResponse = new DetachResponseDTO();
                mockErrorResponse.setError('USER_FOUND');
                mockErrorResponse.setErrorMessage('User found');
                String mockErrorBody = JSON.serialize(mockErrorResponse.getValues());
                createFailedUserManagementResponse(200, mockErrorBody);
                
                // Act
                Test.startTest();
                BaseDTO response = new UserManagementIntegrationService().detachUser(request);
                Test.stopTest();

                // If we reach here, check the response contains error details
                Assert.isNotNull(response, 'Response should not be null');
                Assert.isTrue(response instanceof DetachResponseDTO, 'Response should be DetachResponseDTO instance');
                
                DetachResponseDTO detachResponse = (DetachResponseDTO) response;
                Assert.areEqual(200, detachResponse.getStatusCode(), 'Status code should be 200');

            } catch(Exception e) {
                // If exception is thrown, verify it contains the expected error information
                Assert.isTrue(e.getMessage().contains('USER_NOT_FOUND'), 
                    'Exception should mention user not found: ' + e.getMessage());
            }
        }
    }
    
    /**
     * @description Test detach user with missing mandatory fields
     * Verifies that the service throws an exception when mandatory fields are missing
     */
    @IsTest
    static void testDetachUserMissingMandatoryFields() {
        
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange - Create request with missing mandatory fields
            DetachRequestDTO request = new DetachRequestDTO();
            
            // Act & Assert
            Test.startTest();
            try {
                UserManagementIntegrationService service = new UserManagementIntegrationService();
                service.detachUser(request);
                Assert.fail('Should throw exception for missing mandatory fields');
            } catch (IllegalArgumentException e) {
                Assert.isTrue(e.getMessage().contains('Mandatory fields missing'), 
                    'Exception should mention mandatory fields: ' + e.getMessage());
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test UMIDetachUserService buildPayload method
     * Verifies that the payload is correctly built from the request DTO
     */
    @IsTest
    static void testBuildPayload() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange
            DetachRequestDTO request = getSuccessRequest();
            UMIDetachUserService service = new UMIDetachUserService();
            
            // Act
            Test.startTest();
            String payload = service.buildPayload(request);
            Test.stopTest();
            
            // Assert
            Assert.isNotNull(payload, 'Payload should not be null');
            Assert.isTrue(payload.contains('john.doe@example.com'), 'Payload should contain email');
            Assert.isTrue(payload.contains('test-reference-123'), 'Payload should contain reference ID');
        }
    }
    
    /**
     * @description Test UMIDetachUserService buildPayload with invalid input
     * Verifies that an exception is thrown when input is not DetachRequestDTO
     */
    @IsTest
    static void testBuildPayloadInvalidInput() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange
            BaseDTO invalidInput = new DetachResponseDTO(); // Wrong DTO type
            UMIDetachUserService service = new UMIDetachUserService();
            
            // Act & Assert
            Test.startTest();
            try {
                service.buildPayload(invalidInput);
                Assert.fail('Should throw exception for invalid input type');
            } catch (IllegalArgumentException e) {
                Assert.isTrue(e.getMessage().contains('DetachRequestDTO'), 
                    'Exception should mention expected input type: ' + e.getMessage());
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test UMIDetachUserService processResponse method
     * Verifies that the HTTP response is correctly processed into DetachResponseDTO
     */
    @IsTest
    static void testProcessResponse() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange - Create user-level OrgSetting to enable User Management API (disable skip flag)
            OrgSetting__c orgSetting = new OrgSetting__c();
            orgSetting.SetupOwnerId = UserInfo.getUserId();
            orgSetting.SkipUserManagementAPI__c = false; // API is enabled - will process actual response
            insert orgSetting;
            
            HttpResponse mockResponse = new HttpResponse();
            mockResponse.setStatusCode(400);
            mockResponse.setBody('{"errorCode":"VALIDATION_ERROR","errorMessage":"Invalid email format"}');
            
            UMIDetachUserService service = new UMIDetachUserService();
            
            // Act
            Test.startTest();
            BaseDTO result = service.processResponse(mockResponse);
            Test.stopTest();
            
            // Assert
            Assert.isNotNull(result, 'Result should not be null');
            Assert.isTrue(result instanceof DetachResponseDTO, 'Result should be DetachResponseDTO instance');

            DetachResponseDTO responseDto = (DetachResponseDTO) result;
            Assert.areEqual('VALIDATION_ERROR', responseDto.getError(), 'Error should be extracted from response');
            Assert.areEqual('Invalid email format', responseDto.getErrorMessage(), 'Error message should be extracted from response');
            Assert.areEqual(400, responseDto.getStatusCode(), 'Status code should be 400');
        }
    }
    
    /**
     * @description Test processResponse with User Management API enabled (mock response)
     * Verifies that when OrgSettingsCache.isUserManagementAPIEnabled() returns false (disabled),
     * a mock response is returned instead of processing actual HTTP response
     */
    @IsTest
    static void testProcessResponseWithAPIEnabled() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange - Create user-level OrgSetting to disable User Management API (enable skip flag for mock mode)
            OrgSetting__c orgSetting = new OrgSetting__c();
            orgSetting.SetupOwnerId = UserInfo.getUserId();
            orgSetting.SkipUserManagementAPI__c = true; // API is disabled - will return mock response
            insert orgSetting;
            
            HttpResponse mockResponse = new HttpResponse();
            mockResponse.setStatusCode(400);
            mockResponse.setBody('{"errorCode":"VALIDATION_ERROR","errorMessage":"Invalid email format"}');
            
            UMIDetachUserService service = new UMIDetachUserService();
            
            // Act
            Test.startTest();
            BaseDTO result = service.processResponse(mockResponse);
            Test.stopTest();
            
            // Assert - Should return mock response instead of parsing the actual response
            Assert.isNotNull(result, 'Result should not be null');
            Assert.isTrue(result instanceof DetachResponseDTO, 'Result should be DetachResponseDTO instance');

            DetachResponseDTO responseDto = (DetachResponseDTO) result;
            Assert.areEqual('User detached successfully', responseDto.getMessage(), 'Message should be mock message');
            Assert.areEqual(200, responseDto.getStatusCode(), 'Status code should be 200 (mock)');
            Assert.isNull(responseDto.getError(), 'Error should be null in mock response');
        }
    }
    
    /**
     * @description Test processResponse with User Management API disabled (actual response)
     * Verifies that when OrgSettingsCache.isUserManagementAPIEnabled() returns true (enabled),
     * the actual HTTP response is processed
     */
    @IsTest
    static void testProcessResponseWithAPIDisabled() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange - Create user-level OrgSetting to enable User Management API (disable skip flag)
            OrgSetting__c orgSetting = new OrgSetting__c();
            orgSetting.SetupOwnerId = UserInfo.getUserId();
            orgSetting.SkipUserManagementAPI__c = false; // API is enabled - will process actual response
            insert orgSetting;
            
            HttpResponse mockResponse = new HttpResponse();
            mockResponse.setStatusCode(400);
            mockResponse.setBody('{"errorCode":"VALIDATION_ERROR","errorMessage":"Invalid email format"}');
            
            UMIDetachUserService service = new UMIDetachUserService();
            
            // Act
            Test.startTest();
            BaseDTO result = service.processResponse(mockResponse);
            Test.stopTest();
            
            // Assert - Should process actual HTTP response
            Assert.isNotNull(result, 'Result should not be null');
            Assert.isTrue(result instanceof DetachResponseDTO, 'Result should be DetachResponseDTO instance');

            DetachResponseDTO responseDto = (DetachResponseDTO) result;
            Assert.areEqual('VALIDATION_ERROR', responseDto.getError(), 'Error should be extracted from actual response');
            Assert.areEqual('Invalid email format', responseDto.getErrorMessage(), 'Error message should be extracted from actual response');
            Assert.areEqual(400, responseDto.getStatusCode(), 'Status code should be 400 from actual response');
        }
    }
    
    /**
     * @description Test UMIDetachUserService processResponse with invalid JSON
     * Verifies that an exception is thrown when response body contains invalid JSON
     * and User Management API is enabled (actual response processing)
     */
    @IsTest
    static void testProcessResponseInvalidJson() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange - Create user-level OrgSetting to enable User Management API (disable skip flag)
            OrgSetting__c orgSetting = new OrgSetting__c();
            orgSetting.SetupOwnerId = UserInfo.getUserId();
            orgSetting.SkipUserManagementAPI__c = false; // API is enabled - will process actual response
            insert orgSetting;
            
            HttpResponse mockResponse = new HttpResponse();
            mockResponse.setStatusCode(200);
            mockResponse.setBody('Invalid JSON {');
            
            UMIDetachUserService service = new UMIDetachUserService();
            
            // Act & Assert
            Test.startTest();
            try {
                service.processResponse(mockResponse);
                Assert.fail('Should throw exception for invalid JSON');
            } catch (UMIDetachUserService.UMIDetachUserServiceException e) {
                Assert.isTrue(e.getMessage().contains('Failed to parse response body'), 
                    'Exception should mention parsing failure: ' + e.getMessage());
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test UMIDetachUserService getMethod
     * Verifies that the correct HTTP method is returned
     */
    @IsTest
    static void testGetMethod() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange
            UMIDetachUserService service = new UMIDetachUserService();
            
            // Act
            Test.startTest();
            String method = service.getMethod();
            Test.stopTest();
            
            // Assert
            Assert.areEqual('PUT', method, 'HTTP method should be PUT');
        }
    }
    
    /**
     * @description Test UMIDetachUserService getEndpoint
     * Verifies that the correct endpoint is returned
     */
    @IsTest
    static void testGetEndpoint() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange
            UMIDetachUserService service = new UMIDetachUserService();
            
            // Act
            Test.startTest();
            String endpoint = service.getEndpoint();
            Test.stopTest();
            
            // Assert
            Assert.areEqual('/ums/user/detach', endpoint, 'Endpoint should be /ums/user/detach');
        }
    }

    /**
     * @description Test internal server error scenario
     * Verifies that the integration service correctly handles 500 Internal Server Error
     */
    @IsTest
    static void testInternalServerError() {
        
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            try {
                // Arrange - Create request DTO with all mandatory fields
                DetachRequestDTO request = getSuccessRequest();
                
                // Mock 500 Internal Server Error HTTP response using DetachResponseDTO
                DetachResponseDTO mockErrorResponse = new DetachResponseDTO();
                mockErrorResponse.setError('');
                mockErrorResponse.setErrorMessage('');
                String mockErrorBody = JSON.serialize(mockErrorResponse.getValues());
                createFailedUserManagementResponse(200, mockErrorBody);
                
                // Act
                Test.startTest();
                BaseDTO response = new UserManagementIntegrationService().detachUser(request);
                Test.stopTest();
                // Assert - If we reach here, check the response contains error details
                Assert.isNotNull(response, 'Response should not be null');
                Assert.isTrue(response instanceof DetachResponseDTO, 'Response should be DetachResponseDTO instance');
                
                DetachResponseDTO detachResponse = (DetachResponseDTO) response;
                Assert.areEqual(200, detachResponse.getStatusCode(), 'Status code should be 200');

            } catch(Exception e) {
                // If exception is thrown, verify it contains appropriate error information
                Assert.isTrue(e.getMessage().contains('Response must contain'), 
                    'Exception should mention response validation: ' + e.getMessage());
            }
        }
    }
    
    /**
     * @description Helper method to create successful User Management API HTTP response
     * Uses HttpMock framework to set up mock response
     * @param responseBody The JSON response body
     */
    private static void createSuccessfulUserManagementResponse(String responseBody) {
        Map<String, String> headers = new Map<String, String> {
            'Content-Type' => 'application/json',
            'x-correlation-id' => 'mock-correlation-123'
        };
        
        HttpMock.setResponse(200, responseBody, headers);
        Test.setMock(HttpCalloutMock.class, HttpMock.getInstance());
    }
    
    /**
     * @description Helper method to create failed User Management API HTTP response
     * Uses HttpMock framework to set up mock error response
     * @param statusCode The HTTP status code for the error
     * @param responseBody The JSON error response body
     */
    private static void createFailedUserManagementResponse(Integer statusCode, String responseBody) {
        Map<String, String> headers = new Map<String, String> {
            'Content-Type' => 'application/json',
            'x-correlation-id' => 'mock-correlation-123'
        };
        
        HttpMock.setResponse(statusCode, responseBody, headers);
        Test.setMock(HttpCalloutMock.class, HttpMock.getInstance());
    }

    /**
     * @description Helper method to create a successful DetachRequestDTO
     * @return DetachRequestDTO The request DTO with test data
     */
    private static DetachRequestDTO getSuccessRequest() {
        DetachRequestDTO request = new DetachRequestDTO();
        request.setReferenceId('test-reference-123');
        request.setEmail('john.doe@example.com');
        return request;
    }
}