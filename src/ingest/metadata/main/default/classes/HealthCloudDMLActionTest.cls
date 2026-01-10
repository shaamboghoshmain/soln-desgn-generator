/**
 * @description Test class for HealthCloudDMLAction using Salesforce Test Data Factory Framework
 * Tests the Invocable method for DML operations on Health Cloud records
 * @group Test Classes
 * @see HealthCloudDMLAction
 * @see TstUtil
 */
@isTest
private class HealthCloudDMLActionTest {
    
    @TestSetup
    static void setupTestData() {
        // Create test user with Health Cloud permissions

		User healthCloudUser = TstUtil.createRunAsUser(
			'CustomerBusinessPersona',
			new List<String>{'AdminConsoleOrganisationSetupAccess','AdminConsoleOrganisationSetupAccessBase','HealthCloudFoundation','Base'},
			new Map<String, Object>{
				'FirstName' => 'HealthCloud',
                'LastName' => 'Tester',
                'Department' => 'Patient Care',
                'Title' => 'Health Cloud DML Tester',
                'th_dev__TenantID__c' => 'TEST_HEALTH_001'
			}
    	);

        //Create Org Level Owner Record 
        User orgLevelOwner = TstAccountUtil.createOrgLevelRecordOwner();
        User testUser = TstAccountUtil.createUserWithTenantGroupOwner('TEST_HEALTH_001');
        System.assertNotEquals(null, testUser, 'Test user should be created');
        Tenant__c testTenant = TstAccountUtil.getTenantRecord('TEST_HEALTH_001');
        Feature__c featureRecord = TstAccountUtil.getFeatureRecord('DefaultTenantLevel',testTenant.Id);
        TstAccountUtil.shareTenantWithGroup(testTenant.Id, featureRecord.PublicGroupID__c);
        TstAccountUtil.addUserToGroup(healthCloudUser.Id, featureRecord.PublicGroupID__c); 
        TstAccountUtil.addUserToGroup(orgLevelOwner.Id, featureRecord.PublicGroupID__c); 
    
        System.assertEquals('HealthCloud', healthCloudUser.FirstName, 'FirstName should be set');
    }
	// will be useful for other DML operations tests in future
    /*@isTest
    static void testInsertOperation() {
        User healthCloudUser = [SELECT Id FROM User WHERE FirstName = 'HealthCloud' AND LastName = 'Tester' LIMIT 1];
        
        System.runAs(healthCloudUser) {
            Test.startTest();
            
            // Create test accounts to insert
            List<Account> accountsToInsert = new List<Account>{
                new Account(Name = 'Test Healthcare Provider 1'),
                new Account(Name = 'Test Healthcare Provider 2')
            };
            
            // Create request
            HealthCloudDMLAction.Request req = new HealthCloudDMLAction.Request();
            req.records = accountsToInsert;
            req.operation = 'insert';
            
            // Execute invocable method
            List<HealthCloudDMLAction.Response> responses = HealthCloudDMLAction.performDML(new List<HealthCloudDMLAction.Request>{req});
            
            Test.stopTest();
            
            // Verify response
            System.assertEquals(1, responses.size(), 'Should return one response');
            System.assertEquals(true, responses[0].isSuccess, 'Operation should succeed');
            System.assert(responses[0].message.contains('insert'), 'Message should mention insert operation');
            System.assert(responses[0].message.contains('2'), 'Message should mention 2 records');
            
            // Verify records were inserted
            List<Account> insertedAccounts = [SELECT Id, Name FROM Account WHERE Name LIKE 'Test Healthcare Provider%'];
            System.assertEquals(2, insertedAccounts.size(), 'Should have inserted 2 accounts');
        }
    }*/

    @isTest
    static void testUpdateOperation() {
        User healthCloudUser = [SELECT Id FROM User WHERE FirstName = 'HealthCloud' AND LastName = 'Tester' LIMIT 1];
        
        System.runAs(healthCloudUser) {
            // Create test accounts first
            List<Account> testAccounts = new List<Account>{
                new Account(Name = 'Original Name 1'),
                new Account(Name = 'Original Name 2')
            };
            insert testAccounts;
            
            Test.startTest();
            
            // Update the names
            testAccounts[0].Name = 'Updated Name 1';
            testAccounts[1].Name = 'Updated Name 2';
            
            // Create request
            HealthCloudDMLAction.Request req = new HealthCloudDMLAction.Request();
            req.records = testAccounts;
            req.operation = 'update';
            
            // Execute invocable method
            List<HealthCloudDMLAction.Response> responses = HealthCloudDMLAction.performDML(new List<HealthCloudDMLAction.Request>{req});
            
            Test.stopTest();
            
            // Verify response
            System.assertEquals(1, responses.size(), 'Should return one response');
            System.assertEquals(true, responses[0].isSuccess, 'Operation should succeed');
            System.assert(responses[0].message.contains('update'), 'Message should mention update operation');
            
            // Verify records were updated
            List<Account> updatedAccounts = [SELECT Id, Name FROM Account WHERE Name LIKE 'Updated Name%'];
            System.assertEquals(2, updatedAccounts.size(), 'Should have updated 2 accounts');
        }
    }

    @isTest
    static void testDefaultUpdateOperation() {
        User healthCloudUser = [SELECT Id FROM User WHERE FirstName = 'HealthCloud' AND LastName = 'Tester' LIMIT 1];
        
        System.runAs(healthCloudUser) {
            // Create test account first
            Account testAccount = new Account(Name = 'Original Name');
            insert testAccount;
            
            Test.startTest();
            
            // Update the name
            testAccount.Name = 'Updated Name';
            
            // Create request without operation (should default to update)
            HealthCloudDMLAction.Request req = new HealthCloudDMLAction.Request();
            req.records = new List<SObject>{testAccount};
            req.operation = null; // Test default operation
            
            // Execute invocable method
            List<HealthCloudDMLAction.Response> responses = HealthCloudDMLAction.performDML(new List<HealthCloudDMLAction.Request>{req});
            
            Test.stopTest();
            
            // Verify response
            System.assertEquals(1, responses.size(), 'Should return one response');
            System.assertEquals(true, responses[0].isSuccess, 'Operation should succeed');
            System.assert(responses[0].message.contains('update'), 'Default operation should be update');
        }
    }
    @isTest
    static void testDMLException() {
        User healthCloudUser = [SELECT Id FROM User WHERE FirstName = 'HealthCloud' AND LastName = 'Tester' LIMIT 1];
        
        System.runAs(healthCloudUser) {
            Test.startTest();
            
            // Create account with invalid data to cause DML exception
            Account invalidAccount = new Account();
            // Name is required but not provided
            
            // Create request
            HealthCloudDMLAction.Request req = new HealthCloudDMLAction.Request();
            req.records = new List<SObject>{invalidAccount};
            req.operation = 'insert';
            
            // Execute invocable method
            List<HealthCloudDMLAction.Response> responses = HealthCloudDMLAction.performDML(new List<HealthCloudDMLAction.Request>{req});
            
            Test.stopTest();
            
            // Verify response
            System.assertEquals(1, responses.size(), 'Should return one response');
            System.assertEquals(false, responses[0].isSuccess, 'Operation should fail');
        }
    }
	@isTest
    static void testEmptyRecordsException() {
        User healthCloudUser = [SELECT Id FROM User WHERE FirstName = 'HealthCloud' AND LastName = 'Tester' LIMIT 1];
        
        System.runAs(healthCloudUser) {
            Test.startTest();
            
            // Create request with empty records list
            HealthCloudDMLAction.Request req = new HealthCloudDMLAction.Request();
            req.records = new List<SObject>();
            req.operation = 'update';
            
            // Execute invocable method
			try{
				List<HealthCloudDMLAction.Response> responses = HealthCloudDMLAction.performDML(new List<HealthCloudDMLAction.Request>{req});
				System.assertEquals(1, responses.size(), 'Should return one response');
            	System.assertEquals(false, responses[0].isSuccess, 'Operation should fail');
			}catch(Exception ex){
				System.assertEquals('Script-thrown exception', ex.getMessage(), 'Unexpected exception message');
			}
            
            Test.stopTest();
           
            // Verify response
            
        }
    }
	// will be useful for other DML operations tests in future
    /*@isTest
    static void testDeleteOperation() {
        User healthCloudUser = [SELECT Id FROM User WHERE FirstName = 'HealthCloud' AND LastName = 'Tester' LIMIT 1];
        
        System.runAs(healthCloudUser) {
            // Create test accounts first
            List<Account> testAccounts = new List<Account>{
                new Account(Name = 'To Delete 1'),
                new Account(Name = 'To Delete 2')
            };
            insert testAccounts;
            
            Test.startTest();
            
            // Create request
            HealthCloudDMLAction.Request req = new HealthCloudDMLAction.Request();
            req.records = testAccounts;
            req.operation = 'delete';
            
            // Execute invocable method
            List<HealthCloudDMLAction.Response> responses = HealthCloudDMLAction.performDML(new List<HealthCloudDMLAction.Request>{req});
            
            Test.stopTest();
            
            // Verify response
            System.assertEquals(1, responses.size(), 'Should return one response');
            System.assertEquals(true, responses[0].isSuccess, 'Operation should succeed');
            System.assert(responses[0].message.contains('delete'), 'Message should mention delete operation');
            
            // Verify records were deleted
            List<Account> deletedAccounts = [SELECT Id FROM Account WHERE Name LIKE 'To Delete%'];
            System.assertEquals(0, deletedAccounts.size(), 'Accounts should be deleted');
        }
    }*/

    
}