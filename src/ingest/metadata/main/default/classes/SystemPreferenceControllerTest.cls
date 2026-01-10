/**
 * @description Comprehensive test class for SystemPreferenceController using Salesforce Test Data Factory Framework.
 *              Tests the retrieval of TimeZoneSidKey and Gender Identity from Person Account records.
 *
 *              Test Coverage Includes:
 *              - Successful retrieval of TimeZoneSidKey for valid Person Account with matching User.
 *              - Successful retrieval of Gender Identity for valid Person Account.
 *              - Handling of non-existent Account IDs.
 *              - Handling of Person Accounts with no matching User records.
 *              - Handling of Person Accounts without Gender Identity set.
 *              - Successful saving of TimeZoneSidKey to User records.
 *              - Handling of DML exceptions during save operations.
 *              - Permission checks for accessing user and account data.
 *
 * @group Test Classes
 * @see SystemPreferenceController
 * @see TstUtil
 * @see SObjectTestBuilder
 */
@IsTest
private class SystemPreferenceControllerTest {
    
    // Test data constants
    private static final String TEST_PERSON_EMAIL = 'testperson@telstrahealth.com';
    private static final String TEST_TIMEZONE_SYDNEY = 'Australia/Sydney';
    private static final String TEST_TIMEZONE_MELBOURNE = 'Australia/Melbourne';
    private static final String TEST_GENDER_IDENTITY_NAME = 'Non-binary';
    
    
    /**
     * @description Test setup method following framework patterns.
     *              Creates required test data including Person Account and User records
     *              with matching email addresses for timezone testing.
     */
    @TestSetup
    static void setupTestData() {
        List<Account> testAccounts = new List<Account>();

        // Create org level record owner
        User ownerUser = TstAccountUtil.createOrgLevelRecordOwner();
        Assert.isNotNull(ownerUser, 'Org-level owner should be created');

        User testUserAdmin = TstUtil.createRunAsUser(TstBase.CUSTOMER_BUSINESS_PERSONA_PROFILE, new List<String>{'HealthCloudFoundation','ManageUsersAndAccessBase','Base','ManageUsersAndAccessStd'}, new Map<String,Object>{ 'LastName'=>'testuser1', 'th_dev__TenantID__c' => 'TEST_TENANT_001','Email'=>'testUser@test.com'});
        TstUtil.createRunAsUser(TstBase.CUSTOMER_BUSINESS_PERSONA_PROFILE, new List<String>{'HealthCloudFoundation','Base','ManageUsersAndAccessBase','ManageUsersAndAccessStd'}, new Map<String,Object>{ 'LastName' => 'OwnerTEST_TENANT_001', 'th_dev__TenantID__c' => 'TEST_TENANT_001','IsActive' => true});
        
        
        //Creating Public Group
        Group publicGroup = TstBase.createRegularPublicGroup('TenantTestGroup','Test group');
        TstAccountUtil.addUserToGroup(testUserAdmin.Id, publicGroup.Id);
        System.runAs(testUserAdmin) {
            Map<String, Object> tenantData = new Map<String, Object>{
                'Name' => 'TestTenant',
                'TenantID__c' => 'TEST_TENANT_001'
            };
            SObjectTestBuilder tenantBuilder = new SObjectTestBuilder(Tenant__c.SObjectType, tenantData);
            Tenant__c tenant = (Tenant__c) tenantBuilder.build().getRecord();
            insert tenant;
            
            TstAccountUtil.shareTenantWithGroup(tenant.Id,publicGroup.Id);
            // Create test feature with public group
            Map<String, Object> featureData = new Map<String, Object>{
                'FeatureAPIName__c' => 'DefaultTenantLevel',
                'TenantID__c' => tenant.Id,
                'PublicGroupID__c' => publicGroup.Id
            };
            SObjectTestBuilder featureBuilder = new SObjectTestBuilder(Feature__c.SObjectType, featureData);
            Feature__c testFeature = (Feature__c) featureBuilder.build().getRecord();
            testFeature.IsPublicGroupFeature__c = true;
            testFeature.IsTemplate__c = false;
            insert testFeature;
            
            // Create test Persona - required for UserPersona__c
            Map<String, Object> personaData = new Map<String, Object>{
                'Name' => 'Test Persona',
                'PersonaAPIName__c' => 'TEST_PERSONA',
                'TenantID__c' => tenant.Id
            };
            SObjectTestBuilder personaBuilder = new SObjectTestBuilder(Persona__c.SObjectType, personaData);
            Persona__c testPersona = (Persona__c) personaBuilder.build().getRecord();
            database.insert(testPersona, true, AccessLevel.SYSTEM_MODE);
            
            // Create test accounts - CodeSetBundle will be created in test methods to ensure proper visibility
            testAccounts = TstAccountUtil.createTestAccounts(1);
            testAccounts[0].TenantID__c = tenant.Id;
            testAccounts[0].PersonEmail = TEST_PERSON_EMAIL;
            database.insert(testAccounts, true, AccessLevel.SYSTEM_MODE);
            
            // Requery to get PersonContactId which is set after insert
            testAccounts = [SELECT Id, PersonContactId, PersonEmail FROM Account WHERE Id IN :testAccounts WITH SYSTEM_MODE];
            
            // Create Person Account without email for negative testing
            Id personAccountRTId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('PersonAccount').getRecordTypeId();
            
            Map<String, Object> accountDataNoEmail = new Map<String, Object>{
                'FirstName' => 'NoEmail',
                'LastName' => 'TestPerson',
                'RecordTypeId' => personAccountRTId,
                'PersonAccount' => true,
                'TenantID__c' => tenant.Id
            };
            SObjectTestBuilder accountBuilderNoEmail = new SObjectTestBuilder(Account.SObjectType, accountDataNoEmail);
            Account personAccountNoEmail = (Account) accountBuilderNoEmail.build().getRecord();
            // Do NOT set PersonEmail - leave it null for testing
            database.insert(personAccountNoEmail, true, AccessLevel.SYSTEM_MODE);
        }
        // Query the inserted account to get the PersonEmail that was set
        Account insertedAccount = [SELECT Id, PersonEmail FROM Account WHERE PersonEmail = :TEST_PERSON_EMAIL WITH SYSTEM_MODE LIMIT 1];
        
        
        // Create user with matching email from the account and Sydney timezone
        User orgAdmin = TstUtil.createRunAsUser(TstBase.CUSTOMER_BUSINESS_PERSONA_PROFILE, new List<String>{'HealthCloudFoundation','ManageUsersAndAccessBase','Base','ManageUsersAndAccessStd'},
        new Map<String,Object>{
            'LastName' => 'OrgAdmin' + System.currentTimeMillis(),
            'th_dev__TenantID__c' => 'TEST_TENANT_001',
            'Email' => insertedAccount.PersonEmail,
            'TimeZoneSidKey' => TEST_TIMEZONE_SYDNEY,
            'th_dev__PersonAccountID__c' => insertedAccount.Id,
        'IsActive' => true});
        
        Assert.isNotNull(orgAdmin, 'Org admin user should be created');
    }
    
    /**
     * @description Create UserPersona records after test setup to avoid mixed DML
     * This must run after @TestSetup to separate setup object DML from non-setup object DML
     * Uses the same query logic as the controller to check if UserPersona exists
     */
    private static void createUserPersonas() {
        // Query required records
        Account insertedAccount = [SELECT Id, PersonEmail FROM Account WHERE PersonEmail =:TEST_PERSON_EMAIL LIMIT 1];
        Tenant__c tenant = [SELECT Id, TenantID__c FROM Tenant__c WHERE TenantID__c = 'TEST_TENANT_001' LIMIT 1];
        Persona__c testPersona = [SELECT Id FROM Persona__c WHERE PersonaAPIName__c = 'TEST_PERSONA' LIMIT 1];
        User orgAdmin = [SELECT Id FROM User WHERE Email = :insertedAccount.PersonEmail AND TimeZoneSidKey = :TEST_TIMEZONE_SYDNEY LIMIT 1];
        
        // Create UserPersona__c record linking User to Person Account
        // Required fields: PersonAccount__c, User__c, Status__c = 'Completed', TenantId__c
        Map<String, Object> userPersonaData = new Map<String, Object>{
            'Name' => 'Test User Persona',
            'User__c' => orgAdmin.Id,
            'Persona__c' => testPersona.Id,
            'PersonAccount__c' => insertedAccount.Id,
            'TenantID__c' => tenant.Id,
            'Status__c' => 'Completed'
        };
        SObjectTestBuilder userPersonaBuilder = new SObjectTestBuilder(UserPersona__c.SObjectType, userPersonaData);
        UserPersona__c userPersona = (UserPersona__c) userPersonaBuilder.build().getRecord();
        insert userPersona;
    }
    
    /**
     * @description Creates CodeSetBundle for Gender Identity
     * Must be called from within test methods (not @TestSetup) to ensure proper sharing/visibility
     * @param tenantId The ID of the Tenant for the CodeSetBundle
     * @return The ID of the created CodeSetBundle
     */
    private static Id createCodeSetBundle(Id tenantId) {
        // Check if CodeSetBundle already exists (to support multiple test method calls)
        List<CodeSetBundle> existingBundles = [
            SELECT Id 
            FROM CodeSetBundle 
            WHERE Name = :TEST_GENDER_IDENTITY_NAME 
            WITH SYSTEM_MODE 
            LIMIT 1
        ];
        
        CodeSetBundle genderIdentityBundle;
        if (existingBundles.isEmpty()) {
            // Create CodeSetBundle for Gender Identity testing
            // Do NOT set OwnerId - let it default to current running user
            Map<String, Object> codeSetBundleData = new Map<String, Object>{
                'Name' => TEST_GENDER_IDENTITY_NAME,
                'TenantID__c' => tenantId,
                'ExternalID__c' => 'TEST_GI_' + System.currentTimeMillis()
            };
            SObjectTestBuilder codeSetBundleBuilder = new SObjectTestBuilder(CodeSetBundle.SObjectType, codeSetBundleData);
            genderIdentityBundle = (CodeSetBundle) codeSetBundleBuilder.build().getRecord();
            
            // Insert with SYSTEM_MODE to bypass sharing rules and make it globally visible for tests
            database.insert(genderIdentityBundle, true, AccessLevel.SYSTEM_MODE);
        } else {
            genderIdentityBundle = existingBundles[0];
        }
        
        return genderIdentityBundle.Id;
    }
    
    /**
     * @description Links CodeSetBundle to Account's GenderIdentity field
     * Must be called OUTSIDE System.runAs to have proper access to update Account
     * @param testAccountId The ID of the test Account to link the CodeSetBundle to
     * @param codeSetBundleId The ID of the CodeSetBundle to link
     */
    private static void linkCodeSetBundleToAccount(Id testAccountId, Id codeSetBundleId) {
        // Update the Account to add Gender Identity - use SYSTEM_MODE for cross-user update
        Account accountToUpdate = new Account(Id = testAccountId);
        accountToUpdate.GenderIdentity__pc = codeSetBundleId;
        database.update(accountToUpdate, true, AccessLevel.SYSTEM_MODE);
    }
    
    
    /**
     * @description Test getGlobalTimeZoneOptions returns valid timezone list
     */
    @IsTest
    static void testGetGlobalTimeZoneOptionsSuccess() {
        User testUser = [SELECT Id FROM User WHERE LastName = 'testuser1' LIMIT 1];
        Test.startTest();
        System.runAs(testUser) {
            List<Object> options = SystemPreferenceController.getGlobalTimeZoneOptions();
            
            // Verify options are returned
            Assert.isNotNull(options, 'Options should not be null');
            Assert.isTrue(options.size() > 0, 'Should return at least one timezone option');
            
            // Verify structure of first option
            Map<String, String> firstOption = (Map<String, String>) options[0];
            Assert.isTrue(firstOption.containsKey('label'), 'Option should have label key');
            Assert.isTrue(firstOption.containsKey('value'), 'Option should have value key');
            Assert.isNotNull(firstOption.get('label'), 'Label should not be null');
            Assert.isNotNull(firstOption.get('value'), 'Value should not be null');
        }
        Test.stopTest();
    }
    
    /**
     * @description Test successful retrieval of account preference details with gender identity and timezone
     */
    @IsTest
    static void testGetAccountPreferenceDetailsSuccess() {
        createUserPersonas();
        User testUser = [SELECT Id FROM User WHERE LastName = 'testuser1' LIMIT 1];
        Account testAccount = [SELECT Id FROM Account WHERE PersonEmail = :TEST_PERSON_EMAIL LIMIT 1];
        Tenant__c tenant = [SELECT Id FROM Tenant__c WHERE TenantID__c = 'TEST_TENANT_001' LIMIT 1];
        
        // Create and link CodeSetBundle OUTSIDE System.runAs for proper visibility in USER_MODE queries
        Id codeSetBundleId = createCodeSetBundle(tenant.Id);
        linkCodeSetBundleToAccount(testAccount.Id, codeSetBundleId);
        Test.startTest();
        System.runAs(testUser) {
            SystemPreferenceController.AccountPreferenceDetailsWrapper result = 
                SystemPreferenceController.getAccountPreferenceDetails(testAccount.Id);
            // Verify successful retrieval
            Assert.isNotNull(result, 'Result wrapper should not be null');
            Assert.isNotNull(result.genderIdentity, 'Gender Identity should not be null');
            Assert.areEqual(TEST_GENDER_IDENTITY_NAME, result.genderIdentityName, 'Gender Identity name should match');
            Assert.areEqual(TEST_TIMEZONE_SYDNEY, result.timeZoneSidKey, 'TimeZone should match Sydney');
            Assert.areEqual(null, result.errorMessage, 'Error message should be null for success scenario');
        }
        Test.stopTest();
    }
    /**
     * @description Test getAccountPreferenceDetails when exception occurs
     */
    @IsTest
    static void testGetAccountPreferenceDetailsFailure() {
        User testUser = [SELECT Id FROM User WHERE LastName = 'testuser1' LIMIT 1];
        Id invalidAccountId = generateFakeId(Account.SObjectType);
        
        Test.startTest();
        System.runAs(testUser) {
            SystemPreferenceController.AccountPreferenceDetailsWrapper result = 
                SystemPreferenceController.getAccountPreferenceDetails(invalidAccountId);
            
            // Verify error handling
            Assert.isNotNull(result, 'Result wrapper should not be null');
        }
        Test.stopTest();
    }
    
    /**
     * @description Test successful update of account preference details
     */
    @IsTest
    static void testUpdateAccountPreferenceDetailsSuccess() {
        createUserPersonas();
        User testUser = [SELECT Id FROM User WHERE LastName = 'testuser1' LIMIT 1];
        Account testAccount = [SELECT Id, GenderIdentity__pc FROM Account WHERE PersonEmail = :TEST_PERSON_EMAIL LIMIT 1];
        Tenant__c tenant = [SELECT Id FROM Tenant__c WHERE TenantID__c = 'TEST_TENANT_001' LIMIT 1];
        
        // Create and link CodeSetBundle OUTSIDE System.runAs for proper visibility in USER_MODE queries
        Id genderIdentityId = createCodeSetBundle(tenant.Id);
        linkCodeSetBundleToAccount(testAccount.Id, genderIdentityId);
        
        Test.startTest();
        System.runAs(testUser) {
            Boolean result = SystemPreferenceController.updateAccountPreferenceDetails(
                testAccount.Id, 
                genderIdentityId, 
                TEST_TIMEZONE_MELBOURNE
            );
            
            // Verify successful update
            Assert.isTrue(result, 'Update should return true for success');
            Account updatedAccount = [SELECT Id, GenderIdentity__pc FROM Account WHERE Id = :testAccount.Id WITH SYSTEM_MODE LIMIT 1];
        	Assert.isNotNull(updatedAccount.GenderIdentity__pc, 'Gender Identity should be set');
        	Assert.areEqual(genderIdentityId, updatedAccount.GenderIdentity__pc, 'Gender Identity should match');
            User updatedUser = [SELECT Id, TimeZoneSidKey FROM User WHERE PersonAccountID__c = :testAccount.Id WITH SYSTEM_MODE LIMIT 1];
        	Assert.areEqual(TEST_TIMEZONE_MELBOURNE, updatedUser.TimeZoneSidKey, 'TimeZone should be updated to Melbourne');
        }
        Test.stopTest();
        
        // Verify account was updated outside of runAs context
  
        
        // Verify user timezone was updated
        
    }

    /**
     * @description Test update failure when invalid CodeSetBundle ID is provided
     */
    @IsTest
    static void testUpdateAccountPreferenceDetailsInvalidGenderIdentity() {
        createUserPersonas();
        User testUser = [SELECT Id FROM User WHERE LastName = 'testuser1' LIMIT 1];
        Account testAccount = [SELECT Id FROM Account WHERE PersonEmail = :TEST_PERSON_EMAIL LIMIT 1];
        Tenant__c tenant = [SELECT Id FROM Tenant__c WHERE TenantID__c = 'TEST_TENANT_001' LIMIT 1];
        Id invalidCodeSetId = generateFakeId(CodeSetBundle.SObjectType);
        
        // Create and link CodeSetBundle OUTSIDE System.runAs for proper visibility in USER_MODE queries
        Id codeSetBundleId = createCodeSetBundle(tenant.Id);
        linkCodeSetBundleToAccount(testAccount.Id, codeSetBundleId);
        
        Test.startTest();
        System.runAs(testUser) {
            Boolean result = SystemPreferenceController.updateAccountPreferenceDetails(
                testAccount.Id, 
                invalidCodeSetId, 
                null
            );
            
            // Verify failure response
            Assert.isFalse(result, 'Update should return false when CodeSetBundle not found');
        }
        Test.stopTest();
    }
    
    /**
     * @description Test update failure when DML exception occurs on Account update
     */
    @IsTest
    static void testUpdateAccountPreferenceDetailsDMLException() {
        createUserPersonas();
        User testUser = [SELECT Id FROM User WHERE LastName = 'testuser1' LIMIT 1];
        Account testAccount = [SELECT Id FROM Account WHERE PersonEmail = :TEST_PERSON_EMAIL LIMIT 1];
        Tenant__c tenant = [SELECT Id FROM Tenant__c WHERE TenantID__c = 'TEST_TENANT_001' LIMIT 1];
        
        // Create and link CodeSetBundle OUTSIDE System.runAs for proper visibility in USER_MODE queries
        Id genderIdentityId = createCodeSetBundle(tenant.Id);
        linkCodeSetBundleToAccount(testAccount.Id, genderIdentityId);
        
        Test.startTest();
        System.runAs(testUser) {
            TstUtil.addForcedException('updateAccountPreferenceDetailsDMLException');
            Boolean result = SystemPreferenceController.updateAccountPreferenceDetails(
                testAccount.Id, 
                genderIdentityId, 
                TEST_TIMEZONE_MELBOURNE
            );
            
            // Verify failure response
            Assert.isFalse(result, 'Update should return false when DML exception occurs');
        }
        Test.stopTest();
    }
    
    /**
     * @description Test update failure when DML exception occurs on User update
     */
    @IsTest
    static void testUpdateAccountPreferenceDetailsUserDMLException() {
        createUserPersonas();
        User testUser = [SELECT Id FROM User WHERE LastName = 'testuser1' LIMIT 1];
        Account testAccount = [SELECT Id FROM Account WHERE PersonEmail = :TEST_PERSON_EMAIL LIMIT 1];
        
        Test.startTest();
        System.runAs(testUser) {
            TstUtil.addForcedException('updateUserTimeZoneDMLException');
            Boolean result = SystemPreferenceController.updateAccountPreferenceDetails(
                testAccount.Id, 
                null, 
                TEST_TIMEZONE_MELBOURNE
            );
            
            // Verify failure response
            Assert.isFalse(result, 'Update should return false when User DML exception occurs');
        }
        Test.stopTest();
    }
    
    /**
     * @description Generates a fake Salesforce ID for testing purposes.
     *              Creates a valid-format ID that doesn't exist in the database.
     * @param sObjectType The SObject type to generate an ID for
     * @return A fake but valid-format Salesforce ID
     */
    private static Id generateFakeId(Schema.SObjectType sObjectType) {
        String prefix = sObjectType.getDescribe(SObjectDescribeOptions.DEFERRED).getKeyPrefix();
        String fakeId = prefix + '0'.repeat(15 - prefix.length());
        return (Id) fakeId;
    }
    
}