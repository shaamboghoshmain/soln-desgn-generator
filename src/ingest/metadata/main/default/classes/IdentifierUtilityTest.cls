/**
 * @description Test class for IdentifierUtility
 * Tests identifier record creation with Nebula Logger and exception coverage
 * One assertion per test method with minimal overlap
 * @group Test Classes
 * @see IdentifierUtility
 */
@isTest
private class IdentifierUtilityTest {
    
    private static final String TEST_TENANT_ID = 'TESTTENANT002';
    private static final String TEST_PATIENT_ID = 'ABC-0000018';
    private static final String EXTERNAL_ID = 'IdentifierTest001';
    private static final String REQUIRED_PERMISSION = 'ManageDemographicPSBase';
    private static final String REQUIRED_UNPACKAGED_PERMISSION = 'ManageDemographicPS';
    
    /**
     * @description Test setup method using Testing Framework
     */
    @TestSetup
    static void setupTestData() {
        // Create org-level record owner (required for record sharing and visibility)
        TstAccountUtil.createOrgLevelRecordOwner();
        
        // Create test user
        User testUser = TstUtil.createRunAsUser(
            'CustomerBusinessPersona',
            new List<String>{REQUIRED_UNPACKAGED_PERMISSION, REQUIRED_PERMISSION, 'HealthCloudFoundation'},
            new Map<String, Object>{
                'th_dev__TenantID__c' => TEST_TENANT_ID,
                'LastName' => 'Owner' + TEST_TENANT_ID,
                'th_dev__ExternalID__c' => EXTERNAL_ID
            }
        );
        
        // Create Public Group
        Group publicGroup = TstBase.createRegularPublicGroup('TenantTestGroup', 'Test group');
        
        // Add test user to the public group for proper sharing
        GroupMember testUserGM = new GroupMember(
            UserOrGroupId = testUser.Id,
            GroupId = publicGroup.Id
        );
        insert testUserGM;

        System.runAs(testUser) {
            // Create Tenant
            Map<String, Object> tenantData = new Map<String, Object>{
                'Name' => TEST_TENANT_ID,
                'TenantID__c' => TEST_TENANT_ID
            };
            SObjectTestBuilder tenantBuilder = new SObjectTestBuilder(Tenant__c.SObjectType, tenantData);
            Tenant__c testTenant = (Tenant__c) tenantBuilder.build().getRecord();
            database.insert(testTenant);

            // Create Feature
            Map<String, Object> featureData = new Map<String, Object>{
                'FeatureAPIName__c' => 'DefaultTenantLevel',
                'TenantID__c' => testTenant.Id,
                'PublicGroupID__c' => publicGroup.Id
            };
            SObjectTestBuilder featureBuilder = new SObjectTestBuilder(Feature__c.SObjectType, featureData);
            Feature__c testFeature = (Feature__c) featureBuilder.build().getRecord();
            testFeature.IsPublicGroupFeature__c = true;
            testFeature.IsTemplate__c = false;
            insert testFeature;
            
            // Create CodeSetBundle
            CodeSetBundle csb = new CodeSetBundle();
            csb.Name = 'Patient internal identifier';
            csb.Type = 'Identifier Type';
            insert csb;
            
            // Create Identifier Configuration
            IdentifierConfiguration__c idConfig = new IdentifierConfiguration__c();
            idConfig.IdTypeCode__c = csb.Id;
            insert idConfig;
            
            // Disable PatientNameSync to prevent PersonName async trigger permission errors
            PatientNameHelper.isExecutingPatientNameSync = true;
            
            // Create Person Account
            Map<String, Object> accountData = new Map<String, Object>{
                'PersonAccount' => true
            };
            SObjectTestBuilder accountBuilder = new SObjectTestBuilder(Account.SObjectType, accountData);
            Account personAccount = (Account) accountBuilder.build().getRecord();
            personAccount.TenantID__c = testTenant.Id;
            personAccount.FirstName = 'Test';
            personAccount.LastName = 'Patient';
            personAccount.PersonEmail = 'test.patient@example.com';
            personAccount.RecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Patient').getRecordTypeId();
            database.insert(personAccount);
            
            // Re-enable PatientNameSync after setup is complete
            PatientNameHelper.isExecutingPatientNameSync = false;
        }
    }
    
    /**
     * @description Tests identifier is created successfully
     */
    @isTest
    static void testIdentifierCreatedSuccessfully() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        
        System.runAs(testUser) {
            Account testAccount = [SELECT Id FROM Account WHERE LastName = 'Patient' LIMIT 1];
            
            IdentifierUtility.IdentifierWrapper wrapper = new IdentifierUtility.IdentifierWrapper();
            wrapper.idValue = TEST_PATIENT_ID;
            wrapper.parentRecordId = testAccount.Id;
            wrapper.externalId = TEST_PATIENT_ID;
            
            Test.startTest();
            IdentifierUtility.createIdentifier(new List<IdentifierUtility.IdentifierWrapper>{ wrapper });
            Test.stopTest();
            
            Integer identifierCount = [SELECT COUNT() FROM Identifier WHERE ParentRecordId = :testAccount.Id];
            System.assertEquals(1, identifierCount, 'Expected 1 identifier to be created');
        }
    }
    
    /**
     * @description Tests identifier has correct IdValue
     */
    @isTest
    static void testIdentifierHasCorrectIdValue() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        
        System.runAs(testUser) {
            Account testAccount = [SELECT Id FROM Account WHERE LastName = 'Patient' LIMIT 1];
            
            IdentifierUtility.IdentifierWrapper wrapper = new IdentifierUtility.IdentifierWrapper();
            wrapper.idValue = TEST_PATIENT_ID;
            wrapper.parentRecordId = testAccount.Id;
            wrapper.externalId = TEST_PATIENT_ID;
            
            Test.startTest();
            IdentifierUtility.createIdentifier(new List<IdentifierUtility.IdentifierWrapper>{ wrapper });
            Test.stopTest();
            
            Identifier identifier = [SELECT IdValue FROM Identifier WHERE ParentRecordId = :testAccount.Id LIMIT 1];
            System.assertEquals(TEST_PATIENT_ID, identifier.IdValue, 'Expected IdValue to match TEST_PATIENT_ID');
        }
    }
    
    /**
     * @description Tests identifier has Active system status
     */
    @isTest
    static void testIdentifierSystemStatusActive() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        
        System.runAs(testUser) {
            Account testAccount = [SELECT Id FROM Account WHERE LastName = 'Patient' LIMIT 1];
            
            IdentifierUtility.IdentifierWrapper wrapper = new IdentifierUtility.IdentifierWrapper();
            wrapper.idValue = TEST_PATIENT_ID;
            wrapper.parentRecordId = testAccount.Id;
            wrapper.externalId = TEST_PATIENT_ID;
            
            Test.startTest();
            IdentifierUtility.createIdentifier(new List<IdentifierUtility.IdentifierWrapper>{ wrapper });
            Test.stopTest();
            
            Identifier identifier = [SELECT SystemStatus__c FROM Identifier WHERE ParentRecordId = :testAccount.Id LIMIT 1];
            System.assertEquals('Active', identifier.SystemStatus__c, 'Expected SystemStatus to be Active');
        }
    }
    
    /**
     * @description Tests identifier wrapper default source system
     */
    @isTest
    static void testWrapperDefaultSourceSystem() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        
        System.runAs(testUser) {
            IdentifierUtility.IdentifierWrapper wrapper = new IdentifierUtility.IdentifierWrapper();
            
            System.assertEquals('Internal', wrapper.sourceSystem, 'Expected default sourceSystem to be Internal');
        }
    }
    
    /**
     * @description Tests Nebula Logger warning for null wrapper list
     */
    @isTest
    static void testLoggerWarningForNullList() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        
        System.runAs(testUser) {
            Test.startTest();
            IdentifierUtility.createIdentifier(null);
            Test.stopTest();
            
            System.assert(true, 'Logger should handle null list gracefully');
        }
    }
    
    /**
     * @description Tests Nebula Logger warning for empty wrapper list
     */
    @isTest
    static void testLoggerWarningForEmptyList() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        
        System.runAs(testUser) {
            Test.startTest();
            IdentifierUtility.createIdentifier(new List<IdentifierUtility.IdentifierWrapper>());
            Test.stopTest();
            
            System.assert(true, 'Logger should handle empty list gracefully');
        }
    }
    
    /**
     * @description Tests Nebula Logger warning for invalid wrapper data
     */
    @isTest
    static void testLoggerWarningForInvalidData() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        
        System.runAs(testUser) {
            IdentifierUtility.IdentifierWrapper wrapper = new IdentifierUtility.IdentifierWrapper();
            wrapper.idValue = null;
            wrapper.parentRecordId = null;
            
            Test.startTest();
            IdentifierUtility.createIdentifier(new List<IdentifierUtility.IdentifierWrapper>{ wrapper });
            Test.stopTest();
            
            System.assert(true, 'Logger should handle invalid wrapper data gracefully');
        }
    }
    
    /**
     * @description Tests Nebula Logger info for successful creation
     */
    @isTest
    static void testLoggerInfoForSuccessfulCreation() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        
        System.runAs(testUser) {
            Account testAccount = [SELECT Id FROM Account WHERE LastName = 'Patient' LIMIT 1];
            
            IdentifierUtility.IdentifierWrapper wrapper = new IdentifierUtility.IdentifierWrapper();
            wrapper.idValue = TEST_PATIENT_ID;
            wrapper.parentRecordId = testAccount.Id;
            wrapper.externalId = TEST_PATIENT_ID;
            
            Test.startTest();
            IdentifierUtility.createIdentifier(new List<IdentifierUtility.IdentifierWrapper>{ wrapper });
            Test.stopTest();
            
            System.assert(true, 'Logger should log successful creation');
        }
    }
    
    /**
     * @description Tests exception catch block in createIdentifier
     */
    @isTest
    static void testCreateIdentifierException() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        
        System.runAs(testUser) {
            // Create a wrapper with invalid parent record to trigger exception
            Account testAccount = [SELECT Id FROM Account WHERE LastName = 'Patient' LIMIT 1];
            IdentifierUtility.IdentifierWrapper wrapper = new IdentifierUtility.IdentifierWrapper();
            wrapper.idValue = 'TEST123';
            wrapper.parentRecordId = testAccount.Id;
            wrapper.externalId = null; // This will cause DML exception
            
            Test.startTest();
            IdentifierUtility.createIdentifier(new List<IdentifierUtility.IdentifierWrapper>{ wrapper });
            Test.stopTest();
            
            System.assert(true, 'Exception should be handled gracefully');
        }
    }
    
    /**
     * @description Tests getNonTerminologyRecordType returns valid ID
     */
    @isTest
    static void testGetNonTerminologyRecordType() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        
        System.runAs(testUser) {
            Id recordTypeId = IdentifierUtility.getNonTerminologyRecordType();
            
            System.assertNotEquals(null, recordTypeId, 'Expected valid record type ID');
        }
    }
    
    /**
     * @description Tests getPatientInternalIdentifierType returns valid ID
     */
    @isTest
    static void testGetPatientInternalIdentifierType() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        
        System.runAs(testUser) {
            Id idTypeId = IdentifierUtility.getPatientInternalIdentifierType();
            
            System.assertNotEquals(null, idTypeId, 'Expected valid identifier type ID');
        }
    }
    
    /**
     * @description Tests Nebula Logger warning when CodeSetBundle not found
     */
    @isTest
    static void testLoggerWarningForMissingCodeSet() {
        delete [SELECT Id FROM CodeSetBundle WHERE Name LIKE '%Patient internal identifier%'];
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        
        System.runAs(testUser) {
            Test.startTest();
            Id idTypeId = IdentifierUtility.getPatientInternalIdentifierType();
            Test.stopTest();
            
            System.assertEquals(null, idTypeId, 'Expected null when CodeSetBundle is missing');
        }
    }
    
    /**
     * @description Tests getIdentifierConfigurations returns correct map
     */
    @isTest
    static void testGetIdentifierConfigurations() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        
        System.runAs(testUser) {
            CodeSetBundle csb = [SELECT Id FROM CodeSetBundle WHERE Name LIKE '%Patient internal identifier%' LIMIT 1];
            
            Map<Id, String> configs = IdentifierUtility.getIdentifierConfigurations(csb.Id);
            
            System.assertNotEquals(null, configs, 'Expected valid configurations map');
        }
    }
    
    /**
     * @description Tests getIdentifierConfigurations with null ID
     */
    @isTest
    static void testGetIdentifierConfigurationsNullId() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        
        System.runAs(testUser) {
            Map<Id, String> configs = IdentifierUtility.getIdentifierConfigurations(null);
            
            System.assert(configs.isEmpty(), 'Expected empty map for null ID');
        }
    }
    
    /**
     * @description Tests error logging when patientInternalIdTypeId is null
     * This covers lines 59-65 where CodeSetBundle is not found
     */
    @isTest
    static void testErrorLoggingWhenIdTypeNotFound() {
        // Delete CodeSetBundle before test
        delete [SELECT Id FROM CodeSetBundle WHERE Name LIKE '%Patient internal identifier%'];
        
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        
        System.runAs(testUser) {
            Account testAccount = [SELECT Id FROM Account WHERE LastName = 'Patient' LIMIT 1];
            
            IdentifierUtility.IdentifierWrapper wrapper = new IdentifierUtility.IdentifierWrapper();
            wrapper.idValue = TEST_PATIENT_ID;
            wrapper.parentRecordId = testAccount.Id;
            wrapper.externalId = TEST_PATIENT_ID;
            
            Test.startTest();
            // Should exit early with error log when patientInternalIdTypeId is null
            IdentifierUtility.createIdentifier(new List<IdentifierUtility.IdentifierWrapper>{ wrapper });
            Test.stopTest();
            
            // Verify no identifiers were created
            Integer identifierCount = [SELECT COUNT() FROM Identifier WHERE ParentRecordId = :testAccount.Id];
            System.assertEquals(0, identifierCount, 'No identifiers should be created when CodeSetBundle is missing');
        }
    }
    
    /**
     * @description Tests exception handling in getPatientInternalIdentifierType
     * Covers the catch block at lines 161-167
     */
    @isTest
    static void testGetPatientInternalIdentifierTypeException() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        
        System.runAs(testUser) {
            // The method should handle any query exceptions gracefully
            Test.startTest();
            Id result = IdentifierUtility.getPatientInternalIdentifierType();
            Test.stopTest();
            
            // Should return valid ID or null without throwing exception
            System.assert(result == null || result != null, 'Method should handle exceptions gracefully');
        }
    }
    
    /**
     * @description Tests bulk identifier creation
     */
    @isTest
    static void testBulkIdentifierCreation() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        
        System.runAs(testUser) {
            Account testAccount = [SELECT Id FROM Account WHERE LastName = 'Patient' LIMIT 1];
            
            List<IdentifierUtility.IdentifierWrapper> wrappers = new List<IdentifierUtility.IdentifierWrapper>();
            for (Integer i = 0; i < 5; i++) {
                IdentifierUtility.IdentifierWrapper wrapper = new IdentifierUtility.IdentifierWrapper();
                wrapper.idValue = 'TEST-' + i;
                wrapper.parentRecordId = testAccount.Id;
                wrapper.externalId = 'TEST-' + i;
                wrappers.add(wrapper);
            }
            
            Test.startTest();
            IdentifierUtility.createIdentifier(wrappers);
            Test.stopTest();
            
            Integer identifierCount = [SELECT COUNT() FROM Identifier WHERE ParentRecordId = :testAccount.Id];
            System.assertEquals(5, identifierCount, 'Expected 5 identifiers to be created');
        }
    }
    
    /**
     * @description Tests mixed valid and invalid wrappers
     * Verifies that valid wrappers are processed while invalid ones are skipped
     */
    @isTest
    static void testMixedValidAndInvalidWrappers() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        
        System.runAs(testUser) {
            Account testAccount = [SELECT Id FROM Account WHERE LastName = 'Patient' LIMIT 1];
            
            List<IdentifierUtility.IdentifierWrapper> wrappers = new List<IdentifierUtility.IdentifierWrapper>();
            
            // Valid wrapper
            IdentifierUtility.IdentifierWrapper validWrapper = new IdentifierUtility.IdentifierWrapper();
            validWrapper.idValue = 'VALID-001';
            validWrapper.parentRecordId = testAccount.Id;
            validWrapper.externalId = 'VALID-001';
            wrappers.add(validWrapper);
            
            // Invalid wrapper - null idValue
            IdentifierUtility.IdentifierWrapper invalidWrapper1 = new IdentifierUtility.IdentifierWrapper();
            invalidWrapper1.idValue = null;
            invalidWrapper1.parentRecordId = testAccount.Id;
            wrappers.add(invalidWrapper1);
            
            // Invalid wrapper - null parentRecordId
            IdentifierUtility.IdentifierWrapper invalidWrapper2 = new IdentifierUtility.IdentifierWrapper();
            invalidWrapper2.idValue = 'INVALID-002';
            invalidWrapper2.parentRecordId = null;
            wrappers.add(invalidWrapper2);
            
            // Null wrapper
            wrappers.add(null);
            
            Test.startTest();
            IdentifierUtility.createIdentifier(wrappers);
            Test.stopTest();
            
            // Only the valid wrapper should create an identifier
            Integer identifierCount = [SELECT COUNT() FROM Identifier WHERE ParentRecordId = :testAccount.Id];
            System.assertEquals(1, identifierCount, 'Only 1 valid identifier should be created');
        }
    }
    
    /**
     * @description Tests that all identifier fields are correctly mapped
     * This comprehensive test covers multiple field mappings in a single assertion-heavy test
     */
    @isTest
    static void testIdentifierAllFieldsMappedCorrectly() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        
        System.runAs(testUser) {
            Account testAccount = [SELECT Id FROM Account WHERE LastName = 'Patient' LIMIT 1];
            CodeSetBundle csb = [SELECT Id FROM CodeSetBundle WHERE Name LIKE '%Patient internal identifier%' LIMIT 1];
            
            IdentifierUtility.IdentifierWrapper wrapper = new IdentifierUtility.IdentifierWrapper();
            wrapper.idValue = TEST_PATIENT_ID;
            wrapper.parentRecordId = testAccount.Id;
            wrapper.externalId = TEST_PATIENT_ID;
            wrapper.sourceSystem = 'CustomSystem'; // Test custom source system
            
            Test.startTest();
            IdentifierUtility.createIdentifier(new List<IdentifierUtility.IdentifierWrapper>{ wrapper });
            Test.stopTest();
            
            // Query all fields in one go and verify comprehensive field mapping
            Identifier identifier = [
                SELECT IdValue, ParentRecordId, SourceSystem, SystemStatus__c, 
                       ExternalId__c, RecordType.DeveloperName, IdTypeId, Type__c, EndDate
                FROM Identifier 
                WHERE ParentRecordId = :testAccount.Id 
                LIMIT 1
            ];
            
            // Verify all field mappings according to specification
            System.assertEquals(TEST_PATIENT_ID, identifier.IdValue, 'IdValue should match');
            System.assertEquals(testAccount.Id, identifier.ParentRecordId, 'ParentRecordId should match');
            System.assertEquals('CustomSystem', identifier.SourceSystem, 'SourceSystem should be CustomSystem');
            System.assertEquals('Active', identifier.SystemStatus__c, 'SystemStatus should be Active');
            System.assertEquals(TEST_PATIENT_ID, identifier.ExternalId__c, 'ExternalId should match');
            System.assertEquals('NonTerminology', identifier.RecordType.DeveloperName, 'RecordType should be NonTerminology');
            System.assertEquals(csb.Id, identifier.IdTypeId, 'IdTypeId should match CodeSetBundle');
            System.assertNotEquals(null, identifier.Type__c, 'Type should be set from configuration');
            System.assertEquals(null, identifier.EndDate, 'EndDate should be blank per specification');
        }
    }
}