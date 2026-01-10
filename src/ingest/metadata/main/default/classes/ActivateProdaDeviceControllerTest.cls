/**
 * @description Comprehensive test class for ActivateProdaDeviceController using Salesforce Test Data Factory Framework.
 *              Tests all aspects of PRODA device activation functionality including successful activations,
 *              validation failures, Account queries, and Identifier record creation.
 *
 *              Test Coverage Includes:
 *              - Successful device activation with valid parameters
 *              - Input validation for all required parameters
 *              - Account querying and Tenant ID validation
 *              - Identifier record creation with proper field mapping
 *              - Error handling for various failure scenarios
 *              - Integration with PRODAActivationService
 *
 * @group Test Classes
 * @see ActivateProdaDeviceController
 * @see PRODAActivationService
 * @see TstUtil
 * @see SObjectTestBuilder
 */
@IsTest(isParallel=False)
private class ActivateProdaDeviceControllerTest {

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
            Account testAccount = [SELECT Id, TenantID__c, TenantID__r.TenantID__c FROM Account WHERE TenantID__r.TenantID__c = :TEST_TENANT_ID LIMIT 1];
            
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
            ActivateProdaDeviceController.ActivationResult result = ActivateProdaDeviceController.activateDevice(testAccount.Id, TEST_PRODA_ORG_ID, TEST_DEVICE_NAME, TEST_ACTIVATION_CODE);
            Test.stopTest();
            
            // Verify success
            System.assert(result.isSuccess, 'Activation should be successful');
            System.assertNotEquals(null, result.identifierId, 'Identifier should be created');

            Identifier identifier = [SELECT Id, Name, IdValue, RANumber__c, ParentRecordId, NonTerminologyType__c, Status__c, SystemStatus__c, ExpiryDate__c FROM Identifier WHERE Id = :result.identifierId LIMIT 1];
            System.assertEquals('Device "' + identifier.Name + '" was created.', result.message, 'Success message should match');
            System.assertEquals(TEST_PRODA_ORG_ID, identifier.RANumber__c, 'RA Number should match');
            System.assertEquals(testAccount.Id, identifier.ParentRecordId, 'Parent Record ID should match');
            System.assertEquals(TEST_DEVICE_NAME, identifier.IdValue, 'Id Value should match');
            System.assertEquals('PRODA B2B Device', identifier.NonTerminologyType__c, 'Non Terminology Type should match');
            System.assertEquals('Active', identifier.Status__c, 'Status should match');
            System.assertEquals('Active', identifier.SystemStatus__c, 'System Status should match');
            System.assertEquals('23/11/2030', identifier.ExpiryDate__c, 'Expiry Date should be formatted as DD/MM/YYYY');
        }
    }

    /**
     * @description Test PRODA device activation failure when service returns isSuccess = false.
     *              Verifies that API errors (e.g., 500 Internal Server Error) are properly
     *              handled and returns appropriate failure results with error messages.
     */
    @isTest
    static void testActivationFailure() {
        String lastName = 'TestUser'+TEST_TENANT_ID;
        User testUser = [SELECT Id FROM User WHERE LastName = :lastName  AND TenantID__c = :TEST_TENANT_ID LIMIT 1];
        System.runAs(testUser) {
            // Get test account from setup
            Account testAccount = [SELECT Id FROM Account WHERE TenantID__r.TenantID__c = :TEST_TENANT_ID LIMIT 1];
            
            // Mock failed HTTP response
            String mockErrorBody = JSON.serialize(new Map<String, Object>{
                'timestamp' => '2025-09-23T14:12:13Z',
                'statusCode' => 500,
                'errorReason' => 'Error',
                'details' => null
            });
            createFailedProdaResponse(500, mockErrorBody);
            
            Test.startTest();
            try {
                ActivateProdaDeviceController.activateDevice(testAccount.Id, TEST_PRODA_ORG_ID, TEST_DEVICE_NAME, TEST_ACTIVATION_CODE);
                System.assert(false, 'Should have thrown AuraHandledException');
            } catch (AuraHandledException e) {
                System.assert(e.getMessage().contains('Please recheck the details and try again'), 'Error message should prompt user to recheck details');
            }
            Test.stopTest();
        }
    }

    /**
     * @description Test input validation for null parentRecordId (Account ID).
     *              Verifies that passing null Account ID triggers proper validation
     *              and returns failure result with appropriate error message.
     */
    @isTest
    static void testNullParentRecordIdValidation() {
        String lastName = 'TestUser'+TEST_TENANT_ID;
        User testUser = [SELECT Id FROM User WHERE LastName = :lastName  AND TenantID__c = :TEST_TENANT_ID LIMIT 1];
        System.runAs(testUser) {
            Test.startTest();
            try {
                ActivateProdaDeviceController.activateDevice(null, TEST_PRODA_ORG_ID, TEST_DEVICE_NAME, TEST_ACTIVATION_CODE);
                System.assert(false, 'Should have thrown AuraHandledException');
            } catch (AuraHandledException e) {
                System.assert(e.getMessage().contains('Account is required'), 'Error message should mention Account is required');
            }
            Test.stopTest();
        }
    }

    /**
     * @description Test input validation for blank RA Number (PRODA Organisation ID).
     *              Verifies that empty or blank RA Number triggers
     *              validation failure with appropriate error message.
     */
    @isTest
    static void testBlankRaNumberValidation() {
        String lastName = 'TestUser'+TEST_TENANT_ID;
        User testUser = [SELECT Id FROM User WHERE LastName = :lastName  AND TenantID__c = :TEST_TENANT_ID LIMIT 1];
        System.runAs(testUser) {
            // Get test account from setup
            Account testAccount = [SELECT Id FROM Account WHERE TenantID__r.TenantID__c = :TEST_TENANT_ID LIMIT 1];
            
            Test.startTest();
            try {
                ActivateProdaDeviceController.activateDevice(testAccount.Id, '', TEST_DEVICE_NAME, TEST_ACTIVATION_CODE);
                System.assert(false, 'Should have thrown AuraHandledException');
            } catch (AuraHandledException e) {
                System.assert(e.getMessage().contains('RA Number is required'), 'Error message should mention RA Number is required');
            }
            Test.stopTest();
        }
    }

    /**
     * @description Test input validation for blank device identifier.
     *              Verifies that empty or blank device identifier triggers validation
     *              failure with appropriate error message.
     */
    @isTest
    static void testBlankDeviceIdValidation() {
        String lastName = 'TestUser'+TEST_TENANT_ID;
        User testUser = [SELECT Id FROM User WHERE LastName = :lastName  AND TenantID__c = :TEST_TENANT_ID LIMIT 1];
        System.runAs(testUser) {
            // Get test account from setup
            Account testAccount = [SELECT Id FROM Account WHERE TenantID__r.TenantID__c = :TEST_TENANT_ID LIMIT 1];
            
            Test.startTest();
            try {
                ActivateProdaDeviceController.activateDevice(testAccount.Id, TEST_PRODA_ORG_ID, '', TEST_ACTIVATION_CODE);
                System.assert(false, 'Should have thrown AuraHandledException');
            } catch (AuraHandledException e) {
                System.assert(e.getMessage().contains('Device Identifier is required'), 'Error message should mention Device Identifier is required');
            }
            Test.stopTest();
        }
    }

    /**
     * @description Test input validation for blank activation code.
     *              Verifies that empty or blank activation code triggers validation
     *              failure with appropriate error message.
     */
    @isTest
    static void testBlankActivationCodeValidation() {
        String lastName = 'TestUser'+TEST_TENANT_ID;
        User testUser = [SELECT Id FROM User WHERE LastName = :lastName  AND TenantID__c = :TEST_TENANT_ID LIMIT 1];
        System.runAs(testUser) {
            // Get test account from setup
            Account testAccount = [SELECT Id FROM Account WHERE TenantID__r.TenantID__c = :TEST_TENANT_ID LIMIT 1];
            
            Test.startTest();
            try {
                ActivateProdaDeviceController.activateDevice(testAccount.Id, TEST_PRODA_ORG_ID, TEST_DEVICE_NAME, '');
                System.assert(false, 'Should have thrown AuraHandledException');
            } catch (AuraHandledException e) {
                System.assert(e.getMessage().contains('Device Activation Code is required'), 'Error message should mention Device Activation Code is required');
            }
            Test.stopTest();
        }
    }

    /**
     * @description Test input validation for activation code exceeding 40 characters.
     *              Verifies that activation code longer than 40 characters triggers validation
     *              failure with appropriate error message.
     */
    @isTest
    static void testActivationCodeTooLongValidation() {
        String lastName = 'TestUser'+TEST_TENANT_ID;
        User testUser = [SELECT Id FROM User WHERE LastName = :lastName  AND TenantID__c = :TEST_TENANT_ID LIMIT 1];
        System.runAs(testUser) {
            // Get test account from setup
            Account testAccount = [SELECT Id FROM Account WHERE TenantID__r.TenantID__c = :TEST_TENANT_ID LIMIT 1];
            
            // Create a 41-character activation code
            String tooLongCode = '12345678901234567890123456789012345678901';
            
            Test.startTest();
            try {
                ActivateProdaDeviceController.activateDevice(testAccount.Id, TEST_PRODA_ORG_ID, TEST_DEVICE_NAME, tooLongCode);
                System.assert(false, 'Should have thrown AuraHandledException');
            } catch (AuraHandledException e) {
                System.assert(e.getMessage().contains('cannot exceed 40 characters'), 'Error message should mention character limit');
            }
            Test.stopTest();
        }
    }

    /**
     * @description Test account not found scenario.
     *              Verifies that when an invalid Account ID is provided,
     *              proper error handling occurs with appropriate error message.
     */
    @isTest
    static void testAccountNotFound() {
        String lastName = 'TestUser'+TEST_TENANT_ID;
        User testUser = [SELECT Id FROM User WHERE LastName = :lastName  AND TenantID__c = :TEST_TENANT_ID LIMIT 1];
        System.runAs(testUser) {
            // Create a fake Account ID that doesn't exist
            Id fakeAccountId = generateFakeId(Account.SObjectType);
            
            Test.startTest();
            try {
                ActivateProdaDeviceController.activateDevice(fakeAccountId, TEST_PRODA_ORG_ID, TEST_DEVICE_NAME, TEST_ACTIVATION_CODE);
                System.assert(false, 'Should have thrown AuraHandledException');
            } catch (AuraHandledException e) {
                System.assert(e.getMessage().contains('Account not found'), 'Error message should mention Account not found');
            }
            Test.stopTest();
        }
    }

    // As per the HZCM-793 requirement, there will never be a situation where account will exist without tenant
    // so removing tenant check test methods. 

    /**
     * @description Test identifier creation with invalid date formats.
     *              Verifies that when API returns invalid date formats,
     *              the system throws an appropriate exception with user-friendly error message.
     */
    @isTest
    static void testIdentifierCreationWithInvalidKeyExpiryDate() {
        String lastName = 'TestUser'+TEST_TENANT_ID;
        User testUser = [SELECT Id FROM User WHERE LastName = :lastName  AND TenantID__c = :TEST_TENANT_ID LIMIT 1];
        System.runAs(testUser) {
            // Get test account from setup
            Account testAccount = [SELECT Id FROM Account WHERE TenantID__r.TenantID__c = :TEST_TENANT_ID LIMIT 1];
            
            // Mock successful HTTP response with invalid keyExpiry date format
            String mockResponseBody = JSON.serialize(new Map<String, Object>{
                'prodaOrgId' => TEST_PRODA_ORG_ID,
                'prodaDeviceName' => TEST_DEVICE_NAME,
                'deviceStatus' => 'ACTIVE',
                'keyStatus' => 'ACTIVE',
                'keyExpiry' => 'INVALID_DATE_FORMAT',
                'deviceExpiry' => '2030-11-23 15:37:28'
            });
            
            createSuccessfulProdaResponse(mockResponseBody);
            
            Test.startTest();
            try {
                ActivateProdaDeviceController.activateDevice(
                    testAccount.Id, TEST_PRODA_ORG_ID, TEST_DEVICE_NAME, TEST_ACTIVATION_CODE
                );
                System.assert(false, 'Should have thrown AuraHandledException for invalid System End Date');
            } catch (AuraHandledException e) {
                System.assert(e.getMessage().contains('Unable to parse the System End Date returned by PRODA'), 
                    'Error message should mention System End Date parsing failure');
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test identifier creation with invalid device expiry date format.
     *              Verifies that when API returns invalid device expiry date format,
     *              the system throws an appropriate exception with user-friendly error message.
     */
    @isTest
    static void testIdentifierCreationWithInvalidDeviceExpiryDate() {
        String lastName = 'TestUser'+TEST_TENANT_ID;
        User testUser = [SELECT Id FROM User WHERE LastName = :lastName  AND TenantID__c = :TEST_TENANT_ID LIMIT 1];
        System.runAs(testUser) {
            // Get test account from setup
            Account testAccount = [SELECT Id FROM Account WHERE TenantID__r.TenantID__c = :TEST_TENANT_ID LIMIT 1];
            
            // Mock successful HTTP response with invalid deviceExpiry date format
            String mockResponseBody = JSON.serialize(new Map<String, Object>{
                'prodaOrgId' => TEST_PRODA_ORG_ID,
                'prodaDeviceName' => TEST_DEVICE_NAME,
                'deviceStatus' => 'ACTIVE',
                'keyStatus' => 'ACTIVE',
                'keyExpiry' => '2026-03-22 15:37:28',
                'deviceExpiry' => 'ANOTHER_INVALID_DATE'
            });
            
            createSuccessfulProdaResponse(mockResponseBody);
            
            Test.startTest();
            try {
                ActivateProdaDeviceController.activateDevice(
                    testAccount.Id, TEST_PRODA_ORG_ID, TEST_DEVICE_NAME, TEST_ACTIVATION_CODE
                );
                System.assert(false, 'Should have thrown AuraHandledException for invalid Device End Date');
            } catch (AuraHandledException e) {
                System.assert(e.getMessage().contains('Unable to parse the Device End Date returned by PRODA'), 
                    'Error message should mention Device End Date parsing failure');
            }
            Test.stopTest();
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
            Account testAccount = [SELECT Id FROM Account WHERE TenantID__r.TenantID__c = :TEST_TENANT_ID LIMIT 1];
            
            // Mock HTTP callout exception
            Test.setMock(HttpCalloutMock.class, new MockHttpResponseGeneratorWithEx());
            
            Test.startTest();
            try {
                ActivateProdaDeviceController.activateDevice(testAccount.Id, TEST_PRODA_ORG_ID, TEST_DEVICE_NAME, TEST_ACTIVATION_CODE);
                System.assert(false, 'Should have thrown AuraHandledException');
            } catch (AuraHandledException e) {
                System.assert(e.getMessage().contains('Please recheck the details and try again'), 'Error message should prompt user to recheck details');
            }
            Test.stopTest();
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
     * @description Test insufficient permissions for Identifier object creation by removing HealthCloudFoundation.
     *              Verifies that when user lacks permission to create Identifier records,
     *              proper error handling occurs with "Insufficient permissions to create Identifier records" error.
     */
    @isTest
    static void testInsufficientIdentifierObjectPermissions() {
        String lastName = 'TestUser'+TEST_TENANT_ID;
        User testUser = [SELECT Id FROM User WHERE LastName = :lastName  AND TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        // Remove HealthCloudFoundation permission set which grants Identifier object create access
        PermissionSetAssignment psa = [SELECT Id FROM PermissionSetAssignment 
                                       WHERE PermissionSet.Name = 'HealthCloudFoundation' AND AssigneeId = :testUser.Id LIMIT 1];
        delete psa;
        
        System.runAs(testUser) {
            // Get test account from setup
            Account testAccount = [SELECT Id, TenantID__c, TenantID__r.TenantID__c FROM Account WHERE TenantID__r.TenantID__c = :TEST_TENANT_ID LIMIT 1];
            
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
            try {
                ActivateProdaDeviceController.activateDevice(testAccount.Id, TEST_PRODA_ORG_ID, TEST_DEVICE_NAME, TEST_ACTIVATION_CODE);
                System.assert(false, 'Should have thrown AuraHandledException for insufficient Identifier object permissions');
            } catch (AuraHandledException e) {
                System.assert(e.getMessage().contains('Insufficient permissions to create Identifier records'), 
                    'Error message should mention: Insufficient permissions to create Identifier records. Got: ' + e.getMessage());
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test insufficient permissions for Identifier object fields by removing AdminConsoleOrganisationSetupAccessBase.
     *              Verifies that when user lacks permission to create Identifier field records
     *              (including IdValue, RANumber__c, ParentRecordId, NonTerminologyType__c, Status__c, 
     *              SystemStatus__c, ExpiryDate__c, and SystemEndDate__c),
     *              proper error handling occurs with appropriate error message.
     */
    @isTest
    static void testInsufficientIdentifierFieldPermissions() {
        String lastName = 'TestUser'+TEST_TENANT_ID;
        User testUser = [SELECT Id FROM User WHERE LastName = :lastName  AND TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        // Remove AdminConsoleOrganisationSetupAccessBase permission set which grants Identifier field permissions (including ExpiryDate__c and SystemEndDate__c) and the account tenantID__c field permission
        PermissionSetAssignment psa = [SELECT Id FROM PermissionSetAssignment 
                                        WHERE PermissionSet.Name = 'AdminConsoleOrganisationSetupAccessBase' AND AssigneeId = :testUser.Id LIMIT 1];
        delete psa;
        
        // Add Account permissions to the TenantAccessPS permission set so that we can test this scenario.
        PermissionSet ps1 = [SELECT Id, Name FROM PermissionSet WHERE Name = 'TenantAccessPS' LIMIT 1];
        TstUtil.addFieldPermissions(ps1, 'Account', 'th_dev__TenantID__c', new Map<String, Boolean>{'read' => true, 'edit' => true});
        
        System.runAs(testUser) {
            // Get test account from setup
            Account testAccount = [SELECT Id, TenantID__c, TenantID__r.TenantID__c FROM Account WHERE TenantID__r.TenantID__c = :TEST_TENANT_ID LIMIT 1];
            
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
            try {
                ActivateProdaDeviceController.activateDevice(testAccount.Id, TEST_PRODA_ORG_ID, TEST_DEVICE_NAME, TEST_ACTIVATION_CODE);
                System.assert(false, 'Should have thrown AuraHandledException for insufficient permissions');
            } catch (AuraHandledException e) {
                System.assert(e.getMessage().contains('Insufficient permissions to create required Identifier fields.'), 
                    'Error message should mention insufficient permissions to create required Identifier fields: ' + e.getMessage());
            }
            Test.stopTest();
        }
    }

    /**
     * @description Test getTenantIdFromAccount with null accountId.
     *              Verifies that passing null accountId throws appropriate error.
     */
    @isTest
    static void testGetTenantIdFromAccountWithNull() {
        String lastName = 'TestUser'+TEST_TENANT_ID;
        User testUser = [SELECT Id FROM User WHERE LastName = :lastName  AND TenantID__c = :TEST_TENANT_ID LIMIT 1];
        System.runAs(testUser) {
            Test.startTest();
            try {
                ActivateProdaDeviceController.getTenantIdFromAccount(null);
                System.assert(false, 'Should have thrown AuraHandledException for null accountId');
            } catch (AuraHandledException e) {
                System.assert(e.getMessage().contains('Account record ID must be selected'), 
                    'Error message should mention Account record ID must be selected');
            }
            Test.stopTest();
        }
    }

    /**
     * @description Test getTenantIdFromAccount with junk/non-existent record ID.
     *              Verifies that passing invalid accountId throws appropriate error.
     */
    @isTest
    static void testGetTenantIdFromAccountWithJunkId() {
        String lastName = 'TestUser'+TEST_TENANT_ID;
        User testUser = [SELECT Id FROM User WHERE LastName = :lastName  AND TenantID__c = :TEST_TENANT_ID LIMIT 1];
        System.runAs(testUser) {
            // Create a fake Account ID that doesn't exist
            Id fakeAccountId = generateFakeId(Account.SObjectType);
            
            Test.startTest();
            try {
                ActivateProdaDeviceController.getTenantIdFromAccount(fakeAccountId);
                System.assert(false, 'Should have thrown AuraHandledException for non-existent accountId');
            } catch (AuraHandledException e) {
                System.assert(e.getMessage().contains('Account not found'), 
                    'Error message should mention Account not found');
            }
            Test.stopTest();
        }
    }

    /**
     * @description Test DML exception handling when creating duplicate Identifier.
     *              Verifies that when a duplicate Identifier is created (violating unique constraints),
     *              proper DML exception handling occurs with appropriate error message.
     */
    @isTest
    static void testDuplicateIdentifierDMLException() {
        String lastName = 'TestUser'+TEST_TENANT_ID;
        User testUser = [SELECT Id FROM User WHERE LastName = :lastName  AND TenantID__c = :TEST_TENANT_ID LIMIT 1];
        System.runAs(testUser) {
            // Get test account from setup
            Account testAccount = [SELECT Id, TenantID__c, TenantID__r.TenantID__c FROM Account WHERE TenantID__r.TenantID__c = :TEST_TENANT_ID LIMIT 1];
            
            // First, create an Identifier with the same details that would be created during activation
            Map<String, Schema.RecordTypeInfo> recordTypeMap = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName();
            Id nonTerminologyRecordTypeId = recordTypeMap.containsKey('NonTerminology') 
                ? recordTypeMap.get('NonTerminology').getRecordTypeId() 
                : null;
            
            Identifier existingIdentifier = new Identifier(
                IdValue = TEST_DEVICE_NAME,
                RANumber__c = TEST_PRODA_ORG_ID,
                ParentRecordId = testAccount.Id,
                NonTerminologyType__c = 'PRODA B2B Device',
                Status__c = 'Active',
                SystemStatus__c = 'Active',
                RecordTypeId = nonTerminologyRecordTypeId
            );
            insert existingIdentifier;
            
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
            try {
                ActivateProdaDeviceController.activateDevice(testAccount.Id, TEST_PRODA_ORG_ID, TEST_DEVICE_NAME, TEST_ACTIVATION_CODE);
                System.assert(false, 'Should have thrown AuraHandledException for duplicate Identifier');
            } catch (AuraHandledException e) {
                System.assert(e.getMessage().contains('Failed to create Identifier record'), 
                    'Error message should mention failed to create Identifier record');
            }
            Test.stopTest();
        }
    }

    /**
     * @description Generates a fake Salesforce ID for testing purposes.
     *              Creates a valid-format ID that doesn't exist in the database.
     * @param sObjectType The SObject type to generate an ID for
     * @return A fake but valid-format Salesforce ID
     */
    private static Id generateFakeId(Schema.SObjectType sObjectType) {
        String prefix = sObjectType.getDescribe(SObjectDescribeOptions.DEFERRED).getKeyPrefix();
        String fakeId = prefix + '0'.repeat(15 - prefix.length());
        return (Id) fakeId;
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