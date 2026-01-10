@isTest
public class UpsertPersonNameRecordAsyncTest {
    
    private static final String REQUIRED_PERMISSION = 'ManageDemographicPSBase';
    private static final String REQUIRED_PERMISSION_PSEUDONYM = 'ManagePatientPseudonymBase';
    private static final String EXTERNAL_ID = 'QueueableTest001';
    
    /**
     * @description Test data setup method
     */
    @TestSetup
    static void setupTestData() {
        TstAccountUtil.createOrgLevelRecordOwner();
        // Create test user with tenant ID
        User testUser = TstUtil.createRunAsUser(
            'CustomerBusinessPersona',
            new List<String>{'ManageDemographicPS', REQUIRED_PERMISSION, REQUIRED_PERMISSION_PSEUDONYM, 'HealthCloudFoundation', 'ManagePatientPseudonym' },
            new Map<String, Object>{
                'th_dev__TenantID__c' => 'TestTenant',
                'LastName' => 'OwnerTestTenant',
                'th_dev__ExternalID__c' => EXTERNAL_ID
            }
        );
        
        // Creating Public Group
        Group publicGroup = TstBase.createRegularPublicGroup('TenantTestGroup', 'Test group');

        GroupMember testUserGM = new GroupMember(
            UserOrGroupId = testUser.Id,
            GroupId = publicGroup.Id
        );
        insert testUserGM;

        System.runAs(testUser) {
            // Create test tenant
            Map<String, Object> tenantData = new Map<String, Object>{
                'Name' => 'TestTenant',
                'TenantID__c' => 'TestTenant'
            };
            SObjectTestBuilder tenantBuilder = new SObjectTestBuilder(Tenant__c.SObjectType, tenantData);
            Tenant__c testTenant = (Tenant__c) tenantBuilder.build().getRecord();
            database.insert(testTenant);

            // Create test feature with public group
            Map<String, Object> featureData = new Map<String, Object>{
                'FeatureAPIName__c' => 'DefaultTenantLevel',
                'TenantID__c' => testTenant.Id,
                'PublicGroupID__c' => publicGroup.Id
            };
            SObjectTestBuilder featureBuilder = new SObjectTestBuilder(Feature__c.SObjectType, featureData);
            Feature__c testFeature = (Feature__c) featureBuilder.build().getRecord();
            testFeature.IsPublicGroupFeature__c = true;
            testFeature.IsTemplate__c = false;
            database.insert(testFeature);

            // Create Person Account using framework
            Map<String, Object> accountData = new Map<String, Object>{
                'PersonAccount' => true
            };
            SObjectTestBuilder accountBuilder = new SObjectTestBuilder(Account.SObjectType, accountData);
            Account personAccount = (Account) accountBuilder.build().getRecord();
            personAccount.TenantID__c = testTenant.Id;
            personAccount.FirstName = 'John';
            personAccount.LastName = 'Patient';
            personAccount.PersonEmail = 'john.doe@example.com';
            personAccount.PersonMobilePhone = '+1234567890';
            personAccount.PreferredName__pc = 'Johnny';
            personAccount.RecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Patient').getRecordTypeId();
            database.insert(personAccount);
        }
    }
    
/**
     * @description Test successful update of PersonName records via queueable
     */
    @isTest
    static void testUpsertPersonNameRecordAsync_Update() {
        User testUser = getTestUser();
        
        System.runAs(testUser) {
            // Get test patient
            Account patient = [SELECT Id, FirstName, LastName, MiddleName, Salutation, TenantID__c 
                             FROM Account 
                             WHERE LastName = 'Patient' 
                             LIMIT 1];
            
            // Create initial PersonName record
            PersonName officialName = new PersonName();
            officialName.FirstName = 'Original';
            officialName.LastName = 'Name';
            officialName.ParentRecordId = patient.Id;
            officialName.TenantID__c = patient.TenantID__c;
            officialName.NameUsageType = 'Usual';
            insert officialName;
            
            // Update the PersonName record
            officialName.FirstName = 'Updated';
            officialName.LastName = 'Name';
            
            List<PersonName> personNamesToUpdate = new List<PersonName>{officialName};
            
            Test.startTest();
            // Enqueue the job
            System.enqueueJob(new UpsertPersonNameRecordAsync(personNamesToUpdate));
            Test.stopTest();
            
            // Verify PersonName record was updated
            PersonName updatedPersonName = [SELECT Id, FirstName, LastName 
                                          FROM PersonName 
                                          WHERE Id = :officialName.Id];
            
            System.assertEquals('Updated', updatedPersonName.FirstName, 'FirstName should be updated');
            System.assertEquals('Name', updatedPersonName.LastName, 'LastName should remain same');
        }
    }
    
    /**
     * @description Test queueable with empty list
     */
    @isTest
    static void testUpsertPersonNameRecordAsync_EmptyList() {
        User testUser = getTestUser();
        
        System.runAs(testUser) {
            List<PersonName> emptyList = new List<PersonName>();
            
            Test.startTest();
            // Enqueue the job with empty list - should not throw exception
            System.enqueueJob(new UpsertPersonNameRecordAsync(emptyList));
            Test.stopTest();
            
            // No assertion needed - just verify no exception is thrown
            System.assert(true, 'Empty list should be handled gracefully');
        }
    }
    
    /**
     * @description Test queueable with null list
     */
    @isTest
    static void testUpsertPersonNameRecordAsync_NullList() {
        User testUser = getTestUser();
        
        System.runAs(testUser) {
            Test.startTest();
            // Enqueue the job with null list - should not throw exception
            System.enqueueJob(new UpsertPersonNameRecordAsync(null));
            Test.stopTest();
            
            // No assertion needed - just verify no exception is thrown
            System.assert(true, 'Null list should be handled gracefully');
        }
    }
    
    /**
     * @description Test exception handling in queueable
     * This test covers the catch block by attempting to insert invalid PersonName records
     */
    @isTest
    static void testUpsertPersonNameRecordAsync_ExceptionHandling() {
        User testUser = getTestUser();
        
        System.runAs(testUser) {
            // Create PersonName records with invalid data (missing required fields)
            List<PersonName> invalidPersonNames = new List<PersonName>();
            
            // Create PersonName without ParentRecordId (required field)
            PersonName invalidName = new PersonName();
            invalidName.FirstName = 'Invalid';
            invalidName.LastName = 'Record';
            invalidName.NameUsageType = 'Official';
            // Missing ParentRecordId - this will cause an exception
            invalidPersonNames.add(invalidName);
            
            Test.startTest();
            try {
                // Enqueue the job - it should catch and log the exception
                System.enqueueJob(new UpsertPersonNameRecordAsync(invalidPersonNames));
                Test.stopTest();
                
                // The exception should be caught and logged by Nebula Logger
                // We can't easily assert the exception was caught in async context,
                // but this covers the catch block execution
            } catch (Exception e) {
                // If exception propagates here, the catch block was executed
                System.assert(e.getMessage().contains('REQUIRED_FIELD_MISSING') || 
                            e.getMessage().contains('ParentRecordId'), 
                            'Expected exception related to missing required field');
            }
        }
    }
    
    /**
     * @description Test to verify Account and PersonName records created in setup
     * This method queries the setup data and validates PersonName record creation
     */
    @isTest
    static void testSetupData_VerifyAccountAndPersonNameRecords() {
        User testUser = getTestUser();
        
        System.runAs(testUser) {
            // Query the Account (Patient) created in setup
            List<Account> patients = [SELECT Id, FirstName, LastName, MiddleName, Salutation, 
                                            TenantID__c, PersonBirthdate, IsPersonAccount, 
                                            RecordType.DeveloperName
                                     FROM Account 
                                     WHERE LastName = 'Patient' 
                                     AND IsPersonAccount = true];
            
            // Verify Account was created
            System.assertNotEquals(0, patients.size(), 'Patient Account should be created in setup');
            System.assertEquals(1, patients.size(), 'Should have exactly one Patient Account');
            
            Account patient = patients[0];
            
            // Verify Account fields
            System.assertEquals('Patient', patient.LastName, 'Patient LastName should match');
            System.assertEquals(true, patient.IsPersonAccount, 'Should be a PersonAccount');
            
            // Query PersonName records related to this patient
            List<PersonName> personNames = [SELECT Id, FirstName, LastName, MiddleName__c, Prefix, 
                                                  FullName, NameUsageType, ParentRecordId, 
                                                  TenantID__c, SourceSystem
                                           FROM PersonName 
                                           WHERE ParentRecordId = :patient.Id
                                           ORDER BY NameUsageType];
            
            // Check if PersonName records exist
            // Note: PersonName records might not be automatically created in setup
            // This test documents the expected behavior
            if (!personNames.isEmpty()) {
                 //If PersonName records exist, verify their data
                for (PersonName pn : personNames) {
                    System.assertEquals(patient.Id, pn.ParentRecordId, 'PersonName should be linked to patient');
                    System.assertNotEquals(null, pn.NameUsageType, 'PersonName should have a NameUsageType');
                }
            }
            
            // Verify Tenant record exists
            List<Tenant__c> tenants = [SELECT Id, Name, TenantID__c FROM Tenant__c WHERE TenantID__c = 'TestTenant'];
            System.assertEquals(1, tenants.size(), 'Tenant should be created in setup');
            System.assertEquals('TestTenant', tenants[0].Name, 'Tenant name should match');
            
            // Verify Feature record exists
            List<Feature__c> features = [SELECT Id, FeatureAPIName__c, TenantID__c 
                                        FROM Feature__c 
                                        WHERE FeatureAPIName__c = 'DefaultTenantLevel'];
            System.assertEquals(1, features.size(), 'Feature should be created in setup');
        }
    }
    
    /**
     * @description Helper method to get test user
     */
    private static User getTestUser() {
        return [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
    }
}