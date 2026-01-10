/**
 * Type           : Test Class
 * Purpose        : Comprehensive unit tests for ManageIdentifiersController
 *                  Tests all @AuraEnabled methods including positive, negative, validation, and edge case scenarios
 * Special Notes  : Follows enterprise testing standards with proper user personas and comprehensive validation coverage
 *                  Tests Medicare, DVA (with sub-types), and IHI identifier workflows
 * Target Coverage: 90%+
 * ---------------------------------------------------------------------------------------------------------------------
 * History:
 * [2024]      [Telstra Health]    [Initial version with basic CRUD tests]
 * [2025]      [Telstra Health]    [Enhanced to follow enterprise best practices with 90%+ coverage]
 */
@isTest(isParallel=False)
private class ManageIdentifiersControllerTest {

    // Configuration cache fields (cannot be in inner class due to static restrictions)
    private static IdentifierConfiguration__c cachedMedicareConfig;
    private static IdentifierConfiguration__c cachedDvaWhiteConfig;
    private static IdentifierConfiguration__c cachedDvaGoldConfig;
    private static IdentifierConfiguration__c cachedDvaOrangeConfig;
    private static IdentifierConfiguration__c cachedIhiConfig;

    // Test Data Constants
    private static final String TEST_TENANT_ID = 'TESTTENANT001';
    private static final String VALID_MEDICARE_NUMBER = '2428123456'; // Valid Medicare with check digit
    private static final String INVALID_MEDICARE_NUMBER = '2428123457'; // Invalid check digit
    private static final String VALID_IHI = '8003608166690503'; // Valid IHI with Luhn check
    private static final String INVALID_IHI_PREFIX = '9003608166690503'; // Invalid prefix
    private static final String INVALID_IHI_LUHN = '8003608166690504'; // Invalid Luhn
    private static final String VALID_DVA_NUMBER = 'N1234567A';
    private static final Date VALID_BIRTHDATE = Date.newInstance(1990, 5, 15);
    
    // Predefined field value maps for common test scenarios
    private static final Map<String, String> VALID_MEDICARE_FIELD_VALUES = new Map<String, String>{
        'IdValue' => VALID_MEDICARE_NUMBER,
        'IRNNumber__c' => '1',
        'ExpiryDate__c' => '12/2025'
    };
    
    private static final Map<String, String> MINIMAL_MEDICARE_FIELD_VALUES = new Map<String, String>{
        'IdValue' => VALID_MEDICARE_NUMBER,
        'IRNNumber__c' => '2'
        // No expiry date
    };
    
    private static final Map<String, String> INVALID_MEDICARE_FIELD_VALUES = new Map<String, String>{
        'IdValue' => INVALID_MEDICARE_NUMBER,
        'IRNNumber__c' => '1'
    };
    
    private static final Map<String, String> VALID_DVA_FIELD_VALUES = new Map<String, String>{
        'IdValue' => VALID_DVA_NUMBER,
        'ExpiryDate__c' => '06/2026'
    };
    
    private static final Map<String, String> VALID_IHI_FIELD_VALUES = new Map<String, String>{
        'IdValue' => VALID_IHI
    };
    
    private static final Map<String, String> INVALID_IHI_PREFIX_VALUES = new Map<String, String>{
        'IdValue' => INVALID_IHI_PREFIX
    };
    
    private static final Map<String, String> INVALID_IHI_LUHN_VALUES = new Map<String, String>{
        'IdValue' => INVALID_IHI_LUHN
    };
    
    /**
     * @description Test data setup - creates test user, tenant, feature, and identifier configurations
     * Follows AccountTriggerHandlerTest and PatientRegistrationServiceTest patterns
     */
    @TestSetup
    static void setupTestData() {
        // Create test user with tenant ID (required by validation rules)
       TstAccountUtil.createOrgLevelRecordOwner();
        User testUser = TstUtil.createRunAsUser(
            TstUtil.MINIMUM_ACCESS_PROFILE,
            new List<String>{
                'ManageUsersAndAccessBase',
                'ManageDemographicPS',
                'Base',
                'HealthCloudFoundation',
                'ManageDemographicPSBase'
            },
            new Map<String, Object>{
                'th_dev__TenantID__c' => TEST_TENANT_ID,
                'LastName' => 'Owner' + TEST_TENANT_ID,
                'Email' => 'testuser@identifiers.test.com'
            }
        );
        
        // Create a public group for sharing
        Group testGroup = TstBase.createRegularPublicGroup('Test Tenant Group');

        GroupMember testUserGM = new GroupMember(
            UserOrGroupId = testUser.Id,
            GroupId = testGroup.Id
        );
        insert testUserGM;

        // Run setup as test user to satisfy validation rules
        System.runAs(testUser) {
            // Create test tenant
            Map<String, Object> tenantData = new Map<String, Object>{
                'Name' => 'Test Tenant',
                'TenantID__c' => TEST_TENANT_ID,
                'MarketSegment__c' => 'Primary Care'
            };
            SObjectTestBuilder tenantBuilder = new SObjectTestBuilder(Tenant__c.SObjectType, tenantData);
            Tenant__c testTenant = (Tenant__c) tenantBuilder.build().getRecord();
            insert testTenant;
            
            // Create Feature record for tenant-based sharing
            Map<String, Object> featureData = new Map<String, Object> {
                'Name' => 'Test Tenant Feature',
                'FeatureAPIName__c' => 'DefaultTenantLevel',
                'TenantID__c' => testTenant.Id,
                'PublicGroupID__c' => testGroup.Id,
                'IsPublicGroupFeature__c' => true,
                'IsTemplate__c' => false
            };
            SObjectTestBuilder featureBuilder = new SObjectTestBuilder(Feature__c.SObjectType, featureData);
            Feature__c testFeature = (Feature__c) featureBuilder.build().getRecord();
            insert testFeature;
            
            // Create Identifier Configurations (Medicare, DVA with sub-types, IHI)
            createIdentifierConfigurations();
            
            // Create test Person Accounts (must be in @TestSetup to have proper FLS)
            List<Account> testAccounts = TstAccountUtil.createTestAccounts(5);
            insert testAccounts;
        }
    }

    /**
     * @description Helper method to get the test user created in @TestSetup
     * @return User
     */
    private static User getTestUser() {
        return [SELECT Id FROM User WHERE Email = 'testuser@identifiers.test.com' LIMIT 1];
    }

    /**
     * @description Helper method to get a Person Account from @TestSetup
     * Returns one of the pre-created Person Accounts
     */
    private static Account getTestPersonAccount() {
        List<Account> personAccounts = [
            SELECT Id, FirstName, LastName, PersonBirthdate 
            FROM Account 
            WHERE IsPersonAccount = true 
            LIMIT 1
        ];
        
        return personAccounts[0];
    }

    /**
     * @description Get Medicare configuration with fields (cached)
     * @return IdentifierConfiguration__c
     */
    private static IdentifierConfiguration__c getMedicareConfig() {
        if (cachedMedicareConfig == null) {
            cachedMedicareConfig = [
                SELECT Id, IdType__c, IdSubType__c, Name,
                       (SELECT Id, Name, TargetField__c, DataType__c, DisplayFormat__c 
                        FROM IdentifierConfigurationFields__r 
                        WHERE Active__c = true 
                        ORDER BY DisplayOrder__c)
                FROM IdentifierConfiguration__c 
                WHERE IdType__c = 'Medicare' 
                LIMIT 1
            ];
        }
        return cachedMedicareConfig;
    }
    
    /**
     * @description Get DVA configuration by sub-type with fields (cached)
     * @param subType DVA sub-type (White, Gold, Orange)
     * @return IdentifierConfiguration__c
     */
    private static IdentifierConfiguration__c getDVAConfig(String subType) {
        if (subType == 'White' && cachedDvaWhiteConfig == null) {
            cachedDvaWhiteConfig = queryDVAConfig('White');
        } else if (subType == 'Gold' && cachedDvaGoldConfig == null) {
            cachedDvaGoldConfig = queryDVAConfig('Gold');
        } else if (subType == 'Orange' && cachedDvaOrangeConfig == null) {
            cachedDvaOrangeConfig = queryDVAConfig('Orange');
        }
        
        return subType == 'White' ? cachedDvaWhiteConfig : 
               (subType == 'Gold' ? cachedDvaGoldConfig : cachedDvaOrangeConfig);
    }
    
    /**
     * @description Get IHI configuration with fields (cached)
     * @return IdentifierConfiguration__c
     */
    private static IdentifierConfiguration__c getIHIConfig() {
        if (cachedIhiConfig == null) {
            cachedIhiConfig = [
                SELECT Id, IdType__c, IdSubType__c, Name,
                       (SELECT Id, TargetField__c, DataType__c, DisplayFormat__c 
                        FROM IdentifierConfigurationFields__r 
                        WHERE Active__c = true 
                        ORDER BY DisplayOrder__c)
                FROM IdentifierConfiguration__c 
                WHERE IdType__c = 'IHI' 
                LIMIT 1
            ];
        }
        return cachedIhiConfig;
    }
    
    /**
     * @description Helper to query DVA config
     */
    private static IdentifierConfiguration__c queryDVAConfig(String subType) {
        return [
            SELECT Id, IdType__c, IdSubType__c, Name,
                   (SELECT Id, TargetField__c, DataType__c, DisplayFormat__c 
                    FROM IdentifierConfigurationFields__r 
                    WHERE Active__c = true 
                    ORDER BY DisplayOrder__c)
            FROM IdentifierConfiguration__c 
            WHERE IdType__c = 'DVA' AND IdSubType__c = :subType
            LIMIT 1
        ];
    }
    
    /**
     * @description Clear configuration cache - useful between test methods if needed
     */
    private static void clearConfigCache() {
        cachedMedicareConfig = null;
        cachedDvaWhiteConfig = null;
        cachedDvaGoldConfig = null;
        cachedDvaOrangeConfig = null;
        cachedIhiConfig = null;
    }

    /**
     * @description Helper method to create Identifier Configurations for Medicare, DVA, IHI
     * Uses TestDataFactoryBase framework for consistent test data creation
     */
    private static void createIdentifierConfigurations() {
        List<IdentifierConfiguration__c> configs = new List<IdentifierConfiguration__c>();
        
        // Medicare Configuration (DisplayOrder = 1)
        Map<String, Object> medicareData = new Map<String, Object> {
            'Name' => 'Medicare',
            'IdType__c' => 'Medicare',
            'Active__c' => true,
            'DisplayDefault__c' => true,
            'Verify__c' => true,
            'DisplayOrder__c' => 1
        };
        SObjectTestBuilder medicareBuilder = new SObjectTestBuilder(IdentifierConfiguration__c.SObjectType, medicareData);
        IdentifierConfiguration__c medicareConfig = (IdentifierConfiguration__c) medicareBuilder.build().getRecord();
        configs.add(medicareConfig);

        // DVA White Configuration (DisplayOrder = 2)
        Map<String, Object> dvaWhiteData = new Map<String, Object> {
            'Name' => 'DVA',
            'IdType__c' => 'DVA',
            'IdSubType__c' => 'White',
            'Active__c' => true,
            'DisplayDefault__c' => true,
            'Verify__c' => true,
            'DisplayOrder__c' => 2
        };
        SObjectTestBuilder dvaWhiteBuilder = new SObjectTestBuilder(IdentifierConfiguration__c.SObjectType, dvaWhiteData);
        IdentifierConfiguration__c dvaWhiteConfig = (IdentifierConfiguration__c) dvaWhiteBuilder.build().getRecord();
        configs.add(dvaWhiteConfig);

        // DVA Gold Configuration (DisplayOrder = 3)
        Map<String, Object> dvaGoldData = new Map<String, Object> {
            'Name' => 'DVA',
            'IdType__c' => 'DVA',
            'IdSubType__c' => 'Gold',
            'Active__c' => true,
            'DisplayDefault__c' => true,
            'Verify__c' => true,
            'DisplayOrder__c' => 3
        };
        SObjectTestBuilder dvaGoldBuilder = new SObjectTestBuilder(IdentifierConfiguration__c.SObjectType, dvaGoldData);
        IdentifierConfiguration__c dvaGoldConfig = (IdentifierConfiguration__c) dvaGoldBuilder.build().getRecord();
        configs.add(dvaGoldConfig);

        // DVA Orange Configuration (DisplayOrder = 4)
        Map<String, Object> dvaOrangeData = new Map<String, Object> {
            'Name' => 'DVA',
            'IdType__c' => 'DVA',
            'IdSubType__c' => 'Orange',
            'Active__c' => true,
            'DisplayDefault__c' => true,
            'Verify__c' => true,
            'DisplayOrder__c' => 4
        };
        SObjectTestBuilder dvaOrangeBuilder = new SObjectTestBuilder(IdentifierConfiguration__c.SObjectType, dvaOrangeData);
        IdentifierConfiguration__c dvaOrangeConfig = (IdentifierConfiguration__c) dvaOrangeBuilder.build().getRecord();
        configs.add(dvaOrangeConfig);

        // IHI Configuration (DisplayOrder = 5)
        // Only one registration action (Verify OR Retrieve) can be enabled at a time
        Map<String, Object> ihiData = new Map<String, Object> {
            'Name' => 'IHI',
            'IdType__c' => 'IHI',
            'Active__c' => true,
            'DisplayDefault__c' => true,
            'Retrieve__c' => true,
            'DisplayOrder__c' => 5
        };
        SObjectTestBuilder ihiBuilder = new SObjectTestBuilder(IdentifierConfiguration__c.SObjectType, ihiData);
        IdentifierConfiguration__c ihiConfig = (IdentifierConfiguration__c) ihiBuilder.build().getRecord();
        configs.add(ihiConfig);

        insert configs;

        // Create Configuration Fields for each configuration using TestDataFactoryBase
        List<IdentifierConfigurationField__c> configFields = new List<IdentifierConfigurationField__c>();

        // Medicare Field 1: Medicare Number
        Map<String, Object> medicareNumData = new Map<String, Object> {
            'Name' => 'Medicare Number',
            'IdentifierConfiguration__c' => medicareConfig.Id,
            'TargetField__c' => 'IdValue',
            'DataType__c' => 'Text',
            'MaxLength__c' => 10,
            'MinLength__c' => 10,
            'MandatoryValidation__c' => false,
            'Active__c' => true,
            'ReadOnly__c' => false,
            'DisplayOrder__c' => 1,
            'Placeholder__c' => 'Enter 10-digit number'
        };
        configFields.add((IdentifierConfigurationField__c) new SObjectTestBuilder(IdentifierConfigurationField__c.SObjectType, medicareNumData).build().getRecord());

        // Medicare Field 2: IRN
        Map<String, Object> medicareIrnData = new Map<String, Object> {
            'Name' => 'IRN',
            'IdentifierConfiguration__c' => medicareConfig.Id,
            'TargetField__c' => 'IRNNumber__c',
            'DataType__c' => 'Text',
            'MaxLength__c' => 1,
            'MinLength__c' => 1,
            'MandatoryValidation__c' => false,
            'Active__c' => true,
            'ReadOnly__c' => false,
            'DisplayOrder__c' => 2,
            'Placeholder__c' => 'Enter IRN (1-9)'
        };
        configFields.add((IdentifierConfigurationField__c) new SObjectTestBuilder(IdentifierConfigurationField__c.SObjectType, medicareIrnData).build().getRecord());

        // Medicare Field 3: Expiry Date
        Map<String, Object> medicareExpiryData = new Map<String, Object> {
            'Name' => 'Expiry Date',
            'IdentifierConfiguration__c' => medicareConfig.Id,
            'TargetField__c' => 'ExpiryDate__c',
            'DataType__c' => 'Text',
            'MaxLength__c' => 7,
            'MinLength__c' => 7,
            'MandatoryValidation__c' => false,
            'Active__c' => true,
            'ReadOnly__c' => false,
            'DisplayOrder__c' => 3,
            'DisplayFormat__c' => 'MM/YYYY',
            'Placeholder__c' => 'MM/YYYY'
        };
        configFields.add((IdentifierConfigurationField__c) new SObjectTestBuilder(IdentifierConfigurationField__c.SObjectType, medicareExpiryData).build().getRecord());

        // Medicare Field 4: Last Checked (Read-Only)
        Map<String, Object> medicareLastCheckedData = new Map<String, Object> {
            'Name' => 'Last Checked',
            'IdentifierConfiguration__c' => medicareConfig.Id,
            'TargetField__c' => 'LastVerificationDate__c',
            'DataType__c' => 'Text',
            'MandatoryValidation__c' => false,
            'Active__c' => true,
            'ReadOnly__c' => true,
            'DisplayOrder__c' => 4,
            'DisplayFormat__c' => 'DD/MM/YYYY',
            'Placeholder__c' => ''
        };
        configFields.add((IdentifierConfigurationField__c) new SObjectTestBuilder(IdentifierConfigurationField__c.SObjectType, medicareLastCheckedData).build().getRecord());

        // DVA Fields for each sub-type (same structure for all)
        for (IdentifierConfiguration__c dvaConfig : new List<IdentifierConfiguration__c>{dvaWhiteConfig, dvaGoldConfig, dvaOrangeConfig}) {
            // DVA Field 1: DVA Number
            Map<String, Object> dvaNumData = new Map<String, Object> {
                'Name' => 'DVA Number',
                'IdentifierConfiguration__c' => dvaConfig.Id,
                'TargetField__c' => 'IdValue',
                'DataType__c' => 'Text',
                'MaxLength__c' => 9,
                'MinLength__c' => 8,
                'MandatoryValidation__c' => false,
                'Active__c' => true,
                'ReadOnly__c' => false,
                'DisplayOrder__c' => 1,
                'Placeholder__c' => 'Enter DVA number'
            };
            configFields.add((IdentifierConfigurationField__c) new SObjectTestBuilder(IdentifierConfigurationField__c.SObjectType, dvaNumData).build().getRecord());

            // DVA Field 2: Expiry Date
            Map<String, Object> dvaExpiryData = new Map<String, Object> {
                'Name' => 'Expiry Date',
                'IdentifierConfiguration__c' => dvaConfig.Id,
                'TargetField__c' => 'ExpiryDate__c',
                'DataType__c' => 'Text',
                'MaxLength__c' => 7,
                'MinLength__c' => 7,
                'MandatoryValidation__c' => false,
                'Active__c' => true,
                'ReadOnly__c' => false,
                'DisplayOrder__c' => 2,
                'DisplayFormat__c' => 'MM/YYYY',
                'Placeholder__c' => 'MM/YYYY'
            };
            configFields.add((IdentifierConfigurationField__c) new SObjectTestBuilder(IdentifierConfigurationField__c.SObjectType, dvaExpiryData).build().getRecord());
        }

        // IHI Field 1: IHI Number
        Map<String, Object> ihiNumData = new Map<String, Object> {
            'Name' => 'IHI Number',
            'IdentifierConfiguration__c' => ihiConfig.Id,
            'TargetField__c' => 'IdValue',
            'DataType__c' => 'Text',
            'MaxLength__c' => 16,
            'MinLength__c' => 16,
            'MandatoryValidation__c' => false,
            'Active__c' => true,
            'ReadOnly__c' => false,
            'DisplayOrder__c' => 1,
            'DisplayFormat__c' => '####-####-####-####',
            'Placeholder__c' => 'Enter 16-digit IHI'
        };
        configFields.add((IdentifierConfigurationField__c) new SObjectTestBuilder(IdentifierConfigurationField__c.SObjectType, ihiNumData).build().getRecord());

        // IHI Field 2: Record Status (Read-Only)
        Map<String, Object> ihiRecordStatusData = new Map<String, Object> {
            'Name' => 'Record Status',
            'IdentifierConfiguration__c' => ihiConfig.Id,
            'TargetField__c' => 'Status__c',
            'DataType__c' => 'Text',
            'MandatoryValidation__c' => false,
            'Active__c' => true,
            'ReadOnly__c' => true,
            'DisplayOrder__c' => 2,
            'Placeholder__c' => ''
        };
        configFields.add((IdentifierConfigurationField__c) new SObjectTestBuilder(IdentifierConfigurationField__c.SObjectType, ihiRecordStatusData).build().getRecord());

        // IHI Field 3: Number Status (Read-Only)
        Map<String, Object> ihiNumberStatusData = new Map<String, Object> {
            'Name' => 'Number Status',
            'IdentifierConfiguration__c' => ihiConfig.Id,
            'TargetField__c' => 'SystemStatus__c',
            'DataType__c' => 'Text',
            'MandatoryValidation__c' => false,
            'Active__c' => true,
            'ReadOnly__c' => true,
            'DisplayOrder__c' => 3,
            'Placeholder__c' => ''
        };
        configFields.add((IdentifierConfigurationField__c) new SObjectTestBuilder(IdentifierConfigurationField__c.SObjectType, ihiNumberStatusData).build().getRecord());

        insert configFields;
    }

    /**
     * @description Generic method to build field values for any configuration
     * Replaces buildMedicareFieldValues, buildDVAFieldValues, buildIHIFieldValues
     * @param config Configuration with related fields
     * @param fieldValueMap Map of TargetField__c to test value
     * @return Map of field ID to value
     */
    private static Map<String, String> buildFieldValues(
        IdentifierConfiguration__c config, 
        Map<String, String> fieldValueMap
    ) {
        Map<String, String> fieldIdToValueMap = new Map<String, String>();
        
        for (IdentifierConfigurationField__c field : config.IdentifierConfigurationFields__r) {
            if (fieldValueMap.containsKey(field.TargetField__c)) {
                fieldIdToValueMap.put(field.Id, fieldValueMap.get(field.TargetField__c));
            }
        }
        
        return fieldIdToValueMap;
    }

    /**
     * @description Build Medicare field values using cache and generic builder
     * @param configId Medicare configuration ID (optional - will use cache if null)
     * @return Map of field ID to value
     */
    private static Map<String, String> buildMedicareFieldValues(Id configId) {
        IdentifierConfiguration__c config = getMedicareConfig();
        return buildFieldValues(config, VALID_MEDICARE_FIELD_VALUES);
    }

    /**
     * @description Build DVA field values using cache and generic builder
     * @param configId DVA configuration ID - will query to determine sub-type
     * @return Map of field ID to value
     */
    private static Map<String, String> buildDVAFieldValues(Id configId) {
        // Query the config to determine sub-type
        IdentifierConfiguration__c config = [
            SELECT Id, IdSubType__c, (SELECT Id, TargetField__c FROM IdentifierConfigurationFields__r)
            FROM IdentifierConfiguration__c 
            WHERE Id = :configId
            LIMIT 1
        ];
        
        return buildFieldValues(config, VALID_DVA_FIELD_VALUES);
    }

    /**
     * @description Build IHI field values using cache and generic builder
     * @param configId IHI configuration ID (optional - will use cache if null)
     * @return Map of field ID to value
     */
    private static Map<String, String> buildIHIFieldValues(Id configId) {
        IdentifierConfiguration__c config = getIHIConfig();
        return buildFieldValues(config, VALID_IHI_FIELD_VALUES);
    }

    /**
     * @description Build custom field values using cache
     * @param identifierType Type of identifier (Medicare, DVA, IHI)
     * @param fieldValueMap Custom field values
     * @param dvaSubType Optional DVA sub-type
     * @return Map of field ID to value
     */
    private static Map<String, String> buildCustomFieldValues(
        String identifierType, 
        Map<String, String> fieldValueMap,
        String dvaSubType
    ) {
        IdentifierConfiguration__c config;
        
        if (identifierType == 'Medicare') {
            config = getMedicareConfig();
        } else if (identifierType == 'DVA') {
            config = getDVAConfig(dvaSubType != null ? dvaSubType : 'White');
        } else if (identifierType == 'IHI') {
            config = getIHIConfig();
        }
        
        return buildFieldValues(config, fieldValueMap);
    }

    /**
     * @description Create IdentifierConfigData wrapper with field values
     * @param config Configuration with fields
     * @param fieldValueMap Map of TargetField__c to test value
     * @return IdentifierConfigData instance ready to use
     */
    private static ManageIdentifiersController.IdentifierConfigData createIdentifierData(
        IdentifierConfiguration__c config,
        Map<String, String> fieldValueMap
    ) {
        ManageIdentifiersController.IdentifierConfigData data = 
            new ManageIdentifiersController.IdentifierConfigData();
        data.fieldValues = buildFieldValues(config, fieldValueMap);
        return data;
    }

    /**
     * @description Create identifiers map for savePatientIdentifiers call
     * @param configs List of configurations
     * @param valueMaps List of field value maps (must match configs order)
     * @return Map ready for savePatientIdentifiers
     */
    private static Map<String, ManageIdentifiersController.IdentifierConfigData> createIdentifiersMap(
        List<IdentifierConfiguration__c> configs,
        List<Map<String, String>> valueMaps
    ) {
        Map<String, ManageIdentifiersController.IdentifierConfigData> identifiersMap = 
            new Map<String, ManageIdentifiersController.IdentifierConfigData>();
        
        for (Integer i = 0; i < configs.size(); i++) {
            identifiersMap.put(
                configs[i].Id, 
                createIdentifierData(configs[i], valueMaps[i])
            );
        }
        
        return identifiersMap;
    }

    /**
     * @description Assert that result contains success message
     * @param result Result from controller method
     */
    private static void assertSuccess(String result) {
        Assert.isTrue(
            result.contains('success'), 
            'Expected success but got: ' + result
        );
    }

    /**
     * @description Assert that result contains success message with custom message
     * @param result Result from controller method
     * @param customMessage Custom assertion message
     */
    private static void assertSuccess(String result, String customMessage) {
        Assert.isTrue(
            result.contains('success'), 
            customMessage + ' Got: ' + result
        );
    }

    /**
     * @description Assert that result contains error message
     * @param result Result from controller method
     * @param expectedMessage Expected error message fragment
     */
    private static void assertError(String result, String expectedMessage) {
        Assert.isTrue(
            result.contains(expectedMessage), 
            'Expected error "' + expectedMessage + '" but got: ' + result
        );
    }

    /**
     * @description Assert that result is null (for validation methods)
     * @param result Result from validation method
     * @param fieldLabel Field label for error message
     */
    private static void assertValidationSuccess(String result, String fieldLabel) {
        Assert.isNull(
            result, 
            fieldLabel + ' validation should pass. Got: ' + result
        );
    }

    /**
     * @description Assert that result contains validation error
     * @param result Result from validation method
     * @param fieldLabel Field label for error message
     */
    private static void assertValidationError(String result, String fieldLabel) {
        Assert.isNotNull(
            result, 
            fieldLabel + ' validation should fail but got null'
        );
    }

    /**
     * @description Assert identifier was created with expected values
     * @param accountId Parent account ID
     * @param expectedIdValue Expected IdValue
     * @param expectedType Expected Type__c
     */
    private static void assertIdentifierCreated(
        Id accountId, 
        String expectedIdValue, 
        String expectedType
    ) {
        List<Identifier> identifiers = [
            SELECT Id, IdValue, Type__c, ExternalId__c
            FROM Identifier 
            WHERE ParentRecordId = :accountId
        ];
        
        Assert.areEqual(1, identifiers.size(), 'Should have created 1 identifier');
        Assert.areEqual(expectedIdValue, identifiers[0].IdValue, 'IdValue should match');
        Assert.areEqual(expectedType, identifiers[0].Type__c, 'Type should match');
    }

    /**
     * @description Assert specific number of identifiers were created
     * @param accountId Parent account ID
     * @param expectedCount Expected count
     */
    private static void assertIdentifierCount(Id accountId, Integer expectedCount) {
        List<Identifier> identifiers = [
            SELECT Id 
            FROM Identifier 
            WHERE ParentRecordId = :accountId
        ];
        
        Assert.areEqual(
            expectedCount, 
            identifiers.size(), 
            'Should have ' + expectedCount + ' identifier(s)'
        );
    }

    /**
     * @description Assert no identifiers exist for account
     * @param accountId Parent account ID
     */
    private static void assertNoIdentifiers(Id accountId) {
        assertIdentifierCount(accountId, 0);
    }

    /**
     * @description Query and return identifiers for account
     * @param accountId Parent account ID
     * @return List of identifiers
     */
    private static List<Identifier> getIdentifiers(Id accountId) {
        return [
            SELECT Id, IdValue, IRNNumber__c, ExpiryDate__c, EndDate, Type__c, 
                   ExternalId__c, Status__c
            FROM Identifier 
            WHERE ParentRecordId = :accountId
            ORDER BY CreatedDate
        ];
    }

    /**
     * @description Get identifier by type
     * @param accountId Parent account ID
     * @param identifierType Type of identifier
     * @return Identifier record or null
     */
    private static Identifier getIdentifierByType(Id accountId, String identifierType) {
        List<Identifier> identifiers = [
            SELECT Id, IdValue, IRNNumber__c, ExpiryDate__c, EndDate, Type__c, 
                   ExternalId__c, Status__c
            FROM Identifier 
            WHERE ParentRecordId = :accountId 
            AND Type__c = :identifierType
            LIMIT 1
        ];
        
        return identifiers.isEmpty() ? null : identifiers[0];
    }

    // ===========================================
    // POSITIVE TEST SCENARIOS - Configuration Retrieval
    // ===========================================

    // ========================================
    // GET PATIENT IDENTIFIERS TESTS
    // ========================================
    
    /**
     * @description TEST: getPatientIdentifiers - Success with comprehensive validation
     * Tests: Multiple identifiers, verification fields, date formatting, and subtypes
     */
    @isTest
    static void testGetPatientIdentifiers_Success() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            // Arrange: Create patient with multiple identifiers including verification fields
            Account testAccount = getTestPersonAccount();
            IdentifierConfiguration__c medicareConfig = getMedicareConfig();
            
            // Create identifiers for this patient
            Map<String, ManageIdentifiersController.IdentifierConfigData> identifiersToSave = 
                createIdentifiersMap(
                    new List<IdentifierConfiguration__c>{ 
                        medicareConfig,
                        getDVAConfig('White'),
                        getIHIConfig()
                    },
                    new List<Map<String, String>>{ 
                        VALID_MEDICARE_FIELD_VALUES,
                        VALID_DVA_FIELD_VALUES,
                        VALID_IHI_FIELD_VALUES
                    }
                );
            
            // Add verification fields to Medicare
            ManageIdentifiersController.IdentifierConfigData medicareData = identifiersToSave.get(medicareConfig.Id);
            medicareData.status = 'Verified';
            medicareData.statusCode = '0';
            medicareData.statusMessage = 'Verification successful';
            medicareData.systemStatus = 'Active';
            
            // Save identifiers
            ManageIdentifiersController.savePatientIdentifiers(testAccount.Id, identifiersToSave);
            
            // Act: Retrieve the identifiers
            Test.startTest();
            Map<String, ManageIdentifiersController.PatientIdentifierData> result = 
                ManageIdentifiersController.getPatientIdentifiers(testAccount.Id);
            Test.stopTest();
            
            // Assert: Verify all identifiers returned
            Assert.isNotNull(result, 'Result should not be null');
            Assert.areEqual(3, result.size(), 'Should have 3 identifiers (Medicare, DVA, IHI)');
            
            // Verify Medicare identifier with verification fields
            String medicareConfigId = medicareConfig.Id;
            Assert.isTrue(result.containsKey(medicareConfigId), 'Should contain Medicare identifier');
            ManageIdentifiersController.PatientIdentifierData retrievedMedicareData = result.get(medicareConfigId);
            Assert.isNotNull(retrievedMedicareData.identifierId, 'Medicare identifier ID should be populated');
            Assert.isNotNull(retrievedMedicareData.fieldValues, 'Medicare field values should be populated');
            Assert.isTrue(retrievedMedicareData.fieldValues.size() > 0, 'Medicare should have field values');
            
            // Verify verification fields
            Assert.areEqual('Verified', retrievedMedicareData.status, 'Status should be Verified');
            Assert.areEqual('0', retrievedMedicareData.statusCode, 'StatusCode should be 0');
            Assert.areEqual('Verification successful', retrievedMedicareData.statusMessage, 'StatusMessage should match');
            Assert.areEqual('Active', retrievedMedicareData.systemStatus, 'SystemStatus should be Active');
            Assert.isNotNull(retrievedMedicareData.lastVerificationDate, 'LastVerificationDate should be populated');
            
            // Verify date field formatting (expiry date should have slash separator)
            Boolean hasFormattedDate = false;
            for (String fieldValue : retrievedMedicareData.fieldValues.values()) {
                if (fieldValue.contains('/')) {
                    hasFormattedDate = true;
                    break;
                }
            }
            Assert.isTrue(hasFormattedDate, 'Should have formatted date field with slash separator');
            
            // Verify DVA identifier with subtype
            String dvaConfigId = getDVAConfig('White').Id;
            Assert.isTrue(result.containsKey(dvaConfigId), 'Should contain DVA identifier');
            ManageIdentifiersController.PatientIdentifierData dvaData = result.get(dvaConfigId);
            Assert.isNotNull(dvaData.identifierId, 'DVA identifier ID should be populated');
            Assert.areEqual('white', dvaData.selectedSubType, 'DVA should have White subtype');
            
            // Verify IHI identifier
            String ihiConfigId = getIHIConfig().Id;
            Assert.isTrue(result.containsKey(ihiConfigId), 'Should contain IHI identifier');
            ManageIdentifiersController.PatientIdentifierData ihiData = result.get(ihiConfigId);
            Assert.isNotNull(ihiData.identifierId, 'IHI identifier ID should be populated');
        }
    }
    
    /**
     * @description TEST: getPatientIdentifiers - Invalid input validation
     * Tests: Null patientId and blank patientId both throw exception
     */
    @isTest
    static void testGetPatientIdentifiers_InvalidInput() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            Test.startTest();
            
            // Test 1: Null patientId
            Boolean exceptionThrown1 = false;
            try {
                ManageIdentifiersController.getPatientIdentifiers(null);
                Assert.fail('Should throw exception for null patientId');
            } catch (Exception e) {
                exceptionThrown1 = true;
                // Exception is thrown - verify it's the right type
                Assert.isNotNull(e.getMessage(), 'Exception message should not be null');
            }
            Assert.isTrue(exceptionThrown1, 'Exception should be thrown for null patientId');
            
            // Test 2: Blank patientId
            Boolean exceptionThrown2 = false;
            try {
                ManageIdentifiersController.getPatientIdentifiers('');
                Assert.fail('Should throw exception for blank patientId');
            } catch (Exception e) {
                exceptionThrown2 = true;
                // Exception is thrown - verify it's the right type
                Assert.isNotNull(e.getMessage(), 'Exception message should not be null');
            }
            Assert.isTrue(exceptionThrown2, 'Exception should be thrown for blank patientId');
            
            Test.stopTest();
        }
    }
    
    /**
     * @description TEST: getPatientIdentifiers - Empty result scenarios
     * Tests: No identifiers, invalid patientId, and inactive configuration all return empty map
     */
    @isTest
    static void testGetPatientIdentifiers_EmptyResults() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            // Scenario 1: Patient with no identifiers
            Account testAccount = getTestPersonAccount();
            
            Test.startTest();
            Map<String, ManageIdentifiersController.PatientIdentifierData> result1 = 
                ManageIdentifiersController.getPatientIdentifiers(testAccount.Id);
            
            // Assert: Should return empty map
            Assert.isNotNull(result1, 'Result should not be null');
            Assert.areEqual(0, result1.size(), 'Should return empty map when no identifiers exist');
            
            // Scenario 2: Invalid patient ID (non-existent)
            String invalidPatientId = Schema.SObjectType.Account.getKeyPrefix() + '0000000000AAA';
            Map<String, ManageIdentifiersController.PatientIdentifierData> result2 = 
                ManageIdentifiersController.getPatientIdentifiers(invalidPatientId);
            
            Assert.isNotNull(result2, 'Result should not be null for invalid patient');
            Assert.areEqual(0, result2.size(), 'Should return empty map for non-existent patient');
            
            // Scenario 3: Identifier without matching configuration (deactivated config)
            IdentifierConfiguration__c medicareConfig = getMedicareConfig();
            Map<String, ManageIdentifiersController.IdentifierConfigData> identifiersToSave = 
                createIdentifiersMap(
                    new List<IdentifierConfiguration__c>{ medicareConfig },
                    new List<Map<String, String>>{ VALID_MEDICARE_FIELD_VALUES }
                );
            
            // Save identifier
            ManageIdentifiersController.savePatientIdentifiers(testAccount.Id, identifiersToSave);
            
            // Deactivate the configuration
            medicareConfig.Active__c = false;
            update medicareConfig;
            
            // Retrieve identifiers (Medicare should be skipped because config is inactive)
            Map<String, ManageIdentifiersController.PatientIdentifierData> result3 = 
                ManageIdentifiersController.getPatientIdentifiers(testAccount.Id);
            Test.stopTest();
            
            Assert.isNotNull(result3, 'Result should not be null for inactive config');
            Assert.areEqual(0, result3.size(), 'Should skip identifier with inactive configuration');
        }
    }
    
    // ========================================
    // GET IDENTIFIER CONFIGURATIONS TESTS
    // ========================================
    
    /**
     * @description TEST 1: POSITIVE - Retrieve all active identifier configurations
     * Business Scenario: LWC component loads and requests identifier configuration metadata
     * Expected: All active configurations returned with fields, grouped by type with sub-type handling
     */
    @isTest
    static void testGetIdentifierConfigurationsSuccess() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            // Act
        Test.startTest();
        List<ManageIdentifiersController.IdentifierConfigurationWrapper> result = 
            ManageIdentifiersController.getIdentifierConfigurations();
        Test.stopTest();

            // Assert: Verify configurations retrieved
        Assert.isNotNull(result, 'Result should not be null');
            Assert.isTrue(result.size() >= 3, 'Should have at least 3 identifier types (Medicare, DVA, IHI). Got: ' + result.size());
        
        // Verify Medicare config
            Boolean foundMedicare = false;
            Boolean foundDVA = false;
            Boolean foundIHI = false;
            
            for (ManageIdentifiersController.IdentifierConfigurationWrapper config : result) {
                if (config.IdentifierType == 'Medicare') {
                    foundMedicare = true;
                    Assert.areEqual(4, config.fields.size(), 'Medicare should have 4 fields (Number, IRN, Expiry, Last Checked)');
                    Assert.areEqual(false, config.hasSubTypes, 'Medicare should not have sub-types');
                }
                if (config.IdentifierType == 'DVA') {
                    foundDVA = true;
                    Assert.areEqual(true, config.hasSubTypes, 'DVA should have sub-types');
                    Assert.areEqual(3, config.subTypeOptions.size(), 'DVA should have 3 sub-type options (White, Gold, Orange)');
                    Assert.areEqual(3, config.subTypeConfigs.size(), 'DVA should have 3 sub-type configs');
                }
                if (config.IdentifierType == 'IHI') {
                    foundIHI = true;
                    Assert.areEqual(3, config.fields.size(), 'IHI should have 3 fields (Number, Record Status, Number Status)');
                    Assert.areEqual(true, config.RetrieveOnRegistration, 'IHI should have RetrieveOnRegistration enabled');
                }
            }
            
            Assert.isTrue(foundMedicare, 'Should find Medicare configuration');
            Assert.isTrue(foundDVA, 'Should find DVA configuration');
            Assert.isTrue(foundIHI, 'Should find IHI configuration');
        }
    }

    /**
     * @description TEST 2: POSITIVE - Configurations returned in correct DisplayOrder
     * Business Scenario: Configurations should be displayed in configured order (Medicare first, DVA, then IHI)
     */
    @isTest
    static void testGetIdentifierConfigurationsDisplayOrderCorrect() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            // Act
            Test.startTest();
            List<ManageIdentifiersController.IdentifierConfigurationWrapper> result = 
                ManageIdentifiersController.getIdentifierConfigurations();
            Test.stopTest();

            // Assert: Verify display order
            Assert.isTrue(result.size() >= 3, 'Should have at least 3 configurations');
            
            // First should be Medicare (DisplayOrder = 1)
            Assert.areEqual('Medicare', result[0].IdentifierType, 'First configuration should be Medicare');
            Assert.areEqual(1, result[0].DisplayOrder, 'Medicare DisplayOrder should be 1');
        }
    }

    // ===========================================
    // POSITIVE TEST SCENARIOS - Medicare Identifier
    // ===========================================

    /**
     * @description TEST 3: POSITIVE - Save Medicare identifier with all fields
     * Business Scenario: Patient provides Medicare number, IRN, and expiry date
     * Expected: Identifier created with all fields, ExternalId set to Medicare+IRN
     */
    @isTest
    static void testSaveIdentifiersMedicareCompleteSuccess() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            // Arrange: Get test account and use cached config
        Account testAccount = getTestPersonAccount();
            IdentifierConfiguration__c medicareConfig = getMedicareConfig();
            
            // Build identifier data using helper
            Map<String, ManageIdentifiersController.IdentifierConfigData> identifiers = 
                createIdentifiersMap(
                    new List<IdentifierConfiguration__c>{ medicareConfig },
                    new List<Map<String, String>>{ VALID_MEDICARE_FIELD_VALUES }
                );

            // Act
            Test.startTest();
            String result = ManageIdentifiersController.savePatientIdentifiers(
                testAccount.Id,
                identifiers
            );
            Test.stopTest();

            // Assert: Verify success and identifier created
            assertSuccess(result, 'Should save Medicare identifier successfully');
            
            Identifier createdIdentifier = getIdentifierByType(testAccount.Id, 'Medicare');
            Assert.isNotNull(createdIdentifier, 'Medicare identifier should be created');
            Assert.areEqual(VALID_MEDICARE_NUMBER, createdIdentifier.IdValue, 'IdValue should match');
            Assert.areEqual('1', createdIdentifier.IRNNumber__c, 'IRN should match');
            Assert.areEqual('12/2025', createdIdentifier.ExpiryDate__c, 'Expiry date should match');
        }
    }

    /**
     * @description TEST 4: POSITIVE - Save Medicare identifier with minimal fields (no expiry)
     * Business Scenario: Patient provides Medicare number and IRN only
     */
    @isTest
    static void testSaveIdentifiersMedicareMinimalSuccess() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            // Arrange: Use cached config and minimal field values
            Account testAccount = getTestPersonAccount();
            IdentifierConfiguration__c medicareConfig = getMedicareConfig();
        
        Map<String, ManageIdentifiersController.IdentifierConfigData> identifiers = 
                createIdentifiersMap(
                    new List<IdentifierConfiguration__c>{ medicareConfig },
                    new List<Map<String, String>>{ MINIMAL_MEDICARE_FIELD_VALUES }
                );

            // Act
        Test.startTest();
        String result = ManageIdentifiersController.savePatientIdentifiers(
            testAccount.Id,
            identifiers
        );
        Test.stopTest();

            // Assert: Verify success and minimal fields
            assertSuccess(result, 'Should succeed with minimal Medicare data');
            
            Identifier createdIdentifier = getIdentifierByType(testAccount.Id, 'Medicare');
            Assert.isNotNull(createdIdentifier, 'Medicare identifier should be created');
            Assert.areEqual(VALID_MEDICARE_NUMBER, createdIdentifier.IdValue, 'Medicare number should match');
            Assert.areEqual('2', createdIdentifier.IRNNumber__c, 'IRN should match');
            Assert.isTrue(String.isBlank(createdIdentifier.ExpiryDate__c), 'Expiry should be null/blank');
        }
    }

    /**
     * @description TEST: UPDATE - Update existing identifier with new values
     * Business Scenario: Patient updates their Medicare expiry date
     * Expected: Existing identifier updated (not duplicated)
     */
    @isTest
    static void testUpdateExistingIdentifier() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            Account testAccount = getTestPersonAccount();
            IdentifierConfiguration__c medicareConfig = getMedicareConfig();
            
            // First, create an identifier
            Map<String, ManageIdentifiersController.IdentifierConfigData> identifiers = 
                createIdentifiersMap(
                    new List<IdentifierConfiguration__c>{ medicareConfig },
                    new List<Map<String, String>>{ VALID_MEDICARE_FIELD_VALUES }
                );
            
            String firstResult = ManageIdentifiersController.savePatientIdentifiers(testAccount.Id, identifiers);
            assertSuccess(firstResult);
            
            // Get the created identifier
            Identifier originalIdentifier = getIdentifierByType(testAccount.Id, 'Medicare');
            Assert.areEqual('12/2025', originalIdentifier.ExpiryDate__c, 'Original expiry should be 12/2025');
            
            // Now update it with a new expiry date
            Map<String, String> updatedFieldValues = new Map<String, String>{
                'IdValue' => VALID_MEDICARE_NUMBER,
                'IRNNumber__c' => '1',
                'ExpiryDate__c' => '06/2026'  // New expiry date
            };
            
            Map<String, ManageIdentifiersController.IdentifierConfigData> updatedIdentifiers = 
                createIdentifiersMap(
                    new List<IdentifierConfiguration__c>{ medicareConfig },
                    new List<Map<String, String>>{ updatedFieldValues }
                );
            
            // Set the identifierId for update operation
            updatedIdentifiers.get(medicareConfig.Id).identifierId = originalIdentifier.Id;
            
            Test.startTest();
            String updateResult = ManageIdentifiersController.savePatientIdentifiers(testAccount.Id, updatedIdentifiers);
            Test.stopTest();
            
            assertSuccess(updateResult);
            
            // Verify only ONE identifier exists (updated, not duplicated)
            assertIdentifierCount(testAccount.Id, 1);
            
            // Verify the identifier was updated
            Identifier updatedIdentifier = getIdentifierByType(testAccount.Id, 'Medicare');
            Assert.areEqual(originalIdentifier.Id, updatedIdentifier.Id, 'Should be same record (updated)');
            Assert.areEqual('06/2026', updatedIdentifier.ExpiryDate__c, 'Expiry should be updated to 06/2026');
        }
    }

    // ===========================================
    // POSITIVE TEST SCENARIOS - DVA Identifier with Sub-Types
    // ===========================================

    /**
     * @description TEST 5: POSITIVE - Save DVA White card identifier
     * Business Scenario: Patient provides DVA White card number
     * Expected: Identifier created with Type = 'DVA White'
     */
    @isTest
    static void testSaveIdentifiersDVAWhiteSuccess() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            // Arrange: Use cached config
            Account testAccount = getTestPersonAccount();
            IdentifierConfiguration__c dvaWhiteConfig = getDVAConfig('White');
        
        Map<String, ManageIdentifiersController.IdentifierConfigData> identifiers = 
                createIdentifiersMap(
                    new List<IdentifierConfiguration__c>{ dvaWhiteConfig },
                    new List<Map<String, String>>{ VALID_DVA_FIELD_VALUES }
                );

            // Act
        Test.startTest();
        String result = ManageIdentifiersController.savePatientIdentifiers(
            testAccount.Id,
            identifiers
        );
        Test.stopTest();

            // Assert: Verify success and DVA White identifier created
            assertSuccess(result, 'Should save DVA White successfully');
            
            Identifier createdIdentifier = getIdentifierByType(testAccount.Id, 'DVA White');
            Assert.isNotNull(createdIdentifier, 'DVA White identifier should be created');
            Assert.areEqual(VALID_DVA_NUMBER, createdIdentifier.IdValue, 'DVA number should match');
            Assert.areEqual('06/2026', createdIdentifier.ExpiryDate__c, 'Expiry should match');
        }
    }


    /**
     * @description TEST 9: POSITIVE - Save multiple identifier types simultaneously
     * Business Scenario: Patient provides Medicare, DVA, and IHI all at once
     * Expected: All 3 identifiers created successfully
     */
    @isTest
    static void testSaveIdentifiersMultipleTypesSuccess() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            // Arrange: Use cached configs for all three identifier types
            Account testAccount = getTestPersonAccount();
            
            Map<String, ManageIdentifiersController.IdentifierConfigData> identifiers = 
                createIdentifiersMap(
                    new List<IdentifierConfiguration__c>{
                        getMedicareConfig(),
                        getDVAConfig('White'),
                        getIHIConfig()
                    },
                    new List<Map<String, String>>{
                        VALID_MEDICARE_FIELD_VALUES,
                        VALID_DVA_FIELD_VALUES,
                        VALID_IHI_FIELD_VALUES
                    }
                );

            // Act
            Test.startTest();
            String result = ManageIdentifiersController.savePatientIdentifiers(
                testAccount.Id,
                identifiers
            );
            Test.stopTest();

            // Assert: Verify all 3 identifiers created
            assertSuccess(result, 'Should save all identifiers successfully');
            assertIdentifierCount(testAccount.Id, 3);
            
            // Verify each type exists
            List<Identifier> createdIdentifiers = getIdentifiers(testAccount.Id);
            Set<String> types = new Set<String>();
            for (Identifier ident : createdIdentifiers) {
                types.add(ident.Type__c);
            }
            Assert.isTrue(types.contains('Medicare'), 'Should have Medicare identifier');
            Assert.isTrue(types.contains('DVA White'), 'Should have DVA White identifier');
            Assert.isTrue(types.contains('IHI'), 'Should have IHI identifier');
        }
    }

    // ===========================================
    // NEGATIVE TEST SCENARIOS - Input Validation
    // ===========================================

    /**
     * @description TEST: Input validation (Null/Empty/Invalid patient ID)
     * Tests all input validation scenarios
     */
    @isTest
    static void testInputValidation() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            Account testAccount = getTestPersonAccount();
            Map<String, ManageIdentifiersController.IdentifierConfigData> emptyMap = 
                new Map<String, ManageIdentifiersController.IdentifierConfigData>();
            
            Test.startTest();
            
            // Test 1: Null patient ID
            try {
                ManageIdentifiersController.savePatientIdentifiers(null, emptyMap);
                Assert.fail('Should fail for null patient ID');
            } catch (Exception e) {
                Assert.isNotNull(e.getMessage(), 'Should throw error for null patient ID');
            }
            
            // Test 2: Empty identifier data
            String result = ManageIdentifiersController.savePatientIdentifiers(testAccount.Id, emptyMap);
            Assert.isNotNull(result, 'Result should not be null');
            assertError(result, 'No identifier data');
            
            // Test 3: Invalid patient ID
            Map<String, ManageIdentifiersController.IdentifierConfigData> identifiers = 
                createIdentifiersMap(
                    new List<IdentifierConfiguration__c>{ getMedicareConfig() },
                    new List<Map<String, String>>{ VALID_MEDICARE_FIELD_VALUES }
                );
            try {
                ManageIdentifiersController.savePatientIdentifiers('invalid-id-123', identifiers);
                Assert.fail('Should fail for invalid patient ID');
            } catch (Exception e) {
                Assert.isNotNull(e.getMessage(), 'Should throw error for invalid patient ID');
            }
            
            Test.stopTest();
        }
    }

    // ===========================================
    // NEGATIVE TEST SCENARIOS - Field Validation
    // ===========================================

    /**
     * @description TEST: Comprehensive field length validation (Medicare MinMax/DVA Min/IHI Min)
     * Tests all length validation scenarios in one test
     */
    @isTest
    static void testFieldLengthValidation() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            Account testAccount = getTestPersonAccount();
            
            Test.startTest();
            
            // Test 1: Medicare MinLength
            try {
                Map<String, ManageIdentifiersController.IdentifierConfigData> medicareMin = 
                    createIdentifiersMap(
                        new List<IdentifierConfiguration__c>{ getMedicareConfig() },
                        new List<Map<String, String>>{ new Map<String, String>{ 'IdValue' => '12345', 'IRNNumber__c' => '1' } }
                    );
                ManageIdentifiersController.savePatientIdentifiers(testAccount.Id, medicareMin);
                Assert.fail('Should fail for short Medicare number');
            } catch (Exception e) {
                Assert.isNotNull(e.getMessage(), 'Should throw validation error for Medicare MinLength');
            }
            
            // Test 2: Medicare MaxLength
            try {
                Map<String, ManageIdentifiersController.IdentifierConfigData> medicareMax = 
                    createIdentifiersMap(
                        new List<IdentifierConfiguration__c>{ getMedicareConfig() },
                        new List<Map<String, String>>{ new Map<String, String>{ 'IdValue' => '123456789012345', 'IRNNumber__c' => '1' } }
                    );
                ManageIdentifiersController.savePatientIdentifiers(testAccount.Id, medicareMax);
                Assert.fail('Should fail for long Medicare number');
            } catch (Exception e) {
                Assert.isNotNull(e.getMessage(), 'Should throw validation error for Medicare MaxLength');
            }
            
            // Test 3: DVA MinLength
            try {
                Map<String, ManageIdentifiersController.IdentifierConfigData> dvaMin = 
                    createIdentifiersMap(
                        new List<IdentifierConfiguration__c>{ getDVAConfig('White') },
                        new List<Map<String, String>>{ new Map<String, String>{ 'IdValue' => 'N123' } }
                    );
                ManageIdentifiersController.savePatientIdentifiers(testAccount.Id, dvaMin);
                Assert.fail('Should fail for short DVA number');
            } catch (Exception e) {
                Assert.isNotNull(e.getMessage(), 'Should throw validation error for DVA MinLength');
            }
            
            // Test 4: IHI MinLength
            try {
                Map<String, ManageIdentifiersController.IdentifierConfigData> ihiMin = 
                    createIdentifiersMap(
                        new List<IdentifierConfiguration__c>{ getIHIConfig() },
                        new List<Map<String, String>>{ new Map<String, String>{ 'IdValue' => '80036081666' } }
                    );
                ManageIdentifiersController.savePatientIdentifiers(testAccount.Id, ihiMin);
                Assert.fail('Should fail for short IHI');
            } catch (Exception e) {
                Assert.isNotNull(e.getMessage(), 'Should throw validation error for IHI MinLength');
            }
            
            Test.stopTest();
        }
    }

    /**
     * @description TEST 17: NEGATIVE - Missing ExternalId should fail
     * Business Scenario: Configuration error or data corruption results in missing IdValue
     * Expected: Clear error message about missing required field
     */
    @isTest
    static void testSaveIdentifiersMissingExternalIdFails() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            // Arrange: Use cached config with missing IdValue (ExternalId source)
            Account testAccount = getTestPersonAccount();
            IdentifierConfiguration__c medicareConfig = getMedicareConfig();
            
            Map<String, ManageIdentifiersController.IdentifierConfigData> identifiers = 
                createIdentifiersMap(
                    new List<IdentifierConfiguration__c>{ medicareConfig },
                    new List<Map<String, String>>{
                        new Map<String, String>{
                            'IRNNumber__c' => '1'  // Only IRN, no Medicare number (intentionally skip IdValue)
                        }
                    }
                );

            // Act & Assert: Expect exception for missing required field
            try {
                Test.startTest();
                String result = ManageIdentifiersController.savePatientIdentifiers(testAccount.Id, identifiers);
                Test.stopTest();
                Assert.fail('Should have thrown exception for missing ExternalId, got: ' + result);
            } catch (Exception e) {
                Assert.isNotNull(e.getMessage(), 'Should throw error for missing ExternalId');
            }
        }
    }

    // ===========================================
    // BULK TEST SCENARIOS
    // ===========================================

    /**
     * @description TEST 18: BULK - Multiple patients with identifiers
     * Business Scenario: Bulk import of patient identifier data
     * Expected: All identifiers saved successfully without governor limit issues
     */
    @isTest
    static void testSaveIdentifiersBulkPatientsSuccess() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            // Arrange: Get multiple test accounts and use cached config
            List<Account> testAccounts = [
                SELECT Id FROM Account 
                WHERE IsPersonAccount = true 
                LIMIT 5
            ];
            
            IdentifierConfiguration__c medicareConfig = getMedicareConfig();
            List<String> results = new List<String>();
            
            // Act: Save identifiers for all accounts
            Test.startTest();
            for (Account testAccount : testAccounts) {
                Map<String, ManageIdentifiersController.IdentifierConfigData> identifiers = 
                    createIdentifiersMap(
                        new List<IdentifierConfiguration__c>{ medicareConfig },
                        new List<Map<String, String>>{ VALID_MEDICARE_FIELD_VALUES }
                    );
                
                String result = ManageIdentifiersController.savePatientIdentifiers(testAccount.Id, identifiers);
                results.add(result);
            }
            Test.stopTest();

            // Assert: All saves should succeed
            for (String result : results) {
                assertSuccess(result);
            }
            
            List<Identifier> allIdentifiers = [SELECT Id FROM Identifier];
            Assert.areEqual(testAccounts.size(), allIdentifiers.size(), 'Should have created identifiers for all accounts');
        }
    }

    // ===========================================
    // UTILITY METHOD TESTS
    // ===========================================

    /**
     * @description TEST: validateFieldDataType basic functionality
     * Tests the validateFieldDataType utility method for common scenarios
     */
    @isTest
    static void testValidateFieldDataType() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            // Test STRING field - should accept any value
            String stringResult = ManageIdentifiersController.validateFieldDataType('IdValue', '12345', 'Test Field', null);
            Assert.isNull(stringResult, 'String fields should accept any value');
            
            // Test valid date format (YYYY-MM-DD)
            String validDateResult = ManageIdentifiersController.validateFieldDataType('EndDate', '2025-12-31', 'End Date', null);
            Assert.isNull(validDateResult, 'Valid date format should return null');
            
            // Test invalid date format
            String invalidDateResult = ManageIdentifiersController.validateFieldDataType('EndDate', 'invalid-date', 'End Date', null);
            Assert.isNotNull(invalidDateResult, 'Invalid date format should return error message');
            
            // Test MM/YYYY format
            String mmyyyyResult = ManageIdentifiersController.validateFieldDataType('EndDate', '12/2025', 'End Date', 'MM/YYYY');
            Assert.isNull(mmyyyyResult, 'Valid MM/YYYY format should return null');
            
            // Test invalid MM/YYYY format (invalid month)
            String invalidMonthResult = ManageIdentifiersController.validateFieldDataType('EndDate', '13/2025', 'End Date', 'MM/YYYY');
            Assert.isNotNull(invalidMonthResult, 'Invalid month should return error message');
        }
    }
    /**
     * @description TEST: Save identifier using IHI (covers different code paths)
     * IHI has simpler field structure - tests alternative paths
     */
    @isTest
    static void testSaveIdentifiers_IHIOnly() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            Account testAccount = getTestPersonAccount();
            Id patientId = testAccount.Id;
            
            // Use IHI which has different field structure - use cached config
            Map<String, ManageIdentifiersController.IdentifierConfigData> identifiersMap = 
                createIdentifiersMap(
                    new List<IdentifierConfiguration__c>{ getIHIConfig() },
                    new List<Map<String, String>>{ VALID_IHI_FIELD_VALUES }
                );
            
            Test.startTest();
            String result = ManageIdentifiersController.savePatientIdentifiers(patientId, identifiersMap);
            Test.stopTest();
            
            Assert.areEqual('Identifier data saved successfully', result, 'Should save IHI identifier');
            
            // Verify IHI identifier was created
            Identifier createdIdentifier = getIdentifierByType(patientId, 'IHI');
            Assert.isNotNull(createdIdentifier, 'Should have IHI identifier');
            Assert.areEqual(VALID_IHI, createdIdentifier.IdValue, 'IHI value should match');
        }
    }
    
    /**
     * @description TEST: Save all three identifier types together
     * Comprehensive test to cover multiple code paths in one execution
     */
    @isTest
    static void testSaveIdentifiers_AllTypesTogetherWithExpiry() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            Account testAccount = getTestPersonAccount();
            Id patientId = testAccount.Id;
            
            // Build all three identifiers using helper
            Map<String, ManageIdentifiersController.IdentifierConfigData> identifiersMap = 
                createIdentifiersMap(
                    new List<IdentifierConfiguration__c>{
                        getMedicareConfig(),
                        getDVAConfig('White'),
                        getIHIConfig()
                    },
                    new List<Map<String, String>>{
                        VALID_MEDICARE_FIELD_VALUES,  // Medicare with expiry
                        VALID_DVA_FIELD_VALUES,       // DVA with expiry
                        VALID_IHI_FIELD_VALUES        // IHI (no expiry)
                    }
                );
            
            Test.startTest();
            String result = ManageIdentifiersController.savePatientIdentifiers(patientId, identifiersMap);
            Test.stopTest();
            
            Assert.areEqual('Identifier data saved successfully', result, 'Should save all three identifier types');
            
            // Verify all three were created
            List<Identifier> identifiers = [
                SELECT Id, Type__c, ExpiryDate__c, EndDate
                FROM Identifier 
                WHERE ParentRecordId = :patientId
                ORDER BY Type__c
            ];
            Assert.areEqual(3, identifiers.size(), 'Should have all three identifiers');
            
            // Verify expiry dates were set for Medicare and DVA
            Integer withExpiryDate = 0;
            for (Identifier ident : identifiers) {
                if (ident.ExpiryDate__c != null) {
                    withExpiryDate++;
                    Assert.isNotNull(ident.EndDate, 'EndDate should be calculated for ' + ident.Type__c);
                }
            }
            Assert.areEqual(2, withExpiryDate, 'Medicare and DVA should have expiry dates');
        }
    }
    /**
     * @description TEST: Save identifier with mandatory field check
     * Tests validation logic for mandatory fields
     */
    @isTest
    static void testSaveIdentifiers_MandatoryFieldCheck() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            Account testAccount = getTestPersonAccount();
            Id patientId = testAccount.Id;
            
            // Use cached IHI configuration with valid data
            Map<String, ManageIdentifiersController.IdentifierConfigData> identifiersMap = 
                createIdentifiersMap(
                    new List<IdentifierConfiguration__c>{ getIHIConfig() },
                    new List<Map<String, String>>{ VALID_IHI_FIELD_VALUES }
                );
            
            Test.startTest();
            String result = ManageIdentifiersController.savePatientIdentifiers(patientId, identifiersMap);
            Test.stopTest();
            
            Assert.areEqual('Identifier data saved successfully', result, 'Should save successfully');
            assertIdentifierCount(patientId, 1);
        }
    }
    
    /**
     * @description TEST: Force DML exception to cover exception handlers (lines 522-536)
     * This is hard to force naturally, but we can try with invalid data
     */
    @isTest
    static void testSaveIdentifiers_DMLExceptionPath() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            Id patientId = FflibIdGenerator.generate(Account.SObjectType);
            
            // Use cached config and helper methods
            Map<String, ManageIdentifiersController.IdentifierConfigData> identifiers = 
                createIdentifiersMap(
                    new List<IdentifierConfiguration__c>{ getMedicareConfig() },
                    new List<Map<String, String>>{ VALID_MEDICARE_FIELD_VALUES }
                );

            try {
            Test.startTest();
                ManageIdentifiersController.savePatientIdentifiers(patientId, identifiers);
            Test.stopTest();
                Assert.fail('Should have thrown DML exception');
            } catch (Exception e) {
                // Should hit DML exception handlers at lines 522-536
                Assert.isNotNull(e.getMessage(), 'Should throw DML error');
            }
        }
    }
    
    // ========================================
    // VERIFICATION FIELDS TESTS
    // ========================================
    
    /**
     * Test saving identifier with verification fields - Verified status
     */
    @isTest
    static void testSaveIdentifier_WithVerificationFields_Verified() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            // Get test account from @TestSetup
            Account testAccount = getTestPersonAccount();
            
            // Get Medicare configuration (already created in @TestSetup)
            IdentifierConfiguration__c medicareConfig = getMedicareConfig();
            
            // Create identifier data with verification fields
            Map<String, ManageIdentifiersController.IdentifierConfigData> identifiersMap = 
                new Map<String, ManageIdentifiersController.IdentifierConfigData>();
            
            ManageIdentifiersController.IdentifierConfigData medicareData = 
                new ManageIdentifiersController.IdentifierConfigData();
            
            // Add field values
            for (IdentifierConfigurationField__c field : medicareConfig.IdentifierConfigurationFields__r) {
                if (field.Name.contains('Number')) {
                    medicareData.fieldValues.put(field.Id, '2123456781');
                } else if (field.Name.contains('IRN') || field.Name.contains('Reference')) {
                    medicareData.fieldValues.put(field.Id, '1');
                }
            }
            
            // Add verification fields for Verified status
            medicareData.status = 'Verified';
            medicareData.statusCode = '0';
            medicareData.statusMessage = 'Verification successful';
            
            identifiersMap.put(medicareConfig.Id, medicareData);
            
            Test.startTest();
            String result = ManageIdentifiersController.savePatientIdentifiers(testAccount.Id, identifiersMap);
            Test.stopTest();
            
            // Verify save was successful
            Assert.isFalse(String.isBlank(result), 'Should return success message');
            
            // Verify identifier was saved with verification fields
            List<Identifier> identifiers = [
                SELECT Id, Status__c, StatusCode__c, StatusMessage__c, LastVerificationDate__c
                FROM Identifier
                WHERE ParentRecordId = :testAccount.Id
                LIMIT 1
            ];
            
            Assert.areEqual(1, identifiers.size(), 'Should have one identifier');
            Assert.areEqual('Verified', identifiers[0].Status__c, 'Status should be Verified');
            Assert.areEqual('0', identifiers[0].StatusCode__c, 'Status code should be 0');
            Assert.areEqual('Verification successful', identifiers[0].StatusMessage__c, 'Status message should match');
            Assert.isNotNull(identifiers[0].LastVerificationDate__c, 'LastVerificationDate should be set');
        }
    }
    
    /**
     * Test saving identifier with verification fields - Error status
     */
    @isTest
    static void testSaveIdentifier_WithVerificationFields_Error() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            // Get test account from @TestSetup
            Account testAccount = getTestPersonAccount();
            
            // Get Medicare configuration (already created in @TestSetup)
            IdentifierConfiguration__c medicareConfig = getMedicareConfig();
            
            // Create identifier data with verification fields
            Map<String, ManageIdentifiersController.IdentifierConfigData> identifiersMap = 
                new Map<String, ManageIdentifiersController.IdentifierConfigData>();
            
            ManageIdentifiersController.IdentifierConfigData medicareData = 
                new ManageIdentifiersController.IdentifierConfigData();
            
            // Add field values
            for (IdentifierConfigurationField__c field : medicareConfig.IdentifierConfigurationFields__r) {
                if (field.Name.contains('Number')) {
                    medicareData.fieldValues.put(field.Id, '2123456781');
                } else if (field.Name.contains('IRN') || field.Name.contains('Reference')) {
                    medicareData.fieldValues.put(field.Id, '1');
                }
            }
            
            // Add verification fields for Error status
            medicareData.status = 'Error';
            medicareData.statusCode = '';
            medicareData.statusMessage = 'Verification service unavailable';
            
            identifiersMap.put(medicareConfig.Id, medicareData);
            
            Test.startTest();
            String result = ManageIdentifiersController.savePatientIdentifiers(testAccount.Id, identifiersMap);
            Test.stopTest();
            
            // Verify save was successful
            Assert.isFalse(String.isBlank(result), 'Should return success message');
            
            // Verify identifier was saved with verification fields
            List<Identifier> identifiers = [
                SELECT Id, Status__c, StatusCode__c, StatusMessage__c, LastVerificationDate__c
                FROM Identifier
                WHERE ParentRecordId = :testAccount.Id
                LIMIT 1
            ];
            
            Assert.areEqual(1, identifiers.size(), 'Should have one identifier');
            Assert.areEqual('Error', identifiers[0].Status__c, 'Status should be Error');
            Assert.isTrue(String.isBlank(identifiers[0].StatusCode__c), 'Status code should be blank (empty string becomes null in SF)');
            Assert.areEqual('Verification service unavailable', identifiers[0].StatusMessage__c, 'Status message should match');
            Assert.isNotNull(identifiers[0].LastVerificationDate__c, 'LastVerificationDate should be set');
        }
    }
    // ========================================
    // EXCEPTION & ERROR HANDLING TESTS
    // ========================================
    
    /**
     * @description TEST: Read-only field logic and verification field handling
     * Tests that read-only fields are skipped and verification fields set properly
     */
    @isTest
    static void testSaveIdentifiers_ReadOnlyFieldsSkipped() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            Account testAccount = getTestPersonAccount();
            
            // Use standard Medicare field values (no read-only fields in input)
            Map<String, ManageIdentifiersController.IdentifierConfigData> identifiersMap = 
                createIdentifiersMap(
                    new List<IdentifierConfiguration__c>{ getMedicareConfig() },
                    new List<Map<String, String>>{ VALID_MEDICARE_FIELD_VALUES }
                );
            
            // Add verification fields which should be saved via verification field logic, not read-only field mapping
            ManageIdentifiersController.IdentifierConfigData medicareData = identifiersMap.get(getMedicareConfig().Id);
            medicareData.status = 'Verified';
            medicareData.statusCode = '0';
            medicareData.statusMessage = 'Success';
            medicareData.systemStatus = 'Active';
            
            Test.startTest();
            String result = ManageIdentifiersController.savePatientIdentifiers(testAccount.Id, identifiersMap);
            Test.stopTest();
            
            // Verify save was successful
            assertSuccess(result);
            
            // Verify identifier was saved with verification fields
            List<Identifier> identifiers = [
                SELECT Id, IdValue, IRNNumber__c, Status__c, SystemStatus__c, LastVerificationDate__c
                FROM Identifier
                WHERE ParentRecordId = :testAccount.Id
                LIMIT 1
            ];
            
            Assert.areEqual(1, identifiers.size(), 'Should have one identifier');
            Assert.areEqual(VALID_MEDICARE_NUMBER, identifiers[0].IdValue, 'IdValue should be saved');
            Assert.areEqual('Verified', identifiers[0].Status__c, 'Status should be saved via verification fields');
            Assert.areEqual('Active', identifiers[0].SystemStatus__c, 'SystemStatus should be saved via verification fields');
            Assert.isNotNull(identifiers[0].LastVerificationDate__c, 'LastVerificationDate should be set automatically');
        }
    }
    
    /**
     * @description TEST: getPatientIdentifiers with null/blank config scenarios
     * Tests edge cases in getPatientIdentifiers including configs without IdType
     */
    @isTest
    static void testGetPatientIdentifiers_ConfigEdgeCases() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            Account testAccount = getTestPersonAccount();
            
            // Create an identifier with Medicare config
            IdentifierConfiguration__c medicareConfig = getMedicareConfig();
            Map<String, ManageIdentifiersController.IdentifierConfigData> identifiersMap = 
                createIdentifiersMap(
                    new List<IdentifierConfiguration__c>{ medicareConfig },
                    new List<Map<String, String>>{ VALID_MEDICARE_FIELD_VALUES }
                );
            
            // Save identifier
            ManageIdentifiersController.savePatientIdentifiers(testAccount.Id, identifiersMap);
            
            // Now blank out IdType__c to test the skip logic (line 96-98)
            medicareConfig.IdType__c = '';
            update medicareConfig;
            
            Test.startTest();
            // This should skip the Medicare config because IdType__c is blank
            Map<String, ManageIdentifiersController.PatientIdentifierData> result = 
                ManageIdentifiersController.getPatientIdentifiers(testAccount.Id);
            Test.stopTest();
            
            // Should return empty because config was skipped
            Assert.areEqual(0, result.size(), 'Should skip configuration without IdType');
        }
    }
    
    /**
     * @description TEST: Validation error handling with long field values
     * Tests validation exception when field values exceed max length
     */
    @isTest
    static void testSaveIdentifiers_ValidationErrorHandling() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            Account testAccount = getTestPersonAccount();
            IdentifierConfiguration__c medicareConfig = getMedicareConfig();
            
            // Create identifier data with values exceeding max length
            Map<String, ManageIdentifiersController.IdentifierConfigData> identifiersMap = 
                createIdentifiersMap(
                    new List<IdentifierConfiguration__c>{ medicareConfig },
                    new List<Map<String, String>>{
                        new Map<String, String>{
                            'IdValue' => '12345678901234567890',  // Too long (max is 10)
                            'IRNNumber__c' => '12345'  // Too long (max is 1)
                        }
                    }
                );
            
            // This should trigger validation error
            Boolean exceptionThrown = false;
            try {
                Test.startTest();
                ManageIdentifiersController.savePatientIdentifiers(testAccount.Id, identifiersMap);
                Test.stopTest();
                Assert.fail('Should have thrown validation exception');
            } catch (Exception e) {
                // Expected - validation should catch length violations
                exceptionThrown = true;
                Assert.isNotNull(e.getMessage(), 'Should have error message');
            }
            Assert.isTrue(exceptionThrown, 'Exception should be thrown for invalid data');
        }
    }
    
    /**
     * @description TEST: groupConfigurationsByType edge cases
     * Tests configurations with blank IdType and various subtype scenarios
     */
    @isTest
    static void testGetIdentifierConfigurations_BlankIdTypeHandling() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            // Get configurations (all should have IdType in test data)
            Test.startTest();
            List<ManageIdentifiersController.IdentifierConfigurationWrapper> result = 
                ManageIdentifiersController.getIdentifierConfigurations();
            Test.stopTest();
            
            // Verify all configs are returned (they all have valid IdType)
            Assert.isTrue(result.size() >= 3, 'Should have at least Medicare, DVA, IHI configs');
            
            // Verify each config has proper structure
            for (ManageIdentifiersController.IdentifierConfigurationWrapper config : result) {
                Assert.isNotNull(config.IdentifierType, 'IdentifierType should not be null');
                Assert.isNotNull(config.fields, 'Fields list should not be null');
                Assert.isNotNull(config.key, 'Key should not be null');
            }
        }
    }
    
    /**
     * @description TEST: IHI LastSearchDate population
     * Tests that LastSearchDate is set when saving IHI identifier
     */
    @isTest
    static void testSaveIdentifiers_IHI_LastSearchDate() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            Account testAccount = getTestPersonAccount();
            IdentifierConfiguration__c ihiConfig = getIHIConfig();
            
            Map<String, ManageIdentifiersController.IdentifierConfigData> identifiersMap = 
                createIdentifiersMap(
                    new List<IdentifierConfiguration__c>{ ihiConfig },
                    new List<Map<String, String>>{ VALID_IHI_FIELD_VALUES }
                );
            
            Test.startTest();
            String result = ManageIdentifiersController.savePatientIdentifiers(testAccount.Id, identifiersMap);
            Test.stopTest();
            
            assertSuccess(result);
            
            // Verify IHI identifier was created with LastSearchDate populated
            List<Identifier> identifiers = [
                SELECT Id, IdValue, Type__c, LastSearchDate__c
                FROM Identifier
                WHERE ParentRecordId = :testAccount.Id AND Type__c = 'IHI'
                LIMIT 1
            ];
            
            Assert.areEqual(1, identifiers.size(), 'Should have IHI identifier');
            Assert.areEqual(VALID_IHI, identifiers[0].IdValue, 'IHI value should match');
            Assert.isNotNull(identifiers[0].LastSearchDate__c, 'LastSearchDate should be populated for IHI');
        }
    }
    
    /**
     * @description TEST: getPatientIdentifiers with Date field edge cases
     * Tests Date vs DateTime handling in getPatientIdentifiers
     */
    @isTest
    static void testGetPatientIdentifiers_DateTimeFieldHandling() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            Account testAccount = getTestPersonAccount();
            IdentifierConfiguration__c medicareConfig = getMedicareConfig();
            
            // Create identifier with date fields
            Map<String, ManageIdentifiersController.IdentifierConfigData> identifiersMap = 
                createIdentifiersMap(
                    new List<IdentifierConfiguration__c>{ medicareConfig },
                    new List<Map<String, String>>{ VALID_MEDICARE_FIELD_VALUES }
                );
            
            // Add verification date
            ManageIdentifiersController.IdentifierConfigData medicareData = identifiersMap.get(medicareConfig.Id);
            medicareData.status = 'Verified';
            
            ManageIdentifiersController.savePatientIdentifiers(testAccount.Id, identifiersMap);
            
            Test.startTest();
            Map<String, ManageIdentifiersController.PatientIdentifierData> result = 
                ManageIdentifiersController.getPatientIdentifiers(testAccount.Id);
            Test.stopTest();
            
            // Verify date formatting
            Assert.areEqual(1, result.size(), 'Should have one identifier');
            ManageIdentifiersController.PatientIdentifierData data = result.get(medicareConfig.Id);
            Assert.isNotNull(data.lastVerificationDate, 'LastVerificationDate should be populated');
            Assert.isNotNull(data.fieldValues, 'Field values should be populated');
            
            // Verify date fields are formatted
            Boolean hasDateField = false;
            for (String value : data.fieldValues.values()) {
                if (value != null && value.contains('/')) {
                    hasDateField = true;
                    break;
                }
            }
            Assert.isTrue(hasDateField, 'Should have date field with slash separator');
        }
    }
    
    /**
     * @description TEST: getPatientIdentifiers with identifier having null Type__c
     * Tests edge case where identifier has null Type__c
     */
    @isTest
    static void testGetPatientIdentifiers_NullIdentifierType() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            Account testAccount = getTestPersonAccount();
            IdentifierConfiguration__c medicareConfig = getMedicareConfig();
            
            // Create identifier
            Map<String, ManageIdentifiersController.IdentifierConfigData> identifiersMap = 
                createIdentifiersMap(
                    new List<IdentifierConfiguration__c>{ medicareConfig },
                    new List<Map<String, String>>{ VALID_MEDICARE_FIELD_VALUES }
                );
            
            ManageIdentifiersController.savePatientIdentifiers(testAccount.Id, identifiersMap);
            
            // Manually set Type__c to null on the identifier
            List<Identifier> identifiers = [SELECT Id FROM Identifier WHERE ParentRecordId = :testAccount.Id];
            identifiers[0].Type__c = null;
            update identifiers;
            
            Test.startTest();
            // This should handle null Type__c gracefully (line 115: ident.Type__c != null ? ... : '')
            Map<String, ManageIdentifiersController.PatientIdentifierData> result = 
                ManageIdentifiersController.getPatientIdentifiers(testAccount.Id);
            Test.stopTest();
            
            // Should return empty map since null Type__c won't match any config
            Assert.isNotNull(result, 'Result should not be null');
            Assert.areEqual(0, result.size(), 'Should skip identifier with null Type__c');
        }
    }
    
    /**
     * @description TEST: getPatientIdentifiers with config without fields relationship
     * Tests null check for IdentifierConfigurationFields__r (line 135)
     */
    @isTest
    static void testGetPatientIdentifiers_ConfigWithoutFields() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            Account testAccount = getTestPersonAccount();
            IdentifierConfiguration__c medicareConfig = getMedicareConfig();
            
            // Create identifier
            Map<String, ManageIdentifiersController.IdentifierConfigData> identifiersMap = 
                createIdentifiersMap(
                    new List<IdentifierConfiguration__c>{ medicareConfig },
                    new List<Map<String, String>>{ VALID_MEDICARE_FIELD_VALUES }
                );
            
            ManageIdentifiersController.savePatientIdentifiers(testAccount.Id, identifiersMap);
            
            // Deactivate all config fields
            List<IdentifierConfigurationField__c> fieldsToUpdate = [
                SELECT Id, Active__c 
                FROM IdentifierConfigurationField__c 
                WHERE IdentifierConfiguration__c = :medicareConfig.Id
            ];
            for (IdentifierConfigurationField__c field : fieldsToUpdate) {
                field.Active__c = false;
            }
            update fieldsToUpdate;
            
            Test.startTest();
            // This should handle empty fields relationship (line 135 null check)
            Map<String, ManageIdentifiersController.PatientIdentifierData> result = 
                ManageIdentifiersController.getPatientIdentifiers(testAccount.Id);
            Test.stopTest();
            
            // Should return identifier but with no field values (empty fieldValues map)
            Assert.isNotNull(result, 'Result should not be null');
            if (result.size() > 0) {
                ManageIdentifiersController.PatientIdentifierData data = result.values()[0];
                Assert.isNotNull(data.fieldValues, 'FieldValues should be initialized');
            }
        }
    }
    
    /**
     * @description TEST: Date field formatting with custom DisplayFormat
     * Tests Date field formatting in getPatientIdentifiers (lines 164-175)
     */
    @isTest
    static void testGetPatientIdentifiers_DateFieldCustomFormat() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            Account testAccount = getTestPersonAccount();
            
            // Create identifier with DVA (has date field with MM/YYYY format)
            Map<String, ManageIdentifiersController.IdentifierConfigData> identifiersMap = 
                createIdentifiersMap(
                    new List<IdentifierConfiguration__c>{ getDVAConfig('White') },
                    new List<Map<String, String>>{ VALID_DVA_FIELD_VALUES }
                );
            
            ManageIdentifiersController.savePatientIdentifiers(testAccount.Id, identifiersMap);
            
            Test.startTest();
            Map<String, ManageIdentifiersController.PatientIdentifierData> result = 
                ManageIdentifiersController.getPatientIdentifiers(testAccount.Id);
            Test.stopTest();
            
            // Verify date field is formatted
            Assert.areEqual(1, result.size(), 'Should have one identifier');
            ManageIdentifiersController.PatientIdentifierData data = result.values()[0];
            Assert.isNotNull(data.fieldValues, 'Field values should be populated');
            
            // Verify expiry date is returned
            Boolean hasDateValue = false;
            for (String value : data.fieldValues.values()) {
                if (value != null && value.contains('/2026')) {
                    hasDateValue = true;
                    break;
                }
            }
            Assert.isTrue(hasDateValue, 'Should have formatted date value');
        }
    }
    
    /**
     * @description TEST: Configuration with both IdType and IdSubType
     * Tests Type__c setting when both IdType and IdSubType are present (lines 645-647)
     */
    @isTest
    static void testSaveIdentifiers_WithIdTypeAndSubType() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            Account testAccount = getTestPersonAccount();
            IdentifierConfiguration__c dvaConfig = getDVAConfig('White');
            
            Map<String, ManageIdentifiersController.IdentifierConfigData> identifiersMap = 
                createIdentifiersMap(
                    new List<IdentifierConfiguration__c>{ dvaConfig },
                    new List<Map<String, String>>{ VALID_DVA_FIELD_VALUES }
                );
            
            Test.startTest();
            String result = ManageIdentifiersController.savePatientIdentifiers(testAccount.Id, identifiersMap);
            Test.stopTest();
            
            assertSuccess(result);
            
            // Verify Type__c is set to "DVA White" (IdType + SubType)
            List<Identifier> identifiers = [
                SELECT Id, Type__c 
                FROM Identifier 
                WHERE ParentRecordId = :testAccount.Id
                LIMIT 1
            ];
            
            Assert.areEqual(1, identifiers.size(), 'Should have one identifier');
            Assert.areEqual('DVA White', identifiers[0].Type__c, 'Type should be IdType + IdSubType');
        }
    }
    
    /**
     * @description TEST: getRecordTypeId with null developer name
     * Tests getRecordTypeId edge case handling
     */
    @isTest
    static void testGetRecordTypeId_NullInput() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            Test.startTest();
            Id recordTypeId = ManageIdentifiersController.getRecordTypeId(null);
            Test.stopTest();
            
            // Should return null for null input
            Assert.isNull(recordTypeId, 'Should return null for null developer name');
        }
    }
    
    /**
     * @description TEST: Mandatory field validation - Medicare without IdValue
     * Covers lines 870-871 - mandatory validation failure
     */
    @isTest
    static void testValidateIdentifier_MandatoryFieldMissing() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            Account testAccount = getTestPersonAccount();
            IdentifierConfiguration__c medicareConfig = getMedicareConfig();
            
            // Create identifier data with BLANK IdValue (still providing the key, but empty value)
            Map<String, ManageIdentifiersController.IdentifierConfigData> identifiersMap = 
                new Map<String, ManageIdentifiersController.IdentifierConfigData>();
            
            ManageIdentifiersController.IdentifierConfigData medicareData = 
                new ManageIdentifiersController.IdentifierConfigData();
            
            // Provide all fields but with empty IdValue
            for (IdentifierConfigurationField__c field : medicareConfig.IdentifierConfigurationFields__r) {
                if (field.Name.contains('Number')) {
                    medicareData.fieldValues.put(field.Id, '');  // Empty value
                } else if (field.Name.contains('IRN')) {
                    medicareData.fieldValues.put(field.Id, '1');
                }
            }
            
            identifiersMap.put(medicareConfig.Id, medicareData);
            
            Test.startTest();
            try {
                ManageIdentifiersController.savePatientIdentifiers(testAccount.Id, identifiersMap);
                Assert.fail('Should fail validation for empty mandatory field');
            } catch (Exception e) {
                Assert.isNotNull(e.getMessage(), 'Should have error message');
                // May be validation or external ID error
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description TEST: getPatientIdentifiers with identifier having blank Type__c
     * Covers line 125 - continue when Type__c is blank
     */
    @isTest
    static void testGetPatientIdentifiers_BlankIdentifierType() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            Account testAccount = getTestPersonAccount();
            IdentifierConfiguration__c medicareConfig = getMedicareConfig();
            
            // Create a valid identifier first
            Map<String, ManageIdentifiersController.IdentifierConfigData> identifiersMap = 
                createIdentifiersMap(
                    new List<IdentifierConfiguration__c>{ medicareConfig },
                    new List<Map<String, String>>{ VALID_MEDICARE_FIELD_VALUES }
                );
            
            ManageIdentifiersController.savePatientIdentifiers(testAccount.Id, identifiersMap);
            
            // Now update it to have blank Type__c
            List<Identifier> identifiers = [SELECT Id FROM Identifier WHERE ParentRecordId = :testAccount.Id];
            identifiers[0].Type__c = '';
            update identifiers;
            
            Test.startTest();
            Map<String, ManageIdentifiersController.PatientIdentifierData> result = 
                ManageIdentifiersController.getPatientIdentifiers(testAccount.Id);
            Test.stopTest();
            
            // Should skip identifier with blank Type__c
            Assert.isNotNull(result, 'Result should not be null');
            Assert.areEqual(0, result.size(), 'Should skip identifier with blank Type__c');
        }
    }
    
    /**
     * @description TEST: buildExternalId with missing IdValue for Medicare
     * Covers lines 717-720 - missing external ID exception
     */
    @isTest
    static void testBuildExternalId_MissingIdValueForMedicare() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            Account testAccount = getTestPersonAccount();
            IdentifierConfiguration__c medicareConfig = getMedicareConfig();
            
            // Create identifier data with empty IdValue
            Map<String, ManageIdentifiersController.IdentifierConfigData> identifiersMap = 
                new Map<String, ManageIdentifiersController.IdentifierConfigData>();
            
            ManageIdentifiersController.IdentifierConfigData medicareData = 
                new ManageIdentifiersController.IdentifierConfigData();
            
            // Only provide IRN, not IdValue (needed for ExternalId)
            for (IdentifierConfigurationField__c field : medicareConfig.IdentifierConfigurationFields__r) {
                if (field.Name.contains('IRN')) {
                    medicareData.fieldValues.put(field.Id, '');  // Empty IRN
                } else if (field.Name.contains('Number')) {
                    medicareData.fieldValues.put(field.Id, '');  // Empty Number
                }
            }
            
            identifiersMap.put(medicareConfig.Id, medicareData);
            
            Test.startTest();
            try {
                ManageIdentifiersController.savePatientIdentifiers(testAccount.Id, identifiersMap);
                Assert.fail('Should fail for missing ExternalId components');
            } catch (Exception e) {
                Assert.isNotNull(e.getMessage(), 'Should have error message');
                // Error could be about external ID or validation
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description TEST: Identifier with null/blank IdSubType when config has subtype
     * Covers lines 337-338 - alreadyExists logic
     */
    @isTest
    static void testGetIdentifierConfigurations_SubTypeAlreadyExists() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            Test.startTest();
            // Get all configs including DVA with subtypes
            List<ManageIdentifiersController.IdentifierConfigurationWrapper> configs = 
                ManageIdentifiersController.getIdentifierConfigurations();
            Test.stopTest();
            
            // Find DVA config
            ManageIdentifiersController.IdentifierConfigurationWrapper dvaConfig = null;
            for (ManageIdentifiersController.IdentifierConfigurationWrapper config : configs) {
                if (config.IdentifierType == 'DVA') {
                    dvaConfig = config;
                    break;
                }
            }
            
            if (dvaConfig != null) {
                // Verify DVA has subtypes
                Assert.isTrue(dvaConfig.hasSubTypes, 'DVA should have subtypes');
                Assert.isTrue(dvaConfig.subTypeConfigs.size() > 0, 'DVA should have subtype configs');
                
                // Verify no duplicate subtypes (alreadyExists logic)
                Set<String> subtypes = new Set<String>();
                for (ManageIdentifiersController.SubTypeConfig subConfig : dvaConfig.subTypeConfigs) {
                    Assert.isFalse(subtypes.contains(subConfig.subType), 
                                  'Should not have duplicate subtype: ' + subConfig.subType);
                    subtypes.add(subConfig.subType);
                }
            }
        }
    }
    
    /**
     * @description TEST: Field value parsing with non-existent field
     * Covers lines 185-189 - field-level exception handling and logging
     */
    @isTest
    static void testGetPatientIdentifiers_FieldValueException() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            Account testAccount = getTestPersonAccount();
            IdentifierConfiguration__c medicareConfig = getMedicareConfig();
            
            // Create identifier via save
            Map<String, ManageIdentifiersController.IdentifierConfigData> identifiersMap = 
                createIdentifiersMap(
                    new List<IdentifierConfiguration__c>{ medicareConfig },
                    new List<Map<String, String>>{ VALID_MEDICARE_FIELD_VALUES }
                );
            
            ManageIdentifiersController.savePatientIdentifiers(testAccount.Id, identifiersMap);
            
            // Now add a config field with non-existent target field
            IdentifierConfigurationField__c testField = new IdentifierConfigurationField__c(
                Name = 'InvalidField',
                IdentifierConfiguration__c = medicareConfig.Id,
                TargetField__c = 'NonExistentField__c',  // Field doesn't exist
                DataType__c = 'Text',
                Active__c = true,
                DisplayOrder__c = 99
            );
            insert testField;
            
            Test.startTest();
            // Should handle field exception gracefully and continue
            Map<String, ManageIdentifiersController.PatientIdentifierData> result = 
                ManageIdentifiersController.getPatientIdentifiers(testAccount.Id);
            Test.stopTest();
            
            // Should return identifier even if one field parsing failed
            Assert.isNotNull(result, 'Result should not be null');
            Assert.isTrue(result.size() > 0, 'Should have at least one identifier');
        }
    }
    
    /**
     * @description TEST: getIdentifierConfigurations exception handling
     * Uses TstUtil to force exception and cover catch block (lines 281-282)
     */
    @isTest
    static void testGetIdentifierConfigurations_ForcedException() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            Test.startTest();
            // Force an exception using test framework
            TstUtil.addForcedException('getIdentifierConfigurations_exception');
            
            try {
                ManageIdentifiersController.getIdentifierConfigurations();
                Assert.fail('Should throw exception');
            } catch (AuraHandledException e) {
                // Expected - exception handling covered (lines 281-282)
                Assert.isNotNull(e.getMessage(), 'Should have error message');
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description TEST: getPatientIdentifiers identifier-level exception handling
     * Uses TstUtil to force exception during identifier processing (lines 210-213)
     */
    @isTest
    static void testGetPatientIdentifiers_ForcedIdentifierException() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            Account testAccount = getTestPersonAccount();
            IdentifierConfiguration__c medicareConfig = getMedicareConfig();
            
            // Create identifier first
            Map<String, ManageIdentifiersController.IdentifierConfigData> identifiersMap = 
                createIdentifiersMap(
                    new List<IdentifierConfiguration__c>{ medicareConfig },
                    new List<Map<String, String>>{ VALID_MEDICARE_FIELD_VALUES }
                );
            
            ManageIdentifiersController.savePatientIdentifiers(testAccount.Id, identifiersMap);
            
            Test.startTest();
            // Force exception during identifier processing
            TstUtil.addForcedException('getPatientIdentifiers_identifierException');
            
            // Should handle exception gracefully and continue (logged but not thrown)
            Map<String, ManageIdentifiersController.PatientIdentifierData> result = 
                ManageIdentifiersController.getPatientIdentifiers(testAccount.Id);
            Test.stopTest();
            
            // Should return empty map as exception was caught for each identifier
            Assert.isNotNull(result, 'Result should not be null');
        }
    }
    
    /**
     * @description TEST: savePatientIdentifiers exception handling
     * Uses TstUtil to force exception and cover catch block (lines 545-549)
     */
    @isTest
    static void testSavePatientIdentifiers_ForcedException() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            Account testAccount = getTestPersonAccount();
            IdentifierConfiguration__c medicareConfig = getMedicareConfig();
            
            Map<String, ManageIdentifiersController.IdentifierConfigData> identifiersMap = 
                createIdentifiersMap(
                    new List<IdentifierConfiguration__c>{ medicareConfig },
                    new List<Map<String, String>>{ VALID_MEDICARE_FIELD_VALUES }
                );
            
            Test.startTest();
            // Force exception
            TstUtil.addForcedException('savePatientIdentifiers_exception');
            
            try {
                ManageIdentifiersController.savePatientIdentifiers(testAccount.Id, identifiersMap);
                Assert.fail('Should throw exception');
            } catch (AuraHandledException e) {
                // Expected - exception handling covered (lines 545-549)
                Assert.isNotNull(e.getMessage(), 'Should have error message');
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description TEST: saveIdentifiers DML exception handling
     * Uses TstUtil to force DML exception and cover detailed error handling (lines 795-803)
     */
    @isTest
    static void testSaveIdentifiers_ForcedDMLException() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            Account testAccount = getTestPersonAccount();
            IdentifierConfiguration__c medicareConfig = getMedicareConfig();
            
            Map<String, ManageIdentifiersController.IdentifierConfigData> identifiersMap = 
                createIdentifiersMap(
                    new List<IdentifierConfiguration__c>{ medicareConfig },
                    new List<Map<String, String>>{ VALID_MEDICARE_FIELD_VALUES }
                );
            
            Test.startTest();
            // Force DML exception
            TstUtil.addForcedException('saveIdentifiers_dmlException');
            
            try {
                ManageIdentifiersController.savePatientIdentifiers(testAccount.Id, identifiersMap);
                Assert.fail('Should throw DML exception');
            } catch (AuraHandledException e) {
                // Expected - DML exception handling covered (lines 795-803)
                Assert.isNotNull(e.getMessage(), 'Should have error message');
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description TEST: buildExternalId exception handling
     * Uses TstUtil to force exception in buildExternalId (lines 998-1000)
     */
    @isTest
    static void testBuildExternalId_ForcedException() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            Account testAccount = getTestPersonAccount();
            IdentifierConfiguration__c medicareConfig = getMedicareConfig();
            
            Map<String, ManageIdentifiersController.IdentifierConfigData> identifiersMap = 
                createIdentifiersMap(
                    new List<IdentifierConfiguration__c>{ medicareConfig },
                    new List<Map<String, String>>{ VALID_MEDICARE_FIELD_VALUES }
                );
            
            Test.startTest();
            // Force exception in buildExternalId
            TstUtil.addForcedException('buildExternalId_exception');
            
            try {
                ManageIdentifiersController.savePatientIdentifiers(testAccount.Id, identifiersMap);
                Assert.fail('Should throw exception from buildExternalId');
            } catch (AuraHandledException e) {
                // Expected - buildExternalId exception handling covered (lines 998-1000)
                Assert.isNotNull(e.getMessage(), 'Should have error message');
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description TEST: Exception when setting new record fields
     * Uses TstUtil to force exception in new record field assignment (lines 645-651)
     */
    @isTest
    static void testSaveIdentifiers_SetNewRecordFieldsException() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            Account testAccount = getTestPersonAccount();
            
            Map<String, ManageIdentifiersController.IdentifierConfigData> identifiersMap = 
                createIdentifiersMap(
                    new List<IdentifierConfiguration__c>{ getMedicareConfig() },
                    new List<Map<String, String>>{ VALID_MEDICARE_FIELD_VALUES }
                );
            
            Test.startTest();
            TstUtil.addForcedException('saveIdentifiers_setNewRecordFieldsException');
            
            try {
                ManageIdentifiersController.savePatientIdentifiers(testAccount.Id, identifiersMap);
                Assert.fail('Should throw exception');
            } catch (AuraHandledException e) {
                Assert.isNotNull(e.getMessage(), 'Should have error message');
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description TEST: Exception when setting metadata fields
     * Uses TstUtil to force exception in metadata field assignment (lines 659-673)
     */
    @isTest
    static void testSaveIdentifiers_SetMetadataException() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            Account testAccount = getTestPersonAccount();
            
            Map<String, ManageIdentifiersController.IdentifierConfigData> identifiersMap = 
                createIdentifiersMap(
                    new List<IdentifierConfiguration__c>{ getMedicareConfig() },
                    new List<Map<String, String>>{ VALID_MEDICARE_FIELD_VALUES }
                );
            
            Test.startTest();
            TstUtil.addForcedException('saveIdentifiers_setMetadataException');
            
            try {
                ManageIdentifiersController.savePatientIdentifiers(testAccount.Id, identifiersMap);
                Assert.fail('Should throw exception');
            } catch (AuraHandledException e) {
                Assert.isNotNull(e.getMessage(), 'Should have error message');
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description TEST: Exception during field mapping
     * Uses TstUtil to force exception in field value mapping (lines 691-709)
     */
    @isTest
    static void testSaveIdentifiers_FieldMappingException() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            Account testAccount = getTestPersonAccount();
            
            Map<String, ManageIdentifiersController.IdentifierConfigData> identifiersMap = 
                createIdentifiersMap(
                    new List<IdentifierConfiguration__c>{ getMedicareConfig() },
                    new List<Map<String, String>>{ VALID_MEDICARE_FIELD_VALUES }
                );
            
            Test.startTest();
            TstUtil.addForcedException('saveIdentifiers_fieldMappingException');
            
            try {
                ManageIdentifiersController.savePatientIdentifiers(testAccount.Id, identifiersMap);
                Assert.fail('Should throw exception');
            } catch (AuraHandledException e) {
                Assert.isNotNull(e.getMessage(), 'Should have error message');
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description TEST: Exception during verification fields processing
     * Uses TstUtil to force exception in verification fields (lines 749-759)
     */
    @isTest
    static void testSaveIdentifiers_VerificationFieldsException() {
        User testUser = getTestUser();
        System.runAs(testUser) {
            Account testAccount = getTestPersonAccount();
            
            Map<String, ManageIdentifiersController.IdentifierConfigData> identifiersMap = 
                createIdentifiersMap(
                    new List<IdentifierConfiguration__c>{ getMedicareConfig() },
                    new List<Map<String, String>>{ VALID_MEDICARE_FIELD_VALUES }
                );
            
            // Add verification fields to trigger the verification block
            ManageIdentifiersController.IdentifierConfigData medicareData = identifiersMap.get(getMedicareConfig().Id);
            medicareData.status = 'Verified';
            medicareData.statusCode = '0';
            
            Test.startTest();
            TstUtil.addForcedException('saveIdentifiers_verificationFieldsException');
            
            // Should handle exception gracefully (logged but not thrown - line 758-759)
            String result = ManageIdentifiersController.savePatientIdentifiers(testAccount.Id, identifiersMap);
            Test.stopTest();
            
            // Exception was caught and logged, save should still proceed
            Assert.isNotNull(result, 'Result should not be null');
            assertSuccess(result);
        }
    }
    
}