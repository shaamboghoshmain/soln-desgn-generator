/**
 * @description Unit test class for HealthcareFacilityTriggerHandler
 * Tests each trigger context method individually following unit testing best practices
 * Uses TestDouble pattern to mock dependencies and verify method orchestration.
 * Future trigger context tests if they're planned but not yet implemented.
 * @group Unit Tests
 * @see HealthcareFacilityTriggerHandler
 * @see HealthcareFacilityService
 */
@isTest
private class HealthcareFacilityTriggerHandlerTest {

    /**
     * @description Tests the custom exception class
     */
    @isTest
    static void testCustomException() {
        Exception testException = new HealthcareFacilityTriggerHandler.HealthcareFacilityTriggerHandlerException('Test exception');
        System.assertNotEquals(null, testException, 'Exception should be instantiated');
        System.assertEquals('Test exception', testException.getMessage(), 'Exception message should match');
    }

    /**
     * @description Tests beforeInsert trigger context
     * Verifies that setTenantId method is called once during beforeInsert
     */
    @isTest
    static void testBeforeInsert() {
        // Arrange: Set up stub and handler
        TestDouble stub = getHealthcareFacilityServiceStub();
        HealthcareFacilityTriggerHandler handler = getHealthcareFacilityTriggerHandlerWithStub(
            stub,
            'before insert'
        );

        // Act: Execute the trigger method
        Test.startTest();
        handler.beforeInsert();
        Test.stopTest();

        // Assert: Verify expected methods were called
        System.Assert.areEqual(1, stub.timesMethodCalled('setTenantId'),
            'Expected setTenantId to be called 1 time');
    }

    @isTest
    static void testForDeafultConstructor() {
        // Arrange: Create handler without dependency injection
        HealthcareFacilityTriggerHandler handler = new HealthcareFacilityTriggerHandler();
        // Assert: Verify default constructor is used
        Assert.isInstanceOfType(handler, HealthcareFacilityTriggerHandler.class, 'HealthcareFacilityTriggerHandler should be instantiated');
        Assert.isInstanceOfType(handler.hcfService, HealthcareFacilityService.class, 'HealthcareFacilityService should be instantiated');
    }

    @isTest
    static void testForMissingDependency() {
        // Assert: Verify exception is thrown
        try{
            new HealthcareFacilityTriggerHandler(null);
            Assert.fail('HealthcareFacilityTriggerHandler should throw an exception if the dependency is null');
        }
        catch(HealthcareFacilityTriggerHandler.HealthcareFacilityTriggerHandlerException e){
            System.assertEquals('HealthcareFacilityService cannot be null', e.getMessage(), 'HealthcareFacilityTriggerHandler should throw an exception if the dependency is null');
        }
    }

    /**
     * @description Creates and configures TestDouble stub for HealthcareFacilityService
     * Tracks all methods that the trigger handler calls
     * @return TestDouble Configured stub instance
     */
    private static TestDouble getHealthcareFacilityServiceStub() {
        // Create stub for the service class
        TestDouble stub = new TestDouble(HealthcareFacilityService.class);

        // Track setTenantId method
        TestDouble.Method stubbedSetTenantId = new TestDouble.Method('setTenantId')
            .returning(null);
        stub.track(stubbedSetTenantId);

        return stub;
    }

    /**
     * @description Creates HealthcareFacilityTriggerHandler with injected stub
     * Sets the trigger context for testing
     * @param stub TestDouble stub to inject
     * @param context Trigger context to simulate (e.g., 'before insert')
     * @return HealthcareFacilityTriggerHandler Handler instance with stub
     */
    private static HealthcareFacilityTriggerHandler getHealthcareFacilityTriggerHandlerWithStub(
        TestDouble stub,
        String context
    ) {
        // Inject the stub into the handler via constructor
        HealthcareFacilityTriggerHandler handler = new HealthcareFacilityTriggerHandler(
            (HealthcareFacilityService) stub.generate()
        );

        // Set the trigger context (e.g., 'before insert', 'after update')
        handler.setTriggerContext(context);

        return handler;
    }
}