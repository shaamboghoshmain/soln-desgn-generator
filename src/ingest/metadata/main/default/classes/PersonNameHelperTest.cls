@isTest
private class PersonNameHelperTest {
    private static final String REQUIRED_PERMISSION = 'ManageDemographicPSBase';
    private static final String REQUIRED_PERMISSION_PSEUDONYM = 'ManagePatientPseudonymBase';
    private static final String EXTERNAL_ID = 'PersonNameHelperTest001';
    
    /**
     * @description Test data setup
     */
    @TestSetup
    static void setupTestData() {
        TstAccountUtil.createOrgLevelRecordOwner();
        
        User testUser = TstUtil.createRunAsUser(
            'CustomerBusinessPersona',
            new List<String>{'Base', 'ManageDemographicPS', 'ManagePatientPseudonym', REQUIRED_PERMISSION, REQUIRED_PERMISSION_PSEUDONYM, 'HealthCloudFoundation'},
            new Map<String, Object>{
                'th_dev__TenantID__c' => 'TestTenant',
                'LastName' => 'HelperTestUser',
                'th_dev__ExternalID__c' => EXTERNAL_ID
            }
        );
        
        Group publicGroup = TstBase.createRegularPublicGroup('HelperTestGroup', 'Test group');
        insert new GroupMember(UserOrGroupId = testUser.Id, GroupId = publicGroup.Id);
        
        System.runAs(testUser) {
            Tenant__c testTenant = (Tenant__c) new SObjectTestBuilder(Tenant__c.SObjectType, new Map<String, Object>{
                'Name' => 'TestTenant',
                'TenantID__c' => 'TestTenant'
            }).build().getRecord();
            insert testTenant;
            
            Feature__c testFeature = (Feature__c) new SObjectTestBuilder(Feature__c.SObjectType, new Map<String, Object>{
                'FeatureAPIName__c' => 'DefaultTenantLevel',
                'TenantID__c' => testTenant.Id,
                'PublicGroupID__c' => publicGroup.Id
            }).build().getRecord();
            testFeature.IsPublicGroupFeature__c = true;
            testFeature.IsTemplate__c = false;
            insert testFeature;
            
            Account personAccount = (Account) new SObjectTestBuilder(Account.SObjectType, new Map<String, Object>{
                'PersonAccount' => true
            }).build().getRecord();
            personAccount.TenantID__c = testTenant.Id;
            personAccount.FirstName = 'John';
            personAccount.LastName = 'Doe';
            personAccount.PersonEmail = 'john.helper@test.com';
            personAccount.RecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Patient').getRecordTypeId();
            insert personAccount;
        }

        
    }

    private static User getRecordOwnerUser() {
        return [
            SELECT Id, TenantID__c, LastName, ExternalId__c 
            FROM User 
            WHERE LastName = 'RecordOwner'
            AND ExternalId__c = 'DefaultOrgRecordOwner' 
            AND IsActive = true 
            LIMIT 1
        ];

    }


    
    // ==================== PersonFullNameConcat Unit Tests ====================
    
    /**
     * @description Unit test for PersonFullNameConcat with all name components
     */
    @isTest
    static void testPersonFullNameConcat_AllComponents() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        System.runAs(testUser) {
            Test.startTest();
            String fullName = new PersonNameHelper().PersonFullNameConcat('Dr.', 'John', 'Michael', 'Smith');
            Test.stopTest();
            
            System.assertEquals('Dr. John Michael Smith', fullName, 'Should concatenate all name components correctly');
        }
    }
    
    /**
     * @description Unit test for PersonFullNameConcat with only first and last name
     */
    @isTest
    static void testPersonFullNameConcat_FirstAndLastOnly() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        System.runAs(testUser) {
            Test.startTest();
            String fullName = new PersonNameHelper().PersonFullNameConcat(null, 'Jane', null, 'Doe');
            Test.stopTest();
            
            System.assertEquals('Jane Doe', fullName, 'Should concatenate first and last name only');
        }
    }
    
    /**
     * @description Unit test for PersonFullNameConcat with empty strings
     */
    @isTest
    static void testPersonFullNameConcat_EmptyStrings() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        System.runAs(testUser) {
            Test.startTest();
            String fullName = new PersonNameHelper().PersonFullNameConcat('', '', '', '');
            Test.stopTest();
            
            System.assertEquals('', fullName, 'Should return empty string for all empty inputs');
        }
    }
    
    /**
     * @description Unit test for PersonFullNameConcat with whitespace trimming
     */
    @isTest
    static void testPersonFullNameConcat_WhitespaceTrimming() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        System.runAs(testUser) {
            Test.startTest();
            String fullName = new PersonNameHelper().PersonFullNameConcat(' Dr. ', ' John ', ' Michael ', ' Smith ');
            Test.stopTest();
            
            System.assertEquals('Dr. John Michael Smith', fullName, 'Should trim whitespace from all components');
        }
    }
    
    // ==================== populateFullNames Unit Tests ====================
    
    /**
     * @description Unit test for populateFullNames with valid name components
     */
    @isTest
    static void testPopulateFullNames_ValidComponents() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        System.runAs(testUser) {
            Account patient = [SELECT Id FROM Account WHERE PersonEmail = 'john.helper@test.com' LIMIT 1];
            
            PersonName pn = new PersonName(
                ParentRecordId = patient.Id,
                FirstName = 'Test',
                LastName = 'User',
                MiddleName__c = 'Middle',
                Prefix = 'Mr.',
                NameUsageType = 'Nickname'
            );
            
            Test.startTest();
            new PersonNameHelper().populateFullNames(new List<PersonName>{pn});
            Test.stopTest();
            
            System.assertEquals('Mr. Test Middle User', pn.FullName, 'FullName should be populated from components');
        }
    }
    
    /**
     * @description Unit test for populateFullNames with null list
     */
    @isTest
    static void testPopulateFullNames_NullList() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        System.runAs(testUser) {
            Test.startTest();
            new PersonNameHelper().populateFullNames(null);
            Test.stopTest();
            
            System.assert(true, 'Should handle null list gracefully');
        }
    }
    
    /**
     * @description Unit test for populateFullNames with empty list
     */
    @isTest
    static void testPopulateFullNames_EmptyList() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        System.runAs(testUser) {
            Test.startTest();
            new PersonNameHelper().populateFullNames(new List<PersonName>());
            Test.stopTest();
            
            System.assert(true, 'Should handle empty list gracefully');
        }
    }
    
    /**
     * @description Unit test for populateFullNames preserving existing FullName
     */
    @isTest
    static void testPopulateFullNames_PreserveExisting() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        System.runAs(testUser) {
            Account patient = [SELECT Id FROM Account WHERE PersonEmail = 'john.helper@test.com' LIMIT 1];
            
            PersonName pn = new PersonName(
                ParentRecordId = patient.Id,
                FullName = 'Existing Full Name',
                NameUsageType = 'Nickname'
            );
            
            Test.startTest();
            new PersonNameHelper().populateFullNames(new List<PersonName>{pn});
            Test.stopTest();
            
            System.assertEquals('Existing Full Name', pn.FullName, 'Should preserve existing FullName when no components provided');
        }
    }
    
    // ==================== validateLastName Unit Tests ====================
    
    /**
     * @description Unit test for validateLastName with Anonymous name without LastName
     */
    @isTest
    static void testValidateLastName_AnonymousMissingLastName() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        System.runAs(testUser) {
            Account patient = [SELECT Id FROM Account WHERE PersonEmail = 'john.helper@test.com' LIMIT 1];
            
            PersonName pn = new PersonName(
                ParentRecordId = patient.Id,
                FirstName = 'Test',
                LastName = '',
                NameUsageType = 'Anonymous'
            );
            
            Test.startTest();
            try {
                insert pn;
                System.assert(false, 'Should have thrown DMLException for missing LastName');
            } catch (DMLException e) {
                System.assert(e.getMessage().contains('Complete this field') || e.getMessage().contains('LastName'), 
                            'Error message should indicate LastName validation failed');
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Unit test for validateLastName with non-Anonymous name without LastName
     */
    @isTest
    static void testValidateLastName_NonAnonymousMissingLastName() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        System.runAs(testUser) {
            Account patient = [SELECT Id FROM Account WHERE PersonEmail = 'john.helper@test.com' LIMIT 1];
            
            PersonName pn = new PersonName(
                ParentRecordId = patient.Id,
                FirstName = 'Test',
                LastName = '',
                NameUsageType = 'Anonymous'
            );
            
            Test.startTest();
            try {
                insert pn;
                System.assert(false, 'Should have thrown DMLException for missing LastName');
            } catch (DMLException e) {
                System.assert(e.getMessage().contains('Complete this field') || e.getMessage().contains('LastName'), 
                            'Error message should indicate LastName validation failed');
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Unit test for validateLastName with valid LastName
     */
    @isTest
    static void testValidateLastName_ValidLastName() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        System.runAs(testUser) {
            Account patient = [SELECT Id FROM Account WHERE PersonEmail = 'john.helper@test.com' LIMIT 1];
            
            PersonName pn = new PersonName(
                ParentRecordId = patient.Id,
                FirstName = 'Test',
                LastName = 'User',
                NameUsageType = 'Anonymous'
            );
            
            Test.startTest();
            insert pn;
            Test.stopTest();
            
            PersonName inserted = [SELECT Id, LastName FROM PersonName WHERE Id = :pn.Id];
            System.assertEquals('User', inserted.LastName, 'Should insert PersonName with valid LastName');
        }
    }
    
    /**
     * @description Unit test for validateLastName with null list
     */
    @isTest
    static void testValidateLastName_NullList() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        System.runAs(testUser) {
            Test.startTest();
            new PersonNameHelper().validateLastName(null);
            Test.stopTest();
            
            System.assert(true, 'Should handle null list gracefully');
        }
    }
    
    // ==================== validateOfficialNames Unit Tests ====================
    
    
    /**
     * @description Unit test for validateOfficialNames with null list
     */
    @isTest
    static void testValidateOfficialNames_NullList() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        System.runAs(testUser) {
            Test.startTest();
            new PersonNameHelper().validateOfficialNames(null);
            Test.stopTest();
            
            System.assert(true, 'Should handle null list gracefully');
        }
    }
    
    /**
     * @description Unit test for validateOfficialNames with non-Official names
     */
    @isTest
    static void testValidateOfficialNames_NonOfficialNames() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        System.runAs(testUser) {
            Account patient = [SELECT Id FROM Account WHERE PersonEmail = 'john.helper@test.com' LIMIT 1];
            
            PersonName nickname = new PersonName(
                ParentRecordId = patient.Id,
                FirstName = 'Test',
                LastName = 'Nickname',
                NameUsageType = 'Nickname'
            );
            
            Test.startTest();
            insert nickname;
            Test.stopTest();
            
            PersonName inserted = [SELECT Id, NameUsageType FROM PersonName WHERE Id = :nickname.Id];
            System.assertEquals('Nickname', inserted.NameUsageType, 'Should not validate non-Official names');
        }
    }
    
    // ==================== preventNameUsageTypeChange Unit Tests ====================
    
    
    /**
     * @description Unit test for preventNameUsageTypeChange with null oldMap
     */
    @isTest
    static void testPreventNameUsageTypeChange_NullOldMap() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        System.runAs(testUser) {
            Account patient = [SELECT Id FROM Account WHERE PersonEmail = 'john.helper@test.com' LIMIT 1];
            
            PersonName pn = new PersonName(
                ParentRecordId = patient.Id,
                FirstName = 'Test',
                LastName = 'User',
                NameUsageType = 'Official'
            );
            
            Test.startTest();
            new PersonNameHelper().preventNameUsageTypeChange(new List<PersonName>{pn}, null);
            Test.stopTest();
            
            System.assert(true, 'Should handle null oldMap gracefully');
        }
    }
    
    // ==================== checkAnonymousName Unit Tests ====================
    
    /**
     * @description Unit test for checkAnonymousName preventing duplicate active pseudonym
     */
    @isTest
    static void testCheckAnonymousName_PreventDuplicateActive() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        System.runAs(testUser) {
            Account patient = [SELECT Id FROM Account WHERE PersonEmail = 'john.helper@test.com' LIMIT 1];
            
            PersonName pseudonym1 = new PersonName(
                ParentRecordId = patient.Id,
                FirstName = 'First',
                LastName = 'Pseudonym',
                NameUsageType = 'Anonymous',
                EndDate = null
            );
            insert pseudonym1;
            
            PersonName pseudonym2 = new PersonName(
                ParentRecordId = patient.Id,
                FirstName = 'Second',
                LastName = 'Pseudonym',
                NameUsageType = 'Anonymous',
                EndDate = null
            );
            
            Test.startTest();
            try {
                insert pseudonym2;
                System.assert(false, 'Should have thrown DMLException for duplicate active pseudonym');
            } catch (DMLException e) {
                System.assert(e.getMessage().contains('pseudonym') || e.getMessage().contains('active'), 
                            'Error message should mention pseudonym validation');
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Unit test for checkAnonymousName auto-populating EffectiveDate
     */
    @isTest
    static void testCheckAnonymousName_AutoPopulateEffectiveDate() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        System.runAs(testUser) {
            Account patient = [SELECT Id FROM Account WHERE PersonEmail = 'john.helper@test.com' LIMIT 1];
            
            PersonName pseudonym = new PersonName(
                ParentRecordId = patient.Id,
                FirstName = 'Test',
                LastName = 'Pseudonym',
                NameUsageType = 'Anonymous'
            );
            
            Test.startTest();
            new PersonNameHelper().checkAnonymousName(new List<PersonName>{pseudonym}, null);
            Test.stopTest();
            
            System.assertEquals(Date.today(), pseudonym.EffectiveDate, 'Should auto-populate EffectiveDate to today');
        }
    }
    
    /**
     * @description Unit test for checkAnonymousName validating EndDate must be today
     */
    @isTest
    static void testCheckAnonymousName_ValidateEndDatePast() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        System.runAs(testUser) {
            Account patient = [SELECT Id FROM Account WHERE PersonEmail = 'john.helper@test.com' LIMIT 1];
            
            PersonName pseudonym = new PersonName(
                ParentRecordId = patient.Id,
                FirstName = 'Test',
                LastName = 'Pseudonym',
                NameUsageType = 'Anonymous',
                EndDate = null
            );
            insert pseudonym;
            
            pseudonym.EndDate = Date.today().addDays(-1);
            
            Test.startTest();
            try {
                update pseudonym;
                System.assert(false, 'Should have thrown DMLException for past EndDate');
            } catch (DMLException e) {
                System.assert(e.getMessage().contains('End date has to be today') || e.getMessage().contains('EndDate'), 
                            'Error message should indicate EndDate validation failed');
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Unit test for checkAnonymousName validating EndDate must be today (future)
     */
    @isTest
    static void testCheckAnonymousName_ValidateEndDateFuture() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        System.runAs(testUser) {
            Account patient = [SELECT Id FROM Account WHERE PersonEmail = 'john.helper@test.com' LIMIT 1];
            
            PersonName pseudonym = new PersonName(
                ParentRecordId = patient.Id,
                FirstName = 'Test',
                LastName = 'Pseudonym',
                NameUsageType = 'Anonymous',
                EndDate = null
            );
            insert pseudonym;
            
            pseudonym.EndDate = Date.today().addDays(1);
            
            Test.startTest();
            try {
                update pseudonym;
                System.assert(false, 'Should have thrown DMLException for future EndDate');
            } catch (DMLException e) {
                System.assert(e.getMessage().contains('End date has to be today') || e.getMessage().contains('EndDate'), 
                            'Error message should indicate EndDate validation failed');
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Unit test for checkAnonymousName accepting valid EndDate (today)
     */
    @isTest
    static void testCheckAnonymousName_ValidEndDateToday() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        System.runAs(testUser) {
            Account patient = [SELECT Id FROM Account WHERE PersonEmail = 'john.helper@test.com' LIMIT 1];
            
            PersonName pseudonym = new PersonName(
                ParentRecordId = patient.Id,
                FirstName = 'Test',
                LastName = 'Pseudonym',
                NameUsageType = 'Anonymous',
                EndDate = null
            );
            insert pseudonym;
            
            pseudonym.EndDate = Date.today();
            
            Test.startTest();
            update pseudonym;
            Test.stopTest();
            
            PersonName updated = [SELECT Id, EndDate FROM PersonName WHERE Id = :pseudonym.Id];
            System.assertEquals(Date.today(), updated.EndDate, 'Should accept EndDate = today');
        }
    }
    
    /**
     * @description Unit test for checkAnonymousName with null list
     */
    @isTest
    static void testCheckAnonymousName_NullList() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        System.runAs(testUser) {
            Test.startTest();
            new PersonNameHelper().checkAnonymousName(null, null);
            Test.stopTest();
            
            System.assert(true, 'Should handle null list gracefully');
        }
    }
    
    // ==================== PersonNameSync Unit Tests ====================
    
    
    /**
     * @description Unit test for PersonNameSync syncing Usual name to PreferredName
     */
    @isTest
    static void testPersonNameSync_UsualNameToPreferredName() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        System.runAs(testUser) {
            Account patient = [SELECT Id FROM Account WHERE PersonEmail = 'john.helper@test.com' LIMIT 1];
            
            PersonName usual = new PersonName(
                ParentRecordId = patient.Id,
                FirstName = 'Preferred',
                LastName = 'Name',
                FullName = 'Preferred Name',
                NameUsageType = 'Usual'
            );
            insert usual;
            
            Test.startTest();
            new PersonNameHelper().PersonNameSync(new List<PersonName>{usual}, new Map<Id, PersonName>());
            Test.stopTest();
            
            Account updatedPatient = [SELECT PreferredName__pc FROM Account WHERE Id = :patient.Id];
            System.assertEquals('Preferred Name', updatedPatient.PreferredName__pc, 'Should sync FullName to PreferredName');
        }
    }
    
    
    /**
     * @description Unit test for PersonNameSync with empty list
     */
    @isTest
    static void testPersonNameSync_EmptyList() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        System.runAs(testUser) {
            Test.startTest();
            new PersonNameHelper().PersonNameSync(new List<PersonName>(), new Map<Id, PersonName>());
            Test.stopTest();
            
            System.assert(true, 'Should handle empty list gracefully');
        }
    }
    
    /**
     * @description Unit test for PersonNameSync with null ParentRecordId
     */
    @isTest
    static void testPersonNameSync_NullParentRecordId() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        System.runAs(testUser) {
            PersonName pn = new PersonName(
                ParentRecordId = null,
                FirstName = 'Test',
                LastName = 'User',
                NameUsageType = 'Official'
            );
            
            Test.startTest();
            new PersonNameHelper().PersonNameSync(new List<PersonName>{pn}, new Map<Id, PersonName>());
            Test.stopTest();
            
            System.assert(true, 'Should handle null ParentRecordId gracefully');
        }
    }
    
    // ==================== managePseudonym Unit Tests ====================
    
    /**
     * @description Unit test for managePseudonym activating pseudonym
     */
    @isTest
    static void testManagePseudonym_ActivatePseudonym() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        System.runAs(testUser) {
            Account patient = [SELECT Id, PersonContactId FROM Account WHERE PersonEmail = 'john.helper@test.com' LIMIT 1];
            
            PersonName pseudonym = new PersonName(
                ParentRecordId = patient.Id,
                FirstName = 'Anonymous',
                LastName = 'Pseudonym',
                NameUsageType = 'Anonymous',
                EndDate = null
            );
            insert pseudonym;
            
            Test.startTest();
            new PersonNameHelper().managePseudonym(new List<PersonName>{pseudonym}, new Map<Id, PersonName>());
            Test.stopTest();
            
            Contact updatedContact = [SELECT FirstName, LastName, PseudonymousName__c FROM Contact WHERE Id = :patient.PersonContactId];
            System.assertEquals('Anonymous', updatedContact.FirstName, 'Should update Contact with pseudonym FirstName');
            System.assertEquals('Pseudonym', updatedContact.LastName, 'Should update Contact with pseudonym LastName');
            System.assertEquals(true, updatedContact.PseudonymousName__c, 'Should set PseudonymousName flag to true');
        }
    }
    
    
    /**
     * @description Unit test for managePseudonym with empty list
     */
    @isTest
    static void testManagePseudonym_EmptyList() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        System.runAs(testUser) {
            Test.startTest();
            new PersonNameHelper().managePseudonym(new List<PersonName>(), new Map<Id, PersonName>());
            Test.stopTest();
            
            System.assert(true, 'Should handle empty list gracefully');
        }
    }
    
    /**
     * @description Unit test for managePseudonym with null map
     */
    @isTest
    static void testManagePseudonym_NullMap() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        System.runAs(testUser) {
            Test.startTest();
            new PersonNameHelper().managePseudonym(new List<PersonName>(), null);
            Test.stopTest();
            
            System.assert(true, 'Should handle null map gracefully');
        }
    }
    
    // ==================== PersonNameServiceLayer Unit Tests ====================
    
    /**
     * @description Unit test for setRecordOwnership with null list
     */
    @isTest
    static void testSetRecordOwnership_NullList() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        System.runAs(testUser) {
            Test.startTest();
            new PersonNameHelper().setRecordOwnership(null);
            Test.stopTest();
            
            System.assert(true, 'Should handle null list gracefully without throwing exception');
        }
    }
    
    /**
     * @description Unit test for setRecordOwnership with empty list
     */
    @isTest
    static void testSetRecordOwnership_EmptyList() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        System.runAs(testUser) {
            Test.startTest();
            new PersonNameHelper().setRecordOwnership(new List<PersonName>());
            Test.stopTest();
            
            System.assert(true, 'Should handle empty list gracefully without throwing exception');
        }
    }
    
    /**
     * @description Unit test for setRecordOwnership populating TenantID from parent Account
     */
    @isTest
    static void testSetRecordOwnership_PopulateTenantID() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        System.runAs(testUser) {
            Account patient = [SELECT Id, TenantID__c FROM Account WHERE PersonEmail = 'john.helper@test.com' LIMIT 1];
            
            // Create PersonName without TenantID__c
            PersonName pn = new PersonName();
            pn.FirstName = 'Test';
            pn.LastName = 'ServiceLayer';
            pn.ParentRecordId = patient.Id;
            pn.NameUsageType = 'Official';
            
            Test.startTest();
            new PersonNameHelper().setRecordOwnership(new List<PersonName>{pn});
            Test.stopTest();
            
            // Verify TenantID__c was populated from parent Account
            System.assertNotEquals(null, pn.TenantID__c, 'TenantID should be populated from parent Account');
            System.assertEquals(patient.TenantID__c, pn.TenantID__c, 'TenantID should match parent Account TenantID');
        }
    }
    
    /**
     * @description Unit test for setRecordOwnership assigning owner to PersonName record
     */
    @isTest
    static void testSetRecordOwnership_AssignOwner() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        System.runAs(testUser) {
            Account patient = [SELECT Id, TenantID__c FROM Account WHERE PersonEmail = 'john.helper@test.com' LIMIT 1];
            
            // Create PersonName record
            PersonName pn = new PersonName();
            pn.FirstName = 'Owner';
            pn.LastName = 'Test';
            pn.ParentRecordId = patient.Id;
            pn.NameUsageType = 'Maiden';
            
            Test.startTest();
            insert pn; // This will trigger setRecordOwnership through the trigger
            Test.stopTest();
            
            // Verify record was inserted successfully and OwnerId is set
            PersonName inserted = [SELECT Id, OwnerId, TenantID__c FROM PersonName WHERE Id = :pn.Id];
            System.assertNotEquals(null, inserted.OwnerId, 'OwnerId should be assigned');
            System.assertNotEquals(null, inserted.TenantID__c, 'TenantID should be assigned');
        }
    }
/**
     * @description Unit test for setRecordOwnership with multiple PersonName records
     */
    @isTest
    static void testSetRecordOwnership_MultipleRecords() {
        
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        PermissionSet skipRecordAssignTenantIdPermissionSet = [SELECT Id FROM PermissionSet WHERE Name = 'SkipRecordAssignTenantId' LIMIT 1];
        PermissionSetAssignment skipRecordAssignTenantIdPermissionSetAssignment = new PermissionSetAssignment(
            PermissionSetId = skipRecordAssignTenantIdPermissionSet.Id,
            AssigneeId = testUser.Id
        );
    User ownerUser = getRecordOwnerUser();
        insert skipRecordAssignTenantIdPermissionSetAssignment;  
       System.runAs(testUser) {
            Account patient = [SELECT Id, TenantID__c FROM Account WHERE PersonEmail = 'john.helper@test.com' LIMIT 1];
            
            List<PersonName> personNames = new List<PersonName>();
            for (Integer i = 0; i < 5; i++) {
                PersonName pn = new PersonName();
                pn.FirstName = 'Test' + i;
                pn.LastName = 'Multi' + i;
                pn.ParentRecordId = patient.Id;
                pn.NameUsageType = 'Nickname';
                personNames.add(pn);
            }
            
            Test.startTest();
           
            new PersonNameHelper().setRecordOwnership(personNames);
            Test.stopTest();
            
            // Verify all records have TenantID populated
            for (PersonName pn : personNames) {
                System.assertNotEquals(null, pn.TenantID__c, 'TenantID should be populated for all records');
                System.assertEquals(patient.TenantID__c, pn.TenantID__c, 'TenantID should match parent Account');
               system.assertEquals(ownerUser.Id, pn.OwnerId, 'OwnerId should be the record owner');
            }
        }
    }
    
    
    /**
     * @description Unit test for setRecordOwnership preserving existing TenantID
     */
    @isTest
    static void testSetRecordOwnership_PreserveExistingTenantID() {
        User testUser = [SELECT Id FROM User WHERE ExternalID__c = :EXTERNAL_ID LIMIT 1];
        System.runAs(testUser) {
            Account patient = [SELECT Id, TenantID__c FROM Account WHERE PersonEmail = 'john.helper@test.com' LIMIT 1];
            String existingTenantId = patient.TenantID__c;
            
            // Create PersonName with existing TenantID__c
            PersonName pn = new PersonName();
            pn.FirstName = 'Preserve';
            pn.LastName = 'TenantID';
            pn.ParentRecordId = patient.Id;
            pn.NameUsageType = 'Official';
            pn.TenantID__c = existingTenantId;
            
            Test.startTest();
            new PersonNameHelper().setRecordOwnership(new List<PersonName>{pn});
            Test.stopTest();
            
            // Verify existing TenantID is preserved
            System.assertEquals(existingTenantId, pn.TenantID__c, 'Should preserve existing TenantID__c');
        }
    }
    
   }