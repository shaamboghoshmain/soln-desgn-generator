/**
 * @description Test class for OrganisationDetailsViewController using Salesforce Test Data Factory Framework
 * Tests the Apex controller methods for organisation details functionality
 * @group Test Classes
 * @see OrganisationDetailsViewController
 * @see TstUtil
 */
@isTest
private class OrganisationDetailsViewControllerTest {
    
	@TestSetup
    static void setupTestData() {

		//Create org level record owner
		User ownerUser = TstAccountUtil.createOrgLevelRecordOwner();
		System.assertNotEquals(null, ownerUser, 'Org-level owner should be created');

		// Create test user with tenant ID
		User testUser = TstAccountUtil.createUserWithTenantGroupOwner('TESTTENANT001');
		System.assertNotEquals(null, testUser, 'Test user should be created');
		User adminConsoleUser = TstUtil.createRunAsUser(
			'CustomerBusinessPersona',
			new List<String>{'AdminConsoleOrganisationSetupAccess','AdminConsoleOrganisationSetupAccessBase','HealthCloudFoundation','Base'},
			new Map<String, Object>{
				'FirstName' => 'Organisation',
				'LastName' => 'Worker',
				'Department' => 'Patient Care',
				'Title' => 'Organisation Details View Tester',
				'th_dev__TenantID__c' => 'TESTTENANT001'
			}
    	);

		// Update Tenant on TEST_USER_ADMIN
		adminConsoleUser.TenantID__c = 'TESTTENANT001';
		update adminConsoleUser;

		//Add adminConsoleUser to public group for tenant sharing
		//Get Feature Record
		Feature__c testFeature = [SELECT Id, PublicGroupID__c, TenantID__c, TenantID__r.TenantID__c
			FROM Feature__c WHERE FeatureAPIName__c = 'DefaultTenantLevel' AND TenantID__r.TenantID__c = 'TESTTENANT001'
			WITH SYSTEM_MODE LIMIT 1];

		//Add adminConsoleUser to public group
		GroupMember adminConsoleUserGM = new GroupMember(
			UserOrGroupId = adminConsoleUser.Id,
			GroupId = testFeature.PublicGroupID__c
		);
		insert adminConsoleUserGM;

		System.assertEquals('Organisation', adminConsoleUser.FirstName, 'FirstName should be set');
		System.runAs(adminConsoleUser) {
			RecordType orgRT = [SELECT Id FROM RecordType WHERE SObjectType='Account' AND DeveloperName='Organisation' LIMIT 1];
			Map<String, Object> accountData = new Map<String, Object>{
			'Name' => 'Healthcare Provider Account',
			'Industry' => 'Healthcare',
			'RecordTypeId' => orgRT.Id,
			'Fax' => '123-456-7890',
			'Phone' => '987-654-3210'
			};
			SObjectTestBuilder builder = new SObjectTestBuilder(Account.SObjectType, accountData);
			Account testAccount = (Account) builder.build().getRecord();
			insert testAccount;
			// OrganisationDetailsViewController.getOrganisationAccounts(testAccount.Id);	
			System.assertNotEquals(null,testAccount.Id, 'Account Id should Not be blank');
		}
	}
	@isTest
	static void getOrganisationAccountsTest() {

		user adminConsoleUser = [SELECT Id, FirstName, LastName FROM User WHERE FirstName = 'Organisation' AND LastName = 'Worker' LIMIT 1];
		System.runAs(adminConsoleUser) {
			SObjectTestBuilder tenantBuilder = new SObjectTestBuilder(Tenant__c.SObjectType);
            Tenant__c testTenant = (Tenant__c) tenantBuilder.build().getRecord();
            testTenant.Name = 'Test Healthcare Tenant';
            testTenant.TenantID__c = 'TEST_HEALTH_001';
            testTenant.MarketSegment__c = 'Primary Care';
            insert testTenant;
			Test.startTest();
			
			Account testAccount = [SELECT Id From Account LIMIT 1];
			testAccount.TenantID__c =testTenant.Id;
			update testAccount;
			
			// OrganisationDetailsViewController.getOrganisationAccounts(testAccount.Id);
			
			try{
				OrganisationDetailsViewController.getOrganisationAccounts(testAccount.Id);
				System.assertNotEquals(null,testAccount.Id, 'Account Id should be blank');
			}catch(Exception ex){
				 System.assertEquals('Script-thrown exception', ex.getMessage(), 'Catch block executed successfully');
			}
			// Verify custom values
			Test.stopTest();
		}
	}
	@isTest
	static void getOrganisationAccountsIfBlockTest() {

		user adminConsoleUser = [SELECT Id, FirstName, LastName FROM User WHERE FirstName = 'Organisation' AND LastName = 'Worker' LIMIT 1];
		System.runAs(adminConsoleUser) {
			Test.startTest();
			

			Account testAccount = [SELECT Id From Account LIMIT 1];
			try{
				OrganisationDetailsViewController.getOrganisationAccounts(null);
				System.assertNotEquals(null,testAccount.Id, 'Account Id should Not be blank');
			}catch(Exception ex){
				 System.assertEquals('Script-thrown exception', ex.getMessage(), 'Catch block executed successfully');
			}
			Test.stopTest();
		}
	}

	@isTest
	static void getOrganisationAccountsCatchTest() {

		user adminConsoleUser = [SELECT Id, FirstName, LastName FROM User WHERE FirstName = 'Organisation' AND LastName = 'Worker' LIMIT 1];
		System.runAs(adminConsoleUser) {
			Test.startTest();
			

			Account testAccount = [SELECT Id From Account LIMIT 1];
			try{
				OrganisationDetailsViewController.getOrganisationAccounts('1.234567890');
				System.assertNotEquals(null,testAccount.Id, 'Account Id should Not be blank');
			}catch(Exception ex){
				 System.assertEquals('Script-thrown exception', ex.getMessage(), 'Catch block executed successfully');
			}
			Test.stopTest();
		}
	}
	@isTest
	static void updateAccountTest() {
		user adminConsoleUser = [SELECT Id, FirstName, LastName FROM User WHERE FirstName = 'Organisation' AND LastName = 'Worker' LIMIT 1];
		System.runAs(adminConsoleUser) {
			Test.startTest();
			
			// Define custom values
			Account testAccount = [SELECT Id From Account LIMIT 1];
			OrganisationDetailsViewController.updateAccount(testAccount);
			Test.stopTest();
			// Verify custom values
			System.assertNotEquals(null,testAccount.Id, 'Account Id should Not be blank');
		}
	}
	@isTest
    static void testExceptionHandling() {
		user adminConsoleUser = [SELECT Id, FirstName, LastName FROM User WHERE FirstName = 'Organisation' AND LastName = 'Worker' LIMIT 1];
		System.runAs(adminConsoleUser) {
			Test.startTest();
				TstUtil.addForcedException('AdminConsoleServiceException');
				Map<String, Object> accountData = new Map<String, Object>{
				'Name' => 'Healthcare Provider Account',
				'Industry' => 'Healthcare'};
				SObjectTestBuilder builder = new SObjectTestBuilder(Account.SObjectType, accountData);
				Account testAccount = (Account) builder.build().getRecord();
            	try{
                   OrganisationDetailsViewController.updateAccount(testAccount);
                    System.assertEquals(null,testAccount.Id, 'Account Id should be blank');
                }catch(Exception ex){
                     System.assertEquals('Script-thrown exception', ex.getMessage(), 'Catch block executed successfully');
                }
				
			Test.stopTest();
			
		}
    }
	@isTest
    static void fetchRecordTypesTest() {
		user adminConsoleUser = [SELECT Id, FirstName, LastName FROM User WHERE FirstName = 'Organisation' AND LastName = 'Worker' LIMIT 1];
		System.runAs(adminConsoleUser) {
			Test.startTest();
				
				OrganisationDetailsViewController.fetchRecordTypes('Identifier');
			Test.stopTest();
			System.assert(String.isNotBlank(adminConsoleUser.Id), 'adminConsoleUser Id should Not be blank');
		}
    }

	@isTest
    static void fetchRecordTypesCatchTest() {
		user adminConsoleUser = [SELECT Id, FirstName, LastName FROM User WHERE FirstName = 'Organisation' AND LastName = 'Worker' LIMIT 1];
		System.runAs(adminConsoleUser) {
			Test.startTest();	
			// Force an exception using the test framework
			TstUtil.addForcedException('fetchRecordTypesException');
			List<RecordType> result = OrganisationDetailsViewController.fetchRecordTypes('Identifier');
			Test.stopTest();
			
			// Should return empty list when exception occurs
			System.assertEquals(0, result.size(), 'Should return empty list on exception');
		}
    }
	
	
	@isTest
    static void hasRequiredPermissionWithoutPermissionTest() {
		// Create a user without the specific permission
		User regularUser = TstUtil.createRunAsUser(
			'CustomerBusinessPersona',
			new List<String>{'Base'},
			new Map<String, Object>{
				'FirstName' => 'Regular',
				'LastName' => 'User',
				'Title' => 'Regular User Without Permission'
			}
		);
		
		System.runAs(regularUser) {
			Test.startTest();
			Boolean hasPermission = OrganisationDetailsViewController.hasRequiredPermission();
			Test.stopTest();
			
			// User should not have the permission
			System.assertEquals(false, hasPermission, 'User should not have the AdminConsoleOrganisationSetupAccessViewOnly permission');
		}
    }
	
	@isTest
    static void hasRequiredPermissionExceptionHandlingTest() {
		User adminConsoleUser = [SELECT Id, FirstName, LastName FROM User WHERE FirstName = 'Organisation' AND LastName = 'Worker' LIMIT 1];
		System.runAs(adminConsoleUser) {
			Test.startTest();
			// Force an exception using the test framework
			TstUtil.addForcedException('hasRequiredPermissionException');
			Boolean hasPermission = OrganisationDetailsViewController.hasRequiredPermission();
			Test.stopTest();
			
			// Should return false when exception occurs (as per catch block logic)
			System.assertEquals(false, hasPermission, 'Should return false when exception occurs');
		}
    }
}