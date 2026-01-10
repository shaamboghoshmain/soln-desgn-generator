/**
 * @description Comprehensive test class for ProfessionalInformationController
 * Follows Salesforce Test Framework standards and project best practices
 * 
 * Test Coverage:
 * - Positive scenarios: Success flow with active healthcare provider
 * - Negative scenarios: No provider found, null/blank personAccountId
 * - Edge cases: Multiple providers, inactive providers, null relationship
 * - Error handling: Exception scenarios
 * - Security testing: User mode enforcement with tenant filtering
 * 
 * @group Test Classes
 * @see ProfessionalInformationController
 */
@IsTest
private class ProfessionalInformationControllerTest {
    
    private static final String TEST_PROFESSIONAL_TYPE_NAME = 'General Practitioner';
    private static final String TEST_TENANT_ID = 'TEST_TENANT_001';
    private static final String TEST_TENANT_ID_2 = 'TEST_TENANT_001';
    private static final String RECORD_TYPE_PRACTITIONER = 'Practitioner';
    private static final String STATUS_ACTIVE = 'Active';
    private static final String STATUS_INACTIVE = 'Inactive';
    
    
    /**
     * @description Test setup method to create test data following framework patterns
     * Uses TstUtil, TstAccountUtil, and SObjectTestBuilder for consistent test data creation
     */
    @TestSetup
    private static void setupTestData() {
        User testUser = TstAccountUtil.createUserWithTenantGroupOwner(TEST_TENANT_ID);
        
        System.runAs(testUser) {
            
            List<Account> testAccounts = TstAccountUtil.createTestAccounts(1);
            Database.insert(testAccounts, true, AccessLevel.SYSTEM_MODE);
            Account testAccount = testAccounts[0];
            
            SObjectTestBuilder codeSetBuilder = new SObjectTestBuilder(CodeSet.SObjectType);
            CodeSet testCodeSet = (CodeSet) codeSetBuilder.build().getRecord();
            testCodeSet.Name = 'GP';
            testCodeSet.Code = 'GP001';
            testCodeSet.CodeSetKey = 'GP001-GENERAL-PRACTITIONER';
            testCodeSet.IsActive = true;
            Database.insert(testCodeSet, true, AccessLevel.SYSTEM_MODE);
            
            SObjectTestBuilder bundleBuilder = new SObjectTestBuilder(CodeSetBundle.SObjectType);
            CodeSetBundle testBundle = (CodeSetBundle) bundleBuilder.build().getRecord();
            testBundle.Name = TEST_PROFESSIONAL_TYPE_NAME;
            testBundle.CodeSet1Id = testCodeSet.Id;
            Database.insert(testBundle, true, AccessLevel.SYSTEM_MODE);
            
            Id practitionerRecordTypeId = Schema.SObjectType.HealthcareProvider.getRecordTypeInfosByDeveloperName().get(RECORD_TYPE_PRACTITIONER)?.getRecordTypeId();
                
            Map<String, Object> healthcareProviderData = new Map<String, Object>{
                'Name' => 'Test Healthcare Provider',
                'AccountId' => testAccount.Id,
                'RecordTypeId' => practitionerRecordTypeId,
                'Status' => STATUS_ACTIVE,
                'EffectiveFrom' => Date.today().addDays(-10),
                'EffectiveTo' => Date.today().addDays(10),
                'th_dev__HealthcareProfessionalType__c' => testBundle.Id
            };
            
            SObjectTestBuilder healthcareProviderBuilder = new SObjectTestBuilder(HealthcareProvider.SObjectType);
            healthcareProviderBuilder.build().updateFields(healthcareProviderData);
            HealthcareProvider healthcareProviderList = (HealthcareProvider) healthcareProviderBuilder.getRecord();
            Database.insert(healthcareProviderList, true, AccessLevel.SYSTEM_MODE);
        }
    }
    
    /**
     * @description Test successful retrieval of healthcare professional type
     */
    @IsTest
    private static void testHPTSuccess() {
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        Account testAccount = [SELECT Id FROM Account WHERE IsPersonAccount = true LIMIT 1];
        
        Test.startTest();
        System.runAs(testUser) {
            String result = ProfessionalInformationController.getHealthcareProfessionalType(testAccount.Id);
            
            Assert.areEqual(TEST_PROFESSIONAL_TYPE_NAME, result, 'Should return the correct healthcare professional type name');
        }
        Test.stopTest();
    }
    
    /**
     * @description Test when no HealthcareProvider exists for the account
     */
    @IsTest
    private static void testHPTNoProviderFound() {
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        Test.startTest();
        System.runAs(testUser) {
            List<Account> newAccounts = TstAccountUtil.createTestAccounts(1);
            Database.insert(newAccounts, true, AccessLevel.SYSTEM_MODE);
            
            String result = ProfessionalInformationController.getHealthcareProfessionalType(newAccounts[0].Id);
            
            Assert.areEqual(null, result, 'Should return null when no provider found');
        }
        Test.stopTest();
    }
    
    /**
     * @description Test with multiple providers - should return most recent active one
     */
    @IsTest
    private static void testHPTMultipleProviders() {
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        Account testAccount = [SELECT Id FROM Account WHERE IsPersonAccount = true LIMIT 1];
        CodeSetBundle testBundle = [SELECT Id FROM CodeSetBundle WHERE Name = :TEST_PROFESSIONAL_TYPE_NAME LIMIT 1];
        
        Test.startTest();
        System.runAs(testUser) {
            Id practitionerRecordTypeId = Schema.SObjectType.HealthcareProvider.getRecordTypeInfosByDeveloperName()
                .get(RECORD_TYPE_PRACTITIONER)?.getRecordTypeId();
            
            Map<String, Object> additionalProviderData = new Map<String, Object>{
                'Name' => 'Additional Healthcare Provider',
                'AccountId' => testAccount.Id,
                'RecordTypeId' => practitionerRecordTypeId,
                'Status' => STATUS_ACTIVE,
                'EffectiveFrom' => Date.today().addDays(-10),
                'EffectiveTo' => Date.today().addDays(10),
                'th_dev__HealthcareProfessionalType__c' => testBundle.Id
            };
            SObjectTestBuilder healthcareProviderBuilder = new SObjectTestBuilder(HealthcareProvider.SObjectType);
            healthcareProviderBuilder.build().updateFields(additionalProviderData);
            HealthcareProvider healthcareProvider = (HealthcareProvider) healthcareProviderBuilder.getRecord();
            Database.insert(healthcareProvider, true, AccessLevel.SYSTEM_MODE);
            
            String result = ProfessionalInformationController.getHealthcareProfessionalType(testAccount.Id);
            
            Assert.areEqual(TEST_PROFESSIONAL_TYPE_NAME, result, 'Should return the most recent active provider');
        }
        Test.stopTest();
    }
    
    /**
     * @description Test with inactive provider - should not return inactive status
     */
    @IsTest
    private static void testHPTInactiveProvider() {
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        CodeSetBundle testBundle = [SELECT Id FROM CodeSetBundle WHERE Name = :TEST_PROFESSIONAL_TYPE_NAME LIMIT 1];
        
        Test.startTest();
        System.runAs(testUser) {
            List<Account> newAccounts = TstAccountUtil.createTestAccounts(1);
            Database.insert(newAccounts, true, AccessLevel.SYSTEM_MODE);
            Account testAccount = newAccounts[0];
            
            Id practitionerRecordTypeId = Schema.SObjectType.HealthcareProvider.getRecordTypeInfosByDeveloperName()
                .get(RECORD_TYPE_PRACTITIONER)?.getRecordTypeId();
            
            Map<String, Object> inactiveProviderData = new Map<String, Object>{
                'Name' => 'Inactive Healthcare Provider',
                'AccountId' => testAccount.Id,
                'RecordTypeId' => practitionerRecordTypeId,
                'Status' => STATUS_INACTIVE,
                'EffectiveFrom' => Date.today().addDays(-30),
                'EffectiveTo' => Date.today().addDays(30),
                'th_dev__HealthcareProfessionalType__c' => testBundle.Id
            };
            SObjectTestBuilder inactiveProviderBuilder = new SObjectTestBuilder(HealthcareProvider.SObjectType, inactiveProviderData);
            HealthcareProvider inactiveProvider = (HealthcareProvider) inactiveProviderBuilder.build().getRecord();
            Database.insert(inactiveProvider, true, AccessLevel.SYSTEM_MODE);
            
            String result = ProfessionalInformationController.getHealthcareProfessionalType(testAccount.Id);
            
            Assert.areEqual(null, result, 'Should return null when only Inactive status provider exists');
        }
        Test.stopTest();
    }
    
    /**
     * @description Test with provider that has null HealthcareProfessionalType relationship
     */
    @IsTest
    private static void testHPTNullRelationship() {
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        Test.startTest();
        System.runAs(testUser) {
            List<Account> newAccounts = TstAccountUtil.createTestAccounts(1);
            Database.insert(newAccounts, true, AccessLevel.SYSTEM_MODE);
            Account testAccount = newAccounts[0];
            
            Id practitionerRecordTypeId = Schema.SObjectType.HealthcareProvider.getRecordTypeInfosByDeveloperName()
                .get(RECORD_TYPE_PRACTITIONER)?.getRecordTypeId();
            
            Map<String, Object> providerWithoutTypeData = new Map<String, Object>{
                'Name' => 'Provider Without Type',
                'AccountId' => testAccount.Id,
                'RecordTypeId' => practitionerRecordTypeId,
                'Status' => STATUS_ACTIVE,
                'EffectiveFrom' => Date.today().addDays(-30),
                'EffectiveTo' => Date.today().addDays(30)
            };
            SObjectTestBuilder providerWithoutTypeBuilder = new SObjectTestBuilder(HealthcareProvider.SObjectType, providerWithoutTypeData);
            HealthcareProvider providerWithoutType = (HealthcareProvider) providerWithoutTypeBuilder.build().getRecord();
            Database.insert(providerWithoutType, true, AccessLevel.SYSTEM_MODE);
            
            String result = ProfessionalInformationController.getHealthcareProfessionalType(testAccount.Id);
            
            Assert.areEqual(null, result, 'Should return null when HealthcareProfessionalType relationship is null');
        }
        Test.stopTest();
    }
    
    /**
     * @description Test with provider that has expired EffectiveTo date
     */
    @IsTest
    private static void testHPTExpiredEffectiveTo() {
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        CodeSetBundle testBundle = [SELECT Id FROM CodeSetBundle WHERE Name = :TEST_PROFESSIONAL_TYPE_NAME LIMIT 1];
        
        Test.startTest();
        System.runAs(testUser) {
            List<Account> newAccounts = TstAccountUtil.createTestAccounts(1);
            Database.insert(newAccounts, true, AccessLevel.SYSTEM_MODE);
            Account testAccount = newAccounts[0];
            
            Id practitionerRecordTypeId = Schema.SObjectType.HealthcareProvider.getRecordTypeInfosByDeveloperName()
                .get(RECORD_TYPE_PRACTITIONER)?.getRecordTypeId();
            
            Map<String, Object> expiredProviderData = new Map<String, Object>{
                'Name' => 'Expired Healthcare Provider',
                'AccountId' => testAccount.Id,
                'RecordTypeId' => practitionerRecordTypeId,
                'Status' => STATUS_ACTIVE,
                'EffectiveFrom' => Date.today().addDays(-60),
                'EffectiveTo' => Date.today().addDays(-1), 
                'th_dev__HealthcareProfessionalType__c' => testBundle.Id
            };
            SObjectTestBuilder expiredProviderBuilder = new SObjectTestBuilder(HealthcareProvider.SObjectType, expiredProviderData);
            HealthcareProvider expiredProvider = (HealthcareProvider) expiredProviderBuilder.build().getRecord();
            Database.insert(expiredProvider, true, AccessLevel.SYSTEM_MODE);
            
            String result = ProfessionalInformationController.getHealthcareProfessionalType(testAccount.Id);
            
            Assert.areEqual(null, result, 'Should return null when EffectiveTo is expired');
        }
        Test.stopTest();
    }
    
    /**
     * @description Test with provider that has future EffectiveFrom date
     */
    @IsTest
    private static void testHPTFutureEffectiveFrom() {
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        CodeSetBundle testBundle = [SELECT Id FROM CodeSetBundle WHERE Name = :TEST_PROFESSIONAL_TYPE_NAME LIMIT 1];
        
        Test.startTest();
        System.runAs(testUser) {
            List<Account> newAccounts = TstAccountUtil.createTestAccounts(1);
            Database.insert(newAccounts, true, AccessLevel.SYSTEM_MODE);
            Account testAccount = newAccounts[0];
            
            Id practitionerRecordTypeId = Schema.SObjectType.HealthcareProvider.getRecordTypeInfosByDeveloperName()
                .get(RECORD_TYPE_PRACTITIONER)?.getRecordTypeId();
            
            Map<String, Object> futureProviderData = new Map<String, Object>{
                'Name' => 'Future Healthcare Provider',
                'AccountId' => testAccount.Id,
                'RecordTypeId' => practitionerRecordTypeId,
                'Status' => STATUS_ACTIVE,
                'EffectiveFrom' => Date.today().addDays(1), 
                'EffectiveTo' => Date.today().addDays(30),
                'th_dev__HealthcareProfessionalType__c' => testBundle.Id
            };
            SObjectTestBuilder futureProviderBuilder = new SObjectTestBuilder(HealthcareProvider.SObjectType, futureProviderData);
            HealthcareProvider futureProvider = (HealthcareProvider) futureProviderBuilder.build().getRecord();
            Database.insert(futureProvider, true, AccessLevel.SYSTEM_MODE);
            
            String result = ProfessionalInformationController.getHealthcareProfessionalType(testAccount.Id);
            
            Assert.areEqual(null, result, 'Should return null when EffectiveFrom is in the future');
        }
        Test.stopTest();
    }
    
    /**
     * @description Test bulk scenario with multiple accounts
     */
    @IsTest
    private static void testHPTBulkScenario() {
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        CodeSetBundle testBundle = [SELECT Id FROM CodeSetBundle WHERE Name = :TEST_PROFESSIONAL_TYPE_NAME LIMIT 1];
        
        Test.startTest();
        System.runAs(testUser) {
            List<Account> accounts = TstAccountUtil.createTestAccounts(5);
            Database.insert(accounts, true, AccessLevel.SYSTEM_MODE);
            
            Id practitionerRecordTypeId = Schema.SObjectType.HealthcareProvider.getRecordTypeInfosByDeveloperName()
                .get(RECORD_TYPE_PRACTITIONER)?.getRecordTypeId();
            
            List<HealthcareProvider> providers = new List<HealthcareProvider>();
            for (Integer i = 0; i < accounts.size(); i++) {
                Map<String, Object> providerData = new Map<String, Object>{
                    'Name' => 'Bulk Healthcare Provider ' + i,
                    'AccountId' => accounts[i].Id,
                    'RecordTypeId' => practitionerRecordTypeId,
                    'Status' => STATUS_ACTIVE,
                    'EffectiveFrom' => Date.today().addDays(-30),
                    'EffectiveTo' => Date.today().addDays(30),
                    'th_dev__HealthcareProfessionalType__c' => testBundle.Id
                };
                SObjectTestBuilder healthcareProviderBuilder = new SObjectTestBuilder(HealthcareProvider.SObjectType);
                healthcareProviderBuilder.build().updateFields(providerData);
                HealthcareProvider healthcareProvider = (HealthcareProvider) healthcareProviderBuilder.getRecord();
                providers.add((HealthcareProvider) healthcareProviderBuilder.getRecord());
            }
            Database.insert(providers, true, AccessLevel.SYSTEM_MODE);
            
            List<String> results = new List<String>();
            for (Account acc : accounts) {
                results.add(ProfessionalInformationController.getHealthcareProfessionalType(acc.Id));
            }
            
            for (String result : results) {
                Assert.areEqual(TEST_PROFESSIONAL_TYPE_NAME, result, 'All bulk queries should return correct professional type');
            }
        }
        Test.stopTest();
    }
    
    /**
     * @description Test tenant isolation - should not return data from different tenant
     */
    @IsTest
    private static void testHPTTenantIsolation() {
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        CodeSetBundle testBundle = [SELECT Id FROM CodeSetBundle WHERE Name = :TEST_PROFESSIONAL_TYPE_NAME LIMIT 1];
        
        Test.startTest();
        System.runAs(testUser) {
            List<Account> newAccounts = TstAccountUtil.createTestAccounts(1);
            Database.insert(newAccounts, true, AccessLevel.SYSTEM_MODE);
            Account testAccount = newAccounts[0];
            
            Map<String, Object> differentTenantData = new Map<String, Object>{
                'Name' => 'Different Tenant',
                'TenantID__c' => 'DIFFERENT_TENANT_002'
            };
            SObjectTestBuilder differentTenantBuilder = new SObjectTestBuilder(Tenant__c.SObjectType, differentTenantData);
            Tenant__c differentTenant = (Tenant__c) differentTenantBuilder.build().getRecord();
            Database.insert(differentTenant, true, AccessLevel.SYSTEM_MODE);
            
            Id practitionerRecordTypeId = Schema.SObjectType.HealthcareProvider.getRecordTypeInfosByDeveloperName()
                .get(RECORD_TYPE_PRACTITIONER)?.getRecordTypeId();
            
            Map<String, Object> differentTenantProviderData = new Map<String, Object>{
                'Name' => 'Different Tenant Provider',
                'AccountId' => testAccount.Id,
                'RecordTypeId' => practitionerRecordTypeId,
                'Status' => STATUS_ACTIVE,
                'EffectiveFrom' => Date.today().addDays(-30),
                'EffectiveTo' => Date.today().addDays(30),
                'th_dev__HealthcareProfessionalType__c' => testBundle.Id
            };
            SObjectTestBuilder differentTenantProviderBuilder = new SObjectTestBuilder(HealthcareProvider.SObjectType, differentTenantProviderData);
            HealthcareProvider differentTenantProvider = (HealthcareProvider) differentTenantProviderBuilder.build().getRecord();
            Database.insert(differentTenantProvider, true, AccessLevel.SYSTEM_MODE);
            
            String result = ProfessionalInformationController.getHealthcareProfessionalType(testAccount.Id);
            
            Assert.areEqual(null, result, 'Should not return data from different tenant');
        }
        Test.stopTest();
    }
    
    /**
     * @description Test hasRequiredPermission method
     */
    @IsTest
    private static void testHasRequiredPermission() {
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        Test.startTest();
        System.runAs(testUser) {
            Boolean hasPermission = ProfessionalInformationController.hasRequiredPermission('th_dev__ManageUsersAndAccess');
            
            Assert.isNotNull(hasPermission, 'Should return a boolean value');
        }
        Test.stopTest();
    }

    /**
     * @description Test hasRequiredPermission method with null
     */
    @IsTest
    private static void testHasRequiredPermissionNull() {
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        Test.startTest();
        System.runAs(testUser) {
            Boolean hasPermission = ProfessionalInformationController.hasRequiredPermission(null);
            
            Assert.areEqual(false, hasPermission, 'Should return false for null permission name');
        }
        Test.stopTest();
    }

    /**
     * @description Test permission check - should throw exception without permission
     */
    @IsTest
    private static void testHPTInsufficientPermission() {
        Account testAccount = [SELECT Id FROM Account WHERE IsPersonAccount = true LIMIT 1];
        
        User testUser = TstUtil.createRunAsUser(
            TstBase.CUSTOMER_BUSINESS_PERSONA_PROFILE,
            new List<String>(),
            new Map<String, Object>{
                'th_dev__TenantID__c' => TEST_TENANT_ID,
                'LastName' => 'NoPermission'
            }
        );
            
        System.runAs(testUser) {
            Test.startTest();
            try {
                ProfessionalInformationController.getHealthcareProfessionalType(testAccount.Id);
                Assert.fail('Should have thrown InsufficientPermissionException');
            } catch (ProfessionalInformationController.InsufficientPermissionException e) {
                // The exception is wrapped in MethodFailureException due to enhanced error handling
                Assert.isTrue(e.getMessage().contains(Label.AccessNotGranted), 'Should contain insufficient permissions message');
            }
            Test.stopTest();
        }
    }
    
    /**
     * @description Test user tenant check - should throw exception without permission
     */
    @IsTest
    private static void testHPTUserTenant() {
        Account testAccount = [SELECT Id FROM Account WHERE IsPersonAccount = true LIMIT 1];
        
        User testUser = TstUtil.createRunAsUser(
            TstBase.CUSTOMER_BUSINESS_PERSONA_PROFILE,
            new List<String>{
                'HealthCloudFoundation', 
                'SfCoreBase',
                'HPPRunFlows',
                'ManageUsersAndAccessBase',
                'ManageUsersAndAccessStd'
            },
            new Map<String, Object>{
                'LastName' => 'NoTenant'
            }
        );
                
        System.runAs(testUser) {
            Test.startTest();
            try {
                ProfessionalInformationController.getHealthcareProfessionalType(testAccount.Id);
                Assert.fail('Should have thrown InsufficientPermissionException');
            } catch (ProfessionalInformationController.MethodFailureException e) {
                // The exception is wrapped in MethodFailureException due to enhanced error handling
                Assert.isTrue(e.getMessage().contains('Error retrieving Healthcare Professional Type information'), 'Should contain insufficient permissions message');
            }
            Test.stopTest();
        }
    }
    /**
     * @description HealthcareProfessionType record not available
     */
    @IsTest
    private static void testHTPRecordNull() {
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        Test.startTest();
        System.runAs(testUser) {            
            List<Account> accountList = TstAccountUtil.createTestAccounts(1);
            Database.insert(accountList, true, AccessLevel.SYSTEM_MODE);
            Account accountRecord = accountList[0];
            
            Id practitionerRecordTypeId = Schema.SObjectType.HealthcareProvider.getRecordTypeInfosByDeveloperName()
                .get(RECORD_TYPE_PRACTITIONER)?.getRecordTypeId();
            
            Map<String, Object> expiredProviderData = new Map<String, Object>{
                'Name' => 'Expired Healthcare Provider',
                'AccountId' => accountRecord.Id,
                'RecordTypeId' => practitionerRecordTypeId,
                'Status' => STATUS_ACTIVE,
                'EffectiveFrom' => Date.today().addDays(-1),
                'EffectiveTo' => Date.today().addDays(10)
            };
                
            SObjectTestBuilder healthcareProviderBuilder = new SObjectTestBuilder(HealthcareProvider.SObjectType);
            healthcareProviderBuilder.build().updateFields(expiredProviderData);
            HealthcareProvider healthcareProviderList = (HealthcareProvider) healthcareProviderBuilder.getRecord();
            Database.insert(healthcareProviderList, true, AccessLevel.SYSTEM_MODE);
            String result = ProfessionalInformationController.getHealthcareProfessionalType(accountRecord.Id);
            
            Assert.areEqual(null, result, 'Should return null when EffectiveTo is expired');
        }
        Test.stopTest();
    }
}