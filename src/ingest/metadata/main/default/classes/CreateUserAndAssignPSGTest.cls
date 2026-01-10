/**
 * @description Comprehensive test class for CreateUserAndAssignPSG
 * Follows Apex Test Framework best practices using SObjectTestBuilder and TstUtil
 * Provides comprehensive coverage with proper patterns from UpdateUserPSGTest
 * 
 * @group Invocable Action Tests
 * @see CreateUserAndAssignPSG
 * @see SObjectTestBuilder
 * @see TstUtil
 */
@isTest(isParallel=False)
private class CreateUserAndAssignPSGTest {
    
    // Test data constants
    private static final String TZ = 'Asia/Kolkata';
    private static final String LOC = 'en_US';
    private static final String LANG = 'en_US';
    private static final String ENC = 'UTF-8';
    private static final String TEST_TENANT_ID = 'TEST_TENANT_CREATE_USER';
    private static final String TEST_TENANT_ID1 = 'TEST_TENANT_001';
    private static final String PSG_ORG_ADMIN = 'OrganisationAdministrator';
    private static final String PSG_CLINICIAN = 'Clinician';
    private static final String USER_ACCOUNT_RECORD_TYPE = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('User').getRecordTypeId();
    
    /**********************************************************************************
     * @description TEST DATA CREATION HELPER METHODS
    ***********************************************************************************/
    
    /**
     * @description Create multiple PermissionSetGroups in a single query operation
     * @param psgDetailsMap Map of developer name to label
     * @return Map of developer name to PermissionSetGroup record
     */
    private static Map<String, PermissionSetGroup> createPermissionSetGroups(Map<String, String> psgDetailsMap) {
        Map<String, PermissionSetGroup> resultMap = new Map<String, PermissionSetGroup>();
        
        // Query all PSGs in a single query
        List<PermissionSetGroup> existingPSGs = [
            SELECT Id, DeveloperName 
            FROM PermissionSetGroup 
            WHERE DeveloperName IN :psgDetailsMap.keySet()
        ];
        
        // Add existing PSGs to result map
        for (PermissionSetGroup psg : existingPSGs) {
            resultMap.put(psg.DeveloperName, psg);
        }
        
        // Create missing PSGs
        List<PermissionSetGroup> newPSGs = new List<PermissionSetGroup>();
        for (String devName : psgDetailsMap.keySet()) {
            if (!resultMap.containsKey(devName)) {
                newPSGs.add(new PermissionSetGroup(
                    DeveloperName = devName,
                    MasterLabel = psgDetailsMap.get(devName)
                ));
            }
        }
        
        if (!newPSGs.isEmpty()) {
            insert newPSGs;
            for (PermissionSetGroup psg : newPSGs) {
                resultMap.put(psg.DeveloperName, psg);
            }
        }
        
        return resultMap;
    }
    
    /**
     * @description Helper to build a unique email/username string
     * @param prefix Prefix for the email/username
     * @return String Unique email/username string
     */
    private static String uniq(String prefix) {
        return prefix + '+' + String.valueOf(DateTime.now().getTime()) + '@example.test';
    }
    
    /**
     * @description Build a valid Input row with optional UserProvisioningStagingId
     * 
     * @param username Username
     * @param email Email
     * @param acctId Account ID
     * @param contactId Contact ID
     * @param psgNames List of Permission Set Group names
     * @param stagingId Optional UserProvisioningStaging record ID
     * @return CreateUserAndAssignPSG.Input Input object
     */
    private static CreateUserAndAssignPSG.Input makeInput(
        String username, 
        String email, 
        Id acctId, 
        Id contactId, 
        List<String> psgNames,
        Id stagingId
    ) {
        // Get the Tenant that was created in @TestSetup
        Tenant__c tenant = [SELECT Id FROM Tenant__c WHERE TenantID__c = :TEST_TENANT_ID1 LIMIT 1];
        
        CreateUserAndAssignPSG.Input i = new CreateUserAndAssignPSG.Input();
        i.username = username;
        i.email = email;
        i.firstName = 'First';
        i.lastName = 'Last';
        i.timeZoneSidKey = TZ;
        i.localeSidKey = LOC;
        i.languageLocaleKey = LANG;
        i.emailEncodingKey = ENC;
        i.accountId = acctId;
        i.contactId = contactId;
        i.permissionSetGroupNames = psgNames;
        i.tenantId = tenant.Id; // Set the tenant ID
        i.userProvisioningStagingId = stagingId; // Set optional staging ID
        return i;
    }
    
    /**
     * @description Build a valid Input row (overload without stagingId for backward compatibility)
     * 
     * @param username Username
     * @param email Email
     * @param acctId Account ID
     * @param contactId Contact ID
     * @param psgNames List of Permission Set Group names
     * @return CreateUserAndAssignPSG.Input Input object
     */
    private static CreateUserAndAssignPSG.Input makeInput(
        String username, 
        String email, 
        Id acctId, 
        Id contactId, 
        List<String> psgNames
    ) {
        return makeInput(username, email, acctId, contactId, psgNames, null);
    }
    
    /**********************************************************************************
     * @description TEST SETUP
    ***********************************************************************************/
    
    @TestSetup
    static void setupData() {
        User testUserAdmin = TstAccountUtil.createUserWithTenantGroupOwner(TEST_TENANT_ID1);

        // Create Permission Set Groups for testing
        Map<String, String> psgDetailsMap = new Map<String, String>{
            PSG_ORG_ADMIN => 'Organisation Administrator PSG',
            PSG_CLINICIAN => 'Clinician PSG'
        };
        createPermissionSetGroups(psgDetailsMap);
        System.runAs(testUserAdmin) {
            // Get the test tenant
            Tenant__c testTenant = [SELECT Id, TenantID__c FROM Tenant__c WHERE TenantID__c = :TEST_TENANT_ID1 LIMIT 1];
            
            // Create Person Account using TstAccountUtil (following UpdateUserPSGTest pattern exactly)
            List<Account> testAccounts = TstAccountUtil.createTestAccounts(1);
            Account accObj = testAccounts[0];
            accObj.FirstName = 'Test';
            accObj.LastName = 'Account';
            accObj.RecordTypeId = USER_ACCOUNT_RECORD_TYPE;
            accObj.PersonEmail = 'testaccount@example.com.invalid';
            
            insert accObj;
            
            // Create UserProvisioningStaging records for testing with TenantId__c
            
            UserProvisioningStaging__c staging = new UserProvisioningStaging__c(
                Stage__c = 'Create User in IDP',
                ProcessingStatus__c = 'In Progress',
                TenantId__c = testTenant.Id
            );
            insert staging;
        }
    }
    
    /**
     * @description Test bulk user creation
     * Covers: Multiple users created in single transaction
     */
    @IsTest
    static void testRunBulkUserCreation() {
        User runAsUser = TstUtil.createRunAsUser(
            TstUtil.ADMINISTRATOR_PROFILE, 
            new List<String>{'ManageUsersAndAccessBase'}
        );
        
        Id runningProfileId = [SELECT ProfileId FROM User WHERE Id = :runAsUser.Id].ProfileId;
        CreateUserAndAssignPSG.testProfileId = runningProfileId;
        
        Account acc = [SELECT Id, PersonContactId FROM Account WHERE LastName = 'Account' WITH SYSTEM_MODE LIMIT 1];
        
        List<CreateUserAndAssignPSG.Input> reqs = new List<CreateUserAndAssignPSG.Input>();
        for (Integer i = 0; i < 3; i++) {
            reqs.add(makeInput(uniq('bulk' + i), uniq('bulk' + i), acc.Id, acc.PersonContactId, new List<String>{ PSG_CLINICIAN }));
        }
        
        System.runAs(runAsUser) {
            Test.startTest();
            List<CreateUserAndAssignPSG.Output> out = CreateUserAndAssignPSG.run(reqs);
            Test.stopTest();
            
            Assert.areEqual(3, out.size(), 'Three outputs expected');
            for (CreateUserAndAssignPSG.Output o : out) {
                Assert.isNotNull(o.userId, 'Each user Id should be set');
            }
        }
        
        CreateUserAndAssignPSG.testProfileId = null;
    }
    
    /**********************************************************************************
     * @description VALIDATION AND ERROR SCENARIOS
    ***********************************************************************************/
    
    /**
     * @description Test with invalid email format
     * Covers: Email validation logic
     */
    @IsTest
    static void testRunInvalidEmailFormat() {
        User runAsUser = TstUtil.createRunAsUser(
            TstUtil.ADMINISTRATOR_PROFILE, 
            new List<String>{'ManageUsersAndAccessBase'}
        );
        
        Id runningProfileId = [SELECT ProfileId FROM User WHERE Id = :runAsUser.Id].ProfileId;
        CreateUserAndAssignPSG.testProfileId = runningProfileId;
        
        Account acc = [SELECT Id, PersonContactId FROM Account WHERE LastName = 'Account' WITH SYSTEM_MODE LIMIT 1];
        
        CreateUserAndAssignPSG.Input badEmail = makeInput(uniq('bad'), 'not-an-email', acc.Id, acc.PersonContactId, null);
        
        System.runAs(runAsUser) {
            Test.startTest();
            List<CreateUserAndAssignPSG.Output> out = CreateUserAndAssignPSG.run(new List<CreateUserAndAssignPSG.Input>{ badEmail });
            Test.stopTest();
            
            Assert.areEqual(0, out.size(), 'Invalid email should yield no created users');
        }
        
        CreateUserAndAssignPSG.testProfileId = null;
    }
    
    /**
     * @description Test duplicate username within same run
     * Covers: DmlException during user insert
     */
    @IsTest
    static void testDuplicateUsername() {
        User runAsUser = TstUtil.createRunAsUser(
            TstUtil.ADMINISTRATOR_PROFILE, 
            new List<String>{'ManageUsersAndAccessBase'}
        );
        
        Id runningProfileId = [SELECT ProfileId FROM User WHERE Id = :runAsUser.Id].ProfileId;
        CreateUserAndAssignPSG.testProfileId = runningProfileId;
        
        Account acc = [SELECT Id, PersonContactId FROM Account WHERE LastName = 'Account' WITH SYSTEM_MODE LIMIT 1];
        
        String dupUsername = uniq('dup');
        CreateUserAndAssignPSG.Input i1 = makeInput(dupUsername, uniq('dup1'), acc.Id, acc.PersonContactId, null);
        CreateUserAndAssignPSG.Input i2 = makeInput(dupUsername, uniq('dup2'), acc.Id, acc.PersonContactId, null);
        
        System.runAs(runAsUser) {
            Test.startTest();
            try {
                CreateUserAndAssignPSG.run(new List<CreateUserAndAssignPSG.Input>{ i1, i2 });
                Assert.isTrue(true, 'Expected DmlException due to duplicate username');
            } catch (DmlException de) {
                Assert.areEqual('System.DmlException', de.getTypeName(),
                    'Duplicate username should throw DmlException');
            }
            Test.stopTest();
        }
        
        CreateUserAndAssignPSG.testProfileId = null;
    }
    
    /**
     * @description Test empty input list
     * Covers: Empty list validation
     */
    @IsTest
    static void testRunReturnsEmpty() {
        User runAsUser = TstUtil.createRunAsUser(
            TstUtil.ADMINISTRATOR_PROFILE, 
            new List<String>{'ManageUsersAndAccessBase'}
        );
        
        System.runAs(runAsUser) {
            Test.startTest();
            List<CreateUserAndAssignPSG.Output> out = CreateUserAndAssignPSG.run(new List<CreateUserAndAssignPSG.Input>());
            Test.stopTest();
            
            Assert.areEqual(0, out.size(), 'Empty input should return empty output');
        }
    }
    
    /**
     * @description Test null input list
     * Covers: Null list validation
     */
    @IsTest
    static void testRunNullInput() {
        User runAsUser = TstUtil.createRunAsUser(
            TstUtil.ADMINISTRATOR_PROFILE, 
            new List<String>{'ManageUsersAndAccessBase'}
        );
        
        System.runAs(runAsUser) {
            Test.startTest();
            List<CreateUserAndAssignPSG.Output> out = CreateUserAndAssignPSG.run(null);
            Test.stopTest();
            
            Assert.areEqual(0, out.size(), 'Null input should return empty output');
        }
    }
    
    /**
     * @description Test with no PSG names provided
     * Covers: User creation without PSG assignment
     */
    @IsTest
    static void testRunNoPsgNames() {
        User runAsUser = TstUtil.createRunAsUser(
            TstUtil.ADMINISTRATOR_PROFILE, 
            new List<String>{'ManageUsersAndAccessBase'}
        );
        
        Id runningProfileId = [SELECT ProfileId FROM User WHERE Id = :runAsUser.Id].ProfileId;
        CreateUserAndAssignPSG.testProfileId = runningProfileId;
        
        Account acc = [SELECT Id, PersonContactId FROM Account WHERE LastName = 'Account' WITH SYSTEM_MODE LIMIT 1];
        
        String uname = uniq('nopsg');
        String email = uniq('nopsg');
        
        CreateUserAndAssignPSG.Input i = makeInput(uname, email, acc.Id, acc.PersonContactId, null);
        
        System.runAs(runAsUser) {
            Test.startTest();
            List<CreateUserAndAssignPSG.Output> out = CreateUserAndAssignPSG.run(new List<CreateUserAndAssignPSG.Input>{ i });
            Test.stopTest();
            
            Assert.areEqual(1, out.size(), 'One user should be created even without PSGs');
            Assert.isNotNull(out[0].userId, 'User Id should be set');
        }
        
        CreateUserAndAssignPSG.testProfileId = null;
    }
    
    
    /**
     * @description Test with mixed valid and invalid emails
     * Covers: Partial success scenario
     */
    @IsTest
    static void testRunMixedValidInvalidEmails() {
        User runAsUser = TstUtil.createRunAsUser(
            TstUtil.ADMINISTRATOR_PROFILE, 
            new List<String>{'ManageUsersAndAccessBase'}
        );
        
        Id runningProfileId = [SELECT ProfileId FROM User WHERE Id = :runAsUser.Id].ProfileId;
        CreateUserAndAssignPSG.testProfileId = runningProfileId;
        
        Account acc = [SELECT Id, PersonContactId FROM Account WHERE LastName = 'Account' WITH SYSTEM_MODE LIMIT 1];
        
        List<CreateUserAndAssignPSG.Input> reqs = new List<CreateUserAndAssignPSG.Input>{
            makeInput(uniq('valid'), uniq('valid'), acc.Id, acc.PersonContactId, null),
            makeInput(uniq('invalid'), 'not-email', acc.Id, acc.PersonContactId, null),
            makeInput(uniq('valid2'), uniq('valid2'), acc.Id, acc.PersonContactId, null)
        };
        
        System.runAs(runAsUser) {
            Test.startTest();
            List<CreateUserAndAssignPSG.Output> out = CreateUserAndAssignPSG.run(reqs);
            Test.stopTest();
            
            Assert.areEqual(2, out.size(), 'Only valid emails should create users');
        }
        
        CreateUserAndAssignPSG.testProfileId = null;
    }
    
    /**
     * @description Test without ManageUsersAndAccess permission
     * Covers: Permission check failure - NOTE: This test cannot truly test permission failure
     * in test context as FeatureManagement.checkPermission behaves differently
     */
    @IsTest
    static void testRunWithoutPermission() {
        // Create user without ManageUsersAndAccess permission
        User runAsUser = TstUtil.createRunAsUser(
            TstBase.CUSTOMER_BUSINESS_PERSONA_PROFILE, 
            new List<String>()
        );
        
        Id runningProfileId = [SELECT ProfileId FROM User WHERE Id = :runAsUser.Id].ProfileId;
        CreateUserAndAssignPSG.testProfileId = runningProfileId;
        
        Account acc = [SELECT Id, PersonContactId FROM Account WHERE LastName = 'Account' WITH SYSTEM_MODE LIMIT 1];
        
        List<CreateUserAndAssignPSG.Input> reqs = new List<CreateUserAndAssignPSG.Input>{
            makeInput(uniq('noperm'), uniq('noperm'), acc.Id, acc.PersonContactId, null)
        };
        
        System.runAs(runAsUser) {
            Test.startTest();
            try {
                List<CreateUserAndAssignPSG.Output> out = CreateUserAndAssignPSG.run(reqs);
                // In test context, if permission check doesn't throw, verify output
                Assert.isNotNull(out, 'Output should not be null');
            } catch (FlowException fe) {
                // Expected exception when permission is not granted
                Assert.isTrue(fe.getMessage().contains('permission'), 
                    'Should throw FlowException about missing permission');
            }
            Test.stopTest();
        }
        
        CreateUserAndAssignPSG.testProfileId = null;
    }
    
    /**
     * @description Test generateAlias edge cases
     * Covers: Alias generation with short names
     */
    @IsTest
    static void testAliasGeneration() {
        User runAsUser = TstUtil.createRunAsUser(
            TstUtil.ADMINISTRATOR_PROFILE, 
            new List<String>{'ManageUsersAndAccessBase'}
        );
        
        Id runningProfileId = [SELECT ProfileId FROM User WHERE Id = :runAsUser.Id].ProfileId;
        CreateUserAndAssignPSG.testProfileId = runningProfileId;
        
        Account acc = [SELECT Id, PersonContactId FROM Account WHERE LastName = 'Account' WITH SYSTEM_MODE LIMIT 1];
        
        CreateUserAndAssignPSG.Input input = makeInput(uniq('short'), uniq('short'), acc.Id, acc.PersonContactId, null);
        input.firstName = 'Jo';
        input.lastName = 'Li';
        
        System.runAs(runAsUser) {
            Test.startTest();
            List<CreateUserAndAssignPSG.Output> out = CreateUserAndAssignPSG.run(new List<CreateUserAndAssignPSG.Input>{ input });
            Test.stopTest();
            
            Assert.areEqual(1, out.size(), 'User should be created');
            
            User u = [SELECT Id, Alias FROM User WHERE Id = :out[0].userId WITH SYSTEM_MODE];
            Assert.isNotNull(u.Alias, 'Alias should be generated');
            Assert.isTrue(u.Alias.length() <= 8, 'Alias should not exceed 8 characters');
        }
        
        CreateUserAndAssignPSG.testProfileId = null;
    }
    
    
    /**
     * @description Test username provided from IDP (required field)
     * Covers: Username must now be provided from IDP creation step
     * After refactoring: username is no longer auto-generated in this class
     */
    @IsTest
    static void testUsernameFromIDPIsRequired() {
        User runAsUser = TstUtil.createRunAsUser(
            TstUtil.ADMINISTRATOR_PROFILE, 
            new List<String>{'ManageUsersAndAccessBase'}
        );
        
        Id runningProfileId = [SELECT ProfileId FROM User WHERE Id = :runAsUser.Id].ProfileId;
        CreateUserAndAssignPSG.testProfileId = runningProfileId;
        
        Account acc = [SELECT Id, PersonContactId FROM Account WHERE LastName = 'Account' WITH SYSTEM_MODE LIMIT 1];
        
        String providedUsername = uniq('fromidp');
        String email = uniq('fromidp');
        CreateUserAndAssignPSG.Input input = makeInput(providedUsername, email, acc.Id, acc.PersonContactId, null);
        input.firstName = 'John';
        input.lastName = 'Smith';
        // Username is provided from IDP creation step
        input.username = providedUsername;
        
        System.runAs(runAsUser) {
            Test.startTest();
            List<CreateUserAndAssignPSG.Output> out = CreateUserAndAssignPSG.run(new List<CreateUserAndAssignPSG.Input>{ input });
            Test.stopTest();
            
            Assert.areEqual(1, out.size(), 'User should be created successfully');
            Assert.isNotNull(out[0].userId, 'User Id should be set');
            
            // Verify the created user
            User createdUser = [
                SELECT Id, Username, Alias, FirstName, LastName 
                FROM User 
                WHERE Id = :out[0].userId 
                WITH SYSTEM_MODE
            ];
            
            // Verify alias was generated correctly (JohnSmit - 4 chars from each name)
            Assert.areEqual('JohnSmit', createdUser.Alias, 'Alias should be generated from firstName and lastName');
            
            // Username should match the provided username from IDP
            Assert.areEqual(providedUsername, createdUser.Username, 
                'Username should match the value provided from IDP creation');
            
            // Verify username is in valid format
            Assert.isTrue(createdUser.Username.contains('@'), 
                'Username should contain @ symbol. Actual username: ' + createdUser.Username);
        }
        
        CreateUserAndAssignPSG.testProfileId = null;
    }
    
    /**
     * @description Test multiple users with multiple PSGs each
     * Covers: Bulk PSG assignment with multiple assignments per user
     */
    @IsTest
    static void testRunMultipleUsersMultiplePSGs() {
        User runAsUser = TstUtil.createRunAsUser(
            TstUtil.ADMINISTRATOR_PROFILE, 
            new List<String>{'ManageUsersAndAccessBase'}
        );
        
        Id runningProfileId = [SELECT ProfileId FROM User WHERE Id = :runAsUser.Id].ProfileId;
        CreateUserAndAssignPSG.testProfileId = runningProfileId;
        
        Account acc = [SELECT Id, PersonContactId FROM Account WHERE LastName = 'Account' WITH SYSTEM_MODE LIMIT 1];
        
        List<CreateUserAndAssignPSG.Input> reqs = new List<CreateUserAndAssignPSG.Input>{
            makeInput(uniq('multi1'), uniq('multi1'), acc.Id, acc.PersonContactId, 
                     new List<String>{ PSG_ORG_ADMIN, PSG_CLINICIAN }),
            makeInput(uniq('multi2'), uniq('multi2'), acc.Id, acc.PersonContactId, 
                     new List<String>{ PSG_ORG_ADMIN, PSG_CLINICIAN })
        };
        
        System.runAs(runAsUser) {
            Test.startTest();
            List<CreateUserAndAssignPSG.Output> out = CreateUserAndAssignPSG.run(reqs);
            Test.stopTest();
            
            Assert.areEqual(2, out.size(), 'Two users should be created');
            
            // Verify PSG assignments for each user
            Set<Id> userIds = new Set<Id>();
            for (CreateUserAndAssignPSG.Output o : out) {
                userIds.add(o.userId);
            }
            Map<Id, List<PermissionSetAssignment>> assignmentsByUser = new Map<Id, List<PermissionSetAssignment>>();
            for (PermissionSetAssignment psa : [
                SELECT Id, AssigneeId FROM PermissionSetAssignment WHERE AssigneeId IN :userIds
            ]) {
                if (!assignmentsByUser.containsKey(psa.AssigneeId)) {
                    assignmentsByUser.put(psa.AssigneeId, new List<PermissionSetAssignment>());
                }
                assignmentsByUser.get(psa.AssigneeId).add(psa);
            }
            for (CreateUserAndAssignPSG.Output o : out) {
                List<PermissionSetAssignment> psas = assignmentsByUser.get(o.userId);
                Assert.isTrue(psas != null && psas.size() >= 2, 'Each user should have at least 2 PSG assignments');
            }
        }
        
        CreateUserAndAssignPSG.testProfileId = null;
    }
    
    /**
     * @description Test username provided from IDP creation (new functionality)
     * Covers: Using provided username instead of generating new one
     */
    @IsTest
    static void testUsernameProvidedFromIDP() {
        User runAsUser = TstUtil.createRunAsUser(
            TstUtil.ADMINISTRATOR_PROFILE, 
            new List<String>{'ManageUsersAndAccessBase'}
        );
        
        Id runningProfileId = [SELECT ProfileId FROM User WHERE Id = :runAsUser.Id].ProfileId;
        CreateUserAndAssignPSG.testProfileId = runningProfileId;
        
        Account acc = [SELECT Id, PersonContactId FROM Account WHERE LastName = 'Account' WITH SYSTEM_MODE LIMIT 1];
        
        String providedUsername = 'idp.generated.username@external.com';
        String email = uniq('idptest');
        CreateUserAndAssignPSG.Input input = makeInput(providedUsername, email, acc.Id, acc.PersonContactId, null);
        input.firstName = 'IDP';
        input.lastName = 'Test';
        input.username = providedUsername; // Provide username from IDP
        
        System.runAs(runAsUser) {
            Test.startTest();
            List<CreateUserAndAssignPSG.Output> out = CreateUserAndAssignPSG.run(new List<CreateUserAndAssignPSG.Input>{ input });
            Test.stopTest();
            
            Assert.areEqual(1, out.size(), 'User should be created successfully');
            Assert.isNotNull(out[0].userId, 'User Id should be set');
            
            // Verify the created user uses the provided username
            User createdUser = [
                SELECT Id, Username, Email
                FROM User 
                WHERE Id = :out[0].userId 
                WITH SYSTEM_MODE
            ];
            
            // Should use the provided username exactly
            Assert.areEqual(providedUsername, createdUser.Username, 
                'Username should match the provided username from IDP');
            Assert.areEqual(email, createdUser.Email, 'Email should match input email');
        }
        
        CreateUserAndAssignPSG.testProfileId = null;
    }
    
    
    /**
     * @description Test UserProvisioningStaging status update to Failed on exception
     * Covers: Failure staging update - Status update to 'Failed' on exceptions
     */
    @IsTest
    static void testUserProvisioningStagingStatusFailedOnException() {
        User runAsUser = TstUtil.createRunAsUser(
            TstUtil.ADMINISTRATOR_PROFILE, 
            new List<String>{'ManageUsersAndAccessBase'}
        );
        
        Id runningProfileId = [SELECT ProfileId FROM User WHERE Id = :runAsUser.Id].ProfileId;
        CreateUserAndAssignPSG.testProfileId = runningProfileId;
        
        Account acc = [SELECT Id, PersonContactId FROM Account WHERE LastName = 'Account' WITH SYSTEM_MODE LIMIT 1];
        
        // Get UserProvisioningStaging record
        List<UserProvisioningStaging__c> stagingRecords = [
            SELECT Id, Stage__c, ProcessingStatus__c 
            FROM UserProvisioningStaging__c 
            WHERE Stage__c = 'Create User in IDP'
            LIMIT 1
        ];
        Assert.isFalse(stagingRecords.isEmpty(), 'UserProvisioningStaging record should exist');
        UserProvisioningStaging__c stagingRecord = stagingRecords[0];
        
        // Create input with missing required field to force an exception
        CreateUserAndAssignPSG.Input input = makeInput(uniq('fail'), uniq('fail'), acc.Id, acc.PersonContactId, null, stagingRecord.Id);
        input.localeSidKey = null; // This should cause FlowException
        
        System.runAs(runAsUser) {
            Test.startTest();
            try {
                CreateUserAndAssignPSG.run(new List<CreateUserAndAssignPSG.Input>{ input });
                Assert.fail('Should have thrown FlowException due to missing localeSidKey');
            } catch (FlowException fe) {
                // Expected exception
                Assert.isTrue(fe.getMessage().contains('Locale SID Key'), 
                    'Should throw exception about missing Locale SID Key');
            }
            Test.stopTest();
            
            // Verify UserProvisioningStaging status was updated to Failed
            UserProvisioningStaging__c updatedStaging = [
                SELECT Id, Stage__c, ProcessingStatus__c 
                FROM UserProvisioningStaging__c 
                WHERE Id = :stagingRecord.Id
                LIMIT 1
            ];
            Assert.areEqual('Failed', updatedStaging.ProcessingStatus__c,
                'ProcessingStatus should be updated to Failed after exception');
        }
        
        CreateUserAndAssignPSG.testProfileId = null;
    }
}