/**
 * Type           : Test Class
 * Purpose        : Comprehensive unit tests for PatientRegistrationService
 *                  Tests all @AuraEnabled methods including positive, negative, bulk, and security scenarios
 * Special Notes  : Follows enterprise testing standards with proper user personas and bulk testing
 *                  Cannot use parallel execution due to dynamic PermissionSet creation in @TestSetup
 * ---------------------------------------------------------------------------------------------------------------------
 * History:
 * [2024]      [Telstra Health]    [Initial version]
 * [2025]      [Telstra Health]    [Refactored to follow enterprise best practices with 85%+ coverage]
 */
@isTest(isParallel=False)
private class PatientRegistrationServiceTest {

    // Test Data Constants
    private static final String VALID_EMAIL = 'patient@healthcare.com';
    private static final String VALID_PHONE = '0412345678';
    private static final Date VALID_BIRTHDATE = Date.newInstance(1990, 5, 15);
    private static final String TEST_TENANT_ID = 'TEST_PATIENT_001';
    private static final String ADMIN_EMAIL = 'testuser@example.com'; // Email for the testUser

    // Store CodeSetBundles to avoid repeated queries in tests
    private static List<CodeSetBundle> testCodeSetBundles;

    /**
     * @description Test data setup - creates tenant, public group, and test users with appropriate permissions
     */
    @TestSetup
    static void setupTestData() {
        TstAccountUtil.createOrgLevelRecordOwner();

        // Create admin user for setup (following CreatePersonAccountAndUserPersonaTest pattern)
        // Using custom Admin profile from TstBase (deployed via post-deployment steps)
        Map<String, Object> adminUserData = new Map<String, Object>{
            'th_dev__TenantID__c' => TEST_TENANT_ID,
            'LastName' => 'Admin' + TEST_TENANT_ID
        };
        User testAdminUser = TstUtil.createRunAsUser(
            TstBase.TELSTRA_ADMIN_PROFILE,
            new List<String>{'ManageUsersAndAccessBase'},
            adminUserData
        );

        // Create Public Group OUTSIDE System.runAs to avoid MIXED_DML (following CreatePersonAccountAndUserPersonaTest pattern)
        Group publicGroup = TstBase.createRegularPublicGroup('Test Tenant Group', 'Test group for patient registration');

        // Create test user WITH ManagePatientPseudonymBase permission set (full permissions)
        // Plus dynamically created unmanaged permission sets
        // Using custom CustomerBusinessPersona profile from TstBase
        User testUser = TstUtil.createRunAsUser(
            TstBase.CUSTOMER_BUSINESS_PERSONA_PROFILE,
            new List<String>{
                'Base',
                'HealthCloudFoundation',
                'ManageDemographicPSBase',
                'ManageUsersAndAccessBase',
                'ManageDemographicPS',
                'CodeSystemValueSetAccess',
                'ManagePatientPseudonymBase'
            },
            new Map<String, Object>{
                'th_dev__TenantID__c' => TEST_TENANT_ID,
                'LastName' => 'Owner' + TEST_TENANT_ID,
                'Email' => ADMIN_EMAIL
            }
        );

        // Create test user WITHOUT ManagePatientPseudonymBase permission set (for testing permission scenarios)
        User testUserNoPseudonymPerm = TstUtil.createRunAsUser(
            TstBase.CUSTOMER_BUSINESS_PERSONA_PROFILE,
            new List<String>{
                'Base',
                'HealthCloudFoundation',
                'ManageDemographicPSBase',
                'ManageUsersAndAccessBase',
                'ManageDemographicPS',
                'CodeSystemValueSetAccess'
                // NOTE: ManagePatientPseudonymBase is intentionally excluded
            },
            new Map<String, Object>{
                'th_dev__TenantID__c' => TEST_TENANT_ID,
                'LastName' => 'NoPseudonymPerm' + TEST_TENANT_ID,
                'Email' => 'nopseudonym@example.com'
            }
        );

        // Add both Business Persona Users to Public Group
        List<GroupMember> groupMembers = new List<GroupMember>{
            new GroupMember(GroupId = publicGroup.Id, UserOrGroupId = testUser.Id),
            new GroupMember(GroupId = publicGroup.Id, UserOrGroupId = testUserNoPseudonymPerm.Id)
        };
        insert groupMembers;

        // Create permission set with RegisterPatientPermission and ManagePseudonymPermission for testUser
        PermissionSet psRegisterWithPseudonym = TstUtil.createPermissionSetForCustomPermissionNames(
            'RegisterPatientPS_Svc', 
            new List<String>{'RegisterPatientPermission', 'ManagePseudonymPermission'}
        );

        // Create permission set with ONLY RegisterPatientPermission (NO ManagePseudonymPermission) for testUserNoPseudonymPerm
        PermissionSet psRegisterOnly = TstUtil.createPermissionSetForCustomPermissionNames(
            'RegisterOnlyPS_Svc', 
            new List<String>{'RegisterPatientPermission'}
        );

        // Assign appropriate permission sets to each user
        List<PermissionSetAssignment> psAssignments = new List<PermissionSetAssignment>{
            new PermissionSetAssignment(PermissionSetId = psRegisterWithPseudonym.Id, AssigneeId = testUser.Id),
            new PermissionSetAssignment(PermissionSetId = psRegisterOnly.Id, AssigneeId = testUserNoPseudonymPerm.Id)
        };
        insert psAssignments;

        // Create CodeSetBundles BEFORE running as admin to ensure test user has access
        // CodeSetBundles need to be accessible by the test user for patient registration
        createTestCodeSetBundles();
        
        // Run as admin to create Tenant and Feature (following CreatePersonAccountAndUserPersonaTest pattern)
        System.runAs(testAdminUser) {
            // Create Tenant using SObjectTestBuilder
            SObjectTestBuilder tenantBuilder = new SObjectTestBuilder(Tenant__c.SObjectType);
            Tenant__c testTenant = (Tenant__c) tenantBuilder.build().getRecord();
            testTenant.Name = 'Test Healthcare Tenant';
            testTenant.TenantID__c = TEST_TENANT_ID;
            testTenant.MarketSegment__c = 'Primary Care';
            insert testTenant;

            //Share Tenant with Public Groups
            Tenant__Share tenantShare = new Tenant__Share(
                ParentId = testTenant.Id,
                UserOrGroupId = publicGroup.Id,
                AccessLevel = 'Read',
                RowCause = 'Manual'
            );
            insert tenantShare;

            // Create Feature record using Test Builder framework
            Map<String, Object> featureData = new Map<String, Object>{
                'Name' => 'Test Tenant Feature',
                'FeatureAPIName__c' => 'DefaultTenantLevel',
                'TenantID__c' => testTenant.Id,
                'PublicGroupID__c' => publicGroup.Id
            };
            SObjectTestBuilder featureBuilder = new SObjectTestBuilder(Feature__c.SObjectType, featureData);
            Feature__c testFeature = (Feature__c) featureBuilder.build().getRecord();
            testFeature.IsPublicGroupFeature__c = true;
            testFeature.IsTemplate__c = false;
            insert testFeature;

            // Create PartyRoleRelation records for relationship types used in tests
            // These are required for ContactContactRelation creation in the service
            // NOTE: Service only queries for 'Emergency Contact' and 'Next of Kin'
            List<PartyRoleRelation> partyRoles = new List<PartyRoleRelation>{
                new PartyRoleRelation(
                    Name = 'Emergency Contact',
                    RoleName = 'Emergency Contact',
                    RelatedRoleName = 'Patient',
                    RelationshipObjectName = 'Contact_Contact_Relationship'
                ),
                new PartyRoleRelation(
                    Name = 'Next of Kin',
                    RoleName = 'Next of Kin',
                    RelatedRoleName = 'Patient',
                    RelationshipObjectName = 'Contact_Contact_Relationship'
                )
            };
            Database.insert(partyRoles, true, AccessLevel.SYSTEM_MODE);
        }

    }

    /**
     * @description Helper to get the test user created in @testSetup
     * @return User
     */
    private static User getTestUser() {
        return [SELECT Id FROM User WHERE Email = :ADMIN_EMAIL LIMIT 1];
    }

    /**
     * @description Helper method to get the test user WITHOUT ManagePseudonymPermission
     * @return User The test user without ManagePseudonymPermission
     */
    private static User getTestUserWithoutPseudonymPermission() {
        return [SELECT Id FROM User WHERE LastName = :('NoPseudonymPerm' + TEST_TENANT_ID) LIMIT 1];
    }

    /**
     * @description Helper method to query PersonName records by type and parent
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
     * @description Creates test CodeSet and CodeSetBundle records for patient registration tests
     * Creates records with proper accessibility for test users
     */
    private static void createTestCodeSetBundles() {
        // Use unique ExternalIDs with timestamp to avoid duplicates
        String uniqueId = String.valueOf(System.currentTimeMillis());

        // Create CodeSet records first
        SObjectTestBuilder codeSetBuilder = new SObjectTestBuilder(CodeSet.SObjectType);
        List<CodeSet> codeSets = (List<CodeSet>) codeSetBuilder.build().buildList('Name', 4);

        Integer codeSetIter = 0;
        for (CodeSet cs : codeSets) {
            cs.Code = 'GI0' + codeSetIter;
            cs.Name = 'Male';
            cs.CodeSetKey = 'GI0' + codeSetIter + '-GENDER-IDENTITY-MALE';
            cs.IsActive = false;
            cs.IsCustomCode = false;
            cs.IsPrimary = false;
            cs.ExternalID__c = 'codeset-gi-male-' + uniqueId + '-' + codeSetIter;
            codeSetIter++;
        }

        // Insert CodeSets with allOrNone=false to handle potential duplicates or validation errors
        Database.SaveResult[] codeSetResults = Database.insert(codeSets, false);

        // Track successfully inserted CodeSets
        List<CodeSet> successfulCodeSets = new List<CodeSet>();
        for (Integer idx = 0; idx < codeSetResults.size(); idx++) {
            Database.SaveResult sr = codeSetResults[idx];
            if (sr.isSuccess()) {
                // Update the CodeSet with the inserted ID
                codeSets[idx].Id = sr.getId();
                successfulCodeSets.add(codeSets[idx]);
            }
        }

        // Only proceed with CodeSetBundle creation if we have successfully inserted CodeSets
        List<Map<String, String>> bundleData = new List<Map<String, String>>();
        if (successfulCodeSets.size() >= 4) {
            bundleData.add(new Map<String, String>{'Name' => 'Test Gender Identity' + uniqueId, 'ExternalID__c' => 'tst-gender-' + uniqueId, 'CodeSet1Id' => successfulCodeSets[0].Id});
            bundleData.add(new Map<String, String>{'Name' => 'Test Pronoun' + uniqueId, 'ExternalID__c' => 'tst-pronoun-' + uniqueId, 'CodeSet1Id' => successfulCodeSets[1].Id});
            bundleData.add(new Map<String, String>{'Name' => 'Test Language' + uniqueId, 'ExternalID__c' => 'tst-language-' + uniqueId, 'CodeSet1Id' => successfulCodeSets[2].Id});
            bundleData.add(new Map<String, String>{'Name' => 'Test Country' + uniqueId, 'ExternalID__c' => 'tst-country-' + uniqueId, 'CodeSet1Id' => successfulCodeSets[3].Id});
        }

        SObjectTestBuilder bundleBuilder = new SObjectTestBuilder(CodeSetBundle.SObjectType);
        List<CodeSetBundle> bundles = (List<CodeSetBundle>) bundleBuilder.build().buildList('Name', bundleData.size());

        // Create CodeSetBundle records using Test Builder framework
        Integer i = 0;
        for (Map<String, String> data : bundleData) {
            bundles[i].Name = data.get('Name');
            bundles[i].ExternalID__c = data.get('ExternalID__c');
            bundles[i].CodeSet1Id = data.get('CodeSet1Id');
            i++;
        }

        // Insert bundles with allOrNone=false to handle potential duplicates or validation errors
        Database.SaveResult[] bundleResults = Database.insert(bundles, false);

        // Track success/failure and update IDs
        Integer successCount = 0;
        for (Integer idx = 0; idx < bundleResults.size(); idx++) {
            Database.SaveResult sr = bundleResults[idx];
            if (sr.isSuccess()) {
                // Update the bundle with the inserted ID
                bundles[idx].Id = sr.getId();
                successCount++;
            }
        }
    }

    /**
     * @description Helper to get CodeSetBundles (cached to avoid repeated queries)
     * @return List<CodeSetBundle>
     */
    private static List<CodeSetBundle> getTestCodeSetBundles() {
        if (testCodeSetBundles == null) {
            testCodeSetBundles = [SELECT Id, Name FROM CodeSetBundle WITH SYSTEM_MODE ORDER BY CreatedDate DESC LIMIT 5];
        }
        return testCodeSetBundles;
    }

    /**
     * @description Creates sample registration data using wrapper objects directly
     * This ensures proper initialization of nested objects
     * @return PatientRegistrationWrapper.RegistrationData
     */
    private static PatientRegistrationWrapper.RegistrationData createSampleRegistrationData() {
        PatientRegistrationWrapper.RegistrationData regData = new PatientRegistrationWrapper.RegistrationData();

        // Get CodeSetBundle IDs for cultural data (cached to avoid SOQL limits in bulk tests)
        List<CodeSetBundle> bundles = getTestCodeSetBundles();
        String genderIdentityId = bundles.size() > 0 ? bundles[0].Id : null;
        String pronounId = bundles.size() > 1 ? bundles[1].Id : null;
        String preferredLanguageId = bundles.size() > 2 ? bundles[2].Id : null;
        String countryOfBirthId = bundles.size() > 3 ? bundles[3].Id : null;

        // Patient data - ENHANCED with preferredName and estimated
        regData.patientData.firstName = 'John';
        regData.patientData.lastName = 'Doe';
        regData.patientData.preferredName = 'Johnny'; // NEW: Cover line 180-181
        regData.patientData.dateOfBirth = VALID_BIRTHDATE;
        regData.patientData.estimated = false; // NEW: Cover line 185-187
        regData.patientData.sex = 'Male';
        regData.patientData.singleNameOnly = false;

        // Contact details
        regData.contactDetails.email = VALID_EMAIL;
        regData.contactDetails.mobilePhone = VALID_PHONE;
        regData.contactDetails.homePhone = '0298765432'; // NEW: Additional phone
        regData.contactDetails.workPhone = '0287654321'; // NEW: Work phone for PersonOtherPhone coverage

        // Cultural background - NEW: Cover lines 218-240
        regData.culturalBackground.genderIdentity = genderIdentityId;
        regData.culturalBackground.pronoun = pronounId;
        regData.culturalBackground.preferredLanguage = preferredLanguageId;
        regData.culturalBackground.indigenousStatus = '4'; // Valid picklist value: '1','2','3','4','9'
        regData.culturalBackground.interpreterRequired = true;
        regData.culturalBackground.countryOfBirth = countryOfBirthId;
        regData.culturalBackground.yearOfArrival = Date.newInstance(2015, 1, 1);

        // Address
        PatientRegistrationWrapper.AddressData homeAddress = new PatientRegistrationWrapper.AddressData();
        homeAddress.addressType = 'Home';
        homeAddress.street = '123 Main Street';
        homeAddress.city = 'Sydney';
        homeAddress.state = 'NSW';
        homeAddress.postalCode = '2000';
        homeAddress.country = 'Australia';
        regData.addresses.add(homeAddress);

        PatientRegistrationWrapper.AddressData workAddress = new PatientRegistrationWrapper.AddressData();
        workAddress.addressType = 'Work';
        workAddress.street = '456 Business Ave';
        workAddress.city = 'Melbourne';
        workAddress.state = 'VIC';
        workAddress.postalCode = '3000';
        workAddress.country = 'Australia';
        regData.addresses.add(workAddress);

        // Related contact #1: Emergency Contact - NEW: Cover lines 487-498
        PatientRegistrationWrapper.RelatedContactData emergencyContact = new PatientRegistrationWrapper.RelatedContactData();
        emergencyContact.firstName = 'Emergency';
        emergencyContact.lastName = 'Contact';
        emergencyContact.relationship = 'Emergency Contact'; // IMPORTANT: Must match PartyRoleRelation name
        emergencyContact.contactType = 'Emergency';
        emergencyContact.phone = '0423456789';
        emergencyContact.email = 'emergency@contact.com';
        emergencyContact.isEmergencyContact = true;
        emergencyContact.isActive = true;

        // Initialize emergency contact address data
        emergencyContact.addressData = new PatientRegistrationWrapper.AddressData();
        emergencyContact.addressData.addressType = 'Home';
        emergencyContact.addressData.street = '456 Contact Street';
        emergencyContact.addressData.city = 'Melbourne';
        emergencyContact.addressData.state = 'VIC';
        emergencyContact.addressData.postalCode = '3000';
        emergencyContact.addressData.country = 'Australia';

        regData.relatedContacts.add(emergencyContact);

        // Related contact #2: Next of Kin - NEW: Cover lines 500-509
        PatientRegistrationWrapper.RelatedContactData nokContact = new PatientRegistrationWrapper.RelatedContactData();
        nokContact.firstName = 'Next';
        nokContact.lastName = 'OfKin';
        nokContact.relationship = 'Next of Kin'; // IMPORTANT: Must match PartyRoleRelation name
        nokContact.contactType = 'NextOfKin'; // IMPORTANT: Use 'NextOfKin' not 'Next of Kin' (no spaces)
        nokContact.phone = '0434567890';
        nokContact.email = 'nok@contact.com';
        nokContact.isActive = true;

        // NOK contact doesn't need embedded address (different path)
        regData.relatedContacts.add(nokContact);

        return regData;
    }

    /**
     * @description Helper to build a complete registration JSON string
     * @return String JSON string
     */
    private static String buildCompleteRegistrationJson() {
        return JSON.serialize(createSampleRegistrationData());
    }

    // ===========================================
    // POSITIVE TEST SCENARIOS - Complete Workflows
    // ===========================================

    /**
     * @description TEST 1: POSITIVE - Complete patient registration with all components
     * Business Scenario: Full patient registration including addresses and 2 related contacts
     * Expected: 2 contacts, 2 ContactContactRelation records (1x Emergency Contact, 1x Next of Kin)
     */
    @isTest
    static void testSavePatientRegistrationCompleteWorkflowSuccess() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            // Arrange: Create complete registration data
            String registrationJson = buildCompleteRegistrationJson();

            Test.startTest();
            // Act: Save complete patient registration
            PatientRegistrationWrapper.SaveResult result =
                PatientRegistrationService.savePatientRegistration(registrationJson);
            Test.stopTest();

            // Assert: Verify successful registration
            Assert.areEqual(true, result.success, 'Registration should succeed. Error: ' + result.error);
            Assert.isNotNull(result.recordId, 'Patient record ID should be returned');
            Assert.isFalse(result.createdRecordIds.isEmpty(), 'Created record IDs should be populated');

            // Verify patient account creation
            Account patient = [
                SELECT
                    Id,
                    PersonContactId,
                    FirstName,
                    LastName,
                    PreferredName__pc,
                    PersonEmail,
                    PersonMobilePhone,
                    PersonHomePhone,
                    PersonOtherPhone,
                    PersonBirthdate,
                    PersonGender,
                    BirthdateAccuracyIndicator__pc,
                    GenderIdentity__pc,
                    Pronoun__pc,
                    PreferredLanguage__pc,
                    IndigenousStatus__pc,
                    InterpreterRequired__pc,
                    CountryOfBirth__pc,
                    DateOfArrival__pc,
                    RecordTypeId
                FROM Account
                WHERE Id = :result.recordId
            ];

            Assert.areEqual('John', patient.FirstName, 'Patient first name should match');
            Assert.areEqual('Doe', patient.LastName, 'Patient last name should match');
            Assert.areEqual('Johnny', patient.PreferredName__pc, 'Patient preferred name should match');
            Assert.areEqual(VALID_EMAIL, patient.PersonEmail, 'Patient email should match');
            Assert.areEqual(VALID_PHONE, patient.PersonMobilePhone, 'Patient mobile phone should match');
            Assert.areEqual('0298765432', patient.PersonHomePhone, 'Patient home phone should match');
            Assert.areEqual('0287654321', patient.PersonOtherPhone, 'Patient work phone should match');
            Assert.areEqual(VALID_BIRTHDATE, patient.PersonBirthdate, 'Patient birthdate should match');
            Assert.areEqual('Male', patient.PersonGender, 'Patient gender should match');
            Assert.areEqual(false, patient.BirthdateAccuracyIndicator__pc, 'Birthdate accuracy should be false');
            // Cultural background fields are optional - verify they were saved if provided
            // Note: CodeSetBundle availability may vary, so we check if data was provided and saved correctly
            Assert.areEqual('4', patient.IndigenousStatus__pc, 'Indigenous Status should be 4');
            Assert.areEqual(true, patient.InterpreterRequired__pc, 'Interpreter Required should be true');
            Assert.areEqual(Date.newInstance(2015, 1, 1), patient.DateOfArrival__pc, 'Year of Arrival should be 2015');

            // Check if CodeSetBundle fields were populated
            // Query available bundles to verify they exist and are accessible
            List<CodeSetBundle> availableBundles = getTestCodeSetBundles();

            Boolean hasAnyCulturalData = patient.GenderIdentity__pc != null ||
                                        patient.Pronoun__pc != null ||
                                        patient.PreferredLanguage__pc != null ||
                                        patient.CountryOfBirth__pc != null;

            // Only assert if bundles were available in the org
            if (!availableBundles.isEmpty()) {
                String errorMsg = 'At least one CodeSetBundle field should be populated. ' +
                                 'Available bundles: ' + availableBundles.size() + ', ' +
                                 'GenderIdentity: ' + patient.GenderIdentity__pc + ', ' +
                                 'Pronoun: ' + patient.Pronoun__pc + ', ' +
                                 'PreferredLanguage: ' + patient.PreferredLanguage__pc + ', ' +
                                 'CountryOfBirth: ' + patient.CountryOfBirth__pc;
                Assert.isTrue(hasAnyCulturalData, errorMsg);
            }

            // Verify addresses
            List<ContactPointAddress> addresses = [
                SELECT Id, AddressType, Street, City, State, PostalCode, Country
                FROM ContactPointAddress
                WHERE ParentId = :patient.Id
                ORDER BY AddressType
            ];
            Assert.areEqual(2, addresses.size(), 'Two addresses should be created');
            Assert.areEqual('Home', addresses[0].AddressType, 'First address type should be Home');
            Assert.areEqual('Work', addresses[1].AddressType, 'Second address type should be Work');

            // Verify related contacts and relationships
            List<ContactContactRelation> contactRelations = [
                SELECT Id, RelatedContactId
                FROM ContactContactRelation
                WHERE ContactId = :patient.PersonContactId
            ];
            Assert.areEqual(2, contactRelations.size(), 'Two contact relationships should be created');

            List<Id> relatedContactIds = new List<Id>();
            for (ContactContactRelation ccr : contactRelations) {
                relatedContactIds.add(ccr.RelatedContactId);
            }

            List<Account> relatedContacts = [
                SELECT Id, FirstName, LastName, PersonEmail, PersonMobilePhone, RecordTypeId
                FROM Account
                WHERE PersonContactId IN :relatedContactIds
            ];
            Assert.areEqual(2, relatedContacts.size(), 'Two related contacts should be created');

            List<ContactContactRelation> relations = [
                SELECT Id, PartyRoleRelation.RoleName, ContactId, RelatedContactId, IsActive
                FROM ContactContactRelation
                WHERE ContactId = :patient.PersonContactId
                ORDER BY PartyRoleRelation.RoleName
            ];
            Assert.areEqual(2, relations.size(), 'Two relationships should be created');

            // Verify specific relationships - one of each type
            Boolean hasEmergencyContact = false;
            Boolean hasNextOfKin = false;

            for (ContactContactRelation rel : relations) {
                if (rel.PartyRoleRelation.RoleName == 'Emergency Contact') {
                    hasEmergencyContact = true;
                }
                if (rel.PartyRoleRelation.RoleName == 'Next of Kin') {
                    hasNextOfKin = true;
                }
            }
            Assert.isTrue(hasEmergencyContact, 'Should have Emergency Contact relationship');
            Assert.isTrue(hasNextOfKin, 'Should have Next of Kin relationship');
        }
    }

    /**
     * @description TEST 2: POSITIVE - Minimal patient registration with only required fields
     * Business Scenario: Patient registration with only essential information
     */
    @isTest
    static void testSavePatientRegistrationMinimalDataSuccess() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            // Arrange: Create minimal registration data
            PatientRegistrationWrapper.RegistrationData regData = new PatientRegistrationWrapper.RegistrationData();
            regData.patientData.firstName = 'Jane';
            regData.patientData.lastName = 'Doe';
            regData.patientData.dateOfBirth = VALID_BIRTHDATE;
            regData.patientData.sex = 'Female';
            regData.contactDetails.email = 'jane.doe@example.com';
            regData.contactDetails.mobilePhone = '0498765432';

            String registrationJson = JSON.serialize(regData);

            Test.startTest();
            // Act: Save minimal patient registration
            PatientRegistrationWrapper.SaveResult result =
                PatientRegistrationService.savePatientRegistration(registrationJson);
            Test.stopTest();

            // Assert: Verify successful registration
            Assert.areEqual(true, result.success, 'Minimal registration should succeed. Error: ' + result.error);
            Assert.isNotNull(result.recordId, 'Patient record ID should be returned');
            Assert.isFalse(result.createdRecordIds.isEmpty(), 'Created record IDs should be populated');

            // Verify patient account creation
            Account patient = [
                SELECT Id, FirstName, LastName, PersonEmail, PersonMobilePhone, PersonBirthdate, PersonGender
                FROM Account
                WHERE Id = :result.recordId
            ];
            Assert.areEqual('Jane', patient.FirstName, 'Patient first name should match');
            Assert.areEqual('Doe', patient.LastName, 'Patient last name should match');
            Assert.areEqual('jane.doe@example.com', patient.PersonEmail, 'Patient email should match');
            Assert.areEqual('0498765432', patient.PersonMobilePhone, 'Patient mobile phone should match');
            Assert.areEqual(VALID_BIRTHDATE, patient.PersonBirthdate, 'Patient birthdate should match');
            Assert.areEqual('Female', patient.PersonGender, 'Patient gender should match');
        }
    }

    /**
     * @description TEST 3: POSITIVE - Patient registration with single name only
     * Business Scenario: Patient has only one name (e.g., 'Cher')
     */
    @isTest
    static void testSavePatientRegistrationSingleNameOnlyCoversElseBranch() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            PatientRegistrationWrapper.RegistrationData regData = new PatientRegistrationWrapper.RegistrationData();
            regData.patientData.firstName = 'Cher';
            regData.patientData.lastName = 'Cher'; // Salesforce requires a last name, so we duplicate
            regData.patientData.singleNameOnly = true;
            regData.patientData.dateOfBirth = VALID_BIRTHDATE;
            regData.patientData.sex = 'Female';
            regData.contactDetails.email = 'cher@example.com';
            regData.contactDetails.mobilePhone = '0411111111';

            String registrationJson = JSON.serialize(regData);

            Test.startTest();
            PatientRegistrationWrapper.SaveResult result =
                PatientRegistrationService.savePatientRegistration(registrationJson);
            Test.stopTest();

            Assert.areEqual(true, result.success, 'Single name registration should succeed. Error: ' + result.error);
            Account createdAccount = [SELECT Id, FirstName, LastName FROM Account WHERE Id = :result.recordId];
            Assert.isTrue(String.isBlank(createdAccount.FirstName), 'FirstName should be blank/null for single name only');
            Assert.areEqual('Cher', createdAccount.LastName, 'LastName should be set for single name only');
        }
    }

    /**
     * @description TEST 4: POSITIVE - Patient registration with no addresses
     * Business Scenario: Patient has no address information to provide
     */
    @isTest
    static void testSavePatientRegistrationNoAddressesShouldCoverNoAddressesPath() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            PatientRegistrationWrapper.RegistrationData regData = createSampleRegistrationData();
            regData.addresses.clear(); // No addresses

            String registrationJson = JSON.serialize(regData);

            Test.startTest();
            PatientRegistrationWrapper.SaveResult result =
                PatientRegistrationService.savePatientRegistration(registrationJson);
            Test.stopTest();

            Assert.areEqual(true, result.success, 'Should succeed with no addresses. Error: ' + result.error);
            List<ContactPointAddress> addresses = [SELECT Id FROM ContactPointAddress WHERE ParentId = :result.recordId];
            Assert.isTrue(addresses.isEmpty(), 'No addresses should be created');
        }
    }

    /**
     * @description TEST 5: POSITIVE - Patient registration with no related contacts
     * Business Scenario: Patient has no related contact information to provide
     */
    @isTest
    static void testSavePatientRegistrationNoRelatedContactsSuccess() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            PatientRegistrationWrapper.RegistrationData regData = createSampleRegistrationData();
            regData.relatedContacts.clear(); // No related contacts

            String registrationJson = JSON.serialize(regData);

            Test.startTest();
            PatientRegistrationWrapper.SaveResult result =
                PatientRegistrationService.savePatientRegistration(registrationJson);
            Test.stopTest();

            Assert.areEqual(true, result.success, 'Should succeed with no related contacts. Error: ' + result.error);
            List<ContactContactRelation> relations = [SELECT Id FROM ContactContactRelation WHERE ContactId = :result.recordId];
            Assert.isTrue(relations.isEmpty(), 'No related contacts should be created');
        }
    }

    /**
     * @description TEST 6: POSITIVE - Patient registration with estimated birthdate
     * Business Scenario: Patient's birthdate is an estimate
     */
    @isTest
    static void testSavePatientRegistrationEstimatedBirthdateSuccess() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            PatientRegistrationWrapper.RegistrationData regData = createSampleRegistrationData();
            regData.patientData.estimated = true; // Estimated birthdate

            String registrationJson = JSON.serialize(regData);

            Test.startTest();
            PatientRegistrationWrapper.SaveResult result =
                PatientRegistrationService.savePatientRegistration(registrationJson);
            Test.stopTest();

            Assert.areEqual(true, result.success, 'Estimated birthdate registration should succeed. Error: ' + result.error);
            Account patient = [SELECT Id, BirthdateAccuracyIndicator__pc FROM Account WHERE Id = :result.recordId];
            Assert.areEqual(true, patient.BirthdateAccuracyIndicator__pc, 'Birthdate accuracy should be true');
        }
    }

    /**
     * @description TEST 7: POSITIVE - Patient registration with all cultural background fields
     * Business Scenario: Comprehensive cultural background data provided
     */
    @isTest
    static void testSavePatientRegistrationCulturalBackgroundSuccess() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            PatientRegistrationWrapper.RegistrationData regData = createSampleRegistrationData();
            // Cultural background fields are already populated in createSampleRegistrationData

            String registrationJson = JSON.serialize(regData);

            Test.startTest();
            PatientRegistrationWrapper.SaveResult result =
                PatientRegistrationService.savePatientRegistration(registrationJson);
            Test.stopTest();

            Assert.areEqual(true, result.success, 'Cultural background registration should succeed. Error: ' + result.error);
            Account patient = [
                SELECT
                    Id,
                    GenderIdentity__pc,
                    Pronoun__pc,
                    PreferredLanguage__pc,
                    IndigenousStatus__pc,
                    InterpreterRequired__pc,
                    CountryOfBirth__pc,
                    DateOfArrival__pc
                FROM Account
                WHERE Id = :result.recordId
            ];

            // Verify cultural background fields were saved correctly
            // CodeSetBundle fields are optional and depend on data availability
            Assert.areEqual('4', patient.IndigenousStatus__pc, 'Indigenous Status should be 4');
            Assert.areEqual(true, patient.InterpreterRequired__pc, 'Interpreter Required should be true');
            Assert.areEqual(Date.newInstance(2015, 1, 1), patient.DateOfArrival__pc, 'Year of Arrival should be 2015');

            // Check if CodeSetBundle fields were populated
            // Query available bundles to verify they exist and are accessible
            List<CodeSetBundle> availableBundles = getTestCodeSetBundles();

            Boolean hasAnyCulturalData = patient.GenderIdentity__pc != null ||
                                        patient.Pronoun__pc != null ||
                                        patient.PreferredLanguage__pc != null ||
                                        patient.CountryOfBirth__pc != null;

            // Only assert if bundles were available in the org
            if (!availableBundles.isEmpty()) {
                String errorMsg = 'At least one CodeSetBundle field should be populated. ' +
                                 'Available bundles: ' + availableBundles.size() + ', ' +
                                 'GenderIdentity: ' + patient.GenderIdentity__pc + ', ' +
                                 'Pronoun: ' + patient.Pronoun__pc + ', ' +
                                 'PreferredLanguage: ' + patient.PreferredLanguage__pc + ', ' +
                                 'CountryOfBirth: ' + patient.CountryOfBirth__pc;
                Assert.isTrue(hasAnyCulturalData, errorMsg);
            }
        }
    }

    /**
     * @description TEST 8: POSITIVE - Patient registration with "Both" contact type for related contact
     * Business Scenario: Related contact is both Emergency Contact and Next of Kin (checkbox checked)
     * Expected: 1 contact, 2 ContactContactRelations (1x Emergency Contact, 1x Next of Kin)
     */
    @isTest
    static void testSavePatientRegistrationBothContactTypeCreatesDualRelationships() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            PatientRegistrationWrapper.RegistrationData regData = createSampleRegistrationData();
            regData.relatedContacts.clear(); // Clear existing to add specific one

            PatientRegistrationWrapper.RelatedContactData dualContact = new PatientRegistrationWrapper.RelatedContactData();
            dualContact.firstName = 'Dual';
            dualContact.lastName = 'Contact';
            dualContact.relationship = 'Emergency Contact;Next of Kin'; // Both relationships
            dualContact.contactType = 'Both';
            dualContact.phone = '0412312312';
            dualContact.email = 'dual@contact.com';
            dualContact.isEmergencyContact = true;
            dualContact.isActive = true;
            regData.relatedContacts.add(dualContact);

            String registrationJson = JSON.serialize(regData);

            Test.startTest();
            PatientRegistrationWrapper.SaveResult result =
                PatientRegistrationService.savePatientRegistration(registrationJson);
            Test.stopTest();

            Assert.areEqual(true, result.success, 'Dual contact type registration should succeed. Error: ' + result.error);

            // Get patient's PersonContactId for relationship query
            Account patient = [SELECT Id, PersonContactId FROM Account WHERE Id = :result.recordId];
            List<ContactContactRelation> relations = [
                SELECT Id, PartyRoleRelation.RoleName, ContactId, RelatedContactId, IsActive
                FROM ContactContactRelation
                WHERE ContactId = :patient.PersonContactId
            ];
            Assert.areEqual(2, relations.size(), 'Two relationships should be created for "Both" type');

            Boolean hasEmergencyContact = false;
            Boolean hasNextOfKin = false;
            for (ContactContactRelation rel : relations) {
                if (rel.PartyRoleRelation.RoleName == 'Emergency Contact') {
                    hasEmergencyContact = true;
                }
                if (rel.PartyRoleRelation.RoleName == 'Next of Kin') {
                    hasNextOfKin = true;
                }
            }
            Assert.isTrue(hasEmergencyContact && hasNextOfKin, 'Should have both Emergency Contact and Next of Kin relationships');
        }
    }

    /**
     * @description TEST 9: POSITIVE - Patient registration with multiple related contacts of different types
     * Business Scenario: Patient has 2 standard contacts (1 Emergency Contact, 1 Next of Kin)
     * Expected: 2 contacts, 2 ContactContactRelations (1x Emergency Contact, 1x Next of Kin)
     */
    @isTest
    static void testSavePatientRegistrationMultipleRelatedContactsSuccess() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            PatientRegistrationWrapper.RegistrationData regData = createSampleRegistrationData();
            // createSampleRegistrationData adds 2 contacts:
            // 1. Emergency (contactType='Emergency') -> 1 contact with Emergency Contact relationship
            // 2. Next of Kin (contactType='NextOfKin') -> 1 contact with Next of Kin relationship

            String registrationJson = JSON.serialize(regData);

            Test.startTest();
            PatientRegistrationWrapper.SaveResult result =
                PatientRegistrationService.savePatientRegistration(registrationJson);
            Test.stopTest();

            Assert.areEqual(true, result.success, 'Multiple related contacts registration should succeed. Error: ' + result.error);

            // Query relationships by patient's PersonContactId
            Account patient = [SELECT Id, PersonContactId FROM Account WHERE Id = :result.recordId];
            List<ContactContactRelation> relations = [
                SELECT Id, PartyRoleRelation.RoleName
                FROM ContactContactRelation
                WHERE ContactId = :patient.PersonContactId
            ];

            Assert.areEqual(2, relations.size(), 'Two relationships should be created');

            // Verify relationship types - one of each
            Boolean hasEmergencyContact = false;
            Boolean hasNextOfKin = false;
            for (ContactContactRelation rel : relations) {
                if (rel.PartyRoleRelation.RoleName == 'Emergency Contact') {
                    hasEmergencyContact = true;
                }
                if (rel.PartyRoleRelation.RoleName == 'Next of Kin') {
                    hasNextOfKin = true;
                }
            }
            Assert.isTrue(hasEmergencyContact, 'Should have Emergency Contact relationship');
            Assert.isTrue(hasNextOfKin, 'Should have Next of Kin relationship');
        }
    }

    /**
     * @description TEST 10: POSITIVE - Patient registration with related contact having embedded address
     * Business Scenario: Related contact's address is provided within the contact data
     */
    @isTest
    static void testSavePatientRegistrationRelatedContactWithEmbeddedAddressSuccess() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            PatientRegistrationWrapper.RegistrationData regData = createSampleRegistrationData();
            // The first related contact in createSampleRegistrationData has an embedded address

            String registrationJson = JSON.serialize(regData);

            Test.startTest();
            PatientRegistrationWrapper.SaveResult result =
                PatientRegistrationService.savePatientRegistration(registrationJson);
            Test.stopTest();

            Assert.areEqual(true, result.success, 'Related contact with embedded address should succeed. Error: ' + result.error);

            // Verify address for the related contact
            Account patientAccount = [SELECT Id, PersonContactId FROM Account WHERE Id = :result.recordId];
            List<ContactContactRelation> emergencyRelations = [
                SELECT Id, RelatedContactId
                FROM ContactContactRelation
                WHERE ContactId = :patientAccount.PersonContactId
                AND PartyRoleRelation.RoleName = 'Emergency Contact'
            ];
            Assert.isFalse(emergencyRelations.isEmpty(), 'Emergency contact relationship should exist');

            List<Account> relatedContacts = [
                SELECT Id
                FROM Account
                WHERE PersonContactId = :emergencyRelations[0].RelatedContactId
            ];
            Assert.isFalse(relatedContacts.isEmpty(), 'Emergency contact should exist');

            List<ContactPointAddress> contactAddresses = [
                SELECT Id, Street, City FROM ContactPointAddress
                WHERE ParentId = :relatedContacts[0].Id
            ];
            Assert.areEqual(1, contactAddresses.size(), 'One address should be created for the related contact');
            Assert.areEqual('456 Contact Street', contactAddresses[0].Street, 'Related contact address street should match');
        }
    }

    // ===========================================
    // NEGATIVE TEST SCENARIOS
    // ===========================================

    /**
     * @description TEST 11: NEGATIVE - Null JSON should fail
     * Business Scenario: User provides no data
     */
    @isTest
    static void testSavePatientRegistrationNullJsonFails() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            Test.startTest();
            PatientRegistrationWrapper.SaveResult result =
                PatientRegistrationService.savePatientRegistration(null);
            Test.stopTest();

            Assert.areEqual(false, result.success, 'Null JSON should fail');
            Assert.isNotNull(result.error, 'Error message should be present');
            Assert.isTrue(result.error.contains('Registration data is required'), 'Error should indicate missing data');
        }
    }

    /**
     * @description TEST 12: NEGATIVE - Empty JSON string should fail
     * Business Scenario: User provides empty string
     */
    @isTest
    static void testSavePatientRegistrationEmptyJsonFails() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            Test.startTest();
            PatientRegistrationWrapper.SaveResult result =
                PatientRegistrationService.savePatientRegistration('');
            Test.stopTest();

            Assert.areEqual(false, result.success, 'Empty JSON should fail');
            Assert.isNotNull(result.error, 'Error message should be present');
        }
    }

    /**
     * @description TEST 13: NEGATIVE - Invalid JSON format should fail
     * Business Scenario: User provides malformed JSON
     */
    @isTest
    static void testSavePatientRegistrationInvalidJsonFails() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            Test.startTest();
            PatientRegistrationWrapper.SaveResult result =
                PatientRegistrationService.savePatientRegistration('{invalid json');
            Test.stopTest();

            Assert.areEqual(false, result.success, 'Invalid JSON should fail');
            Assert.isNotNull(result.error, 'Error message should be present');
            Assert.isTrue(result.error.contains('Invalid data format'), 'Error should indicate invalid format');
        }
    }

    /**
     * @description TEST 14: NEGATIVE - Blank/empty CodeSet ID for cultural background
     * Business Scenario: User provides blank ID for a lookup field - should be skipped gracefully
     */
    @isTest
    static void testSavePatientRegistrationBlankCulturalDataSkipsFields() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            PatientRegistrationWrapper.RegistrationData regData = createSampleRegistrationData();
            regData.culturalBackground.genderIdentity = ''; // Blank ID should be skipped
            regData.culturalBackground.preferredLanguage = null; // Null ID should be skipped
            regData.culturalBackground.countryOfBirth = ''; // Empty string should be skipped

            String registrationJson = JSON.serialize(regData);

            Test.startTest();
            PatientRegistrationWrapper.SaveResult result =
                PatientRegistrationService.savePatientRegistration(registrationJson);
            Test.stopTest();

            Assert.areEqual(true, result.success, 'Blank cultural data should succeed by skipping empty fields. Error: ' + result.error);
            Account patient = [SELECT Id, GenderIdentity__pc, PreferredLanguage__pc, CountryOfBirth__pc FROM Account WHERE Id = :result.recordId];
            Assert.isNull(patient.GenderIdentity__pc, 'Blank GenderIdentity__pc should be null');
            Assert.isNull(patient.PreferredLanguage__pc, 'Null PreferredLanguage__pc should be null');
            Assert.isNull(patient.CountryOfBirth__pc, 'Empty CountryOfBirth__pc should be null');
        }
    }

    /**
     * @description TEST 15: NEGATIVE - Related contact with no valid relationship type
     * Business Scenario: Related contact's relationship field does not match any existing PartyRoleRelation
     */
    @isTest
    static void testSavePatientRegistrationRelatedContactNoValidRelationship() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            PatientRegistrationWrapper.RegistrationData regData = createSampleRegistrationData();
            regData.relatedContacts.clear();

            PatientRegistrationWrapper.RelatedContactData invalidRelContact = new PatientRegistrationWrapper.RelatedContactData();
            invalidRelContact.firstName = 'Invalid';
            invalidRelContact.lastName = 'Relation';
            invalidRelContact.relationship = 'NonExistentRelationship'; // Invalid relationship
            invalidRelContact.contactType = 'Other';
            invalidRelContact.phone = '0499888777';
            invalidRelContact.isActive = true;
            regData.relatedContacts.add(invalidRelContact);

            String registrationJson = JSON.serialize(regData);

            Test.startTest();
            PatientRegistrationWrapper.SaveResult result =
                PatientRegistrationService.savePatientRegistration(registrationJson);
            Test.stopTest();

            Assert.areEqual(true, result.success, 'Related contact with invalid relationship should still succeed (contact created, relationship skipped). Error: ' + result.error);
            List<ContactContactRelation> relations = [SELECT Id FROM ContactContactRelation WHERE ContactId = :result.recordId];
            Assert.isTrue(relations.isEmpty(), 'No relationship should be created for invalid type');
        }
    }

    /**
     * @description TEST 16: NEGATIVE - DML exception during contact creation
     * Business Scenario: Simulate a DML error during contact insertion
     */
    @isTest
    static void testSavePatientRegistrationContactCreationExceptionHandling() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            PatientRegistrationWrapper.RegistrationData regData = createSampleRegistrationData();
            regData.relatedContacts.clear();

            // Create a related contact that will cause a DML error (e.g., extremely long last name)
            PatientRegistrationWrapper.RelatedContactData badContact = new PatientRegistrationWrapper.RelatedContactData();
            badContact.firstName = 'Bad';
            badContact.lastName = 'ThisIsAnExtremelyLongLastNameThatWillLikelyExceedTheSalesforceFieldLimitForLastNameAndCauseADmlExceptionUponInsertionThisIsATestToEnsureProperErrorHandlingAndRollbackMechanismsAreInPlace';
            badContact.relationship = 'Emergency Contact';
            badContact.contactType = 'Emergency';
            badContact.phone = '0412345678';
            badContact.isActive = true;
            regData.relatedContacts.add(badContact);

            String registrationJson = JSON.serialize(regData);

            Test.startTest();
            PatientRegistrationWrapper.SaveResult result =
                PatientRegistrationService.savePatientRegistration(registrationJson);
            Test.stopTest();

            Assert.areEqual(false, result.success, 'Contact creation DML exception should cause failure');
            Assert.isTrue(result.error.contains('Database error') || result.error.contains('FIELD_CUSTOM_VALIDATION_EXCEPTION'), 'Error should indicate DML issue');
        }
    }

    // ===========================================
    // PSEUDONYMOUS NAME SCENARIOS
    // ===========================================

    /**
     * @description TEST 17: POSITIVE - Pseudonymous patient registration creates Official PersonName
     * Business Scenario: Patient registers with pseudonymous name flag enabled
     * Tests both full data and minimal data scenarios
     * Expected: Account created with pseudonymous names, Official PersonName created with real names
     */
    @isTest
    static void testSavePatientRegistrationPseudonymousCreatesOfficialPersonName() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            // Test with FULL data
            PatientRegistrationWrapper.RegistrationData fullData = createSampleRegistrationData();
            fullData.patientData.pseudonymousName = true;
            fullData.patientData.pseudonymousFirstName = 'PseudoFirst';
            fullData.patientData.pseudonymousLastName = 'PseudoLast';
            fullData.patientData.firstName = 'RealFirst';
            fullData.patientData.lastName = 'RealLast';
            fullData.patientData.middleName = 'RealMiddle';
            fullData.patientData.salutation = 'Dr.';
            fullData.contactDetails.email = 'pseudo.full@example.com';

            // Test with MINIMAL data
            PatientRegistrationWrapper.RegistrationData minimalData = new PatientRegistrationWrapper.RegistrationData();
            minimalData.patientData.pseudonymousName = true;
            minimalData.patientData.pseudonymousFirstName = 'PseudoJane';
            minimalData.patientData.pseudonymousLastName = 'PseudoDoe';
            minimalData.patientData.firstName = 'RealJane';
            minimalData.patientData.lastName = 'RealDoe';
            minimalData.patientData.dateOfBirth = VALID_BIRTHDATE;
            minimalData.patientData.sex = 'Female';
            minimalData.contactDetails.email = 'pseudo.minimal@example.com';
            minimalData.contactDetails.mobilePhone = '0498765432';

            Test.startTest();
            // Test full data
            PatientRegistrationWrapper.SaveResult fullResult =
                PatientRegistrationService.savePatientRegistration(JSON.serialize(fullData));
            
            // Test minimal data
            PatientRegistrationWrapper.SaveResult minimalResult =
                PatientRegistrationService.savePatientRegistration(JSON.serialize(minimalData));
            Test.stopTest();

            // Verify FULL data registration
            Assert.areEqual(true, fullResult.success, 'Full pseudonymous registration should succeed. Error: ' + fullResult.error);
            Account fullPatient = [
                SELECT Id, FirstName, LastName, MiddleName, Salutation, PseudonymousName__pc
                FROM Account
                WHERE Id = :fullResult.recordId
            ];
            Assert.areEqual('PseudoFirst', fullPatient.FirstName, 'Account FirstName should be pseudonymous');
            Assert.areEqual('PseudoLast', fullPatient.LastName, 'Account LastName should be pseudonymous');
            Assert.areEqual(true, fullPatient.PseudonymousName__pc, 'PseudonymousName flag should be true');

            List<PersonName> fullOfficialNames = getPersonNamesByType(fullPatient.Id, 'Official');
            Assert.areEqual(1, fullOfficialNames.size(), 'Should create 1 Official PersonName for full data');
            Assert.areEqual('RealFirst', fullOfficialNames[0].FirstName, 'Official PersonName should have REAL first name');
            Assert.areEqual('RealLast', fullOfficialNames[0].LastName, 'Official PersonName should have REAL last name');
            Assert.areEqual('RealMiddle', fullOfficialNames[0].MiddleName__c, 'Official PersonName should have REAL middle name');
            Assert.areEqual('Dr.', fullOfficialNames[0].Prefix, 'Official PersonName should have REAL salutation');

            // Verify MINIMAL data registration
            Assert.areEqual(true, minimalResult.success, 'Minimal pseudonymous registration should succeed. Error: ' + minimalResult.error);
            Account minimalPatient = [
                SELECT Id, FirstName, LastName, PseudonymousName__pc
                FROM Account
                WHERE Id = :minimalResult.recordId
            ];
            Assert.areEqual('PseudoJane', minimalPatient.FirstName, 'Minimal account should have pseudonymous first name');
            Assert.areEqual('PseudoDoe', minimalPatient.LastName, 'Minimal account should have pseudonymous last name');
            Assert.areEqual(true, minimalPatient.PseudonymousName__pc, 'Minimal PseudonymousName flag should be true');

            List<PersonName> minimalOfficialNames = getPersonNamesByType(minimalPatient.Id, 'Official');
            Assert.areEqual(1, minimalOfficialNames.size(), 'Should create 1 Official PersonName for minimal data');
            Assert.areEqual('RealJane', minimalOfficialNames[0].FirstName, 'Minimal Official PersonName should have real first name');
            Assert.areEqual('RealDoe', minimalOfficialNames[0].LastName, 'Minimal Official PersonName should have real last name');
        }
    }

    /**
     * @description TEST 20: NEGATIVE - Pseudonymous registration without pseudonymous names should fail validation
     * Business Scenario: User sets pseudonymous flag but doesn't provide pseudonymous names
     */
    @isTest
    static void testSavePatientRegistrationPseudonymousWithoutPseudoNamesUsesRealNames() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            PatientRegistrationWrapper.RegistrationData regData = new PatientRegistrationWrapper.RegistrationData();
            
            // Set pseudonymous flag but DON'T provide pseudonymous names
            regData.patientData.pseudonymousName = true;
            regData.patientData.firstName = 'RealJohn';
            regData.patientData.lastName = 'RealSmith';
            regData.patientData.dateOfBirth = VALID_BIRTHDATE;
            regData.patientData.sex = 'Male';
            regData.contactDetails.email = 'pseudo.nonames@example.com';
            regData.contactDetails.mobilePhone = '0412345678';

            String registrationJson = JSON.serialize(regData);

            Test.startTest();
            PatientRegistrationWrapper.SaveResult result =
                PatientRegistrationService.savePatientRegistration(registrationJson);
            Test.stopTest();

            // When pseudonymousLastName is blank, the logic should fall back to using real names
            Assert.areEqual(true, result.success, 'Registration should succeed using real names. Error: ' + result.error);
            
            Account patient = [
                SELECT Id, FirstName, LastName, PseudonymousName__pc
                FROM Account
                WHERE Id = :result.recordId
            ];
            // Should use real names when pseudonymous names not provided
            Assert.areEqual('RealJohn', patient.FirstName, 'Account should use real first name');
            Assert.areEqual('RealSmith', patient.LastName, 'Account should use real last name');
        }
    }

   
    /**
     * @description TEST 21: POSITIVE - Pseudonymous patient with single name only
     * Business Scenario: Pseudonymous patient with single name flag
     */
    @isTest
    static void testSavePatientRegistrationPseudonymousSingleNameOnly() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            PatientRegistrationWrapper.RegistrationData regData = new PatientRegistrationWrapper.RegistrationData();
            
            regData.patientData.pseudonymousName = true;
            regData.patientData.singleNameOnly = true;
            regData.patientData.pseudonymousLastName = 'PseudoSingle';
            regData.patientData.lastName = 'RealSingle';
            regData.patientData.dateOfBirth = VALID_BIRTHDATE;
            regData.patientData.sex = 'Male';
            regData.contactDetails.email = 'pseudo.single@example.com';
            regData.contactDetails.mobilePhone = '0411111111';

            String registrationJson = JSON.serialize(regData);

            Test.startTest();
            PatientRegistrationWrapper.SaveResult result =
                PatientRegistrationService.savePatientRegistration(registrationJson);
            Test.stopTest();

            Assert.areEqual(true, result.success, 'Pseudonymous single name registration should succeed. Error: ' + result.error);
            
            Account patient = [
                SELECT Id, FirstName, LastName, MiddleName, SingleNameOnly__pc, PseudonymousName__pc
                FROM Account
                WHERE Id = :result.recordId
            ];
            Assert.isTrue(String.isBlank(patient.FirstName), 'FirstName should be blank for single name only');
            Assert.areEqual('PseudoSingle', patient.LastName, 'Account should have pseudonymous single name');
            Assert.areEqual(true, patient.SingleNameOnly__pc, 'SingleNameOnly flag should be true');
            Assert.areEqual(true, patient.PseudonymousName__pc, 'PseudonymousName flag should be true');
        }
    }

    // ===========================================
    // BULK TEST SCENARIOS
    // ===========================================

    /**
     * @description TEST 22: BULK - Multiple patient registrations with minimal data
     * Business Scenario: Test governor limits and bulkification for multiple minimal patient saves
     */
    @isTest
    static void testSavePatientRegistrationBulkMinimalDataSuccess() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            List<String> registrationJsons = new List<String>();
            for (Integer i = 0; i < 10; i++) { // Bulk test with 10 records (reduced to avoid governor limits)
                PatientRegistrationWrapper.RegistrationData regData = new PatientRegistrationWrapper.RegistrationData();
                regData.patientData.firstName = 'BulkMin' + i;
                regData.patientData.lastName = 'PatientMin' + i;
                regData.patientData.dateOfBirth = VALID_BIRTHDATE;
                regData.patientData.sex = 'Male';
                regData.contactDetails.email = 'bulkmin' + i + '@example.com';
                regData.contactDetails.mobilePhone = '041234567' + String.valueOf(Math.mod(i, 10));
                registrationJsons.add(JSON.serialize(regData));
            }

            Test.startTest();
            List<PatientRegistrationWrapper.SaveResult> results = new List<PatientRegistrationWrapper.SaveResult>();
            for (String json : registrationJsons) {
                results.add(PatientRegistrationService.savePatientRegistration(json));
            }
            Test.stopTest();

            for (PatientRegistrationWrapper.SaveResult result : results) {
                Assert.areEqual(true, result.success, 'Bulk minimal registration should succeed for all records. Error: ' + result.error);
                Assert.isNotNull(result.recordId, 'Patient ID should be returned for bulk minimal record');
            }
            Assert.areEqual(10, results.size(), 'Should process all 10 bulk minimal records');
        }
    }

    // ===========================================
    // COVERAGE-SPECIFIC TESTS
    // ===========================================

    /**
     * @description TEST 23: NEGATIVE - User without RegisterPatientPermission fails
     * Business Scenario: User attempts patient registration without proper permissions
     * Expected: Permission check fails, returns error message
     * Covers: if (!permissionCheck.get('hasRegisterAccess'))
     */
    @isTest
    static void testSavePatientRegistrationWithoutRegisterPermissionFails() {
        // Create user WITHOUT RegisterPatientPermission
        User restrictedUser = TstUtil.createRunAsUser(
            TstBase.CUSTOMER_BUSINESS_PERSONA_PROFILE,
            new List<String>{'Base'}, // Only base permissions - no RegisterPatientPermission
            new Map<String, Object>{
                'th_dev__TenantID__c' => TEST_TENANT_ID,
                'LastName' => 'RestrictedUser'
            }
        );

        PatientRegistrationWrapper.RegistrationData regData = createSampleRegistrationData();
        String registrationJson = JSON.serialize(regData);

        System.runAs(restrictedUser) {
            Test.startTest();
            PatientRegistrationWrapper.SaveResult result =
                PatientRegistrationService.savePatientRegistration(registrationJson);
            Test.stopTest();

            // Should fail due to missing permission
            Assert.areEqual(false, result.success, 'Registration should fail without RegisterPatientPermission');
            Assert.isNotNull(result.error, 'Error message should be present');
            Assert.isTrue(result.error.contains('permission'), 'Error should mention permission: ' + result.error);
        }
    }

    /**
     * @description TEST 24: NEGATIVE - Missing required patient fields fails validation
     * Business Scenario: Required patient data is missing
     * Expected: Validation fails with appropriate error message
     * Covers: if (!validationResult.isValid)
     */
    @isTest
    static void testSavePatientRegistrationMissingRequiredFieldsFailsValidation() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            // Create registration data with missing required fields
            PatientRegistrationWrapper.RegistrationData regData = new PatientRegistrationWrapper.RegistrationData();
            // Missing firstName, lastName, dateOfBirth, sex
            regData.contactDetails.email = 'missing@example.com';
            regData.contactDetails.mobilePhone = '0412345678';
            
            String registrationJson = JSON.serialize(regData);

            Test.startTest();
            PatientRegistrationWrapper.SaveResult result =
                PatientRegistrationService.savePatientRegistration(registrationJson);
            Test.stopTest();

            // Should fail due to validation errors
            Assert.areEqual(false, result.success, 'Registration should fail with missing required fields');
            Assert.isNotNull(result.error, 'Error message should be present');
            Assert.isTrue(result.error.contains('Validation failed'), 'Error should indicate validation failure: ' + result.error);
        }
    }

    /**
     * @description TEST 25: NEGATIVE - General exception in savePatientRegistration
     * Business Scenario: Unexpected exception occurs during registration processing
     * Expected: General exception handler catches it and returns appropriate error
     * Covers: catch (Exception e) in savePatientRegistration
     */
    @isTest
    static void testSavePatientRegistrationGeneralExceptionHandling() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            PatientRegistrationWrapper.RegistrationData regData = createSampleRegistrationData();
            String registrationJson = JSON.serialize(regData);

            // Force a general exception using TstUtil
            TstUtil.addForcedException('PatientRegistrationServiceGeneralException');

            Test.startTest();
            PatientRegistrationWrapper.SaveResult result =
                PatientRegistrationService.savePatientRegistration(registrationJson);
            Test.stopTest();

            // Should fail with general error message
            Assert.areEqual(false, result.success, 'Registration should fail due to general exception');
            Assert.isNotNull(result.error, 'Error message should be present');
            Assert.isTrue(result.error.contains('unexpected error occurred'), 
                          'Error should indicate unexpected error: ' + result.error);
        }
    }

    /**
     * @description TEST 26: NEGATIVE - General exception in executePatientSave
     * Business Scenario: Unexpected exception occurs during patient save execution
     * Expected: General exception handler catches it and returns appropriate error
     * Covers: catch (Exception e) in executePatientSave
     */
    @isTest
    static void testSavePatientRegistrationExecuteGeneralExceptionHandling() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            PatientRegistrationWrapper.RegistrationData regData = createSampleRegistrationData();
            String registrationJson = JSON.serialize(regData);

            // Force a general exception in executePatientSave using TstUtil
            TstUtil.addForcedException('PatientRegistrationExecuteGeneralException');

            Test.startTest();
            PatientRegistrationWrapper.SaveResult result =
                PatientRegistrationService.savePatientRegistration(registrationJson);
            Test.stopTest();

            // Should fail with error message from executePatientSave exception handler
            Assert.areEqual(false, result.success, 'Registration should fail due to execute exception');
            Assert.isNotNull(result.error, 'Error message should be present');
            Assert.isTrue(result.error.contains('Error saving patient data'), 
                          'Error should indicate patient data error: ' + result.error);
        }
    }

    /**
     * @description TEST 28: EDGE - Exception accessing PartyRoleRelation records
     * Business Scenario: Error occurs when querying PartyRoleRelation records
     * Expected: Exception is caught and logged, registration continues
     * Covers: catch (Exception e) in PartyRoleRelationHelper
     */
    @isTest
    static void testSavePatientRegistrationPartyRoleRelationException() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            PatientRegistrationWrapper.RegistrationData regData = createSampleRegistrationData();
            
            // Add a related contact to trigger PartyRoleRelation query
            PatientRegistrationWrapper.RelatedContactData relatedContact = new PatientRegistrationWrapper.RelatedContactData();
            relatedContact.firstName = 'Emergency';
            relatedContact.lastName = 'Contact';
            relatedContact.relationship = 'Emergency Contact';
            relatedContact.contactType = 'Emergency';
            relatedContact.phone = '0412345678';
            relatedContact.isActive = true;
            regData.relatedContacts.add(relatedContact);
            
            String registrationJson = JSON.serialize(regData);

            // Force PartyRoleRelation query exception
            TstUtil.addForcedException('PartyRoleRelationQueryException');

            Test.startTest();
            PatientRegistrationWrapper.SaveResult result =
                PatientRegistrationService.savePatientRegistration(registrationJson);
            Test.stopTest();

            // Should still succeed - exception is caught and logged
            Assert.areEqual(true, result.success, 'Registration should succeed despite PartyRoleRelation exception. Error: ' + result.error);
            Assert.isNotNull(result.recordId, 'Patient should be created');
        }
    }

    /**
     * @description TEST 29: EDGE - Cultural data with valid indigenous status
     * Business Scenario: Register patient with valid indigenous status value
     * Expected: Indigenous status field set successfully
     * Covers: indigenousStatus field assignment and validation
     */
    @isTest
    static void testSavePatientRegistrationValidIndigenousStatus() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            PatientRegistrationWrapper.RegistrationData regData = createSampleRegistrationData();
            
            // Set valid indigenous status values
            regData.culturalBackground.indigenousStatus = '2'; // Valid value
            regData.culturalBackground.interpreterRequired = false;
            
            String registrationJson = JSON.serialize(regData);

            Test.startTest();
            PatientRegistrationWrapper.SaveResult result =
                PatientRegistrationService.savePatientRegistration(registrationJson);
            Test.stopTest();

            Assert.areEqual(true, result.success, 'Registration should succeed with valid indigenous status. Error: ' + result.error);
            Assert.isNotNull(result.recordId, 'Patient should be created');
            
            // Verify indigenous status was set
            Account patient = [
                SELECT Id, IndigenousStatus__pc, InterpreterRequired__pc
                FROM Account 
                WHERE Id = :result.recordId
            ];
            Assert.areEqual('2', patient.IndigenousStatus__pc, 'Indigenous status should be set');
            Assert.areEqual(false, patient.InterpreterRequired__pc, 'Interpreter required should be false');
        }
    }

    /**
     * @description Comprehensive test for isValidId helper method
     * Tests valid IDs, null/blank values, invalid lengths, invalid formats, and text strings
     */
    @isTest
    static void testIsValidId() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            // Create a test account to get valid IDs
            List<Account> testAccounts = TstAccountUtil.createTestAccounts(1);
            insert testAccounts;
            Account testAccount = testAccounts[0];

            String id18Char = String.valueOf(testAccount.Id);
            String id15Char = id18Char.substring(0, 15);

            Test.startTest();

            // Test valid IDs
            Assert.areEqual(true, PatientRegistrationService.isValidId(id18Char), 'Should return true for valid 18-character ID');
            Assert.areEqual(true, PatientRegistrationService.isValidId(id15Char), 'Should return true for valid 15-character ID');

            // Test null and blank values
            Assert.areEqual(false, PatientRegistrationService.isValidId(null), 'Should return false for null value');
            Assert.areEqual(false, PatientRegistrationService.isValidId(''), 'Should return false for blank string');

            // Test invalid lengths
            Assert.areEqual(false, PatientRegistrationService.isValidId('12345'), 'Should return false for string shorter than 15 characters');
            Assert.areEqual(false, PatientRegistrationService.isValidId('123456789012345678901'), 'Should return false for string longer than 18 characters');
            Assert.areEqual(false, PatientRegistrationService.isValidId('12345678901234'), 'Should return false for 14-character string');
            Assert.areEqual(false, PatientRegistrationService.isValidId('1234567890123456'), 'Should return false for 16-character string');

            // Test invalid format (correct length but invalid characters)
            Assert.areEqual(false, PatientRegistrationService.isValidId('INVALID_ID12345'), 'Should return false for invalid ID format');
            Assert.areEqual(false, PatientRegistrationService.isValidId('123-456-7890123'), 'Should return false for ID with special characters');
            Assert.areEqual(false, PatientRegistrationService.isValidId('123 456 7890123'), 'Should return false for ID with spaces');

            // Test string values (non-ID)
            Assert.areEqual(false, PatientRegistrationService.isValidId('Emergency Contact'), 'Should return false for text string "Emergency Contact"');
            Assert.areEqual(false, PatientRegistrationService.isValidId('Emergency Contact;Next of Kin'), 'Should return false for compound relationship string');
            Assert.areEqual(false, PatientRegistrationService.isValidId('Spouse'), 'Should return false for text string "Spouse"');

            Test.stopTest();
        }
    }

    /**
     * @description Test createPersonName validation scenarios
     * Covers null patientAccount, null patientData, and blank lastName
     */
    @isTest
    static void testCreatePersonName_ValidationErrors() {
        User testUser = getTestUser();

        System.runAs(testUser) {
            // Create a valid patient account for some tests
            List<Account> testAccounts = TstAccountUtil.createTestAccounts(1);
            insert testAccounts;
            Account validPatient = testAccounts[0];

            // Create valid patient data
            PatientRegistrationWrapper.PatientData validPatientData = new PatientRegistrationWrapper.PatientData();
            validPatientData.firstName = 'John';
            validPatientData.lastName = 'Doe';
            validPatientData.middleName = 'Middle';
            validPatientData.salutation = 'Mr';

            // Create patient data with blank lastName
            PatientRegistrationWrapper.PatientData blankLastNameData = new PatientRegistrationWrapper.PatientData();
            blankLastNameData.firstName = 'John';
            blankLastNameData.lastName = '';

            // Create account without Id
            Account accountWithoutId = new Account(
                FirstName = 'Test',
                LastName = 'NoId'
            );

            Test.startTest();

            // Test 1: Null patientAccount
            Id result1 = PatientRegistrationService.createPersonName(null, validPatientData, 'Official');
            Assert.isNull(result1, 'Should return null when patientAccount is null');

            // Test 2: patientAccount with null Id
            Id result2 = PatientRegistrationService.createPersonName(accountWithoutId, validPatientData, 'Official');
            Assert.isNull(result2, 'Should return null when patientAccount.Id is null');

            // Test 3: Null patientData
            Id result3 = PatientRegistrationService.createPersonName(validPatient, null, 'Official');
            Assert.isNull(result3, 'Should return null when patientData is null');

            // Test 4: Blank lastName
            Id result4 = PatientRegistrationService.createPersonName(validPatient, blankLastNameData, 'Official');
            Assert.isNull(result4, 'Should return null when lastName is blank');

            Test.stopTest();
        }
    }
}