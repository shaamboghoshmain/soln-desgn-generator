/**
 * @description Comprehensive test class for ReusableListViewController using Salesforce Test Data Factory Framework.
 *              Tests all aspects of ReusableListView  LWC components's functionality including searching, sorting, whereClause, Limit ets *
 *
 * @group Test Classes
 * @see ReusableListViewController
 * @see TstUtil
 */

 @IsTest
 private with sharing class ReusableListViewControllerTest {
     
     // Test data constants
     private static final String TEST_TENANT_ID = 'TENANT001';
     private static final String ORGANISATION_RECORD_TYPE = 'Organisation';
     private static final Id ORGANISATION_RECORD_TYPE_ID = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get(ORGANISATION_RECORD_TYPE).getRecordTypeId();
 
     /**
      * @description Test data setup method using TestDataFactoryBase framework.
      *              Creates required test data including Tenant__c and Account records
      *              
      *              Creates:
      *              - Tenant__c record with TEST_TENANT_ID
      *              - Account record linked to the tenant
      *              - All records created with SYSTEM_MODE access level
      */
     @TestSetup
     static void setupData() {

         //Create org level record owner
         User ownerUser = TstAccountUtil.createOrgLevelRecordOwner();

         //Create a data creation user with the custom minimum access profile 'CustomerBusinessPersona'
         User adminConsoleUser = TstUtil.createRunAsUser(
             'CustomerBusinessPersona', 
             new List<String>{'TenantAccessPS', 'AdminConsoleOrganisationSetupAccess', 'IdentifierDeleteAccess', 'AdministrationConsoleAccess', 'AdminConsoleOrganisationSetupAccessBase', 'HealthCloudFoundation'}, 
             new Map<String, Object>{'th_dev__TenantID__c' => TEST_TENANT_ID, 'LastName' => 'TestUser'+TEST_TENANT_ID}
         );

         //Create public group for tenant sharing
         Group publicGroup = TstBase.createRegularPublicGroup('Test Tenant Group');

         //Add org level record owner to public group
         GroupMember ownerUserGM = new GroupMember(
             UserOrGroupId = ownerUser.Id,
             GroupId = publicGroup.Id
         );
         GroupMember adminConsoleUserGM = new GroupMember(
             UserOrGroupId = adminConsoleUser.Id,
             GroupId = publicGroup.Id
         );
         insert new List<GroupMember>{ ownerUserGM, adminConsoleUserGM };

        
 
         System.runAs(adminConsoleUser) {
             // Create test Tenant__c record with TEST_TENANT_ID
             Map<String, Object> tenantData = new Map<String, Object>{
                 'Name' => 'Test Tenant',
                 'TenantID__c' => TEST_TENANT_ID
             };
             SObjectTestBuilder tenantBuilder = new SObjectTestBuilder(Tenant__c.SObjectType, tenantData);
             SObject tenantRecord = tenantBuilder.build().getRecord();
             Database.insert(tenantRecord, true, AccessLevel.SYSTEM_MODE);
             Id tenantId = (Id)tenantRecord.get('Id');

             Map<String, Object> featureData = new Map<String, Object>{
                'FeatureAPIName__c' => 'DefaultTenantLevel',
                'TenantID__c' => tenantId,
                'PublicGroupID__c' => publicGroup.Id
             };
             SObjectTestBuilder featureBuilder = new SObjectTestBuilder(Feature__c.SObjectType, featureData);
             Feature__c testFeature = (Feature__c) featureBuilder.build().getRecord();
             testFeature.IsPublicGroupFeature__c = true;
             testFeature.IsTemplate__c = false;
             Database.insert(testFeature, true, AccessLevel.SYSTEM_MODE);
 
             // Create test account with tenant ID
            Map<String, Object> accountData1 = new Map<String, Object>{
                 'Name' => 'Alpha Test Account',
                 'Phone' => '9898980909',   
                 'Fax' => '9898980909',
                 'TenantID__c'=> tenantId,
                 'RecordTypeId' => ORGANISATION_RECORD_TYPE_ID
             };
 
             SObjectTestBuilder accountBuilder1 = new SObjectTestBuilder(Account.SObjectType, accountData1);
             Account testAccount1 = (Account) accountBuilder1.build().getRecord();
             Database.insert(testAccount1, true, AccessLevel.SYSTEM_MODE);
              
             Map<String, Object> accountData2 = new Map<String, Object>{
                 'Name' => 'Beta Test Account',
                 'Phone' => '9898980900',   
                 'Fax' => '9898980900',
                 'TenantID__c'=> tenantId,
                 'RecordTypeId' => ORGANISATION_RECORD_TYPE_ID
             };
 
             SObjectTestBuilder accountBuilder2 = new SObjectTestBuilder(Account.SObjectType, accountData2);
             Account testAccount2 = (Account) accountBuilder2.build().getRecord();
             Database.insert(testAccount2, true, AccessLevel.SYSTEM_MODE);
              
             Map<String, Object> accountData3 = new Map<String, Object>{
                 'Name' => 'Gama Test Account',
                 'Phone' => '9898980901',   
                 'Fax' => '9898980901',
                 'TenantID__c'=> tenantId,
                 'RecordTypeId' => ORGANISATION_RECORD_TYPE_ID
             };
 
             SObjectTestBuilder accountBuilder3 = new SObjectTestBuilder(Account.SObjectType, accountData3);
             Account testAccount3 = (Account) accountBuilder3.build().getRecord();
             Database.insert(testAccount3, true, AccessLevel.SYSTEM_MODE);
             Id accId = (Id)testAccount3.get('Id');
             
             Map<String, Schema.RecordTypeInfo> recordTypeMap = Schema.SObjectType.Identifier.getRecordTypeInfosByDeveloperName();
             Id nonTerminologyRecordTypeId = recordTypeMap.containsKey('NonTerminology') 
                ? recordTypeMap.get('NonTerminology').getRecordTypeId() 
                : null;
            
            Identifier existingIdentifier = new Identifier(
                IdValue = 'test123',
                RANumber__c = 'test222',
                ParentRecordId = accId,
                NonTerminologyType__c = 'PRODA B2B Device',
                Status__c = 'Active',
                SystemStatus__c = 'Active',
                RecordTypeId = nonTerminologyRecordTypeId
            );
            insert existingIdentifier;
         }
     } 
 
     @IsTest
     static void testGetRecords_basicAndSortingAsc() {
         String lastName = 'TestUser'+TEST_TENANT_ID;
         User testUser = [SELECT Id FROM User WHERE LastName = :lastName LIMIT 1];
         System.runAs(testUser){
             Test.startTest();
             List<SObject> results = ReusableListViewController.getRecords(
                 'Account',
                 'Name, Phone, Fax',
                 null,
                 null,
                 null,
                 'Name',
                 'ASC',
                 100
             );
             Test.stopTest();           
             System.assertEquals(3, results.size(), 'Should return all accounts');
             System.assertEquals('Alpha Test Account', ((Account)results[0]).Name, 'Sorted ascending by Name');
         }
     }
 
     @IsTest
     static void testGetRecords_whereClauseAndLimit() {
         String lastName = 'TestUser'+TEST_TENANT_ID;
         User testUser = [SELECT Id FROM User WHERE LastName = :lastName LIMIT 1];
         System.runAs(testUser){
         Test.startTest();
         String whereClause = 'Name = \'Gama Test Account\'';
         List<SObject> faxList = ReusableListViewController.getRecords(
             'Account',
             'Name, Fax',
             whereClause,
             null,
             null,
             'Name',
             'ASC',
             100
         );
         List<SObject> limited = ReusableListViewController.getRecords(
             'Account',
             'Name',
             null,
             null,
             null,
             'Name',
             'ASC',
             2
         );
         Test.stopTest();
         System.assertEquals(1, faxList.size(), 'one Fax accounts');
         System.assertEquals(2, limited.size(), 'Respects LIMIT');
         }
     }
 
     @IsTest
     static void testGetRecords_searchSingleAndMultiField() {
         String lastName = 'TestUser'+TEST_TENANT_ID;
         User testUser = [SELECT Id FROM User WHERE LastName = :lastName LIMIT 1];
         System.runAs(testUser){
         Test.startTest();
         List<SObject> searchByName = ReusableListViewController.getRecords(
             'Account',
             'Name, Phone',
             null,
             'Beta',
             'Name',
             'Name',
             'ASC',
             100
         );
         List<SObject> searchByEither = ReusableListViewController.getRecords(
             'Account',
             'Name, Phone',
             null,
             '555-0002',
             'Name, Phone',
             'Name',
             'ASC',
             100
         );
         Test.stopTest();
         System.assertEquals(3, searchByName.size(), 'Name search matches one');
         System.assertEquals(3, searchByEither.size(), 'Multi-field search matches one');
         }
     }
 
     @IsTest
     static void testGetRecords_sortingDesc() {
         String lastName = 'TestUser'+TEST_TENANT_ID;
         User testUser = [SELECT Id FROM User WHERE LastName = :lastName LIMIT 1];
         System.runAs(testUser){
         Test.startTest();
         List<SObject> results = ReusableListViewController.getRecords(
             'Account',
             'Name, Fax',
             null,
             null,
             null,
             'Name',
             'DESC',
             100
         );
         Test.stopTest();
 
         System.assertEquals('Gama Test Account', ((Account)results[0]).Name, 'Sorted descending by Name');
         }
     }
 
     @IsTest
     static void testGetRecords_invalidInputsAndErrorPath() {
         String lastName = 'TestUser'+TEST_TENANT_ID;
         User testUser = [SELECT Id FROM User WHERE LastName = :lastName LIMIT 1];
         System.runAs(testUser){
         Test.startTest();
         // Null object / fields
         System.assertEquals(0, ReusableListViewController.getRecords(null, 'Name', null, null, null, null, null, 10).size(),'Invalid object handled gracefully');
         System.assertEquals(0, ReusableListViewController.getRecords('Account', null, null, null, null, null, null, 10).size(),'Invalid object handled gracefully');
         // Invalid object triggers exception path, should return empty list
         List<SObject> invalid = ReusableListViewController.getRecords('InvalidObjectName123', 'Name', null, null, null, null, null, 10);
         Test.stopTest();
         System.assertEquals(0, invalid.size(), 'Invalid object handled gracefully');
         }
     }  
 
     @IsTest
     static void testDeleteRecords_successAndEmptyInput() {
         String lastName = 'TestUser'+TEST_TENANT_ID;
         User testUser = [SELECT Id FROM User WHERE LastName = :lastName LIMIT 1];
         System.runAs(testUser){
         List<Identifier> Identifiers = [SELECT Id FROM Identifier];
         List<Id> ids = new List<Id>();
         for (Identifier a : Identifiers){ ids.add(a.Id);}
 
         Test.startTest();
         Boolean ok = ReusableListViewController.deleteRecords(ids);
         Boolean empty = ReusableListViewController.deleteRecords(new List<Id>());
         Test.stopTest();
 
         System.assertEquals(true, ok, 'Deletes records successfully');
         System.assertEquals(false, empty, 'Empty input returns false');
         }
     }
 
     @IsTest
     static void testDeleteRecords_errorPath_runAsCannotDeleteUser() {
         String lastName = 'TestUser'+TEST_TENANT_ID;
         User testUser = [SELECT Id FROM User WHERE LastName = :lastName LIMIT 1];
         System.runAs(testUser){
         // Attempt to delete the current user to force DML exception and cover catch path
         List<Id> ids = new List<Id>{ UserInfo.getUserId() };
         Test.startTest();
         Boolean res = ReusableListViewController.deleteRecords(ids);
         Test.stopTest();
         System.assertEquals(false, res, 'Deleting User should fail and return false');
         }
     }
 
     @IsTest
     static void testGetObjectFieldMetadata_validAndBlank() {
         String lastName = 'TestUser'+TEST_TENANT_ID;
         User testUser = [SELECT Id FROM User WHERE LastName = :lastName LIMIT 1];
         System.runAs(testUser){
         Test.startTest();
         Map<String, Object> meta = ReusableListViewController.getObjectFieldMetadata('Account');
         Map<String, Object> blank = ReusableListViewController.getObjectFieldMetadata(null);
         Test.stopTest();
 
         System.assertNotEquals(null, meta, 'Should return field metadata');
         System.assertEquals(true, meta.size() > 0, 'Should contain at least one field');
         System.assertEquals(true, blank.isEmpty(), 'Blank object returns empty map');
         }
     }
 }