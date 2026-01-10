/**
 * @description Test class for TenantSetupService using Salesforce Test Data Factory Framework
 * Tests the Tenant setup functionality that creates/updates Features and Personas for the tenant.
 * @group Test Classes
 * @see TenantSetupService
 * @see TestDataFactoryBase
 */
@isTest
private class TenantSetupServiceTest {
    
    /**
     * @description Test data setup method using TestDataFactoryBase
     */
    @TestSetup
    static void setupTestData() {
        User TEST_USER_ADMIN = TstUtil.createRunAsUser(
            TstBase.CUSTOMER_BUSINESS_PERSONA_PROFILE,
            new List<String>{'HealthCloudFoundation','SfCoreBase','ManageUsersAndAccessBase','HPPRunFlows','ManageUsersAndAccessStd'},
        	new Map<String, Object>{
                'FirstName' => 'Test2',
                'LastName' => 'User2',
                'Email' => 'testuseradmin@example.com',
                'Username' => 'test2@example.com.test' + System.currentTimeMillis(),
                'Alias' => 'tuser2',
                'th_dev__TenantID__c' => 'TEST-TENANT-002'
            });

        System.runAs(TEST_USER_ADMIN) {    
            
            List<SObject> SObjectList = new List<SObject>();
            // Create Feature Templates
            Map<String, Object> featureTemplateData = new Map<String, Object>{'Prefix' => 'FeatureTemplate', 'setGroup' => TRUE};
            SObjectTestBuilder builder = new SObjectTestBuilder(Feature__c.SObjectType, featureTemplateData);
            // Build a list of 3 records using the 'FeatureAPIName__c' field for unique values
            List<Feature__c> featureTemplates = (List<Feature__c>) builder.build().buildList('FeatureAPIName__c', 3);
            integer i = 0;
            List<String> featureApiNames = new List<String>{'ManageUsersAndAccess','DefaultTenantLevel'};
            for(Feature__c template : featureTemplates){
                if(i <=1 ){
                    template.FeatureAPIName__c = featureApiNames[i];
                    if(featureApiNames[i] == 'DefaultTenantLevel'){
                        template.IsPublicGroupFeature__c = true;
                    }
                }else{
                    template.FeatureAPIName__c = 'FeatureTemplate'+i;
                }
                SObjectList.add(template);
                i++;
            }

            
            
            // Create Persona Templates
            SObjectTestBuilder pesronaTemplateBuilder = new SObjectTestBuilder(Persona__c.SObjectType);
            Persona__c pesronaTemplate = (Persona__c) pesronaTemplateBuilder.build().getRecord();
            //insert pesronaTemplate;
            SObjectList.add(pesronaTemplate);
            
            // Create CodeSetBundle for country lookup using framework
            Map<String, Object> codeSetBundleData = new Map<String, Object>{
                'Name' => 'Australia'
            };
            SObjectTestBuilder codeSetBundleBuilder = new SObjectTestBuilder(CodeSetBundle.SObjectType, codeSetBundleData);
            CodeSetBundle countryBundle = (CodeSetBundle) codeSetBundleBuilder.build().getRecord();
            SObjectList.add(countryBundle);
            Database.insert(sobjectList);

        }
    }
    
    /**
     * @description Test successful creation of Tenant, Features, and Personas
     */
    @isTest
    static void testCreateTenantFeaturesPersonasSuccess() {
        User TEST_USER_ADMIN = getTestUser();
        //Assign the Permission Set for SkipRecordAssignTenantId
        PermissionSet skipRecordAssignTenantIdPermissionSet = [SELECT Id FROM PermissionSet WHERE Name = 'SkipRecordAssignTenantId' LIMIT 1];
        //Assign the Permission Set to the new test user 
        PermissionSetAssignment skipRecordAssignTenantIdPermissionSetAssignment = new PermissionSetAssignment(
            PermissionSetId = skipRecordAssignTenantIdPermissionSet.Id,
            AssigneeId = TEST_USER_ADMIN.Id
        );
        insert skipRecordAssignTenantIdPermissionSetAssignment;
        System.runAs(TEST_USER_ADMIN) {
            Test.startTest();
            
            // Create configuration object
            AnonApexClassP1.TenantSetupConfiguration config = new AnonApexClassP1.TenantSetupConfiguration();
            config.tenantName = 'Test Tenant';
            config.tenantId = 'TestTenant001';
            config.marketSegment = 'Primary Care';
            config.UserLocaleSidKey = 'en_AU';
            config.UserLanguageLocaleKey = 'en_US';
            config.UserEmailEncodingKey = 'UTF-8';
            
            TenantSetupService.TenantSetupResult result = TenantSetupService.configureTenantSetupStep1(config);
            Test.stopTest();
            
            // Validate success result
            System.assertEquals(true, result.isSuccess, 'Tenant setup should be successful');
            System.assertEquals('TestTenant001', result.tenantId, 'Tenant ID should match input');
            System.assertEquals(3, result.numberOfFeaturesCreated, 'Should create 3 features from templates');
            System.assertEquals(1, result.numberOfPersonasCreated, 'Should create 1 personas from templates');
            System.assertEquals(true, result.isTenantSharedWithPublicGroups, 'Tenant should be shared with public groups');
            System.assertEquals('Tenant, Features and Personas setup successful.', result.message, 'Success message should match');
            
            // Validate database records
            Integer tenantsCount = [SELECT Count() FROM Tenant__c WHERE TenantID__c = 'TestTenant001'];
            System.assertEquals(1, tenantsCount, 'Tenant should be created');
            Integer featuresCount = [SELECT Count() FROM Feature__c WHERE IsTemplate__c = FALSE];
            System.assertEquals(3, featuresCount, 'Features should be created');
            Integer personasCount = [SELECT Count() FROM Persona__c WHERE IsTemplate__c = FALSE];
            System.assertEquals(1, personasCount, 'Personas should be created');
            
            //Assert User field values on tenant record
            Tenant__c tenantResult= [SELECT Id, UserLocaleSidKey__c, UserLanguageLocaleKey__c, UserEmailEncodingKey__c 
                                     FROM Tenant__c WHERE TenantID__c =: result.tenantId];
            System.assertEquals('en_AU', tenantResult.UserLocaleSidKey__c,'UserLocaleSidKey should be set to en_AU on tenant record');
            System.assertEquals('en_US', tenantResult.UserLanguageLocaleKey__c,'UserLanguageLocaleKey should be set to en_US on tenant record');
            System.assertEquals('UTF-8', tenantResult.UserEmailEncodingKey__c,'UserEmailEncodingKey should be set to UTF-8 on tenant record');
            
            // Assert group field values in tenant features
            Feature__c tenantFeature = [SELECT GroupLevel1__c, GroupLevel2__c, GroupLevel2Description__c, GroupLevel2Category__c FROM Feature__c WHERE IsTemplate__c = FALSE AND TenantID__r.TenantID__c = :result.tenantId LIMIT 1];
            System.assertEquals('Test', tenantFeature.GroupLevel1__c, 'GroupLevel1 should be set to Test in tenant features');
            System.assertEquals('Test', tenantFeature.GroupLevel2__c, 'GroupLevel2 should be set to Test in tenant features');
            System.assertEquals('Test', tenantFeature.GroupLevel2Description__c, 'GroupLevel2Description should be set to Test in tenant features');
            System.assertEquals('Create', tenantFeature.GroupLevel2Category__c, 'GroupLevel2Category should be set to Create in tenant features');
        }
    }
    
    /**
     * @description Test updating existing Tenant, Features, and Personas (upsert behavior)
     */
    @isTest
    static void testUpdateTenantFeaturesPersonasSuccess() {
        User TEST_USER_ADMIN = getTestUser();
        //Assign the Permission Set for SkipRecordAssignTenantId
        PermissionSet skipRecordAssignTenantIdPermissionSet = [SELECT Id FROM PermissionSet WHERE Name = 'SkipRecordAssignTenantId' LIMIT 1];
        //Assign the Permission Set to the new test user 
        PermissionSetAssignment skipRecordAssignTenantIdPermissionSetAssignment = new PermissionSetAssignment(
            PermissionSetId = skipRecordAssignTenantIdPermissionSet.Id,
            AssigneeId = TEST_USER_ADMIN.Id
        );
        insert skipRecordAssignTenantIdPermissionSetAssignment;
        System.runAs(TEST_USER_ADMIN) {
            // First creation
            AnonApexClassP1.TenantSetupConfiguration firstConfig = new AnonApexClassP1.TenantSetupConfiguration();
            firstConfig.tenantName = 'Test Tenant';
            firstConfig.tenantId = 'TestTenant002';
            firstConfig.marketSegment = 'Primary Care';
            
            TenantSetupService.TenantSetupResult firstResult = TenantSetupService.configureTenantSetupStep1(firstConfig);
            System.assertEquals(true, firstResult.isSuccess, 'First tenant setup should be successful');
            
            // Get initial counts
            Integer initialTenantCount = [SELECT Count() FROM Tenant__c WHERE TenantID__c = 'TestTenant002'];
            Integer initialFeatureCount = [SELECT Count() FROM Feature__c WHERE IsTemplate__c = FALSE];
            Integer initialPersonaCount = [SELECT Count() FROM Persona__c WHERE IsTemplate__c = FALSE];
            
            // Get Tenant record ID for Account and HealthcareProvider queries
            Tenant__c tenantRecord = [SELECT Id FROM Tenant__c WHERE TenantID__c = 'TestTenant002' LIMIT 1];
            Integer initialAccountCount = [SELECT Count() FROM Account WHERE TenantID__c = :tenantRecord.Id];
            Integer initialHealthcareProviderCount = [SELECT Count() FROM HealthcareProvider WHERE TenantID__c = :tenantRecord.Id];
            System.assertEquals(true, firstResult.isTenantSharedWithPublicGroups, 'Tenant should be shared with public groups');
            
            // Second call with same tenant ID (should update, not create new)
            Test.startTest();
            AnonApexClassP1.TenantSetupConfiguration secondConfig = new AnonApexClassP1.TenantSetupConfiguration();
            secondConfig.tenantName = 'Updated Test Tenant';
            secondConfig.tenantId = 'TestTenant002';
            secondConfig.marketSegment = 'Population Health';
            
            TenantSetupService.TenantSetupResult secondResult = TenantSetupService.configureTenantSetupStep1(secondConfig);
            Test.stopTest();
            
            // Validate upsert result
            System.assertEquals(true, secondResult.isSuccess, 'Second tenant setup should be successful');
            System.assertEquals('TestTenant002', secondResult.tenantId, 'Tenant ID should remain the same');
            System.assertEquals(false, secondResult.isTenantSharedWithPublicGroups, 'Tenant should not be shared with public groups of Duplicate');
            
            // Validate no duplicate records created
            Integer tenantsCount = [SELECT Count() FROM Tenant__c WHERE TenantID__c = 'TestTenant002'];
            System.assertEquals(initialTenantCount, tenantsCount, 'Should not create duplicate tenant');
            Integer featuresCount = [SELECT Count() FROM Feature__c WHERE IsTemplate__c = FALSE];
            System.assertEquals(initialFeatureCount, featuresCount, 'Should not create duplicate features');
            Integer personasCount = [SELECT Count() FROM Persona__c WHERE IsTemplate__c = FALSE];
            System.assertEquals(initialPersonaCount, personasCount, 'Should not create duplicate personas');
            Integer accountsCount = [SELECT Count() FROM Account WHERE TenantID__c = :tenantRecord.Id];
            System.assertEquals(initialAccountCount, accountsCount, 'Should not create duplicate accounts');
            Integer healthcareProvidersCount = [SELECT Count() FROM HealthcareProvider WHERE TenantID__c = :tenantRecord.Id];
            System.assertEquals(initialHealthcareProviderCount, healthcareProvidersCount, 'Should not create duplicate healthcare providers');
            
            // Validate tenant was updated
            Tenant__c updatedTenant = [SELECT Name, MarketSegment__c FROM Tenant__c WHERE TenantID__c = 'TestTenant002' LIMIT 1];
            System.assertEquals('Updated Test Tenant', updatedTenant.Name, 'Tenant name should be updated');
            System.assertEquals('Population Health', updatedTenant.MarketSegment__c, 'Market segment should be updated');
        }
    }
    
    /**
     * @description Test null/blank input validation - null name
     */
    @isTest
    static void testNullNameInputValidation() {
        User TEST_USER_ADMIN = getTestUser();
        System.runAs(TEST_USER_ADMIN) {
            Test.startTest();
            
            AnonApexClassP1.TenantSetupConfiguration config = new AnonApexClassP1.TenantSetupConfiguration();
            config.tenantName = null;
            config.tenantId = 'TestTenant003';
            config.marketSegment = 'Primary Care';
            
            TenantSetupService.TenantSetupResult result = TenantSetupService.configureTenantSetupStep1(config);
            Test.stopTest();
            
            // Validate failure result
            System.assertEquals(false, result.isSuccess, 'Should fail with null name');
            System.assertEquals('Name parameter cannot be null or blank. Tenant, Features and Personas creation failed!', 
                result.message, 'Should have correct error message');
            System.assertEquals(null, result.tenantId, 'Tenant ID should be null on failure');
            System.assertEquals(0, result.numberOfFeaturesCreated, 'No features should be created');
            System.assertEquals(0, result.numberOfPersonasCreated, 'No personas should be created');
            System.assertEquals(false, result.isTenantSharedWithPublicGroups, 'Tenant should not be shared with public groups on failure');
            
            // Validate no records created
            Integer tenantsCount = [SELECT Count() FROM Tenant__c WHERE TenantID__c = 'TestTenant003'];
            System.assertEquals(0, tenantsCount, 'No tenant should be created');
            List<Nebula__Log__c> nebulaLogs = [SELECT Id FROM Nebula__Log__c WHERE Nebula__LoggedBy__c = :UserInfo.getUserId()];
            System.assertEquals(1, nebulaLogs.size(), 'Expected a log to be created');
            Nebula__LogEntry__c nebulaLogsEntry = [SELECT Id, Nebula__Message__c,Nebula__LoggingLevel__c FROM Nebula__LogEntry__c WHERE Nebula__LoggingLevel__c='ERROR' AND Nebula__Log__c =: nebulaLogs[0].Id LIMIT 1];
            System.assert(nebulaLogsEntry.Nebula__Message__c.startsWith('Name parameter cannot be null or blank'),
                'Expected Nebula log message to start with Name parameter cannot be null or blank');
        }
    }
    
    /**
     * @description Test null/blank input validation - blank tenant ID
     */
    @isTest
    static void testBlankTenantIdInputValidation() {
        User TEST_USER_ADMIN = getTestUser();
        System.runAs(TEST_USER_ADMIN) {
            Test.startTest();
            
            AnonApexClassP1.TenantSetupConfiguration config = new AnonApexClassP1.TenantSetupConfiguration();
            config.tenantName = 'Test Tenant';
            config.tenantId = '';
            config.marketSegment = 'Primary Care';
            
            TenantSetupService.TenantSetupResult result = TenantSetupService.configureTenantSetupStep1(config);
            Test.stopTest();
            
            // Validate failure result
            System.assertEquals(false, result.isSuccess, 'Should fail with blank tenant ID');
            System.assertEquals('TenantId parameter cannot be null or blank. Tenant, Features and Personas creation failed!', 
                result.message, 'Should have correct error message');
            System.assertEquals(false, result.isTenantSharedWithPublicGroups, 'Tenant should not be shared with public groups on failure');
            List<Nebula__Log__c> nebulaLogs = [SELECT Id FROM Nebula__Log__c WHERE Nebula__LoggedBy__c = :UserInfo.getUserId()];
            System.assertEquals(1, nebulaLogs.size(), 'Expected a log to be created');
            Nebula__LogEntry__c nebulaLogsEntry = [SELECT Id, Nebula__Message__c,Nebula__LoggingLevel__c FROM Nebula__LogEntry__c WHERE Nebula__LoggingLevel__c='ERROR' AND Nebula__Log__c =: nebulaLogs[0].Id LIMIT 1];
            System.assert(nebulaLogsEntry.Nebula__Message__c.startsWith('TenantId parameter cannot be null or blank'),
                'Expected Nebula log message to start with TenantId parameter cannot be null or blank');
        }
    }
    
    /**
     * @description Test null/blank input validation - null market segment
     */
    @isTest
    static void testNullMarketSegmentInputValidation() {
        User TEST_USER_ADMIN = getTestUser();
        System.runAs(TEST_USER_ADMIN) {
            Test.startTest();
            
            AnonApexClassP1.TenantSetupConfiguration config = new AnonApexClassP1.TenantSetupConfiguration();
            config.tenantName = 'Test Tenant';
            config.tenantId = 'TestTenant004';
            config.marketSegment = null;
            
            TenantSetupService.TenantSetupResult result = TenantSetupService.configureTenantSetupStep1(config);
            Test.stopTest();
            
            // Validate failure result
            System.assertEquals(false, result.isSuccess, 'Should fail with null market segment');
            System.assertEquals(false, result.isTenantSharedWithPublicGroups, 'Tenant should not be shared with public groups on failure');
            System.assertEquals('MarketSegment parameter cannot be null or blank. Tenant, Features and Personas creation failed!', 
                result.message, 'Should have correct error message');
            List<Nebula__Log__c> nebulaLogs = [SELECT Id FROM Nebula__Log__c WHERE Nebula__LoggedBy__c = :UserInfo.getUserId()];
            System.assertEquals(1, nebulaLogs.size(), 'Expected a log to be created');
            Nebula__LogEntry__c nebulaLogsEntry = [SELECT Id, Nebula__Message__c,Nebula__LoggingLevel__c FROM Nebula__LogEntry__c WHERE Nebula__LoggingLevel__c='ERROR' AND Nebula__Log__c =: nebulaLogs[0].Id LIMIT 1];
            System.assert(nebulaLogsEntry.Nebula__Message__c.startsWith('MarketSegment parameter cannot be null or blank'),
                'Expected Nebula log message to start with MarketSegment parameter cannot be null or blank');
        }
    }
    
    /**
     * @description Test scenario when no Feature templates exist in the system
     */
    @isTest
    static void testNoFeatureTemplatesAvailable() {
        User TEST_USER_ADMIN = getTestUser();
        System.runAs(TEST_USER_ADMIN) {
            // Delete all feature templates
            TstOrgSetup.deleteFeatureTemplate();
            
            Test.startTest();
            
            AnonApexClassP1.TenantSetupConfiguration config = new AnonApexClassP1.TenantSetupConfiguration();
            config.tenantName = 'Test Tenant';
            config.tenantId = 'TestTenant005';
            config.marketSegment = 'Primary Care';
            
            TenantSetupService.TenantSetupResult result = TenantSetupService.configureTenantSetupStep1(config);
            Test.stopTest();
            
            // Validate failure result
            System.assertEquals(false, result.isSuccess, 'Should fail when no feature templates exist');
            System.assertEquals(false, result.isTenantSharedWithPublicGroups, 'Tenant should not be shared with public groups on No Features Templates');
            System.assertEquals('No Feature Templates found in the system. Tenant, Features and Personas creation failed!', result.message, 'Should have failure message');     
            List<Nebula__Log__c> nebulaLogs = [SELECT Id FROM Nebula__Log__c WHERE Nebula__LoggedBy__c = :UserInfo.getUserId()];
            System.assertEquals(1, nebulaLogs.size(), 'Expected a log to be created');
            Nebula__LogEntry__c nebulaLogsEntry = [SELECT Id, Nebula__Message__c,Nebula__LoggingLevel__c FROM Nebula__LogEntry__c WHERE Nebula__LoggingLevel__c='ERROR' AND Nebula__Log__c =: nebulaLogs[0].Id LIMIT 1];
            System.assert(nebulaLogsEntry.Nebula__Message__c.startsWith('No Feature Templates found'),
                'Expected Nebula log message to start with No Feature Templates found');    
        }
    }
    
    /**
     * @description Test scenario when no Persona templates exist in the system
     */
    @isTest
    static void testNoPersonaTemplatesAvailable() {
        User TEST_USER_ADMIN = getTestUser();
        System.runAs(TEST_USER_ADMIN) {
            // Delete all persona templates
            TstOrgSetup.deletePersonaTemplate();
            
            Test.startTest();
            
            AnonApexClassP1.TenantSetupConfiguration config = new AnonApexClassP1.TenantSetupConfiguration();
            config.tenantName = 'Test Tenant';
            config.tenantId = 'TestTenant006';
            config.marketSegment = 'Primary Care';
            
            TenantSetupService.TenantSetupResult result = TenantSetupService.configureTenantSetupStep1(config);
            Test.stopTest();
            
            // Validate failure result
            System.assertEquals(false, result.isSuccess, 'Should fail when no persona templates exist');
            System.assertEquals('No Persona Templates found in the system. Tenant, Features and Personas creation failed!', result.message, 'Should have failure message');
            List<Nebula__Log__c> nebulaLogs = [SELECT Id FROM Nebula__Log__c WHERE Nebula__LoggedBy__c = :UserInfo.getUserId()];
            System.assertEquals(1, nebulaLogs.size(), 'Expected a log to be created');
            Nebula__LogEntry__c nebulaLogsEntry = [SELECT Id, Nebula__Message__c,Nebula__LoggingLevel__c FROM Nebula__LogEntry__c WHERE Nebula__LoggingLevel__c='ERROR' AND Nebula__Log__c =: nebulaLogs[0].Id LIMIT 1];
            System.assert(nebulaLogsEntry.Nebula__Message__c.startsWith('No Persona Templates found'),
                'Expected Nebula log message to start with No Persona Templates found');

        }
    }

    /**
     * @description Test blank name input validation to cover blank string scenario
     */
    @isTest
    static void testBlankNameInputValidation() {
        User TEST_USER_ADMIN = getTestUser();
        System.runAs(TEST_USER_ADMIN) {
            Test.startTest();
            
            AnonApexClassP1.TenantSetupConfiguration config = new AnonApexClassP1.TenantSetupConfiguration();
            config.tenantName = '';
            config.tenantId = 'TestTenant007';
            config.marketSegment = 'Primary Care';
            
            TenantSetupService.TenantSetupResult result = TenantSetupService.configureTenantSetupStep1(config);
            Test.stopTest();
            
            // Validate failure result
            System.assertEquals(false, result.isSuccess, 'Should fail with blank name');
            System.assertEquals(false, result.isTenantSharedWithPublicGroups, 'Tenant should not be shared with public groups on failure');
            System.assertEquals('Name parameter cannot be null or blank. Tenant, Features and Personas creation failed!', 
                result.message, 'Should have correct error message');
        }
    }
    
    /**
     * @description Get test user
     * @return Test user
     */
    private static User getTestUser(){
        return [SELECT Id FROM User WHERE Email = 'testuseradmin@example.com' WITH SYSTEM_MODE LIMIT 1];
    }
}