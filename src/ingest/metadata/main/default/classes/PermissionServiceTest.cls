/**
 * @description Test class for PermissionService using Salesforce Test Data Factory Framework
 * Tests the permission checking functionality for custom permissions
 * @group Test Classes
 * @see PermissionService
 * @see TestDataFactoryBase
 */
@isTest
private class PermissionServiceTest {
    
    private static final User TEST_USER_NON_ADMIN = TstUtil.createRunAsUser(TstUtil.STANDARD_USER_PROFILE, new List<String>{'AdministrationConsoleAccess','AdminConsoleOrganisationSetupAccessBase','LoggerAdmin'});
    
    /**
     * @description Test hasRequiredPermission with various scenarios
     */
    @isTest
    static void testHasRequiredPermission() {
        System.runAs(TEST_USER_NON_ADMIN) {
            Test.startTest();
            
            // Test empty/null permission scenarios
            Assert.areEqual(true, PermissionService.hasRequiredPermission(''), 'Empty permission should allow access');
            Assert.areEqual(true, PermissionService.hasRequiredPermission(null), 'Null permission should allow access');
            Assert.areEqual(true, PermissionService.hasRequiredPermission('   ,,  ,,  '), 'Blank permission after cleaning should allow access');
            
            // Test single permission scenarios
            Assert.areEqual(true, PermissionService.hasRequiredPermission('AdminConsoleOrganisationSetupAccessBase'), 'Valid permission should allow access');
            Assert.areEqual(false, PermissionService.hasRequiredPermission('InvalidPermission'), 'Invalid permission should deny access');
            
            // Test string cleaning scenarios
            Assert.areEqual(true, PermissionService.hasRequiredPermission('AdminConsoleOrganisationSetupAccessBase,AdminConsoleOrganisationSetupAccessBase'), 'Trailing comma should be handled');
            Assert.areEqual(true, PermissionService.hasRequiredPermission(',AdminConsoleOrganisationSetupAccessBase'), 'Leading comma should be handled');
            Assert.areEqual(true, PermissionService.hasRequiredPermission('AdminConsoleOrganisationSetupAccessBase,,'), 'Multiple commas should be handled');
            Assert.areEqual(true, PermissionService.hasRequiredPermission(' AdminConsoleOrganisationSetupAccessBase , AdminCp '), 'Extra spaces should be handled');
            Test.stopTest();
        }
    }
    
    /**
     * @description Test error handling in hasRequiredPermission
     */
    @isTest
    static void testErrorHandling() {
        System.runAs(TEST_USER_NON_ADMIN) {
            Test.startTest();
            
            TstUtil.addForcedException('PermissionServiceException');
            Boolean result = PermissionService.hasRequiredPermission('AdminConsoleOrganisationSetupAccessBase');
            
            Test.stopTest();
            
            // Verify error handling returns false
            Assert.areEqual(false, result, 'Should return false when exception occurs');
            
            // Verify error logging
            List<Nebula__Log__c> nebulaLogs = [SELECT Id FROM Nebula__Log__c WHERE Nebula__LoggedBy__c = :TEST_USER_NON_ADMIN.Id];
            Assert.areEqual(1, nebulaLogs.size(), 'Expected a log to be created');
            
            List<Nebula__LogEntry__c> nebulaLogEntries = [
                SELECT Id, Nebula__Message__c, Nebula__LoggingLevel__c 
                FROM Nebula__LogEntry__c 
                WHERE Nebula__LoggingLevel__c = 'ERROR' 
                AND Nebula__Log__c = :nebulaLogs[0].Id
                LIMIT 1
            ];
            Assert.isTrue(
                nebulaLogEntries[0].Nebula__Message__c.startsWith('Error checking required permission:'),
                'Expected Nebula log message to start with "Error checking required permission:"'
            );
        }
    }
}