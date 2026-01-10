/**
 * @description Test class for AnonApexClassP1
 * Tests the anonymous Apex facade methods
 * @group Test Classes
 */
@IsTest
private class AnonApexClassP1Test {
    
    private static final String TEST_TENANT_ID = 'TESTTENANTANON001';
    
    /**
     * @description Test setup method to create test data
     */
    @TestSetup
    static void setupTestData() {
        // Create test user with tenant ID
        User testUser = TstUtil.createRunAsUser(
            TstBase.CUSTOMER_BUSINESS_PERSONA_PROFILE,
            new List<String>{'ManageUsersAndAccessBase', 'ManageUsersAndAccessStd', 'HealthCloudFoundation', 'SfCoreBase', 'HPPRunFlows'},
            new Map<String, Object>{
                'th_dev__TenantID__c' => TEST_TENANT_ID,
                'LastName' => 'AnonTestUser'
            }
        );

        // Create org level record owner
        TstAccountUtil.createOrgLevelRecordOwner();
        
        System.runAs(testUser) {
            // Create Feature Templates using SObjectTestBuilder
            Map<String, Object> featureTemplateData = new Map<String, Object>{
                'Prefix' => 'FeatureTemplate',
                'setGroup' => TRUE,
                'IsTemplate__c' => TRUE
            };
            SObjectTestBuilder featureBuilder = new SObjectTestBuilder(Feature__c.SObjectType, featureTemplateData);
            List<Feature__c> featureTemplates = (List<Feature__c>) featureBuilder.build().buildList('FeatureAPIName__c', 3);
            
            List<String> featureApiNames = new List<String>{'ManageUsersAndAccess', 'DefaultTenantLevel'};
            for(Integer i = 0; i < featureTemplates.size(); i++){
                if(i <= 1){
                    featureTemplates[i].FeatureAPIName__c = featureApiNames[i];
                    if(featureApiNames[i] == 'DefaultTenantLevel'){
                        featureTemplates[i].IsPublicGroupFeature__c = true;
                    }
                }else{
                    featureTemplates[i].FeatureAPIName__c = 'FeatureTemplate' + i;
                }
            }
            insert featureTemplates;
            
            // Create Persona Template using SObjectTestBuilder
            Map<String, Object> personaTemplateData = new Map<String, Object>{
                'Name' => 'Organisation Administrator',
                'PersonaAPIName__c' => 'OrganisationAdministrator',
                'Description__c' => 'Organisation Administrator Persona',
                'PermissionSetGroupApiName__c' => 'CustomerBusinessPersonaTest',
                'IsTemplate__c' => TRUE
            };
            SObjectTestBuilder personaTemplateBuilder = new SObjectTestBuilder(Persona__c.SObjectType, personaTemplateData);
            Persona__c personaTemplate = (Persona__c) personaTemplateBuilder.build().getRecord();
            insert personaTemplate;
            
            // Create Permission Set Group (standard object - direct creation)
            TstBase.createPermissionSetGroup('CustomerBusinessPersonaTest');
            
            // Create CodeSetBundle using SObjectTestBuilder
            Map<String, Object> codeSetBundleData = new Map<String, Object>{
                'Name' => 'Australia'
            };
            SObjectTestBuilder codeSetBundleBuilder = new SObjectTestBuilder(CodeSetBundle.SObjectType, codeSetBundleData);
            CodeSetBundle countryBundle = (CodeSetBundle) codeSetBundleBuilder.build().getRecord();
            insert countryBundle;
        }
    }
    
    /**
     * @description Test orgLevelSetup method
     */
    @IsTest
    static void testOrgLevelSetup() {
        User testUser = getTestUser();
        
        String featureJson = '[{"Name":"Test Feature","FeatureAPIName":"TestFeature","PermissionSetAPINames":"TestPS","Description":"Test","IsTemplate":true,"MarketSegment":"Primary Care","IsPublicGroupFeature":false,"GroupLevel1":"","GroupLevel2":"","GroupLevel2Description":"","GroupLevel2Category":""}]';
        String personaJson = '[{"Name":"Test Persona","PersonaAPIName":"TestPersona","PermissionSetGroupApiName":"TestPSG","IsTemplate":true,"Description":"Test"}]';
        
        System.runAs(testUser) {
            Test.startTest();
            AnonApexClassP1.orgLevelSetup(featureJson, personaJson);
            Test.stopTest();
        }
        
        // Verify templates were created
        Integer featureCount = [SELECT COUNT() FROM Feature__c WHERE IsTemplate__c = TRUE AND FeatureAPIName__c = 'TestFeature'];
        Integer personaCount = [SELECT COUNT() FROM Persona__c WHERE IsTemplate__c = TRUE AND PersonaAPIName__c = 'TestPersona'];
        
        System.assertEquals(1, featureCount, 'Feature template should be created');
        System.assertEquals(1, personaCount, 'Persona template should be created');
    }
    
    /**
     * @description Test createOrgLevelRecordOwner method
     */
    @IsTest
    static void testCreateOrgLevelRecordOwner() {
        User testUser = getTestUser();
        
        String orgOwnerSetup = '{"externalId":"TestAnonOwner","isActive":true,"email":"test.anonowner@example.com","profileName":"System Administrator","timezoneSidKey":"Australia/Sydney","localeSidKey":"en_AU","emailEncodingKey":"UTF-8","languageLocaleKey":"en_US"}';
        
        System.runAs(testUser) {
            Test.startTest();
            AnonApexClassP1.createOrgLevelRecordOwner(orgOwnerSetup);
            Test.stopTest();
        }
        
        // Verify org owner was created
        List<User> createdUsers = [
            SELECT Id, LastName, ExternalId__c, TenantID__c
            FROM User 
            WHERE ExternalId__c = 'DefaultOrgRecordOwner'
            LIMIT 1
        ];
        
        System.assertEquals(1, createdUsers.size(), 'Org owner should be created');
        System.assertEquals('RecordOwner', createdUsers[0].LastName, 'LastName should be RecordOwner');
        System.assertEquals(null, createdUsers[0].TenantID__c, 'TenantID should be null');
    }
    
    /**
     * @description Test constructor
     */
    @IsTest
    static void testConstructor() {
        Test.startTest();
        AnonApexClassP1 instance = new AnonApexClassP1();
        Test.stopTest();
        
        System.assertNotEquals(null, instance, 'Instance should be created');
    }
    
    /**
     * @description Test configureTenantAdminSetup method
     */
    @IsTest
    static void testConfigureTenantAdminSetup() {
        User testUser = getTestUser();
        
        // Assign SkipRecordAssignTenantId permission set
        TstAccountUtil.assignSkipRecordAssignTenantIdPermission(testUser.Id);
        
        System.runAs(testUser) {
            Test.startTest();
            
            // Create configuration object
            AnonApexClassP1.TenantSetupConfiguration config = new AnonApexClassP1.TenantSetupConfiguration();
            config.tenantName = 'Test Anon Tenant';
            config.tenantId = 'TESTANONTENANT001';
            config.marketSegment = 'Primary Care';
            config.userLocaleSidKey = 'en_AU';
            config.userLanguageLocaleKey = 'en_US';
            config.userEmailEncodingKey = 'UTF-8';
            
            
            AnonApexClassP1.configureTenantAdminSetup(config);
            Test.stopTest();
            
            // Verify tenant was created
            Integer tenantsCount = [SELECT Count() FROM Tenant__c WHERE TenantID__c = 'TESTANONTENANT001'];
            System.assertEquals(1, tenantsCount, 'Tenant should be created');
            
            // Verify features and personas were created
            Integer featuresCount = [SELECT Count() FROM Feature__c WHERE IsTemplate__c = FALSE];
            System.assertEquals(3, featuresCount, 'Features should be created from templates');
            
            Integer personasCount = [SELECT Count() FROM Persona__c WHERE IsTemplate__c = FALSE];
            System.assertEquals(1, personasCount, 'Personas should be created from templates');
        }
    }
    
    /**
     * @description Test setupTenantAdminUser method
     */
    @IsTest
    static void testSetupTenantAdminUser() {
        User testUser = getTestUser();
        
        // Assign SkipRecordAssignTenantId permission set
        TstAccountUtil.assignSkipRecordAssignTenantIdPermission(testUser.Id);
        
        System.runAs(testUser) {
            // First create tenant
            AnonApexClassP1.TenantSetupConfiguration config = new AnonApexClassP1.TenantSetupConfiguration();
            config.tenantName = 'Test Anon Tenant 2';
            config.tenantId = 'TESTANONTENANT002';
            config.marketSegment = 'Primary Care';
            
            AnonApexClassP1.configureTenantAdminSetup(config);
            
            // Setup tenant admin user
            String tenantAdminUserSetup = '{"externalId":"DefaultTenantOrgAdminTESTANON002","isActive":true,"firstName":"John","lastName":"Smith","email":"john.smith@testanon.com","profileName":"System Administrator","timezoneSidKey":"Australia/Sydney","localeSidKey":"en_AU","emailEncodingKey":"UTF-8","languageLocaleKey":"en_US","personaApiNames":["OrganisationAdministrator"]}';
            
            Test.startTest();
            AnonApexClassP1.setupTenantAdminUser('TESTANONTENANT002', tenantAdminUserSetup);
            Test.stopTest();
            
            // Verify admin user was created
            List<User> adminUsers = [SELECT Id, Username, IsActive FROM User WHERE ExternalId__c = 'DefaultTenantOrgAdminTESTANON002'];
            System.assertEquals(1, adminUsers.size(), 'Admin user should be created');
            System.assertEquals(true, adminUsers[0].IsActive, 'Admin user should be active');
        }
    }
    
    /**
     * @description Test createTenantAdminUserPersonas method
     */
    @IsTest
    static void testCreateTenantAdminUserPersonas() {
        User testUser = getTestUser();
        
        // Assign SkipRecordAssignTenantId permission set
        TstAccountUtil.assignSkipRecordAssignTenantIdPermission(testUser.Id);
        
        System.runAs(testUser) {
            // First create tenant
            AnonApexClassP1.TenantSetupConfiguration config = new AnonApexClassP1.TenantSetupConfiguration();
            config.tenantName = 'Test Anon Tenant 3';
            config.tenantId = 'TESTANONTENANT003';
            config.marketSegment = 'Primary Care';
            
            AnonApexClassP1.configureTenantAdminSetup(config);
            
            // Setup tenant admin user
            String tenantAdminUserSetup = '{"externalId":"DefaultTenantOrgAdminTESTANON003","isActive":true,"firstName":"Jane","lastName":"Doe","email":"jane.doe@testanon.com","profileName":"System Administrator","timezoneSidKey":"Australia/Sydney","localeSidKey":"en_AU","emailEncodingKey":"UTF-8","languageLocaleKey":"en_US","personaApiNames":["OrganisationAdministrator"]}';
            Group publicGroup = TstOrgSetup.getGroupRecord(config.tenantId);
            TstAccountUtil.addUserToGroup(testUser.Id, publicGroup.Id);
            AnonApexClassP1.setupTenantAdminUser('TESTANONTENANT003', tenantAdminUserSetup);
            
            // Create tenant admin user personas
            Test.startTest();
            AnonApexClassP1.createTenantAdminUserPersonas('TESTANONTENANT003', tenantAdminUserSetup, config);
            Test.stopTest();
            
            // Verify user personas were created
            List<UserPersona__c> userPersonas = TstOrgSetup.getPersonaRecord('DefaultTenantOrgAdminTESTANON003');
            System.assertEquals(1, userPersonas.size(), 'UserPersona should be created');
            System.assertNotEquals(null, userPersonas[0].PersonAccount__c, 'PersonAccount should be created');
            System.assertEquals('Completed', userPersonas[0].Status__c, 'UserPersona status should be Completed');
        }
    }
    
    /**
     * @description Test deactivateTenantAdminUser method
     */
    @IsTest
    static void testDeactivateTenantAdminUser() {
        User testUser = getTestUser();
        
        // Assign SkipRecordAssignTenantId permission set
        TstAccountUtil.assignSkipRecordAssignTenantIdPermission(testUser.Id);
        
        System.runAs(testUser) {
            // First create tenant
            AnonApexClassP1.TenantSetupConfiguration config = new AnonApexClassP1.TenantSetupConfiguration();
            config.tenantName = 'Test Anon Tenant 4';
            config.tenantId = 'TESTANONTENANT004';
            config.marketSegment = 'Primary Care';
            
            AnonApexClassP1.configureTenantAdminSetup(config);
            Group publicGroup = TstOrgSetup.getGroupRecord(config.tenantId);
            TstAccountUtil.addUserToGroup(testUser.Id, publicGroup.Id);
            
            // Setup tenant admin user
            String tenantAdminUserSetupActive = '{"externalId":"DefaultTenantOrgAdminTESTANON004","isActive":true,"firstName":"Bob","lastName":"Jones","email":"bob.jones@testanon.com","profileName":"System Administrator","timezoneSidKey":"Australia/Sydney","localeSidKey":"en_AU","emailEncodingKey":"UTF-8","languageLocaleKey":"en_US","personaApiNames":["OrganisationAdministrator"]}';
            
            AnonApexClassP1.setupTenantAdminUser('TESTANONTENANT004', tenantAdminUserSetupActive);
            AnonApexClassP1.createTenantAdminUserPersonas('TESTANONTENANT004', tenantAdminUserSetupActive, config);
            
            // Verify user is active
            List<User> activeUsers = [SELECT Id, IsActive FROM User WHERE ExternalId__c = 'DefaultTenantOrgAdminTESTANON004'];
            System.assertEquals(1, activeUsers.size(), 'Admin user should exist');
            System.assertEquals(true, activeUsers[0].IsActive, 'Admin user should be active initially');
            
            // Deactivate tenant admin user
            String tenantAdminUserSetupInactive = '{"externalId":"DefaultTenantOrgAdminTESTANON004","isActive":true,"firstName":"Bob","lastName":"Jones","email":"bob.jones@testanon.com","profileName":"System Administrator","timezoneSidKey":"Australia/Sydney","localeSidKey":"en_AU","emailEncodingKey":"UTF-8","languageLocaleKey":"en_US","personaApiNames":["OrganisationAdministrator"]}';
            
            Test.startTest();
            AnonApexClassP1.deactivateTenantAdminUser('TESTANONTENANT004', tenantAdminUserSetupInactive);
            Test.stopTest();
            
            // Verify user status updated
            List<User> updatedUsers = [SELECT Id, IsActive, PersonAccountID__c FROM User WHERE ExternalId__c = 'DefaultTenantOrgAdminTESTANON004'];
            System.assertEquals(1, updatedUsers.size(), 'Admin user should still exist');
            System.assertNotEquals(null, updatedUsers[0].PersonAccountID__c, 'PersonAccount should be linked to user');
        }
    }

    /**
     * @description Get test user
     * @return Test user
     */
    private static User getTestUser(){
        return [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
    }
}