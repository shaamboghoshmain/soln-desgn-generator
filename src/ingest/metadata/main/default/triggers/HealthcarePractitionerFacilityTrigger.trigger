trigger HealthcarePractitionerFacilityTrigger on HealthcarePractitionerFacility(
    before insert,
    after insert,
    before update,
    after update,
    before delete,
    after delete,
    after undelete
) {
    // Check if user has permission to skip all triggers
    new MetadataTriggerHandler().run();
}