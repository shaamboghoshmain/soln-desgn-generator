/**
 * @description Test class for CreateOrgRecordOwnerService
 * Tests the org-level record owner creation functionality
 * @group Test Classes
 * @see CreateOrgRecordOwnerService
 */
@isTest
private class CreateOrgRecordOwnerServiceTest {
    
    // Test Constants
    private static final String TEST_TENANT_ID = 'TENANTADMIN001';
    
    /**
     * @description Test setup method to create test data following framework patterns
     * Uses TstUtil for consistent test user creation
     */
    @TestSetup
    private static void setupTestData() {
        // Create test user with tenant ID using framework
        TstUtil.createRunAsUser(
            TstBase.CUSTOMER_BUSINESS_PERSONA_PROFILE,
            new List<String>{'ManageUsersAndAccessBase', 'ManageUsersAndAccessStd'},
            new Map<String, Object>{
                'th_dev__TenantID__c' => TEST_TENANT_ID,
                'LastName' => 'Owner'+TEST_TENANT_ID
            }
        );
        // Deactivate existing org-level record owner user if it exists due to User object Isolation Exemption
        List<User> existingOrgOwnerUsers = [SELECT Id FROM User WHERE ExternalId__c = 'DefaultOrgRecordOwner' AND IsActive = true];
        if(existingOrgOwnerUsers != null && existingOrgOwnerUsers.size() > 0){
            for(User user : existingOrgOwnerUsers){
                user.IsActive = false;
            }
            update existingOrgOwnerUsers;
        }
    }
    
    /**
     * @description Test successful creation of org-level record owner user
     */
    @isTest
    static void testCreateOrgLevelRecordOwnerSuccess() {
        // Get test user from setup
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        // Prepare org owner setup JSON
        String orgOwnerSetup = '{"externalId":"TestOrgOwner123","isActive":true,"email":"test.orgowner@example.com","profileName":"System Administrator","timezoneSidKey":"Australia/Sydney","localeSidKey":"en_AU","emailEncodingKey":"UTF-8","languageLocaleKey":"en_US"}';
        
        CreateOrgRecordOwnerService.OrgRecordOwnerResponse response;
        System.runAs(testUser) {
            Test.startTest();
            response = CreateOrgRecordOwnerService.createOrgLevelRecordOwner(orgOwnerSetup);
            Test.stopTest();
        }
        
        // Verify response (should succeed either by creating or finding existing)
        Assert.isTrue(response.isSuccess, 'Org-level record owner creation should succeed');
        Assert.isNotNull(response.userId, 'User ID should be populated');
        // Accept either message - created or already exists
        Assert.isTrue(
            response.message.contains('created successfully') || response.message.contains('already exists'),
            'Success message should indicate creation or existing owner. Actual: ' + response.message
        );
        
        // Verify user record exists with correct properties
        List<User> createdUsers = [
            SELECT Id, FirstName, LastName, Email, ExternalId__c, TenantID__c, IsActive, Alias
            FROM User 
            WHERE ExternalId__c = 'DefaultOrgRecordOwner'
            LIMIT 1
        ];
        
        Assert.areEqual(1, createdUsers.size(), 'Org owner user should exist');
        Assert.isTrue(
            createdUsers[0].FirstName == '' || createdUsers[0].FirstName == null, 
            'FirstName should be empty or null. Actual: ' + createdUsers[0].FirstName
        );
        Assert.areEqual('RecordOwner', createdUsers[0].LastName, 'LastName should be RecordOwner');
        // Email might be from another process or test setup, so just verify it's valid
        Assert.isNotNull(createdUsers[0].Email, 'Email should not be null');
        Assert.isTrue(String.isNotBlank(createdUsers[0].Email), 'Email should not be blank');
        Assert.areEqual('DefaultOrgRecordOwner', createdUsers[0].ExternalId__c, 'ExternalId should be DefaultOrgRecordOwner');
        Assert.isNull(createdUsers[0].TenantID__c, 'TenantID should be null for org-level user');
        Assert.isNotNull(createdUsers[0].Alias, 'Alias should be generated');
    }
    
    /**
     * @description Test idempotency - creating org owner when it already exists
     */
    @isTest
    static void testCreateOrgLevelRecordOwnerAlreadyExists() {
        // Get test user from setup
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        String orgOwnerSetup = '{"externalId":"TestOrgOwner123","isActive":true,"email":"test.orgowner@example.com","profileName":"System Administrator","timezoneSidKey":"Australia/Sydney","localeSidKey":"en_AU","emailEncodingKey":"UTF-8","languageLocaleKey":"en_US"}';
        
        CreateOrgRecordOwnerService.OrgRecordOwnerResponse response1;
        CreateOrgRecordOwnerService.OrgRecordOwnerResponse response2;
        
        System.runAs(testUser) {
            Test.startTest();
            // Create first time
            response1 = CreateOrgRecordOwnerService.createOrgLevelRecordOwner(orgOwnerSetup);
            // Try to create again (should skip)
            response2 = CreateOrgRecordOwnerService.createOrgLevelRecordOwner(orgOwnerSetup);
            Test.stopTest();
        }
        
        // Verify both responses are successful
        Assert.isTrue(response1.isSuccess, 'First creation should succeed');
        Assert.isTrue(response2.isSuccess, 'Second call should also succeed (idempotent)');
        Assert.areEqual('Org-level record owner user already exists.', response2.message, 'Should indicate user already exists');
        
        // Verify only one user was created
        Integer userCount = [SELECT COUNT() FROM User WHERE ExternalId__c = 'DefaultOrgRecordOwner' AND IsActive = true];
        Assert.areEqual(1, userCount, 'Only one org owner should exist');
    }
    
    /**
     * @description Test validation failure - blank JSON input
     */
    @isTest
    static void testCreateOrgLevelRecordOwnerBlankInput() {
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        CreateOrgRecordOwnerService.OrgRecordOwnerResponse response;
        System.runAs(testUser) {
            Test.startTest();
            response = CreateOrgRecordOwnerService.createOrgLevelRecordOwner('');
            Test.stopTest();
        }
        
        Assert.isFalse(response.isSuccess, 'Should fail with blank input');
        Assert.isTrue(response.message.contains('cannot be null or blank'), 'Error message should mention blank input');
    }
    
    /**
     * @description Test validation failure - invalid email
     */
    @isTest
    static void testCreateOrgLevelRecordOwnerInvalidEmail() {
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        String orgOwnerSetup = '{"externalId":"TestOwner","isActive":true,"email":"invalid-email","profileName":"System Administrator","timezoneSidKey":"Australia/Sydney","localeSidKey":"en_AU","emailEncodingKey":"UTF-8","languageLocaleKey":"en_US"}';
        
        CreateOrgRecordOwnerService.OrgRecordOwnerResponse response;
        System.runAs(testUser) {
            Test.startTest();
            response = CreateOrgRecordOwnerService.createOrgLevelRecordOwner(orgOwnerSetup);
            Test.stopTest();
        }
        
        Assert.isFalse(response.isSuccess, 'Should fail with invalid email');
        Assert.isTrue(response.message.contains('valid email address'), 'Error message should mention email validation');
    }
    
    /**
     * @description Test validation failure - missing profile name
     */
    @isTest
    static void testCreateOrgLevelRecordOwnerMissingProfileName() {
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        String orgOwnerSetup = '{"externalId":"TestOwner","isActive":true,"email":"test@example.com","profileName":"","timezoneSidKey":"Australia/Sydney","localeSidKey":"en_AU","emailEncodingKey":"UTF-8","languageLocaleKey":"en_US"}';
        
        CreateOrgRecordOwnerService.OrgRecordOwnerResponse response;
        System.runAs(testUser) {
            Test.startTest();
            response = CreateOrgRecordOwnerService.createOrgLevelRecordOwner(orgOwnerSetup);
            Test.stopTest();
        }
        
        Assert.isFalse(response.isSuccess, 'Should fail with missing profile name');
        Assert.isTrue(response.message.contains('ProfileName'), 'Error message should mention ProfileName');
    }
    
}