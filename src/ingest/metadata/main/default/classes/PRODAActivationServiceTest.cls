/**
 * @description Comprehensive test class for PRODAActivationService using Salesforce Test Data Factory Framework.
 *              Tests all aspects of PRODA device activation functionality including successful activations,
 *              validation failures, API communication errors, and response processing.
 *              
 *              Test Coverage Includes:
 *              - Successful device activation with valid request
 *              - Activation failures with various HTTP status codes
 *              - Input validation for all required parameters
 *              - HTTP callout exception handling
 *              - Response format validation and error processing
 *              - Mock HTTP response generation for different scenarios
 * 
 * @group Test Classes
 * @see PRODAActivationService
 * @see TestDataFactoryBase
 * @see TstUtil
 * @see SObjectTestBuilder
 */
@isTest
private class PRODAActivationServiceTest {
    
    // Test data constants
    private static final String TEST_PRODA_ORG_ID = 'TEST123456789';
    private static final String TEST_DEVICE_NAME = 'TestDevice001';
    private static final String TEST_ACTIVATION_CODE = 'DAC123456789';
    private static final String TEST_TENANT_ID = 'TENANT001';
    private static final String ORGANISATION_RECORD_TYPE = 'Organisation';
    private static final Id ORGANISATION_RECORD_TYPE_ID = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get(ORGANISATION_RECORD_TYPE).getRecordTypeId();

    
    /**
     * @description Test data setup method using TestDataFactoryBase framework.
     *              Creates required test data including Tenant__c and Account records
     *              with proper relationships for PRODA activation testing.
     *              
     *              Creates:
     *              - Tenant__c record with TEST_TENANT_ID
     *              - Account record linked to the tenant
     *              - All records created with SYSTEM_MODE access level
     */
    @TestSetup
    static void setupTestData() {

        //Create org level record owner
        User ownerUser = TstAccountUtil.createOrgLevelRecordOwner();

        //Create a data creation user with the custom minimum access profile 'CustomerBusinessPersona'
        User adminConsoleUser = TstUtil.createRunAsUser(
            'CustomerBusinessPersona', 
            new List<String>{'TenantAccessPS', 'AdminConsoleOrganisationSetupAccess', 'OutboundIntegrationStd', 'OutboundIntegrationBase', 'AdministrationConsoleAccess', 'AdminConsoleOrganisationSetupAccessBase', 'HealthCloudFoundation'}, 
            new Map<String, Object>{'th_dev__TenantID__c' => TEST_TENANT_ID, 'LastName' => 'TestUser'+TEST_TENANT_ID}
        );

        //Create public group for tenant sharing
        Group publicGroup = TstBase.createRegularPublicGroup('Test Tenant Group');

        //Add org level record owner to public group
        GroupMember ownerUserGM = new GroupMember(
            UserOrGroupId = ownerUser.Id,
            GroupId = publicGroup.Id
        );
        GroupMember adminConsoleUserGM = new GroupMember(
            UserOrGroupId = adminConsoleUser.Id,
            GroupId = publicGroup.Id
        );
        insert new List<GroupMember>{ ownerUserGM, adminConsoleUserGM };

        System.runAs(adminConsoleUser) {
            // Create test Tenant__c record with TEST_TENANT_ID
            Map<String, Object> tenantData = new Map<String, Object>{
                'Name' => 'Test Tenant',
                'TenantID__c' => TEST_TENANT_ID
            };
            SObjectTestBuilder tenantBuilder = new SObjectTestBuilder(Tenant__c.SObjectType, tenantData);
            SObject tenantRecord = tenantBuilder.build().getRecord();
            Database.insert(tenantRecord, true, AccessLevel.SYSTEM_MODE);
            Id tenantId = (Id)tenantRecord.get('Id');

            Map<String, Object> featureData = new Map<String, Object>{
                'FeatureAPIName__c' => 'DefaultTenantLevel',
                'TenantID__c' => tenantId,
                'PublicGroupID__c' => publicGroup.Id
            };
            SObjectTestBuilder featureBuilder = new SObjectTestBuilder(Feature__c.SObjectType, featureData);
            Feature__c testFeature = (Feature__c) featureBuilder.build().getRecord();
            testFeature.IsPublicGroupFeature__c = true;
            testFeature.IsTemplate__c = false;
            Database.insert(testFeature, true, AccessLevel.SYSTEM_MODE);

            // Create test account with tenant ID
            Map<String, Object> accountData = new Map<String, Object>{
                'Name' => 'Test Account',
                'TenantID__c' => tenantId,
                'RecordTypeId' => ORGANISATION_RECORD_TYPE_ID
            };

            SObjectTestBuilder accountBuilder = new SObjectTestBuilder(Account.SObjectType, accountData);
            Account testAccount = (Account) accountBuilder.build().getRecord();
            Database.insert(testAccount, true, AccessLevel.SYSTEM_MODE);
        }
    }

    /**
     * @description Simple test to verify test data setup works
     */
    @IsTest
    static void testSetupData() {
        String lastName = 'TestUser'+TEST_TENANT_ID;
        User testUser = [SELECT Id FROM User WHERE LastName = :lastName  AND TenantID__c = :TEST_TENANT_ID LIMIT 1];
        System.runAs(testUser) {
            // Verify test data was created
            List<Tenant__c> tenants = [SELECT Id, Name, TenantID__c FROM Tenant__c WHERE TenantID__c = :TEST_TENANT_ID];
            System.assertEquals(1, tenants.size(), 'Should have created one tenant record');
            
            List<Account> accounts = [SELECT Id, Name, TenantID__c FROM Account WHERE Name = :'Test Account'];
            System.assertEquals(1, accounts.size(), 'Should have created one account record');
        }
    }
    
    /**
     * @description Test successful PRODA device activation with valid request and 200 response.
     *              Verifies that a properly formatted activation request results in successful
     *              device activation and returns expected response data including device status,
     *              key status, and expiry information.
     */
    @isTest
    static void testSuccessfulDeviceActivation() {
        String lastName = 'TestUser'+TEST_TENANT_ID;
        User testUser = [SELECT Id FROM User WHERE LastName = :lastName  AND TenantID__c = :TEST_TENANT_ID LIMIT 1];
        System.runAs(testUser) {
            // Get test account from setup
            Account testAccount = [SELECT Id, TenantID__c, TenantID__r.TenantID__c FROM Account WHERE TenantID__r.TenantID__c = :TEST_TENANT_ID WITH SYSTEM_MODE LIMIT 1];
            // Create activation request
            PRODAActivationService.ActivationRequest request = new PRODAActivationService.ActivationRequest(
                TEST_PRODA_ORG_ID,
                TEST_DEVICE_NAME,
                TEST_ACTIVATION_CODE,
                testAccount.TenantID__r.TenantID__c
            );
            
            // Mock successful HTTP response
            String mockResponseBody = JSON.serialize(new Map<String, Object>{
                'prodaOrgId' => TEST_PRODA_ORG_ID,
                'prodaDeviceName' => TEST_DEVICE_NAME,
                'deviceStatus' => 'ACTIVE',
                'keyStatus' => 'ACTIVE',
                'keyExpiry' => '2026-03-22 15:37:28',
                'deviceExpiry' => '2030-11-23 15:37:28'
            });
            
            createSuccessfulProdaResponse(mockResponseBody);
            
            Test.startTest();
            PRODAActivationService.ActivationResult result = PRODAActivationService.activateDevice(request);
            Test.stopTest();
            
            // Verify success
            System.assert(result.isSuccess, 'Activation should be successful');
            System.assertEquals('Device activated successfully.', result.message, 'Success message should match');
            System.assertNotEquals(null, result.activationResponse, 'Activation response should be returned');
            
            // Verify response data
            Map<String, Object> response = result.activationResponse;
            System.assertEquals('ACTIVE', response.get('deviceStatus'), 'Device status should be Active');
            System.assertEquals('ACTIVE', response.get('keyStatus'), 'Key status should be Active');
            System.assertEquals('2026-03-22 15:37:28', response.get('keyExpiry'), 'Key expiry should be 2026-03-22 15:37:28');
            System.assertEquals('2030-11-23 15:37:28', response.get('deviceExpiry'), 'Device expiry should be 2030-11-23 15:37:28');
        }
    }
    
    /**
     * @description Test PRODA device activation failure with non-200 HTTP status code.
     *              Verifies that API errors (e.g., 500 Internal Server Error) are properly
     *              handled and return appropriate failure results with error messages.
     */
    @isTest
    static void testActivationFailure() {
        String lastName = 'TestUser'+TEST_TENANT_ID;
        User testUser = [SELECT Id FROM User WHERE LastName = :lastName  AND TenantID__c = :TEST_TENANT_ID LIMIT 1];
        System.runAs(testUser) {
            // Get test account from setup
            Account testAccount = [SELECT Id, TenantID__c, TenantID__r.TenantID__c FROM Account WHERE TenantID__r.TenantID__c = :TEST_TENANT_ID WITH SYSTEM_MODE LIMIT 1];
            
            // Create activation request
            PRODAActivationService.ActivationRequest request = new PRODAActivationService.ActivationRequest(
                TEST_PRODA_ORG_ID,
                TEST_DEVICE_NAME,
                TEST_ACTIVATION_CODE,
                testAccount.TenantID__r.TenantID__c
            );
            
            // Mock failed HTTP response
            String mockErrorBody = JSON.serialize(new Map<String, Object>{
                'timestamp' => '2025-09-23T14:12:13Z',
                'statusCode' => 500,
                'errorReason' => 'Error',
                'details' => null
            });
            createFailedProdaResponse(500, mockErrorBody);
            
            Test.startTest();
            PRODAActivationService.ActivationResult result = PRODAActivationService.activateDevice(request);
            Test.stopTest();
            
            // Verify failure
            System.assert(!result.isSuccess, 'Activation should fail');
            System.assert(result.message.contains('Activation failed'), 'Error message should indicate failure');
            System.assertEquals(null, result.activationResponse, 'Activation response should be null on failure');
        }
    }
    
    /**
     * @description Test input validation for null activation request.
     *              Verifies that passing null request parameter triggers proper validation
     *              and returns failure result with appropriate error message.
     */
    @isTest
    static void testNullRequestValidation() {
        String lastName = 'TestUser'+TEST_TENANT_ID;
        User testUser = [SELECT Id FROM User WHERE LastName = :lastName  AND TenantID__c = :TEST_TENANT_ID LIMIT 1];
        System.runAs(testUser) {
            Test.startTest();
            PRODAActivationService.ActivationResult result = PRODAActivationService.activateDevice(null);
            Test.stopTest();
            
            System.assert(!result.isSuccess, 'Result should indicate failure');
            System.assert(result.message.contains('cannot be null'), 'Error message should indicate null request');
        }
    }
    
    /**
     * @description Test input validation for blank PRODA Organisation ID.
     *              Verifies that empty or blank PRODA Org ID (RA Number) triggers
     *              validation failure with appropriate error message.
     */
    @isTest
    static void testBlankProdaOrgIdValidation() {
        String lastName = 'TestUser'+TEST_TENANT_ID;
        User testUser = [SELECT Id FROM User WHERE LastName = :lastName  AND TenantID__c = :TEST_TENANT_ID LIMIT 1];
        System.runAs(testUser) {
            // Get test account from setup
            Account testAccount = [SELECT Id, TenantID__c, TenantID__r.TenantID__c FROM Account WHERE TenantID__r.TenantID__c = :TEST_TENANT_ID WITH SYSTEM_MODE LIMIT 1];
            
            PRODAActivationService.ActivationRequest request = new PRODAActivationService.ActivationRequest(
                '', // Blank PRODA Org ID
                TEST_DEVICE_NAME,
                TEST_ACTIVATION_CODE,
                testAccount.TenantID__r.TenantID__c
            );
            
            Test.startTest();
            PRODAActivationService.ActivationResult result = PRODAActivationService.activateDevice(request);
            Test.stopTest();
            
            System.assert(!result.isSuccess, 'Result should indicate failure');
            System.assert(result.message.contains('PRODA Organisation ID'), 'Error message should mention PRODA Org ID');
        }
    }
    
    /**
     * @description Test input validation for blank device name.
     *              Verifies that empty or blank device name triggers validation
     *              failure with appropriate error message.
     */
    @isTest
    static void testBlankDeviceNameValidation() {
        String lastName = 'TestUser'+TEST_TENANT_ID;
        User testUser = [SELECT Id FROM User WHERE LastName = :lastName  AND TenantID__c = :TEST_TENANT_ID LIMIT 1];
        System.runAs(testUser) {
            // Get test account from setup
            Account testAccount = [SELECT Id, TenantID__c, TenantID__r.TenantID__c FROM Account WHERE TenantID__r.TenantID__c = :TEST_TENANT_ID WITH SYSTEM_MODE LIMIT 1];
            
            PRODAActivationService.ActivationRequest request = new PRODAActivationService.ActivationRequest(
                TEST_PRODA_ORG_ID,
                '', // Blank device name
                TEST_ACTIVATION_CODE,
                testAccount.TenantID__r.TenantID__c
            );
            
            Test.startTest();
            PRODAActivationService.ActivationResult result = PRODAActivationService.activateDevice(request);
            Test.stopTest();
            
            System.assert(!result.isSuccess, 'Result should indicate failure');
            System.assert(result.message.contains('Device Name'), 'Error message should mention Device Name');
        }
    }
    
    /**
     * @description Test input validation for blank Device Activation Code (DAC).
     *              Verifies that empty or blank activation code triggers validation
     *              failure with appropriate error message.
     */
    @isTest
    static void testBlankActivationCodeValidation() {
        String lastName = 'TestUser'+TEST_TENANT_ID;
        User testUser = [SELECT Id FROM User WHERE LastName = :lastName  AND TenantID__c = :TEST_TENANT_ID LIMIT 1];
        System.runAs(testUser) {
            // Get test account from setup
            Account testAccount = [SELECT Id, TenantID__c, TenantID__r.TenantID__c FROM Account WHERE TenantID__r.TenantID__c = :TEST_TENANT_ID WITH SYSTEM_MODE LIMIT 1];
            
            PRODAActivationService.ActivationRequest request = new PRODAActivationService.ActivationRequest(
                TEST_PRODA_ORG_ID,
                TEST_DEVICE_NAME,
                '', // Blank activation code
                testAccount.TenantID__r.TenantID__c
            );
            
            Test.startTest();
            PRODAActivationService.ActivationResult result = PRODAActivationService.activateDevice(request);
            Test.stopTest();
            
            System.assert(!result.isSuccess, 'Result should indicate failure');
            System.assert(result.message.contains('Device Activation Code'), 'Error message should mention Activation Code');
        }
    }
    
    /**
     * @description Test input validation for null tenant ID.
     *              Verifies that null tenant ID triggers validation failure
     *              with appropriate error message.
     */
    @isTest
    static void testNullTenantIdValidation() {
        String lastName = 'TestUser'+TEST_TENANT_ID;
        User testUser = [SELECT Id FROM User WHERE LastName = :lastName  AND TenantID__c = :TEST_TENANT_ID LIMIT 1];
        System.runAs(testUser) {
            PRODAActivationService.ActivationRequest request = new PRODAActivationService.ActivationRequest(
                TEST_PRODA_ORG_ID,
                TEST_DEVICE_NAME,
                TEST_ACTIVATION_CODE,
                null // Null tenant ID
            );
            
            Test.startTest();
            PRODAActivationService.ActivationResult result = PRODAActivationService.activateDevice(request);
            Test.stopTest();
            
            System.assert(!result.isSuccess, 'Result should indicate failure');
            System.assert(result.message.contains('Tenant ID'), 'Error message should mention Tenant ID');
        }
    }
    
    /**
     * @description Test HTTP callout exception handling during API communication.
     *              Verifies that network errors, timeouts, or other callout exceptions
     *              are properly caught and handled with appropriate error messages.
     */
    @isTest
    static void testHttpCalloutException() {
        String lastName = 'TestUser'+TEST_TENANT_ID;
        User testUser = [SELECT Id FROM User WHERE LastName = :lastName  AND TenantID__c = :TEST_TENANT_ID LIMIT 1];
        System.runAs(testUser) {
            // Get test account from setup
            Account testAccount = [SELECT Id, TenantID__c, TenantID__r.TenantID__c FROM Account WHERE TenantID__r.TenantID__c = :TEST_TENANT_ID WITH SYSTEM_MODE LIMIT 1];
            
            PRODAActivationService.ActivationRequest request = new PRODAActivationService.ActivationRequest(
                TEST_PRODA_ORG_ID,
                TEST_DEVICE_NAME,
                TEST_ACTIVATION_CODE,
                testAccount.TenantID__r.TenantID__c
            );
            
            // Mock HTTP callout exception
            Test.setMock(HttpCalloutMock.class, new MockHttpResponseGeneratorWithEx());
            
            Test.startTest();
            PRODAActivationService.ActivationResult result = PRODAActivationService.activateDevice(request);
            Test.stopTest();
            
            System.assert(!result.isSuccess, 'Result should indicate failure');
            System.assert(result.message.contains('Failed to communicate with PRODA API'), 'Error message should mention API communication failure');
        }
    }
    
    /**
     * @description Test handling of invalid response format from PRODA API.
     *              Verifies that empty or malformed response data triggers proper
     *              error handling and returns failure result with appropriate message.
     */
    @isTest
    static void testInvalidResponseFormat() {
        String lastName = 'TestUser'+TEST_TENANT_ID;
        User testUser = [SELECT Id FROM User WHERE LastName = :lastName  AND TenantID__c = :TEST_TENANT_ID LIMIT 1];
        System.runAs(testUser) {
            // Get test account from setup
            Account testAccount = [SELECT Id, TenantID__c, TenantID__r.TenantID__c FROM Account WHERE TenantID__r.TenantID__c = :TEST_TENANT_ID WITH SYSTEM_MODE LIMIT 1];
            
            PRODAActivationService.ActivationRequest request = new PRODAActivationService.ActivationRequest(
                TEST_PRODA_ORG_ID,
                TEST_DEVICE_NAME,
                TEST_ACTIVATION_CODE,
                testAccount.TenantID__c
            );
            
            // Mock response with invalid format (empty map)
            String mockResponseBody = JSON.serialize(new Map<String, Object>());
            
            createSuccessfulProdaResponse(mockResponseBody);
            
            Test.startTest();
            PRODAActivationService.ActivationResult result = PRODAActivationService.activateDevice(request);
            Test.stopTest();
            
            System.assert(!result.isSuccess, 'Result should indicate failure');
            System.assert(result.message.contains('Invalid response format'), 'Error message should mention invalid response format');
        }
    }
    
    public static void createSuccessfulProdaResponse(String responseBody) {
        Map<String, String> headers = new Map<String, String> {
            'Content-Type' => 'application/json'
        };
        
        HttpMock.setResponse(200, responseBody, headers);
        
        Test.setMock(HttpCalloutMock.class, HttpMock.getInstance());
    }
    
    public static void createFailedProdaResponse(Integer statusCode, String responseBody) {
        Map<String, String> headers = new Map<String, String> {
            'Content-Type' => 'application/json'
        };
        
        HttpMock.setResponse(statusCode, responseBody, headers);
        
        Test.setMock(HttpCalloutMock.class, HttpMock.getInstance());
    }
    
    /**
     * @description Mock HTTP response generator that simulates callout exceptions.
     *              Implements HttpCalloutMock interface to test exception handling
     *              by throwing CalloutException during HTTP request processing.
     */
    private class MockHttpResponseGeneratorWithEx implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            throw new CalloutException('Simulated callout exception');
        }
    }
}