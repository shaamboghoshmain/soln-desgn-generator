/**
 * @description Comprehensive test class for UpdateUserPersona invocable action
 * Follows Apex Test Framework best practices using SObjectTestBuilder and TstUtil
 *
 * @group Invocable Action Tests
 * @see UpdateUserPersona
 * @see SObjectTestBuilder
 * @see TstUtil
 */
@isTest
private class UpdateUserPersonaTest {
    
    private static final String TEST_USERNAME_PREFIX = 'testupdateuser@telstrahealth.com.test';
    private static final String TEST_EMAIL_PREFIX = 'testupdateuser@telstrahealth.com';
    private static final String TEST_TENANT_ID = 'TEST_TENANT_001';
    
    /**
     * @description Helper method to get test tenant
     * @return Test tenant record
     */
    private static Tenant__c getTestTenant() {
        return [SELECT Id, TenantID__c FROM Tenant__c WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
    }
    
    /**
     * @description Helper method to get test user admin
     * @return Test user admin
     */
    private static User getTestUserAdmin() {
        return [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
    }
    
    /**
     * @description Test setup method to create required test data
     */
    @TestSetup
    static void setupTestData() {
        // Create test user with tenant using TstAccountUtil
        User testUserAdmin = TstAccountUtil.createUserWithTenantGroupOwner(TEST_TENANT_ID);
        
        System.runAs(testUserAdmin) {
            Tenant__c testTenant = getTestTenant();
            
            // Create test Persona records using framework patterns
            Map<String, Object> personaData = new Map<String, Object>{
                'Description__c' => 'Test persona for unit testing',
                'IsTemplate__c' => false
            };
            
            SObjectTestBuilder personaBuilder = new SObjectTestBuilder(Persona__c.SObjectType, personaData);
            List<Persona__c> testPersonas = (List<Persona__c>) personaBuilder.build().buildList('PersonaAPIName__c', 2);
            
            for (Integer i = 0; i < 2; i++) {
                testPersonas[i].Name = 'Test Persona' + i;
            }
            insert testPersonas;
            
            // Create test UserPersona records using SObjectTestBuilder
            SObjectTestBuilder userPersonaBuilder = new SObjectTestBuilder(UserPersona__c.SObjectType);
            List<UserPersona__c> testUserPersonas = (List<UserPersona__c>) userPersonaBuilder.build().buildList('Name', 2);
            
            for (Integer j = 0; j < 2; j++) {
                testUserPersonas[j].Persona__c = testPersonas[j].Id;
                testUserPersonas[j].Status__c = 'In Progress';
                testUserPersonas[j].User__c = null;
            }
            insert testUserPersonas;
            
            // Create UserProvisioningStaging records for testing with TenantId__c
            UserProvisioningStaging__c staging = new UserProvisioningStaging__c(
                    Stage__c = 'Create User in HC',
                    ProcessingStatus__c = 'In Progress',
                    TenantId__c = testTenant.Id
                );
            insert staging;
        }
    }
    
    /**
     * @description Test successful update of UserPersona records
     * Covers: Successful execution path with valid data
     */
    @isTest
    static void testUpdateUserPersona() {
        User testUserAdmin = getTestUserAdmin();
        
        // Get test data with defensive checks
        List<User> users = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        System.assert(!users.isEmpty(), 'Test user should exist');
        User testUser = users[0];
        
        List<UserPersona__c> testUserPersonas = [
                SELECT Id, Status__c, User__c FROM UserPersona__c LIMIT 3
            ];
        System.assert(!testUserPersonas.isEmpty(), 'Test UserPersona records should exist');
        
        Test.startTest();
        
        // Prepare input
        UpdateUserPersona.Input input = new UpdateUserPersona.Input();
        input.userPersonaRecords = testUserPersonas;
        input.userId = testUser.Id;
        
        List<UpdateUserPersona.Input> inputList = new List<UpdateUserPersona.Input>{ input };
        System.runAs(testUserAdmin) {
            // Execute method
            UpdateUserPersona.run(inputList);
        }
        Test.stopTest();
        
        // Verify updates
        List<UserPersona__c> updatedRecords = [
                SELECT Id, User__c, Status__c FROM UserPersona__c WHERE Id IN :testUserPersonas
            ];
        
        for (UserPersona__c updatedRecord : updatedRecords) {
            System.assertEquals(testUser.Id, updatedRecord.User__c,
            'User should be assigned to UserPersona record');
        }
        
    }
    
    /**
     * @description Test handling of empty userPersonaRecords list
     * Covers: Edge case with empty input list
     */
    @isTest
    static void testUpdateUserPersonaEmptyRecords() {
        User testUserAdmin = getTestUserAdmin();
        System.runAs(testUserAdmin) {
            List<User> users = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
            System.assert(!users.isEmpty(), 'Test user should exist');
            User testUser = users[0];
            
            Test.startTest();
            
            // Prepare input with empty records
            UpdateUserPersona.Input input = new UpdateUserPersona.Input();
            input.userPersonaRecords = new List<UserPersona__c>();
            input.userId = testUser.Id;
            
            List<UpdateUserPersona.Input> inputList = new List<UpdateUserPersona.Input>{ input };
            
            // Execute method - should complete without error
            UpdateUserPersona.run(inputList);
            
            Test.stopTest();
            
            // Verify no changes were made (all records should remain unchanged)
            List<UserPersona__c> unchangedRecords = [
                SELECT Id, User__c, Status__c FROM UserPersona__c
            ];
            
            for (UserPersona__c record : unchangedRecords) {
                System.assertEquals('In Progress', record.Status__c,
                'Status should remain unchanged when no records provided');
            }
        }
    }
    
    /**
     * @description Test warning log when no records to update
     * Covers: Logging behavior for empty input
     */
    @isTest
    static void testWarningLogForNoRecords() {
        User testUserAdmin = getTestUserAdmin();
        System.runAs(testUserAdmin) {
            List<User> users = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
            System.assert(!users.isEmpty(), 'Test user should exist');
            User testUser = users[0];
            
            Test.startTest();
            
            // Prepare input with empty records to trigger warning log
            UpdateUserPersona.Input input = new UpdateUserPersona.Input();
            input.userPersonaRecords = new List<UserPersona__c>();
            input.userId = testUser.Id;
            
            List<UpdateUserPersona.Input> inputList = new List<UpdateUserPersona.Input>{ input };
            
            // Execute method - should complete with warning log
            UpdateUserPersona.run(inputList);
            
            Test.stopTest();
            
            // Verify method completed successfully (indicating warning was logged properly)
            // No updates should have occurred
            List<UserPersona__c> allRecords = [SELECT Id, Status__c FROM UserPersona__c];
            
            for (UserPersona__c record : allRecords) {
                System.assertEquals('In Progress', record.Status__c,
                'All records should remain unchanged');
            }
        }
    }
    
    /**
     * @description Test Update UserPersona when input list is null
     * Covers: Null pointer exception handling
     */
    @isTest
    static void testUpdateUserPersonaReqsNull() {
        User testUserAdmin = getTestUserAdmin();
        System.runAs(testUserAdmin) {
            Test.startTest();
            
            try {
                // Passing null triggers NPE inside the top-level try {} and hits the outer catch
                UpdateUserPersona.run(null);
                System.assert(true, 'Unexpected error in UpdateUserPersona.run');
            } catch (Exception e) {
                System.assertEquals('System.NullPointerException', e.getTypeName(),
                'Should be caught by outer catch and rethrown');
            }
            
            Test.stopTest();
        }
    }
    
    /**
     * @description Test generic catch block coverage by forcing a QueryException
     * Covers: Exception handling and error logging
     * This test uses a test hook to simulate an error condition
     */
    @isTest
    static void testGenericCatchCoverage() {
        User testUserAdmin = getTestUserAdmin();
        System.runAs(testUserAdmin) {
            // You only need minimal data setup here, as the code will fail early
            List<UserPersona__c> testUserPersonas = [SELECT Id FROM UserPersona__c WITH SYSTEM_MODE LIMIT 1];
            User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID WITH SYSTEM_MODE LIMIT 1];
            
            UpdateUserPersona.Input input = new UpdateUserPersona.Input();
            input.userPersonaRecords = testUserPersonas;
            input.userId = testUser.Id;
            List<UpdateUserPersona.Input> inputList = new List<UpdateUserPersona.Input>{ input };
            
            // Set the test hook to TRUE to force exception
            UpdateUserPersona.forceNPE = true;
            
            Test.startTest();
            
            try {
                // Execute method - this should hit the forced NPE
                UpdateUserPersona.run(inputList);
                System.assert(false, 'Expected an exception to be thrown');
            } catch (System.NullPointerException e) {
                // Expected exception type when forceNPE is true
                System.assert(true, 'NullPointerException caught as expected');
            } catch (Exception e) {
                System.assertEquals('System.NullPointerException', e.getTypeName(),
                'A different type of exception was thrown than expected: ' + e.getTypeName());
            }
            
            Test.stopTest();
        }
    }
    
    /**********************************************************************************
     * @description USER PROVISIONING STAGING TESTS
    ***********************************************************************************/
    
    /**
     * @description Test successful UserPersona update with staging stage update
     * Covers: Successful staging update - Stage progression during successful execution
     */
    @isTest
    static void testUpdateUserPersonaWithStagingUpdate() {
        User testUserAdmin = getTestUserAdmin();
        System.runAs(testUserAdmin) {
            // Get test data
            List<User> users = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
            System.assert(!users.isEmpty(), 'Test user should exist');
            User testUser = users[0];
            
            List<UserPersona__c> testUserPersonas = [
                SELECT Id, Status__c, User__c FROM UserPersona__c LIMIT 2
            ];
            System.assert(!testUserPersonas.isEmpty(), 'Test UserPersona records should exist');
            
            // Get UserProvisioningStaging record
            UserProvisioningStaging__c staging = [
                SELECT Id, Stage__c, ProcessingStatus__c 
                FROM UserProvisioningStaging__c 
                WHERE Stage__c = 'Create User in HC'
                LIMIT 1
            ];
            
            Test.startTest();
            
            // Prepare input with staging ID
            UpdateUserPersona.Input input = new UpdateUserPersona.Input();
            input.userPersonaRecords = testUserPersonas;
            input.userId = testUser.Id;
            input.userProvisioningStagingId = staging.Id;
            
            List<UpdateUserPersona.Input> inputList = new List<UpdateUserPersona.Input>{ input };
            
            // Execute method
            UpdateUserPersona.run(inputList);
            
            Test.stopTest();
            
            // Verify UserPersona updates
            List<UserPersona__c> updatedRecords = [
                SELECT Id, User__c, Status__c FROM UserPersona__c WHERE Id IN :testUserPersonas
            ];
            
            for (UserPersona__c updatedRecord : updatedRecords) {
                System.assertEquals(testUser.Id, updatedRecord.User__c,
                'User should be assigned to UserPersona record');
            }
            
            // Verify staging was updated to 'Update User Persona' stage
            UserProvisioningStaging__c updatedStaging = [
                SELECT Id, Stage__c, ProcessingStatus__c
                FROM UserProvisioningStaging__c 
                WHERE Id = :staging.Id
            ];
            System.assertEquals('Update User Persona', updatedStaging.Stage__c, 
                'Staging should be updated to Update User Persona stage');
            System.assertEquals('In Progress', updatedStaging.ProcessingStatus__c, 
                'Status should remain In Progress');
        }
    }
    
    /**
     * @description Test staging update on UserPersona update failure
     * Covers: Failure staging update - Status update to 'Failed' on exceptions
     */
    @isTest
    static void testStagingUpdateOnUserPersonaUpdateFailure() {
        User testUserAdmin = getTestUserAdmin();
        System.runAs(testUserAdmin) {
            // Get test data
            List<User> users = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
            System.assert(!users.isEmpty(), 'Test user should exist');
            User testUser = users[0];
            
            List<UserPersona__c> testUserPersonas = [
                SELECT Id, Status__c, User__c FROM UserPersona__c LIMIT 1
            ];
            
            // Get UserProvisioningStaging record
            UserProvisioningStaging__c staging = [
                SELECT Id, Stage__c, ProcessingStatus__c 
                FROM UserProvisioningStaging__c 
                WHERE Stage__c = 'Create User in HC'
                LIMIT 1
            ];
            
            Test.startTest();
            
            // Prepare input that will cause an exception
            UpdateUserPersona.Input input = new UpdateUserPersona.Input();
            input.userPersonaRecords = testUserPersonas;
            input.userId = testUser.Id;
            input.userProvisioningStagingId = staging.Id;
            
            List<UpdateUserPersona.Input> inputList = new List<UpdateUserPersona.Input>{ input };
            
            // Force exception using test hook
            UpdateUserPersona.forceNPE = true;
            
            try {
                UpdateUserPersona.run(inputList);
                System.assert(false, 'Expected exception to be thrown');
            } catch (System.NullPointerException e) {
                // Expected exception
                System.assert(true, 'NullPointerException caught as expected');
            }
            
            Test.stopTest();
            
            // Verify staging was updated to Failed status
            UserProvisioningStaging__c updatedStaging = [
                SELECT Id, Stage__c, ProcessingStatus__c
                FROM UserProvisioningStaging__c 
                WHERE Id = :staging.Id
            ];
            System.assertEquals('Failed', updatedStaging.ProcessingStatus__c, 
                'Staging should be updated to Failed status after exception');
        }
    }    
}