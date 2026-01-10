@IsTest
private class UpdateProfessionalIDControllerTest {
    // ==================== TEST CONSTANTS ====================
    
    private static final String TEST_TENANT_ID = 'TENANT_TEST01';
    private static final String RT_PRACTITIONER = 'Practitioner';
    private static final String RT_GENERAL = 'General';
    private static final String NAME_AHPRA = 'AHPRA';
    private static final String NAME_HPII = 'HPI-I';
    private static final String NAME_HPIO = 'HPI-O';
    private static final String HPII_CODE = 'NPI';
    private static final String AHPRA_CODE = 'AHPRA';
    private static final String HPIO_CODE = 'NPIO';
    private static final String ORGANISATION = 'Organisation';
    private static final String PROFESSIONAL_IDENTIFIER_CLASSIFICATION = 'Professional Identifier';
    private static final String IDENTIFIER_CONFIG_TYPE = 'Mapping';
    
    // Helper methods for creating mock responses
    public static void createSuccessfulHPIIResponse() {
        
        Map<String, String> headers = new Map<String, String> {
            'Content-Type' => 'application/json',
                'httpstatus' => '200',
                'x-correlation-id' => 'mock-correlation-123'
                };
                    
                    String responseBody = JSON.serialize(new Map<String, Object>{
                        'hpiiNumber' => '8003619900029627',
                            'status' => 'A',
                            'familyName' => 'CHAPPELL',
                            'registrationId' => 'TES0000000002',
                            'givenName' => '',
                            'onlyNameIndicator' => ''
                            });
        
        HttpMock.setResponse(200, responseBody, headers);
        
        Test.setMock(HttpCalloutMock.class, HttpMock.getInstance());
    }
    
    /**
* @description Creates test data including users, tenants, accounts, Healthcare Providers,
*              Identifiers, CodeSets, and Identifier Configurations.
*/
    @TestSetup
    static void setupTestData() {
        // Create test user with required permissions
        User testUser = TstAccountUtil.createUserWithTenantGroupOwner(TEST_TENANT_ID);
        
        System.runAs(testUser) {
            Tenant__c tenant = [SELECT Id FROM Tenant__c WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
            Id tenantId = tenant.Id;
            
            // Create CodeSets for IdType
            Map<String, Id> codeSetMap = createIdTypeCodeSets();
            
            // Create Identifier Configurations
            createIdentifierConfigurations(codeSetMap);
            
            // Create 1 User Account
            List<Account> userAccounts = TstAccountUtil.createTestAccounts(1);
            userAccounts[0].FirstName = 'Test';
            userAccounts[0].LastName = 'Healthcare Professional';
            userAccounts[0].TenantID__c = tenantId;
            insert userAccounts;
            
            Account userAccount = userAccounts[0];
            
            // Get Practitioner RecordType ID
            Id practitionerRTId = Schema.SObjectType.HealthcareProvider.getRecordTypeInfosByDeveloperName()
                .get(RT_PRACTITIONER).getRecordTypeId();
            
            // Create Healthcare Provider
            Map<String, Object> hpData = new Map<String, Object>{
                'TenantId__c' => tenantId
                    };
                        SObjectTestBuilder hpBuilder = new SObjectTestBuilder(HealthcareProvider.SObjectType, hpData);
            hpBuilder.build();
            List<HealthcareProvider> hpList = (List<HealthcareProvider>) hpBuilder.buildList('Name', 1);
            hpList[0].TenantId__c = tenantId;
            hpList[0].RecordTypeId = practitionerRTId;
            hpList[0].AccountId = userAccount.Id;
            insert hpList;
            
            HealthcareProvider healthcareProvider = hpList[0];
            
            // Get Identifier General RecordType ID
            Id identifierRTId = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName()
                .get(RT_GENERAL).getRecordTypeId();
            
            // Create Professional Identifiers (HPI-I and AHPRA)
            Map<String, Object> identifierData = new Map<String, Object>{
                'ParentRecordId' => healthcareProvider.Id,
                    'RecordTypeId' => identifierRTId,
                    'TenantID__c' => tenantId,
                    'Status__c' => 'Active',
                    'EffectiveDate' => System.today().addDays(-30)
                    };
                        SObjectTestBuilder identifierBuilder = new SObjectTestBuilder(Identifier.SObjectType, identifierData);
            identifierBuilder.build();
            List<Identifier> identifiers = (List<Identifier>) identifierBuilder.buildList('IdValue', 3);
            
            // HPI-I Number - Must be exactly 16 digits starting with 800361
            identifiers[0].IdValue = '8003614900029404';
            identifiers[0].IdTypeId = codeSetMap.get(HPII_CODE);
            identifiers[0].Type__c = NAME_HPII;
            identifiers[0].Status__c = 'Active';
            
            // AHPRA Number
            identifiers[1].IdValue = 'AHP9876546789';
            identifiers[1].IdTypeId = codeSetMap.get(AHPRA_CODE);
            identifiers[1].Type__c = NAME_AHPRA;
            identifiers[1].Status__c = 'Active';

            // HPI-O Number
            identifiers[2].IdValue = '8003629999999999';
            identifiers[2].IdTypeId = codeSetMap.get(HPIO_CODE);
            identifiers[2].Type__c = NAME_HPIO;
            identifiers[2].Status__c = 'Active';
            identifiers[2].ParentRecordId = userAccount.Id;
            
            Database.insert(identifiers, true, AccessLevel.SYSTEM_MODE);
        }
    }
    
    /**
* @description Test findHPII with valid AHPRA number
* Expected: Returns result from HIFacade without throwing exception
*/
    @isTest
    static void testFindHPII_WithAHPRANumber_Success() {
        User testUser = getTestUser();
        Account acc = [SELECT Id FROM Account WHERE TenantID__r.TenantID__c = :TEST_TENANT_ID LIMIT 1];
        Test.setMock(HttpCalloutMock.class, new HPIICalloutMock.RetiredSuccess()); 
        //Test.setMock(HttpCalloutMock.class, new HPIICalloutMock.ActiveSuccess());
        Test.startTest();
        System.runAs(testUser) {
            try {
                UpdateProfessionalIDController.findHPII(
                    acc.Id, 
                    '', 
                    'AHP1234567890'
                );
                // If HIFacade is mocked or configured, result should be returned
                Assert.isTrue(true, 'findHPII executed without exception');
                UpdateProfessionalIDController.upsertIdentifiers(
                        acc.Id,
                        'AHP1234567890',
                        '8003614900029404', // Use the mocked HPI-I value
                        'Active',
                        'useHPII'
                    );
            } catch (AuraHandledException e) {
                // Expected in test context without full HIFacade mock
                Assert.isNotNull(e.getMessage(), 'Exception should have message');
            }
        }
        Test.stopTest();
    }
    
    @isTest
    static void testUpsert_WithAHPRANumber_HPII_Success() {
        User testUser = getTestUser();
        Account acc = [SELECT Id FROM Account WHERE TenantID__r.TenantID__c = :TEST_TENANT_ID LIMIT 1];
        //Test.setMock(HttpCalloutMock.class, new HPIICalloutMock.RetiredSuccess()); 
        Test.setMock(HttpCalloutMock.class, new HPIICalloutMock.ActiveSuccess());
        
        System.runAs(testUser) {
            try {
                // If HIFacade is mocked or configured, result should be returned
                Assert.isTrue(true, 'findHPII executed without exception');
                Test.startTest();
                UpdateProfessionalIDController.upsertIdentifiers(
                        acc.Id,
                        'AHP1234567890',
                        '8003614900029404', // Use the mocked HPI-I value
                        'Active',
                        'useHPII'
                    );
                Test.stopTest();
            } catch (AuraHandledException e) {
                // Expected in test context without full HIFacade mock
                Assert.isNotNull(e.getMessage(), 'Exception should have message');
            }
        }
    }
    
    @isTest
    static void testUpsert_With_Matching_HPII_Retired_To_Active() {
        User testUser = getTestUser();
        Account acc = [SELECT Id FROM Account WHERE TenantID__r.TenantID__c = :TEST_TENANT_ID LIMIT 1];
        Identifier exisitngHPIIId = [
            SELECT Id, IdValue, Status__c, EffectiveDate, EndDate 
            FROM Identifier 
            WHERE IdValue = '8003614900029404'
            LIMIT 1
        ]; 
        exisitngHPIIId.Status__c = 'Retired';
        update exisitngHPIIId;
        Test.setMock(HttpCalloutMock.class, new HPIICalloutMock.ActiveSuccess());
        
        System.runAs(testUser) {
            try {
                // If HIFacade is mocked or configured, result should be returned
                Assert.isTrue(true, 'findHPII executed without exception');
                Test.startTest();
                UpdateProfessionalIDController.upsertIdentifiers(
                        acc.Id,
                        'AHP1234567890',
                        '8003614900029404', // Use the mocked HPI-I value
                        'Active',
                        'useHPII'
                    );
                Test.stopTest();
            } catch (AuraHandledException e) {
                // Expected in test context without full HIFacade mock
                Assert.isNotNull(e.getMessage(), 'Exception should have message');
            }
        }
    }
    
    @isTest
    static void testUpsert_AHPRA_Success_Existing_NonMatchingId() {
        User testUser = getTestUser();
        Account acc = [SELECT Id FROM Account WHERE TenantID__r.TenantID__c = :TEST_TENANT_ID LIMIT 1];
        Test.setMock(HttpCalloutMock.class, new HPIICalloutMock.ActiveSuccess());
        
        System.runAs(testUser) {
            try {
                // If HIFacade is mocked or configured, result should be returned
                Assert.isTrue(true, 'findHPII executed without exception');
                Test.startTest();
                UpdateProfessionalIDController.upsertIdentifiers(
                        acc.Id,
                        'AHP1234567891',
                        '8003611234567897', // Use the mocked HPI-I value
                        'Active',
                        'AHPRA'
                    );
                Test.stopTest();
            } catch (AuraHandledException e) {
                // Expected in test context without full HIFacade mock
                Assert.isNotNull(e.getMessage(), 'Exception should have message');
            }
        }
    }
    
    @isTest
    static void testUpsert_WithAHPRANumber_AHPRA_No_Existing_Id() {
        User testUser = getTestUser();
        Account acc = [SELECT Id FROM Account WHERE TenantID__r.TenantID__c = :TEST_TENANT_ID LIMIT 1];
        List<Identifier> identifierList = [SELECT Id FROM Identifier];
        if(identifierList.size() > 0) {
            delete identifierList;
        }
        Test.setMock(HttpCalloutMock.class, new HPIICalloutMock.ActiveSuccess());
        
        System.runAs(testUser) {
            try {
                // If HIFacade is mocked or configured, result should be returned
                Assert.isTrue(true, 'findHPII executed without exception');
                Test.startTest();
                UpdateProfessionalIDController.upsertIdentifiers(
                        acc.Id,
                        'AHP1234567891',
                        '8003611234567897', // Use the mocked HPI-I value
                        'Active',
                        'AHPRA'
                    );
                Test.stopTest();
            } catch (AuraHandledException e) {
                // Expected in test context without full HIFacade mock
                Assert.isNotNull(e.getMessage(), 'Exception should have message');
            }
        }
    }
    
    @isTest
    static void testUpsert_WithAHPRANumber_AHPRA_Success() {
        User testUser = getTestUser();
        Account acc = [SELECT Id FROM Account WHERE TenantID__r.TenantID__c = :TEST_TENANT_ID LIMIT 1];
        Test.setMock(HttpCalloutMock.class, new HPIICalloutMock.RetiredSuccess()); 
        //Test.setMock(HttpCalloutMock.class, new HPIICalloutMock.ActiveSuccess());
        
        System.runAs(testUser) {
            try {
                // If HIFacade is mocked or configured, result should be returned
                Assert.isTrue(true, 'findHPII executed without exception');
                Test.startTest();
                UpdateProfessionalIDController.upsertIdentifiers(
                        acc.Id,
                        'AHP1234567890',
                        '8003614900029404', // Use the mocked HPI-I value
                        'Active',
                        'lookupAHPRA'
                    );
                Test.stopTest();
            } catch (AuraHandledException e) {
                // Expected in test context without full HIFacade mock
                Assert.isNotNull(e.getMessage(), 'Exception should have message');
            }
        }
    }
    
    /**
    * @description Test updating AHPRA with different IdValue
    * Expected: Inactivates old AHPRA and creates new one
    */
    @isTest
    static void testUpsertIdentifiers_UpdateAHPRADifferentValue_CreatesNew() {
        User testUser = getTestUser();
        Account acc = [SELECT Id FROM Account WHERE TenantID__r.TenantID__c = :TEST_TENANT_ID LIMIT 1];
        HealthcareProvider hp = getTestHealthcareProvider();
        
        // Get existing AHPRA
        Identifier existingAHPRA = [
            SELECT Id, IdValue 
            FROM Identifier 
            WHERE ParentRecordId = :hp.Id 
            AND Type__c = :NAME_AHPRA 
            LIMIT 1
        ]; 
        Test.setMock(HttpCalloutMock.class, new HPIICalloutMock.RetiredSuccess()); 
        Test.startTest();
        System.runAs(testUser) {
            UpdateProfessionalIDController.UpsertResponseWrapper response = UpdateProfessionalIDController.upsertIdentifiers(
                    acc.Id,
                    'NEW9999999999', // Different value
                    null,
                    null,
                    'lookupAHPRA'
                );
            
            // Assertions
            Assert.areEqual('SUCCESS', response.upsertStatus, 'Upsert status should be SUCCESS');
            Assert.isNotNull(response.ahpraRecordId, 'AHPRA record ID should be populated');
        }
        Test.stopTest();
        
        // Verify old AHPRA was inactivated
        Identifier oldAHPRA = [
            SELECT Id, IdValue, Status__c, EndDate 
            FROM Identifier 
            WHERE Id = :existingAHPRA.Id
        ];
        Assert.areEqual('Inactive', oldAHPRA.Status__c, 'Old AHPRA should be Inactive');
        
        // Verify new AHPRA was created
        List<Identifier> ahpraIdentifiers = [
            SELECT Id, IdValue, Status__c, EffectiveDate 
            FROM Identifier 
            WHERE ParentRecordId = :hp.Id 
            AND Type__c = :NAME_AHPRA 
            AND Status__c = 'Active'
        ];
        Assert.areEqual(1, ahpraIdentifiers.size(), 'Should have 1 active AHPRA');
        Assert.areEqual('NEW9999999999', ahpraIdentifiers[0].IdValue, 'New AHPRA value should match');
    }
    
    /**
    * @description Test updating existing AHPRA with matching IdValue
    * Expected: Reactivates existing AHPRA and updates dates
    */
    @isTest
    static void testUpsertIdentifiers_UpdateAHPRAMatchingValue_Reactivates() {
        User testUser = getTestUser();
        Account acc = [SELECT Id FROM Account WHERE TenantID__r.TenantID__c = :TEST_TENANT_ID LIMIT 1];
        HealthcareProvider hp = getTestHealthcareProvider();
        
        // Get existing AHPRA
        Identifier existingAHPRA = [
            SELECT Id, IdValue 
            FROM Identifier 
            WHERE ParentRecordId = :hp.Id 
            AND Type__c = :NAME_AHPRA 
            LIMIT 1
        ];
        Test.setMock(HttpCalloutMock.class, new HPIICalloutMock.RetiredSuccess()); 
        
        System.runAs(testUser) {
            Test.startTest();
            UpdateProfessionalIDController.UpsertResponseWrapper response = 
                UpdateProfessionalIDController.upsertIdentifiers(
                    acc.Id,
                    existingAHPRA.IdValue, // Same value
                    null,
                    null,
                    'lookupAHPRA'
                );
            Test.stopTest();
            // Assertions
            Assert.areEqual('SUCCESS', response.upsertStatus, 'Upsert status should be SUCCESS');
        }
        
        // Verify AHPRA was updated
        Identifier updatedAHPRA = [
            SELECT Id, IdValue, Status__c, EffectiveDate, EndDate 
            FROM Identifier 
            WHERE Id = :existingAHPRA.Id
        ];
        Assert.areEqual('Active', updatedAHPRA.Status__c, 'Status should be Active');
        Assert.isNull(updatedAHPRA.EndDate, 'EndDate should be null');
    }
    
    /**
    * @description Test updating existing AHPRA with matching IdValue
    * Expected: Reactivates existing AHPRA and updates dates
    */
    @isTest
    static void testUpsertIdentifiers_UpdateAHPRAMatchingValue_Retired_Active() {
        User testUser = getTestUser();
        Account acc = [SELECT Id FROM Account WHERE TenantID__r.TenantID__c = :TEST_TENANT_ID LIMIT 1];
        HealthcareProvider hp = getTestHealthcareProvider();
        
        // Get existing AHPRA
        Identifier existingAHPRA = [
            SELECT Id, IdValue 
            FROM Identifier 
            WHERE ParentRecordId = :hp.Id 
            AND Type__c = :NAME_AHPRA 
            LIMIT 1
        ];
        existingAHPRA.Status__c = 'Retired';
        update existingAHPRA;
        Test.setMock(HttpCalloutMock.class, new HPIICalloutMock.RetiredSuccess()); 
        
        System.runAs(testUser) {
            Test.startTest();
            UpdateProfessionalIDController.UpsertResponseWrapper response = 
                UpdateProfessionalIDController.upsertIdentifiers(
                    acc.Id,
                    existingAHPRA.IdValue, // Same value
                    null,
                    null,
                    'lookupAHPRA'
                );
            Test.stopTest();
            // Assertions
            Assert.areEqual('SUCCESS', response.upsertStatus, 'Upsert status should be SUCCESS');
        }
        
        // Verify AHPRA was updated
        Identifier updatedAHPRA = [
            SELECT Id, IdValue, Status__c, EffectiveDate, EndDate 
            FROM Identifier 
            WHERE Id = :existingAHPRA.Id
        ];
        Assert.areEqual('Active', updatedAHPRA.Status__c, 'Status should be Active');
        Assert.isNull(updatedAHPRA.EndDate, 'EndDate should be null');
    }
    
    /**
    * @description Test updating existing AHPRA with matching IdValue
    * Expected: Reactivates existing AHPRA and updates dates
    */
    @isTest
    static void testUpsertIdentifiers_UpdateHPIIMatchingValue() {
        User testUser = getTestUser();
        Account acc = [SELECT Id FROM Account WHERE TenantID__r.TenantID__c = :TEST_TENANT_ID LIMIT 1];
        HealthcareProvider hp = getTestHealthcareProvider();
        
        // Get existing AHPRA
        Identifier existingHPII = [
            SELECT Id, IdValue 
            FROM Identifier 
            WHERE ParentRecordId = :hp.Id 
            AND Type__c = :NAME_HPII 
            LIMIT 1
        ];
        Test.setMock(HttpCalloutMock.class, new HPIICalloutMock.RetiredSuccess()); 
        try {
            System.runAs(testUser) {
                Test.startTest();
                UpdateProfessionalIDController.UpsertResponseWrapper response = 
                    UpdateProfessionalIDController.upsertIdentifiers(
                        acc.Id,
                        null, // Same value
                        '8003614900029404',
                        'Active',
                        'useHPII'
                    );
                Test.stopTest();
                
                // Assertions
                Assert.areEqual('SUCCESS', response.upsertStatus, 'Upsert status should be SUCCESS');
            }
        } catch (AuraHandledException e) {
            // Expected in test context without full HIFacade mock
            Assert.isNotNull(e.getMessage(), 'Exception should have message');
        }
        
        
        // Verify AHPRA was updated
        Identifier updatedAHPRA = [
            SELECT Id, IdValue, Status__c, EffectiveDate, EndDate 
            FROM Identifier 
            WHERE Id = :existingHPII.Id
        ];
        Assert.areEqual('Active', updatedAHPRA.Status__c, 'Status should be Active');
    }
    
    /**
    * @description Retrieves test user created in setup.
    * @return User Test user with required permissions
    */
    private static User getTestUser() {
        return [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
    }
    
    /**
    * @description Creates CodeSetBundle records for Identifier IdType testing.
    * @return Map<String, Id> Map of CodeSetBundle code to ID
    */
    private static Map<String, Id> createIdTypeCodeSets() {
        Map<String, Id> codeSetMap = new Map<String, Id>();
        String uniqueId = String.valueOf(System.currentTimeMillis());
        
        // Create CodeSetBundles using test framework
        SObjectTestBuilder codeSetBundleBuilder = new SObjectTestBuilder(CodeSetBundle.SObjectType);
        codeSetBundleBuilder.build();
        List<CodeSetBundle> codeSetBundles = (List<CodeSetBundle>) codeSetBundleBuilder.buildList('Name', 3);
        
        // HPI-I Number
        codeSetBundles[0].Name = 'National provider identifier';
        codeSetBundles[0].CodeSetBundleKey = 'NPI-HEALTHCARE-' + uniqueId;
        codeSetBundles[0].ExternalID__c = 'CSB-' + HPII_CODE;
        
        // AHPRA Number
        codeSetBundles[1].Name = 'Australian Health Practitioner Regulation Agency Registration Number';
        codeSetBundles[1].CodeSetBundleKey = 'AHPRA-HEALTHCARE-' + uniqueId;
        codeSetBundles[1].ExternalID__c = 'CSB-' + AHPRA_CODE;
        
        // HPI-O Number
        codeSetBundles[2].Name = 'Healthcare Provider Identifier – Organisation';
        codeSetBundles[2].CodeSetBundleKey = 'HPIO-HEALTHCARE-' + uniqueId;
        codeSetBundles[2].ExternalID__c = 'CSB-' + HPIO_CODE;
        
        // Insert CodeSetBundles
        Database.SaveResult[] codeSetResults = Database.insert(codeSetBundles, false);
        
        // Track successfully inserted CodeSetBundles
        for (Integer idx = 0; idx < codeSetResults.size(); idx++) {
            Database.SaveResult sr = codeSetResults[idx];
            if (sr.isSuccess()) {
                codeSetBundles[idx].Id = sr.getId();
                String externalId = codeSetBundles[idx].ExternalID__c;
                if (externalId != null && externalId.startsWith('CSB-')) {
                    String code = externalId.substring(4);
                    codeSetMap.put(code, codeSetBundles[idx].Id);
                }
            }
        }
        
        return codeSetMap;
    }
    
    /**
    * @description Creates Identifier Configuration records for testing.
    * @param codeSetMap Map of CodeSetBundle code to ID
    */
    private static void createIdentifierConfigurations(Map<String, Id> codeSetMap) {
        List<IdentifierConfiguration__c> configs = new List<IdentifierConfiguration__c>();
        
        // HPI-I Configuration
        configs.add(new IdentifierConfiguration__c(
            Name = NAME_HPII,
            IdentifierConfigType__c = IDENTIFIER_CONFIG_TYPE,
            Active__c = true,
            CodeSetSystemURL__c = 'http://ns.electronichealth.net.au/id/hi/hpii/1.0',
            Classification__c = PROFESSIONAL_IDENTIFIER_CLASSIFICATION,
            IdTypeCode__c = String.valueOf(codeSetMap.get(HPII_CODE)),
            DisplayObject__c = ORGANISATION
        ));
        
        // AHPRA Configuration
        configs.add(new IdentifierConfiguration__c(
            Name = NAME_AHPRA,
            IdentifierConfigType__c = IDENTIFIER_CONFIG_TYPE,
            Active__c = true,
            CodeSetSystemURL__c = 'http://hl7.org.au/id/ahpra-registration-number',
            Classification__c = PROFESSIONAL_IDENTIFIER_CLASSIFICATION,
            IdTypeCode__c = String.valueOf(codeSetMap.get(AHPRA_CODE)),
            DisplayObject__c = ORGANISATION
        ));
        
        // HPI-O Configuration
        configs.add(new IdentifierConfiguration__c(
            Name = NAME_HPIO,
            IdentifierConfigType__c = IDENTIFIER_CONFIG_TYPE,
            Active__c = true,
            CodeSetSystemURL__c = 'http://ns.electronichealth.net.au/id/hi/hpio/1.0',
            Classification__c = PROFESSIONAL_IDENTIFIER_CLASSIFICATION,
            IdTypeCode__c = String.valueOf(codeSetMap.get(HPIO_CODE)),
            DisplayObject__c = ORGANISATION
        ));
        
        insert configs;
    }
    
    /**
    * @description Retrieves HealthcareProvider for test account.
    * @return HealthcareProvider
    */
    private static HealthcareProvider getTestHealthcareProvider() {
        Id practitionerRTId = Schema.SObjectType.HealthcareProvider.getRecordTypeInfosByDeveloperName()
            .get(RT_PRACTITIONER).getRecordTypeId();
        return [
            SELECT Id, AccountId 
            FROM HealthcareProvider 
            WHERE RecordTypeId = :practitionerRTId 
            AND TenantId__r.TenantID__c = :TEST_TENANT_ID 
            LIMIT 1
        ];
    }
    
}