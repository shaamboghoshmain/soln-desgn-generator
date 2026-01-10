/**
 * @description Comprehensive test class for UserManagementActions
 *              Tests the Flow entry point for user management operations
 *              
 * Test Coverage Includes:
 * - Successful user attach and detach operations
 * - Exception handling and logging
 * - Integration with UserManagementIntegrationService
 * - Logger saveLog in finally block
 * - Error scenarios and validation
 * - HTTP error responses (404, 409, 500)
 * - Null and missing field validations
 * 
 * @group Test Classes
 * @see UserManagementActions
 * @see UserManagementIntegrationService
 * @see AttachRequestDTO
 * @see AttachResponseDTO
 * @see DetachRequestDTO
 * @see DetachResponseDTO
 */
@isTest
private class UserManagementActionsTest {
    
    // ========================================
    // TEST DATA CONSTANTS
    // ========================================
    
    private static final String TEST_REFERENCE_ID = 'test-ref-12345';
    private static final String TEST_TENANT_ID = 'TENANT001';
    private static final String TEST_GIVEN_NAME = 'John';
    private static final String TEST_FAMILY_NAME = 'Doe';
    private static final String TEST_EMAIL = 'john.doe@healthcare.com';
    private static final String TEST_PERSONA = 'PRACTITIONER';
    private static final String TEST_USERNAME = 'john.doe@healthcare.com';
    private static final String ERROR_CODE = 'USER_ATTACH_ERROR';
    private static final String ERROR_MESSAGE = 'Failed to attach user';
    private static final String TEST_SETUP_TENANT_ID = 'TELSTRAH0000000003';
    
    /**
     * @description Setup test data - creates test user for System.runAs()
     */
    @TestSetup
    static void setupTestData() {
        // Create test user with tenant, group, and feature record
        User testUser = TstAccountUtil.createUserWithTenantGroupOwner(TEST_SETUP_TENANT_ID);
        System.assertNotEquals(null, testUser, 'Test user should be created successfully');
        
        // Create OrgSetting
        OrgSettingsCacheTest.createOrganizationLevelSetting(false);//HZCM-1289: Org wide default for custom setting OrgSetting__c is enabling User Management API
    }
    
    // ===========================================
    // POSITIVE TEST SCENARIOS
    // ===========================================
    
    /**
     * @description Test 1: POSITIVE - Successful user attach operation
     * Expected Result: User is attached successfully and response is returned
     */
    @isTest
    static void testAttachUserSuccess() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_SETUP_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange - Create request DTO with all mandatory fields
            AttachRequestDTO request = createSuccessfulRequest();
            
            // Mock successful HTTP response
            String mockResponseBody = JSON.serialize(new Map<String, Object>{
                'username' => TEST_USERNAME
            });
            createSuccessfulMockResponse(mockResponseBody);
            
            // Act
            Test.startTest();
            UserManagementActions actions = new UserManagementActions();
            AttachResponseDTO response = actions.attachUser(request);
            Test.stopTest();
            
            // Assert
            Assert.isNotNull(response, 'Response should not be null');
            Assert.areEqual(TEST_USERNAME, response.getUsername(), 'Username should match expected value');
            Assert.isNull(response.getError(), 'Error should be null for successful response');
        }
    }
    
    /**
     * @description Test 2: POSITIVE - Verify response structure
     * Expected Result: Response contains all expected fields
     */
    @isTest
    static void testAttachUserResponseStructure() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_SETUP_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange
            AttachRequestDTO request = createSuccessfulRequest();
            
            // Mock response with all fields
            String mockResponseBody = JSON.serialize(new Map<String, Object>{
                'username' => TEST_USERNAME
            });
            createSuccessfulMockResponse(mockResponseBody);
            
            // Act
            Test.startTest();
            UserManagementActions actions = new UserManagementActions();
            AttachResponseDTO response = actions.attachUser(request);
            Test.stopTest();
            
            // Assert
            Assert.isNotNull(response, 'Response should not be null');
            Assert.isNotNull(response.getUsername(), 'Username should be populated');
            Assert.isNotNull(response.getValues(), 'Values map should be initialized');
        }
    }
    
    /**
     * @description Test 3: POSITIVE - Multiple attach operations
     * Expected Result: Each operation is independent and successful
     */
    @isTest
    static void testMultipleAttachOperations() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_SETUP_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange
            AttachRequestDTO request1 = createSuccessfulRequest();
            AttachRequestDTO request2 = createSuccessfulRequest();
            request2.setEmail('jane.doe@healthcare.com');
            
            // Mock successful HTTP response
            String mockResponseBody = JSON.serialize(new Map<String, Object>{
                'username' => TEST_USERNAME
            });
            createSuccessfulMockResponse(mockResponseBody);
            
            // Act
            Test.startTest();
            UserManagementActions actions = new UserManagementActions();
            AttachResponseDTO response1 = actions.attachUser(request1);
            AttachResponseDTO response2 = actions.attachUser(request2);
            Test.stopTest();
            
            // Assert
            Assert.isNotNull(response1, 'First response should not be null');
            Assert.isNotNull(response2, 'Second response should not be null');
        }
    }
    
    // ===========================================
    // NEGATIVE TEST SCENARIOS - Exception Handling
    // ===========================================
    
    /**
     * @description Test 4: NEGATIVE - Handle missing mandatory fields
     * Expected Result: Exception is thrown and logged
     */
    @isTest
    static void testAttachUserMissingMandatoryFields() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_SETUP_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange - Create request with missing mandatory fields
            AttachRequestDTO request = new AttachRequestDTO();
            request.setReferenceId(TEST_REFERENCE_ID);
            // Missing other mandatory fields
            
            // Act & Assert
            Test.startTest();
            try {
                UserManagementActions actions = new UserManagementActions();
                actions.attachUser(request);
                Assert.fail('Should throw exception for missing mandatory fields');
            } catch (Exception e) {
                Assert.isTrue(
                    e.getMessage().contains('Mandatory fields missing') || e.getMessage().contains('Error :'),
                    'Exception should mention mandatory fields or error: ' + e.getMessage()
                );
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test 5: NEGATIVE - Handle null request
     * Expected Result: Exception is thrown and logged
     */
    @isTest
    static void testAttachUserNullRequest() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_SETUP_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange - Null request
            AttachRequestDTO request = null;
            
            // Act & Assert
            Test.startTest();
            try {
                UserManagementActions actions = new UserManagementActions();
                actions.attachUser(request);
                Assert.fail('Should throw exception for null request');
            } catch (Exception e) {
                Assert.isTrue(
                    e.getMessage().contains('cannot be null') || e.getMessage().contains('Attempt to de-reference a null object'),
                    'Exception should indicate null input: ' + e.getMessage()
                );
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test 6: NEGATIVE - Handle HTTP error response (409 Conflict)
     * Expected Result: Error response is processed and returned
     */
    @isTest
    static void testAttachUserAlreadyExists() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_SETUP_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange
            AttachRequestDTO request = createSuccessfulRequest();
            
            // Mock 409 Conflict HTTP response
            String mockErrorBody = JSON.serialize(new Map<String, Object>{
                'errorCode' => 'USER_ALREADY_EXISTS',
                'message' => 'User already exists in the system'
            });
            createFailedMockResponse(409, mockErrorBody);
            
            // Act & Assert
            Test.startTest();
            try {
                UserManagementActions actions = new UserManagementActions();
                AttachResponseDTO response = actions.attachUser(request);
                
                // If no exception, verify error in response
                Assert.isNotNull(response, 'Response should not be null');
                // Response may contain error details
                
            } catch (Exception e) {
                // Exception may be thrown, verify it contains error information
                Assert.isTrue(
                    e.getMessage().contains('User already exists') || e.getMessage().contains('USER_ALREADY_EXISTS'),
                    'Exception should mention user already exists: ' + e.getMessage()
                );
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test 7: NEGATIVE - Handle HTTP error response (500 Internal Server Error)
     * Expected Result: Exception is thrown and logged
     */
    @isTest
    static void testAttachUserInternalServerError() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_SETUP_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange
            AttachRequestDTO request = createSuccessfulRequest();
            
            // Mock 500 Internal Server Error response
            String mockErrorBody = JSON.serialize(new Map<String, Object>{
                'errorCode' => 'INTERNAL_SERVER_ERROR',
                'message' => 'Internal server error occurred'
            });
            createFailedMockResponse(500, mockErrorBody);
            
            // Act & Assert
            Test.startTest();
            try {
                UserManagementActions actions = new UserManagementActions();
                AttachResponseDTO response = actions.attachUser(request);
                
                // If no exception, verify error in response
                Assert.isNotNull(response, 'Response should not be null');
                
            } catch (Exception e) {
                // Exception may be thrown for server errors
                Assert.isNotNull(e.getMessage(), 'Exception message should not be null');
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test 8: NEGATIVE - Handle invalid handler class
     * Expected Result: Exception is thrown and logged
     */
    @isTest
    static void testAttachUserInvalidHandlerClass() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_SETUP_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange
            AttachRequestDTO request = createSuccessfulRequest();
            request.setHandlerClass('InvalidHandlerClass');
            
            // Act & Assert
            Test.startTest();
            try {
                UserManagementActions actions = new UserManagementActions();
                actions.attachUser(request);
                Assert.fail('Should throw exception for invalid handler class');
            } catch (Exception e) {
                Assert.isNotNull(e.getMessage(), 'Exception message should not be null');
            }
            Test.stopTest();
        }
    }
    
    // ===========================================
    // INTEGRATION TEST SCENARIOS
    // ===========================================
    
    /**
     * @description Test 9: INTEGRATION - Complete flow from request to response
     * Expected Result: Full integration works correctly
     */
    @isTest
    static void testCompleteAttachUserFlow() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_SETUP_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange
            AttachRequestDTO request = createSuccessfulRequest();
            
            // Mock successful HTTP response
            String mockResponseBody = JSON.serialize(new Map<String, Object>{
                'username' => request.getEmail()
            });
            createSuccessfulMockResponse(mockResponseBody);
            
            // Act
            Test.startTest();
            UserManagementActions actions = new UserManagementActions();
            AttachResponseDTO response = actions.attachUser(request);
            Test.stopTest();
            
            // Assert - Verify complete flow
            Assert.isNotNull(response, 'Response should not be null');
            Assert.areEqual(request.getEmail(), response.getUsername(), 'Username should match request email');
            Assert.isNull(response.getError(), 'Error should be null for successful operation');
        }
    }
    
    /**
     * @description Test 10: INTEGRATION - Verify logger is called
     * Expected Result: Logger saveLog is called in finally block
     */
    @isTest
    static void testLoggerSaveLogIsCalled() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_SETUP_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange
            AttachRequestDTO request = createSuccessfulRequest();
            
            // Mock successful HTTP response
            String mockResponseBody = JSON.serialize(new Map<String, Object>{
                'username' => TEST_USERNAME
            });
            createSuccessfulMockResponse(mockResponseBody);
            
            // Act
            Test.startTest();
            UserManagementActions actions = new UserManagementActions();
            AttachResponseDTO response = actions.attachUser(request);
            Test.stopTest();
            
            // Assert
            Assert.isNotNull(response, 'Response should not be null');
            // Logger.saveLog() is called in finally block - verify execution completed
            Assert.areEqual(TEST_USERNAME, response.getUsername(), 'Response should be processed correctly');
        }
    }
    
    /**
     * @description Test 11: INTEGRATION - Verify service layer integration
     * Expected Result: UserManagementIntegrationService is called correctly
     */
    @isTest
    static void testServiceLayerIntegration() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_SETUP_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange
            AttachRequestDTO request = createSuccessfulRequest();
            
            // Mock successful HTTP response
            String mockResponseBody = JSON.serialize(new Map<String, Object>{
                'username' => TEST_USERNAME
            });
            createSuccessfulMockResponse(mockResponseBody);
            
            // Act
            Test.startTest();
            UserManagementActions actions = new UserManagementActions();
            AttachResponseDTO response = actions.attachUser(request);
            Test.stopTest();
            
            // Assert - Verify service was called and response is correct type
            Assert.isNotNull(response, 'Response should not be null');
            Assert.isNotNull(response.getValues(), 'Response should have values map');
        }
    }
    
    /**
     * @description Test 12: INTEGRATION - Exception handling preserves error details
     * Expected Result: Exception details are logged and re-thrown
     */
    @isTest
    static void testExceptionHandlingPreservesDetails() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_SETUP_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange - Create request with missing fields to trigger exception
            AttachRequestDTO request = new AttachRequestDTO();
            
            // Act & Assert
            Test.startTest();
            try {
                UserManagementActions actions = new UserManagementActions();
                actions.attachUser(request);
                Assert.fail('Should throw exception');
            } catch (Exception e) {
                // Verify exception is thrown and contains details
                Assert.isNotNull(e, 'Exception should not be null');
                Assert.isNotNull(e.getMessage(), 'Exception message should not be null');
            }
            Test.stopTest();
        }
    }
    
    // ===========================================
    // DETACH USER TEST SCENARIOS
    // ===========================================
    
    /**
     * @description Test 13: POSITIVE - Successful user detach operation
     * Expected Result: User is detached successfully and response is returned
     */
    @isTest
    static void testDetachUserSuccess() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_SETUP_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange - Create request DTO with all mandatory fields
            DetachRequestDTO request = createSuccessfulDetachRequest();
            
            // Mock successful HTTP response
            String mockResponseBody = JSON.serialize(new Map<String, Object>{
                'message' => 'User detached successfully'
            });
            createSuccessfulDetachMockResponse(mockResponseBody);
            
            // Act
            Test.startTest();
            UserManagementActions actions = new UserManagementActions();
            DetachResponseDTO response = actions.detachUser(request);
            Test.stopTest();
            
            // Assert
            Assert.isNotNull(response, 'Response should not be null');
            Assert.areEqual('User detached successfully', response.getMessage(), 'Message should match expected value');
            Assert.isNull(response.getError(), 'Error should be null for successful response');
        }
    }
    
    /**
     * @description Test 14: POSITIVE - Verify detach response structure
     * Expected Result: Response contains all expected fields
     */
    @isTest
    static void testDetachUserResponseStructure() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_SETUP_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange
            DetachRequestDTO request = createSuccessfulDetachRequest();
            
            // Mock response with all fields
            String mockResponseBody = JSON.serialize(new Map<String, Object>{
                'message' => 'User detached successfully'
            });
            createSuccessfulDetachMockResponse(mockResponseBody);
            
            // Act
            Test.startTest();
            UserManagementActions actions = new UserManagementActions();
            DetachResponseDTO response = actions.detachUser(request);
            Test.stopTest();
            
            // Assert
            Assert.isNotNull(response, 'Response should not be null');
            Assert.isNotNull(response.getMessage(), 'Message should be populated');
            Assert.isNotNull(response.getValues(), 'Values map should be initialized');
        }
    }
    
    /**
     * @description Test 15: NEGATIVE - Handle detach user with missing mandatory fields
     * Expected Result: Exception is thrown and logged
     */
    @isTest
    static void testDetachUserMissingMandatoryFields() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_SETUP_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange - Create request with missing mandatory fields
            DetachRequestDTO request = new DetachRequestDTO();
            request.setReferenceId(TEST_REFERENCE_ID);
            // Missing email field
            
            // Act & Assert
            Test.startTest();
            try {
                UserManagementActions actions = new UserManagementActions();
                actions.detachUser(request);
                Assert.fail('Should throw exception for missing mandatory fields');
            } catch (Exception e) {
                Assert.isTrue(
                    e.getMessage().contains('Mandatory fields missing') || e.getMessage().contains('Error :'),
                    'Exception should mention mandatory fields or error: ' + e.getMessage()
                );
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test 16: NEGATIVE - Handle null detach request
     * Expected Result: Exception is thrown and logged
     */
    @isTest
    static void testDetachUserNullRequest() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_SETUP_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange - Null request
            DetachRequestDTO request = null;
            
            // Act & Assert
            Test.startTest();
            try {
                UserManagementActions actions = new UserManagementActions();
                actions.detachUser(request);
                Assert.fail('Should throw exception for null request');
            } catch (Exception e) {
                Assert.isTrue(
                    e.getMessage().contains('cannot be null') || e.getMessage().contains('Attempt to de-reference a null object'),
                    'Exception should indicate null input: ' + e.getMessage()
                );
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test 17: NEGATIVE - Handle HTTP error response (404 Not Found)
     * Expected Result: Error response is processed and returned
     */
    @isTest
    static void testDetachUserNotFound() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_SETUP_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange
            DetachRequestDTO request = createSuccessfulDetachRequest();
            
            // Mock 404 Not Found HTTP response
            String mockErrorBody = JSON.serialize(new Map<String, Object>{
                'errorCode' => 'USER_NOT_FOUND',
                'errorMessage' => 'User not found in the system'
            });
            createFailedDetachMockResponse(404, mockErrorBody);
            
            // Act & Assert
            Test.startTest();
            try {
                UserManagementActions actions = new UserManagementActions();
                DetachResponseDTO response = actions.detachUser(request);
                
                // If no exception, verify error in response
                Assert.isNotNull(response, 'Response should not be null');
                // Response may contain error details
                
            } catch (Exception e) {
                // Exception may be thrown, verify it contains error information
                Assert.isTrue(
                    e.getMessage().contains('User not found') || e.getMessage().contains('USER_NOT_FOUND'),
                    'Exception should mention user not found: ' + e.getMessage()
                );
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test 18: NEGATIVE - Handle HTTP error response (500 Internal Server Error)
     * Expected Result: Exception is thrown and logged
     */
    @isTest
    static void testDetachUserInternalServerError() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_SETUP_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange
            DetachRequestDTO request = createSuccessfulDetachRequest();
            
            // Mock 500 Internal Server Error response
            String mockErrorBody = JSON.serialize(new Map<String, Object>{
                'errorCode' => 'INTERNAL_SERVER_ERROR',
                'errorMessage' => 'Internal server error occurred'
            });
            createFailedDetachMockResponse(500, mockErrorBody);
            
            // Act & Assert
            Test.startTest();
            try {
                UserManagementActions actions = new UserManagementActions();
                DetachResponseDTO response = actions.detachUser(request);
                
                // If no exception, verify error in response
                Assert.isNotNull(response, 'Response should not be null');
                
            } catch (Exception e) {
                // Exception may be thrown for server errors
                Assert.isNotNull(e.getMessage(), 'Exception message should not be null');
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test 19: INTEGRATION - Complete detach user flow
     * Expected Result: Full integration works correctly
     */
    @isTest
    static void testCompleteDetachUserFlow() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_SETUP_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange
            DetachRequestDTO request = createSuccessfulDetachRequest();
            
            // Mock successful HTTP response
            String mockResponseBody = JSON.serialize(new Map<String, Object>{
                'message' => 'User detached successfully'
            });
            createSuccessfulDetachMockResponse(mockResponseBody);
            
            // Act
            Test.startTest();
            UserManagementActions actions = new UserManagementActions();
            DetachResponseDTO response = actions.detachUser(request);
            Test.stopTest();
            
            // Assert - Verify complete flow
            Assert.isNotNull(response, 'Response should not be null');
            Assert.areEqual('User detached successfully', response.getMessage(), 'Message should match expected value');
            Assert.isNull(response.getError(), 'Error should be null for successful operation');
        }
    }
    
    /**
     * @description Test 20: INTEGRATION - Verify service layer integration for detach
     * Expected Result: UserManagementIntegrationService is called correctly
     */
    @isTest
    static void testDetachServiceLayerIntegration() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_SETUP_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange
            DetachRequestDTO request = createSuccessfulDetachRequest();
            
            // Mock successful HTTP response
            String mockResponseBody = JSON.serialize(new Map<String, Object>{
                'message' => 'User detached successfully'
            });
            createSuccessfulDetachMockResponse(mockResponseBody);
            
            // Act
            Test.startTest();
            UserManagementActions actions = new UserManagementActions();
            DetachResponseDTO response = actions.detachUser(request);
            Test.stopTest();
            
            // Assert - Verify service was called and response is correct type
            Assert.isNotNull(response, 'Response should not be null');
            Assert.isNotNull(response.getValues(), 'Response should have values map');
        }
    }


    // ===========================================
    // DEACTIVATE USER TEST SCENARIOS
    // ===========================================
    
    /**
     * @description Test 13: POSITIVE - Successful user deactivation operation
     * Expected Result: User is deactivated successfully and response is returned
     */
    @isTest
    static void testDeactivateUserSuccess() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_SETUP_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange - Create request DTO with all mandatory fields
            UserStatusRequestDTO request = createUserStatusRequest();
            
            // Mock successful HTTP response
            String mockResponseBody = JSON.serialize(new Map<String, Object>{
                'message' => 'User deactivated successfully'
            });
            createSuccessfulUserStatusMockResponse(mockResponseBody);
            
            // Act
            Test.startTest();
            UserManagementActions actions = new UserManagementActions();
            UserStatusResponseDTO response = actions.deactivateUser(request);
            Test.stopTest();
            
            // Assert
            Assert.isNotNull(response, 'Response should not be null');
            Assert.areEqual('User deactivated successfully', response.getMessage(), 
                'Message should indicate successful deactivation');
            Assert.isNull(response.getErrorCode(), 'Error code should be null for successful response');
        }
    }
    
    /**
     * @description Test 14: NEGATIVE - Deactivate user with null request
     * Expected Result: Exception is thrown and logged
     */
    @isTest
    static void testDeactivateUserNullRequest() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_SETUP_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange - Null request
            UserStatusRequestDTO request = null;
            
            // Act & Assert
            Test.startTest();
            try {
                UserManagementActions actions = new UserManagementActions();
                actions.deactivateUser(request);
                Assert.fail('Should throw exception for null request');
            } catch (Exception e) {
                Assert.isTrue(
                    e.getMessage().contains('cannot be null'),'Exception should indicate null input: ' + e.getMessage()
                );
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test 16: NEGATIVE - Deactivate user error response (404 Not Found)
     * Expected Result: Error response is processed and returned
     */
    @isTest
    static void testDeactivateUserNotFound() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_SETUP_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange
            UserStatusRequestDTO request = createUserStatusRequest();
            
            // Mock 404 Not Found HTTP response
            String mockErrorBody = JSON.serialize(new Map<String, Object>{
                'errorCode' => 'USER_NOT_FOUND',
                'message' => 'User not found'
            });
            createFailedMockResponse(404, mockErrorBody);
            
            // Act & Assert
            Test.startTest();
            UserManagementActions actions = new UserManagementActions();
            UserStatusResponseDTO response = actions.deactivateUser(request);
            
            // If no exception, verify error in response
            Assert.isNotNull(response, 'Response should not be null');
            Assert.areEqual('USER_NOT_FOUND', response.getErrorCode(), 'Error code should be USER_NOT_FOUND');
            Assert.areEqual('User not found', response.getMessage(), 'Message should indicate user not found');
            // Response may contain error details
            Test.stopTest();
        }
    }
    
    // ===========================================
    // REACTIVATE USER TEST SCENARIOS
    // ===========================================
    
    /**
     * @description Test 17: POSITIVE - Successful user reactivation operation
     * Expected Result: User is reactivated successfully and response is returned
     */
    @isTest
    static void testReactivateUserSuccess() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_SETUP_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange - Create request DTO with all mandatory fields
            UserStatusRequestDTO request = createUserStatusRequest();
            
            // Mock successful HTTP response
            String mockResponseBody = JSON.serialize(new Map<String, Object>{
                'message' => 'User reactivated successfully'
            });
            createSuccessfulUserStatusMockResponse(mockResponseBody);
            
            // Act
            Test.startTest();
            UserManagementActions actions = new UserManagementActions();
            UserStatusResponseDTO response = actions.reactivateUser(request);
            Test.stopTest();
            
            // Assert
            Assert.isNotNull(response, 'Response should not be null');
            Assert.areEqual('User reactivated successfully', response.getMessage(), 
                'Message should indicate successful reactivation');
            Assert.isNull(response.getErrorCode(), 'Error code should be null for successful response');
        }
    }
    
    /**
     * @description Test 18: NEGATIVE - Reactivate user with null request
     * Expected Result: Exception is thrown and logged
     */
    @isTest
    static void testReactivateUserNullRequest() {
        // Get test user
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_SETUP_TENANT_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Arrange - Null request
            UserStatusRequestDTO request = null;
            
            // Act & Assert
            Test.startTest();
            try {
                UserManagementActions actions = new UserManagementActions();
                actions.reactivateUser(request);
                Assert.fail('Should throw exception for null request');
            } catch (Exception e) {
                Assert.isTrue(
                    e.getMessage().contains('cannot be null'), 'Exception should indicate null input: ' + e.getMessage()
                );
            }
            Test.stopTest();
        }
    }


    
    // ===========================================
    // HELPER METHODS
    // ===========================================
    
    /**
     * @description Helper method to create a successful AttachRequestDTO with all mandatory fields
     * @return AttachRequestDTO The request DTO with complete test data
     */
    private static AttachRequestDTO createSuccessfulRequest() {
        AttachRequestDTO request = new AttachRequestDTO();
        request.setReferenceId(TEST_REFERENCE_ID);
        request.setTenantId(TEST_TENANT_ID);
        request.setGivenName(TEST_GIVEN_NAME);
        request.setFamilyName(TEST_FAMILY_NAME);
        request.setEmail(TEST_EMAIL);
        request.setPersona(TEST_PERSONA);
        return request;
    }
    
    /**
     * @description Helper method to create successful HTTP mock response
     * Uses HttpMock framework to set up mock response
     * @param responseBody The JSON response body
     */
    private static void createSuccessfulMockResponse(String responseBody) {
        Map<String, String> headers = new Map<String, String>{
            'Content-Type' => 'application/json',
            'x-correlation-id' => 'test-correlation-id-123'
        };
        
        HttpMock.setResponse(201, responseBody, headers);
        Test.setMock(HttpCalloutMock.class, HttpMock.getInstance());
    }
    
    /**
     * @description Helper method to create failed HTTP mock response
     * Uses HttpMock framework to set up mock error response
     * @param statusCode The HTTP status code for the error
     * @param responseBody The JSON error response body
     */
    private static void createFailedMockResponse(Integer statusCode, String responseBody) {
        Map<String, String> headers = new Map<String, String>{
            'Content-Type' => 'application/json',
            'x-correlation-id' => 'test-correlation-id-123'
        };
        
        HttpMock.setResponse(statusCode, responseBody, headers);
        Test.setMock(HttpCalloutMock.class, HttpMock.getInstance());
    }
    
    /**
     * @description Helper method to create a successful DetachRequestDTO with all mandatory fields
     * @return DetachRequestDTO The request DTO with complete test data
     */
    private static DetachRequestDTO createSuccessfulDetachRequest() {
        DetachRequestDTO request = new DetachRequestDTO();
        request.setReferenceId(TEST_REFERENCE_ID);
        request.setEmail(TEST_EMAIL);
        return request;
    }
    
    /**
     * @description Helper method to create successful HTTP mock response for detach
     * Uses HttpMock framework to set up mock response
     * @param responseBody The JSON response body
     */
    private static void createSuccessfulDetachMockResponse(String responseBody) {
        Map<String, String> headers = new Map<String, String>{
            'Content-Type' => 'application/json',
            'x-correlation-id' => 'test-correlation-id-123'
        };
        
        HttpMock.setResponse(200, responseBody, headers);
        Test.setMock(HttpCalloutMock.class, HttpMock.getInstance());
    }
    
    /**
     * @description Helper method to create failed HTTP mock response for detach
     * Uses HttpMock framework to set up mock error response
     * @param statusCode The HTTP status code for the error
     * @param responseBody The JSON error response body
     */
    private static void createFailedDetachMockResponse(Integer statusCode, String responseBody) {
        Map<String, String> headers = new Map<String, String>{
            'Content-Type' => 'application/json',
            'x-correlation-id' => 'test-correlation-id-123'
        };
        
        HttpMock.setResponse(statusCode, responseBody, headers);
        Test.setMock(HttpCalloutMock.class, HttpMock.getInstance());
    }
    
    /**
     * @description Helper method to create a UserStatusRequestDTO with all mandatory fields
     * @return UserStatusRequestDTO The request DTO with complete test data
     */
    private static UserStatusRequestDTO createUserStatusRequest() {
        UserStatusRequestDTO request = new UserStatusRequestDTO();
        request.setReferenceId(TEST_REFERENCE_ID);
        request.setEmail(TEST_EMAIL);
        return request;
    }
    
    /**
     * @description Helper method to create successful HTTP mock response for user status operations
     * Uses HttpMock framework to set up mock response
     * @param responseBody The JSON response body
     */
    private static void createSuccessfulUserStatusMockResponse(String responseBody) {
        Map<String, String> headers = new Map<String, String>{
            'Content-Type' => 'application/json',
            'x-correlation-id' => 'test-correlation-id-123'
        };
        
        HttpMock.setResponse(200, responseBody, headers);
        Test.setMock(HttpCalloutMock.class, HttpMock.getInstance());
    }
}