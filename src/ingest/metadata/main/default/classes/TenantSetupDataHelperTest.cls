/**
 * @description Test class for TenantSetupDataHelper using Salesforce Test Data Factory Framework
 * Tests the data helper functionality for tenant setup operations.
 * @group Test Classes
 * @see TenantSetupDataHelper
 * @see TestDataFactoryBase
 */
@isTest
private class TenantSetupDataHelperTest {
    
    private static final User TEST_USER_ADMIN = TstUtil.createRunAsUser(TstUtil.ADMINISTRATOR_PROFILE);
    
    /**
     * @description Test data setup method using TestDataFactoryBase
     */
    @TestSetup
    static void setupTestData() {
        System.runAs(TEST_USER_ADMIN) {            
            // Create Feature Templates
            Map<String, Object> featureTemplateData = new Map<String, Object>{'Prefix' => 'FeatureTemplate', 'setGroup' => TRUE};
            SObjectTestBuilder builder = new SObjectTestBuilder(Feature__c.SObjectType, featureTemplateData);
            // Build a list of 3 records using the 'FeatureAPIName__c' field for unique values
            List<Feature__c> featureTemplates = (List<Feature__c>) builder.build().buildList('FeatureAPIName__c', 2);
            
            integer i = 0;
            for(Feature__c template : featureTemplates){
                template.FeatureAPIName__c = 'FeatureTemplate'+i;
                template.IsPublicGroupFeature__c = (i != 1);
                i++;
            }
            insert featureTemplates;
            
            // Create Persona Templates
            SObjectTestBuilder personaTemplateBuilder = new SObjectTestBuilder(Persona__c.SObjectType);
            List<Persona__c> personaTemplates = (List<Persona__c>) personaTemplateBuilder.build().buildList('PersonaAPIName__c', 2);
            Integer j = 0;
            for(Persona__c personaTemplate : personaTemplates){
                j++;
                personaTemplate.Name = 'Test Persona ' + j;
                personaTemplate.PersonaAPIName__c = 'TestPersona' + j;
                personaTemplate.Description__c = 'Test Persona Description ' + j;
                personaTemplate.PermissionSetGroupApiName__c = 'TestPermSet' + j;
                personaTemplate.IsTemplate__c = TRUE;
                personaTemplate.TenantID__c = NULL;
            }
            insert personaTemplates;
            
            // Create Tenant
            SObjectTestBuilder tenantBuilder = new SObjectTestBuilder(Tenant__c.SObjectType);
            Tenant__c testTenant = (Tenant__c) tenantBuilder.build().getRecord();
            testTenant.Name = 'Test Tenant';
            testTenant.TenantID__c = 'TESTHELPER001';
            testTenant.MarketSegment__c = 'Primary Care';
            insert testTenant;
        }
    }
    
    /**
     * @description Test createFeatureRecordsFromTemplates method
     */
    @isTest
    static void testCreateFeatureRecordsFromTemplates() {
        System.runAs(TEST_USER_ADMIN) {
            List<Feature__c> featureTemplates = [SELECT Id, Name, FeatureAPIName__c, Description__c, IsPublicGroupFeature__c, MarketSegment__c, PermissionSetAPINames__c,
                GroupLevel1__c, GroupLevel2__c, GroupLevel2Description__c, GroupLevel2Category__c
                FROM Feature__c WHERE IsTemplate__c = TRUE];
            Tenant__c testTenant = [SELECT Id, TenantID__c FROM Tenant__c WHERE TenantID__c = 'TESTHELPER001'];
            Map<String, Id> groupMap = new Map<String, Id>();
            
            Test.startTest();
            List<Feature__c> result = TenantSetupDataHelper.createFeatureRecordsFromTemplates(featureTemplates, groupMap, testTenant);
            Test.stopTest();
            
            // Validate result
            System.assertEquals(2, result.size(), 'Should create 2 feature records');
            System.assertEquals(false, result[0].IsTemplate__c, 'Feature should not be template');
            System.assertEquals(testTenant.Id, result[0].TenantID__c, 'Feature should be linked to tenant');
            System.assertEquals('Feature Template 1', result[0].Name, 'Feature name should match template');
        }
    }
    
    /**
     * @description Test getPublicGroupId method for map lookup functionality
     */
    @isTest
    static void testGetPublicGroupId() {
        System.runAs(TEST_USER_ADMIN) {
            Map<String, Id> groupMap = new Map<String, Id>();
            String testGroupKey = 'TestGroup123';
            Id testId = UserInfo.getUserId(); // Use any valid ID for testing
            groupMap.put(testGroupKey, testId);
            
            Test.startTest();
            Id result = TenantSetupDataHelper.getPublicGroupId(groupMap, testGroupKey);
            Id nullResult = TenantSetupDataHelper.getPublicGroupId(groupMap, 'NonExistentKey');
            Test.stopTest();
            
            // Validate results
            System.assertEquals(testId, result, 'Should return correct ID from map');
            System.assertEquals(null, nullResult, 'Should return null for non-existent key');
        }
    }
    
    /**
     * @description Test clonePersonasForTenant method
     */
    @isTest
    static void testClonePersonasForTenant() {
        System.runAs(TEST_USER_ADMIN) {
            List<Persona__c> personaTemplates = [SELECT Id, Name, PersonaAPIName__c, Description__c, PermissionSetGroupApiName__c FROM Persona__c WHERE IsTemplate__c = TRUE];
            Tenant__c testTenant = [SELECT Id, TenantID__c FROM Tenant__c WHERE TenantID__c = 'TESTHELPER001'];
            
            Test.startTest();
            List<Persona__c> result = TenantSetupDataHelper.clonePersonasForTenant(personaTemplates, testTenant);
            Test.stopTest();
            
            // Validate result
            System.assertEquals(2, result.size(), 'Should clone 2 personas');
            System.assertEquals(false, result[0].IsTemplate__c, 'Persona should not be template');
            System.assertEquals(testTenant.Id, result[0].TenantID__c, 'Persona should be linked to tenant');
            System.assertEquals('Test Persona 1', result[0].Name, 'Persona name should match template');
        }
    }
    
    /**
     * @description Test createNewGroupsForFeatures method
     */
    @isTest
    static void testCreateNewGroupsForFeatures() {
        System.runAs(TEST_USER_ADMIN) {
            List<Feature__c> features = [SELECT Id, FeatureAPIName__c, IsPublicGroupFeature__c, Description__c FROM Feature__c WHERE IsTemplate__c = TRUE];
            String tenantId = 'TESTHELPER001';
            Map<String, Id> existingGroupMap = new Map<String, Id>();
            
            Test.startTest();
            List<Group> result = TenantSetupDataHelper.createNewGroupsForFeatures(tenantId, features, existingGroupMap);
            Test.stopTest();
            
            // Validate result
            System.assertEquals(1, result.size(), 'Should create 1 group for public group feature');
            System.assertEquals('TESTHELPER001FeatureTemplate0', result[0].Name, 'Group name should be correct');
            System.assertEquals('Regular', result[0].Type, 'Group type should be Regular');
        }
    }
    
    /**
     * @description Test assignExistingFeatureIds method for ID assignment functionality
     */
    @isTest
    static void testAssignExistingFeatureIds() {
        System.runAs(TEST_USER_ADMIN) {
            Tenant__c testTenant = [SELECT Id, TenantID__c FROM Tenant__c WHERE TenantID__c = 'TESTHELPER001'];
            
            // Create a feature record first
            Feature__c existingFeature = new Feature__c(
                Name = 'Existing Feature',
                FeatureAPIName__c = 'ExistingFeature',
                Description__c = 'Existing Description',
                IsTemplate__c = false,
                TenantID__c = testTenant.Id
            );
            insert existingFeature;
            
            // Create new feature with same API name and tenant
            List<Feature__c> featuresToUpsert = new List<Feature__c>{
                new Feature__c(
                    Name = 'Updated Feature',
                    FeatureAPIName__c = 'ExistingFeature',
                    Description__c = 'Updated Description',
                    IsTemplate__c = false,
                    TenantID__c = testTenant.Id
                )
            };
            
            Test.startTest();
            TenantSetupDataHelper.assignExistingFeatureIds(featuresToUpsert);
            Test.stopTest();
            
            // Validate ID assignment
            System.assertEquals(existingFeature.Id, featuresToUpsert[0].Id, 'Should assign existing feature ID');
        }
    }
    
    /**
     * @description Test assignExistingPersonaIds method for ID assignment functionality
     */
    @isTest
    static void testAssignExistingPersonaIds() {
        System.runAs(TEST_USER_ADMIN) {
            Tenant__c testTenant = [SELECT Id, TenantID__c FROM Tenant__c WHERE TenantID__c = 'TESTHELPER001'];
            
            // Create a persona record first
            Persona__c existingPersona = new Persona__c(
                Name = 'Existing Persona',
                PersonaAPIName__c = 'ExistingPersona',
                Description__c = 'Existing Description',
                IsTemplate__c = false,
                TenantID__c = testTenant.Id
            );
            insert existingPersona;
            
            // Create new persona with same API name and tenant
            List<Persona__c> personasToUpsert = new List<Persona__c>{
                new Persona__c(
                    Name = 'Updated Persona',
                    PersonaAPIName__c = 'ExistingPersona',
                    Description__c = 'Updated Description',
                    IsTemplate__c = false,
                    TenantID__c = testTenant.Id
                )
            };
            
            Test.startTest();
            TenantSetupDataHelper.assignExistingPersonaIds(personasToUpsert);
            Test.stopTest();
            
            // Validate ID assignment
            System.assertEquals(existingPersona.Id, personasToUpsert[0].Id, 'Should assign existing persona ID');
        }
    }
    
    /**
     * @description Test assignExistingIds methods with null and empty lists
     */
    @isTest
    static void testAssignExistingIdsWithEmptyLists() {
        System.runAs(TEST_USER_ADMIN) {
            Test.startTest();
            // Test with null and empty lists
            TenantSetupDataHelper.assignExistingFeatureIds(null);
            TenantSetupDataHelper.assignExistingFeatureIds(new List<Feature__c>());
            TenantSetupDataHelper.assignExistingPersonaIds(null);
            TenantSetupDataHelper.assignExistingPersonaIds(new List<Persona__c>());
            Test.stopTest();
            
            // Validate no exceptions thrown
            System.assert(true, 'Methods should handle null and empty lists gracefully');
        }
    }
}