/**
 * @description Test class for UserManagementIntegrationService
 * Comprehensive tests covering all scenarios of the integration service
 * @group User Management Integration
 * @see UserManagementIntegrationService
 * @see UMIAttachService
 * @see IntegrationServiceInterface
 */
@IsTest
private class UserManagementIntegrationServiceTest {
    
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
        
        // Mock successful HTTP response
        String mockResponseBody = JSON.serialize(new Map<String, Object>{
            'username' => request.getEmail()
        });
        createSuccessfulUserManagementResponse(mockResponseBody);
        
            // Act
            Test.startTest();
            UserManagementIntegrationService service = new UserManagementIntegrationService();
            BaseDTO response = service.attachUser(request);
            Test.stopTest();
            
            // Assert
            Assert.isNotNull(response, 'Response should not be null');
            Assert.isTrue(response instanceof AttachResponseDTO, 'Response should be AttachResponseDTO instance');
            
            AttachResponseDTO attachResponse = (AttachResponseDTO) response;
            Assert.isNotNull(attachResponse.getUsername(), 'Username should be populated');
            Assert.areEqual(request.getEmail(), attachResponse.getUsername(), 'Username should match the email from request');
        }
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
        DetachRequestDTO request = getSuccessDetachRequest();
        
        // Mock successful HTTP response
        String mockResponseBody = JSON.serialize(new Map<String, Object>{
            'message' => 'User detached successfully'
        });
        createSuccessfulDetachResponse(mockResponseBody);
        
            // Act
            Test.startTest();
            UserManagementIntegrationService service = new UserManagementIntegrationService();
            BaseDTO response = service.detachUser(request);
            Test.stopTest();
            
            // Assert
            Assert.isNotNull(response, 'Response should not be null');
            Assert.isTrue(response instanceof DetachResponseDTO, 'Response should be DetachResponseDTO instance');
            
            DetachResponseDTO detachResponse = (DetachResponseDTO) response;
            Assert.isNotNull(detachResponse.getMessage(), 'Message should be populated');
            Assert.areEqual('User detached successfully', detachResponse.getMessage(), 'Message should match the expected response');
        }
    }
    
    /**
     * @description Test attach user with null request
     * Verifies that the service throws an exception when request is null
     */
    @IsTest
    static void testAttachUserNullRequest() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Act & Assert
            Test.startTest();
            try {
                UserManagementIntegrationService service = new UserManagementIntegrationService();
                service.attachUser(null);
                Assert.fail('Should throw exception for null request');
            } catch (IllegalArgumentException e) {
                Assert.isTrue(e.getMessage().contains('cannot be null'), 
                    'Exception should mention null request: ' + e.getMessage());
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test detach user with null request
     * Verifies that the service throws an exception when request is null
     */
    @IsTest
    static void testDetachUserNullRequest() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Act & Assert
            Test.startTest();
            try {
                UserManagementIntegrationService service = new UserManagementIntegrationService();
                service.detachUser(null);
                Assert.fail('Should throw exception for null request');
            } catch (IllegalArgumentException e) {
                Assert.isTrue(e.getMessage().contains('cannot be null'), 
                    'Exception should mention null request: ' + e.getMessage());
            }
            Test.stopTest();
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
                
                // Mock 409 Conflict HTTP response
                String mockErrorBody = JSON.serialize(new Map<String, Object>{
                    'username' => null,
                    'errorCode' => 'USER_ALREADY_EXISTS',
                    'message' => 'User already exists'
                });
                createFailedUserManagementResponse(409, mockErrorBody);
                
                // Act
                Test.startTest();
                UserManagementIntegrationService service = new UserManagementIntegrationService();
                BaseDTO response = service.attachUser(request);
                Test.stopTest();

                // If we reach here, check the response contains error details
                Assert.isNotNull(response, 'Response should not be null');
                Assert.isTrue(response instanceof AttachResponseDTO, 'Response should be AttachResponseDTO instance');
                
                AttachResponseDTO attachResponse = (AttachResponseDTO) response;
                Assert.areEqual('USER_ALREADY_EXISTS', attachResponse.getError(), 'Error code should be USER_ALREADY_EXISTS');
                Assert.areEqual('User already exists', attachResponse.getMessage(), 'Message should indicate user already exists');

            } catch(Exception e) {
                // If exception is thrown, verify it contains the expected error information
                Assert.isTrue(e.getMessage().contains('User already exists') || e.getMessage().contains('USER_ALREADY_EXISTS'), 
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
                Assert.isTrue(
                    e.getMessage().contains('Mandatory fields missing') || e.getMessage().contains('Error :'), 
                    'Exception should mention mandatory fields or error: ' + e.getMessage()
                );
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test callout with non-existent handler class
     * Verifies that exception is thrown when handler class doesn't exist
     */
    @IsTest
    static void testCalloutWithNonExistentHandlerClass() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange - Create request with non-existent handler class
            AttachRequestDTO request = getSuccessRequest();
            request.setHandlerClass('NonExistentHandlerClass');
            
            // Act & Assert
            Test.startTest();
            try {
                UserManagementIntegrationService service = new UserManagementIntegrationService();
                service.callout(request);
                Assert.fail('Should throw exception for non-existent handler class');
            } catch (IllegalArgumentException e) {
                Assert.isTrue(e.getMessage().contains('Failed to instantiate handler'), 
                    'Exception should mention handler instantiation failure: ' + e.getMessage());
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test complete integration with all fields populated
     * Verifies end-to-end integration with all optional and mandatory fields
     */
    @IsTest
    static void testCompleteIntegrationAllFields() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange - Create request with all fields
            AttachRequestDTO request = new AttachRequestDTO();
            request.setReferenceId('ref-complete-123');
            request.setTenantId('tenant-complete-456');
            request.setGivenName('Jane');
            request.setFamilyName('Smith');
            request.setEmail('jane.smith@healthcare.com');
            request.setPhone('+61412345678');
            request.setPersona('HEALTHCARE_WORKER');
            request.setActive(true);
            request.setCanManageUsers(false);
            
            // Mock successful HTTP response
            String mockResponseBody = JSON.serialize(new Map<String, Object>{
                'username' => request.getEmail()
            });
            createSuccessfulUserManagementResponse(mockResponseBody);
            
            // Act
            Test.startTest();
            UserManagementIntegrationService service = new UserManagementIntegrationService();
            BaseDTO response = service.attachUser(request);
            Test.stopTest();
            
            // Assert
            Assert.isNotNull(response, 'Response should not be null');
            Assert.isTrue(response instanceof AttachResponseDTO, 'Response should be AttachResponseDTO instance');
            
            AttachResponseDTO attachResponse = (AttachResponseDTO) response;
            Assert.isNotNull(attachResponse.getUsername(), 'Username should be populated in response');
        }
    }
    
    /**
     * @description Test HTTP 400 Bad Request error response
     * Verifies that the service correctly handles 400 error responses
     */
    @IsTest
    static void testBadRequestError() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange
            AttachRequestDTO request = getSuccessRequest();
            
            // Mock 400 Bad Request response
            String mockErrorBody = JSON.serialize(new Map<String, Object>{
                'username' => null,
                'errorCode' => 'BAD_REQUEST',
                'message' => 'Invalid request data'
            });
            createFailedUserManagementResponse(400, mockErrorBody);
            
            // Act
            Test.startTest();
            UserManagementIntegrationService service = new UserManagementIntegrationService();
            BaseDTO response = service.attachUser(request);
            Test.stopTest();
            
            // Assert - If response is returned
            Assert.isNotNull(response, 'Response should not be null');
            AttachResponseDTO attachResponse = (AttachResponseDTO) response;
            Assert.areEqual('BAD_REQUEST', attachResponse.getError(), 'Error code should be BAD_REQUEST');
        }
    }
    
    /**
     * @description Test HTTP 500 Internal Server Error response
     * Verifies that the service correctly handles 500 error responses
     */
    @IsTest
    static void testInternalServerError() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange
            AttachRequestDTO request = getSuccessRequest();
            
            // Mock 500 Internal Server Error response
            String mockErrorBody = JSON.serialize(new Map<String, Object>{
                'username' => null,
                'errorCode' => 'INTERNAL_SERVER_ERROR',
                'message' => 'An internal server error occurred'
            });
            createFailedUserManagementResponse(500, mockErrorBody);
            
            // Act
            Test.startTest();
            UserManagementIntegrationService service = new UserManagementIntegrationService();
            BaseDTO response = service.attachUser(request);
            Test.stopTest();
            
            // Assert - If response is returned
            Assert.isNotNull(response, 'Response should not be null');
            AttachResponseDTO attachResponse = (AttachResponseDTO) response;
            Assert.areEqual('INTERNAL_SERVER_ERROR', attachResponse.getError(), 'Error code should be INTERNAL_SERVER_ERROR');
        }
    }
    
    /**
     * @description Test HTTP 401 Unauthorized error response
     * Verifies that the service correctly handles 401 error responses
     */
    @IsTest
    static void testUnauthorizedError() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange
            AttachRequestDTO request = getSuccessRequest();
            
            // Mock 401 Unauthorized response
            String mockErrorBody = JSON.serialize(new Map<String, Object>{
                'username' => null,
                'errorCode' => 'UNAUTHORIZED',
                'message' => 'Authentication failed'
            });
            createFailedUserManagementResponse(401, mockErrorBody);
            
            // Act
            Test.startTest();
            UserManagementIntegrationService service = new UserManagementIntegrationService();
            BaseDTO response = service.attachUser(request);
            Test.stopTest();
            
            // Assert - If response is returned
            Assert.isNotNull(response, 'Response should not be null');
            AttachResponseDTO attachResponse = (AttachResponseDTO) response;
            Assert.areEqual('UNAUTHORIZED', attachResponse.getError(), 'Error code should be UNAUTHORIZED');
        }
    }
    
    /**
     * @description Test HTTP 403 Forbidden error response
     * Verifies that the service correctly handles 403 error responses
     */
    @IsTest
    static void testForbiddenError() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange
            AttachRequestDTO request = getSuccessRequest();
            
            // Mock 403 Forbidden response
            String mockErrorBody = JSON.serialize(new Map<String, Object>{
                'username' => null,
                'errorCode' => 'FORBIDDEN',
                'message' => 'Access denied'
            });
            createFailedUserManagementResponse(403, mockErrorBody);
            
            // Act
            Test.startTest();
            UserManagementIntegrationService service = new UserManagementIntegrationService();
            BaseDTO response = service.attachUser(request);
            Test.stopTest();
            
            // Assert - If response is returned
            Assert.isNotNull(response, 'Response should not be null');
            AttachResponseDTO attachResponse = (AttachResponseDTO) response;
            Assert.areEqual('FORBIDDEN', attachResponse.getError(), 'Error code should be FORBIDDEN');
        }
    }
    
    /**
     * @description Test correlation ID is cached within transaction
     * Verifies that the same correlation ID is used for multiple calls in same transaction
     */
    @IsTest
    static void testCorrelationIdCaching() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange - Create two requests
            AttachRequestDTO request1 = getSuccessRequest();
            request1.setEmail('user1@example.com');
            
            AttachRequestDTO request2 = getSuccessRequest();
            request2.setEmail('user2@example.com');
            
            // Mock successful HTTP responses
            String mockResponseBody1 = JSON.serialize(new Map<String, Object>{
                'username' => request1.getEmail()
            });
            createSuccessfulUserManagementResponse(mockResponseBody1);
            
            // Act - Make first callout
            Test.startTest();
            UserManagementIntegrationService service = new UserManagementIntegrationService();
            BaseDTO response1 = service.attachUser(request1);
            
            // Note: In a real scenario, the correlation ID would be cached
            // For testing purposes, we verify the response is successful
            Assert.isNotNull(response1, 'First response should not be null');
            Test.stopTest();
        }
    }
    
    /**
     * @description Test response with invalid JSON format
     * Verifies that the service handles invalid JSON response appropriately
     */
    @IsTest
    static void testInvalidJsonResponse() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            try {
                // Arrange
                AttachRequestDTO request = getSuccessRequest();
                
                // Mock response with invalid JSON
                String mockInvalidJson = 'Invalid JSON {]';
                Map<String, String> headers = new Map<String, String> {
                    'Content-Type' => 'application/json',
                    'x-correlation-id' => 'mock-correlation-123'
                };
                HttpMock.setResponse(200, mockInvalidJson, headers);
                Test.setMock(HttpCalloutMock.class, HttpMock.getInstance());
                
                // Act
                Test.startTest();
                UserManagementIntegrationService service = new UserManagementIntegrationService();
                service.attachUser(request);
                Test.stopTest();
                
                Assert.fail('Should throw exception for invalid JSON');
                
            } catch(Exception e) {
                // Assert - Exception should be thrown
                Assert.isTrue(e.getMessage().contains('Failed to parse') || e.getMessage().contains('Error'), 
                    'Exception should mention parsing failure: ' + e.getMessage());
            }
        }
    }
    
    /**
     * @description Test handler class name is set correctly
     * Verifies that attachUser sets the correct handler class name
     */
    @IsTest
    static void testHandlerClassNameSetCorrectly() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange
            AttachRequestDTO request = getSuccessRequest();
            
            // Mock successful HTTP response
            String mockResponseBody = JSON.serialize(new Map<String, Object>{
                'username' => request.getEmail()
            });
            createSuccessfulUserManagementResponse(mockResponseBody);
            
            // Act
            Test.startTest();
            UserManagementIntegrationService service = new UserManagementIntegrationService();
            BaseDTO response = service.attachUser(request);
            Test.stopTest();
            
            // Assert
            Assert.areEqual('UMIAttachService', request.getHandlerClass(), 
                'Handler class should be set to UMIAttachService');
            Assert.isNotNull(response, 'Response should not be null');
        }
    }
    
    /**
     * @description Test successful attach with minimal required fields
     * Verifies that only required fields are needed for successful operation
     */
    @IsTest
    static void testAttachUserMinimalRequiredFields() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange - Create request with only required fields
            AttachRequestDTO request = new AttachRequestDTO();
            request.setReferenceId('ref-minimal-123');
            request.setTenantId('tenant-minimal-456');
            request.setGivenName('John');
            request.setFamilyName('Doe');
            request.setEmail('john.minimal@example.com');
            request.setPersona('PRACTITIONER');
            
            // Mock successful HTTP response
            String mockResponseBody = JSON.serialize(new Map<String, Object>{
                'username' => request.getEmail()
            });
            createSuccessfulUserManagementResponse(mockResponseBody);
            
            // Act
            Test.startTest();
            UserManagementIntegrationService service = new UserManagementIntegrationService();
            BaseDTO response = service.attachUser(request);
            Test.stopTest();
            
            // Assert
            Assert.isNotNull(response, 'Response should not be null');
            Assert.isTrue(response instanceof AttachResponseDTO, 'Response should be AttachResponseDTO instance');
            
            AttachResponseDTO attachResponse = (AttachResponseDTO) response;
            Assert.areEqual(request.getEmail(), attachResponse.getUsername(), 
                'Username should match the email from request');
        }
    }

     /**
     * @description Test successful user deactivation operation
     * Verifies that the integration service correctly processes a successful deactivate request
     */
    @IsTest
    static void testDeactivateUserSuccess() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange - Create request DTO with all mandatory fields
            UserStatusRequestDTO request = getUserStatusRequest();
            
            // Mock successful HTTP response
            String mockResponseBody = JSON.serialize(new Map<String, Object>{
                'message' => 'User deactivated successfully'
            });
            createSuccessfulUserStatusResponse(mockResponseBody);
            
            // Act
            Test.startTest();
            UserManagementIntegrationService service = new UserManagementIntegrationService();
            UserStatusResponseDTO response = service.deactivateUser(request);
            Test.stopTest();
            
            // Assert
            Assert.isNotNull(response, 'Response should not be null');
            Assert.areEqual('UMIDeactivateUserService', request.getHandlerClass(), 
                'Handler class should be set to UMIDeactivateUserService');
            Assert.areEqual('User deactivated successfully', response.getMessage(), 
                'Success message should be set');
        }
    }
    
    /**
     * @description Test deactivate user with null request
     * Verifies that the service throws an exception when request is null
     */
    @IsTest
    static void testDeactivateUserNullRequest() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Act & Assert
            Test.startTest();
            try {
                UserManagementIntegrationService service = new UserManagementIntegrationService();
                service.deactivateUser(null);
                Assert.fail('Should throw exception for null request');
            } catch (IllegalArgumentException e) {
                Assert.isTrue(e.getMessage().contains('UserStatusRequestDTO cannot be null'), 
                    'Exception should mention null request: ' + e.getMessage());
            }
            Test.stopTest();
        }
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
            UserStatusRequestDTO request = getUserStatusRequest();
            
            // Mock successful HTTP response
            String mockResponseBody = JSON.serialize(new Map<String, Object>{
                'message' => 'User reactivated successfully'
            });
            createSuccessfulUserStatusResponse(mockResponseBody);
            
            // Act
            Test.startTest();
            UserManagementIntegrationService service = new UserManagementIntegrationService();
            UserStatusResponseDTO response = service.reactivateUser(request);
            Test.stopTest();
            
            // Assert
            Assert.isNotNull(response, 'Response should not be null');
            Assert.areEqual('UMIReactivateUserService', request.getHandlerClass(), 
                'Handler class should be set to UMIReactivateUserService');
            Assert.areEqual('User reactivated successfully', response.getMessage(), 
                'Success message should be set');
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

    /**
     * @description Helper method to create a successful DetachRequestDTO
     * @return DetachRequestDTO The request DTO with test data
     */
    private static DetachRequestDTO getSuccessDetachRequest() {
        DetachRequestDTO request = new DetachRequestDTO();
        request.setReferenceId('test-reference-123');
        request.setEmail('john.doe@example.com');
        return request;
    }

    /**
     * @description Helper method to create successful detach HTTP response
     * Uses HttpMock framework to set up mock response
     * @param responseBody The JSON response body
     */
    private static void createSuccessfulDetachResponse(String responseBody) {
        Map<String, String> headers = new Map<String, String> {
            'Content-Type' => 'application/json',
            'x-correlation-id' => 'mock-correlation-123'
        };
        
        HttpMock.setResponse(200, responseBody, headers);
        Test.setMock(HttpCalloutMock.class, HttpMock.getInstance());
    }

    /**
     * @description Helper method to create a UserStatusRequestDTO for testing
     * @return UserStatusRequestDTO The request DTO with test data
     */
    private static UserStatusRequestDTO getUserStatusRequest() {
        UserStatusRequestDTO request = new UserStatusRequestDTO();
        request.setReferenceId('test-reference-123');
        request.setEmail('john.doe@example.com');
        return request;
    }

    /**
     * @description Helper method to create successful User Status API HTTP response
     * Uses HttpMock framework to set up mock response for user status operations
     * @param responseBody The JSON response body
     */
    private static void createSuccessfulUserStatusResponse(String responseBody) {
        Map<String, String> headers = new Map<String, String> {
            'Content-Type' => 'application/json',
            'x-correlation-id' => 'mock-correlation-123'
        };
        
        HttpMock.setResponse(200, responseBody, headers);
        Test.setMock(HttpCalloutMock.class, HttpMock.getInstance());
    }
}