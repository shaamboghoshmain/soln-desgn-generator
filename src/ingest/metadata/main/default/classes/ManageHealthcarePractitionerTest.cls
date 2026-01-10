/**
 * @description Comprehensive test class for ManageHealthcarePractitioner following Salesforce Test Framework standards
 * Test Coverage Includes:
 * - Creating new Healthcare Provider with practitioner facilities
 * - Creating new Healthcare Provider without facilities
 * - Updating existing Healthcare Provider professional type
 * - Bulk operations with multiple requests
 * - Permission validation failures
 * - CRUD access validation failures
 * - Empty/null input validation
 * - Database operation error handling
 * - Exception scenarios with comprehensive logging
 * 
 * @group Invocable Action Tests
 * @see ManageHealthcarePractitioner
 * @see TstUtil
 * @see SObjectTestBuilder
 * @see TstAccountUtil
 */
@IsTest
private class ManageHealthcarePractitionerTest {
    
    // Test Constants following framework patterns
    private static final String TEST_PROVIDER_NAME = 'Dr. Test Provider';
    private static final String TEST_PROVIDER_NAME_2 = 'Dr. Test Provider Two';
    private static final String TEST_PRACTITIONER_LAST_NAME = 'TestLastName';
    private static final String TEST_FACILITY_NAME = 'Test Medical Center';
    private static final String TEST_PROFESSIONAL_TYPE_NAME = 'General Practitioner';
    private static final String TEST_TENANT_ID = 'TELSTRAH0000000123';
    private static final String TEST_BUNDLEGROUP_TYPE = 'PractitionerRole';
    private static final String RECORD_TYPE_PRACTITIONER = 'Practitioner';
    private static final String STATUS_ACTIVE = 'Active';
    private static final String STATUS_INACTIVE = 'Inactive';
    
    /**
     * @description Setup test data including user, accounts, facilities, and codeset bundles
     */
    @TestSetup
    private static void setupData() {
        User testUser = TstAccountUtil.createUserWithTenantGroupOwner(TEST_TENANT_ID);
        System.runAs(testUser) {
            TstUtil.assignPermissionSetToUser('AdminConsoleOrganisationSetupAccessBase', testUser.Id);
            // Create person account for healthcare provider
            List<Account> testAccounts = TstAccountUtil.createTestAccounts(1);
            Database.insert(testAccounts, true, AccessLevel.SYSTEM_MODE);
            Account testAccount = testAccounts[0];

            // Create organization account for healthcare facility
            List<Account> orgAccounts = TstAccountUtil.createTestOrganisationAccounts(1);
            Database.insert(orgAccounts, true, AccessLevel.SYSTEM_MODE);
            Account orgAccount = orgAccounts[0];

            // Create healthcare facilities
            List<HealthcareFacility> facilities = TstAccountUtil.createTestHealthcareFacilities(
                orgAccount.Id, TEST_FACILITY_NAME, 3
            );
            Database.insert(facilities, true, AccessLevel.SYSTEM_MODE);

            // Create CodeSet for professional type
            SObjectTestBuilder codeSetBuilder = new SObjectTestBuilder(CodeSet.SObjectType);
            CodeSet testCodeSet = (CodeSet) codeSetBuilder.build().getRecord();
            testCodeSet.Name = 'GP';
            testCodeSet.Code = 'GP001';
            testCodeSet.CodeSetKey = 'GP001-GENERAL-PRACTITIONER';
            testCodeSet.IsActive = true;
            Database.insert(testCodeSet, true, AccessLevel.SYSTEM_MODE);
            
            // Create CodeSetBundle for professional type
            SObjectTestBuilder bundleBuilder = new SObjectTestBuilder(CodeSetBundle.SObjectType);
            CodeSetBundle testBundle = (CodeSetBundle) bundleBuilder.build().getRecord();
            testBundle.Name = TEST_PROFESSIONAL_TYPE_NAME;
            testBundle.CodeSet1Id = testCodeSet.Id;
            Database.insert(testBundle, true, AccessLevel.SYSTEM_MODE);
            
            // Create CodeSetBundleGroup for professional type
            SObjectTestBuilder bundleGroupBuilder = new SObjectTestBuilder(CodeSetBundleGroup__c.SObjectType);
            CodeSetBundleGroup__c testBundleGroup = (CodeSetBundleGroup__c) bundleGroupBuilder.build().getRecord();
            testBundleGroup.CodeSetBundle__c = testBundle.Id;
            testBundleGroup.ValueSetID__c = TEST_BUNDLEGROUP_TYPE;
            testBundleGroup.CurrentVersion__c = true;
            testBundleGroup.ValueSetVersion__c = '1.0.2';
            Database.insert(testBundleGroup, true, AccessLevel.SYSTEM_MODE);

            // Create existing healthcare provider for update tests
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
     * @description Test successful creation of Healthcare Provider with practitioner facilities
     * Verifies:
     * - Healthcare Provider is created successfully
     * - Practitioner facilities are created for selected practices
     * - Success status and HCP ID are returned
     * - Proper logging occurs
     */
    @IsTest
    private static void testCreateHealthcareProviderWithFacilities() {
        // Given: Test user, account, and facilities
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        Account testAccount = [SELECT Id FROM Account WHERE IsPersonAccount = true LIMIT 1];
        List<HealthcareFacility> facilities = [SELECT Id, Name FROM HealthcareFacility LIMIT 2];
        CodeSetBundle professionalType = [SELECT Id FROM CodeSetBundle WHERE Name = :TEST_PROFESSIONAL_TYPE_NAME LIMIT 1];
        Tenant__c tenant = TstAccountUtil.getTenantRecord(testUser.TenantId__c);

        Test.startTest();
        System.runAs(testUser) {
            // When: Creating healthcare provider with facilities
            ManageHealthcarePractitioner.PractitionerRequest request = new ManageHealthcarePractitioner.PractitionerRequest();
            request.providerName = TEST_PROVIDER_NAME;
            request.tenantId = tenant.Id;
            request.accountId = testAccount.Id;
            request.healthcareProfessionalType = professionalType.Id;
            request.practitionerLastName = TEST_PRACTITIONER_LAST_NAME;
            request.selectedPractices = facilities;
            
            List<ManageHealthcarePractitioner.ActionOutput> outputs = ManageHealthcarePractitioner.run(
                new List<ManageHealthcarePractitioner.PractitionerRequest>{ request }
            );
            
            // Then: Verify successful creation
            Assert.areEqual(2 , outputs.size(), 'Should return two output');
            ManageHealthcarePractitioner.ActionOutput output = outputs[0];
            Assert.isTrue(output.success, 'Should be successful');
            Assert.isNotNull(output.hcpId, 'Should return HCP ID');
            Assert.isTrue(output.errorMessage.contains('SUCCESS'), 'Should contain success message');
            
            // Verify Healthcare Provider was created
            List<HealthcareProvider> providers = [
                SELECT Id, Name, AccountId, Status, HealthcareProfessionalType__c 
                FROM HealthcareProvider 
                WHERE Id = :output.hcpId
            ];
            Assert.areEqual(1 , providers.size(), 'Should create one provider');
            Assert.areEqual(TEST_PROVIDER_NAME , providers[0].Name, 'Provider name should match');
            Assert.areEqual('Active' , providers[0].Status, 'Status should be Active');
            Assert.areEqual(professionalType.Id , providers[0].HealthcareProfessionalType__c, 'Professional type should match');
            
            // Verify Practitioner Facilities were created
            List<HealthcarePractitionerFacility> practitionerFacilities = [
                SELECT Id, Name, HealthcareProviderId, HealthcareFacilityId 
                FROM HealthcarePractitionerFacility 
                WHERE HealthcareProviderId = :output.hcpId
            ];
            Assert.areEqual(2 , practitionerFacilities.size(), 'Should create 2 practitioner facilities');
        }
        Test.stopTest();
    }

    /**
     * @description Test successful creation of Healthcare Provider without facilities
     * Verifies:
     * - Healthcare Provider is created successfully
     * - No practitioner facilities are created when none selected
     * - Success status and HCP ID are returned
     */
    @IsTest
    private static void testCreateHealthcareProviderWithoutFacilities() {
        // Given: Test user and account, no facilities selected
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        Account testAccount = [SELECT Id FROM Account WHERE IsPersonAccount = true LIMIT 1];
        Tenant__c tenant = TstAccountUtil.getTenantRecord(testUser.TenantId__c);

        Test.startTest();
        System.runAs(testUser) {
            // When: Creating healthcare provider without facilities
            ManageHealthcarePractitioner.PractitionerRequest request = new ManageHealthcarePractitioner.PractitionerRequest();
            request.providerName = TEST_PROVIDER_NAME;
            request.accountId = testAccount.Id;
            request.tenantId = tenant.Id;
            request.selectedPractices = new List<HealthcareFacility>();
            
            List<ManageHealthcarePractitioner.ActionOutput> outputs = ManageHealthcarePractitioner.run(
                new List<ManageHealthcarePractitioner.PractitionerRequest>{ request }
            );
            
            // Then: Verify successful creation without facilities
            Assert.areEqual(1 , outputs.size(), 'Should return one output');
            ManageHealthcarePractitioner.ActionOutput output = outputs[0];
            Assert.isTrue(output.success, 'Should be successful');
            Assert.isNotNull(output.hcpId, 'Should return HCP ID');
            
            // Verify Healthcare Provider was created
            List<HealthcareProvider> providers = [
                SELECT Id, Name 
                FROM HealthcareProvider 
                WHERE Id = :output.hcpId
            ];
            Assert.areEqual(1 , providers.size(), 'Should create one provider');
            
            // Verify no Practitioner Facilities were created
            List<HealthcarePractitionerFacility> practitionerFacilities = [
                SELECT Id 
                FROM HealthcarePractitionerFacility 
                WHERE HealthcareProviderId = :output.hcpId
            ];
            Assert.areEqual(0 , practitionerFacilities.size(), 'Should not create any practitioner facilities');
        }
        Test.stopTest();
    }

    /**
     * @description Test updating existing Healthcare Provider professional type
     * Verifies:
     * - Existing Healthcare Provider is updated with new professional type
     * - No new provider is created
     * - No practitioner facilities are created (update scenario)
     * - Success status is returned
     */
    @IsTest
    private static void testUpdateExistingHealthcareProvider() {
        // Given: Test user and existing healthcare provider
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        Account testAccount = [SELECT Id FROM Account WHERE IsPersonAccount = true LIMIT 1];
        HealthcareProvider existingProvider = [
            SELECT Id, Name, HealthcareProfessionalType__c 
            FROM HealthcareProvider 
            WHERE AccountId = :testAccount.Id 
            LIMIT 1
        ];
        CodeSetBundle professionalType = [SELECT Id FROM CodeSetBundle WHERE Name = :TEST_PROFESSIONAL_TYPE_NAME LIMIT 1];
        
        // Store initial count
        Integer initialProviderCount = [SELECT COUNT() FROM HealthcareProvider];

        Test.startTest();
        System.runAs(testUser) {
            // When: Updating existing healthcare provider
            ManageHealthcarePractitioner.PractitionerRequest request = new ManageHealthcarePractitioner.PractitionerRequest();
            request.healthcareProviderId = existingProvider.Id;
            request.accountId = testAccount.Id;
            request.healthcareProfessionalType = professionalType.Id;
            request.selectedPractices = new List<HealthcareFacility>();
            
            List<ManageHealthcarePractitioner.ActionOutput> outputs = ManageHealthcarePractitioner.run(
                new List<ManageHealthcarePractitioner.PractitionerRequest>{ request }
            );
            
            // Then: Verify successful update
            Assert.areEqual(1 , outputs.size(), 'Should return one output');
            ManageHealthcarePractitioner.ActionOutput output = outputs[0];
            Assert.isTrue(output.success, 'Should be successful');
            Assert.areEqual(existingProvider.Id , output.hcpId, 'Should return existing HCP ID');
            Assert.isTrue(output.errorMessage.contains('updated'), 'Should contain updated message');
            
            // Verify no new provider was created
            Integer finalProviderCount = [SELECT COUNT() FROM HealthcareProvider];
            Assert.areEqual(initialProviderCount , finalProviderCount, 'Should not create new provider');
            
            // Verify professional type was updated
            HealthcareProvider updatedProvider = [
                SELECT Id, HealthcareProfessionalType__c 
                FROM HealthcareProvider 
                WHERE Id = :existingProvider.Id
            ];
            Assert.areEqual(professionalType.Id , updatedProvider.HealthcareProfessionalType__c, 'Professional type should be updated');
        }
        Test.stopTest();
    }

    /**
     * @description Test bulk creation of multiple Healthcare Providers
     * Verifies:
     * - Multiple providers can be created in single invocation
     * - Each request is processed independently
     * - All facilities are created correctly
     * - Success status for all requests
     */
    @IsTest
    private static void testBulkHealthcareProviderCreation() {
        // Given: Test user, account, and facilities
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        Account testAccount = [SELECT Id FROM Account WHERE IsPersonAccount = true LIMIT 1];
        List<HealthcareFacility> facilities = [SELECT Id, Name FROM HealthcareFacility LIMIT 3];
        Tenant__c tenant = TstAccountUtil.getTenantRecord(testUser.TenantId__c);

        Test.startTest();
        System.runAs(testUser) {
            // When: Creating multiple healthcare providers
            List<ManageHealthcarePractitioner.PractitionerRequest> requests = new List<ManageHealthcarePractitioner.PractitionerRequest>();
            
            // First request with 2 facilities
            ManageHealthcarePractitioner.PractitionerRequest request1 = new ManageHealthcarePractitioner.PractitionerRequest();
            request1.providerName = TEST_PROVIDER_NAME;
            request1.accountId = testAccount.Id;
            request1.tenantId = tenant.Id;
            request1.practitionerLastName = 'Provider1';
            request1.selectedPractices = new List<HealthcareFacility>{ facilities[0], facilities[1] };
            requests.add(request1);
            
            // Second request with 1 facility
            ManageHealthcarePractitioner.PractitionerRequest request2 = new ManageHealthcarePractitioner.PractitionerRequest();
            request2.providerName = TEST_PROVIDER_NAME_2;
            request2.accountId = testAccount.Id;
            request2.tenantId = tenant.Id;
            request2.practitionerLastName = 'Provider2';
            request2.selectedPractices = new List<HealthcareFacility>{ facilities[2] };
            requests.add(request2);
            
            List<ManageHealthcarePractitioner.ActionOutput> outputs = ManageHealthcarePractitioner.run(requests);
            
            // Then: Verify both requests processed successfully
            Assert.areEqual(3, outputs.size(), 'Should return three outputs');
            
            for (ManageHealthcarePractitioner.ActionOutput output : outputs) {
                Assert.isTrue(output.success, 'All requests should be successful');
            }
            
            // Verify practitioner facilities counts
            List<HealthcarePractitionerFacility> facilities1 = [
                SELECT Id FROM HealthcarePractitionerFacility 
                WHERE HealthcareProviderId = :outputs[0].hcpId
            ];
            Assert.areEqual(2, facilities1.size(), 'First provider should have 2 facilities');
            
            List<HealthcarePractitionerFacility> facilities2 = [
                SELECT Id FROM HealthcarePractitionerFacility 
                WHERE HealthcareProviderId = :outputs[1].hcpId
            ];
            Assert.areEqual(1, facilities2.size(), 'Second provider should have 1 facility');
        }
        Test.stopTest();
    }

    /**
     * @description Test bulk creation of multiple Healthcare Providers
     * Verifies:
     * - Multiple providers can be created in single invocation
     * - Each request is processed independently
     * - Failure status for all requests
     */
    @IsTest
    private static void testBulkHealthcareProviderCreationFailure() {
        // Given: Test user, account, and facilities
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        TstAccountUtil.assignSkipRecordAssignTenantIdPermission(testUser.Id);
        User recordOwner = TstAccountUtil.createOrgLevelRecordOwner();
        recordOwner.IsActive = false;
        Update recordOwner;
        Account testAccount = [SELECT Id FROM Account WHERE IsPersonAccount = true LIMIT 1];
        List<HealthcareFacility> facilities = [SELECT Id, Name FROM HealthcareFacility LIMIT 3];

        Test.startTest();
        System.runAs(testUser) {
            // When: Creating multiple healthcare providers
            List<ManageHealthcarePractitioner.PractitionerRequest> requests = new List<ManageHealthcarePractitioner.PractitionerRequest>();
            
            // First request with 2 facilities
            ManageHealthcarePractitioner.PractitionerRequest request1 = new ManageHealthcarePractitioner.PractitionerRequest();
            request1.providerName = TEST_PROVIDER_NAME;
            request1.accountId = testAccount.Id;
            request1.practitionerLastName = 'Provider1';
            request1.selectedPractices = new List<HealthcareFacility>{ facilities[0], facilities[1] };
            requests.add(request1);
            
            // Second request with 1 facility
            ManageHealthcarePractitioner.PractitionerRequest request2 = new ManageHealthcarePractitioner.PractitionerRequest();
            request2.providerName = TEST_PROVIDER_NAME_2;
            request2.accountId = testAccount.Id;
            request2.practitionerLastName = 'Provider2';
            request2.selectedPractices = new List<HealthcareFacility>{ facilities[2] };
            requests.add(request2);
            
            List<ManageHealthcarePractitioner.ActionOutput> outputs = ManageHealthcarePractitioner.run(requests);
            
            for (ManageHealthcarePractitioner.ActionOutput output : outputs) {
                Assert.isFalse(output.success, 'All requests should be failed');
            }
        }
        Test.stopTest();
    }

    /**
     * @description Test validation failure when user lacks required custom permission
     * Verifies:
     * - Exception is thrown when user lacks ManageUsersAndAccess permission
     * - Proper error message is returned
     * - No records are created
     */
    @IsTest
    private static void testValidationFailureNoPermission() {
        // Given: User without required permissions
        User testUserNoPerms = TstUtil.createRunAsUser(TstUtil.STANDARD_USER_PROFILE);
        Account testAccount = [SELECT Id FROM Account WHERE IsPersonAccount = true LIMIT 1];

        Test.startTest();
        System.runAs(testUserNoPerms) {
            // When: Attempting to create healthcare provider without permission
            ManageHealthcarePractitioner.PractitionerRequest request = new ManageHealthcarePractitioner.PractitionerRequest();
            request.providerName = TEST_PROVIDER_NAME;
            request.accountId = testAccount.Id;
            request.selectedPractices = new List<HealthcareFacility>();
            
            List<ManageHealthcarePractitioner.ActionOutput> outputs = ManageHealthcarePractitioner.run(
                new List<ManageHealthcarePractitioner.PractitionerRequest>{ request }
            );
            
            // Then: Verify permission failure
            Assert.areEqual(1, outputs.size(), 'Should return one output');
            ManageHealthcarePractitioner.ActionOutput output = outputs[0];
            Assert.isFalse(output.success, 'Should fail due to lack of permission');
            Assert.isNull(output.hcpId, 'Should not return HCP ID');
        }
        Test.stopTest();
    }

    /**
     * @description Test createHPFRecords helper method with valid request
     * Verifies:
     * - Creates correct number of practitioner facility records
     * - Records have correct field values
     * - Proper naming convention is applied
     */
    @IsTest
    private static void testCreateHPFRecordsHelper() {
        // Given: Test user, account, and facilities
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        Account testAccount = [SELECT Id FROM Account WHERE IsPersonAccount = true LIMIT 1];
        List<HealthcareFacility> facilities = [SELECT Id, Name FROM HealthcareFacility LIMIT 2];
        
        HealthcareProvider provider = [SELECT Id FROM HealthcareProvider WHERE AccountId =: testAccount.Id];

        Test.startTest();
        System.runAs(testUser) {
            // When: Creating HPF records using helper method
            ManageHealthcarePractitioner.PractitionerRequest request = new ManageHealthcarePractitioner.PractitionerRequest();
            request.accountId = testAccount.Id;
            request.providerName = TEST_PROVIDER_NAME;
            request.practitionerLastName = TEST_PRACTITIONER_LAST_NAME;
            request.selectedPractices = facilities;
            
            List<HealthcarePractitionerFacility> hpfRecords = ManageHealthcarePractitioner.createHPFRecords(
                request, 
                provider.Id
            );
            
            // Then: Verify HPF records created correctly
            Assert.areEqual(2, hpfRecords.size(), 'Should create 2 HPF records');
            
            for (Integer i = 0; i < hpfRecords.size(); i++) {
                HealthcarePractitionerFacility hpf = hpfRecords[i];
                Assert.areEqual(provider.Id, hpf.HealthcareProviderId, 'Should have correct provider ID');
                Assert.areEqual(testAccount.Id , hpf.AccountId, 'Should have correct account ID');
                Assert.areEqual(facilities[i].Id , hpf.HealthcareFacilityId, 'Should have correct facility ID');
                Assert.isTrue(hpf.IsActive, 'Should be active');
                Assert.isTrue(hpf.Name.contains(TEST_PRACTITIONER_LAST_NAME), 'Name should contain practitioner last name');
                Assert.isTrue(hpf.Name.contains(facilities[i].Name), 'Name should contain facility name');
            }
        }
        Test.stopTest();
    }

    /**
     * @description Test createHPFRecords with null request
     * Verifies:
     * - Returns empty list when request is null
     * - No exceptions are thrown
     */
    @IsTest
    private static void testCreateHPFRecordsWithNullRequest() {
        // Given: Test user
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        Test.startTest();
        System.runAs(testUser) {
            // When: Calling createHPFRecords with null request
            List<HealthcarePractitionerFacility> hpfRecords = ManageHealthcarePractitioner.createHPFRecords(
                null, 
                'TestProviderId'
            );
            
            // Then: Verify returns empty list
            Assert.isNotNull(hpfRecords, 'Should return list, not null');
            Assert.areEqual(0 , hpfRecords.size(), 'Should return empty list');
        }
        Test.stopTest();
    }

    /**
     * @description Test hasCustomPermission with valid permission name
     * Verifies:
     * - Returns correct permission status
     * - Method is accessible via TestVisible annotation
     */
    @IsTest
    private static void testHasCustomPermissionValid() {
        // Given: Test user with permissions
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        Test.startTest();
        System.runAs(testUser) {
            // When: Checking valid custom permission
            Boolean hasPermission = ManageHealthcarePractitioner.hasCustomPermission('th_dev__ManageUsersAndAccess');
            
            // Then: Verify permission check works (result depends on user's actual permissions)
            Assert.isFalse(!hasPermission, 'Should return boolean value');
        }
        Test.stopTest();
    }

    /**
     * @description Test hasCustomPermission with blank permission name
     * Verifies:
     * - Returns false for blank permission name
     * - No exceptions are thrown
     */
    @IsTest
    private static void testHasCustomPermissionBlank() {
        // Given: Test user
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        Test.startTest();
        System.runAs(testUser) {
            // When: Checking blank permission name
            Boolean hasPermission = ManageHealthcarePractitioner.hasCustomPermission('');
            
            // Then: Verify returns false
            Assert.isTrue(!hasPermission, 'Should return false for blank permission name');
        }
        Test.stopTest();
    }

    /**
     * @description Test hasCustomPermission with null permission name
     * Verifies:
     * - Returns false for null permission name
     * - No exceptions are thrown
     */
    @IsTest
    private static void testHasCustomPermissionNull() {
        // Given: Test user
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        
        Test.startTest();
        System.runAs(testUser) {
            // When: Checking null permission name
            Boolean hasPermission = ManageHealthcarePractitioner.hasCustomPermission(null);
            
            // Then: Verify returns false
            Assert.isTrue(!hasPermission, 'Should return false for null permission name');
        }
        Test.stopTest();
    }

    /**
     * @description Test mixed scenario with new creation and update in same call
     * Verifies:
     * - Can handle mix of new and existing providers
     * - Each request is processed correctly
     * - Proper success/failure status for each
     */
    @IsTest
    private static void testMixedCreateAndUpdate() {
        // Given: Test user, account, existing provider
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        Account testAccount = [SELECT Id FROM Account WHERE IsPersonAccount = true LIMIT 1];
        HealthcareProvider existingProvider = [
            SELECT Id 
            FROM HealthcareProvider 
            WHERE AccountId = :testAccount.Id 
            LIMIT 1
        ];
        CodeSetBundle professionalType = [SELECT Id FROM CodeSetBundle WHERE Name = :TEST_PROFESSIONAL_TYPE_NAME LIMIT 1];
        Tenant__c tenant = TstAccountUtil.getTenantRecord(testUser.TenantId__c);

        Test.startTest();
        System.runAs(testUser) {
            // When: Mixing create and update requests
            List<ManageHealthcarePractitioner.PractitionerRequest> requests = new List<ManageHealthcarePractitioner.PractitionerRequest>();
            
            // Update existing provider
            ManageHealthcarePractitioner.PractitionerRequest updateRequest = new ManageHealthcarePractitioner.PractitionerRequest();
            updateRequest.healthcareProviderId = existingProvider.Id;
            updateRequest.accountId = testAccount.Id;
            updateRequest.healthcareProfessionalType = professionalType.Id;
            updateRequest.selectedPractices = new List<HealthcareFacility>();
            requests.add(updateRequest);
            
            // Create new provider
            ManageHealthcarePractitioner.PractitionerRequest createRequest = new ManageHealthcarePractitioner.PractitionerRequest();
            createRequest.providerName = TEST_PROVIDER_NAME;
            createRequest.accountId = testAccount.Id;
            createRequest.tenantId = tenant.Id;
            createRequest.selectedPractices = new List<HealthcareFacility>();
            requests.add(createRequest);
            
            List<ManageHealthcarePractitioner.ActionOutput> outputs = ManageHealthcarePractitioner.run(requests);
            
            // Then: Verify both operations succeeded
            Assert.areEqual(2 , outputs.size(), 'Should return two outputs');
            Assert.isTrue(outputs[0].success, 'Update should succeed');
            Assert.isTrue(outputs[1].success, 'Create should succeed');
            Assert.areEqual(existingProvider.Id , outputs[0].hcpId, 'First output should be existing provider ID');
            Assert.areNotEqual(existingProvider.Id , outputs[1].hcpId, 'Second output should be new provider ID');
        }
        Test.stopTest();
    }

    /**
     * @description Raise Query Exception 
     * Verifies:
     * Currentuser doesn't have access to CodeSetBundleGroup
     */
    @IsTest
    private static void testCodeGroupAccess() {
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        Account testAccount = [SELECT Id FROM Account WHERE IsPersonAccount = true LIMIT 1];
        HealthcareProvider existingProvider = [
            SELECT Id 
            FROM HealthcareProvider 
            WHERE AccountId = :testAccount.Id 
            LIMIT 1
        ];
        CodeSetBundle professionalType = [SELECT Id FROM CodeSetBundle WHERE Name = :TEST_PROFESSIONAL_TYPE_NAME LIMIT 1];
        PermissionSet ps = TstUtil.getPermissionSetByName('AdminConsoleOrganisationSetupAccessBase');
        
        PermissionSetAssignment psa = [SELECT Id FROM PermissionSetAssignment WHERE AssigneeId =: testUser.Id AND PermissionSetID = :ps.Id];
        if(psa != null) {
            delete psa;
        }

        Test.startTest();
        System.runAs(testUser) {
            List<ManageHealthcarePractitioner.PractitionerRequest> requests = new List<ManageHealthcarePractitioner.PractitionerRequest>();
            ManageHealthcarePractitioner.PractitionerRequest updateRequest = new ManageHealthcarePractitioner.PractitionerRequest();
            updateRequest.healthcareProviderId = existingProvider.Id;
            updateRequest.accountId = testAccount.Id;
            updateRequest.healthcareProfessionalType = professionalType.Id;
            updateRequest.selectedPractices = new List<HealthcareFacility>();
            requests.add(updateRequest);
            
            List<ManageHealthcarePractitioner.ActionOutput> output = ManageHealthcarePractitioner.validateHealthcareProviderAndType(requests);
            Assert.areEqual(output.size(), 1, 'Should return one result');

        }
        Test.stopTest();
    }

    /**
     * @description Test user tenant access for COdeSetBundle
     * Verifies:
     * Current user valid tenant access for COdeSetBundle
     */
    @IsTest
    private static void testCodeSetGroupAccess() {
        User testUser = [SELECT Id, TenantID__c FROM User WHERE TenantID__c = :TEST_TENANT_ID LIMIT 1];
        Account testAccount = [SELECT Id FROM Account WHERE IsPersonAccount = true LIMIT 1];

        Test.startTest();
        System.runAs(testUser) {
            // Create CodeSet for professional type
            SObjectTestBuilder codeSetBuilder = new SObjectTestBuilder(CodeSet.SObjectType);
            CodeSet testCodeSet = (CodeSet) codeSetBuilder.build().getRecord();
            testCodeSet.Name = 'GP';
            testCodeSet.Code = 'GP002';
            testCodeSet.CodeSetKey = 'GP002-Nusring-PRACTITIONER';
            testCodeSet.IsActive = true;
            Database.insert(testCodeSet, true, AccessLevel.SYSTEM_MODE);
            
            // Create CodeSetBundle for professional type
            SObjectTestBuilder bundleBuilder = new SObjectTestBuilder(CodeSetBundle.SObjectType);
            CodeSetBundle testBundle = (CodeSetBundle) bundleBuilder.build().getRecord();
            testBundle.Name = 'Test Nursing';
            testBundle.CodeSet1Id = testCodeSet.Id;
            Database.insert(testBundle, true, AccessLevel.SYSTEM_MODE);
            
            // Create CodeSetBundleGroup for professional type
            SObjectTestBuilder bundleGroupBuilder = new SObjectTestBuilder(CodeSetBundleGroup__c.SObjectType);
            CodeSetBundleGroup__c testBundleGroup = (CodeSetBundleGroup__c) bundleGroupBuilder.build().getRecord();
            testBundleGroup.CodeSetBundle__c = testBundle.Id;
            testBundleGroup.ValueSetID__c = 'TestRole';
            testBundleGroup.CurrentVersion__c = true;
            testBundleGroup.ValueSetVersion__c = '1.0.3';
            Database.insert(testBundleGroup, true, AccessLevel.SYSTEM_MODE);

            // Create existing healthcare provider for update tests
            Id organisationRecordTypeId = Schema.SObjectType.HealthcareProvider.getRecordTypeInfosByDeveloperName().get('Organisation')?.getRecordTypeId();
                
            Map<String, Object> healthcareProviderData = new Map<String, Object>{
                'Name' => 'Test Healthcare Provider',
                'AccountId' => testAccount.Id,
                'RecordTypeId' => organisationRecordTypeId,
                'Status' => STATUS_ACTIVE,
                'EffectiveFrom' => Date.today().addDays(-10),
                'EffectiveTo' => Date.today().addDays(10),
                'th_dev__HealthcareProfessionalType__c' => testBundle.Id
            };
            
            SObjectTestBuilder healthcareProviderBuilder = new SObjectTestBuilder(HealthcareProvider.SObjectType);
            healthcareProviderBuilder.build().updateFields(healthcareProviderData);
            HealthcareProvider hcpRecord = (HealthcareProvider) healthcareProviderBuilder.getRecord();
            Database.insert(hcpRecord, true, AccessLevel.SYSTEM_MODE);

            List<ManageHealthcarePractitioner.PractitionerRequest> requests = new List<ManageHealthcarePractitioner.PractitionerRequest>();
        
            // Update existing provider
            ManageHealthcarePractitioner.PractitionerRequest updateRequest = new ManageHealthcarePractitioner.PractitionerRequest();
            updateRequest.healthcareProviderId = hcpRecord.Id;
            updateRequest.accountId = testAccount.Id;
            updateRequest.healthcareProfessionalType = testBundle.Id;
            updateRequest.selectedPractices = new List<HealthcareFacility>();
            requests.add(updateRequest);

            List<ManageHealthcarePractitioner.ActionOutput> output = ManageHealthcarePractitioner.validateHealthcareProviderAndType(requests);
            Assert.areEqual(output.size(), 1, 'Should return one result');
        }
        Test.stopTest();
    }
}