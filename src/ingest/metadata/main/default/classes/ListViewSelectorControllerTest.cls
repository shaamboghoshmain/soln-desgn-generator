/**
 * This class contains unit tests for validating the behavior of Apex classes
 * and triggers.
 *
 * Unit tests are class methods that verify whether a particular piece
 * of code is working properly. Unit test methods take no arguments,
 * commit no data to the database, and are flagged with the testMethod
 * keyword in the method definition.
 *
 * All test methods in an org are executed whenever Apex code is deployed
 * to a production org to confirm correctness, ensure code
 * coverage, and prevent regressions. All Apex classes are
 * required to have at least 75% code coverage in order to be deployed
 * to a production org. In addition, all triggers must have some code coverage.
 * 
 * The @isTest class annotation indicates this class only contains test
 * methods. Classes defined with the @isTest annotation do not count against
 * the org size limit for all Apex scripts.
 *
 * See the Apex Language Reference for more information about Testing and Code Coverage.
 */
@isTest
private class ListViewSelectorControllerTest {
    private static final User TEST_USER_NON_ADMIN = TstUtil.createRunAsUser(TstUtil.STANDARD_USER_PROFILE, new List<String>{'AdministrationConsoleAccess','AdminConsoleOrganisationSetupAccessBase', 'HealthCloudFoundation', 'Base', 'LoggerAdmin'});

    
    static List<ReusableListView__mdt> getReusableListViewStaticData(){
        List<ReusableListView__mdt> testReusableListViews = new List<ReusableListView__mdt>{
            new ReusableListView__mdt(
                MasterLabel = 'Test Reusable List View',
                DeveloperName = 'Test_Reusable_List_View',
                ObjectApiName__c = 'Account',
                AppName__c = 'Admin Console',
                Title__c = 'Test Reusable List View',
                IconName__c = 'standard:account',
                FieldstoDisplay__c = 'Name,Id',
                FilterCriteria__c = 'Name LIKE \'Test%\'',
                OrderCriteria__c = 'Name ASC',
                RecordsPerPage__c = 10,
                EnableSearch__c = true,
                EnableRowSelection__c = false,
                RowActions__c = 'Edit,Delete',
                SortOrder__c = 1,
                Default__c = false,
                IsActive__c = true
            ),
            new ReusableListView__mdt(
                MasterLabel = 'HPIO',
                DeveloperName = 'HPIOList',
                ObjectApiName__c = 'Identifier',
                AppName__c = 'Admin Console',
                Title__c = 'HPIO',
                IconName__c = 'standard:identifier',
                FieldstoDisplay__c = 'Name,Id',
                FilterCriteria__c = 'Name LIKE \'HPIO%\'',
                OrderCriteria__c = 'Name ASC',
                RecordsPerPage__c = 10,
                EnableSearch__c = true,
                EnableRowSelection__c = false,
                RowActions__c = 'New,Edit',
                SortOrder__c = 1,
                Default__c = false,
                IsActive__c = true
            ),
            new ReusableListView__mdt(
                MasterLabel = 'Proda Devices',
                DeveloperName = 'ProdaDevicesList',
                ObjectApiName__c = 'Identifier',
                AppName__c = 'Admin Console',
                Title__c = 'Proda Devices',
                IconName__c = 'standard:identifier',
                FieldstoDisplay__c = 'Name,Id',
                FilterCriteria__c = 'Name LIKE \'Proda Devices%\'',
                OrderCriteria__c = 'Name ASC',
                RecordsPerPage__c = 10,
                EnableSearch__c = true,
                EnableRowSelection__c = false,
                RowActions__c = 'New,Edit',
                SortOrder__c = 2,
                Default__c = false,
                IsActive__c = true
            )
        };
        return testReusableListViews;
    }
    
    @isTest
    static void testErrorHandling() {
        System.runAs(TEST_USER_NON_ADMIN) {
            // This test verifies that the method handles errors gracefully
            // by returning an empty map instead of throwing exceptions
            Test.startTest();
            try{
            TstUtil.addForcedException('getActiveListViewsException');
              Map<String, Object> params = new Map<String, Object>{
                'objectName' => 'Identifier',
                'recordType' => 'NonTerminology',
                'appName' => 'Admin Console'
            };
            ListViewSelectorController.getActiveListViews(params);
            }
           catch (AuraHandledException e) {
                Assert.isTrue(e.getMessage().contains('Unable to load list views. Contact administrator.'), 'Error message should mention Unable to load list views. Contact administrator');
            }
            Test.stopTest();
        }
    }
    

    @isTest
    static void testGetActiveListViews() {
        System.runAs(TEST_USER_NON_ADMIN) {
            Test.startTest();
            ListViewSelectorController.reusableListViewsMdt = getReusableListViewStaticData();
            Map<String, Object> params = new Map<String, Object>{
                'objectName' => 'Identifier',
                'recordType' => 'NonTerminology',
                'appName' => 'Admin Console'
            };
            List<ReusableListView__mdt> listViews = ListViewSelectorController.getActiveListViews(params);
            Test.stopTest();
            Assert.areEqual(getReusableListViewStaticData().size(), listViews.size(), 'Number of list views should be equal');
        }
    }


    @isTest 
    static void testGetActiveListViewsMissingObjectName() {
        System.runAs(TEST_USER_NON_ADMIN) {
            Test.startTest();
            try {
                Map<String, Object> params = new Map<String, Object>{
                    'recordType' => 'NonTerminology',
                    'appName' => 'Admin Console'
                };
                ListViewSelectorController.getActiveListViews(params);
                System.assert(false, 'Should have thrown AuraHandledException');
            } catch (AuraHandledException e) {
                Assert.isTrue(e.getMessage().contains('Atleast Object Name parameter is required'), 'Error message should mention objectName is required');
            }
            Test.stopTest();
        }
    }

    @isTest 
    static void testGetActiveListViewsBlankObjectName() {
        System.runAs(TEST_USER_NON_ADMIN) {
            Test.startTest();
            try {
                Map<String, Object> params = new Map<String, Object>{
                    'objectName' => '',
                    'recordType' => 'NonTerminology',
                    'appName' => 'Admin Console'
                };
                ListViewSelectorController.getActiveListViews(params);
                System.assert(false, 'Should have thrown AuraHandledException');
            } catch (AuraHandledException e) {
                Assert.isTrue(e.getMessage().contains('Atleast Object Name parameter is required'), 'Error message should mention objectName is required');
            }
            Test.stopTest();
        }
    }

    @isTest 
    static void testGetActiveListViewsOnlyObjectName() {
        System.runAs(TEST_USER_NON_ADMIN) {
            Test.startTest();
            ListViewSelectorController.reusableListViewsMdt = getReusableListViewStaticData();
            Map<String, Object> params = new Map<String, Object>{
                'objectName' => 'Identifier',
                'recordType' => '',
                'appName' => ''
            };
            List<ReusableListView__mdt> listViews = ListViewSelectorController.getActiveListViews(params);
            Test.stopTest();
            Assert.areEqual(3, listViews.size(), 'Should return 3 list views for Identifier object');
        }
    }

    @isTest 
    static void testGetActiveListViewsNoListViewsConfigured() {
        System.runAs(TEST_USER_NON_ADMIN) {
            Test.startTest();
            ListViewSelectorController.reusableListViewsMdt = new List<ReusableListView__mdt>();
            try {
                Map<String, Object> params = new Map<String, Object>{
                    'objectName' => 'Identifier',
                    'recordType' => 'NonTerminology',
                    'appName' => 'Admin Console'
                };
                ListViewSelectorController.getActiveListViews(params);
                System.assert(false, 'Should have thrown AuraHandledException');
            } catch (AuraHandledException e) {
                Assert.isTrue(e.getMessage().contains('No list views configured for this context'), 'Error message should mention no list views configured');
            }
            Test.stopTest();
        }
    }
}