/**
 * @description Comprehensive test class for AddUserUtility following Salesforce Test Framework standards.
 *              Tests all CRUD operations on UserProvisioningStaging__c records used in user provisioning workflows.
 *              
 *              Test Coverage Areas:
 *              
 *              1. Staging Record Creation:
 *                 - Single record creation (createStaging)
 *                 - Bulk record creation (createStagingRecords)
 *                 - Null/empty list handling
 *              
 *              2. Stage and Status Updates:
 *                 - Generic stage/status updates (updateStageAndStatus)
 *                 - IDP success updates (updateIDPCreationSuccess)
 *                 - Person Account creation updates (updateHCPersonAccountCreated)
 *                 - Failure updates (updateStagingFailure)
 *                 - Failure with stage updates (updateStagingFailureWithStage)
 *                 - Dynamic field updates (updateStagingFields)
 *              
 *              3. Error Handling:
 *                 - Null staging ID handling (graceful failure)
 *                 - Null/empty map handling in updateStagingFields
 *                 - Bulk operations with multiple records
 *              
 *              4. Data Integrity:
 *                 - Verifies all field updates are persisted correctly
 *                 - Validates correlation IDs are stored
 *                 - Confirms error messages and flags are set appropriately
 *              
 *              All methods use SYSTEM_MODE for data access and follow DRY principles with helper methods.
 *              Test data is created using TstAccountUtil framework for consistency.
 *              
 * @group User Provisioning Tests
 * @see AddUserUtility
 * @see UserProvisioningStaging__c
 * @see TstAccountUtil
 */
@IsTest
private class AddUserUtilityTest {
    
    private static final String TEST_TENANT_ID = 'TEST_TENANT_STL';
    private static final String TEST_INPUT_JSON = '{"firstName":"Test","lastName":"User"}';
    private static final String TEST_IDP_USER_ID = 'testuser@example.com';
    private static final String TEST_CORRELATION_ID = 'corr-12345';
    private static final String TEST_ERROR_MESSAGE = 'Test error message';
    
    /**
     * @description Test setup method to create required test data
     */
    @TestSetup
    static void setupTestData() {
        // Create test user and tenant - test data is created as needed in individual tests
        User TEST_USER_ADMIN = TstAccountUtil.createUserWithTenantGroupOwner(TEST_TENANT_ID);
        System.assertNotEquals(null, TEST_USER_ADMIN, 'Test user should be created');
    }
    
    /**
     * @description Helper method to get test user
     */
    private static User getTestUserAdmin() {
        return [SELECT Id FROM User WHERE LastName='TestUserRecord' LIMIT 1];
    }
    
    /**
     * @description Helper method to get test tenant
     */
    private static Tenant__c getTestTenant() {
        return [SELECT Id, TenantID__c FROM Tenant__c WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
    }
    
    /**
     * @description Test successful creation of UserProvisioningStaging record
     */
    @IsTest
    static void testCreateStaging() {
        User testAdmin = getTestUserAdmin();
        Tenant__c testTenant = getTestTenant();
        
        Test.startTest();
        System.runAs(testAdmin) {
            Id stagingId = AddUserUtility.createStaging(
                testTenant.Id,
                AddUserUtility.STAGE_CREATE_USER_IDP,
                AddUserUtility.STATUS_IN_PROGRESS,
                TEST_INPUT_JSON
            );
            
            Assert.isNotNull(stagingId, 'Staging ID should not be null');
            
            // Verify record was created correctly
            UserProvisioningStaging__c staging = [
                SELECT Id, TenantId__c, Stage__c, ProcessingStatus__c, InputJSON__c
                FROM UserProvisioningStaging__c
                WHERE Id = :stagingId
                WITH SYSTEM_MODE
            ];
            
            Assert.areEqual(testTenant.Id, staging.TenantId__c, 'Tenant ID should match');
            Assert.areEqual(AddUserUtility.STAGE_CREATE_USER_IDP, staging.Stage__c, 'Stage should match');
            Assert.areEqual(AddUserUtility.STATUS_IN_PROGRESS, staging.ProcessingStatus__c, 'Status should match');
            Assert.areEqual(TEST_INPUT_JSON, staging.InputJSON__c, 'Input JSON should match');
        }
        Test.stopTest();
    }
    
    /**
     * @description Test updateStageAndStatus method
     */
    @IsTest
    static void testUpdateStageAndStatus() {
        User testAdmin = getTestUserAdmin();
        Tenant__c testTenant = getTestTenant();
        
        System.runAs(testAdmin) {
            // Create staging record
            Id stagingId = AddUserUtility.createStaging(
                testTenant.Id,
                AddUserUtility.STAGE_CREATE_USER_IDP,
                AddUserUtility.STATUS_IN_PROGRESS,
                null
            );
            
            Test.startTest();
            // Update stage and status
            AddUserUtility.updateStageAndStatus(
                stagingId,
                AddUserUtility.STAGE_USER_CREATED_IDP,
                AddUserUtility.STATUS_IN_PROGRESS
            );
            Test.stopTest();
            
            // Verify update
            UserProvisioningStaging__c staging = [
                SELECT Stage__c, ProcessingStatus__c
                FROM UserProvisioningStaging__c
                WHERE Id = :stagingId
                WITH SYSTEM_MODE
            ];
            
            Assert.areEqual(AddUserUtility.STAGE_USER_CREATED_IDP, staging.Stage__c, 'Stage should be updated');
            Assert.areEqual(AddUserUtility.STATUS_IN_PROGRESS, staging.ProcessingStatus__c, 'Status should be updated');
        }
    }
    
    /**
     * @description Test updateIDPCreationSuccess method
     */
    @IsTest
    static void testUpdateIDPCreationSuccess() {
        User testAdmin = getTestUserAdmin();
        Tenant__c testTenant = getTestTenant();
        
        System.runAs(testAdmin) {
            // Create staging record
            Id stagingId = AddUserUtility.createStaging(
                testTenant.Id,
                AddUserUtility.STAGE_CREATE_USER_IDP,
                AddUserUtility.STATUS_IN_PROGRESS,
                null
            );
            
            Test.startTest();
            // Update with IDP success details
            AddUserUtility.updateIDPCreationSuccess(
                stagingId,
                TEST_IDP_USER_ID,
                TEST_CORRELATION_ID,
                TEST_INPUT_JSON
            );
            Test.stopTest();
            
            // Verify update
            UserProvisioningStaging__c staging = [
                SELECT Stage__c, ProcessingStatus__c, CreatedIDPUserID__c, 
                       CorrelationID__c, HasError__c, InputJSON__c
                FROM UserProvisioningStaging__c
                WHERE Id = :stagingId
                WITH SYSTEM_MODE
            ];
            
            Assert.areEqual(AddUserUtility.STAGE_USER_CREATED_IDP, staging.Stage__c, 'Stage should be User Created in IDP');
            Assert.areEqual(AddUserUtility.STATUS_IN_PROGRESS, staging.ProcessingStatus__c, 'Status should be In Progress');
            Assert.areEqual(TEST_IDP_USER_ID, staging.CreatedIDPUserID__c, 'IDP User ID should match');
            Assert.areEqual(TEST_CORRELATION_ID, staging.CorrelationID__c, 'Correlation ID should match');
            Assert.areEqual(false, staging.HasError__c, 'HasError should be false');
            Assert.areEqual(TEST_INPUT_JSON, staging.InputJSON__c, 'Input JSON should match');
        }
    }
    
    /**
     * @description Test updateHCPersonAccountCreated method
     */
    @IsTest
    static void testUpdateHCPersonAccountCreated() {
        User testAdmin = getTestUserAdmin();
        Tenant__c testTenant = getTestTenant();
        
        System.runAs(testAdmin) {
            // Create test Person Account
            List<Account> testAccounts = TstAccountUtil.createTestAccounts(1);
            insert testAccounts;
            Id personAccountId = testAccounts[0].Id;
            
            // Create staging record
            Id stagingId = AddUserUtility.createStaging(
                testTenant.Id,
                AddUserUtility.STAGE_CREATE_PERSON_ACCOUNT,
                AddUserUtility.STATUS_IN_PROGRESS,
                null
            );
            
            Test.startTest();
            // Update with Person Account details
            AddUserUtility.updateHCPersonAccountCreated(stagingId, personAccountId);
            Test.stopTest();
            
            // Verify update
            UserProvisioningStaging__c staging = [
                SELECT Stage__c, ProcessingStatus__c, CreatedHCPersonAccount__c
                FROM UserProvisioningStaging__c
                WHERE Id = :stagingId
                WITH SYSTEM_MODE
            ];
            
            Assert.areEqual(AddUserUtility.STAGE_CREATE_USER_IN_HC, staging.Stage__c, 'Stage should be Create User in HC');
            Assert.areEqual(AddUserUtility.STATUS_IN_PROGRESS, staging.ProcessingStatus__c, 'Status should be In Progress');
            Assert.areEqual(personAccountId, staging.CreatedHCPersonAccount__c, 'Person Account ID should match');
        }
    }
    
    /**
     * @description Test updateStagingFailure method
     */
    @IsTest
    static void testUpdateStagingFailure() {
        User testAdmin = getTestUserAdmin();
        Tenant__c testTenant = getTestTenant();
        
        System.runAs(testAdmin) {
            // Create staging record
            Id stagingId = AddUserUtility.createStaging(
                testTenant.Id,
                AddUserUtility.STAGE_CREATE_USER_IDP,
                AddUserUtility.STATUS_IN_PROGRESS,
                null
            );
            
            Test.startTest();
            // Update with failure details
            AddUserUtility.updateStagingFailure(
                stagingId,
                TEST_ERROR_MESSAGE,
                TEST_CORRELATION_ID
            );
            Test.stopTest();
            
            // Verify update
            UserProvisioningStaging__c staging = [
                SELECT ProcessingStatus__c, HasError__c, ErrorMessage__c, CorrelationID__c
                FROM UserProvisioningStaging__c
                WHERE Id = :stagingId
                WITH SYSTEM_MODE
            ];
            
            Assert.areEqual(AddUserUtility.STATUS_FAILED, staging.ProcessingStatus__c, 'Status should be Failed');
            Assert.areEqual(true, staging.HasError__c, 'HasError should be true');
            Assert.areEqual(TEST_ERROR_MESSAGE, staging.ErrorMessage__c, 'Error message should match');
            Assert.areEqual(TEST_CORRELATION_ID, staging.CorrelationID__c, 'Correlation ID should match');
        }
    }
    
    /**
     * @description Test updateStagingFailureWithStage method
     */
    @IsTest
    static void testUpdateStagingFailureWithStage() {
        User testAdmin = getTestUserAdmin();
        Tenant__c testTenant = getTestTenant();
        
        System.runAs(testAdmin) {
            // Create staging record
            Id stagingId = AddUserUtility.createStaging(
                testTenant.Id,
                AddUserUtility.STAGE_CREATE_USER_IDP,
                AddUserUtility.STATUS_IN_PROGRESS,
                null
            );
            
            Test.startTest();
            // Update with failure details including stage
            AddUserUtility.updateStagingFailureWithStage(
                stagingId,
                AddUserUtility.STAGE_CREATE_PERSON_ACCOUNT,
                TEST_ERROR_MESSAGE,
                null
            );
            Test.stopTest();
            
            // Verify update
            UserProvisioningStaging__c staging = [
                SELECT Stage__c, ProcessingStatus__c, HasError__c, ErrorMessage__c
                FROM UserProvisioningStaging__c
                WHERE Id = :stagingId
                WITH SYSTEM_MODE
            ];
            
            Assert.areEqual(AddUserUtility.STAGE_CREATE_PERSON_ACCOUNT, staging.Stage__c, 'Stage should be updated');
            Assert.areEqual(AddUserUtility.STATUS_FAILED, staging.ProcessingStatus__c, 'Status should be Failed');
            Assert.areEqual(true, staging.HasError__c, 'HasError should be true');
            Assert.areEqual(TEST_ERROR_MESSAGE, staging.ErrorMessage__c, 'Error message should match');
        }
    }
    
    /**
     * @description Test updateStagingFailureWithStage with correlation ID
     */
    @IsTest
    static void testUpdateStagingFailureWithStageWithCorrelationId() {
        User testAdmin = getTestUserAdmin();
        Tenant__c testTenant = getTestTenant();
        
        System.runAs(testAdmin) {
            // Create staging record
            Id stagingId = AddUserUtility.createStaging(
                testTenant.Id,
                AddUserUtility.STAGE_CREATE_USER_IDP,
                AddUserUtility.STATUS_IN_PROGRESS,
                null
            );
            
            Test.startTest();
            // Update with failure details including stage and correlation ID
            AddUserUtility.updateStagingFailureWithStage(
                stagingId,
                AddUserUtility.STAGE_USER_CREATED_IDP,
                TEST_ERROR_MESSAGE,
                TEST_CORRELATION_ID
            );
            Test.stopTest();
            
            // Verify update
            UserProvisioningStaging__c staging = [
                SELECT Stage__c, ProcessingStatus__c, HasError__c, ErrorMessage__c, CorrelationID__c
                FROM UserProvisioningStaging__c
                WHERE Id = :stagingId
                WITH SYSTEM_MODE
            ];
            
            Assert.areEqual(AddUserUtility.STAGE_USER_CREATED_IDP, staging.Stage__c, 'Stage should be updated');
            Assert.areEqual(AddUserUtility.STATUS_FAILED, staging.ProcessingStatus__c, 'Status should be Failed');
            Assert.areEqual(true, staging.HasError__c, 'HasError should be true');
            Assert.areEqual(TEST_ERROR_MESSAGE, staging.ErrorMessage__c, 'Error message should match');
            Assert.areEqual(TEST_CORRELATION_ID, staging.CorrelationID__c, 'Correlation ID should match');
        }
    }
    
    /**
     * @description Test updateStagingFields with dynamic field updates
     */
    @IsTest
    static void testUpdateStagingFields() {
        User testAdmin = getTestUserAdmin();
        Tenant__c testTenant = getTestTenant();
        
        System.runAs(testAdmin) {
            // Create staging record
            Id stagingId = AddUserUtility.createStaging(
                testTenant.Id,
                AddUserUtility.STAGE_CREATE_USER_IDP,
                AddUserUtility.STATUS_IN_PROGRESS,
                null
            );
            
            Test.startTest();
            // Update with custom fields
            Map<String, Object> fieldsToUpdate = new Map<String, Object>{
                'Stage__c' => AddUserUtility.STAGE_CREATE_PERSON_ACCOUNT,
                'ProcessingStatus__c' => AddUserUtility.STATUS_IN_PROGRESS,
                'InputJSON__c' => TEST_INPUT_JSON,
                'CorrelationID__c' => TEST_CORRELATION_ID
            };
            AddUserUtility.updateStagingFields(stagingId, fieldsToUpdate);
            Test.stopTest();
            
            // Verify update
            UserProvisioningStaging__c staging = [
                SELECT Stage__c, ProcessingStatus__c, InputJSON__c, CorrelationID__c
                FROM UserProvisioningStaging__c
                WHERE Id = :stagingId
                WITH SYSTEM_MODE
            ];
            
            Assert.areEqual(AddUserUtility.STAGE_CREATE_PERSON_ACCOUNT, staging.Stage__c, 'Stage should match');
            Assert.areEqual(AddUserUtility.STATUS_IN_PROGRESS, staging.ProcessingStatus__c, 'Status should match');
            Assert.areEqual(TEST_INPUT_JSON, staging.InputJSON__c, 'Input JSON should match');
            Assert.areEqual(TEST_CORRELATION_ID, staging.CorrelationID__c, 'Correlation ID should match');
        }
    }
    
    /**
     * @description Test methods with null staging ID (should throw IllegalArgumentException)
     */
    @IsTest
    static void testNullStagingId() {
        User testAdmin = getTestUserAdmin();
        
        Test.startTest();
        System.runAs(testAdmin) {
            // All these methods should throw IllegalArgumentException for null staging ID
            try {
                AddUserUtility.updateStageAndStatus(null, AddUserUtility.STAGE_CREATE_USER_IDP, AddUserUtility.STATUS_IN_PROGRESS);
                Assert.fail('Expected IllegalArgumentException for null staging ID');
            } catch (IllegalArgumentException e) {
                Assert.isTrue(e.getMessage().contains('Staging ID cannot be null'), 'Should throw IllegalArgumentException for null staging ID');
            }
            
            try {
                AddUserUtility.updateIDPCreationSuccess(null, TEST_IDP_USER_ID, TEST_CORRELATION_ID, TEST_INPUT_JSON);
                Assert.fail('Expected IllegalArgumentException for null staging ID');
            } catch (IllegalArgumentException e) {
                Assert.isTrue(e.getMessage().contains('Staging ID cannot be null'), 'Should throw IllegalArgumentException for null staging ID');
            }
            
            try {
                AddUserUtility.updateHCPersonAccountCreated(null, null);
                Assert.fail('Expected IllegalArgumentException for null staging ID');
            } catch (IllegalArgumentException e) {
                Assert.isTrue(e.getMessage().contains('Staging ID cannot be null'), 'Should throw IllegalArgumentException for null staging ID');
            }
            
            try {
                AddUserUtility.updateStagingFailure(null, TEST_ERROR_MESSAGE, TEST_CORRELATION_ID);
                Assert.fail('Expected IllegalArgumentException for null staging ID');
            } catch (IllegalArgumentException e) {
                Assert.isTrue(e.getMessage().contains('Staging ID cannot be null'), 'Should throw IllegalArgumentException for null staging ID');
            }
            
            try {
                AddUserUtility.updateStagingFailureWithStage(null, AddUserUtility.STAGE_CREATE_USER_IDP, TEST_ERROR_MESSAGE, null);
                Assert.fail('Expected IllegalArgumentException for null staging ID');
            } catch (IllegalArgumentException e) {
                Assert.isTrue(e.getMessage().contains('Staging ID cannot be null'), 'Should throw IllegalArgumentException for null staging ID');
            }
            
            try {
                AddUserUtility.updateStagingFields(null, new Map<String, Object>{'Stage__c' => 'Test'});
                Assert.fail('Expected IllegalArgumentException for null staging ID');
            } catch (IllegalArgumentException e) {
                Assert.isTrue(e.getMessage().contains('Staging ID cannot be null'), 'Should throw IllegalArgumentException for null staging ID');
            }
        }
        Test.stopTest();
    }
    
    
    /**
     * @description Test bulk operations with multiple records
     */
    @IsTest
    static void testBulkOperations() {
        User testAdmin = getTestUserAdmin();
        Tenant__c testTenant = getTestTenant();
        
        System.runAs(testAdmin) {
            List<Id> stagingIds = new List<Id>();
            
            Test.startTest();
            // Create multiple staging records
            for (Integer i = 0; i < 5; i++) {
                Id stagingId = AddUserUtility.createStaging(
                    testTenant.Id,
                    AddUserUtility.STAGE_CREATE_USER_IDP,
                    AddUserUtility.STATUS_IN_PROGRESS,
                    TEST_INPUT_JSON + i
                );
                stagingIds.add(stagingId);
            }
            
            // Update all records
            for (Id stagingId : stagingIds) {
                AddUserUtility.updateStageAndStatus(
                    stagingId,
                    AddUserUtility.STAGE_USER_CREATED_IDP,
                    AddUserUtility.STATUS_FAILED
                );
            }
            Test.stopTest();
            
            // Verify all records were updated
            List<UserProvisioningStaging__c> stagingRecords = [
                SELECT Stage__c, ProcessingStatus__c
                FROM UserProvisioningStaging__c
                WHERE Id IN :stagingIds
                WITH SYSTEM_MODE
            ];
            
            Assert.areEqual(5, stagingRecords.size(), 'Should have 5 staging records');
            for (UserProvisioningStaging__c staging : stagingRecords) {
                Assert.areEqual(AddUserUtility.STAGE_USER_CREATED_IDP, staging.Stage__c, 'Stage should be updated');
                Assert.areEqual(AddUserUtility.STATUS_FAILED, staging.ProcessingStatus__c, 'Status should be updated');
            }
        }
    }
    
    /**
     * @description Test bulk creation using createStagingRecords method
     */
    @IsTest
    static void testCreateStagingRecordsBulk() {
        User testAdmin = getTestUserAdmin();
        Tenant__c testTenant = getTestTenant();
        
        System.runAs(testAdmin) {
            List<UserProvisioningStaging__c> stagingRecords = new List<UserProvisioningStaging__c>();
            
            // Prepare multiple staging records
            for (Integer i = 0; i < 10; i++) {
                stagingRecords.add(new UserProvisioningStaging__c(
                    TenantId__c = testTenant.Id,
                    Stage__c = AddUserUtility.STAGE_CREATE_USER_IDP,
                    ProcessingStatus__c = AddUserUtility.STATUS_IN_PROGRESS,
                    InputJSON__c = TEST_INPUT_JSON + i
                ));
            }
            
            Test.startTest();
            AddUserUtility.createStagingRecords(stagingRecords);
            Test.stopTest();
            
            // Verify all records were created
            List<UserProvisioningStaging__c> createdRecords = [
                SELECT Id, Stage__c, ProcessingStatus__c, TenantId__c, InputJSON__c
                FROM UserProvisioningStaging__c
                WHERE TenantId__c = :testTenant.Id
                WITH SYSTEM_MODE
            ];
            
            Assert.areEqual(10, createdRecords.size(), 'Should create 10 staging records');
            for (Integer i = 0; i < createdRecords.size(); i++) {
                Assert.isNotNull(createdRecords[i].Id, 'Record ID should be set');
                Assert.areEqual(AddUserUtility.STAGE_CREATE_USER_IDP, createdRecords[i].Stage__c, 'Stage should be set correctly');
                Assert.areEqual(AddUserUtility.STATUS_IN_PROGRESS, createdRecords[i].ProcessingStatus__c, 'Status should be set correctly');
            }
        }
    }
    
    /**
     * @description Test createStagingRecords with null/empty list (should throw IllegalArgumentException)
     */
    @IsTest
    static void testCreateStagingRecordsEmpty() {
        User testAdmin = getTestUserAdmin();
        
        System.runAs(testAdmin) {
            Test.startTest();
            // Should throw IllegalArgumentException for null
            try {
                AddUserUtility.createStagingRecords(null);
                Assert.fail('Expected IllegalArgumentException for null list');
            } catch (IllegalArgumentException e) {
                Assert.isTrue(e.getMessage().contains('cannot be null or empty'), 'Should throw IllegalArgumentException for null list');
            }
            
            // Should throw IllegalArgumentException for empty list
            try {
                AddUserUtility.createStagingRecords(new List<UserProvisioningStaging__c>());
                Assert.fail('Expected IllegalArgumentException for empty list');
            } catch (IllegalArgumentException e) {
                Assert.isTrue(e.getMessage().contains('cannot be null or empty'), 'Should throw IllegalArgumentException for empty list');
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test createStaging with null/blank stage
     */
    @IsTest
    static void testCreateStaging_InvalidStage() {
        User testAdmin = getTestUserAdmin();
        Tenant__c testTenant = getTestTenant();
        
        Test.startTest();
        System.runAs(testAdmin) {
            // Test null stage
            try {
                AddUserUtility.createStaging(testTenant.Id, null, AddUserUtility.STATUS_IN_PROGRESS, null);
                Assert.fail('Expected IllegalArgumentException for null stage');
            } catch (IllegalArgumentException e) {
                Assert.isTrue(e.getMessage().contains('Stage cannot be null or blank'), 'Should throw IllegalArgumentException for null stage');
            }
            
            // Test blank stage
            try {
                AddUserUtility.createStaging(testTenant.Id, '', AddUserUtility.STATUS_IN_PROGRESS, null);
                Assert.fail('Expected IllegalArgumentException for blank stage');
            } catch (IllegalArgumentException e) {
                Assert.isTrue(e.getMessage().contains('Stage cannot be null or blank'), 'Should throw IllegalArgumentException for blank stage');
            }
        }
        Test.stopTest();
    }
    
    /**
     * @description Test createStaging with null/blank status
     */
    @IsTest
    static void testCreateStaging_InvalidStatus() {
        User testAdmin = getTestUserAdmin();
        Tenant__c testTenant = getTestTenant();
        
        Test.startTest();
        System.runAs(testAdmin) {
            // Test null status
            try {
                AddUserUtility.createStaging(testTenant.Id, AddUserUtility.STAGE_CREATE_USER_IDP, null, null);
                Assert.fail('Expected IllegalArgumentException for null status');
            } catch (IllegalArgumentException e) {
                Assert.isTrue(e.getMessage().contains('Status cannot be null or blank'), 'Should throw IllegalArgumentException for null status');
            }
            
            // Test blank status
            try {
                AddUserUtility.createStaging(testTenant.Id, AddUserUtility.STAGE_CREATE_USER_IDP, '', null);
                Assert.fail('Expected IllegalArgumentException for blank status');
            } catch (IllegalArgumentException e) {
                Assert.isTrue(e.getMessage().contains('Status cannot be null or blank'), 'Should throw IllegalArgumentException for blank status');
            }
        }
        Test.stopTest();
    }
    
    /**
     * @description Test createStagingRecords with invalid records
     */
    @IsTest
    static void testCreateStagingRecords_InvalidRecords() {
        User testAdmin = getTestUserAdmin();
        Tenant__c testTenant = getTestTenant();
        
        Test.startTest();
        System.runAs(testAdmin) {
            // Test with null record in list
            List<UserProvisioningStaging__c> recordsWithNull = new List<UserProvisioningStaging__c>{
                new UserProvisioningStaging__c(
                    TenantId__c = testTenant.Id,
                    Stage__c = AddUserUtility.STAGE_CREATE_USER_IDP,
                    ProcessingStatus__c = AddUserUtility.STATUS_IN_PROGRESS
                ),
                null
            };
            
            try {
                AddUserUtility.createStagingRecords(recordsWithNull);
                Assert.fail('Expected IllegalArgumentException for null record in list');
            } catch (IllegalArgumentException e) {
                Assert.isTrue(e.getMessage().contains('cannot contain null records'), 'Should throw IllegalArgumentException for null record');
            }
            
            // Test with blank Stage__c
            List<UserProvisioningStaging__c> recordsWithBlankStage = new List<UserProvisioningStaging__c>{
                new UserProvisioningStaging__c(
                    TenantId__c = testTenant.Id,
                    Stage__c = '',
                    ProcessingStatus__c = AddUserUtility.STATUS_IN_PROGRESS
                )
            };
            
            try {
                AddUserUtility.createStagingRecords(recordsWithBlankStage);
                Assert.fail('Expected IllegalArgumentException for blank Stage__c');
            } catch (IllegalArgumentException e) {
                Assert.isTrue(e.getMessage().contains('Stage cannot be null or blank'), 'Should throw IllegalArgumentException for blank Stage__c');
            }
            
            // Test with blank ProcessingStatus__c
            List<UserProvisioningStaging__c> recordsWithBlankStatus = new List<UserProvisioningStaging__c>{
                new UserProvisioningStaging__c(
                    TenantId__c = testTenant.Id,
                    Stage__c = AddUserUtility.STAGE_CREATE_USER_IDP,
                    ProcessingStatus__c = ''
                )
            };
            
            try {
                AddUserUtility.createStagingRecords(recordsWithBlankStatus);
                Assert.fail('Expected IllegalArgumentException for blank ProcessingStatus__c');
            } catch (IllegalArgumentException e) {
                Assert.isTrue(e.getMessage().contains('ProcessingStatus cannot be null or blank'), 'Should throw IllegalArgumentException for blank ProcessingStatus__c');
            }
        }
        Test.stopTest();
    }
    
    /**
     * @description Test updateStageAndStatus with invalid parameters
     */
    @IsTest
    static void testUpdateStageAndStatus_InvalidParameters() {
        User testAdmin = getTestUserAdmin();
        Tenant__c testTenant = getTestTenant();
        
        System.runAs(testAdmin) {
            Id stagingId = AddUserUtility.createStaging(
                testTenant.Id,
                AddUserUtility.STAGE_CREATE_USER_IDP,
                AddUserUtility.STATUS_IN_PROGRESS,
                null
            );
            
            Test.startTest();
            // Test blank stage
            try {
                AddUserUtility.updateStageAndStatus(stagingId, '', AddUserUtility.STATUS_IN_PROGRESS);
                Assert.fail('Expected IllegalArgumentException for blank stage');
            } catch (IllegalArgumentException e) {
                Assert.isTrue(e.getMessage().contains('Stage cannot be null or blank'), 'Should throw IllegalArgumentException for blank stage');
            }
            
            // Test blank status
            try {
                AddUserUtility.updateStageAndStatus(stagingId, AddUserUtility.STAGE_CREATE_USER_IDP, '');
                Assert.fail('Expected IllegalArgumentException for blank status');
            } catch (IllegalArgumentException e) {
                Assert.isTrue(e.getMessage().contains('Status cannot be null or blank'), 'Should throw IllegalArgumentException for blank status');
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test updateIDPCreationSuccess with invalid parameters
     */
    @IsTest
    static void testUpdateIDPCreationSuccess_InvalidParameters() {
        User testAdmin = getTestUserAdmin();
        Tenant__c testTenant = getTestTenant();
        
        System.runAs(testAdmin) {
            Id stagingId = AddUserUtility.createStaging(
                testTenant.Id,
                AddUserUtility.STAGE_CREATE_USER_IDP,
                AddUserUtility.STATUS_IN_PROGRESS,
                null
            );
            
            Test.startTest();
            // Test blank idpUserId
            try {
                AddUserUtility.updateIDPCreationSuccess(stagingId, '', TEST_CORRELATION_ID, TEST_INPUT_JSON);
                Assert.fail('Expected IllegalArgumentException for blank idpUserId');
            } catch (IllegalArgumentException e) {
                Assert.isTrue(e.getMessage().contains('IDP User ID cannot be null or blank'), 'Should throw IllegalArgumentException for blank idpUserId');
            }
            
            // Test null idpUserId
            try {
                AddUserUtility.updateIDPCreationSuccess(stagingId, null, TEST_CORRELATION_ID, TEST_INPUT_JSON);
                Assert.fail('Expected IllegalArgumentException for null idpUserId');
            } catch (IllegalArgumentException e) {
                Assert.isTrue(e.getMessage().contains('IDP User ID cannot be null or blank'), 'Should throw IllegalArgumentException for null idpUserId');
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test updateHCPersonAccountCreated with invalid parameters
     */
    @IsTest
    static void testUpdateHCPersonAccountCreated_InvalidParameters() {
        User testAdmin = getTestUserAdmin();
        Tenant__c testTenant = getTestTenant();
        
        System.runAs(testAdmin) {
            Id stagingId = AddUserUtility.createStaging(
                testTenant.Id,
                AddUserUtility.STAGE_CREATE_PERSON_ACCOUNT,
                AddUserUtility.STATUS_IN_PROGRESS,
                null
            );
            
            Test.startTest();
            // Test null personAccountId
            try {
                AddUserUtility.updateHCPersonAccountCreated(stagingId, null);
                Assert.fail('Expected IllegalArgumentException for null personAccountId');
            } catch (IllegalArgumentException e) {
                Assert.isTrue(e.getMessage().contains('Person Account ID cannot be null'), 'Should throw IllegalArgumentException for null personAccountId');
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test updateStagingFailure with invalid parameters
     */
    @IsTest
    static void testUpdateStagingFailure_InvalidParameters() {
        User testAdmin = getTestUserAdmin();
        Tenant__c testTenant = getTestTenant();
        
        System.runAs(testAdmin) {
            Id stagingId = AddUserUtility.createStaging(
                testTenant.Id,
                AddUserUtility.STAGE_CREATE_USER_IDP,
                AddUserUtility.STATUS_IN_PROGRESS,
                null
            );
            
            Test.startTest();
            // Test blank errorMessage
            try {
                AddUserUtility.updateStagingFailure(stagingId, '', TEST_CORRELATION_ID);
                Assert.fail('Expected IllegalArgumentException for blank errorMessage');
            } catch (IllegalArgumentException e) {
                Assert.isTrue(e.getMessage().contains('Error message cannot be null or blank'), 'Should throw IllegalArgumentException for blank errorMessage');
            }
            
            // Test null errorMessage
            try {
                AddUserUtility.updateStagingFailure(stagingId, null, TEST_CORRELATION_ID);
                Assert.fail('Expected IllegalArgumentException for null errorMessage');
            } catch (IllegalArgumentException e) {
                Assert.isTrue(e.getMessage().contains('Error message cannot be null or blank'), 'Should throw IllegalArgumentException for null errorMessage');
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test updateStagingFailureWithStage with invalid parameters
     */
    @IsTest
    static void testUpdateStagingFailureWithStage_InvalidParameters() {
        User testAdmin = getTestUserAdmin();
        Tenant__c testTenant = getTestTenant();
        
        System.runAs(testAdmin) {
            Id stagingId = AddUserUtility.createStaging(
                testTenant.Id,
                AddUserUtility.STAGE_CREATE_USER_IDP,
                AddUserUtility.STATUS_IN_PROGRESS,
                null
            );
            
            Test.startTest();
            // Test blank stage
            try {
                AddUserUtility.updateStagingFailureWithStage(stagingId, '', TEST_ERROR_MESSAGE, null);
                Assert.fail('Expected IllegalArgumentException for blank stage');
            } catch (IllegalArgumentException e) {
                Assert.isTrue(e.getMessage().contains('Stage cannot be null or blank'), 'Should throw IllegalArgumentException for blank stage');
            }
            
            // Test blank errorMessage
            try {
                AddUserUtility.updateStagingFailureWithStage(stagingId, AddUserUtility.STAGE_CREATE_USER_IDP, '', null);
                Assert.fail('Expected IllegalArgumentException for blank errorMessage');
            } catch (IllegalArgumentException e) {
                Assert.isTrue(e.getMessage().contains('Error message cannot be null or blank'), 'Should throw IllegalArgumentException for blank errorMessage');
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test updateStagingFields with invalid parameters
     */
    @IsTest
    static void testUpdateStagingFields_InvalidParameters() {
        User testAdmin = getTestUserAdmin();
        Tenant__c testTenant = getTestTenant();
        
        System.runAs(testAdmin) {
            Id stagingId = AddUserUtility.createStaging(
                testTenant.Id,
                AddUserUtility.STAGE_CREATE_USER_IDP,
                AddUserUtility.STATUS_IN_PROGRESS,
                null
            );
            
            Test.startTest();
            // Test null map
            try {
                AddUserUtility.updateStagingFields(stagingId, null);
                Assert.fail('Expected IllegalArgumentException for null map');
            } catch (IllegalArgumentException e) {
                Assert.isTrue(e.getMessage().contains('cannot be null or empty'), 'Should throw IllegalArgumentException for null map');
            }
            
            // Test empty map
            try {
                AddUserUtility.updateStagingFields(stagingId, new Map<String, Object>());
                Assert.fail('Expected IllegalArgumentException for empty map');
            } catch (IllegalArgumentException e) {
                Assert.isTrue(e.getMessage().contains('cannot be null or empty'), 'Should throw IllegalArgumentException for empty map');
            }
            
            // Test blank field name
            Map<String, Object> fieldsWithBlankName = new Map<String, Object>{
                '' => 'Test Value'
            };
            try {
                AddUserUtility.updateStagingFields(stagingId, fieldsWithBlankName);
                Assert.fail('Expected IllegalArgumentException for blank field name');
            } catch (IllegalArgumentException e) {
                Assert.isTrue(e.getMessage().contains('Field name cannot be null or blank'), 'Should throw IllegalArgumentException for blank field name');
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test createStaging with null tenantId (validation allows null, but field is required at DB level)
     * Note: TenantId__c is a required field at the database level, so this test verifies validation allows null
     * but the actual insert will fail if no trigger sets it. In practice, triggers set TenantId__c before insert.
     */
    @IsTest
    static void testCreateStaging_WithNullTenantId() {
        User testAdmin = getTestUserAdmin();
        
        Test.startTest();
        System.runAs(testAdmin) {
            // Validation allows null tenantId (won't throw IllegalArgumentException)
            // But DML will fail if TenantId__c is required at DB level and no trigger sets it
            try {
                Id stagingId = AddUserUtility.createStaging(
                    null,
                    AddUserUtility.STAGE_CREATE_USER_IDP,
                    AddUserUtility.STATUS_IN_PROGRESS,
                    null
                );
                // If we reach here, either the field is not required or trigger set it
                Assert.isNotNull(stagingId, 'Staging ID should not be null if insert succeeded');
            } catch (DmlException dmlEx) {
                // Expected if TenantId__c is required and no trigger sets it
                Assert.isTrue(dmlEx.getMessage().contains('REQUIRED_FIELD_MISSING') || 
                             dmlEx.getMessage().contains('TenantId__c'), 
                             'Should fail with required field missing error if TenantId__c is required');
            }
        }
        Test.stopTest();
    }
}