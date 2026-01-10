/**
 * @description Test class for UMIAttachService and UserManagementIntegrationService
 * Tests the User Management Integration API callout functionality
 * @group User Management Integration
 * @see UMIAttachService
 * @see UserManagementIntegrationService
 * @see UserManagementActions
 */
@IsTest
private class UMIAttachServiceTest {
    
    private static final String TEST_TENANT_ID = 'TELSTRAH0000000003';
    
    /**
     * @description Setup test data - creates test user for System.runAs()
     */
    @TestSetup
    static void setupTestData() {
        // Create test user with tenant, group, and feature record
        User testUser = TstAccountUtil.createUserWithTenantGroupOwner(TEST_TENANT_ID);
        System.Assert.isNotNull(testUser, 'Test user should be created successfully');
        // Create OrgSetting
        OrgSettingsCacheTest.createOrganizationLevelSetting(false);//HZCM-1289: Org wide default for custom setting OrgSetting__c is enabling User Management API
    }
    
    /**
     * @description Test successful user attach operation
     * Verifies that the integration service correctly processes a successful attach request
     */
    @IsTest
    static void testAttachUserSuccess() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange - Create request DTO with all mandatory fields
            AttachRequestDTO request = getSuccessRequest();
            
            // Mock successful HTTP response using AttachResponseDTO
            AttachResponseDTO mockResponse = new AttachResponseDTO();
            mockResponse.setUsername(request.getEmail());
            String mockResponseBody = JSON.serialize(mockResponse.getValues());
            createSuccessfulUserManagementResponse(mockResponseBody);
            
            // Act
            Test.startTest();
            BaseDTO response = new UserManagementIntegrationService().attachUser(request);
            Test.stopTest();
            
            // Assert
            Assert.isNotNull(response, 'Response should not be null');
            Assert.isTrue(response instanceof AttachResponseDTO, 'Response should be AttachResponseDTO instance');
            
            AttachResponseDTO attachResponse = (AttachResponseDTO) response;
            Assert.isNotNull(attachResponse.getCorrelationId(), 'Correlation ID should be populated');
            Assert.areEqual(201,attachResponse.getStatusCode(),'Status Code must be 201');
            Assert.isNotNull(attachResponse.getUsername(), 'Username should be populated');
            Assert.areEqual(request.getEmail(), attachResponse.getUsername(), 'Username should match the email from request');
            Assert.areEqual(false, request.getCanManageUsers(), 'Can Manage Users should match the request');
            Assert.areEqual(true, request.getActive(), 'Active should match the request');
            Assert.areEqual('+61412345678', request.getPhone(), 'Phone should match the request');
        }
    }

    /**HZCM-1289: cover UMI Attach Service with mock response
     * @description Test successful user attach operation with mock response
     * Verifies that the integration service correctly processes a successful attach request with mock response
     */
    @IsTest
    static void testAttachUserSuccessWithMockResponse() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        OrgSetting__c orgLevelSetting = new OrgSetting__c(
             SetupOwnerId = testUser.Id,
             SkipUserManagementAPI__c = true
         );
        insert orgLevelSetting;
        
        System.runAs(testUser) {
            // Arrange - Create request DTO with all mandatory fields
            AttachRequestDTO request = getSuccessRequest();

            Test.startTest();
            AttachResponseDTO response = new UserManagementIntegrationService().attachUser(request);
            Test.stopTest();

            System.assertEquals(request.getEmail(), response.getUsername(), 'Username should match the reference ID from request');
            System.assertEquals(201, response.getStatusCode(), 'Status Code must be 201');

        }
    }
    
    /**
     * @description Test user already exists scenario
     * Verifies that the integration service correctly handles when a user already exists (409 Conflict)
     */
    @IsTest
    static void testUserAlreadyExists() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            try {

                // Arrange - Create request DTO with all mandatory fields
                AttachRequestDTO request = getSuccessRequest();
                
                // Mock 409 Conflict HTTP response using AttachResponseDTO
                AttachResponseDTO mockErrorResponse = new AttachResponseDTO();
                mockErrorResponse.setError('USER_ALREADY_EXISTS');
                mockErrorResponse.setMessage('User already exists');
                String mockErrorBody = JSON.serialize(mockErrorResponse.getValues());
                createFailedUserManagementResponse(409, mockErrorBody);
                
                // Act
                Test.startTest();
                BaseDTO response = new UserManagementIntegrationService().attachUser(request);
                Test.stopTest();

                // If we reach here, check the response contains error details
                Assert.isNotNull(response, 'Response should not be null');
                Assert.isTrue(response instanceof AttachResponseDTO, 'Response should be AttachResponseDTO instance');
                
                AttachResponseDTO attachResponse = (AttachResponseDTO) response;
                Assert.areEqual('USER_ALREADY_EXISTS', attachResponse.getError(), 'Error code should be USER_ALREADY_EXISTS');
                Assert.areEqual('User already exists', attachResponse.getMessage(), 'Message should indicate user already exists');

            } catch(Exception e) {
                // If exception is thrown, verify it contains the expected error information
                Assert.isTrue(e.getMessage().contains('USER_ALREADY_EXISTS'), 
                    'Exception should mention user already exists: ' + e.getMessage());
            }
        }
    }
    
    /**
     * @description Test attach user with missing mandatory fields
     * Verifies that the service throws an exception when mandatory fields are missing
     */
    @IsTest
    static void testAttachUserMissingMandatoryFields() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange - Create request with missing mandatory fields
            AttachRequestDTO request = new AttachRequestDTO();
            
            // Act & Assert
            Test.startTest();
            try {
                UserManagementIntegrationService service = new UserManagementIntegrationService();
                service.attachUser(request);
                Assert.fail('Should throw exception for missing mandatory fields');
            } catch (IllegalArgumentException e) {
                Assert.isTrue(e.getMessage().contains('Mandatory fields missing'), 
                    'Exception should mention mandatory fields: ' + e.getMessage());
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test UMIAttachService buildPayload method
     * Verifies that the payload is correctly built from the request DTO
     */
    @IsTest
    static void testBuildPayload() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange
            AttachRequestDTO request = getSuccessRequest();
            UMIAttachService service = new UMIAttachService();
            
            // Act
            Test.startTest();
            String payload = service.buildPayload(request);
            Test.stopTest();
            
            // Assert
            Assert.isNotNull(payload, 'Payload should not be null');
            Assert.isTrue(payload.contains('john.doe@example.com'), 'Payload should contain email');
            Assert.isTrue(payload.contains('test-reference-123'), 'Payload should contain reference ID');
            Assert.isTrue(payload.contains('PRACTITIONER'), 'Payload should contain persona');
        }
    }
    
    /**
     * @description Test UMIAttachService buildPayload with invalid input
     * Verifies that an exception is thrown when input is not AttachRequestDTO
     */
    @IsTest
    static void testBuildPayloadInvalidInput() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange
            BaseDTO invalidInput = new AttachResponseDTO(); // Wrong DTO type
            UMIAttachService service = new UMIAttachService();
            
            // Act & Assert
            Test.startTest();
            try {
                service.buildPayload(invalidInput);
                Assert.fail('Should throw exception for invalid input type');
            } catch (IllegalArgumentException e) {
                Assert.isTrue(e.getMessage().contains('AttachRequestDTO'), 
                    'Exception should mention expected input type: ' + e.getMessage());
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test UMIAttachService processResponse method
     * Verifies that the HTTP response is correctly processed into AttachResponseDTO
     */
    @IsTest
    static void testProcessResponse() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange
            HttpResponse mockResponse = new HttpResponse();
            mockResponse.setBody('{"username":null,"errorCode":"USER_VALIDATION_FAILED","message":"User Email Id must be provided"}');
            
            UMIAttachService service = new UMIAttachService();
            
            // Act
            Test.startTest();
            BaseDTO result = service.processResponse(mockResponse);
            Test.stopTest();
            
            // Assert
            Assert.isNotNull(result, 'Result should not be null');
            Assert.isTrue(result instanceof AttachResponseDTO, 'Result should be AttachResponseDTO instance');

            AttachResponseDTO responseDto = (AttachResponseDTO) result;
            Assert.areEqual(null, responseDto.getUsername(), 'Username should be null');
            Assert.areEqual('USER_VALIDATION_FAILED', responseDto.getError(), 'Error should be extracted from response');
            Assert.areEqual('User Email Id must be provided', responseDto.getMessage(), 'Message should be extracted from response');
        }
    }
    
    /**
     * @description Test UMIAttachService processResponse with invalid JSON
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
            
            
            // Act & Assert
            Test.startTest();
            try {
                UMIAttachService service = new UMIAttachService();
                service.processResponse(mockResponse);
                Assert.fail('Should throw exception for invalid JSON');
            } catch (IllegalArgumentException e) {
                Assert.isTrue(e.getMessage().contains('Failed to parse response body'), 
                    'Exception should mention parsing failure: ' + e.getMessage());
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test UMIAttachService getMethod
     * Verifies that the correct HTTP method is returned
     */
    @IsTest
    static void testGetMethod() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange
            UMIAttachService service = new UMIAttachService();
            
            // Act
            Test.startTest();
            String method = service.getMethod();
            Test.stopTest();
            
            // Assert
            Assert.areEqual('POST', method, 'HTTP method should be POST');
        }
    }
    
    /**
     * @description Test UMIAttachService getEndpoint
     * Verifies that the correct endpoint is returned
     */
    @IsTest
    static void testGetEndpoint() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange
            UMIAttachService service = new UMIAttachService();
            
            // Act
            Test.startTest();
            String endpoint = service.getEndpoint();
            Test.stopTest();
            
            // Assert
            Assert.areEqual('/ums/user/attach', endpoint, 'Endpoint should be /ums/user/attach');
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
                AttachRequestDTO request = getSuccessRequest();
                
                // Mock 500 Internal Server Error HTTP response using AttachResponseDTO
                AttachResponseDTO mockErrorResponse = new AttachResponseDTO();
                mockErrorResponse.setError('');
                mockErrorResponse.setMessage('');
                String mockErrorBody = JSON.serialize(mockErrorResponse.getValues());
                createFailedUserManagementResponse(500, mockErrorBody);
                
                // Act
                Test.startTest();
                BaseDTO response = new UserManagementIntegrationService().attachUser(request);
                Test.stopTest();

                // Assert - If we reach here, check the response contains error details
                Assert.isNotNull(response, 'Response should not be null');
                Assert.isTrue(response instanceof AttachResponseDTO, 'Response should be AttachResponseDTO instance');
                
                AttachResponseDTO attachResponse = (AttachResponseDTO) response;
                Assert.areEqual(500, attachResponse.getStatusCode(), 'Status code should be 500');

            } catch(Exception e) {
                // If exception is thrown, verify it contains appropriate error information
                Assert.isTrue(e.getMessage().contains('Response must contain either username (success)'),'Exception should mention response must contain either username (success) or errorCode+message (error): ' + e.getMessage());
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
        
        HttpMock.setResponse(201, responseBody, headers);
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
     * @description Helper method to create a successful AttachRequestDTO
     * @return AttachRequestDTO The request DTO with test data
     */
    private static AttachRequestDTO getSuccessRequest() {
        AttachRequestDTO request = new AttachRequestDTO();
        request.setReferenceId('test-reference-123');
        request.setTenantId('TENANT001');
        request.setGivenName('John');
        request.setFamilyName('Doe');
        request.setEmail('john.doe@example.com');
        request.setPersona('PRACTITIONER');
        request.setCanManageUsers(false);
        request.setActive(true);
        request.setPhone('+61412345678');
        return request;
    }
}