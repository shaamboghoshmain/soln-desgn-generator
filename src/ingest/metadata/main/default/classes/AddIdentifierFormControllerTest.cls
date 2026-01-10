/**
 * @description Comprehensive test class for AddIdentifierFormController using Salesforce Test Data Factory Framework.
 *              Tests all aspects of Identifier creation functionality including getIdentifierTypes and createIdentifier methods.
 *
 *              Test Coverage Includes:
 *              - Successful identifier creation with valid parameters
 *              - Input validation for all required parameters (blank values, invalid length, non-numeric)
 *              - IdentifierConfiguration querying and validation
 *              - CodeSetBundle (IdTypeCode) validation
 *              - General record type retrieval and validation
 *              - User permission validation (object and field level)
 *              - Identifier record creation and DML handling
 *              - Error handling for various failure scenarios
 *              - Integration with test data factory framework
 *
 * @group Test Classes
 * @see AddIdentifierFormController
 * @see TstUtil
 * @see SObjectTestBuilder
 * @see TestDataFactoryBase
 */
@IsTest
private class AddIdentifierFormControllerTest {

    // Test data constants
    private static final String TEST_TENANT_ID = 'TENANT-ADD-ID-001';
    private static final String ORGANISATION_RECORD_TYPE = 'Organisation';
    private static final String TEST_IDENTIFIER_VALUE = '8003628233288784'; // 16 digits
    private static final String GENERAL_RECORD_TYPE = 'General';
    private static final Id ORGANISATION_RECORD_TYPE_ID = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get(ORGANISATION_RECORD_TYPE).getRecordTypeId();

    /**
     * @description Test data setup method using TestDataFactoryBase framework.
     *              Creates required test data including:
     *              - User with CustomerBusinessPersona profile and required permission sets:
     *                * AdministrationConsoleAccess
     *                * AdminConsoleOrganisationSetupAccessBase
     *                * HealthCloudFoundation
     *              - Tenant__c record
     *              - Account (Organisation) record
     *              - CodeSet, CodeSetBundle for HPI-O identifier type
     *              - IdentifierConfiguration for HPI-O
     */
    @TestSetup
    static void setupTestData() {
        // Create org level record owner
        User ownerUser = TstAccountUtil.createOrgLevelRecordOwner();

        // Create test user with CustomerBusinessPersona profile and required permission sets
        User testUser = TstUtil.createRunAsUser(
            TstBase.CUSTOMER_BUSINESS_PERSONA_PROFILE,
            new List<String>{
                'AdministrationConsoleAccess',
                'AdminConsoleOrganisationSetupAccessBase',
                'AdminConsoleOrganisationSetupAccess',
                'HealthCloudFoundation'
            },
            new Map<String, Object>{
                'th_dev__TenantID__c' => TEST_TENANT_ID,
                'LastName' => 'TestUser' + TEST_TENANT_ID,
                'Email' => 'addidentifier.testuser@test.com'
            }
        );

        // Create public group for tenant sharing
        Group publicGroup = TstBase.createRegularPublicGroup('Test Identifier Tenant Group');

        // Add users to public group
        List<GroupMember> groupMembers = new List<GroupMember>{
            new GroupMember(UserOrGroupId = ownerUser.Id, GroupId = publicGroup.Id),
            new GroupMember(UserOrGroupId = testUser.Id, GroupId = publicGroup.Id)
        };
        insert groupMembers;

        System.runAs(testUser) {
            // Create Tenant__c record
            Map<String, Object> tenantData = new Map<String, Object>{
                'Name' => 'Test Identifier Tenant',
                'TenantID__c' => TEST_TENANT_ID
            };
            SObjectTestBuilder tenantBuilder = new SObjectTestBuilder(Tenant__c.SObjectType, tenantData);
            SObject tenantRecord = tenantBuilder.build().getRecord();
            Database.insert(tenantRecord, true, AccessLevel.SYSTEM_MODE);
            Id tenantId = (Id)tenantRecord.get('Id');

            // Create Feature record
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

            // Create test Account (Organisation)
            Map<String, Object> accountData = new Map<String, Object>{
                'Name' => 'Test Organisation Account',
                'TenantID__c' => tenantId,
                'RecordTypeId' => ORGANISATION_RECORD_TYPE_ID
            };
            SObjectTestBuilder accountBuilder = new SObjectTestBuilder(Account.SObjectType, accountData);
            Account testAccount = (Account) accountBuilder.build().getRecord();
            Database.insert(testAccount, true, AccessLevel.SYSTEM_MODE);

            // Create CodeSet for HPI-O
            Map<String, Object> codeSetData = new Map<String, Object>{
                'Name' => 'HPI-O',
                'Code' => 'NOI',
                'IsActive' => true
            };
            SObjectTestBuilder codeSetBuilder = new SObjectTestBuilder(CodeSet.SObjectType, codeSetData);
            CodeSet testCodeSet = (CodeSet) codeSetBuilder.build().getRecord();
            testCodeSet.SourceSystem = 'http://ns.electronichealth.net.au/id/hi/hpio/1.0';
            Database.insert(testCodeSet, true, AccessLevel.SYSTEM_MODE);

            // Create CodeSetBundle for HPI-O
            Map<String, Object> codeSetBundleData = new Map<String, Object>{
                'Name' => 'HPI-O',
                'ExternalID__c' => 'CSB-HPI-O-NOI'
            };
            SObjectTestBuilder codeSetBundleBuilder = new SObjectTestBuilder(CodeSetBundle.SObjectType, codeSetBundleData);
            CodeSetBundle testCodeSetBundle = (CodeSetBundle) codeSetBundleBuilder.build().getRecord();
            testCodeSetBundle.CodeSet1Id = testCodeSet.Id;
            Database.insert(testCodeSetBundle, true, AccessLevel.SYSTEM_MODE);

            // Create IdentifierConfiguration for HPI-O (Organisation display object)
            Map<String, Object> identifierConfigData = new Map<String, Object>{
                'Name' => 'HPI-O',
                'IdType__c' => 'HPI-O',
                'IdSubType__c' => null,
                'Active__c' => true,
                'DisplayObject__c' => 'Organisation',
                'DisplayDefault__c' => true,
                'DisplayOrder__c' => 1,
                'IdTypeCode__c' => testCodeSetBundle.Id
            };
            SObjectTestBuilder identifierConfigBuilder = new SObjectTestBuilder(IdentifierConfiguration__c.SObjectType, identifierConfigData);
            IdentifierConfiguration__c testIdentifierConfig = (IdentifierConfiguration__c) identifierConfigBuilder.build().getRecord();
            Database.insert(testIdentifierConfig, true, AccessLevel.SYSTEM_MODE);

            // Create second IdentifierConfiguration without IdTypeCode (for negative testing)
            // Set different IdType__c to avoid validation rule for unique Active combinations
            Map<String, Object> identifierConfigDataNoCode = new Map<String, Object>{
                'Name' => 'Test Config No Code',
                'IdType__c' => 'TestType',
                'IdSubType__c' => null,
                'Active__c' => true,
                'DisplayObject__c' => 'Organisation',
                'DisplayDefault__c' => false,
                'DisplayOrder__c' => 2
                // Deliberately NOT setting IdTypeCode__c for negative test scenario
            };
            SObjectTestBuilder identifierConfigBuilderNoCode = new SObjectTestBuilder(IdentifierConfiguration__c.SObjectType, identifierConfigDataNoCode);
            IdentifierConfiguration__c testIdentifierConfigNoCode = (IdentifierConfiguration__c) identifierConfigBuilderNoCode.build().getRecord();
            Database.insert(testIdentifierConfigNoCode, true, AccessLevel.SYSTEM_MODE);
        }
    }

    /**
     * @description Helper method to get the test user created in @TestSetup
     * @return User The test user with required permissions
     */
    private static User getTestUser() {
        return [SELECT Id FROM User WHERE Email = 'addidentifier.testuser@test.com' AND IsActive = true LIMIT 1];
    }

    /**
     * @description Test successful retrieval of HPI-O Identifier Type using HPIOValidator
     */
    @IsTest
    static void testGetIdentifierTypesSuccess() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            Test.startTest();
            List<AddIdentifierFormController.IdentifierTypeOption> options = AddIdentifierFormController.getIdentifierTypes();
            Test.stopTest();

            // Verify results
            System.assertNotEquals(null, options, 'Options list should not be null');
            System.assertEquals(1, options.size(), 'Should return only HPI-O configuration');
            System.assertEquals('HPI-O', options[0].name, 'Configuration name should be HPI-O');
            System.assertNotEquals(null, options[0].id, 'Id should be populated');
        }
    }

    /**
     * @description Test getIdentifierTypes with insufficient permissions
     */
    @IsTest
    static void testGetIdentifierTypesInsufficientPermissions() {
        // Create user without required permissions
        User testUserNoPermissions = TstUtil.createRunAsUser(
            TstUtil.MINIMUM_ACCESS_PROFILE,
            new List<String>{}
        );

        System.runAs(testUserNoPermissions) {
            Test.startTest();
            try {
                AddIdentifierFormController.getIdentifierTypes();
                System.assert(false, 'Should have thrown AuraHandledException for insufficient permissions');
            } catch (AuraHandledException e) {
                System.assert(e.getMessage().contains('Insufficient permissions'), 
                    'Error message should mention insufficient permissions: ' + e.getMessage());
            }
            Test.stopTest();
        }
    }

    /**
     * @description Test successful Identifier creation with valid HPI-O parameters and HI Service verification
     */
    @IsTest
    static void testCreateIdentifierSuccess() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            // Get test data
            Account testAccount = [SELECT Id FROM Account WHERE Name = 'Test Organisation Account' LIMIT 1];
            
            // Setup mock HTTP response for successful HPIO validation
            createSuccessfulHPIOResponse(TEST_IDENTIFIER_VALUE, 'A');

            Test.startTest();
            AddIdentifierFormController.IdentifierResult result = AddIdentifierFormController.createIdentifier(
                testAccount.Id,
                AddIdentifierFormController.IDENTIFIER_TYPE_HPIO,
                TEST_IDENTIFIER_VALUE
            );
            Test.stopTest();

            // Verify results
            System.assertNotEquals(null, result, 'Result should not be null');
            System.assertNotEquals(null, result.recordId, 'Record ID should be populated');
            System.assertNotEquals(null, result.recordName, 'Record Name should be populated');

            // Verify created Identifier record
            Identifier createdIdentifier = [
                SELECT Id, Name, ParentRecordId, IdValue, IdTypeId, RecordTypeId, Type__c, Status__c
                FROM Identifier 
                WHERE Id = :result.recordId 
                LIMIT 1
            ];
            System.assertEquals(testAccount.Id, createdIdentifier.ParentRecordId, 'Parent Record ID should match');
            System.assertEquals(TEST_IDENTIFIER_VALUE, createdIdentifier.IdValue, 'Identifier value should match');
            System.assertEquals(AddIdentifierFormController.IDENTIFIER_TYPE_HPIO, createdIdentifier.Type__c, 'Type should be HPI-O');
            System.assertEquals(AddIdentifierFormController.IDENTIFIER_STATUS_ACTIVE, createdIdentifier.Status__c, 'Status should be Active');
            System.assertNotEquals(null, createdIdentifier.RecordTypeId, 'RecordTypeId should be set to General');
        }
    }

    /**
     * @description Test createIdentifier with null parentRecordId
     */
    @IsTest
    static void testCreateIdentifierNullParentRecordId() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            Test.startTest();
            try {
                AddIdentifierFormController.createIdentifier(null, AddIdentifierFormController.IDENTIFIER_TYPE_HPIO, TEST_IDENTIFIER_VALUE);
                System.assert(false, 'Should have thrown AuraHandledException for null parentRecordId');
            } catch (AuraHandledException e) {
                System.assert(e.getMessage().contains(System.Label.AddIdentifierCompleteField), 
                    'Error message should match AddIdentifierCompleteField label');
            }
            Test.stopTest();
        }
    }

    /**
     * @description Test createIdentifier with blank parentRecordId
     */
    @IsTest
    static void testCreateIdentifierBlankParentRecordId() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            Test.startTest();
            try {
                AddIdentifierFormController.createIdentifier('', AddIdentifierFormController.IDENTIFIER_TYPE_HPIO, TEST_IDENTIFIER_VALUE);
                System.assert(false, 'Should have thrown AuraHandledException for blank parentRecordId');
            } catch (AuraHandledException e) {
                System.assert(e.getMessage().contains(System.Label.AddIdentifierCompleteField), 
                    'Error message should match AddIdentifierCompleteField label');
            }
            Test.stopTest();
        }
    }

    /**
     * @description Test createIdentifier with blank identifierValue
     */
    @IsTest
    static void testCreateIdentifierBlankIdentifierValue() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            Account testAccount = [SELECT Id FROM Account WHERE Name = 'Test Organisation Account' LIMIT 1];

            Test.startTest();
            try {
                AddIdentifierFormController.createIdentifier(testAccount.Id, AddIdentifierFormController.IDENTIFIER_TYPE_HPIO, '');
                System.assert(false, 'Should have thrown AuraHandledException for blank identifierValue');
            } catch (AuraHandledException e) {
                System.assert(e.getMessage().contains(System.Label.AddIdentifierInvalidLength), 
                    'Error message should match AddIdentifierInvalidLength label');
            }
            Test.stopTest();
        }
    }        

    /**
     * @description Test createIdentifier with identifierValue having invalid length (too short)
     */
    @IsTest
    static void testCreateIdentifierInvalidLengthTooShort() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            Account testAccount = [SELECT Id FROM Account WHERE Name = 'Test Organisation Account' LIMIT 1];

            Test.startTest();
            try {
                AddIdentifierFormController.createIdentifier(testAccount.Id, AddIdentifierFormController.IDENTIFIER_TYPE_HPIO, '123456789'); // 9 digits
                System.assert(false, 'Should have thrown AuraHandledException for invalid length');
            } catch (AuraHandledException e) {
                System.assert(e.getMessage().contains(System.Label.AddIdentifierInvalidLength), 
                    'Error message should match AddIdentifierInvalidLength label');
            }
            Test.stopTest();
        }
    }

    /**
     * @description Test createIdentifier with identifierValue having invalid length (too long)
     */
    @IsTest
    static void testCreateIdentifierInvalidLengthTooLong() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            Account testAccount = [SELECT Id FROM Account WHERE Name = 'Test Organisation Account' LIMIT 1];

            Test.startTest();
            try {
                AddIdentifierFormController.createIdentifier(testAccount.Id, AddIdentifierFormController.IDENTIFIER_TYPE_HPIO, '12345678901234567'); // 17 digits
                System.assert(false, 'Should have thrown AuraHandledException for invalid length');
            } catch (AuraHandledException e) {
                System.assert(e.getMessage().contains(System.Label.AddIdentifierInvalidLength), 
                    'Error message should match AddIdentifierInvalidLength label');
            }
            Test.stopTest();
        }
    }

    /**
     * @description Test createIdentifier with non-numeric identifierValue
     */
    @IsTest
    static void testCreateIdentifierNonNumericValue() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            Account testAccount = [SELECT Id FROM Account WHERE Name = 'Test Organisation Account' LIMIT 1];

            Test.startTest();
            try {
                AddIdentifierFormController.createIdentifier(testAccount.Id, AddIdentifierFormController.IDENTIFIER_TYPE_HPIO, 'ABCD1234EFGH5678'); // Contains letters
                System.assert(false, 'Should have thrown AuraHandledException for non-numeric value');
            } catch (AuraHandledException e) {
                System.assert(e.getMessage().contains(System.Label.AddIdentifierInvalidLength), 
                    'Error message should match AddIdentifierInvalidLength label');
            }
            Test.stopTest();
        }
    }

    /**
     * @description Test createIdentifier with invalid HPI-O prefix (not starting with 800362)
     */
    @IsTest
    static void testCreateIdentifierInvalidPrefix() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            Account testAccount = [SELECT Id FROM Account WHERE Name = 'Test Organisation Account' LIMIT 1];

            Test.startTest();
            try {
                // Valid format (16 digits) but invalid prefix
                AddIdentifierFormController.createIdentifier(testAccount.Id, AddIdentifierFormController.IDENTIFIER_TYPE_HPIO, '1234567890123456');
                System.assert(false, 'Should have thrown AuraHandledException for invalid HPI-O prefix');
            } catch (AuraHandledException e) {
                System.assert(e.getMessage().contains(System.Label.AddIdentifierInvalidLength), 
                    'Error message should match AddIdentifierInvalidLength label');
            }
            Test.stopTest();
        }
    }

    /**
     * @description Test createIdentifier with invalid Luhn check digit (checksum)
     */
    @IsTest
    static void testCreateIdentifierInvalidChecksum() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            Account testAccount = [SELECT Id FROM Account WHERE Name = 'Test Organisation Account' LIMIT 1];

            Test.startTest();
            try {
                // Valid format (16 digits) and valid prefix (800362) but invalid check digit
                AddIdentifierFormController.createIdentifier(testAccount.Id, AddIdentifierFormController.IDENTIFIER_TYPE_HPIO, '8003628233288785');
                System.assert(false, 'Should have thrown AuraHandledException for invalid checksum');
            } catch (AuraHandledException e) {
                System.assert(e.getMessage().contains(System.Label.AddIdentifierInvalidChecksum), 
                    'Error message should match AddIdentifierInvalidChecksum label: ' + e.getMessage());
            }
            Test.stopTest();
        }
    }

    /**
     * @description Test createIdentifier with duplicate HPI-O identifier
     */
    @IsTest
    static void testCreateIdentifierDuplicateIdentifier() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            Account testAccount = [SELECT Id FROM Account WHERE Name = 'Test Organisation Account' LIMIT 1];
            IdentifierConfiguration__c config = [SELECT Id, IdTypeCode__c FROM IdentifierConfiguration__c WHERE Name = 'HPI-O' LIMIT 1];
            Tenant__c tenant = [SELECT Id FROM Tenant__c WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];

            // First, create an Identifier with the same details
            Id generalRecordTypeId = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName().get(GENERAL_RECORD_TYPE).getRecordTypeId();
            
            Identifier existingIdentifier = new Identifier(
                ParentRecordId = testAccount.Id,
                IdTypeId = config.IdTypeCode__c,
                IdValue = TEST_IDENTIFIER_VALUE,
                RecordTypeId = generalRecordTypeId,
                Type__c = AddIdentifierFormController.IDENTIFIER_TYPE_HPIO,
                Status__c = 'Active',
                TenantID__c = tenant.Id
            );
            insert as system existingIdentifier;

            Test.startTest();
            try {
                // Try to create duplicate Identifier
                AddIdentifierFormController.createIdentifier(testAccount.Id, AddIdentifierFormController.IDENTIFIER_TYPE_HPIO, TEST_IDENTIFIER_VALUE);
                System.assert(false, 'Should have thrown AuraHandledException for duplicate Identifier');
            } catch (AuraHandledException e) {
                System.assert(e.getMessage().contains(System.Label.AddIdentifierDuplicateIdentifier), 
                    'Error message should match AddIdentifierDuplicateIdentifier label: ' + e.getMessage());
            }
            Test.stopTest();
        }
    }

    /**
     * @description Test createIdentifier with insufficient object-level permissions
     */
    @IsTest
    static void testCreateIdentifierInsufficientObjectPermissions() {
        User testUser = getTestUser();
        
        // Query test data BEFORE removing permissions (in test context with admin access)
        Account testAccount = [SELECT Id FROM Account WHERE Name = 'Test Organisation Account' LIMIT 1];
        
        // Remove HealthCloudFoundation permission set which grants Identifier object create access
        PermissionSetAssignment psa = [
            SELECT Id 
            FROM PermissionSetAssignment 
            WHERE PermissionSet.Name = 'HealthCloudFoundation' 
            AND AssigneeId = :testUser.Id 
            LIMIT 1
        ];
        delete psa;

        System.runAs(testUser) {
            Test.startTest();
            try {
                AddIdentifierFormController.createIdentifier(testAccount.Id, AddIdentifierFormController.IDENTIFIER_TYPE_HPIO, TEST_IDENTIFIER_VALUE);
                System.assert(false, 'Should have thrown AuraHandledException for insufficient object permissions');
            } catch (AuraHandledException e) {
                // Verify error message contains the IdentifierPermissionException message wrapped by generic catch block
                System.assert(e.getMessage().contains(System.Label.AddIdentifierCreateFailed) || 
                    e.getMessage().contains('Insufficient permissions to create Identifier records'), 
                    'Error message should mention insufficient permissions or create failed: ' + e.getMessage());
            }
            Test.stopTest();
        }
    }

    /**
     * @description Test createIdentifier with insufficient field-level permissions
     */
    @IsTest
    static void testCreateIdentifierInsufficientFieldPermissions() {
        User testUser = getTestUser();
        
        // Query test data BEFORE removing permissions (in test context with admin access)
        Account testAccount = [SELECT Id FROM Account WHERE Name = 'Test Organisation Account' LIMIT 1];
        
        // Remove only AdminConsoleOrganisationSetupAccessBase which grants Identifier field permissions
        // Keep HealthCloudFoundation which provides object-level CREATE on Identifier
        PermissionSetAssignment psa = [
            SELECT Id 
            FROM PermissionSetAssignment 
            WHERE PermissionSet.Name = 'AdminConsoleOrganisationSetupAccessBase'
            AND AssigneeId = :testUser.Id 
            LIMIT 1
        ];
        delete psa;

        System.runAs(testUser) {
            Test.startTest();
            try {
                AddIdentifierFormController.createIdentifier(testAccount.Id, AddIdentifierFormController.IDENTIFIER_TYPE_HPIO, TEST_IDENTIFIER_VALUE);
                System.assert(false, 'Should have thrown AuraHandledException for insufficient field permissions');
            } catch (AuraHandledException e) {
                // Verify error message contains the IdentifierPermissionException message wrapped by generic catch block
                System.assert(e.getMessage().contains(System.Label.AddIdentifierCreateFailed) || 
                    e.getMessage().contains('Insufficient permissions to access required Identifier fields'), 
                    'Error message should mention insufficient field permissions or create failed: ' + e.getMessage());
            }
            Test.stopTest();
        }
    }

    /**
     * @description Test createIdentifier generic exception handling using TstUtil.forceException
     * Expected: Generic exception should be caught, logged, and wrapped in AuraHandledException
     */
    @IsTest
    static void testCreateIdentifierGenericException() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            Account testAccount = [SELECT Id FROM Account WHERE Name = 'Test Organisation Account' LIMIT 1];

            Test.startTest();
            // Force a generic exception using TstUtil
            TstUtil.addForcedException('createIdentifierGenericException');
            
            try {
                AddIdentifierFormController.createIdentifier(testAccount.Id, AddIdentifierFormController.IDENTIFIER_TYPE_HPIO, TEST_IDENTIFIER_VALUE);
                System.assert(false, 'Should have thrown AuraHandledException wrapping generic exception');
            } catch (AuraHandledException e) {
                // Generic exception should be wrapped with create failed label
                System.assert(e.getMessage().contains(System.Label.AddIdentifierCreateFailed), 
                    'Error message should contain create failed label: ' + e.getMessage());
            }
            Test.stopTest();
        }
    }

    /**
     * @description Test getIdentifierTypes generic exception handling using TstUtil.forceException
     * Expected: Generic exception should be caught, logged, and wrapped in AuraHandledException
     */
    @IsTest
    static void testGetIdentifierTypesGenericException() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            Test.startTest();
            // Force a generic exception using TstUtil
            TstUtil.addForcedException('getIdentifierTypesGenericException');
            
            try {
                AddIdentifierFormController.getIdentifierTypes();
                System.assert(false, 'Should have thrown AuraHandledException wrapping generic exception');
            } catch (AuraHandledException e) {
                System.assert(e.getMessage().contains('An unexpected error occurred while fetching identifier types'), 
                    'Error message should indicate unexpected error: ' + e.getMessage());
                System.assert(e.getMessage().contains('contact your administrator'), 
                    'Error message should advise to contact administrator: ' + e.getMessage());
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test createIdentifier with HPIO verification returning Retired status
     */
    @IsTest
    static void testCreateIdentifierHPIOVerificationRetired() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            Account testAccount = [SELECT Id FROM Account WHERE Name = 'Test Organisation Account' LIMIT 1];
            
            // Setup mock HTTP response for retired HPIO
            createSuccessfulHPIOResponse(TEST_IDENTIFIER_VALUE, 'R');

            Test.startTest();
            try {
                AddIdentifierFormController.createIdentifier(testAccount.Id, AddIdentifierFormController.IDENTIFIER_TYPE_HPIO, TEST_IDENTIFIER_VALUE);
                System.assert(false, 'Should have thrown AuraHandledException for retired HPIO');
            } catch (AuraHandledException e) {
                System.assert(e.getMessage().contains(System.Label.AddIdentifierHPIORetired), 
                    'Error message should match AddIdentifierHPIORetired label: ' + e.getMessage());
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test createIdentifier with HPIO verification returning Deactivated status
     */
    @IsTest
    static void testCreateIdentifierHPIOVerificationDeactivated() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            Account testAccount = [SELECT Id FROM Account WHERE Name = 'Test Organisation Account' LIMIT 1];
            
            // Setup mock HTTP response for deactivated HPIO
            createSuccessfulHPIOResponse(TEST_IDENTIFIER_VALUE, 'D');

            Test.startTest();
            try {
                AddIdentifierFormController.createIdentifier(testAccount.Id, AddIdentifierFormController.IDENTIFIER_TYPE_HPIO, TEST_IDENTIFIER_VALUE);
                System.assert(false, 'Should have thrown AuraHandledException for deactivated HPIO');
            } catch (AuraHandledException e) {
                System.assert(e.getMessage().contains(System.Label.AddIdentifierHPIODeactivated), 
                    'Error message should match AddIdentifierHPIODeactivated label: ' + e.getMessage());
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test createIdentifier with HPIO verification API error
     */
    @IsTest
    static void testCreateIdentifierHPIOVerificationAPIError() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            Account testAccount = [SELECT Id FROM Account WHERE Name = 'Test Organisation Account' LIMIT 1];
            
            // Setup mock HTTP response for API error
            createFailedHPIOResponse(422, 'HPI-O Number not found', '01675');

            Test.startTest();
            try {
                AddIdentifierFormController.createIdentifier(testAccount.Id, AddIdentifierFormController.IDENTIFIER_TYPE_HPIO, TEST_IDENTIFIER_VALUE);
                System.assert(false, 'Should have thrown AuraHandledException for API error');
            } catch (AuraHandledException e) {
                System.assert(e.getMessage().contains('HPIO_VERIFICATION_API_ERROR'), 
                    'Error message should indicate API error: ' + e.getMessage());
                System.assert(e.getMessage().contains('HPI-O Number not found'), 
                    'Error message should contain the API error reason: ' + e.getMessage());
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test createIdentifier with HPIO verification returning invalid status (not A, R, or D)
     */
    @IsTest
    static void testCreateIdentifierHPIOVerificationInvalidStatus() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            Account testAccount = [SELECT Id FROM Account WHERE Name = 'Test Organisation Account' LIMIT 1];
            
            // Setup mock HTTP response with invalid status
            createSuccessfulHPIOResponse(TEST_IDENTIFIER_VALUE, 'X');

            Test.startTest();
            try {
                AddIdentifierFormController.createIdentifier(testAccount.Id, AddIdentifierFormController.IDENTIFIER_TYPE_HPIO, TEST_IDENTIFIER_VALUE);
                System.assert(false, 'Should have thrown AuraHandledException for invalid status');
            } catch (AuraHandledException e) {
                System.assert(e.getMessage().contains(System.Label.AddIdentifierHPIOInvalidStatus), 
                    'Error message should match AddIdentifierHPIOInvalidStatus label: ' + e.getMessage());
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test createIdentifier with HPIO verification returning null response
     */
    @IsTest
    static void testCreateIdentifierHPIOVerificationNullResponse() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            Account testAccount = [SELECT Id FROM Account WHERE Name = 'Test Organisation Account' LIMIT 1];
            
            // Setup mock HTTP response that returns success but null hiSuccessResponse
            Map<String, String> headers = new Map<String, String> {
                'Content-Type' => 'application/json',
                'httpstatus' => '200',
                'x-correlation-id' => 'test-correlation-null'
            };
            
            // Empty response body will cause null hpioResponse
            String responseBody = null;
            HttpMock.setResponse(200, responseBody, headers);
            Test.setMock(HttpCalloutMock.class, HttpMock.getInstance());

            Test.startTest();
            try {
                AddIdentifierFormController.createIdentifier(testAccount.Id, AddIdentifierFormController.IDENTIFIER_TYPE_HPIO, TEST_IDENTIFIER_VALUE);
                System.assert(false, 'Should have thrown AuraHandledException for null response');
            } catch (AuraHandledException e) {
                System.assert(e.getMessage().contains('Invalid response from HI Service.'), 
                    'Error message should match: ' + e.getMessage());
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test createIdentifier with tenant cache retrieval error
     */
    @IsTest
    static void testCreateIdentifierTenantCacheError() {
        Account testAccount = [SELECT Id FROM Account WHERE Name = 'Test Organisation Account' LIMIT 1];

        Test.startTest();
        try {
            // Run as admin - tenant cache error will occur if TenantID is not set on current user
            AddIdentifierFormController.createIdentifier(testAccount.Id, AddIdentifierFormController.IDENTIFIER_TYPE_HPIO, TEST_IDENTIFIER_VALUE);
            System.assert(false, 'Should have thrown AuraHandledException for tenant cache error');
        } catch (AuraHandledException e) {
            System.assert(e.getMessage().contains('Context user does not have Tenant Id set'), 
                'Error message should match what is coming from the RecordSharingUtility.getCurrentUserSessionCache method: ' + e.getMessage());
        }
        Test.stopTest();
    }
    
    /**
     * @description Helper method to create successful HPIO HTTP response mock
     * @param hpioNumber The HPIO number to return in response
     * @param status The status to return (A, R, D, etc.)
     */
    private static void createSuccessfulHPIOResponse(String hpioNumber, String status) {
        Map<String, String> headers = new Map<String, String> {
            'Content-Type' => 'application/json',
            'httpstatus' => '200',
            'x-correlation-id' => 'test-correlation-' + status
        };
        
        String responseBody = JSON.serialize(new Map<String, Object>{
            'hpioNumber' => hpioNumber,
            'status' => status
        });
        
        HttpMock.setResponse(200, responseBody, headers);
        Test.setMock(HttpCalloutMock.class, HttpMock.getInstance());
    }
    
    /**
     * @description Helper method to create failed HPIO HTTP response mock
     * @param statusCode The HTTP status code
     * @param errorReason The error reason message
     * @param errorCode The error code
     */
    private static void createFailedHPIOResponse(Integer statusCode, String errorReason, String errorCode) {
        Map<String, String> headers = new Map<String, String> {
            'Content-Type' => 'application/json',
            'httpstatus' => String.valueOf(statusCode),
            'x-correlation-id' => 'test-correlation-error'
        };
        
        String responseBody = JSON.serialize(new Map<String, Object>{
            'timestamp' => '2025-12-02T10:00:00Z',
            'statusCode' => statusCode,
            'errorReason' => errorReason,
            'details' => new List<Map<String, Object>>{
                new Map<String, Object>{
                    'code' => errorCode,
                    'message' => errorReason
                }
            }
        });
        
        HttpMock.setResponse(statusCode, responseBody, headers);
        Test.setMock(HttpCalloutMock.class, HttpMock.getInstance());
    }
}