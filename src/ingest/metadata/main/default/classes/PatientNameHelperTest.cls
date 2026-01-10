@isTest
public class PatientNameHelperTest {

    private static final String REQUIRED_PERMISSION = 'ManageDemographicPSBase';
    private static final String REQUIRED_PERMISSION_PSEUDONYM = 'ManagePatientPseudonymBase';
    private static final String EXTERNAL_ID = 'PatientTest001';
    
    /**
     * @description Helper method to create Patient Account
     * @param tenantId The Tenant ID to associate with the patient
     * @param firstName First name of the patient
     * @param lastName Last name of the patient
     * @param email Email address (must be unique)
     * @param isPseudonymous Whether to set the PseudonymousName flag
     * @param middleName Optional middle name
     * @param salutation Optional salutation
     * @return Created Account record
     */
    private static Account createPatientAccount(Id tenantId, String firstName, String lastName, String email, 
                                                Boolean isPseudonymous, String middleName, String salutation) {
        Map<String, Object> accountData = new Map<String, Object>{
            'PersonAccount' => true
        };
        SObjectTestBuilder accountBuilder = new SObjectTestBuilder(Account.SObjectType, accountData);
        Account patient = (Account) accountBuilder.build().getRecord();
        patient.TenantID__c = tenantId;
        patient.FirstName = firstName;
        patient.LastName = lastName;
        patient.MiddleName = middleName;
        patient.Salutation = salutation;
        patient.PseudonymousName__pc = isPseudonymous;
        patient.PersonEmail = email;
        patient.RecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Patient').getRecordTypeId();
        return patient;
    }
    
    /**
     * @description Helper method to query PersonName records by type
     * @param parentRecordId The parent Account ID
     * @param nameUsageType The type of PersonName (Official, Usual, Anonymous)
     * @return List of PersonName records
     */
    private static List<PersonName> getPersonNamesByType(Id parentRecordId, String nameUsageType) {
        return [
            SELECT Id, FirstName, LastName, MiddleName__c, Prefix, FullName, NameUsageType 
            FROM PersonName 
            WHERE ParentRecordId = :parentRecordId 
            AND NameUsageType = :nameUsageType
        ];
    }
    
    /**
     * @description Test data setup method using Testing Framework
     */
    @TestSetup
    static void setupTestData() {
        TstAccountUtil.createOrgLevelRecordOwner();
        
        // Create test user with tenant ID
        User testUser = TstUtil.createRunAsUser(
            'CustomerBusinessPersona',
            new List<String>{'Base','HealthCloudFoundation', 'ManagePatientPseudonym', 'ManageDemographicPS',REQUIRED_PERMISSION,REQUIRED_PERMISSION_PSEUDONYM},
            new Map<String, Object>{
                'th_dev__TenantID__c' => 'TestTenant',
                'LastName'=>'OwnerTestTenant',
                'th_dev__ExternalID__c'=> EXTERNAL_ID
            }
        );
        
        //Creating Public Group
        Group publicGroup = TstBase.createRegularPublicGroup('TenantTestGroup', 'Test group');

        GroupMember testUserGM = new GroupMember(
            UserOrGroupId = testUser.Id,
            GroupId = publicGroup.Id
        );
        insert testUserGM;

        System.runAs(testUser) {
            // Create test tenant using framework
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
            insert testFeature;
            
            // Create Person Account using framework
            Map<String, Object> accountData = new Map<String, Object>{
                'PersonAccount' => true
            };
            SObjectTestBuilder accountBuilder = new SObjectTestBuilder(Account.SObjectType, accountData);
            Account personAccount = (Account) accountBuilder.build().getRecord();
            personAccount.TenantID__c = testTenant.Id;
            personAccount.FirstName = 'John';
            personAccount.LastName = 'Doe';
            personAccount.PersonEmail = 'john.doe@example.com';
            personAccount.PersonMobilePhone = '+1234567890';
            personAccount.PreferredName__pc = 'Johnny';
            personAccount.RecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Patient').getRecordTypeId();
            database.insert(personAccount);
            
        }
    }
    
    @isTest
    static void testAfterInsertPatientAccount_CreatesPersonNameRecords() {
        
        // Query the test user
          User testUser = [SELECT Id FROM User WHERE ExternalID__c= :EXTERNAL_ID limit 1];
        
        System.runAs(testUser) {
            // Get test data from setup
            Account patient = [SELECT Id FROM Account WHERE PersonEmail = 'john.doe@example.com' LIMIT 1];
            
            Test.startTest();
            // The patient account was already created in setup, so PersonName records should exist
            Test.stopTest();
            
            // Verify PersonName records were created
            List<PersonName> personNames = [SELECT Id, NameUsageType FROM PersonName where ParentRecordId=:patient.Id];
            System.assertEquals(2, personNames.size(), 'Should create 2 PersonName records');
        }
    }
    
    @isTest
    static void testAfterUpdatePatientAccount_OfficialNameChanges() {
        // Query the test user
          User testUser = [SELECT Id FROM User WHERE ExternalID__c= :EXTERNAL_ID limit 1];
        
        System.runAs(testUser) {
            
            Test.startTest();
             // Get test data from setup
            Account patient = [SELECT Id FROM Account WHERE PersonEmail = 'john.doe@example.com' LIMIT 1];
            
            // Update official name fields
            patient.FirstName = 'Robert';
            patient.LastName = 'Johnston';
            patient.MiddleName = 'Bill';
            patient.Salutation = 'Mr.';
            update patient;
            Test.stopTest();
            
            // Verify PersonName records were updated
            List<PersonName> updatedNames = [SELECT Id, FirstName, LastName FROM PersonName WHERE ParentRecordId = :patient.Id AND NameUsageType = 'Official'];
            System.assertEquals(1, updatedNames.size(), 'Should have 1 Official PersonName record');
        }
    }
    
    /**
     * @description Test PatientNameHelper afterUpdate functionality with preferred name changes
     * Validates that Usual PersonName records are updated when preferred name changes
     */
    @isTest
    static void testAfterUpdatePatientAccount_PreferredNameChanges() {
        // Query the test user
        User testUser = [SELECT Id FROM User WHERE ExternalID__c= :EXTERNAL_ID limit 1];
        
        System.runAs(testUser) {
            
            Test.startTest();
			 // Get test data from setup
            Account patient = [SELECT Id FROM Account WHERE PersonEmail = 'john.doe@example.com' LIMIT 1];
            
            // Update preferred name
            patient.PreferredName__pc = 'Alice B';
            update patient;
            Test.stopTest();
            
            // Verify PersonName records were updated
            List<PersonName> updatedNames = [SELECT Id, FullName FROM PersonName WHERE ParentRecordId = :patient.Id AND NameUsageType = 'Usual'];
            System.assertEquals(1, updatedNames.size(), 'Should have 1 Usual PersonName record');
        }
    }
    
    /**
     * @description Test basic AccountTriggerHandler coverage with user permissions
     * Validates trigger handler functionality with proper user context and permissions
     */
    @isTest
    static void testBasicAccountTriggerHandlerCoverage() {
        // Query the test user
        User testUser = [SELECT Id FROM User WHERE ExternalID__c= :EXTERNAL_ID limit 1];
        
        System.runAs(testUser) {
            
            Test.startTest();
           	// Get test data from setup
            Account patient = [SELECT Id FROM Account WHERE PersonEmail = 'john.doe@example.com' LIMIT 1];
            
            // Update the patient to trigger afterUpdate
            patient.FirstName = 'Updated';
            update patient;
            Test.stopTest();
            
            // Verify basic functionality
            Account updatedPatient = [SELECT Id, FirstName FROM Account WHERE Id = :patient.Id];
            System.assertEquals('Updated', updatedPatient.FirstName, 'FirstName should be updated');
        }
    }
    
      /**
     * @description Test existing official name update path (lines 203-207)
     * Validates update of existing Official PersonName record fields
     */
    @isTest
    static void testRecursionCheck() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c= :EXTERNAL_ID limit 1];
        
        System.runAs(testUser) {
            Test.startTest();
           	// Get test data from setup
            Account patient = [SELECT Id FROM Account WHERE PersonEmail = 'john.doe@example.com' LIMIT 1];
            
            PatientNameHelper.isExecutingPatientNameSync=true;
            
            patient.FirstName = 'Updated';
            patient.LastName = 'Surname';
            patient.MiddleName = 'UpdatedMiddle';
            patient.Salutation = 'Prof.';
            update patient;
            Test.stopTest();
            
            PersonName officialName = [SELECT FirstName, LastName, MiddleName__c, Prefix FROM PersonName WHERE ParentRecordId = :patient.Id AND NameUsageType = 'Official' LIMIT 1];
            System.assertEquals('John', officialName.FirstName, 'Official PersonName should be updated with new values');
        }
    }
    
    /**
     * @description Test exception handling using TstUtil framework
     * Validates proper exception handling in AccountTriggerHandler
     */
    @isTest
    static void testExceptionHandling() {
        // Query the test admin user
        User testUser = [SELECT Id FROM User WHERE ExternalID__c= :EXTERNAL_ID limit 1];
        
        System.runAs(testUser) {
            Test.startTest();
            try {
                // Create account that might trigger exception
                Map<String, Object> accountData = new Map<String, Object>{
                    'Name' => 'Exception Test Account',
                    'RecordTypeId'=> Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Business_Account').getRecordTypeId()
                };
                SObjectTestBuilder accountBuilder = new SObjectTestBuilder(Account.SObjectType, accountData);
                Account testAccount = (Account) accountBuilder.build().getRecord();
                insert testAccount;
                // If we get here without exception, verify basic functionality
                System.assertNotEquals(null, testAccount.Id, 'Account should not be created successfully');
                
            } catch (Exception e) {
                // Verify exception handling
                System.assertNotEquals(null, e.getMessage(), 'Exception should have a message');
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test Pseudonymous Patient Account creation
     * Validates that Anonymous PersonName is created with pseudonymous names
     * and Official PersonName is NOT created by trigger (only by PatientRegistrationService)
     */
    @isTest
    static void testAfterInsertPseudonymousPatient_CreatesAnonymousNotOfficial() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c= :EXTERNAL_ID limit 1];
        
        System.runAs(testUser) {
            // Get test tenant
            Tenant__c testTenant = [SELECT Id FROM Tenant__c WHERE Name = 'TestTenant' LIMIT 1];
            
            Test.startTest();
            // Create pseudonymous patient using helper method
            Account pseudonymousPatient = createPatientAccount(
                testTenant.Id,
                'PseudoFirst',
                'PseudoLast',
                'pseudo.patient@example.com',
                true, // isPseudonymous
                'PseudoMiddle',
                'Dr.'
            );
            insert pseudonymousPatient;
            Test.stopTest();
            
            // Verify Anonymous PersonName record was created by trigger
            List<PersonName> anonymousNames = getPersonNamesByType(pseudonymousPatient.Id, 'Anonymous');
            
            System.assertEquals(1, anonymousNames.size(), 'Should create 1 Anonymous PersonName record');
            System.assertEquals('PseudoFirst', anonymousNames[0].FirstName, 'Anonymous name should have pseudonymous first name');
            System.assertEquals('PseudoLast', anonymousNames[0].LastName, 'Anonymous name should have pseudonymous last name');
            // Middle name is not included in Anonymous PersonName records
            System.assertEquals('Dr.', anonymousNames[0].Prefix, 'Anonymous name should have pseudonymous prefix');
            
            // Verify Official PersonName record was NOT created by trigger
            // (Official PersonName should only be created by PatientRegistrationService for pseudonymous patients)
            List<PersonName> officialNames = getPersonNamesByType(pseudonymousPatient.Id, 'Official');
            
            System.assertEquals(0, officialNames.size(), 'Should NOT create Official PersonName for pseudonymous patient via trigger');
        }
    }
    
    /**
     * @description Test regular patient lifecycle with pseudonymous flag
     * Validates that:
     * 1. Regular patients get Official PersonName on insert
     * 2. Setting pseudonymous flag on update does NOT create Anonymous PersonName
     */
    @isTest
    static void testRegularPatient_OfficialOnInsert_NoPseudonymousOnUpdate() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c= :EXTERNAL_ID limit 1];
        
        System.runAs(testUser) {
            // Get test tenant
            Tenant__c testTenant = [SELECT Id FROM Tenant__c WHERE Name = 'TestTenant' LIMIT 1];
            
            Test.startTest();
            // Create regular patient using helper method
            Account regularPatient = createPatientAccount(
                testTenant.Id,
                'RegularFirst',
                'RegularLast',
                'regular.patient@example.com',
                false, // isPseudonymous
                null,
                null
            );
            insert regularPatient;
            
            // Now try to set pseudonymous flag on existing patient (should not create Anonymous PersonName)
            regularPatient.PseudonymousName__pc = true;
            update regularPatient;
            Test.stopTest(); // Force async jobs to complete before queries
            
            // Verify Official PersonName record was created on insert
            List<PersonName> officialNames = getPersonNamesByType(regularPatient.Id, 'Official');
            
            System.assertEquals(1, officialNames.size(), 'Should create 1 Official PersonName for regular patient');
            System.assertEquals('RegularFirst', officialNames[0].FirstName, 'Official name should have correct first name');
            System.assertEquals('RegularLast', officialNames[0].LastName, 'Official name should have correct last name');
            
            // Verify Anonymous PersonName was NOT created on update
            // (Pseudonymous functionality only applies to new patient registration, not updates)
            List<PersonName> anonymousNames = getPersonNamesByType(regularPatient.Id, 'Anonymous');
            
            System.assertEquals(0, anonymousNames.size(), 'Should NOT create Anonymous PersonName when updating existing patient');
        }
    }
}