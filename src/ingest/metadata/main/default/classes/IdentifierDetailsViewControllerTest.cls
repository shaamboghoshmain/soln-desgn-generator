@isTest
private class IdentifierDetailsViewControllerTest {
    private static final String TEST_TENANT_ID = 'TEST_TENANT_001';
    private static final String TEST_TENANT_ID_2 = 'TEST_TENANT_002';
    private static final String TEST_TENANT_ID_3 = 'TEST_TENANT_003';
    
    @TestSetup
    private static void setupTestData() {
        User testUser = TstAccountUtil.createUserWithTenantGroupOwner(
            TEST_TENANT_ID
        );
        TstUtil.createPermissionSetAssignments(
          testUser,
          new List<String>{
            'AdminConsoleOrganisationSetupAccess',
            'AdminConsoleOrganisationSetupAccessBase',
            'AdministrationConsoleAccess'
          }
        );
        User testUser2 = TstAccountUtil.createUserWithTenantGroupOwner(
            TEST_TENANT_ID_2
        );
        TstUtil.createPermissionSetAssignments(
          testUser2,
          new List<String>{
            'AdminConsoleOrganisationSetupAccess',
            'AdminConsoleOrganisationSetupAccessBase',
            'AdministrationConsoleAccess'
          }
        );
        System.runAs(testUser) {
            List<Account> testAccounts = TstAccountUtil.createTestAccounts(1);
            Database.insert(testAccounts, true, AccessLevel.SYSTEM_MODE);
            Account testAccount = testAccounts[0];
            
            Map<String, Object> identifierData = new Map<String, Object>{
                'ParentRecordId' => testAccount.Id
            };
            SObjectTestBuilder identifierDataBuilder = new SObjectTestBuilder(
                Identifier.SObjectType
                );
            identifierDataBuilder.build().updateFields(identifierData);
            Identifier identifierData2 = (Identifier) identifierDataBuilder.getRecord();
            Database.insert(identifierData2, true, AccessLevel.SYSTEM_MODE);
        }
    }
    
    @IsTest
    private static void getIdentifierDetailsByIdTestError() {
        User testUser = [
            SELECT Id, TenantID__c
            FROM User
            WHERE TenantID__c = :TEST_TENANT_ID_2
            LIMIT 1
        ];
        
        Test.startTest();
        System.runAs(testUser) {
            Tenant__c tenantRecord = TstAccountUtil.getTenantRecord(TEST_TENANT_ID_2);
            Map<String, Object> accountData = new Map<String, Object>{
                'Name' => 'Null Test',
                'th_dev__TenantID__c' => tenantRecord.Id
            };
            SObjectTestBuilder accountDataBuilder = new SObjectTestBuilder(Account.SObjectType, accountData);
            accountDataBuilder.build().updateFields(accountData);
            Account accountRecord = (Account) accountDataBuilder.getRecord();
            Database.insert(accountRecord, true, AccessLevel.SYSTEM_MODE);
            Map<String, Object> identifierData = new Map<String, Object>{
                'ParentRecordId' => accountRecord.Id
            };
            SObjectTestBuilder identifierDataBuilder = new SObjectTestBuilder(
                Identifier.SObjectType
                );
            identifierDataBuilder.build().updateFields(identifierData);
            Identifier identifierData2 = (Identifier) identifierDataBuilder.getRecord();
            Database.insert(identifierData2, true, AccessLevel.SYSTEM_MODE);
            
            IdentifierDetailsViewController.IdentifierResponseWrapper wrapper = new IdentifierDetailsViewController.IdentifierResponseWrapper();
            wrapper = IdentifierDetailsViewController.getIdentifierDetailsById(identifierData2.Id);
            Assert.areEqual(identifierData2.Id, wrapper.idfRecord.Id, 'Record Id must match with the Test Data Id.');
            Assert.areEqual(true, wrapper.hasParentRecordAccess, 'HasRecordAccess must have the value true');
        }
        Test.stopTest();
    }
    
    @IsTest
    private static void getIdentifierDetailsByIdTestSuccess() {
        User testUser = [
            SELECT Id, TenantID__c
            FROM User
            WHERE TenantID__c = :TEST_TENANT_ID
            LIMIT 1
        ];
        Identifier idfRecord = [SELECT Id FROM Identifier Where NOT(ParentRecord.Name LIKE '%Null%') LIMIT 1];
        Test.startTest();
        System.runAs(testUser) {
            IdentifierDetailsViewController.IdentifierResponseWrapper wrapper = new IdentifierDetailsViewController.IdentifierResponseWrapper();
            wrapper = IdentifierDetailsViewController.getIdentifierDetailsById(idfRecord.Id);
            Assert.areEqual(idfRecord.Id, wrapper.idfRecord.Id, 'Record Id must match with the Test Data Id.');
            Assert.areEqual(true, wrapper.hasParentRecordAccess, 'HasRecordAccess must have the value true');
        }
        Test.stopTest();
    }

    @IsTest
    private static void getIdentifierDetailsByIdFailure(){
        User testUser = TstAccountUtil.createUserWithTenantGroupOwner(
            TEST_TENANT_ID_3
        );
        TstUtil.createPermissionSetAssignments(
          testUser,
          new List<String>{
            'Base'
          }
        );
        Test.startTest();
        System.runAs(testUser) {
            try{
                IdentifierDetailsViewController.IdentifierResponseWrapper wrapper = new IdentifierDetailsViewController.IdentifierResponseWrapper();
                wrapper = IdentifierDetailsViewController.getIdentifierDetailsById(testUser.Id);
                Assert.fail('Expected AuraHandledException but no exception was thrown');
            } catch (Exception e) {
                Assert.isTrue( e.getMessage() != null, 'Exception message should contain expected text. Actual: ' + e.getMessage());
            }
        }
        Test.stopTest();
    }

    @IsTest
    private static void getIdentifierDetailsByIdBlank(){
        User testUser = [
            SELECT Id, TenantID__c
            FROM User
            WHERE TenantID__c = :TEST_TENANT_ID
            LIMIT 1
        ];
        Test.startTest();
        System.runAs(testUser) {
            try{
                IdentifierDetailsViewController.IdentifierResponseWrapper wrapper = new IdentifierDetailsViewController.IdentifierResponseWrapper();
                wrapper = IdentifierDetailsViewController.getIdentifierDetailsById(null);
                Assert.fail('Expected AuraHandledException but no exception was thrown');
            } catch (Exception e) {
                Assert.isTrue( e.getMessage() != null, 'Exception message should contain expected text. Actual: ' + e.getMessage());
            }
        }
        Test.stopTest();
    }
    
    @IsTest
    private static void getIdentifierParentError () {
        User testUser = [
            SELECT Id, TenantID__c
            FROM User
            WHERE TenantID__c = :TEST_TENANT_ID
            LIMIT 1
        ];
        Identifier idfRecord = [SELECT Id FROM Identifier Where NOT(ParentRecord.Name LIKE '%Null%') LIMIT 1];
        Test.startTest();
        System.runAs(testUser) {
            TstUtil.addForcedException('IdentifierParentAccessException');
            IdentifierDetailsViewController.IdentifierResponseWrapper wrapper = new IdentifierDetailsViewController.IdentifierResponseWrapper();
            wrapper = IdentifierDetailsViewController.getIdentifierDetailsById(idfRecord.Id);
            Assert.areEqual(false, wrapper.hasParentRecordAccess, 'Should return null when EffectiveTo is expired');
        }
        Test.stopTest();
    }
}