/**
 * @description: Test class for ReusableRelatedListController
 * Tests the query creation by passing valid and invalid parameters
 * @see ReusableRelatedListController
 */
@IsTest
public class ReusableRelatedListControllerTest {

    private static final String TEST_TENANT_ID = 'TESTTENANT001';

    @TestSetup
    static void setup() {

        User testUser = TstAccountUtil.createUserWithTenantGroupOwner(TEST_TENANT_ID);

        // Get Org Record Type
        Id orgRecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Organisation').getRecordTypeId();
        System.runAs(testUser) {
        Account acc = new Account(Name = 'Test Account', RecordTypeId = orgRecordTypeId);
        insert acc;

        Map<String, Object> contactData = new Map<String, Object>{
            'LastName' => 'Contact',
            'accountId' => acc.Id,
            'Email' => 'test@test.com'
        };
        SObjectTestBuilder contactBuilder = new SObjectTestBuilder(Contact.SObjectType, contactData);
        contactBuilder.build();
        List<Contact> contacts = (List<Contact>) contactBuilder.buildList('LastName', 20);
        insert contacts;
        }
    }

    @IsTest
    static void testBasicQuery() {
        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        System.runAs(testUser) {
        Account acc = [SELECT Id FROM Account LIMIT 1];

        Test.startTest();
        List<SObject> results = ReusableRelatedListController.getRelatedRecords(
            acc.Id,
            'Contact',
            'AccountId',
            'LastName, Email',
            'LastName',
            'ASC',            
            null
        );
        Test.stopTest();

        System.assertNotEquals(0, results.size(), 'Should return related contacts');
        System.assert(results.size() <= 20, 'Should honor maxRecords limit');
        }
    }


    @IsTest
    static void testInvalidInputs() {

        User testUser = [SELECT Id FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        System.runAs(testUser) {
        Account acc = [SELECT Id FROM Account LIMIT 1];

        // Missing fields → should return empty
        List<SObject> results = ReusableRelatedListController.getRelatedRecords(
            acc.Id,
            'Contact',
            'AccountId',
            null,
            null,
            null,            
            null
        );
        System.assertEquals(0, results.size(), 'Invalid inputs should return empty list');
        }
    }
}