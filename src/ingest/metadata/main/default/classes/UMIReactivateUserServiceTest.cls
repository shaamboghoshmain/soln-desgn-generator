/**
 * @description Test class for UMIReactivateUserService and UserManagementIntegrationService
 * Tests the User Management Integration API reactivate user functionality
 * @group User Management Integration
 * @see UMIReactivateUserService
 * @see UserManagementIntegrationService
 */
@IsTest
private class UMIReactivateUserServiceTest {
    
    private static final String TEST_TENANT_ID = 'TELSTRAH0000000003';
    
    /**
     * @description Setup test data - creates test user for System.runAs()
     */
    @TestSetup
    static void setupTestData() {
        // Create test user with tenant, group, and feature record
        User testUser = TstAccountUtil.createUserWithTenantGroupOwner(TEST_TENANT_ID);
        System.Assert.isNotNull(testUser, 'Test user should be created successfully');
        OrgSettingsCacheTest.createOrganizationLevelSetting(false);//HZCM-1289: Org wide default for custom setting OrgSetting__c is enabling User Management API
    }
    
    /**
     * @description Test successful user reactivation operation
     * Verifies that the integration service correctly processes a successful reactivate request
     */
    @IsTest
    static void testReactivateUserSuccess() {
        
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange - Create request DTO with all mandatory fields
            UserStatusRequestDTO request = getSuccessRequest();
            
            // Mock successful HTTP response using UserStatusResponseDTO
            UserStatusResponseDTO mockResponse = new UserStatusResponseDTO();
            mockResponse.setMessage('User reactivated successfully');
            String mockResponseBody = JSON.serialize(mockResponse.getValues());
            createSuccessfulUserManagementResponse(mockResponseBody);
            
            // Act
            Test.startTest();
            UserStatusResponseDTO response = new UserManagementIntegrationService().reactivateUser(request);
            Test.stopTest();
            
            // Assert
            Assert.isNotNull(response, 'Response should not be null');
            Assert.isNotNull(response.getCorrelationId(), 'Correlation ID should be populated');
            Assert.areEqual(200, response.getStatusCode(), 'Status Code must be 200');
            Assert.areEqual('User reactivated successfully', response.getMessage(), 'Success message should be set');
        }
    }
    
    /**
     * @description Test reactivate user with missing email field
     * Verifies that the service throws an exception when email is missing
     */
    @IsTest
    static void testReactivateUserMissingEmail() {
        
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange - Create request with missing email
            UserStatusRequestDTO request = new UserStatusRequestDTO();
            request.setReferenceId('test-reference-123');
            // Email is not set
            
            // Act & Assert
            Test.startTest();
            try {
                UserManagementIntegrationService service = new UserManagementIntegrationService();
                service.reactivateUser(request);
                Assert.fail('Should throw exception for missing email');
            } catch (IllegalArgumentException e) {
                Assert.isTrue(e.getMessage().contains('Mandatory fields missing'), 
                    'Exception should mention mandatory fields: ' + e.getMessage());
                Assert.isTrue(e.getMessage().contains('email'), 
                    'Exception should mention missing email field: ' + e.getMessage());
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test reactivate user with missing referenceId field
     * Verifies that the service throws an exception when referenceId is missing
     */
    @IsTest
    static void testReactivateUserMissingReferenceId() {
        
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange - Create request with missing referenceId
            UserStatusRequestDTO request = new UserStatusRequestDTO();
            request.setEmail('john.doe@example.com');
            // ReferenceId is not set
            
            // Act & Assert
            Test.startTest();
            try {
                UserManagementIntegrationService service = new UserManagementIntegrationService();
                service.reactivateUser(request);
                Assert.fail('Should throw exception for missing referenceId');
            } catch (IllegalArgumentException e) {
                Assert.isTrue(e.getMessage().contains('Mandatory fields missing'), 
                    'Exception should mention mandatory fields: ' + e.getMessage());
                Assert.isTrue(e.getMessage().contains('referenceId'), 
                    'Exception should mention missing referenceId field: ' + e.getMessage());
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test reactivate user with all mandatory fields missing
     * Verifies that the service throws an exception when all mandatory fields are missing
     */
    @IsTest
    static void testReactivateUserMissingAllMandatoryFields() {
        
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange - Create empty request
            UserStatusRequestDTO request = new UserStatusRequestDTO();
            
            // Act & Assert
            Test.startTest();
            try {
                UserManagementIntegrationService service = new UserManagementIntegrationService();
                service.reactivateUser(request);
                Assert.fail('Should throw exception for missing mandatory fields');
            } catch (IllegalArgumentException e) {
                Assert.isTrue(e.getMessage().contains('Mandatory fields missing'), 
                    'Exception should mention mandatory fields: ' + e.getMessage());
                Assert.isTrue(e.getMessage().contains('referenceId') && e.getMessage().contains('email'), 
                    'Exception should mention both missing fields: ' + e.getMessage());
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test reactivate user with null request
     * Verifies that the service throws an exception when request is null
     */
    @IsTest
    static void testReactivateUserNullRequest() {
        
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Act & Assert
            Test.startTest();
            try {
                UserManagementIntegrationService service = new UserManagementIntegrationService();
                service.reactivateUser(null);
                Assert.fail('Should throw exception for null request');
            } catch (IllegalArgumentException e) {
                Assert.isTrue(e.getMessage().contains('UserStatusRequestDTO cannot be null'), 
                    'Exception should mention null request: ' + e.getMessage());
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test user not found scenario
     * Verifies that the integration service correctly handles when a user is not found (404)
     */
    @IsTest
    static void testUserNotFound() {
        
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange - Create request DTO with all mandatory fields
            UserStatusRequestDTO request = getSuccessRequest();
            
            // Mock 404 Not Found HTTP response
            UserStatusResponseDTO mockErrorResponse = new UserStatusResponseDTO();
            mockErrorResponse.setErrorCode('USER_NOT_FOUND');
            mockErrorResponse.setMessage('User not found');
            String mockErrorBody = JSON.serialize(mockErrorResponse.getValues());
            createFailedUserManagementResponse(404, mockErrorBody);
            
            // Act
            Test.startTest();
            UserStatusResponseDTO response = new UserManagementIntegrationService().reactivateUser(request);
            Test.stopTest();

            // Assert - If we reach here, check the response contains error details
            Assert.isNotNull(response, 'Response should not be null');
            Assert.areEqual('USER_NOT_FOUND', response.getErrorCode(), 'Error code should be USER_NOT_FOUND');
            Assert.areEqual('User not found', response.getMessage(), 'Message should indicate user not found');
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
                UserStatusRequestDTO request = getSuccessRequest();
                
                // Mock 500 Internal Server Error HTTP response
                UserStatusResponseDTO mockErrorResponse = new UserStatusResponseDTO();
                mockErrorResponse.setErrorCode('INTERNAL_SERVER_ERROR');
                mockErrorResponse.setMessage('Internal server error occurred');
                String mockErrorBody = JSON.serialize(mockErrorResponse.getValues());
                createFailedUserManagementResponse(500, mockErrorBody);
                
                // Act
                Test.startTest();
                new UserManagementIntegrationService().reactivateUser(request);
                Test.stopTest();
            } catch(Exception e) {
                // If exception is thrown, verify it contains appropriate error information
                Assert.isTrue(e.getMessage().contains('Response must contain either message or errorCode'), 
                    'Exception should mention error: ' + e.getMessage());
            }
        }
    }
    
    /**
     * @description Test 500 response with empty error details
     * Verifies that the service handles 500 error with no error message properly
     */
    @IsTest
    static void testReactivateUser500WithEmptyErrorDetails() {
        
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            try {
                // Arrange - Create request DTO with all mandatory fields
                UserStatusRequestDTO request = getSuccessRequest();
                
                // Mock 500 Internal Server Error with empty response body
                String mockErrorBody = '{}';
                createFailedUserManagementResponse(500, mockErrorBody);
                
                // Act
                Test.startTest();
                new UserManagementIntegrationService().reactivateUser(request);
                Test.stopTest();

                // If we reach here without exception, verify status code
                Assert.fail('Should throw exception for empty error response with 500 status code');
            } catch(Exception e) {
                // Assert - Exception should be thrown for missing error details
                Assert.isTrue(e.getMessage().contains('Response must contain either message or errorCode'), 
                    'Exception should mention validation error: ' + e.getMessage());
            }
        }
    }
    
    /**
     * @description Test mock response when API is disabled
     * Verifies that mock response is returned when User Management API is disabled
     */
    @IsTest
    static void testReactivateUserMockResponse() {
        
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {

            // Arrange - Explicitly disable User Management API for this test
            // Delete any existing org-level setting first, then create a new one with API disabled
            List<OrgSetting__c> existingSettings = [
                SELECT Id 
                FROM OrgSetting__c 
                WHERE SetupOwnerId = :UserInfo.getOrganizationId()
            ];
            if (!existingSettings.isEmpty()) {
                delete existingSettings;
            }
            
            // Create organization-level setting with API disabled (SkipUserManagementAPI__c = true)
            OrgSetting__c orgSetting = new OrgSetting__c(
                SetupOwnerId = UserInfo.getOrganizationId(),
                SkipUserManagementAPI__c = true  // true = skip API = API disabled
            );
            insert orgSetting;
            
            // Arrange - Create request DTO with all mandatory fields
            UserStatusRequestDTO request = getSuccessRequest();
            
            // Act
            Test.startTest();
            UserStatusResponseDTO response = new UserManagementIntegrationService().reactivateUser(request);
            Test.stopTest();
            
            // Assert - Mock response should return success message
            Assert.isNotNull(response, 'Response should not be null');
            Assert.areEqual('User reactivated successfully', response.getMessage(), 
                'Mock response should return success message');
        }
    }
    
    /**
     * @description Test UMIReactivateUserService buildPayload method
     * Verifies that the payload is correctly built from the request DTO
     */
    @IsTest
    static void testBuildPayload() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange
            UserStatusRequestDTO request = getSuccessRequest();
            UMIReactivateUserService service = new UMIReactivateUserService();
            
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
     * @description Test UMIReactivateUserService buildPayload with invalid input
     * Verifies that an exception is thrown when input is not UserStatusRequestDTO
     */
    @IsTest
    static void testBuildPayloadInvalidInput() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange
            BaseDTO invalidInput = new UserStatusResponseDTO(); // Wrong DTO type
            UMIReactivateUserService service = new UMIReactivateUserService();
            
            // Act & Assert
            Test.startTest();
            try {
                service.buildPayload(invalidInput);
                Assert.fail('Should throw exception for invalid input type');
            } catch (IllegalArgumentException e) {
                Assert.isTrue(e.getMessage().contains('UserStatusRequestDTO'), 
                    'Exception should mention expected input type: ' + e.getMessage());
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test UMIReactivateUserService processResponse method
     * Verifies that the HTTP response is correctly processed into UserStatusResponseDTO
     */
    @IsTest
    static void testProcessResponse() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange
            HttpResponse mockResponse = new HttpResponse();
            mockResponse.setStatusCode(200);
            mockResponse.setBody('{"message":"User reactivated successfully"}');
            
            UMIReactivateUserService service = new UMIReactivateUserService();
            
            // Act
            Test.startTest();
            BaseDTO result = service.processResponse(mockResponse);
            Test.stopTest();
            
            // Assert
            Assert.isNotNull(result, 'Result should not be null');
            Assert.isTrue(result instanceof UserStatusResponseDTO, 'Result should be UserStatusResponseDTO instance');

            UserStatusResponseDTO responseDto = (UserStatusResponseDTO) result;
            Assert.areEqual('User reactivated successfully', responseDto.getMessage(), 
                'Message should be set to success message');
            Assert.areEqual(200, responseDto.getStatusCode(), 'Status code should be extracted from response');
        }
    }
    
    /**
     * @description Test UMIReactivateUserService processResponse with error
     * Verifies that error response is correctly processed
     */
    @IsTest
    static void testProcessResponseWithError() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange
            HttpResponse mockResponse = new HttpResponse();
            mockResponse.setStatusCode(400);
            mockResponse.setBody('{"errorCode":"VALIDATION_FAILED","message":"Validation failed"}');
            
            UMIReactivateUserService service = new UMIReactivateUserService();
            
            // Act
            Test.startTest();
            BaseDTO result = service.processResponse(mockResponse);
            Test.stopTest();
            
            // Assert
            Assert.isNotNull(result, 'Result should not be null');
            Assert.isTrue(result instanceof UserStatusResponseDTO, 'Result should be UserStatusResponseDTO instance');

            UserStatusResponseDTO responseDto = (UserStatusResponseDTO) result;
            Assert.areEqual('VALIDATION_FAILED', responseDto.getErrorCode(), 'Error code should be extracted');
            Assert.areEqual(400, responseDto.getStatusCode(), 'Status code should be extracted from response');
        }
    }
    
    /**
     * @description Test UMIReactivateUserService processResponse with invalid JSON
     * Verifies that an exception is thrown when response body contains invalid JSON
     */
    @IsTest
    static void testProcessResponseInvalidJson() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange
            HttpResponse mockResponse = new HttpResponse();
            mockResponse.setStatusCode(200);
            mockResponse.setBody('Invalid JSON {');
            
            UMIReactivateUserService service = new UMIReactivateUserService();
            
            // Act & Assert
            Test.startTest();
            try {
                service.processResponse(mockResponse);
                Assert.fail('Should throw exception for invalid JSON');
            } catch (UMIReactivateUserService.UMIReactivateUserServiceException e) {
                Assert.isTrue(e.getMessage().contains('Failed to parse response body'), 
                    'Exception should mention parsing failure: ' + e.getMessage());
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test UMIReactivateUserService processResponse with null response
     * Verifies that an exception is thrown when response is null and API is enabled
     */
    @IsTest
    static void testProcessResponseNullResponse() {
        
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange - Enable User Management API to test exception path
            // Delete existing org-level setting first, then create a new one with API enabled
            List<OrgSetting__c> existingSettings = [
                SELECT Id 
                FROM OrgSetting__c 
                WHERE SetupOwnerId = :UserInfo.getOrganizationId()
            ];
            if (!existingSettings.isEmpty()) {
                delete existingSettings;
            }
            
            // Create organization-level setting with API enabled (SkipUserManagementAPI__c = false)
            OrgSetting__c orgSetting = new OrgSetting__c(
                SetupOwnerId = UserInfo.getOrganizationId(),
                SkipUserManagementAPI__c = false  // false = don't skip API = API enabled
            );
            insert orgSetting;
            
            UMIReactivateUserService service = new UMIReactivateUserService();
            
            // Act & Assert
            Test.startTest();
            try {
                service.processResponse(null);
                Assert.fail('Should throw exception for null response when API is enabled');
            } catch (UMIReactivateUserService.UMIReactivateUserServiceException e) {
                Assert.isTrue(e.getMessage().contains('Failed to process response'), 
                    'Exception should mention failed response: ' + e.getMessage());
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test UMIReactivateUserService processResponse with blank body
     * Verifies that an exception is thrown when response has blank body
     */
    @IsTest
    static void testProcessResponseBlankBody() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange
            HttpResponse mockResponse = new HttpResponse();
            mockResponse.setStatusCode(200);
            mockResponse.setBody(''); // Blank body
            
            UMIReactivateUserService service = new UMIReactivateUserService();
            
            // Act & Assert
            Test.startTest();
            try {
                service.processResponse(mockResponse);
                Assert.fail('Should throw exception for blank response body');
            } catch (UMIReactivateUserService.UMIReactivateUserServiceException e) {
                Assert.isTrue(e.getMessage().contains('Failed to process response'), 
                    'Exception should mention failed response: ' + e.getMessage());
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test UMIReactivateUserService getMethod
     * Verifies that the correct HTTP method is returned
     */
    @IsTest
    static void testGetMethod() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange
            UMIReactivateUserService service = new UMIReactivateUserService();
            
            // Act
            Test.startTest();
            String method = service.getMethod();
            Test.stopTest();
            
            // Assert
            Assert.areEqual('PUT', method, 'HTTP method should be PUT');
        }
    }
    
    /**
     * @description Test UMIReactivateUserService getEndpoint
     * Verifies that the correct endpoint is returned
     */
    @IsTest
    static void testGetEndpoint() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange
            UMIReactivateUserService service = new UMIReactivateUserService();
            
            // Act
            Test.startTest();
            String endpoint = service.getEndpoint();
            Test.stopTest();
            
            // Assert
            Assert.areEqual('/ums/user/reactivate', endpoint, 'Endpoint should be /ums/user/reactivate');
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
     * @description Helper method to create a successful UserStatusRequestDTO
     * @return UserStatusRequestDTO The request DTO with test data
     */
    private static UserStatusRequestDTO getSuccessRequest() {
        UserStatusRequestDTO request = new UserStatusRequestDTO();
        request.setReferenceId('test-reference-123');
        request.setEmail('john.doe@example.com');
        return request;
    }

}