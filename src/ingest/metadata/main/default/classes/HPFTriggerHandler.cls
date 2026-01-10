/**
 * @description Trigger Handler for HealthcarePractitionerFacility object operations.
 * Handles tenant-based owner assignment and tenant ID population using
 * session cache from RecordSharingUtility.
 * @group Trigger Recipes
 * @see TriggerHandler
 * @see HealthcarePractitionerFacilityService
 * @see RecordSharingUtility
**/

@namespaceAccessible
public without sharing class HPFTriggerHandler extends TriggerHandler {
    private List<HealthcarePractitionerFacility> triggerNew;
    private List<HealthcarePractitionerFacility> triggerOld;
    private Map<Id, HealthcarePractitionerFacility> triggerMapNew;
    private Map<Id, HealthcarePractitionerFacility> triggerMapOld;

    /**
    * @description Custom exception class
    */
    @SuppressWarnings('PMD.EmptyStatementBlock')
    public class HPFTriggerHandlerException extends Exception {}

    /**
    * @description Constructor that sets class variables based on Trigger
    * context vars
    */
    @namespaceAccessible
    public HPFTriggerHandler() {
        this.triggerOld = (List<HealthcarePractitionerFacility>) Trigger.old;
        this.triggerNew = (List<HealthcarePractitionerFacility>) Trigger.new;
        this.triggerMapNew = (Map<Id, HealthcarePractitionerFacility>) Trigger.newMap;
        this.triggerMapOld = (Map<Id, HealthcarePractitionerFacility>) Trigger.oldMap;
    }

    /**
    * @description Handles tenant-based owner assignment and tenant ID population
    * for HealthcarePractitionerFacility records before insert.
    */
    override public void beforeInsert() {
        HealthcarePractitionerFacilityService.setRecordOwnership(triggerNew);
    }

    /**
    * @description Handles tenant-based group sharing for HealthcarePractitionerFacility 
    * records after insert.
    */
    override public void afterInsert() {
        HealthcarePractitionerFacilityService.createRecordSharing(triggerNew);
    }
    
}