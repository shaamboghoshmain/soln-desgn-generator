/**
 * @description This class contains unit tests for validating the behavior of TenantSharingCacheWrapper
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
private class TenantSharingCacheWrapperTest {

    /**
     * @description  This is used to test the constructor that have three parameters and this test method is providing the valid parameter values
     */
    @isTest
    static void testConstructorWithThreeValidParameters() {
        // Arrange
        String testTenantId = 'TestTenant123';
        Id testGroupId = FflibIdGenerator.generate(Group.SObjectType);
        Id testTenantRecordSFId = FflibIdGenerator.generate(Tenant__c.SObjectType);
        
        // Act
        Test.startTest();
        TenantSharingCacheWrapper wrapper = new TenantSharingCacheWrapper(testTenantId, testGroupId, testTenantRecordSFId);
        Test.stopTest();
        
        // Assert
        System.assertEquals(testTenantId, wrapper.getTenantId(), 'Tenant ID should match the provided value');
        System.assertEquals(testGroupId, wrapper.getDefaultPublicGroupId(), 'Default public group ID should match the provided value');
        System.assertNotEquals(null, wrapper.getLastModified(), 'Last modified should be set to current time');
        System.assertEquals(testTenantRecordSFId, wrapper.getTenantRecordSFId(), 'Tenant record SF ID should match the provided value');
    }

    /**
     * @description  This is used to test the constructor that have two parameters and this test method is providing the valid parameter values
     * This is used to test the constructor that have two parameters
     */
    @isTest
    static void testConstructorWithTwoValidParameters() {
        // Arrange
        String testTenantId = 'TestTenant456';
        Id testTenantRecordSFId = FflibIdGenerator.generate(Tenant__c.SObjectType);
        // Act
        Test.startTest();
        TenantSharingCacheWrapper wrapper = new TenantSharingCacheWrapper(testTenantId, testTenantRecordSFId);
        Test.stopTest();
        
        // Assert
        System.assertEquals(testTenantId, wrapper.getTenantId(), 'Tenant ID should match the provided value');
        System.assertEquals(null, wrapper.getDefaultPublicGroupId(), 'Default public group ID should be null');
        System.assertNotEquals(null, wrapper.getLastModified(), 'Last modified should be set to current time');
        System.assertEquals(testTenantRecordSFId, wrapper.getTenantRecordSFId(), 'Tenant record SF ID should match the provided value');
    }

    /**
     * @description  This is used to test the constructor that have three parameters and this test method is providing the null in parameter values
     */
    @isTest
    static void testConstructorWithThreeInValidParameters() {
        // Arrange
        String testTenantId = null;
        Id testGroupId = null;
        Id testOwnerId = null;
        
        // Act
        Test.startTest();
        TenantSharingCacheWrapper wrapper = new TenantSharingCacheWrapper(testTenantId, testGroupId, testOwnerId);
        Test.stopTest();
        
        // Assert
        System.assertEquals(null, wrapper.getTenantId(), 'Tenant ID should be null');
        System.assertEquals(null, wrapper.getDefaultPublicGroupId(), 'Default public group ID should be null');
        System.assertNotEquals(null, wrapper.getLastModified(), 'Last modified should be set to current time');
    }

    /**
     * @description This is used to test the constructor that have two parameters and this test method is providing the null in parameter values
     */
    @isTest
    static void testConstructorWithTwoInValidParameters() {
        // Arrange
        String testTenantId = null;
        Id testOwnerId = null;
        
        // Act
        Test.startTest();
        TenantSharingCacheWrapper wrapper = new TenantSharingCacheWrapper(testTenantId, testOwnerId);
        Test.stopTest();
        
        // Assert
        System.assertEquals(null, wrapper.getTenantId(), 'Tenant ID should be null');
        System.assertEquals(null, wrapper.getDefaultPublicGroupId(), 'Default public group ID should be null');
        System.assertNotEquals(null, wrapper.getLastModified(), 'Last modified should be set to current time');
    }

    /**
     * @description Test getter and setter for tenantId
     */
    @isTest
    static void testTenantIdGetterSetter() {
        // Arrange
        TenantSharingCacheWrapper wrapper = new TenantSharingCacheWrapper('InitialTenant', FflibIdGenerator.generate(User.SObjectType));
        String newTenantId = 'UpdatedTenant123';
        
        // Act
        Test.startTest();
        wrapper.setTenantId(newTenantId);
        String retrievedTenantId = wrapper.getTenantId();
        Test.stopTest();
        
        // Assert
        System.assertEquals(newTenantId, retrievedTenantId, 'Tenant ID should be updated and retrieved correctly');
    }

    /**
     * @description Test getter and setter for defaultPublicGroupId
     */
    @isTest
    static void testDefaultPublicGroupIdGetterSetter() {
        // Arrange
        TenantSharingCacheWrapper wrapper = new TenantSharingCacheWrapper('TestTenant', FflibIdGenerator.generate(User.SObjectType));
        Id newGroupId = FflibIdGenerator.generate(Group.SObjectType);
        
        // Act
        Test.startTest();
        wrapper.setDefaultPublicGroupId(newGroupId);
        Id retrievedGroupId = wrapper.getDefaultPublicGroupId();
        Test.stopTest();
        
        // Assert
        System.assertEquals(newGroupId, retrievedGroupId, 'Default public group ID should be updated and retrieved correctly');
    }


    /**
     * @description Test getter and setter for lastModified
     */
    @isTest
    static void testLastModifiedGetterSetter() {
        // Arrange
        TenantSharingCacheWrapper wrapper = new TenantSharingCacheWrapper('TestTenant', FflibIdGenerator.generate(User.SObjectType));
        DateTime originalLastModified = wrapper.getLastModified();
        DateTime newLastModified = DateTime.now().addDays(1);
        
        // Act
        Test.startTest();
        wrapper.setLastModified(newLastModified);
        DateTime retrievedLastModified = wrapper.getLastModified();
        Test.stopTest();
        
        // Assert
        System.assertEquals(newLastModified, retrievedLastModified, 'Last modified should be updated and retrieved correctly');
        System.assertNotEquals(originalLastModified, retrievedLastModified, 'Last modified should be different from original value');
    }

    /**
     * @description Test getter and setter for tenantRecordSFId
     */
    @isTest
    static void testTenantRecordSFIdGetterSetter() {
        // Arrange
        TenantSharingCacheWrapper wrapper = new TenantSharingCacheWrapper('TestTenant', FflibIdGenerator.generate(User.SObjectType));
        Id newTenantRecordSFId = FflibIdGenerator.generate(Tenant__c.SObjectType);
        
        // Act
        Test.startTest();
        wrapper.setTenantRecordSFId(newTenantRecordSFId);
        Id retrievedTenantRecordSFId = wrapper.getTenantRecordSFId();
        Test.stopTest();
        
        // Assert
        System.assertEquals(newTenantRecordSFId, retrievedTenantRecordSFId, 'Tenant record SF ID should be updated and retrieved correctly');
    }

    /**
     * @description Test setting null values for all properties
     */
    @isTest
    static void testSettingNullValues() {
        // Arrange
        TenantSharingCacheWrapper wrapper = new TenantSharingCacheWrapper('TestTenant', FflibIdGenerator.generate(Group.SObjectType), FflibIdGenerator.generate(User.SObjectType));
        wrapper.setTenantRecordSFId(FflibIdGenerator.generate(Tenant__c.SObjectType));
        
        // Act
        Test.startTest();
        wrapper.setTenantId(null);
        wrapper.setDefaultPublicGroupId(null);
        //wrapper.setRecordOwnerUserId(null);
        wrapper.setTenantRecordSFId(null);
        wrapper.setLastModified(null);
        Test.stopTest();
        
        // Assert
        System.assertEquals(null, wrapper.getTenantId(), 'Tenant ID should be null');
        System.assertEquals(null, wrapper.getDefaultPublicGroupId(), 'Default public group ID should be null');
        System.assertEquals(null, wrapper.getTenantRecordSFId(), 'Tenant record SF ID should be null');
        System.assertEquals(null, wrapper.getLastModified(), 'Last modified should be null');
    }

    /**
     * @description Test that lastModified is automatically set during construction
     */
    @isTest
    static void testLastModifiedAutoSet() {
        // Arrange
        DateTime beforeConstruction = DateTime.now();
        
        // Act
        Test.startTest();
        TenantSharingCacheWrapper wrapper = new TenantSharingCacheWrapper('TestTenant', FflibIdGenerator.generate(User.SObjectType));
        DateTime afterConstruction = DateTime.now();
        Test.stopTest();
        
        // Assert
        DateTime lastModified = wrapper.getLastModified();
        System.assert(lastModified >= beforeConstruction, 'Last modified should be set to a time after construction started');
        System.assert(lastModified <= afterConstruction, 'Last modified should be set to a time before construction ended');
    }

    /**
     * @description Test multiple wrapper instances have independent state
     */
    @isTest
    static void testMultipleInstancesIndependentState() {
        // Arrange
        String tenantId1 = 'Tenant1';
        String tenantId2 = 'Tenant2';
        Id ownerId1 = FflibIdGenerator.generate(User.SObjectType);
        Id ownerId2 = FflibIdGenerator.generate(User.SObjectType);
        
        // Act
        Test.startTest();
        TenantSharingCacheWrapper wrapper1 = new TenantSharingCacheWrapper(tenantId1, ownerId1);
        TenantSharingCacheWrapper wrapper2 = new TenantSharingCacheWrapper(tenantId2, ownerId2);
        
        // Modify wrapper1
        wrapper1.setTenantId('ModifiedTenant1');
        wrapper1.setDefaultPublicGroupId(FflibIdGenerator.generate(Group.SObjectType));
        Test.stopTest();
        
        // Assert
        System.assertEquals('ModifiedTenant1', wrapper1.getTenantId(), 'Wrapper1 tenant ID should be modified');
        System.assertEquals(tenantId2, wrapper2.getTenantId(), 'Wrapper2 tenant ID should remain unchanged');
        System.assertNotEquals(null, wrapper1.getDefaultPublicGroupId(), 'Wrapper1 should have group ID set');
        System.assertEquals(null, wrapper2.getDefaultPublicGroupId(), 'Wrapper2 should not have group ID set');
    }

    /**
     * @description Test edge case with empty string values
     */
    @isTest
    static void testEmptyStringValues() {
        // Arrange
        String emptyTenantId = '';
        
        // Act
        Test.startTest();
        TenantSharingCacheWrapper wrapper = new TenantSharingCacheWrapper(emptyTenantId, FflibIdGenerator.generate(User.SObjectType));
        wrapper.setTenantId('');
        Test.stopTest();
        
        // Assert
        System.assertEquals('', wrapper.getTenantId(), 'Empty string tenant ID should be preserved');
    }

    /**
     * @description Test comprehensive scenario with all properties being set and retrieved
     */
    @isTest
    static void testComprehensiveScenario() {
        // Arrange
        String tenantId = 'ComprehensiveTestTenant';
        Id groupId = FflibIdGenerator.generate(Group.SObjectType);
        Id ownerId = FflibIdGenerator.generate(User.SObjectType);
        Id tenantRecordSFId = FflibIdGenerator.generate(Tenant__c.SObjectType);
        DateTime customLastModified = DateTime.now().addHours(2);
        
        // Act
        Test.startTest();
        TenantSharingCacheWrapper wrapper = new TenantSharingCacheWrapper(tenantId, groupId, ownerId);
        
        // Set additional properties
        wrapper.setTenantRecordSFId(tenantRecordSFId);
        wrapper.setLastModified(customLastModified);
        
        // Retrieve all values
        String retrievedTenantId = wrapper.getTenantId();
        Id retrievedGroupId = wrapper.getDefaultPublicGroupId();
        Id retrievedTenantRecordSFId = wrapper.getTenantRecordSFId();
        DateTime retrievedLastModified = wrapper.getLastModified();
        Test.stopTest();
        
        // Assert
        System.assertEquals(tenantId, retrievedTenantId, 'All properties should be set and retrieved correctly');
        System.assertEquals(groupId, retrievedGroupId, 'All properties should be set and retrieved correctly');
        System.assertEquals(tenantRecordSFId, retrievedTenantRecordSFId, 'All properties should be set and retrieved correctly');
        System.assertEquals(customLastModified, retrievedLastModified, 'All properties should be set and retrieved correctly');
    }
}