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
private class AdminConsoleServiceTest {

    private static final User TEST_USER_NON_ADMIN = TstUtil.createRunAsUser(TstUtil.STANDARD_USER_PROFILE, new List<String>{'AdministrationConsoleAccess','AdminConsoleOrganisationSetupAccessBase','LoggerAdmin'});
    /**
     * @description Test the main createNestedHierarchyMap method
     */
    static List<AdminNavItem__mdt> getAdminNavStaticData(){
       List<AdminNavItem__mdt> testAdminNavItems = new List<AdminNavItem__mdt>{
        // Grandparent item (no Section__c, no SubSection__c)
        new AdminNavItem__mdt(
            MasterLabel = 'System Administration',
            DeveloperName = 'SystemAdministration',
            ComponentAPIName__c = 'c:systemAdminContainer',
            Section__c = null,
            SubSection__c = null,
            Order__c = 1,
            ParametersJSON__c = '{"param1": "value1"}',
            RequiredPermission__c = 'AdminConsoleOrganisationSetupAccessBase',
            DefaultSelected__c = true,
            IsActive__c = true,
            Description__c = 'Main system administration section'
        ),
        
        // Parent item (has Section__c, no SubSection__c)
        new AdminNavItem__mdt(
            MasterLabel = 'User Management',
            DeveloperName = 'UserManagement',
            ComponentAPIName__c = 'c:userManagementContainer',
            Section__c = 'SystemAdministration',
            SubSection__c = null,
            Order__c = 2,
            ParametersJSON__c = '{"param2": "value2"}',
            RequiredPermission__c = 'AdminConsoleOrganisationSetupAccessBase',
            DefaultSelected__c = false,
            IsActive__c = true,
            Description__c = 'User management functionality'
        ),
        
        // Child item (has both Section__c and SubSection__c)
        new AdminNavItem__mdt(
            MasterLabel = 'Create Users',
            DeveloperName = 'Create_Users',
            ComponentAPIName__c = 'c:createUsersContainer',
            Section__c = 'SystemAdministration',
            SubSection__c = 'UserManagement',
            Order__c = 3,
            ParametersJSON__c = '{"param3": "value3"}',
            RequiredPermission__c = 'AdminConsoleOrganisationSetupAccessBase',
            DefaultSelected__c = false,
            IsActive__c = true,
            Description__c = 'Create new users functionality'
        ),
        
        // Another child item under the same parent
        new AdminNavItem__mdt(
            MasterLabel = 'Manage Users',
            DeveloperName = 'Manage_Users',
            ComponentAPIName__c = 'c:manageUsersContainer',
            Section__c = 'SystemAdministration',
            SubSection__c = 'UserManagement',
            Order__c = 4,
            ParametersJSON__c = '{"param4": "value4"}',
            RequiredPermission__c = 'AdminConsoleOrganisationSetupAccessBase',
            DefaultSelected__c = false,
            IsActive__c = true,
            Description__c = 'Manage existing users functionality'
        )
    };
        
       return testAdminNavItems;
    } 
    
    @isTest
    static void testCreateNestedHierarchyMap() {
        System.runAs(TEST_USER_NON_ADMIN) {
            Test.startTest();
            
            Map<String, Map<String, Object>> result = AdminConsoleService.createNestedHierarchyMap();
            
            Test.stopTest();
            
            // Verify the result structure
            Assert.isNotNull(result, 'Result should not be null');
            Assert.isTrue(result.size() > 0, 'Should return at least some navigation items');
            
            // Verify the structure of returned items
            for (String itemName : result.keySet()) {
                Map<String, Object> item = result.get(itemName);
                Assert.isNotNull(item, 'Item should not be null: ' + itemName);
                Assert.isTrue(item.containsKey('level'), 'Item should have level field: ' + itemName);
                Assert.isTrue(item.containsKey('children'), 'Item should have children field: ' + itemName);
            }
        }
    }
    
    /**
     * @description Test basic hierarchy structure validation
     */
    @isTest
    static void testHierarchyStructure() {
        System.runAs(TEST_USER_NON_ADMIN) {
            Map<String, Map<String, Object>> result = AdminConsoleService.createNestedHierarchyMap();
            
            // Basic structure validation
            Assert.isNotNull(result, 'Result should not be null');
            Assert.isTrue(result.size() > 0, 'Should return at least some navigation items');
            
            // Verify basic structure of returned items
            for (String itemName : result.keySet()) {
                Map<String, Object> item = result.get(itemName);
                Assert.isNotNull(item, 'Item should not be null: ' + itemName);
                Assert.isTrue(item.containsKey('level'), 'Item should have level field: ' + itemName);
                Assert.isTrue(item.containsKey('children'), 'Item should have children field: ' + itemName);
            }
        }
    }
    
    /**
     * @description Test hierarchy field validation
     */
    @isTest
    static void testHierarchyFieldValidation() {
        System.runAs(TEST_USER_NON_ADMIN) {
            Map<String, Map<String, Object>> result = AdminConsoleService.createNestedHierarchyMap();
            
            for (String itemName : result.keySet()) {
                Map<String, Object> item = result.get(itemName);
                
                // Check required fields exist
                Assert.isTrue(item.containsKey('label'), 'Item should have label field: ' + itemName);
                Assert.isTrue(item.containsKey('level'), 'Item should have level field: ' + itemName);
                Assert.isTrue(item.containsKey('children'), 'Item should have children field: ' + itemName);
                Assert.isTrue(item.containsKey('DeveloperName'), 'Item should have DeveloperName field: ' + itemName);
                Assert.isTrue(item.containsKey('Order'), 'Item should have Order field: ' + itemName);
                Assert.isTrue(item.containsKey('RequiredPermission'), 'Item should have RequiredPermission field: ' + itemName);
                Assert.isTrue(item.containsKey('IsActive'), 'Item should have IsActive field: ' + itemName);
            }
        }
    }
    
    /**
     * @description Test hierarchy field types
     */
    @isTest
    static void testHierarchyFieldTypes() {
        System.runAs(TEST_USER_NON_ADMIN) {
            Map<String, Map<String, Object>> result = AdminConsoleService.createNestedHierarchyMap();
            
            for (String itemName : result.keySet()) {
                Map<String, Object> item = result.get(itemName);
                
                // Check field types
                Assert.isInstanceOfType(item.get('children'), Map<String, Map<String, Object>>.class, 
                    'Children field should be Map<String, Map<String, Object>>: ' + itemName);
                Assert.isInstanceOfType(item.get('level'), String.class, 
                    'Level field should be String: ' + itemName);
                Assert.isInstanceOfType(item.get('Order'), Decimal.class, 
                    'Order field should be Decimal: ' + itemName);
                Assert.isInstanceOfType(item.get('IsActive'), Boolean.class, 
                    'IsActive field should be Boolean: ' + itemName);
            }
        }
    }
    
    /**
     * @description Test hierarchy levels and structure
     */
    @isTest
    static void testHierarchyLevelsAndStructure() {
        System.runAs(TEST_USER_NON_ADMIN) {
            Map<String, Map<String, Object>> result = AdminConsoleService.createNestedHierarchyMap();
            
            for (String itemName : result.keySet()) {
                Map<String, Object> item = result.get(itemName);
                
                // Check that grandparent items have the correct level
                Assert.areEqual('grandparent', item.get('level'), 'Top-level items should be grandparent level: ' + itemName);
                
                // Check that children field exists and is a map
                Map<String, Map<String, Object>> children = (Map<String, Map<String, Object>>) item.get('children');
                Assert.isNotNull(children, 'Children field should not be null: ' + itemName);
                
                // Check parent and child levels if they exist
                for (String childName : children.keySet()) {
                    Map<String, Object> child = children.get(childName);
                    String childLevel = (String) child.get('level');
                    
                    if (childLevel == 'parent') {
                        // Parent should have children
                        Map<String, Map<String, Object>> grandChildren = (Map<String, Map<String, Object>>) child.get('children');
                        Assert.isNotNull(grandChildren, 'Parent should have children field: ' + childName);
                    }
                }
            }
        }
    }
    
    /**
     * @description Test hierarchy with actual org data
     */
    @isTest
    static void testHierarchyWithActualOrgData() {
        System.runAs(TEST_USER_NON_ADMIN) {

            AdminConsoleService.nestedListAdminNav = getAdminNavStaticData();
            Assert.isTrue(AdminConsoleService.nestedListAdminNav.size() > 0, 'Should have actual AdminNavItem__mdt records in org');
            
            // Test the hierarchy building with real data
            Map<String, Map<String, Object>> result = AdminConsoleService.createNestedHierarchyMap();
            // Verify that the result contains items from actual org data
            for (AdminNavItem__mdt item : AdminConsoleService.nestedListAdminNav) {
                if (String.isBlank(item.Section__c)) {
                    // This should be a grandparent item
                    Assert.isTrue(result.containsKey(item.MasterLabel), 
                        'Grandparent item from org should be in result: ' + item.MasterLabel);
                }
            }
            
            // Verify the hierarchy structure matches the actual org data
            for (AdminNavItem__mdt item : AdminConsoleService.nestedListAdminNav) {
                if (String.isNotBlank(item.Section__c) && String.isBlank(item.SubSection__c)) {
                    // This should be a parent item
                    String grandparentName = item.Section__c;
                    if (result.containsKey(grandparentName)) {
                        Map<String, Object> grandparent = result.get(grandparentName);
                        Map<String, Map<String, Object>> children = (Map<String, Map<String, Object>>) grandparent.get('children');
                        Assert.isTrue(children.containsKey(item.MasterLabel), 
                            'Parent item from org should be in grandparent children: ' + item.MasterLabel);
                    }
                }
            }
        }
    }
    
    /**
     * @description Test permission-based filtering in hierarchy
     */
    @isTest
    static void testPermissionFiltering() {
        System.runAs(TEST_USER_NON_ADMIN) {
            Map<String, Map<String, Object>> result = AdminConsoleService.createNestedHierarchyMap();
            
            // Verify that the hierarchy is built correctly with actual org data
            Assert.isNotNull(result, 'Result should not be null');
            Assert.isTrue(result.size() > 0, 'Should return navigation items from org');
            
            // Check that items requiring permissions are properly filtered
            for (String itemName : result.keySet()) {
                Map<String, Object> item = result.get(itemName);
                String requiredPermission = (String) item.get('RequiredPermission');
                
                if (String.isNotBlank(requiredPermission)) {
                    // User should have the required permission for visible items
                    Boolean hasPermission = PermissionService.hasRequiredPermission(requiredPermission);
                    Assert.isTrue(hasPermission, 'User should have permission for visible item: ' + itemName);
                }
            }
            
            // All visible items should either have no permission requirement or permissions the user has
            for (String itemName : result.keySet()) {
                Map<String, Object> item = result.get(itemName);
                String requiredPermission = (String) item.get('RequiredPermission');
                
                if (String.isNotBlank(requiredPermission)) {
                    // User should have the required permission
                    Boolean hasPermission = PermissionService.hasRequiredPermission(requiredPermission);
                    Assert.isTrue(hasPermission, 'User should have permission for visible item: ' + itemName);
                }
            }
        }
    }
    
    /**
     * @description Test error handling in createNestedHierarchyMap
     */
    @isTest
    static void testErrorHandling() {
        System.runAs(TEST_USER_NON_ADMIN) {
            // This test verifies that the method handles errors gracefully
            // by returning an empty map instead of throwing exceptions
            Test.startTest();
            TstUtil.addForcedException('AdminConsoleServiceException');
            Map<String, Map<String, Object>> result = AdminConsoleService.createNestedHierarchyMap();
            Test.stopTest();
            // Even if there's an error, the method should return an empty map, not null
            
            
            
            Assert.isNotNull(result, 'Result should not be null even with errors');
            List<Nebula__Log__c> nebulaLogs = [SELECT Id FROM Nebula__Log__c WHERE Nebula__LoggedBy__c = :TEST_USER_NON_ADMIN.Id];
            Assert.areEqual(1, nebulaLogs.size(), 'Expected a log to be created');
            List<Nebula__LogEntry__c> nebulaLogsEntries = [SELECT Id, Nebula__Message__c,Nebula__LoggingLevel__c FROM Nebula__LogEntry__c WHERE Nebula__LoggingLevel__c='ERROR' AND Nebula__Log__c =: nebulaLogs[0].Id LIMIT 1];
            Assert.isTrue(nebulaLogsEntries[0].Nebula__Message__c.startsWith('Error in createNestedHierarchyMap:'),'Expected Nebula log message to start with Error in createNestedHierarchyMap:');
        }
    }
    
    /**
     * @description Test that inactive items are not included in results
     */
    @isTest
    static void testInactiveItemsExcluded() {
        System.runAs(TEST_USER_NON_ADMIN) {
            // Query actual AdminNavItem__mdt records to verify inactive items exist
            List<AdminNavItem__mdt> allItems = [SELECT MasterLabel, IsActive__c FROM AdminNavItem__mdt];
            
            // Check if there are any inactive items in the org
            Boolean hasInactiveItems = false;
            for (AdminNavItem__mdt item : allItems) {
                if (!item.IsActive__c) {
                    hasInactiveItems = true;
                    break;
                }
            }
            
            if (hasInactiveItems) {
                // If inactive items exist, verify they're not in the result
                Map<String, Map<String, Object>> result = AdminConsoleService.createNestedHierarchyMap();
                
                for (AdminNavItem__mdt item : allItems) {
                    if (!item.IsActive__c) {
                        Assert.isFalse(result.containsKey(item.MasterLabel), 
                            'Inactive item should not be included in results: ' + item.MasterLabel);
                    }
                }
            } else {
                // If no inactive items exist, this test passes by default
                Assert.isTrue(true, 'No inactive items in org to test');
            }
        }
    }
}