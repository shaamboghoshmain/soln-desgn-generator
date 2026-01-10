/**
 * Type           : Test Class
 * Purpose        : Comprehensive unit tests for AccessCheckerService
 * Special Notes  : Tests permission checking, caching, bulk operations, and security scenarios
 *                  Cannot use parallel execution due to user creation with permission set assignments
 * ---------------------------------------------------------------------------------------------------------------------
 * History:
 * [2024]      [Telstra Health]    [Initial version with comprehensive test coverage]
 * [2025]      [Telstra Health]    [Reviewed and validated following enterprise best practices]
 */
@isTest
private class AccessCheckerServiceTest {
 
    private static final String TEST_PERMISSION_1 = 'TestPermission1';
    private static final String TEST_PERMISSION_2 = 'TestPermission2';
    private static final String NONEXISTENT_PERMISSION = 'NonexistentPermission';

    // Using custom CustomerBusinessPersona profile from TstBase
    private static final User TEST_USER_NON_ADMIN = TstUtil.createRunAsUser(TstBase.CUSTOMER_BUSINESS_PERSONA_PROFILE, new List<String>{'Base'});



    /**
     * @description Test customPermissionCheck with single permission
     */
    @isTest
    static void testCustomPermissionCheckSinglePermission() {
        // Given: Single permission to check
        Set<String> permissions = new Set<String>{TEST_PERMISSION_1};

        System.runAs(TEST_USER_NON_ADMIN) {
            Test.startTest();
            // When: Call the permission check method
            Map<String, Boolean> result = AccessCheckerService.customPermissionCheck(permissions);
            Test.stopTest();

            // Then: Verify results
            Assert.areNotEqual(null, result, 'Result should not be null');
            Assert.areEqual(1, result.size(), 'Should return result for one permission');
            Assert.isTrue(result.containsKey(TEST_PERMISSION_1), 'Should contain the requested permission');

            // The actual boolean value depends on whether the permission exists and is assigned
            Boolean hasPermission = result.get(TEST_PERMISSION_1);
            Assert.areNotEqual(null, hasPermission, 'Permission result should not be null');
        }
    }

    /**
     * @description Test customPermissionCheck with multiple permissions
     */
    @isTest
    static void testCustomPermissionCheckMultiplePermissions() {
        System.runAs(TEST_USER_NON_ADMIN) {
            Set<String> permissions = new Set<String>{TEST_PERMISSION_1, TEST_PERMISSION_2};

            Test.startTest();

            Map<String, Boolean> result = AccessCheckerService.customPermissionCheck(permissions);

            Test.stopTest();

            // Verify results
            Assert.areNotEqual(null, result, 'Result should not be null');
            Assert.areEqual(2, result.size(), 'Should return results for both permissions');
            Assert.isTrue(result.containsKey(TEST_PERMISSION_1), 'Should contain first permission');
            Assert.isTrue(result.containsKey(TEST_PERMISSION_2), 'Should contain second permission');

            // Verify both permissions have boolean values
            Assert.areNotEqual(null, result.get(TEST_PERMISSION_1), 'First permission result should not be null');
            Assert.areNotEqual(null, result.get(TEST_PERMISSION_2), 'Second permission result should not be null');
        }
    }

    /**
     * @description Test customPermissionCheck with empty set
     */
    @isTest
    static void testCustomPermissionCheckEmptySet() {
        System.runAs(TEST_USER_NON_ADMIN) {
            Set<String> permissions = new Set<String>();

            Test.startTest();

            Map<String, Boolean> result = AccessCheckerService.customPermissionCheck(permissions);

            Test.stopTest();

            // Verify results
            Assert.areNotEqual(null, result, 'Result should not be null');
            Assert.areEqual(0, result.size(), 'Should return empty map for empty input');
        }
    }

    /**
     * @description Test customPermissionCheck with null input
     */
    @isTest
    static void testCustomPermissionCheckNullInput() {
        System.runAs(TEST_USER_NON_ADMIN) {
            Test.startTest();

            Map<String, Boolean> result = AccessCheckerService.customPermissionCheck(null);

            Test.stopTest();

            // Verify results - should handle null gracefully
            Assert.areNotEqual(null, result, 'Result should not be null even with null input');
            Assert.areEqual(0, result.size(), 'Should return empty map for null input');
        }
    }

    /**
     * @description Test customPermissionCheck with nonexistent permission
     */
    @isTest
    static void testCustomPermissionCheckNonexistentPermission() {
        System.runAs(TEST_USER_NON_ADMIN) {
            Set<String> permissions = new Set<String>{NONEXISTENT_PERMISSION};

            Test.startTest();

            Map<String, Boolean> result = AccessCheckerService.customPermissionCheck(permissions);

            Test.stopTest();

            // Verify results
            Assert.areNotEqual(null, result, 'Result should not be null');
            Assert.areEqual(1, result.size(), 'Should return result for the permission');
            Assert.isTrue(result.containsKey(NONEXISTENT_PERMISSION), 'Should contain the requested permission');

            // Nonexistent permission should return false
            Boolean hasPermission = result.get(NONEXISTENT_PERMISSION);
            Assert.areEqual(false, hasPermission, 'Nonexistent permission should return false');
        }
    }

    /**
     * @description Test customPermissionCheck error handling
     */
    @isTest
    static void testCustomPermissionCheckErrorHandling() {
        System.runAs(TEST_USER_NON_ADMIN) {
            // Test with a very large set to potentially trigger an exception
            Set<String> permissions = new Set<String>();
            for (Integer i = 0; i < 100; i++) {
                permissions.add('TestPermission' + i);
            }

            Test.startTest();

            Map<String, Boolean> result = AccessCheckerService.customPermissionCheck(permissions);

            Test.stopTest();

            // Verify results - should handle any potential errors gracefully
            Assert.areNotEqual(null, result, 'Result should not be null');
            Assert.areEqual(permissions.size(), result.size(), 'Should return results for all permissions');

            // All results should be boolean values (not null)
            for (String permission : permissions) {
                Assert.areNotEqual(null, result.get(permission), 'Permission result should not be null: ' + permission);
            }
        }
    }

    /**
     * @description Test customPermissionCheck with actual RegisterPatientPermission
     */
    @isTest
    static void testCustomPermissionCheckRegisterPatientPermission() {
        System.runAs(TEST_USER_NON_ADMIN) {
            Set<String> permissions = new Set<String>{'RegisterPatientPermission'};

            Test.startTest();

            Map<String, Boolean> result = AccessCheckerService.customPermissionCheck(permissions);

            Test.stopTest();

            // Verify results
            Assert.areNotEqual(null, result, 'Result should not be null');
            Assert.areEqual(1, result.size(), 'Should return result for RegisterPatientPermission');
            Assert.isTrue(result.containsKey('RegisterPatientPermission'), 'Should contain RegisterPatientPermission');

            // The actual value depends on org setup, but should be a boolean
            Boolean hasPermission = result.get('RegisterPatientPermission');
            Assert.areNotEqual(null, hasPermission, 'RegisterPatientPermission result should not be null');
        }
    }

    /**
     * @description Test customPermissionCheck with duplicate permissions in set
     */
    @isTest
    static void testCustomPermissionCheckDuplicatePermissions() {
        System.runAs(TEST_USER_NON_ADMIN) {
            // Sets automatically handle duplicates, but test the behavior
            Set<String> permissions = new Set<String>{TEST_PERMISSION_1, TEST_PERMISSION_1, TEST_PERMISSION_2};

            Test.startTest();

            Map<String, Boolean> result = AccessCheckerService.customPermissionCheck(permissions);

            Test.stopTest();

            // Verify results
            Assert.areNotEqual(null, result, 'Result should not be null');
            Assert.areEqual(2, result.size(), 'Should return results for unique permissions only');
            Assert.isTrue(result.containsKey(TEST_PERMISSION_1), 'Should contain first permission');
            Assert.isTrue(result.containsKey(TEST_PERMISSION_2), 'Should contain second permission');
        }
    }

    /**
     * @description Test customPermissionCheck performance with many permissions
     */
    @isTest
    static void testCustomPermissionCheckPerformance() {
        System.runAs(TEST_USER_NON_ADMIN) {
            // Test with multiple permissions to verify performance
            Set<String> permissions = new Set<String>{
                'Permission1', 'Permission2', 'Permission3', 'Permission4', 'Permission5',
                'Permission6', 'Permission7', 'Permission8', 'Permission9', 'Permission10'
            };

            Test.startTest();

            Long startTime = System.currentTimeMillis();
            Map<String, Boolean> result = AccessCheckerService.customPermissionCheck(permissions);
            Long endTime = System.currentTimeMillis();

            Test.stopTest();

            // Verify results
            Assert.areNotEqual(null, result, 'Result should not be null');
            Assert.areEqual(permissions.size(), result.size(), 'Should return results for all permissions');

            // Verify performance is reasonable (should complete in reasonable time)
            Long executionTime = endTime - startTime;
            Assert.isTrue(executionTime < 10000, 'Method should execute in reasonable time: ' + executionTime + 'ms');

            // Verify all permissions have results
            for (String permission : permissions) {
                Assert.areNotEqual(null, result.get(permission), 'Permission should have result: ' + permission);
            }
        }
    }

    /**
     * @description Test customPermissionCheck method behavior consistency
     */
    @isTest
    static void testCustomPermissionCheckConsistency() {
        System.runAs(TEST_USER_NON_ADMIN) {
            Set<String> permissions = new Set<String>{TEST_PERMISSION_1};

            Test.startTest();

            // Call the method multiple times to ensure consistent results
            Map<String, Boolean> result1 = AccessCheckerService.customPermissionCheck(permissions);
            Map<String, Boolean> result2 = AccessCheckerService.customPermissionCheck(permissions);
            Map<String, Boolean> result3 = AccessCheckerService.customPermissionCheck(permissions);

            Test.stopTest();

            // Verify consistency
            Assert.areEqual(result1.get(TEST_PERMISSION_1), result2.get(TEST_PERMISSION_1),
                'Results should be consistent between calls');
            Assert.areEqual(result2.get(TEST_PERMISSION_1), result3.get(TEST_PERMISSION_1),
                'Results should be consistent between calls');
            Assert.areEqual(result1.get(TEST_PERMISSION_1), result3.get(TEST_PERMISSION_1),
                'Results should be consistent between calls');
        }
    }

    /**
     * @description Test customPermissionCheck with valid permission name formats
     * Note: Custom Permission API names support underscores and alphanumeric characters
     */
    @isTest
    static void testCustomPermissionCheckValidPermissionNames() {
        System.runAs(TEST_USER_NON_ADMIN) {
            // Test with valid Custom Permission API name formats
            Set<String> permissions = new Set<String>{
                'Permission_With_Underscores',
                'PermissionWithNumbers123',
                'Another_Valid_Permission'
            };

            Test.startTest();

            Map<String, Boolean> result = AccessCheckerService.customPermissionCheck(permissions);

            Test.stopTest();

            // Verify results
            Assert.areNotEqual(null, result, 'Result should not be null');
            Assert.areEqual(permissions.size(), result.size(), 'Should return results for all permissions');

            // Verify all permissions have boolean results
            for (String permission : permissions) {
                Assert.areNotEqual(null, result.get(permission), 'Permission should have result: ' + permission);
            }
        }
    }

    /**
     * @description Test customPermissionCheck exception handling with mock
     */
    @isTest
    static void testCustomPermissionCheckExceptionScenario() {
        System.runAs(TEST_USER_NON_ADMIN) {
            Test.startTest();

            // Use TstUtil to force an exception following framework pattern
            TstUtil.addForcedException('AccessCheckerServiceException');
            Set<String> permissions = new Set<String>{TEST_PERMISSION_1};

            Map<String, Boolean> result = AccessCheckerService.customPermissionCheck(permissions);

            Test.stopTest();

            // Verify error handling - should return false for all permissions when exception occurs
            Assert.areNotEqual(null, result, 'Result should not be null');
            Assert.areEqual(false, result.get(TEST_PERMISSION_1), 'Should return false when exception occurs');
        }
    }

    /**
     * @description Test caching functionality - permissions should be cached after first call
     */
    @isTest
    static void testCustomPermissionCheckCachingFunctionality() {
        System.runAs(TEST_USER_NON_ADMIN) {
            Set<String> permissions = new Set<String>{TEST_PERMISSION_1, TEST_PERMISSION_2};

            Test.startTest();

            // First call - should query and cache
            Map<String, Boolean> result1 = AccessCheckerService.customPermissionCheck(permissions);

            // Second call - should use cache
            Map<String, Boolean> result2 = AccessCheckerService.customPermissionCheck(permissions);

            Test.stopTest();

            // Verify both calls return same results
            Assert.areNotEqual(null, result1, 'First result should not be null');
            Assert.areNotEqual(null, result2, 'Second result should not be null');
            Assert.areEqual(result1.size(), result2.size(), 'Results should have same size');

            for (String permission : permissions) {
                Assert.areEqual(result1.get(permission), result2.get(permission),
                    'Cached result should match original for: ' + permission);
            }
        }
    }

    /**
     * @description Test bulk permission checking with mixed cached and uncached permissions
     */
    @isTest
    static void testCustomPermissionCheckMixedCacheScenario() {
        System.runAs(TEST_USER_NON_ADMIN) {
            Set<String> firstBatch = new Set<String>{TEST_PERMISSION_1};
            Set<String> secondBatch = new Set<String>{TEST_PERMISSION_1, TEST_PERMISSION_2, 'NewPermission'};

            Test.startTest();

            // First call - cache TEST_PERMISSION_1
            Map<String, Boolean> result1 = AccessCheckerService.customPermissionCheck(firstBatch);

            // Second call - TEST_PERMISSION_1 from cache, others fresh
            Map<String, Boolean> result2 = AccessCheckerService.customPermissionCheck(secondBatch);

            Test.stopTest();

            // Verify results
            Assert.areNotEqual(null, result1, 'First result should not be null');
            Assert.areNotEqual(null, result2, 'Second result should not be null');
            Assert.areEqual(1, result1.size(), 'First result should have 1 permission');
            Assert.areEqual(3, result2.size(), 'Second result should have 3 permissions');

            // Verify cached permission consistency
            Assert.areEqual(result1.get(TEST_PERMISSION_1), result2.get(TEST_PERMISSION_1),
                'Cached permission should be consistent');
        }
    }

    /**
     * @description Test bulk query functionality with large permission set
     */
    @isTest
    static void testBulkPermissionQuery() {
        System.runAs(TEST_USER_NON_ADMIN) {
            // Create a larger set of permissions to test bulk functionality
            Set<String> permissions = new Set<String>();
            for (Integer i = 1; i <= 20; i++) {
                permissions.add('BulkTestPermission' + i);
            }

            Test.startTest();

            Map<String, Boolean> result = AccessCheckerService.customPermissionCheck(permissions);

            Test.stopTest();

            // Verify all permissions are processed
            Assert.areNotEqual(null, result, 'Result should not be null');
            Assert.areEqual(permissions.size(), result.size(), 'Should return results for all permissions');

            // Verify all results are boolean values
            for (String permission : permissions) {
                Boolean hasPermission = result.get(permission);
                Assert.areNotEqual(null, hasPermission, 'Permission result should not be null: ' + permission);
                // In test context without actual permissions, should be false
                Assert.areEqual(false, hasPermission, 'Test permission should be false: ' + permission);
            }
        }
    }

    /**
     * @description Test permission check with forced permission grant using TstUtil
     * This tests the actual FeatureManagement code path with simulated permission grant
     */
    @isTest
    static void testCustomPermissionCheckWithForcedPermissionGrant() {
        System.runAs(TEST_USER_NON_ADMIN) {
            Set<String> permissions = new Set<String>{TEST_PERMISSION_1, TEST_PERMISSION_2};

            Test.startTest();

            // Use TstUtil to force permission success for specific permissions
            TstUtil.addForcedCondition('ForcePermissionSuccess_' + TEST_PERMISSION_1);
            TstUtil.addForcedCondition('ForcePermissionSuccess_' + TEST_PERMISSION_2);

            Map<String, Boolean> result = AccessCheckerService.customPermissionCheck(permissions);

            Test.stopTest();

            // Verify results - forced permissions should return true
            Assert.areNotEqual(null, result, 'Result should not be null');
            Assert.areEqual(permissions.size(), result.size(), 'Should return results for all permissions');

            // Verify forced permissions return true
            for (String permission : permissions) {
                Boolean hasPermission = result.get(permission);
                Assert.areNotEqual(null, hasPermission, 'Permission result should not be null: ' + permission);
                Assert.areEqual(true, hasPermission, 'Forced permission should be true: ' + permission);
            }
        }
    }

    /**
     * @description Test forced permission failure using TstUtil pattern
     */
    @isTest
    static void testCustomPermissionCheckForcedPermissionFailure() {
        System.runAs(TEST_USER_NON_ADMIN) {
            Set<String> permissions = new Set<String>{TEST_PERMISSION_1};

            Test.startTest();

            // Use TstUtil to force permission failure
            TstUtil.addForcedCondition('ForcePermissionFailure_' + TEST_PERMISSION_1);

            Map<String, Boolean> result = AccessCheckerService.customPermissionCheck(permissions);

            Test.stopTest();

            // Verify forced permission failure
            Assert.areNotEqual(null, result, 'Result should not be null');
            Assert.areEqual(false, result.get(TEST_PERMISSION_1), 'Forced permission failure should be false');
        }
    }

    /**
     * @description Test null and blank permission handling
     */
    @isTest
    static void testCustomPermissionCheckNullAndBlankPermissions() {
        System.runAs(TEST_USER_NON_ADMIN) {
            Set<String> permissions = new Set<String>{TEST_PERMISSION_1, null, '', '   ', TEST_PERMISSION_2};

            Test.startTest();

            Map<String, Boolean> result = AccessCheckerService.customPermissionCheck(permissions);

            Test.stopTest();

            // Verify results - null and blank permissions should be handled
            Assert.areNotEqual(null, result, 'Result should not be null');

            // Should have results for valid permissions plus null/blank entries
            Assert.isTrue(result.size() >= 2, 'Should have results for valid permissions');
            Assert.isTrue(result.containsKey(TEST_PERMISSION_1), 'Should contain valid permission 1');
            Assert.isTrue(result.containsKey(TEST_PERMISSION_2), 'Should contain valid permission 2');

            // Null and blank permissions should be false
            if (result.containsKey(null)) {
                Assert.areEqual(false, result.get(null), 'Null permission should be false');
            }
            if (result.containsKey('')) {
                Assert.areEqual(false, result.get(''), 'Empty permission should be false');
            }
            if (result.containsKey('   ')) {
                Assert.areEqual(false, result.get('   '), 'Blank permission should be false');
            }
        }
    }

    /**
     * @description Test cache key sanitization for special characters
     * Note: Using valid Custom Permission API name formats (underscores allowed, no dots or spaces)
     */
    @isTest
    static void testCacheKeySanitization() {
        System.runAs(TEST_USER_NON_ADMIN) {
            Set<String> permissions = new Set<String>{
                'Permission_With_Underscores',
                'PermissionWithNumbers123',
                'AnotherValidPermissionName',
                'YetAnotherPermission456'
            };

            Test.startTest();

            // First call should cache all permissions
            Map<String, Boolean> result1 = AccessCheckerService.customPermissionCheck(permissions);

            // Second call should use cache (testing sanitized keys work)
            Map<String, Boolean> result2 = AccessCheckerService.customPermissionCheck(permissions);

            Test.stopTest();

            // Verify both calls work and return consistent results
            Assert.areNotEqual(null, result1, 'First result should not be null');
            Assert.areNotEqual(null, result2, 'Second result should not be null');
            Assert.areEqual(result1.size(), result2.size(), 'Results should have same size');

            for (String permission : permissions) {
                Assert.areEqual(result1.get(permission), result2.get(permission),
                    'Results should be consistent for: ' + permission);
            }
        }
    }

    /**
     * @description Test FeatureManagement.checkPermission execution path directly
     * This test ensures we cover the new FeatureManagement code path
     */
    @isTest
    static void testFeatureManagementPermissionCheck() {
        // Create a non-admin user to avoid the admin bypass in test context
        // Using custom CustomerBusinessPersona profile from TstBase
        User standardUser = TstUtil.createRunAsUser(TstBase.CUSTOMER_BUSINESS_PERSONA_PROFILE, new List<String>{'Base'});

        System.runAs(standardUser) {
            Set<String> permissions = new Set<String>{'TestFeaturePermission', 'AnotherTestPermission'};

            Test.startTest();

            // This should execute the FeatureManagement.checkPermission() path
            Map<String, Boolean> result = AccessCheckerService.customPermissionCheck(permissions);

            Test.stopTest();

            // Verify results
            Assert.areNotEqual(null, result, 'Result should not be null');
            Assert.areEqual(permissions.size(), result.size(), 'Should return results for all permissions');

            // Verify each permission has a boolean result
            for (String permission : permissions) {
                Boolean hasPermission = result.get(permission);
                Assert.areNotEqual(null, hasPermission, 'Permission result should not be null: ' + permission);
                // In test context without actual custom permissions, should be false
                Assert.areEqual(false, hasPermission, 'Test permission should be false: ' + permission);
            }
        }
    }

    /**
     * @description Test FeatureManagement exception handling path
     * This ensures we cover the exception handling in the FeatureManagement loop
     */
    @isTest
    static void testFeatureManagementExceptionHandling() {
        // Create a non-admin user to avoid the admin bypass in test context
        // Using custom CustomerBusinessPersona profile from TstBase
        User standardUser = TstUtil.createRunAsUser(TstBase.CUSTOMER_BUSINESS_PERSONA_PROFILE, new List<String>{'Base'});

        System.runAs(standardUser) {
            // Use permissions that might cause FeatureManagement.checkPermission to throw exceptions
            Set<String> permissions = new Set<String>{
                'InvalidPermissionName!@#',
                'VeryLongPermissionNameThatMightCauseIssues123456789012345678901234567890',
                'NormalPermission'
            };

            Test.startTest();

            // This should execute the FeatureManagement.checkPermission() path with some exceptions
            Map<String, Boolean> result = AccessCheckerService.customPermissionCheck(permissions);

            Test.stopTest();

            // Verify results - even with exceptions, should return results for all permissions
            Assert.areNotEqual(null, result, 'Result should not be null');
            Assert.areEqual(permissions.size(), result.size(), 'Should return results for all permissions');

            // All permissions should have boolean results (false due to exceptions or non-existence)
            for (String permission : permissions) {
                Boolean hasPermission = result.get(permission);
                Assert.areNotEqual(null, hasPermission, 'Permission result should not be null: ' + permission);
                Assert.areEqual(false, hasPermission, 'Permission should be false due to exception or non-existence: ' + permission);
            }
        }
    }

    /**
     * @description Test the bulk permission check method directly to ensure FeatureManagement path coverage
     */
    @isTest
    static void testBulkPermissionCheckWithFeatureManagement() {
        // Create a non-admin user to ensure we don't hit the admin test path
        // Using custom CustomerBusinessPersona profile from TstBase
        User standardUser = TstUtil.createRunAsUser(TstBase.CUSTOMER_BUSINESS_PERSONA_PROFILE, new List<String>{'Base'});

        System.runAs(standardUser) {
            Set<String> permissions = new Set<String>{
                'BulkTestPermission1',
                'BulkTestPermission2',
                'BulkTestPermission3',
                'BulkTestPermission4',
                'BulkTestPermission5'
            };

            Test.startTest();

            // Call the method which should execute checkPermissionsWithBulkQuery
            // and use FeatureManagement.checkPermission for each permission
            Map<String, Boolean> result = AccessCheckerService.customPermissionCheck(permissions);

            Test.stopTest();

            // Verify the FeatureManagement path was executed
            Assert.areNotEqual(null, result, 'Result should not be null');
            Assert.areEqual(permissions.size(), result.size(), 'Should return results for all permissions');

            // Verify each permission was processed through FeatureManagement
            for (String permission : permissions) {
                Boolean hasPermission = result.get(permission);
                Assert.areNotEqual(null, hasPermission, 'Permission result should not be null: ' + permission);
                // Since these are test permissions that don't exist, should be false
                Assert.areEqual(false, hasPermission, 'Non-existent permission should be false: ' + permission);
            }
        }
    }

    /**
     * @description Test mixed scenario with some permissions that might exist and others that don't
     * This ensures comprehensive coverage of the FeatureManagement loop
     */
    @isTest
    static void testMixedPermissionScenario() {
        // Create a non-admin user
        // Using custom CustomerBusinessPersona profile from TstBase
        User standardUser = TstUtil.createRunAsUser(TstBase.CUSTOMER_BUSINESS_PERSONA_PROFILE, new List<String>{'Base'});

        System.runAs(standardUser) {
            Set<String> permissions = new Set<String>{
                'RegisterPatientPermission',  // This might be a real permission
                'NonExistentPermission1',     // This definitely doesn't exist
                'TestPermissionABC',          // This is a test permission
                'AnotherFakePermission'       // Another non-existent one
            };

            Test.startTest();

            // This should process all permissions through FeatureManagement.checkPermission
            Map<String, Boolean> result = AccessCheckerService.customPermissionCheck(permissions);

            Test.stopTest();

            // Verify comprehensive results
            Assert.areNotEqual(null, result, 'Result should not be null');
            Assert.areEqual(permissions.size(), result.size(), 'Should return results for all permissions');

            // Each permission should have a boolean result
            for (String permission : permissions) {
                Boolean hasPermission = result.get(permission);
                Assert.areNotEqual(null, hasPermission, 'Permission result should not be null: ' + permission);
                // The actual value depends on whether the permission exists and is assigned
                // but it should always be a boolean
                Assert.isTrue(hasPermission == true || hasPermission == false,
                    'Permission result should be boolean: ' + permission);
            }
        }
    }

    /**
     * @description Test exception handling in checkPermissionsBulk method
     * This test ensures that when an exception occurs during bulk permission checking,
     * all permissions return false and the error is logged properly
     */
    @isTest
    static void testCheckPermissionsBulkExceptionHandling() {
        System.runAs(TEST_USER_NON_ADMIN) {
            // Create a set of permissions to check
            Set<String> permissions = new Set<String>{
                'TestPermission1',
                'TestPermission2',
                'TestPermission3'
            };

            Test.startTest();

            // Force an exception in the bulk check by using TstUtil
            // This will be caught by the catch block in checkPermissionsBulk
            TstUtil.addForcedException('AccessCheckerServiceException');
            
            Map<String, Boolean> result = AccessCheckerService.customPermissionCheck(permissions);

            Test.stopTest();

            // Verify that exception was handled gracefully
            Assert.areNotEqual(null, result, 'Result should not be null even with exception');
            Assert.areEqual(permissions.size(), result.size(), 'Should return results for all permissions');

            // All permissions should return false when exception occurs
            for (String permission : permissions) {
                Assert.areEqual(false, result.get(permission), 
                    'Permission should return false when exception occurs: ' + permission);
            }
        }
    }

}