/**
 * @description Comprehensive test class for CreateUserProvisioningStaging using Salesforce Test Data Factory Framework.
 *              Tests UserProvisioningStaging record creation with comprehensive validation.
 *              Test Coverage Includes:
 *              - Request validation (validateRequest method)
 *              - Successful staging record creation
 *              - JSON serialization (createInputJSON method)
 *              - Exception handling (validation errors, DML exceptions)
 *              - Edge cases (null/blank fields, missing practices, timezone validation)
 *              - Bulk record creation
 *              - Data integrity verification
 *              - HealthcareFacility list processing
 *
 * @group Invocable Action Tests
 * @see CreateUserProvisioningStaging
 * @see UserProvisioningStaging__c
 * @see TstUtil
 * @see TstAccountUtil
 */
@isTest
private class CreateUserProvisioningStagingTest {
    
    // Test data constants
    private static final String TEST_TENANT_ID = 'TEST_STAGING_01';
    private static final String TEST_FIRST_NAME = 'TestStaging';
    private static final String TEST_LAST_NAME = 'UserProvisioning';
    private static final String TEST_EMAIL = 'teststaging@telstrahealth.com';
    private static final String TEST_TIMEZONE = 'Australia/Sydney';
    private static final String TEST_PERSONA_NAME = 'Practitioner';
    private static final String TEST_HP_TYPE = 'Medical Practitioner';
    
    /**********************************************************************************
     * @description HELPER METHODS FOR TEST DATA QUERIES (DRY Principle)
    ***********************************************************************************/
    
    /**
     * @description Get test tenant
     * @return Test tenant record
     */
    private static Tenant__c getTestTenant() {
        return [SELECT Id, TenantID__c FROM Tenant__c WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
    }
    
    /**
     * @description Get test user admin
     * @return Test user admin
     */
    private static User getTestUserAdmin() {
        return [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
    }
    
    /**
     * @description Get test healthcare facilities
     * @return List of healthcare facility records
     */
    private static List<HealthcareFacility> getTestHealthcareFacilities() {
        return [SELECT Id, Name FROM HealthcareFacility ORDER BY Name LIMIT 3];
    }
    
    /**
     * @description Get test persona
     * @return Test persona record
     */
    private static Persona__c getTestPersona() {
        return [SELECT Id, Name FROM Persona__c WHERE Name = :TEST_PERSONA_NAME LIMIT 1];
    }
    
    /**
     * @description Get UserProvisioningStaging by ID
     * @param stagingId Staging record ID
     * @return UserProvisioningStaging record
     */
    private static UserProvisioningStaging__c getStagingRecord(Id stagingId) {
        return [SELECT Id, Stage__c, ProcessingStatus__c, TenantId__c, InputJSON__c
                FROM UserProvisioningStaging__c WHERE Id = :stagingId LIMIT 1];
    }
    
    /**
     * @description Build test request
     * @param salutation Salutation
     * @param singleNameOnly Single name only flag
     * @param firstName First name
     * @param middleName Middle name
     * @param lastName Last name
     * @param email Email
     * @param timezone Timezone
     * @param hpType Healthcare professional type
     * @param role Role
     * @param practices List of practices
     * @param tenantId Tenant ID
     * @return CreateUserProvisioningStaging.Request object
     */
    private static CreateUserProvisioningStaging.Request buildRequest(
        String salutation,
        Boolean singleNameOnly,
        String firstName,
        String middleName,
        String lastName,
        String email,
        String timezone,
        String hpType,
        String role,
        List<HealthcareFacility> practices,
        String tenantId
    ) {
        CreateUserProvisioningStaging.Request request = new CreateUserProvisioningStaging.Request();
        request.salutation = salutation;
        request.singleNameOnly = singleNameOnly;
        request.firstName = firstName;
        request.middleName = middleName;
        request.lastName = lastName;
        request.email = email;
        request.timezone = timezone;
        request.healthcareProfessionalType = hpType;
        request.role = role;
        request.practices = practices;
        request.tenantId = tenantId;
        return request;
    }
    
    /**********************************************************************************
     * @description TEST SETUP
    ***********************************************************************************/
    
    /**
     * @description Test setup method following framework patterns.
     *              Creates required test data including Tenants, HealthcareFacilities, and Personas
     *              for comprehensive testing of CreateUserProvisioningStaging functionality.
     */
    @TestSetup
    static void setupTestData() {
        // Test user with required permissions
        User TEST_USER_ADMIN = TstAccountUtil.createUserWithTenantGroupOwner(TEST_TENANT_ID);
        
        System.runAs(TEST_USER_ADMIN) {
            // Get tenant record
            Tenant__c testTenant = [SELECT Id, TenantID__c FROM Tenant__c WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
            
            // Create test organisation accounts for healthcare facilities
            List<Account> orgAccounts = TstAccountUtil.createTestOrganisationAccounts(3);
            insert orgAccounts;
            
            // Create test healthcare facilities
            List<HealthcareFacility> facilities = new List<HealthcareFacility>();
            for (Integer i = 0; i < 3; i++) {
                facilities.addAll(TstAccountUtil.createTestHealthcareFacilities(
                    orgAccounts[i].Id, 
                    'Test Facility ' + i, 
                    1
                ));
            }
            insert facilities;
            
            // Create test persona
            Persona__c testPersona = new Persona__c(
                Name = TEST_PERSONA_NAME,
                PersonaAPIName__c = 'Practitioner_Test',
                TenantId__c = testTenant.Id,
                PermissionSetGroupApiName__c = 'Practitioner_PSG',
                IsTemplate__c = false
            );
            insert testPersona;
        }
    }
    
    /**********************************************************************************
     * @description SUCCESSFUL SCENARIOS
    ***********************************************************************************/
    
    /**
     * @description Test successful staging record creation with all fields
     * Covers: Happy path, all fields populated, JSON serialization
     */
    @isTest
    static void testStagingCreationSuccess_AllFields() {
        User TEST_USER_ADMIN = getTestUserAdmin();
        Tenant__c testTenant = getTestTenant();
        List<HealthcareFacility> facilities = getTestHealthcareFacilities();
        Persona__c testPersona = getTestPersona();
        
        CreateUserProvisioningStaging.Request request = buildRequest(
            'Dr', false, TEST_FIRST_NAME, 'Middle', TEST_LAST_NAME,
            TEST_EMAIL, TEST_TIMEZONE, TEST_HP_TYPE, testPersona.Id,
            facilities, testTenant.Id
        );
        
        List<CreateUserProvisioningStaging.Response> responses;
        
        Test.startTest();
        System.runAs(TEST_USER_ADMIN) {
            responses = CreateUserProvisioningStaging.run(
                new List<CreateUserProvisioningStaging.Request>{request}
            );
        }
        Test.stopTest();
        
        // Verify response
        Assert.areEqual(1, responses.size(), 'Should return one response');
        CreateUserProvisioningStaging.Response response = responses[0];
        Assert.isNotNull(response.userProvisioningStagingId, 'Staging ID should be populated');
        Assert.isNotNull(response.inputJSON, 'Input JSON should be populated');
        
        // Verify staging record
        UserProvisioningStaging__c staging = getStagingRecord(response.userProvisioningStagingId);
        Assert.areEqual('Create User in IDP', staging.Stage__c, 'Stage should be Create User in IDP');
        Assert.areEqual('In Progress', staging.ProcessingStatus__c, 'Status should be In Progress');
        Assert.areEqual(testTenant.Id, staging.TenantId__c, 'Tenant ID should match');
        Assert.isNotNull(staging.InputJSON__c, 'Input JSON should be stored');
        
        // Verify JSON contains expected data
        Map<String, Object> jsonData = (Map<String, Object>) JSON.deserializeUntyped(staging.InputJSON__c);
        Assert.areEqual('Dr', jsonData.get('salutation'), 'Salutation should be in JSON');
        Assert.areEqual(TEST_FIRST_NAME, jsonData.get('firstName'), 'First name should be in JSON');
        Assert.areEqual('Middle', jsonData.get('middleName'), 'Middle name should be in JSON');
        Assert.areEqual(TEST_LAST_NAME, jsonData.get('lastName'), 'Last name should be in JSON');
        Assert.areEqual(TEST_EMAIL, jsonData.get('email'), 'Email should be in JSON');
        Assert.areEqual(TEST_TIMEZONE, jsonData.get('timezone'), 'Timezone should be in JSON');
        Assert.areEqual(TEST_HP_TYPE, jsonData.get('healthcareProfessionalType'), 'HP Type should be in JSON');
        Assert.areEqual(TEST_PERSONA_NAME, jsonData.get('role'), 'Role should contain persona name in JSON');
        Assert.isNotNull(jsonData.get('practices'), 'Practices should be in JSON');
    }
    
    /**
     * @description Test successful staging record creation with minimal required fields
     * Covers: Required fields only, optional fields null
     */
    @isTest
    static void testStagingCreationSuccess_MinimalFields() {
        User TEST_USER_ADMIN = getTestUserAdmin();
        Tenant__c testTenant = getTestTenant();
        List<HealthcareFacility> facilities = getTestHealthcareFacilities();
        Persona__c testPersona = getTestPersona();
        
        CreateUserProvisioningStaging.Request request = buildRequest(
            null, null, null, null, TEST_LAST_NAME,
            TEST_EMAIL, TEST_TIMEZONE, null, testPersona.Id,
            facilities, testTenant.Id
        );
        
        List<CreateUserProvisioningStaging.Response> responses;
        
        Test.startTest();
        System.runAs(TEST_USER_ADMIN) {
            responses = CreateUserProvisioningStaging.run(
                new List<CreateUserProvisioningStaging.Request>{request}
            );
        }
        Test.stopTest();
        
        // Verify response
        Assert.areEqual(1, responses.size(), 'Should return one response');
        Assert.isNotNull(responses[0].userProvisioningStagingId, 'Staging ID should be populated');
        
        // Verify JSON serialization handled null values
        UserProvisioningStaging__c staging = getStagingRecord(responses[0].userProvisioningStagingId);
        Map<String, Object> jsonData = (Map<String, Object>) JSON.deserializeUntyped(staging.InputJSON__c);
        Assert.areEqual(TEST_LAST_NAME, jsonData.get('lastName'), 'Last name should be in JSON');
        Assert.areEqual(false, jsonData.get('singleNameOnly'), 'singleNameOnly should default to false');
    }
    
    /**
     * @description Test successful staging record creation with single practice
     * Covers: Single practice in list
     */
    @isTest
    static void testStagingCreationSuccess_SinglePractice() {
        User TEST_USER_ADMIN = getTestUserAdmin();
        Tenant__c testTenant = getTestTenant();
        List<HealthcareFacility> facilities = getTestHealthcareFacilities();
        Persona__c testPersona = getTestPersona();
        
        CreateUserProvisioningStaging.Request request = buildRequest(
            null, false, TEST_FIRST_NAME, null, TEST_LAST_NAME,
            TEST_EMAIL, TEST_TIMEZONE, TEST_HP_TYPE, testPersona.Id,
            new List<HealthcareFacility>{facilities[0]}, testTenant.Id
        );
        
        List<CreateUserProvisioningStaging.Response> responses;
        
        Test.startTest();
        System.runAs(TEST_USER_ADMIN) {
            responses = CreateUserProvisioningStaging.run(
                new List<CreateUserProvisioningStaging.Request>{request}
            );
        }
        Test.stopTest();
        
        // Verify practices array in JSON
        UserProvisioningStaging__c staging = getStagingRecord(responses[0].userProvisioningStagingId);
        Map<String, Object> jsonData = (Map<String, Object>) JSON.deserializeUntyped(staging.InputJSON__c);
        List<Object> practices = (List<Object>) jsonData.get('practices');
        Assert.areEqual(1, practices.size(), 'Should have one practice in JSON');
    }
    
    /**
     * @description Test bulk staging record creation
     * Covers: Multiple requests processed together
     */
    @isTest
    static void testStagingCreationSuccess_BulkRequests() {
        User TEST_USER_ADMIN = getTestUserAdmin();
        Tenant__c testTenant = getTestTenant();
        List<HealthcareFacility> facilities = getTestHealthcareFacilities();
        Persona__c testPersona = getTestPersona();
        
        List<CreateUserProvisioningStaging.Request> requests = new List<CreateUserProvisioningStaging.Request>();
        for (Integer i = 0; i < 3; i++) {
            requests.add(buildRequest(
                null, false, 'BulkTest' + i, null, 'User' + i,
                'bulktest' + i + '@telstrahealth.com', TEST_TIMEZONE, TEST_HP_TYPE, testPersona.Id,
                facilities, testTenant.Id
            ));
        }
        
        List<CreateUserProvisioningStaging.Response> responses;
        
        Test.startTest();
        System.runAs(TEST_USER_ADMIN) {
            responses = CreateUserProvisioningStaging.run(requests);
        }
        Test.stopTest();
        
        // Verify all responses
        Assert.areEqual(3, responses.size(), 'Should return three responses');
        for (CreateUserProvisioningStaging.Response response : responses) {
            Assert.isNotNull(response.userProvisioningStagingId, 'Each staging ID should be populated');
            Assert.isNotNull(response.inputJSON, 'Each input JSON should be populated');
        }
        
        // Verify all staging records were created
        Set<Id> stagingIds = new Set<Id>();
        for (CreateUserProvisioningStaging.Response response : responses) {
            stagingIds.add(response.userProvisioningStagingId);
        }
        
        List<UserProvisioningStaging__c> stagingRecords = [
            SELECT Id, Stage__c, ProcessingStatus__c 
            FROM UserProvisioningStaging__c 
            WHERE Id IN :stagingIds
        ];
        Assert.areEqual(3, stagingRecords.size(), 'Should create three staging records');
    }
    
    /**********************************************************************************
     * @description VALIDATION SCENARIOS
    ***********************************************************************************/
    
    /**
     * @description Test validation with null request list
     * Covers: Null request list handling
     */
    @isTest
    static void testValidation_NullRequestList() {
        User TEST_USER_ADMIN = getTestUserAdmin();
        
        Test.startTest();
        System.runAs(TEST_USER_ADMIN) {
            try {
                CreateUserProvisioningStaging.run(null);
                Assert.fail('Expected FlowException to be thrown for null request list');
            } catch (FlowException fe) {
                Assert.isTrue(fe.getMessage().contains('Requests list is null or empty'), 
                    'Should throw FlowException for null request list');
            }
        }
        Test.stopTest();
    }
    
    /**
     * @description Test validation with empty request list
     * Covers: Empty request list handling
     */
    @isTest
    static void testValidation_EmptyRequestList() {
        User TEST_USER_ADMIN = getTestUserAdmin();
        
        Test.startTest();
        System.runAs(TEST_USER_ADMIN) {
            try {
                CreateUserProvisioningStaging.run(
                    new List<CreateUserProvisioningStaging.Request>()
                );
                Assert.fail('Expected FlowException to be thrown for empty request list');
            } catch (FlowException fe) {
                Assert.isTrue(fe.getMessage().contains('Requests list is null or empty'), 
                    'Should throw FlowException for empty request list');
            }
        }
        Test.stopTest();
    }
    
    /**
     * @description Test validation with missing last name
     * Covers: validateRequest - lastName validation
     */
    @isTest
    static void testValidation_MissingLastName() {
        User TEST_USER_ADMIN = getTestUserAdmin();
        Tenant__c testTenant = getTestTenant();
        List<HealthcareFacility> facilities = getTestHealthcareFacilities();
        Persona__c testPersona = getTestPersona();
        
        CreateUserProvisioningStaging.Request request = buildRequest(
            null, false, TEST_FIRST_NAME, null, '', // Empty last name
            TEST_EMAIL, TEST_TIMEZONE, TEST_HP_TYPE, testPersona.Id,
            facilities, testTenant.Id
        );
        
        Test.startTest();
        System.runAs(TEST_USER_ADMIN) {
            try {
                CreateUserProvisioningStaging.run(
                    new List<CreateUserProvisioningStaging.Request>{request}
                );
                Assert.fail('Expected FlowException to be thrown for missing last name');
            } catch (FlowException fe) {
                Assert.isTrue(fe.getMessage().contains('Last Name is required'), 
                    'Should throw FlowException for missing last name');
            }
        }
        Test.stopTest();
    }
    
    /**
     * @description Test validation with missing email
     * Covers: validateRequest - email validation
     */
    @isTest
    static void testValidation_MissingEmail() {
        User TEST_USER_ADMIN = getTestUserAdmin();
        Tenant__c testTenant = getTestTenant();
        List<HealthcareFacility> facilities = getTestHealthcareFacilities();
        Persona__c testPersona = getTestPersona();
        
        CreateUserProvisioningStaging.Request request = buildRequest(
            null, false, TEST_FIRST_NAME, null, TEST_LAST_NAME,
            '', TEST_TIMEZONE, TEST_HP_TYPE, testPersona.Id, // Empty email
            facilities, testTenant.Id
        );
        
        Test.startTest();
        System.runAs(TEST_USER_ADMIN) {
            try {
                CreateUserProvisioningStaging.run(
                    new List<CreateUserProvisioningStaging.Request>{request}
                );
                Assert.fail('Expected FlowException to be thrown for missing email');
            } catch (FlowException fe) {
                Assert.isTrue(fe.getMessage().contains('Email is required'), 
                    'Should throw FlowException for missing email');
            }
        }
        Test.stopTest();
    }
    
    /**
     * @description Test validation with missing timezone
     * Covers: validateRequest - timezone validation
     */
    @isTest
    static void testValidation_MissingTimezone() {
        User TEST_USER_ADMIN = getTestUserAdmin();
        Tenant__c testTenant = getTestTenant();
        List<HealthcareFacility> facilities = getTestHealthcareFacilities();
        Persona__c testPersona = getTestPersona();
        
        CreateUserProvisioningStaging.Request request = buildRequest(
            null, false, TEST_FIRST_NAME, null, TEST_LAST_NAME,
            TEST_EMAIL, '', TEST_HP_TYPE, testPersona.Id, // Empty timezone
            facilities, testTenant.Id
        );
        
        Test.startTest();
        System.runAs(TEST_USER_ADMIN) {
            try {
                CreateUserProvisioningStaging.run(
                    new List<CreateUserProvisioningStaging.Request>{request}
                );
                Assert.fail('Expected FlowException to be thrown for missing timezone');
            } catch (FlowException fe) {
                Assert.isTrue(fe.getMessage().contains('Timezone is required'), 
                    'Should throw FlowException for missing timezone');
            }
        }
        Test.stopTest();
    }
    
    /**
     * @description Test validation with missing role
     * Covers: validateRequest - role validation
     */
    @isTest
    static void testValidation_MissingRole() {
        User TEST_USER_ADMIN = getTestUserAdmin();
        Tenant__c testTenant = getTestTenant();
        List<HealthcareFacility> facilities = getTestHealthcareFacilities();
        
        CreateUserProvisioningStaging.Request request = buildRequest(
            null, false, TEST_FIRST_NAME, null, TEST_LAST_NAME,
            TEST_EMAIL, TEST_TIMEZONE, TEST_HP_TYPE, '', // Empty role
            facilities, testTenant.Id
        );
        
        Test.startTest();
        System.runAs(TEST_USER_ADMIN) {
            try {
                CreateUserProvisioningStaging.run(
                    new List<CreateUserProvisioningStaging.Request>{request}
                );
                Assert.fail('Expected FlowException to be thrown for missing role');
            } catch (FlowException fe) {
                Assert.isTrue(fe.getMessage().contains('Role is required') || fe.getMessage().contains('Persona ID cannot be blank'), 
                    'Should throw FlowException for missing role');
            }
        }
        Test.stopTest();
    }
    
    /**
     * @description Test validation with missing practices
     * Covers: validateRequest - practices validation
     */
    @isTest
    static void testValidation_MissingPractices() {
        User TEST_USER_ADMIN = getTestUserAdmin();
        Tenant__c testTenant = getTestTenant();
        Persona__c testPersona = getTestPersona();
        
        CreateUserProvisioningStaging.Request request = buildRequest(
            null, false, TEST_FIRST_NAME, null, TEST_LAST_NAME,
            TEST_EMAIL, TEST_TIMEZONE, TEST_HP_TYPE, testPersona.Id,
            null, testTenant.Id // Null practices
        );
        
        Test.startTest();
        System.runAs(TEST_USER_ADMIN) {
            try {
                CreateUserProvisioningStaging.run(
                    new List<CreateUserProvisioningStaging.Request>{request}
                );
                Assert.fail('Expected FlowException to be thrown for missing practices');
            } catch (FlowException fe) {
                Assert.isTrue(fe.getMessage().contains('At least one practice is required'), 
                    'Should throw FlowException for missing practices');
            }
        }
        Test.stopTest();
    }
    
    /**
     * @description Test validation with empty practices list
     * Covers: validateRequest - practices empty list validation
     */
    @isTest
    static void testValidation_EmptyPracticesList() {
        User TEST_USER_ADMIN = getTestUserAdmin();
        Tenant__c testTenant = getTestTenant();
        Persona__c testPersona = getTestPersona();
        
        CreateUserProvisioningStaging.Request request = buildRequest(
            null, false, TEST_FIRST_NAME, null, TEST_LAST_NAME,
            TEST_EMAIL, TEST_TIMEZONE, TEST_HP_TYPE, testPersona.Id,
            new List<HealthcareFacility>(), testTenant.Id // Empty practices list
        );
        
        Test.startTest();
        System.runAs(TEST_USER_ADMIN) {
            try {
                CreateUserProvisioningStaging.run(
                    new List<CreateUserProvisioningStaging.Request>{request}
                );
                Assert.fail('Expected FlowException to be thrown for empty practices list');
            } catch (FlowException fe) {
                Assert.isTrue(fe.getMessage().contains('At least one practice is required'), 
                    'Should throw FlowException for empty practices list');
            }
        }
        Test.stopTest();
    }
    
    /**
     * @description Test validation with missing tenant ID
     * Covers: validateRequest - tenantId validation
     */
    @isTest
    static void testValidation_MissingTenantId() {
        User TEST_USER_ADMIN = getTestUserAdmin();
        List<HealthcareFacility> facilities = getTestHealthcareFacilities();
        Persona__c testPersona = getTestPersona();
        
        CreateUserProvisioningStaging.Request request = buildRequest(
            null, false, TEST_FIRST_NAME, null, TEST_LAST_NAME,
            TEST_EMAIL, TEST_TIMEZONE, TEST_HP_TYPE, testPersona.Id,
            facilities, null // Null tenant ID
        );
        
        Test.startTest();
        System.runAs(TEST_USER_ADMIN) {
            try {
                CreateUserProvisioningStaging.run(
                    new List<CreateUserProvisioningStaging.Request>{request}
                );
                Assert.fail('Expected FlowException to be thrown for missing tenant ID');
            } catch (FlowException fe) {
                Assert.isTrue(fe.getMessage().contains('Tenant ID is required'), 
                    'Should throw FlowException for missing tenant ID');
            }
        }
        Test.stopTest();
    }
    
    /**********************************************************************************
     * @description EDGE CASES AND DATA INTEGRITY TESTS
    ***********************************************************************************/
    
    /**
     * @description Test practice name extraction with null facility in list
     * Covers: createInputJSON method handling null facilities
     */
    @isTest
    static void testEdgeCase_NullFacilityInList() {
        User TEST_USER_ADMIN = getTestUserAdmin();
        Tenant__c testTenant = getTestTenant();
        List<HealthcareFacility> facilities = getTestHealthcareFacilities();
        Persona__c testPersona = getTestPersona();
        
        // Create list with null facility
        List<HealthcareFacility> practicesWithNull = new List<HealthcareFacility>{
            facilities[0],
            null,
            facilities[1]
        };
        
        CreateUserProvisioningStaging.Request request = buildRequest(
            null, false, TEST_FIRST_NAME, null, TEST_LAST_NAME,
            TEST_EMAIL, TEST_TIMEZONE, TEST_HP_TYPE, testPersona.Id,
            practicesWithNull, testTenant.Id
        );
        
        List<CreateUserProvisioningStaging.Response> responses;
        
        Test.startTest();
        System.runAs(TEST_USER_ADMIN) {
            responses = CreateUserProvisioningStaging.run(
                new List<CreateUserProvisioningStaging.Request>{request}
            );
        }
        Test.stopTest();
        
        // Should handle null facility gracefully
        Assert.isNotNull(responses[0].userProvisioningStagingId, 'Should create staging record despite null facility');
        
        // Verify JSON only contains non-null facilities
        UserProvisioningStaging__c staging = getStagingRecord(responses[0].userProvisioningStagingId);
        Map<String, Object> jsonData = (Map<String, Object>) JSON.deserializeUntyped(staging.InputJSON__c);
        List<Object> practices = (List<Object>) jsonData.get('practices');
        Assert.areEqual(2, practices.size(), 'Should only include non-null facilities');
    }
    
    /**
     * @description Test with singleNameOnly flag set to true
     * Covers: singleNameOnly field handling
     */
    @isTest
    static void testDataIntegrity_SingleNameOnlyTrue() {
        User TEST_USER_ADMIN = getTestUserAdmin();
        Tenant__c testTenant = getTestTenant();
        List<HealthcareFacility> facilities = getTestHealthcareFacilities();
        Persona__c testPersona = getTestPersona();
        
        CreateUserProvisioningStaging.Request request = buildRequest(
            null, true, null, null, 'SingleName', // singleNameOnly = true
            TEST_EMAIL, TEST_TIMEZONE, TEST_HP_TYPE, testPersona.Id,
            facilities, testTenant.Id
        );
        
        List<CreateUserProvisioningStaging.Response> responses;
        
        Test.startTest();
        System.runAs(TEST_USER_ADMIN) {
            responses = CreateUserProvisioningStaging.run(
                new List<CreateUserProvisioningStaging.Request>{request}
            );
        }
        Test.stopTest();
        
        // Verify singleNameOnly flag in JSON
        UserProvisioningStaging__c staging = getStagingRecord(responses[0].userProvisioningStagingId);
        Map<String, Object> jsonData = (Map<String, Object>) JSON.deserializeUntyped(staging.InputJSON__c);
        Assert.areEqual(true, jsonData.get('singleNameOnly'), 'singleNameOnly should be true in JSON');
    }
    
    /**
     * @description Test complete data flow with all field mappings
     * Covers: End-to-end data integrity verification
     */
    @isTest
    static void testDataIntegrity_CompleteFlow() {
        User TEST_USER_ADMIN = getTestUserAdmin();
        Tenant__c testTenant = getTestTenant();
        List<HealthcareFacility> facilities = getTestHealthcareFacilities();
        Persona__c testPersona = getTestPersona();
        
        String testSalutation = 'Prof';
        String testMiddleName = 'TestMiddle';
        
        CreateUserProvisioningStaging.Request request = buildRequest(
            testSalutation, false, TEST_FIRST_NAME, testMiddleName, TEST_LAST_NAME,
            TEST_EMAIL, TEST_TIMEZONE, TEST_HP_TYPE, testPersona.Id,
            facilities, testTenant.Id
        );
        
        List<CreateUserProvisioningStaging.Response> responses;
        
        Test.startTest();
        System.runAs(TEST_USER_ADMIN) {
            responses = CreateUserProvisioningStaging.run(
                new List<CreateUserProvisioningStaging.Request>{request}
            );
        }
        Test.stopTest();
        
        // Comprehensive verification
        Assert.areEqual(1, responses.size(), 'Should return one response');
        CreateUserProvisioningStaging.Response response = responses[0];
        Assert.isNotNull(response.userProvisioningStagingId, 'Staging ID should be populated');
        Assert.isNotNull(response.inputJSON, 'Input JSON should be populated');
        
        // Verify staging record
        UserProvisioningStaging__c staging = getStagingRecord(response.userProvisioningStagingId);
        Assert.areEqual('Create User in IDP', staging.Stage__c, 'Stage should be set correctly');
        Assert.areEqual('In Progress', staging.ProcessingStatus__c, 'Status should be set correctly');
        Assert.areEqual(testTenant.Id, staging.TenantId__c, 'Tenant ID should match');
        Assert.areEqual(response.inputJSON, staging.InputJSON__c, 'JSON should match response');
        
        // Verify JSON contains all expected fields with correct values
        Map<String, Object> jsonData = (Map<String, Object>) JSON.deserializeUntyped(staging.InputJSON__c);
        Assert.areEqual(testSalutation, jsonData.get('salutation'), 'Salutation should match');
        Assert.areEqual(false, jsonData.get('singleNameOnly'), 'singleNameOnly should be false');
        Assert.areEqual(TEST_FIRST_NAME, jsonData.get('firstName'), 'First name should match');
        Assert.areEqual(testMiddleName, jsonData.get('middleName'), 'Middle name should match');
        Assert.areEqual(TEST_LAST_NAME, jsonData.get('lastName'), 'Last name should match');
        Assert.areEqual(TEST_EMAIL, jsonData.get('email'), 'Email should match');
        Assert.areEqual(TEST_TIMEZONE, jsonData.get('timezone'), 'Timezone should match');
        Assert.areEqual(TEST_HP_TYPE, jsonData.get('healthcareProfessionalType'), 'HP Type should match');
        Assert.areEqual(TEST_PERSONA_NAME, jsonData.get('role'), 'Role should contain persona name');
        
        List<Object> practices = (List<Object>) jsonData.get('practices');
        Assert.areEqual(facilities.size(), practices.size(), 'Practices count should match');
    }
    
    /**********************************************************************************
     * @description PERSONA LOOKUP TESTS
    ***********************************************************************************/
    
    /**
     * @description Test persona lookup with invalid ID
     * Covers: getPersonaNamesByIds - invalid persona ID handling in bulk query
     */
    @isTest
    static void testPersonaLookup_InvalidPersonaId() {
        User TEST_USER_ADMIN = getTestUserAdmin();
        Tenant__c testTenant = getTestTenant();
        List<HealthcareFacility> facilities = getTestHealthcareFacilities();
        
        // Generate a fake persona ID using fflib_IDGenerator to avoid environment-specific hardcoded IDs
        String fakePersonaId = FflibIdGenerator.generate(Persona__c.SObjectType);
        
        CreateUserProvisioningStaging.Request request = buildRequest(
            null, false, TEST_FIRST_NAME, null, TEST_LAST_NAME,
            TEST_EMAIL, TEST_TIMEZONE, TEST_HP_TYPE, fakePersonaId,
            facilities, testTenant.Id
        );
        
        Test.startTest();
        System.runAs(TEST_USER_ADMIN) {
            try {
                CreateUserProvisioningStaging.run(
                    new List<CreateUserProvisioningStaging.Request>{request}
                );
                Assert.fail('Expected FlowException to be thrown for invalid persona ID');
            } catch (FlowException fe) {
                Assert.isTrue(fe.getMessage().contains('Persona not found'), 
                    'Should throw FlowException for invalid persona ID');
            }
        }
        Test.stopTest();
    }
    
    /**
     * @description Test persona lookup with valid ID
     * Covers: getPersonaNamesByIds - successful bulk persona lookup
     */
    @isTest
    static void testPersonaLookup_ValidPersonaId() {
        User TEST_USER_ADMIN = getTestUserAdmin();
        Tenant__c testTenant = getTestTenant();
        List<HealthcareFacility> facilities = getTestHealthcareFacilities();
        Persona__c testPersona = getTestPersona();
        
        CreateUserProvisioningStaging.Request request = buildRequest(
            null, false, TEST_FIRST_NAME, null, TEST_LAST_NAME,
            TEST_EMAIL, TEST_TIMEZONE, TEST_HP_TYPE, testPersona.Id,
            facilities, testTenant.Id
        );
        
        List<CreateUserProvisioningStaging.Response> responses;
        
        Test.startTest();
        System.runAs(TEST_USER_ADMIN) {
            responses = CreateUserProvisioningStaging.run(
                new List<CreateUserProvisioningStaging.Request>{request}
            );
        }
        Test.stopTest();
        
        // Verify persona name was correctly retrieved and stored in JSON
        Assert.isNotNull(responses[0].userProvisioningStagingId, 'Staging ID should be populated');
        UserProvisioningStaging__c staging = getStagingRecord(responses[0].userProvisioningStagingId);
        Map<String, Object> jsonData = (Map<String, Object>) JSON.deserializeUntyped(staging.InputJSON__c);
        Assert.areEqual(testPersona.Name, jsonData.get('role'), 'Role should contain persona name from lookup');
    }
}