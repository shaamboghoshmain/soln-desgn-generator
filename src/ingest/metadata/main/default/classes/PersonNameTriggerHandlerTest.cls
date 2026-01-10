/**
 * @description Unit test class for PersonNameHelper
 * Tests each method individually following unit testing best practices
 * 
 * @group Unit Tests
 * @see PersonNameHelper
 */
@isTest
private class PersonNameTriggerHandlerTest {

    @isTest
    static void testbeforeInsert() {
        TestDouble stub = getPersonNameHelperStub();
        PersonNameTriggerHandler personNameTriggerHandler = getPersonNameTriggerHandlerWithStub(stub, 'before insert');
        Test.startTest();
        personNameTriggerHandler.beforeInsert();
        Test.stopTest();

        System.Assert.areEqual(1, stub.timesMethodCalled('validateLastName'), 'Expected validateLastName to be called 1 time');
        System.Assert.areEqual(1, stub.timesMethodCalled('populateFullNames'), 'Expected populateFullNames to be called 1 time');
        System.Assert.areEqual(1, stub.timesMethodCalled('validateOfficialNames'), 'Expected validateOfficialNames to be called 1 time');
        System.Assert.areEqual(1, stub.timesMethodCalled('checkAnonymousName'), 'Expected checkAnonymousName to be called 1 time');
        System.Assert.areEqual(1, stub.timesMethodCalled('setRecordOwnership'), 'Expected setRecordOwnership to be called 1 time');
    }

    @isTest
    static void testbeforeUpdate() {
        TestDouble stub = getPersonNameHelperStub();
        PersonNameTriggerHandler personNameTriggerHandler = getPersonNameTriggerHandlerWithStub(stub, 'before update');
        Test.startTest();
        personNameTriggerHandler.beforeUpdate();
        Test.stopTest();

        System.Assert.areEqual(1, stub.timesMethodCalled('preventNameUsageTypeChange'), 'Expected preventNameUsageTypeChange to be called 1 time');
    }

    @isTest
    static void testafterInsert() {
        TestDouble stub = getPersonNameHelperStub();
        PersonNameTriggerHandler personNameTriggerHandler = getPersonNameTriggerHandlerWithStub(stub, 'after insert');
        Test.startTest();
        personNameTriggerHandler.afterInsert();
        Test.stopTest();

        System.Assert.areEqual(1, stub.timesMethodCalled('PersonNameSync'), 'Expected PersonNameSync to be called 1 time');
        System.Assert.areEqual(1, stub.timesMethodCalled('managePseudonym'), 'Expected managePseudonym to be called 1 time');
    }

    @isTest
    static void testafterUpdate() {
        TestDouble stub = getPersonNameHelperStub();
        PersonNameTriggerHandler personNameTriggerHandler = getPersonNameTriggerHandlerWithStub(stub, 'after update');
        Test.startTest();
        personNameTriggerHandler.afterUpdate();
        Test.stopTest();

        System.Assert.areEqual(1, stub.timesMethodCalled('PersonNameSync'), 'Expected PersonNameSync to be called 1 time');
        System.Assert.areEqual(1, stub.timesMethodCalled('managePseudonym'), 'Expected managePseudonym to be called 1 time');
    }
    
    private static TestDouble getPersonNameHelperStub() {
        TestDouble stub = new TestDouble(PersonNameHelper.class);
        TestDouble.Method stubbedValidateLastName = new TestDouble.Method('validateLastName').returning(null);
        stub.track(stubbedValidateLastName);

        TestDouble.Method stubbedPopulateFullNames = new TestDouble.Method('populateFullNames').returning(null);
        stub.track(stubbedPopulateFullNames);

        TestDouble.Method stubbedValidateOfficialNames = new TestDouble.Method('validateOfficialNames').returning(null);
        stub.track(stubbedValidateOfficialNames);

        TestDouble.Method stubbedCheckAnonymousName = new TestDouble.Method('checkAnonymousName').returning(null);
        stub.track(stubbedCheckAnonymousName);

        TestDouble.Method stubbedSetRecordOwnership = new TestDouble.Method('setRecordOwnership').returning(null);
        stub.track(stubbedSetRecordOwnership);

        TestDouble.Method stubbedPreventNameUsageTypeChange = new TestDouble.Method('preventNameUsageTypeChange').returning(null);
        stub.track(stubbedPreventNameUsageTypeChange);

        TestDouble.Method stubbedPersonNameSync = new TestDouble.Method('PersonNameSync').returning(null);
        stub.track(stubbedPersonNameSync);

        TestDouble.Method stubbedManagePseudonym = new TestDouble.Method('managePseudonym').returning(null);
        stub.track(stubbedManagePseudonym);

        return stub;
    }

    private static PersonNameTriggerHandler getPersonNameTriggerHandlerWithStub(TestDouble stub, String context) {

        PersonNameTriggerHandler personNameTriggerHandler = new PersonNameTriggerHandler(
            (PersonNameHelper) stub.generate()
        );

        personNameTriggerHandler.setTriggerContext(context);

        return personNameTriggerHandler;
    }
}