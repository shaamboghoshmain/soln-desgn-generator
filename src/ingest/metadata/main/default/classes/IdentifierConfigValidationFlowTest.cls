/**
 * @description Test class for IdentifierConfiguration_ValidateUniqueActiveCombo flow
 *              Tests the validation logic that ensures only one active IdentifierConfiguration
 *              record exists for each IdType + IdSubType combination
 * 
 * @group Test Classes
 * @see IdentifierConfiguration_ValidateUniqueActiveCombo.flow-meta.xml
 */
@IsTest
private class IdentifierConfigValidationFlowTest {
    
    private static User testUser;
    
    @TestSetup
    static void setup() {
        // Create permission set with full access to IdentifierConfiguration objects
        PermissionSet psIdentifierConfigAccess = TstUtil.createPermissionSet('IdentifierConfigAccessTest');
        TstUtil.addObjectFullPermissions(psIdentifierConfigAccess, 'th_dev__IdentifierConfiguration__c');
        TstUtil.addObjectFullPermissions(psIdentifierConfigAccess, 'th_dev__IdentifierConfigurationField__c');
        
        // Create custom user with CustomerBusinessPersona profile and assign the permission set
        testUser = TstUtil.createRunAsUser(
            TstBase.CUSTOMER_BUSINESS_PERSONA_PROFILE,
            new List<String>{'Base', 'HealthCloudFoundation', psIdentifierConfigAccess.Name},
            new Map<String, Object>{
                'Email' => 'identifierconfig.testuser@test.com'
            }
        );
    }
    
    /**
     * @description Helper method to get the test user created in @TestSetup
     */
    private static User getTestUser() {
        return [SELECT Id FROM User WHERE Email = 'identifierconfig.testuser@test.com' AND IsActive = true LIMIT 1];
    }
    
    /**
     * @description Test successful creation of first active identifier configuration
     */
    @IsTest
    static void testCreateFirstActiveConfiguration_Success() {
        System.runAs(getTestUser()) {
            Test.startTest();
        
        // Create first active configuration
        IdentifierConfiguration__c config = new IdentifierConfiguration__c(
            Name = 'Medicare Individual',
            IdType__c = 'Medicare',
            IdSubType__c = 'Individual',
            Active__c = true,
            DisplayDefault__c = true
        );
        
        insert config;
        
            Test.stopTest();
            
            // Verify record was created successfully
            IdentifierConfiguration__c inserted = [
                SELECT Id, Active__c, IdType__c, IdSubType__c
                FROM IdentifierConfiguration__c
                WHERE Id = :config.Id
            ];
            
            System.assertEquals(true, inserted.Active__c, 'Configuration should be active');
            System.assertEquals('Medicare', inserted.IdType__c, 'IdType should match');
            System.assertEquals('Individual', inserted.IdSubType__c, 'IdSubType should match');
        }
    }
    
    /**
     * @description Test that creating a duplicate active configuration for same IdType + IdSubType fails
     */
    @IsTest
    static void testCreateDuplicateActiveConfiguration_Fails() {
        System.runAs(getTestUser()) {
            // Create first active configuration
            IdentifierConfiguration__c config1 = new IdentifierConfiguration__c(
                Name = 'Medicare Individual',
                IdType__c = 'Medicare',
                IdSubType__c = 'Individual',
                Active__c = true,
                DisplayDefault__c = true
            );
            insert config1;
            
            Test.startTest();
        
        // Try to create duplicate active configuration - should fail
        IdentifierConfiguration__c config2 = new IdentifierConfiguration__c(
            Name = 'Medicare Individual Copy',
            IdType__c = 'Medicare',
            IdSubType__c = 'Individual',
            Active__c = true,
            DisplayDefault__c = false
        );
        
        Boolean errorOccurred = false;
        String errorMessage = '';
        
        try {
            insert config2;
        } catch (DmlException e) {
            errorOccurred = true;
            errorMessage = e.getMessage();
        }
        
            Test.stopTest();
            
            // Verify error occurred
            System.assert(errorOccurred, 'DML exception should have been thrown for duplicate active configuration');
            System.assert(
                errorMessage.containsIgnoreCase('active') || errorMessage.containsIgnoreCase('exists'),
                'Error message should mention duplicate active configuration. Actual: ' + errorMessage
            );
        }
    }
    
    /**
     * @description Test that multiple active configurations with different IdSubTypes are allowed
     */
    @IsTest
    static void testMultipleDifferentSubTypes_Success() {
        System.runAs(getTestUser()) {
            Test.startTest();
        
        // Create configurations with same IdType but different IdSubTypes
        List<IdentifierConfiguration__c> configs = new List<IdentifierConfiguration__c>{
            new IdentifierConfiguration__c(
                Name = 'Medicare Individual',
IdType__c = 'Medicare',
IdSubType__c = 'Individual',
Active__c = true
            ),
            new IdentifierConfiguration__c(
                Name = 'Medicare Dependent',
IdType__c = 'Medicare',
IdSubType__c = 'Dependent',
Active__c = true
            ),
            new IdentifierConfiguration__c(
                Name = 'DVA Gold Card',
IdType__c = 'DVA',
IdSubType__c = 'Gold',
Active__c = true
            )
        };
        
        insert configs;
        
            Test.stopTest();
            
            // Verify all records were created
            Integer count = [
                SELECT COUNT()
                FROM IdentifierConfiguration__c
                WHERE Active__c = true
            ];
            
            System.assertEquals(3, count, 'All three configurations with different IdType+IdSubType combinations should be created');
        }
    }
    
    /**
     * @description Test updating an active configuration to inactive succeeds
     */
    @IsTest
    static void testDeactivateConfiguration_Success() {
        System.runAs(getTestUser()) {
            // Create active configuration
            IdentifierConfiguration__c config = new IdentifierConfiguration__c(
                Name = 'Medicare Individual',
IdType__c = 'Medicare',
IdSubType__c = 'Individual',
Active__c = true
            );
            insert config;
            
            Test.startTest();
        
        // Deactivate it
        config.Active__c = false;
        update config;
        
            Test.stopTest();
            
            // Verify deactivation
            IdentifierConfiguration__c updated = [
                SELECT Active__c
                FROM IdentifierConfiguration__c
                WHERE Id = :config.Id
            ];
            
            System.assertEquals(false, updated.Active__c, 'Configuration should be inactive');
        }
    }
    
    /**
     * @description Test that after deactivating first config, can create new active config with same IdType+IdSubType
     */
    @IsTest
    static void testReactivateDifferentConfiguration_Success() {
        System.runAs(getTestUser()) {
            // Create and then deactivate first configuration
            IdentifierConfiguration__c config1 = new IdentifierConfiguration__c(
                Name = 'Medicare Individual V1',
IdType__c = 'Medicare',
IdSubType__c = 'Individual',
Active__c = true
            );
            insert config1;
            
            config1.Active__c = false;
            update config1;
            
            Test.startTest();
        
        // Create new active configuration with same IdType+IdSubType - should succeed
        IdentifierConfiguration__c config2 = new IdentifierConfiguration__c(
            Name = 'Medicare Individual V2',
IdType__c = 'Medicare',
IdSubType__c = 'Individual',
Active__c = true
        );
        
        insert config2;
        
            Test.stopTest();
            
            // Verify only one active configuration exists
            List<IdentifierConfiguration__c> activeConfigs = [
                SELECT Id, Name
                FROM IdentifierConfiguration__c
                WHERE IdType__c = 'Medicare'
                AND IdSubType__c = 'Individual'
                AND Active__c = true
            ];
            
            System.assertEquals(1, activeConfigs.size(), 'Only one active configuration should exist');
            System.assertEquals('Medicare Individual V2', activeConfigs[0].Name, 'New configuration should be active');
        }
    }
    
    /**
     * @description Test updating an existing active configuration to use duplicate IdType+IdSubType fails
     */
    @IsTest
    static void testUpdateToDuplicateCombo_Fails() {
        System.runAs(getTestUser()) {
            // Create two different active configurations
            List<IdentifierConfiguration__c> configs = new List<IdentifierConfiguration__c>{
                new IdentifierConfiguration__c(
                    Name = 'Medicare Individual',
IdType__c = 'Medicare',
IdSubType__c = 'Individual',
Active__c = true
                ),
                new IdentifierConfiguration__c(
                    Name = 'DVA Gold Card',
IdType__c = 'DVA',
IdSubType__c = 'Gold',
Active__c = true
                )
            };
            insert configs;
            
            Test.startTest();
        
        // Try to update second config to match first config's IdType+IdSubType
        configs[1].IdType__c = 'Medicare';
        configs[1].IdSubType__c = 'Individual';
        
        Boolean errorOccurred = false;
        
        try {
            update configs[1];
        } catch (DmlException e) {
            errorOccurred = true;
        }
        
            Test.stopTest();
            
            System.assert(errorOccurred, 'Update to duplicate IdType+IdSubType should fail');
        }
    }
    
    /**
     * @description Test that inactive configurations don't trigger validation
     */
    @IsTest
    static void testInactiveConfigurationsNotValidated_Success() {
        System.runAs(getTestUser()) {
            Test.startTest();
        
        // Create multiple inactive configurations with same IdType+IdSubType - should all succeed
        List<IdentifierConfiguration__c> configs = new List<IdentifierConfiguration__c>{
            new IdentifierConfiguration__c(
                Name = 'Medicare Individual V1',
IdType__c = 'Medicare',
IdSubType__c = 'Individual',
Active__c = false
            ),
            new IdentifierConfiguration__c(
                Name = 'Medicare Individual V2',
IdType__c = 'Medicare',
IdSubType__c = 'Individual',
Active__c = false
            ),
            new IdentifierConfiguration__c(
                Name = 'Medicare Individual V3',
IdType__c = 'Medicare',
IdSubType__c = 'Individual',
Active__c = false
            )
        };
        
        insert configs;
        
            Test.stopTest();
            
            // Verify all inactive records were created
            Integer count = [
                SELECT COUNT()
                FROM IdentifierConfiguration__c
                WHERE IdType__c = 'Medicare'
                AND IdSubType__c = 'Individual'
                AND Active__c = false
            ];
            
            System.assertEquals(3, count, 'Multiple inactive configurations with same IdType+IdSubType should be allowed');
        }
    }
}