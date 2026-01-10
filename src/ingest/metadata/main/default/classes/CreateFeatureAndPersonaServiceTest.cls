/**
 * @description Test class for CreateFeatureAndPersonaService using Salesforce Test Data Factory Framework
 * Tests the Feature and Persona Test creation functionality that creates Features and Personas Templates.
 * @group Test Classes
 * @see CreateFeatureAndPersonaService
 * @see TestDataFactoryBase
 */
@isTest
private class CreateFeatureAndPersonaServiceTest {
    
    // Test Constants
    private static final String TEST_TENANT_ID = 'TENANTADMIN001';
    
    /**
     * @description Test setup method to create test data following framework patterns
     * Uses TstUtil for consistent test user creation
     */
    @TestSetup
    private static void setupTestData() {
        // Create test user with tenant ID using framework
        TstUtil.createRunAsUser(
            TstBase.CUSTOMER_BUSINESS_PERSONA_PROFILE,
            new List<String>{'ManageUsersAndAccessBase', 'ManageUsersAndAccessStd'},
            new Map<String, Object>{
                'th_dev__TenantID__c' => TEST_TENANT_ID,
                'LastName' => 'Owner'+TEST_TENANT_ID
            }
        );
    }
    
    /**
     * @description Test creation of Feature and Persona Templates
     */
	@IsTest
	static void testCreateFeaturesAndPersonas() {
        // Get test user from setup
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
		String feature = '[{"Name":"Manage Users and Access","FeatureAPIName":"ManageUsersAndAccess","PermissionSetAPINames":"ManageUsersAndAccessBase, ManageUsersAndAccessStd","Description":"Access to the User Management component in the Business Admin Console.","IsTemplate":true,"MarketSegment":"Primary Care;Population health","IsPublicGroupFeature":false,"GroupLevel1":"Test","GroupLevel2":"Test","GroupLevel2Description":"Test","GroupLevel2Category":"Create"},{"Name":"Default Tenant Level","FeatureAPIName":"DefaultTenantLevelPublicGroup","PermissionSetAPINames":"","Description":"This is the default tenant-level public group used to share all records in this tenant.","IsTemplate":true,"MarketSegment":"Primary Care;Population health","IsPublicGroupFeature":true,"GroupLevel1":"Test","GroupLevel2":"Test","GroupLevel2Description":"Test","GroupLevel2Category":"Create"}]';
    	String persona = '[{"Name":"Organisation Administrator","PersonaAPIName":"OrganisationAdministrator","PermissionSetGroupApiName":"OrganisationAdministrator","IsTemplate":true,"Description":"Customer Organisation Admin"}]';
		CreateFeatureAndPersonaService.UpsertResponse response;
		System.runAs(testUser) {
		Test.startTest();
        
			response = CreateFeatureAndPersonaService.upsertFeaturesAndPersonas(feature, persona);
		Test.stopTest();
       
        Integer queryResultF = [SELECT Count() FROM Feature__c WHERE IsTemplate__c = TRUE];
        
		System.assertEquals(2,queryResultF, 'Feature Creation successful');
		
		// Assert group field values
		Feature__c featureRecord = [SELECT GroupLevel1__c, GroupLevel2__c, GroupLevel2Description__c, GroupLevel2Category__c FROM Feature__c WHERE FeatureAPIName__c = 'ManageUsersAndAccess' AND IsTemplate__c = TRUE WITH SYSTEM_MODE LIMIT 1];
		System.assertEquals('Test', featureRecord.GroupLevel1__c, 'GroupLevel1 should be set to Test');
		System.assertEquals('Test', featureRecord.GroupLevel2__c, 'GroupLevel2 should be set to Test');
		System.assertEquals('Test', featureRecord.GroupLevel2Description__c, 'GroupLevel2Description should be set to Test');
		System.assertEquals('Create', featureRecord.GroupLevel2Category__c, 'GroupLevel2Category should be set to Create');
		}
	}
	
	@IsTest
    static void testMalformedJsonFeature() {
        // Get test user from setup
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        String badFeatureJson = '[{"Name":"Manage Users and access Test"'; // missing closing braces/bracket
        String persona = '[]';
        CreateFeatureAndPersonaService.UpsertResponse response;
        System.runAs(testUser) {
            Test.startTest();
            
            response = CreateFeatureAndPersonaService.upsertFeaturesAndPersonas(badFeatureJson, persona);
            Test.stopTest();
        }
		Integer queryResult = [SELECT Count() FROM Feature__c WHERE IsTemplate__c = TRUE];
       
        System.assertEquals(0,queryResult , 'Malformed feature JSON should not create additional records, but setup data remains');

        // A log entry should exist with some exception message
        Nebula__LogEntry__c lastLog = [SELECT Id, Nebula__ExceptionMessage__c FROM Nebula__LogEntry__c ORDER BY CreatedDate DESC LIMIT 1];
        System.assertNotEquals(null, lastLog.Nebula__ExceptionMessage__c, 'Expected an exception to be logged for malformed JSON');
    }
    
    /**
     * @description Test Update of Feature Templates
     */
	@IsTest
	static void testUpsertFeaturesAndPersonas() {
        // Get test user from setup
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
		String feature = '[{"Name":"Manage Users and Access","FeatureAPIName":"ManageUsersAndAccess","PermissionSetAPINames":"ManageUsersAndAccessBase, ManageUsersAndAccessStd","Description":"Access to the User Management component in the Business Admin Console.","IsTemplate":true,"MarketSegment":"Primary Care;Population health","IsPublicGroupFeature":false,"GroupLevel1":"Test","GroupLevel2":"Test","GroupLevel2Description":"Test","GroupLevel2Category":"Create"},{"Name":"Default Tenant Level","FeatureAPIName":"DefaultTenantLevelPublicGroup","PermissionSetAPINames":"","Description":"This is the default tenant-level public group used to share all records in this tenant.","IsTemplate":true,"MarketSegment":"Primary Care;Population health","IsPublicGroupFeature":true,"GroupLevel1":"Test","GroupLevel2":"Test","GroupLevel2Description":"Test","GroupLevel2Category":"Create"}]';
    	String persona = '[{"Name":"Organisation Administrator","PersonaAPIName":"OrganisationAdministrator","PermissionSetGroupApiName":"OrganisationAdministrator","IsTemplate":true,"Description":"Customer Organisation Admin"}]';
		CreateFeatureAndPersonaService.UpsertResponse response;
        System.runAs(testUser) {
		Test.startTest();
        
		response=CreateFeatureAndPersonaService.upsertFeaturesAndPersonas(feature, persona);
		Test.stopTest();
		}
		
		Integer queryResultF = [SELECT Count() FROM Feature__c WHERE IsTemplate__c = TRUE];
        Integer queryResultP = [SELECT Count() FROM Persona__c WHERE IsTemplate__c = TRUE];
        Integer queryResult = queryResultF + queryResultP;
		System.assertEquals(3,queryResult , 'Feature Template creation Failed: Expected 3 but got ' + queryResult);
	}

    /**
     * @description Test Duplicate creation of Feature Templates
     */
	@IsTest
	static void testDupUpsertFeaturesAndPersonas() {
        // Get test user from setup
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
		String feature = '[{"Name":"Manage Users and Access","FeatureAPIName":"ManageUsersAndAccess","PermissionSetAPINames":"ManageUsersAndAccessBase, ManageUsersAndAccessStd","Description":"Access to the User Management component in the Business Admin Console.","IsTemplate":true,"MarketSegment":"Primary Care;Population health","IsPublicGroupFeature":false,"GroupLevel1":"Test","GroupLevel2":"Test","GroupLevel2Description":"Test","GroupLevel2Category":"Create"},{"Name":"Default Tenant Level","FeatureAPIName":"DefaultTenantLevelPublicGroup","PermissionSetAPINames":"","Description":"This is the default tenant-level public group used to share all records in this tenant.","IsTemplate":true,"MarketSegment":"Primary Care;Population health","IsPublicGroupFeature":true,"GroupLevel1":"Test","GroupLevel2":"Test","GroupLevel2Description":"Test","GroupLevel2Category":"Create"}]';
    	String persona = '[{"Name":"Organisation Administrator","PersonaAPIName":"OrganisationAdministrator","PermissionSetGroupApiName":"OrganisationAdministrator","IsTemplate":true,"Description":"Customer Organisation Admin"}]';
		CreateFeatureAndPersonaService.UpsertResponse response;
        System.runAs(testUser) {
		Test.startTest();
		response=CreateFeatureAndPersonaService.upsertFeaturesAndPersonas(feature, persona);
        response=CreateFeatureAndPersonaService.upsertFeaturesAndPersonas(feature, persona);
		Test.stopTest();
		}
		Integer queryResultF = [SELECT Count() FROM Feature__c WHERE IsTemplate__c = TRUE];
        Integer queryResultP = [SELECT Count() FROM Persona__c WHERE IsTemplate__c = TRUE];
        Integer queryResult = queryResultF + queryResultP;
		System.assertEquals(3,queryResult , 'Feature Template creation Failed: Expected 3 , but got ' + queryResult);
	}


    /**
     * @description Test Null values for inputs
     */
	@IsTest
	static void testUpsertFeaturesAndPersonasWithNullValue() {
        // Get test user from setup
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        	
         CreateFeatureAndPersonaService.UpsertResponse response;
        String feature = '';
    	String persona = '';
		System.runAs(testUser) {
		Test.startTest();
       
		response =CreateFeatureAndPersonaService.upsertFeaturesAndPersonas(feature, persona);
		Test.stopTest();
		}
		Integer queryResult = [SELECT Count() FROM Feature__c WHERE IsTemplate__c = TRUE];
		System.assertEquals(0, queryResult, 'Feature Template creation Failed: Expected 1 (setup data), but got ' + queryResult);
	}
    
    /**
     * @description Test catch block
     */
    @isTest
    static void upsertFeaturesAndPersonasCatchTest() {
        // Get test user from setup
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        String featurejson ='';
		String personajson ='';
        CreateFeatureAndPersonaService.UpsertResponse response;
        System.runAs(testUser) {
            Test.startTest();
                response=CreateFeatureAndPersonaService.upsertFeaturesAndPersonas(featurejson, personajson);
            Test.stopTest();
        }
        
        System.assertEquals(false, response.Success, 'Should fail with Feature/Persona Blank');
            System.assertEquals('Feature Json and Persona Json cannot be blank', 
                response.message,'Should have correct error message');      
	}
}