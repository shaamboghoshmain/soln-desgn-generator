@IsTest
private class AutoLoadTenantUserConfigFlowTest {
    
    private static final String FLOW_NAME = 'Auto_LoadTenantUserConfig';
    private static final String FLOW_NAME_WITH_NAMESPACE = 'th_dev__'.removeEnd('__');
    private static final String TENANTID = 'th_dev__'+'TenantID__c';
    private static final String TENANT_MAIN = 'Healthcare Tenant';
    private static final String TENANT_OTHER = 'Education Tenant';
    
    @TestSetup
    static void setup() {
        User runAsUser = [Select Id from User where Profile.Name = 'System Administrator' AND IsActive = True LIMIT 1];
        
        System.runAs(runAsUser) {
            // Create test Tenant records using framework
            SObjectTestBuilder mainTenantBuilder = new SObjectTestBuilder(Tenant__c.SObjectType);
            Tenant__c mainTenant = (Tenant__c) mainTenantBuilder.build().getRecord();
            mainTenant.Name = TENANT_MAIN;
            mainTenant.TenantID__c = 'HEALTHCARETENANT01';

            // Create other tenant            
            Tenant__c otherTenant = (Tenant__c) mainTenantBuilder.cloneInstance();
            otherTenant.Name = TENANT_OTHER;
            otherTenant.TenantID__c = 'EDUCATIONTENANT02';
            
            List<Tenant__c> tenants = new List<Tenant__c>{mainTenant, otherTenant};

            insert tenants;

            Id mainTenantRecordId = mainTenant.Id;
            Id otherTenantRecordId = otherTenant.Id;
            
            // Create test Persona records directly to ensure they're created properly
            // Non-template personas for main tenant (sorted: Admin, Standard, Viewer)
            SObjectTestBuilder adminPersonaBuilder = new SObjectTestBuilder(Persona__c.SObjectType);
            List<Persona__c> personasList = (List<Persona__c>) adminPersonaBuilder.build().buildList('Name', 7);
            
            personasList[0].Name = 'Admin Persona';
            personasList[0].PersonaAPIName__c = 'AdminPersona';
            personasList[0].Description__c = 'Administrator persona';
            personasList[0].TenantID__c = mainTenantRecordId;
            personasList[0].PermissionSetGroupApiName__c = 'AdminPSG';
            personasList[0].IsTemplate__c = false;

            personasList[1].Name = 'Standard Persona';
            personasList[1].PersonaAPIName__c = 'StandardPersona';
            personasList[1].Description__c = 'Standard user persona';
            personasList[1].TenantID__c = mainTenantRecordId;
            personasList[1].PermissionSetGroupApiName__c = 'StandardPSG';
            personasList[1].IsTemplate__c = false;

            personasList[2].Name = 'Viewer Persona';
            personasList[2].PersonaAPIName__c = 'ViewerPersona';
            personasList[2].Description__c = 'Read-only viewer persona';
            personasList[2].TenantID__c = mainTenantRecordId;
            personasList[2].PermissionSetGroupApiName__c = 'ViewerPSG';
            personasList[2].IsTemplate__c = false;
            
            personasList[3].Name = 'Template Admin';
            personasList[3].PersonaAPIName__c = 'TemplateAdmin';
            personasList[3].Description__c = 'Template for admin personas';
            personasList[3].TenantID__c = mainTenantRecordId;

            personasList[4].Name = 'Template User';
            personasList[4].PersonaAPIName__c = 'TemplateUser';
            personasList[4].Description__c = 'Template for user personas';
            personasList[4].TenantID__c = mainTenantRecordId;
            
            // Personas for other tenant (for data isolation testing)
            personasList[5].PersonaAPIName__c = 'OtherAdminPersona';
            personasList[5].Description__c = 'Admin persona for other tenant';
            personasList[5].TenantID__c = otherTenantRecordId;
            personasList[5].PermissionSetGroupApiName__c = 'OtherAdminPSG';
            personasList[5].IsTemplate__c = false;
            
            personasList[6].Name = 'Other Template';
            personasList[6].PersonaAPIName__c = 'OtherTemplate';
            personasList[6].Description__c = 'Template for other tenant';
            personasList[6].TenantID__c = otherTenantRecordId;
            insert personasList;
        }

        Tenant__c mainTenant = [SELECT Id,TenantID__c FROM Tenant__c WHERE Name = :TENANT_MAIN LIMIT 1];
        Tenant__c otherTenant = [SELECT Id,TenantID__c FROM Tenant__c WHERE Name = :TENANT_OTHER LIMIT 1];

		TstUtil.createRunAsUser(TstUtil.ADMINISTRATOR_PROFILE, new List<String>(), new Map<String, String>{
            'Email' => 'flowtest.maintenant@example.com', TENANTID => String.valueOf(mainTenant.TenantID__c)
        });
		TstUtil.createRunAsUser(TstUtil.ADMINISTRATOR_PROFILE, new List<String>(), new Map<String, String>{
            'Email' => 'flowtest.othertenant@example.com', TENANTID => String.valueOf(otherTenant.TenantID__c)
        });
    }
    
    @IsTest
    static void happyPathreturnsPersonasForUserTenant() {
        // Create user with main tenant
        User testUser = getUserWithTenant(TENANT_MAIN);
        System.runAs(testUser) {
			Tenant__c tn = [SELECT Id FROM Tenant__c WHERE Name = :TENANT_MAIN LIMIT 1];
            Test.startTest();
            // Execute the flow
            Flow.Interview flowInterview = Flow.Interview.createInterview( FLOW_NAME_WITH_NAMESPACE,
                FLOW_NAME, 
            new Map<String, Object>{'vTenantId' => tn.Id}
            );

            flowInterview.start();
            
            Test.stopTest();
            
            // Verify results
            List<Persona__c> results = (List<Persona__c>) flowInterview.getVariableValue('rcAllPersonas');
            
            System.assertNotEquals(null, results, 'Flow should return a collection');
            System.assertEquals(3, results.size(), 'Should return 3 non-template personas for main tenant');
            
            // Verify sorting (alphabetical by Name: Admin, Standard, Viewer)
            System.assertEquals('Admin Persona', results[0].Name, 'First persona should be Admin Persona');
            System.assertEquals('Standard Persona', results[1].Name, 'Second persona should be Standard Persona');
            System.assertEquals('Viewer Persona', results[2].Name, 'Third persona should be Viewer Persona');
            
            // Verify all results are non-templates and belong to correct tenant
            for (Persona__c persona : results) {
                System.assertEquals(false, persona.IsTemplate__c, 'All personas should be non-templates');
            }
        }
    }
    
    
    @IsTest
    static void onlyReturnsPersonasForUserTenant() {
        // Create user with other tenant
        User testUser = getUserWithTenant(TENANT_OTHER);
        
        System.runAs(testUser) {
			Tenant__c tn = [SELECT Id FROM Tenant__c WHERE Name = :TENANT_OTHER LIMIT 1];
            Test.startTest();
            
            Flow.Interview flowInterview = Flow.Interview.createInterview( FLOW_NAME_WITH_NAMESPACE,
                FLOW_NAME, 
                new Map<String, Object>{'vTenantId' => tn.Id}
            );
            flowInterview.start();
            
            Test.stopTest();
            
            List<Persona__c> results = (List<Persona__c>) flowInterview.getVariableValue('rcAllPersonas');
            
            System.assertNotEquals(null, results, 'Flow should return a collection');
            System.assertEquals(1, results.size(), 'Should return only 1 persona for other tenant');
            System.assertEquals('OtherAdminPersona', results[0].PersonaAPIName__c, 'Should return the correct persona API name');
            System.assertEquals(false, results[0].IsTemplate__c, 'Persona should not be a template');
        }
    }
    
    @IsTest
    static void excludesTemplatePersonas() {
        // Create user with main tenant
        User testUser = getUserWithTenant(TENANT_MAIN);
        
        System.runAs(testUser) {
			Tenant__c tn = [SELECT Id FROM Tenant__c WHERE Name = :TENANT_MAIN LIMIT 1];
            Test.startTest();
            Flow.Interview flowInterview = Flow.Interview.createInterview( FLOW_NAME_WITH_NAMESPACE,
                FLOW_NAME, 
                new Map<String, Object>{'vTenantId' => tn.Id}
            );
            flowInterview.start();
            
            Test.stopTest();
            
            List<Persona__c> results = (List<Persona__c>) flowInterview.getVariableValue('rcAllPersonas');
            
            System.assertNotEquals(null, results, 'Flow should return a collection, not null');
            System.assert(!results.isEmpty(), 'Flow should return personas for tenant');
            
            // Verify no templates are included
            for (Persona__c persona : results) {
                System.assertEquals(false, persona.IsTemplate__c, 'Templates should be excluded from results');
                System.assertNotEquals('Template Admin', persona.Name, 'Template Admin should be excluded');
                System.assertNotEquals('Template User', persona.Name, 'Template User should be excluded');
            }
            
            // Verify we still get the non-template personas
            System.assertEquals(3, results.size(), 'Should return all non-template personas');
        }
    }
    
    @IsTest
    static void flowReturnsAllRequiredFields() {
        // Create user with main tenant
        User testUser = getUserWithTenant(TENANT_MAIN);
        
        System.runAs(testUser) {
			Tenant__c tn = [SELECT Id FROM Tenant__c WHERE Name = :TENANT_MAIN LIMIT 1];
            Test.startTest();
            
            Flow.Interview flowInterview = Flow.Interview.createInterview( FLOW_NAME_WITH_NAMESPACE,
                FLOW_NAME, 
                new Map<String, Object>{'vTenantId' => tn.Id}
            );
            flowInterview.start();
            
            Test.stopTest();
            
            List<Persona__c> results = (List<Persona__c>) flowInterview.getVariableValue('rcAllPersonas');
            
            System.assertNotEquals(null, results, 'Flow should return a collection, not null');
            System.assert(!results.isEmpty(), 'Should have results to validate fields');
            
            // Verify all required fields are populated
            for (Persona__c persona : results) {
                System.assertNotEquals(null, persona.Id, 'Id should be populated');
                System.assertNotEquals(null, persona.Name, 'Name should be populated');
                System.assertNotEquals(null, persona.PersonaAPIName__c, 'PersonaAPIName__c should be populated');
                System.assertNotEquals(null, persona.Description__c, 'Description__c should be populated');
                System.assertNotEquals(null, persona.TenantID__c, 'TenantID__c should be populated');
                System.assertNotEquals(null, persona.IsTemplate__c, 'IsTemplate__c should be populated');
                // PermissionSetGroupApiName__c can be null, so we don't assert it
            }
        }
    }    
    
    // Helper method to get a user with specified tenant
    private static User getUserWithTenant(String tenantName) {
        // Debug: Check what tenants exist
        List<Tenant__c> allTenants = [SELECT Id, Name, TenantID__c FROM Tenant__c];

        List<Tenant__c> tenants = [SELECT Id, Name, TenantID__c FROM Tenant__c WHERE Name = :tenantName LIMIT 1];
        if (tenants.isEmpty()) {
            throw new System.AssertException('No tenant found with name: ' + tenantName + '. Available tenants: ' + allTenants);
        } 
        Tenant__c tenant = tenants[0];
        
        List<User> users = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :String.valueOf(tenant.TenantID__c) LIMIT 1];
        if (users.isEmpty()) {
            throw new System.AssertException('No user found for tenant: ' + tenantName + ' with TenantID: ' + tenant.Id);
        }
        
        return users[0];
    }

}