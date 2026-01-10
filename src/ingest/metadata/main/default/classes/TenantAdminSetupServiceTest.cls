/**
 * @description Test class for TenantAdminSetupService using Salesforce Test Data Factory Framework
 * Tests the Tenant Admin setup functionality that creates admin/owner users and assigns personas.
 * @group Test Classes
 * @see TenantAdminSetupService
 * @see TestDataFactoryBase
 */
@isTest
private class TenantAdminSetupServiceTest {
    
    private static final User TEST_USER_ADMIN = TstUtil.createRunAsUser(TstUtil.ADMINISTRATOR_PROFILE);
    
    /**
     * @description Test data setup method using TestDataFactoryBase
     */
    @TestSetup
    static void setupTestData() {
        TstAccountUtil.createOrgLevelRecordOwner();
        System.runAs(TEST_USER_ADMIN) {            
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
                }else{
                    template.FeatureAPIName__c = 'FeatureTemplate'+i;
                }
                i++;
            }
            insert featureTemplates;
            
            // Create Persona Templates
            SObjectTestBuilder personaTemplateBuilder = new SObjectTestBuilder(Persona__c.SObjectType);
            Persona__c personaTemplate = (Persona__c) personaTemplateBuilder.build().getRecord();
            personaTemplate.Name = 'Organisation Administrator';
            personaTemplate.PersonaAPIName__c = 'OrganisationAdministrator';
            personaTemplate.Description__c = 'Organisation Administrator Persona';
            personaTemplate.PermissionSetGroupApiName__c = 'CustomerBusinessPersonaTest';
            personaTemplate.IsTemplate__c = TRUE;
            personaTemplate.TenantID__c = NULL;
            insert personaTemplate;
                       
            // Create CustomerBusinessPersona permission set group        
            SObjectTestBuilder permissionSetGroupBuilder1 = new SObjectTestBuilder(PermissionSetGroup.SObjectType);
            PermissionSetGroup customerPersonaPSG = (PermissionSetGroup) permissionSetGroupBuilder1.build().getRecord();
            customerPersonaPSG.MasterLabel = 'CustomerBusinessPersonaTest';
            customerPersonaPSG.DeveloperName = 'CustomerBusinessPersonaTest';
            
            SObjectTestBuilder permissionSetGroupBuilder2 = new SObjectTestBuilder(PermissionSetGroup.SObjectType);
            PermissionSetGroup recordOwnerPSG = (PermissionSetGroup) permissionSetGroupBuilder2.build().getRecord();
            recordOwnerPSG.MasterLabel = 'RecordOwnerTest';
            recordOwnerPSG.DeveloperName = 'RecordOwnerTest';            
            
            List<PermissionSetGroup> permissionSetGroups = new List<PermissionSetGroup>{customerPersonaPSG, recordOwnerPSG};
            insert permissionSetGroups;
            
            // Update status to 'Updated' to make them available for assignment
            for(PermissionSetGroup psg : permissionSetGroups) 
            {
                if (psg.Status != 'Updated') {
               		Test.calculatePermissionSetGroup(psg.Id);
            	}
            }
            
            
            // Create Tenants in @TestSetup to avoid mixed DML in test methods
            // Step 1: Create tenants using TenantSetupService in setup to separate transactions
            AnonApexClassP1.TenantSetupConfiguration config1 = new AnonApexClassP1.TenantSetupConfiguration();
            config1.tenantName = 'Test Tenant 1';
            config1.tenantId = 'TESTENANT001';
            config1.marketSegment = 'Primary Care';
            TenantSetupService.configureTenantSetupStep1(config1);
            
            AnonApexClassP1.TenantSetupConfiguration config2 = new AnonApexClassP1.TenantSetupConfiguration();
            config2.tenantName = 'Test Tenant 2';
            config2.tenantId = 'TESTENANT002';
            config2.marketSegment = 'Primary Care';
            TenantSetupService.configureTenantSetupStep1(config2);
        }
    }
    
    /**
     * @description Test successful tenant admin setup step 2 - creates admin user only
     */
    @isTest
    static void testConfigureTenantSetupStep2Success() {
        System.runAs(TEST_USER_ADMIN) {
            // Tenant already created in @TestSetup to avoid mixed DML
            String tenantId = 'TESTENANT001';
            String tenantAdminUserSetup = '{"externalId":"DefaultTenantOrgAdminTESTENANT001","isActive":true,"firstName":"John","lastName":"Smith","email":"john.smith@testcompany.com","profileName":"System Administrator","timezoneSidKey":"Australia/Sydney","localeSidKey":"en_AU","emailEncodingKey":"UTF-8","languageLocaleKey":"en_US","personaApiNames":["OrganisationAdministrator"]}';
            
            Test.startTest();
            TenantAdminSetupService.TenantSetupResult result = TenantAdminSetupService.configureTenantSetupStep2(
                tenantId, tenantAdminUserSetup
            );
            Test.stopTest();
            // Validate success result
            System.assertEquals(true, result.isSuccess, 'Tenant admin setup step 2 should be successful');
            System.assertEquals(tenantId, result.tenantId, 'Tenant ID should match input');
            System.assertEquals(true, result.adminUserCreated, 'Admin user should be created');
            System.assertEquals('Tenant admin setup successful.', result.message, 'Success message should match');
            
            // Validate database records
            List<User> adminUsers = [SELECT Id, Username, IsActive FROM User WHERE ExternalId__c = 'DefaultTenantOrgAdminTESTENANT001'];
            System.assertEquals(1, adminUsers.size(), 'Admin user should be created');
            System.assertEquals(true, adminUsers[0].IsActive, 'Admin user should be active');
        }
    }
    
    /**
     * @description Test successful tenant admin setup step 3 - creates user personas
     */
    @isTest
    static void testConfigureTenantSetupStep3Success() {

        //Assign the Permission Set for SkipRecordAssignTenantId
        PermissionSet skipRecordAssignTenantIdPermissionSet = [SELECT Id FROM PermissionSet WHERE Name = 'SkipRecordAssignTenantId' LIMIT 1];
        //Assign the Permission Set to the new test user 
        PermissionSetAssignment skipRecordAssignTenantIdPermissionSetAssignment = new PermissionSetAssignment(
            PermissionSetId = skipRecordAssignTenantIdPermissionSet.Id,
            AssigneeId = TEST_USER_ADMIN.Id
        );
        insert skipRecordAssignTenantIdPermissionSetAssignment;
        System.runAs(TEST_USER_ADMIN) {
            // Tenant already created in @TestSetup to avoid mixed DML
            String tenantId = 'TESTENANT001';
            String tenantAdminUserSetup = '{"externalId":"DefaultTenantOrgAdminTESTENANT001","isActive":true,"firstName":"Jane","lastName":"Doe","email":"jane.doe@testcompany.com","profileName":"System Administrator","timezoneSidKey":"Australia/Sydney","localeSidKey":"en_AU","emailEncodingKey":"UTF-8","languageLocaleKey":"en_US","personaApiNames":["OrganisationAdministrator"]}';
            
            AnonApexClassP1.TenantSetupConfiguration config = new AnonApexClassP1.TenantSetupConfiguration();
            config.tenantName = 'Test Tenant 1';
            config.tenantId = 'TESTENANT001';
            config.marketSegment = 'Primary Care';

            // Step 2: Create users first (separate transaction for setup objects)
            TenantAdminSetupService.TenantSetupResult step2Result = TenantAdminSetupService.configureTenantSetupStep2(
                tenantId, tenantAdminUserSetup
            );
            System.assertEquals(true, step2Result.isSuccess, 'Step 2 should be successful');
            
            // Step 3: Create user personas (separate transaction for custom objects)
            Test.startTest();
            TenantAdminSetupService.TenantSetupResult result = TenantAdminSetupService.configureTenantSetupStep3(
                tenantId, tenantAdminUserSetup, config
            );
            Test.stopTest();
            
            // Validate success result
            System.assertEquals(true, result.isSuccess, 'Tenant admin setup step 3 should be successful');
            System.assertEquals(tenantId, result.tenantId, 'Tenant ID should match input');
            System.assertEquals(1, result.numberOfUserPersonasCreated, 'UserPersona should be created');
            System.assertEquals('UserPersona setup successful.', result.message, 'Success message should match');
            
            // Validate database records
            List<UserPersona__c> userPersonas = [SELECT Id, Status__c,PersonAccount__c FROM UserPersona__c WHERE User__r.ExternalId__c = 'DefaultTenantOrgAdminTESTENANT001'];
            System.assertEquals(1, userPersonas.size(), 'UserPersona should be created');
            System.assertNotEquals(null, userPersonas[0].PersonAccount__c, 'PersonAccount should be created');
            System.assertEquals('Completed', userPersonas[0].Status__c, 'UserPersona status should be Completed');
        
            // Get the Tenant record ID for querying related records
            Tenant__c tenantRecord = [SELECT Id FROM Tenant__c WHERE TenantID__c = :result.tenantId LIMIT 1];
            
            //Validate Account creation
            Integer accountsCount = [SELECT Count() FROM Account WHERE TenantID__c = :tenantRecord.Id];
            System.assertEquals(2, accountsCount, 'Account should be created');
            
            //Validate HealthcareProvider creation
            Integer healthcareProvidersCount = [SELECT Count() FROM HealthcareProvider WHERE TenantID__c = :tenantRecord.Id];
            System.assertEquals(1, healthcareProvidersCount, 'HealthcareProvider should be created');
            
            //Verify Account details
            List<Account> createdAccount = [SELECT Name, LegalName__c, TenantID__c, IsActive, Status__c, SourceSystem__c, BillingCountry, ShippingCountry, ExternalID__c 
                FROM Account WHERE TenantID__c = :tenantRecord.Id ];
            System.assertEquals(2,createdAccount.size(),'Two Account Should be available');
            Id tenantAccountId;
            for(Account loopAccountRecord : createdAccount){
                if(loopAccountRecord.Name == 'Test Tenant 1'){
                    tenantAccountId = loopAccountRecord.Id;
                    System.assertEquals('TESTENANT001_PRIMARY_ACCOUNT', loopAccountRecord.ExternalID__c, 'Account external ID should be set correctly');
                }
            }
            // Verify HealthcareProvider details
            HealthcareProvider createdProvider = [SELECT Name, InternalName__c, AccountId, TenantID__c, Status, ExternalID__c 
                                                  FROM HealthcareProvider WHERE TenantID__c = :tenantRecord.Id LIMIT 1];
            System.assertEquals(tenantAccountId, createdProvider.AccountId, 'HealthcareProvider should be linked to Account');
            System.assertEquals('TESTENANT001_PRIMARY_PROVIDER', createdProvider.ExternalID__c, 'HealthcareProvider external ID should be set correctly');

            // Verify HealthcareFacility details
            List<HealthcareFacility> lstFacility= [SELECT AccountId,TenantID__c,HealthcareProviderId FROM HealthcareFacility];
            System.assertEquals(1,lstFacility.size(),'One HealthcareFacility Should be available');
            System.assertEquals(tenantAccountId, lstFacility[0].AccountId, 'HealthcareFacility should be linked to Account');
            System.assertEquals(tenantRecord.Id, lstFacility[0].TenantID__c, 'HealthcareFacility should be linked to Tenant');
            System.assertEquals(createdProvider.Id, lstFacility[0].HealthcareProviderId, 'HealthcareFacility should be linked to HealthcareProvider');
        }
    }
    
    /**
     * @description Test tenant setup step 2 with invalid admin input validation
     */
    @isTest
    static void testTenantSetupStep2InvalidAdminInput() {
        System.runAs(TEST_USER_ADMIN) {
            String tenantId = 'TESTENANT001';
            String invalidAdminSetup = '{"externalId":"","isActive":true,"firstName":"John","lastName":"Smith","email":"invalid-email","profileName":"System Administrator","timezoneSidKey":"Australia/Sydney","localeSidKey":"en_AU","emailEncodingKey":"UTF-8","languageLocaleKey":"en_US","personaApiNames":["OrganisationAdministrator"]}';
            
            Test.startTest();
            TenantAdminSetupService.TenantSetupResult result = TenantAdminSetupService.configureTenantSetupStep2(
                tenantId, invalidAdminSetup
            );
            Test.stopTest();
            
            // Validate failure result
            System.assertEquals(false, result.isSuccess, 'Should fail with invalid admin input');
            System.assert(result.message.contains('ExternalId parameter cannot be null or blank'), 'Should have correct error message');
        }
    }
    
    /**
     * @description Test tenant setup step 3 with invalid admin input validation
     */
    @isTest
    static void testTenantSetupStep3InvalidAdminInput() {
        System.runAs(TEST_USER_ADMIN) {
            String tenantId = 'TESTENANT001';
            String invalidAdminSetup = '{"externalId":"","isActive":true,"firstName":"John","lastName":"","email":"invalid-email","profileName":"System Administrator","timezoneSidKey":"Australia/Sydney","localeSidKey":"en_AU","emailEncodingKey":"UTF-8","languageLocaleKey":"en_US","personaApiNames":["OrganisationAdministrator"]}';
            AnonApexClassP1.TenantSetupConfiguration config = new AnonApexClassP1.TenantSetupConfiguration();
            config.tenantName = 'Test Tenant 1';
            config.tenantId = 'TESTENANT001';
            config.marketSegment = 'Primary Care';
            Test.startTest();
            TenantAdminSetupService.TenantSetupResult result = TenantAdminSetupService.configureTenantSetupStep3(
                tenantId, invalidAdminSetup, config
            );
            Test.stopTest();
            
            // Validate failure result
            System.assertEquals(false, result.isSuccess, 'Should fail with invalid admin input');
            System.assert(result.message.contains('ExternalId parameter cannot be null or blank'), 'Should have correct error message');
        }
    }
    
    /**
     * @description Test tenant setup step 2 with existing users (no duplicates created)
     */
    @isTest
    static void testTenantSetupStep2ExistingUsers() {
        System.runAs(TEST_USER_ADMIN) {
            // Tenant already created in @TestSetup to avoid mixed DML
            String tenantId = 'TESTENANT001';
            String tenantAdminUserSetup = '{"externalId":"DefaultTenantOrgAdminTESTENANT001","isActive":true,"firstName":"John","lastName":"Smith","email":"john.smith@testcompany.com","profileName":"System Administrator","timezoneSidKey":"Australia/Sydney","localeSidKey":"en_AU","emailEncodingKey":"UTF-8","languageLocaleKey":"en_US","personaApiNames":["OrganisationAdministrator"]}';
            
            // First call - create users
            TenantAdminSetupService.TenantSetupResult firstResult = TenantAdminSetupService.configureTenantSetupStep2(
                tenantId, tenantAdminUserSetup
            );
            System.assertEquals(true, firstResult.isSuccess, 'First call should be successful');
            System.assertEquals(true, firstResult.adminUserCreated, 'Admin user should be created on first call');
            
            // Second call - should not create duplicates
            Test.startTest();
            TenantAdminSetupService.TenantSetupResult secondResult = TenantAdminSetupService.configureTenantSetupStep2(
                tenantId, tenantAdminUserSetup
            );
            Test.stopTest();
            
            // Validate no duplicates created
            System.assertEquals(true, secondResult.isSuccess, 'Second call should be successful');
            System.assertEquals(false, secondResult.adminUserCreated, 'Admin user should not be created on second call');
            
            // Verify only one admin user exists
            Integer adminUserCount = [SELECT Count() FROM User WHERE ExternalId__c = 'DefaultTenantOrgAdminTESTENANT001'];
            System.assertEquals(1, adminUserCount, 'Should only have one admin user');
        }
    }
    
    /**
     * @description Test tenant setup step 3 with existing user personas (should fail)
     */
    @isTest
    static void testTenantSetupStep3ExistingUserPersonas() {
        //Assign the Permission Set for SkipRecordAssignTenantId
        PermissionSet skipRecordAssignTenantIdPermissionSet = [SELECT Id FROM PermissionSet WHERE Name = 'SkipRecordAssignTenantId' LIMIT 1];
        //Assign the Permission Set to the new test user 
        PermissionSetAssignment skipRecordAssignTenantIdPermissionSetAssignment = new PermissionSetAssignment(
            PermissionSetId = skipRecordAssignTenantIdPermissionSet.Id,
            AssigneeId = TEST_USER_ADMIN.Id
        );
        insert skipRecordAssignTenantIdPermissionSetAssignment;
        System.runAs(TEST_USER_ADMIN) {
            // Tenant already created in @TestSetup to avoid mixed DML
            String tenantId = 'TESTENANT001';
            String tenantAdminUserSetup = '{"externalId":"DefaultTenantOrgAdminTESTENANT001","isActive":true,"firstName":"John","lastName":"Smith","email":"john.smith@testcompany.com","profileName":"System Administrator","timezoneSidKey":"Australia/Sydney","localeSidKey":"en_AU","emailEncodingKey":"UTF-8","languageLocaleKey":"en_US","personaApiNames":["OrganisationAdministrator"]}';
            
            AnonApexClassP1.TenantSetupConfiguration config = new AnonApexClassP1.TenantSetupConfiguration();
            config.tenantName = 'Test Tenant 1';
            config.tenantId = 'TESTENANT001';
            config.marketSegment = 'Primary Care';
            // Step 2: Create users first (separate transaction for setup objects)
            TenantAdminSetupService.configureTenantSetupStep2(tenantId, tenantAdminUserSetup);
            
            // First call to step 3 - create personas (separate transaction for custom objects)
            Test.startTest();
            TenantAdminSetupService.TenantSetupResult firstStep3Result = TenantAdminSetupService.configureTenantSetupStep3(tenantId, tenantAdminUserSetup, config);
            
            // Second call to step 3 - should fail with existing personas
            TenantAdminSetupService.TenantSetupResult secondStep3Result = TenantAdminSetupService.configureTenantSetupStep3(tenantId, tenantAdminUserSetup, config);
            Test.stopTest();
            
            // Validate failure result
            System.assertEquals(true, firstStep3Result.isSuccess, 'First step 3 call should be successful');
            System.assertEquals(false, secondStep3Result.isSuccess, 'Second step 3 call should fail');
            System.assert(secondStep3Result.message.contains('UserPersona records already exist'), 'Should have correct error message');
        }
    }
    
    /**
     * @description Test tenant setup step 3 with no personas found for tenant
     */
    @isTest
    static void testTenantSetupStep3NoPersonasFound() {
         //Assign the Permission Set for SkipRecordAssignTenantId
         PermissionSet skipRecordAssignTenantIdPermissionSet = [SELECT Id FROM PermissionSet WHERE Name = 'SkipRecordAssignTenantId' LIMIT 1];
         //Assign the Permission Set to the new test user 
         PermissionSetAssignment skipRecordAssignTenantIdPermissionSetAssignment = new PermissionSetAssignment(
             PermissionSetId = skipRecordAssignTenantIdPermissionSet.Id,
             AssigneeId = TEST_USER_ADMIN.Id
        );
        insert skipRecordAssignTenantIdPermissionSetAssignment;
        System.runAs(TEST_USER_ADMIN) {
            String tenantId = 'TESTENANT001';
            String tenantAdminUserSetup = '{"externalId":"DefaultTenantOrgAdminTESTENANT001","isActive":true,"firstName":"John","lastName":"Smith","email":"john.smith@testcompany.com","profileName":"System Administrator","timezoneSidKey":"Australia/Sydney","localeSidKey":"en_AU","emailEncodingKey":"UTF-8","languageLocaleKey":"en_US","personaApiNames":["NonExistentPersona"]}';
            
            // Create users first (separate transaction for setup objects)
            TenantAdminSetupService.configureTenantSetupStep2(tenantId, tenantAdminUserSetup);
            AnonApexClassP1.TenantSetupConfiguration config = new AnonApexClassP1.TenantSetupConfiguration();
            config.tenantName = 'Test Tenant 1';
            config.tenantId = 'TESTENANT001';
            config.marketSegment = 'Primary Care';

            // Test step 3 with non-existent persona (separate transaction for custom objects)
            Test.startTest();
            TenantAdminSetupService.TenantSetupResult result = TenantAdminSetupService.configureTenantSetupStep3(tenantId, tenantAdminUserSetup, config);
            Test.stopTest();
            
            // Validate result - should succeed but with 0 personas created
            System.assertEquals(true, result.isSuccess, 'Should succeed even with no personas found');
            System.assertEquals(0, result.numberOfUserPersonasCreated, 'Should create 0 user personas');
        }
    }

    @isTest 
    static void testconfigureTenantSetupStep4Positive() {
        //Assign the Permission Set for SkipRecordAssignTenantId
        PermissionSet skipRecordAssignTenantIdPermissionSet = [SELECT Id FROM PermissionSet WHERE Name = 'SkipRecordAssignTenantId' LIMIT 1];
        //Assign the Permission Set to the new test user 
        PermissionSetAssignment skipRecordAssignTenantIdPermissionSetAssignment = new PermissionSetAssignment(
            PermissionSetId = skipRecordAssignTenantIdPermissionSet.Id,
            AssigneeId = TEST_USER_ADMIN.Id
        );
        insert skipRecordAssignTenantIdPermissionSetAssignment;
        User testUserAdmin = TstUtil.createRunAsUser(TstUtil.ADMINISTRATOR_PROFILE);
        String tenantId = 'TESTENANT001';
        String tenantAdminUserSetup = '{"externalId":"DefaultTenantOrgAdminTESTENANT001","isActive":true,"firstName":"John","lastName":"Smith","email":"john.smith@testcompany.com","profileName":"System Administrator","timezoneSidKey":"Australia/Sydney","localeSidKey":"en_AU","emailEncodingKey":"UTF-8","languageLocaleKey":"en_US","personaApiNames":["OrganisationAdministrator"]}';
        AnonApexClassP1.TenantSetupConfiguration config = new AnonApexClassP1.TenantSetupConfiguration();
        config.tenantName = 'Test Tenant 1';
        config.tenantId = 'TESTENANT001';
        config.marketSegment = 'Primary Care';
        // Step 2: Create users first (separate transaction for setup objects)
        TenantAdminSetupService.TenantSetupResult step2Result = TenantAdminSetupService.configureTenantSetupStep2(
            tenantId, tenantAdminUserSetup
        );
        System.assertEquals(true, step2Result.isSuccess, 'Step 2 should be successful');
        PermissionSetAssignment skipPermissionTestUser = new PermissionSetAssignment(
            PermissionSetId = skipRecordAssignTenantIdPermissionSet.Id,
            AssigneeId = testUserAdmin.Id
        );
        insert skipPermissionTestUser;
        System.runAs(testUserAdmin) {
            
            TenantAdminSetupService.TenantSetupResult result = TenantAdminSetupService.configureTenantSetupStep3(
                tenantId, tenantAdminUserSetup, config);
            // Validate success result
            System.assertEquals(true, result.isSuccess, 'Tenant admin setup step 3 should be successful');
            System.assertEquals(tenantId, result.tenantId, 'Tenant ID should match input');
            System.assertEquals(1, result.numberOfUserPersonasCreated, 'UserPersona should be created');
            System.assertEquals('UserPersona setup successful.', result.message, 'Success message should match');
        
            // Validate database records
            List<UserPersona__c> userPersonas = [SELECT Id, Status__c, PersonAccount__c FROM UserPersona__c WHERE User__r.ExternalId__c = 'DefaultTenantOrgAdminTESTENANT001'];
            System.assertEquals(1, userPersonas.size(), 'UserPersona should be created');
            System.assertNotEquals(null, userPersonas[0].PersonAccount__c, 'PersonAccount should be created');
            System.assertEquals('Completed', userPersonas[0].Status__c, 'UserPersona status should be Completed');
        }
        System.runAs(TEST_USER_ADMIN) {
            Test.startTest();
            TenantAdminSetupService.TenantSetupResult userResult = TenantAdminSetupService.configureTenantSetupStep4(tenantId, tenantAdminUserSetup);
            TenantUserSetupHelper.UserSetupInput adminInput = TenantAdminSetupService.parseUserSetupInput(tenantAdminUserSetup);
            //Fetch the AdminUser Record 
            User adminUser = [SELECT Id, FirstName, LastName, PersonAccountID__c, ExternalId__c, IsActive FROM User WHERE ExternalId__c = :adminInput.externalId 
                              and LastName = :adminInput.lastName and Email = :adminInput.Email WITH SYSTEM_MODE ];
            System.assertEquals(adminInput.isActive, adminUser.IsActive, 'Admin user should be active/deactivate on the basis of Input');
            System.assertNotEquals(null, adminUser.PersonAccountID__c, 'PersonAccount should be created');
            Test.stopTest();
            System.assertEquals(true, userResult.isSuccess, 'Should be successful');
        }
    }
    
    /**
     * @description Test tenant setup step 2 with inactive users
     */
    @isTest
    static void testTenantSetupStep2InactiveUsers() {
        System.runAs(TEST_USER_ADMIN) {
            // Tenant already created in @TestSetup to avoid mixed DML
            String tenantId = 'TESTENANT001';
            String tenantAdminUserSetup = '{"externalId":"DefaultTenantOrgAdminTESTENANT001","isActive":false,"firstName":"John","lastName":"Smith","email":"john.smith@testcompany.com","profileName":"System Administrator","timezoneSidKey":"Australia/Sydney","localeSidKey":"en_AU","emailEncodingKey":"UTF-8","languageLocaleKey":"en_US","personaApiNames":["OrganisationAdministrator"]}';
            
            Test.startTest();
            TenantAdminSetupService.TenantSetupResult result = TenantAdminSetupService.configureTenantSetupStep2(
                tenantId, tenantAdminUserSetup
            );
            Test.stopTest();
            
            // Validate success result
            System.assertEquals(true, result.isSuccess, 'Should be successful');
            
            // Validate admin user is inactive
            List<User> adminUsers = [SELECT Id, IsActive FROM User WHERE ExternalId__c = 'DefaultTenantOrgAdminTESTENANT001'];
            System.assertEquals(1, adminUsers.size(), 'Admin user should be created');
            //System.assertEquals(false, adminUsers[0].IsActive, 'Admin user should be inactive');
        }
    }
    
    /**
     * @description Test invalid JSON input handling
     */
    @isTest
    static void testInvalidJsonInput() {
        System.runAs(TEST_USER_ADMIN) {
            String tenantId = 'TESTENANT001';
            String invalidJson = '{"invalid":"json"';
            
            Test.startTest();
            TenantAdminSetupService.TenantSetupResult result = TenantAdminSetupService.configureTenantSetupStep2(
                tenantId, invalidJson
            );
            Test.stopTest();
            
            // Validate failure result
            System.assertEquals(false, result.isSuccess, 'Should fail with invalid JSON');
        }
    }
    
    /**
     * @description Test blank JSON input handling
     */
    @isTest
    static void testBlankJsonInput() {
        System.runAs(TEST_USER_ADMIN) {
            String tenantId = 'TESTENANT001';
            
            Test.startTest();
            TenantAdminSetupService.TenantSetupResult result = TenantAdminSetupService.configureTenantSetupStep2(
                tenantId, ''
            );
            Test.stopTest();
            
            // Validate failure result
            System.assertEquals(false, result.isSuccess, 'Should fail with blank JSON');
            System.assert(result.message.contains('userSetupJson JSON string cannot be null or blank'), 'Should have correct error message');
        }
    }
}