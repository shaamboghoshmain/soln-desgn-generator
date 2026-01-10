/**
 * @description Utility class for creating test Account records in test classes
 * Provides reusable methods for test data creation following Salesforce Test Framework standards
 * @group Test Utilities
 * @author Generated using Salesforce Apex Test Framework
 * @date 2025
 * @version 1.0
 */
@isTest
@namespaceAccessible
public without sharing class TstAccountUtil {
    
    /**
     * @description Creates a list of test person accounts for testing purposes
     * @param numberOfAccounts The number of person accounts to create
     * @return List<Account> List of person account records ready for insertion
     */
    @namespaceAccessible
    public static List<Account> createTestAccounts(Integer numberOfAccounts){

        Map<String, Object> accountData = new Map<String, Object>{
            'PersonAccount' => true,
            'RecordTypeId' => Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('PersonAccount').getRecordTypeId()
        };

        SObjectTestBuilder accountBuilder = new SObjectTestBuilder(Account.SObjectType, accountData);
        accountBuilder.build();
        List<Account> personAccountList = (List<Account>) accountBuilder.buildList('FirstName', numberOfAccounts);
        integer i = 0;
        for(Account acc : personAccountList){                
            acc.PersonEmail = 'testinfo'+i+'@test.com.invalid';
            i++;
        }
        return personAccountList;

    }
    
    /**
     * @description Creates a list of Organisation Account records for testing purposes
     * @param numberOfAccounts The number of organisation accounts to create
     * @return List<Account> List of organisation account records ready for insertion
     */
    @namespaceAccessible
    public static List<Account> createTestOrganisationAccounts(Integer numberOfAccounts){
        Map<String, Object> accountData = new Map<String, Object>{
            'RecordTypeId' => Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Organisation').getRecordTypeId()
        };

        SObjectTestBuilder accountBuilder = new SObjectTestBuilder(Account.SObjectType, accountData);
        accountBuilder.build();
        List<Account> orgAccountList = (List<Account>) accountBuilder.buildList('Name', numberOfAccounts);
        
        return orgAccountList;
    }
    
    // Helper method to get test accounts
    @namespaceAccessible
    public static List<Account> getTestAccounts() {
        return [SELECT Id, FirstName, LastName, Name, OwnerId, TenantID__c, IsPersonAccount, RecordTypeId FROM Account WITH SYSTEM_MODE ORDER BY LastName];
    }

    /**
     * @description Creates a user with tenant, group, and owner record
     * @param tenantId The tenant ID
     * @return The user
     */
    @namespaceAccessible
    public static User createUserWithTenantGroupOwner(String tenantId){

        User orgLevelOwner = TstAccountUtil.createOrgLevelRecordOwner();

        User testUser = createUserWithRequiredPermissions(tenantId, 'TestUserRecord');

        Group publicGroup = TstBase.createRegularPublicGroup('TenantTestGroup', 'Test group');

        addUserToGroup(testUser.Id, publicGroup.Id);
        addUserToGroup(orgLevelOwner.Id, publicGroup.Id);

        System.runAs(testUser) {

            //Creating the Tenant Record and Owner Record User
            Map<String, Object> tenantData = new Map<String, Object>{
                'Name' => 'TestTenant',
                'TenantID__c' => tenantId
            };
            SObjectTestBuilder tenantBuilder = new SObjectTestBuilder(Tenant__c.SObjectType, tenantData);
            Tenant__c tenant = (Tenant__c) tenantBuilder.build().getRecord();
            insert tenant;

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
        }
        return testUser;
    }

    /**
     * @description Creates a user with required permissions
     * @param tenantId The tenant ID
     * @param lastName The last name of the user
     * @param isOwnerUser Whether the user is an owner user
     * @return The user
     */
    @namespaceAccessible
    public static User createUserWithRequiredPermissions(String tenantId, String lastName){

        List<String> permissionSetsName = new List<String>();

        permissionSetsName.add('HealthCloudFoundation');
        permissionSetsName.add('SfCoreBase');
        permissionSetsName.add('HPPRunFlows');
        permissionSetsName.add('ManageUsersAndAccessBase');
        permissionSetsName.add('ManageUsersAndAccessStd');

        User testUser = TstUtil.createRunAsUser(
            TstBase.CUSTOMER_BUSINESS_PERSONA_PROFILE,
            permissionSetsName,
            new Map<String, Object>{
                'th_dev__TenantID__c' => tenantId,
                'LastName' => lastName,
                'IsActive' => true
            });
        return testUser;
    }
    /**
     * @description Creates an org-level record owner user (not tenant-specific)
     * This method creates the single org-level owner that replaces tenant-specific owners
     * @return The org-level owner user with ExternalId__c = 'DefaultOrgRecordOwner'
     */
    @namespaceAccessible
    public static User createOrgLevelRecordOwner(){
        List<User> existingOrgOwnerUsers = [SELECT Id FROM User WHERE ExternalId__c = 'DefaultOrgRecordOwner' AND LastName = 'RecordOwner' AND IsActive = true LIMIT 1];
        if(existingOrgOwnerUsers != null && existingOrgOwnerUsers.size() > 0){
            return existingOrgOwnerUsers[0];
        }
        Map<String,Object> orgOwnerUserCustomData = new Map<String,Object>{
            'LastName' => 'RecordOwner',
            'th_dev__TenantID__c' => null,  // Org-level owner has no tenant
            'th_dev__ExternalId__c' => 'DefaultOrgRecordOwner',
            'IsActive' => true
        };

        User orgOwnerUser = TstUtil.createRunAsUser(
            TstBase.CUSTOMER_BUSINESS_PERSONA_PROFILE, 
            new List<String>{'RecordOwnerBase','SfCoreBase','RecordOwnerStd','HealthCloudFoundation'}, 
            orgOwnerUserCustomData
        );
        
        return orgOwnerUser;
    }

    /**
    * @description Creates test HealthcareProvider records
    * @param accountId The account ID to associate with
    * @param numberOfProviders Number of providers to create
    * @return List of HealthcareProvider records
    */
    @namespaceAccessible
    public static List<HealthcareProvider> createTestHealthcareProviders(Id accountId, Integer numberOfProviders) {

       Id providerRecordTypeId = Schema.SObjectType.HealthcareProvider.getRecordTypeInfosByDeveloperName().get('Organisation').getRecordTypeId();

       if(providerRecordTypeId == null){
        providerRecordTypeId = Schema.SObjectType.HealthcareProvider.getRecordTypeInfosByDeveloperName().get('Practitioner').getRecordTypeId();
       }

       Map<String, Object> healthcareProviderData = new Map<String, Object>{
        'AccountId' => accountId,
        'RecordTypeId' => providerRecordTypeId
       };
       
       SObjectTestBuilder healthcareProviderBuilder = new SObjectTestBuilder(HealthcareProvider.SObjectType, healthcareProviderData);
       healthcareProviderBuilder.build();
       List<HealthcareProvider> healthcareProviderList = (List<HealthcareProvider>) healthcareProviderBuilder.buildList('Name', numberOfProviders);
       return healthcareProviderList;

    }

    /**
    * @description Creates test HealthcarePractitionerFacility records
    * @param accountId The account ID to associate with
    * @param numberOfPractitionFacility Number of HealthcarePractitionerFacility  to create
    * @param providerId the Healthcare Provider Id to associate with
    * @return List of HealthcareProvider records
    */
    @namespaceAccessible
    public static List<HealthcarePractitionerFacility> createTestHealthcarePractitionerFacility(Id accountId, Integer numberOfPractitionerFacility, Id providerId, Id facilityId){
        
        Map<String,Object> healthcarePractitionerFacilityData = new Map<String,Object>{
            'AccountId' => accountId,
            'HealthcareProviderId' => providerId,
            'HealthcareFacilityId' => facilityId
        };
	    SObjectTestBuilder healthcarePractitionerFacilityBuilder = new SObjectTestBuilder(HealthcarePractitionerFacility.SObjectType, healthcarePractitionerFacilityData);
        healthcarePractitionerFacilityBuilder.build();
        List<HealthcarePractitionerFacility> healthcarePractitionerFacilityList = (List<HealthcarePractitionerFacility>) healthcarePractitionerFacilityBuilder.buildList('Name', numberOfPractitionerFacility);
        return healthcarePractitionerFacilityList;
        
    }

    /**
    * @description Creates a HealthcarePractitionerFacility record using test framework with flexible data map
    * @param hpfData Map containing field values for the HealthcarePractitionerFacility record
    * @return HealthcarePractitionerFacility The created record (not inserted)
    */
    @namespaceAccessible
    public static HealthcarePractitionerFacility createHealthcarePractitionerFacilityWithMap(Map<String, Object> hpfData) {
        SObjectTestBuilder hpfBuilder = new SObjectTestBuilder(HealthcarePractitionerFacility.SObjectType, hpfData);
        HealthcarePractitionerFacility hpfRecord = (HealthcarePractitionerFacility) hpfBuilder.build().getRecord();
        insert hpfRecord;
        return hpfRecord;
    } 

    /**
    * @description Creates test HealthcareFacility records
    * @param accountId The account ID to associate with
    * @param facilityName The name for the healthcare facility
    * @param numberOfFacilities Number of HealthcareFacility records to create
    * @return List of HealthcareFacility records
    */
    @namespaceAccessible
    public static List<HealthcareFacility> createTestHealthcareFacilities(Id accountId, String facilityName, Integer numberOfFacilities) {
        
        Map<String, Object> healthcareFacilityData = new Map<String, Object>{
            'AccountId' => accountId,
            'Name' => facilityName
        };
        SObjectTestBuilder healthcareFacilityBuilder = new SObjectTestBuilder(HealthcareFacility.SObjectType, healthcareFacilityData);
        healthcareFacilityBuilder.build();
        List<HealthcareFacility> healthcareFacilityList = (List<HealthcareFacility>) healthcareFacilityBuilder.buildList('Name', numberOfFacilities);
        return healthcareFacilityList;
        
    }

    /**
     * @description Gets a tenant record
     * @param tenantId The tenant ID
     * @return The tenant record
     */
    @namespaceAccessible
    public static Tenant__c getTenantRecord(String tenantId){
        return [SELECT Id FROM Tenant__c WHERE TenantID__c = :tenantId LIMIT 1];
    }

    /**
     * @description Gets a feature record
     * @param featureApiName The feature API name
     * @param tenantId The tenant ID
     * @return The feature record
     */
    @namespaceAccessible
    public static Feature__c getFeatureRecord(String featureApiName, String tenantId){
        return [SELECT Id, PublicGroupID__c FROM Feature__c WHERE FeatureAPIName__c = :featureApiName AND TenantID__c = :tenantId LIMIT 1];
    }

    /**
     * @description Adds a user to a public group
     * @param userId The ID of the user to add to the group
     * @param groupName The developer name of the group
     */
    @namespaceAccessible
    public static void addUserToGroup(Id userId, Id publicGroupId) {
        GroupMember groupMember = new GroupMember(
            GroupId = publicGroupId,
            UserOrGroupId = userId
        );
        insert groupMember;
    }

    /**
     * @description Assigns the SkipRecordAssignTenantId permission set to the user
     * @param userId The ID of the user to assign the permission set to
     */
    @namespaceAccessible
    public static void assignSkipRecordAssignTenantIdPermission(Id userId){
        PermissionSet ps = [SELECT Id,Name FROM PermissionSet WHERE Name = 'SkipRecordAssignTenantId' LIMIT 1];
        PermissionSetAssignment psa = new PermissionSetAssignment(
            PermissionSetId = ps.Id,
            AssigneeId = userId
        );
        insert psa;
    }

    /**
     * @description Shares a Tenant record with a public group
     * This method creates a manual share record without performing any SOQL queries
     * @param tenantId The Salesforce Id of the Tenant record to share
     * @param groupId The Id of the public group to share with
     * @return Database.SaveResult The result of the insert operation
     */
    @namespaceAccessible
    public static Database.SaveResult shareTenantWithGroup(Id tenantId, Id groupId) {
        // Create Tenant__Share record
        Tenant__Share tenantShare = new Tenant__Share(
            ParentId = tenantId,
            UserOrGroupId = groupId,
            AccessLevel = 'Read',
            RowCause = 'Manual'
        );
        
        // Insert using Database method
        Database.SaveResult result = Database.insert(tenantShare, false, AccessLevel.SYSTEM_MODE);
        
        return result;
    }
}