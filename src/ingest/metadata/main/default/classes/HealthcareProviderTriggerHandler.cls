/**
 * @description Trigger Handler for HealthcareProvider object operations.
 * Handles tenant-based owner assignment and tenant ID population using
 * session cache from RecordSharingUtility.
 * @group Trigger Recipes
 * @see TriggerHandler
 * @see HealthcareProviderService
 * @see RecordSharingUtility
**/

@namespaceAccessible
public with sharing class HealthcareProviderTriggerHandler extends TriggerHandler {
    private List<HealthcareProvider> triggerNew;
    private List<HealthcareProvider> triggerOld;
    private Map<Id, HealthcareProvider> triggerMapNew;
    private Map<Id, HealthcareProvider> triggerMapOld;

    /**
    * @description Custom exception class
    */
    @SuppressWarnings('PMD.EmptyStatementBlock')
    public class HealthcareProviderTriggerHandlerException extends Exception {}

    /**
    * @description Constructor that sets class variables based on Trigger
    * context vars
    */
    @namespaceAccessible
    public HealthcareProviderTriggerHandler() {
        this.triggerOld = (List<HealthcareProvider>) Trigger.old;
        this.triggerNew = (List<HealthcareProvider>) Trigger.new;
        this.triggerMapNew = (Map<Id, HealthcareProvider>) Trigger.newMap;
        this.triggerMapOld = (Map<Id, HealthcareProvider>) Trigger.oldMap;
    }

    /**
    * @description Handles tenant-based owner assignment and tenant ID population
    * for HealthcareProvider records before insert.
    */
    override public void beforeInsert() {
        HealthcareProviderService.setRecordOwnership(triggerNew);
    }

    /**
    * @description Handles tenant-based owner assignment and tenant ID population
    * for HealthcareProvider records before update.
    */
    override public void afterInsert() {
        HealthcareProviderService.createRecordSharing(triggerNew);
    }
}