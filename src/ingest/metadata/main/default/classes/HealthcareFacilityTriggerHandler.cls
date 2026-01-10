/**
 * @description Trigger Handler for HealthcareFacility object operations.
 * Handles tenant-based owner assignment and tenant ID population using
 * session cache from RecordSharingUtility.
 * @group Trigger Recipes
 * @see TriggerHandler
 * @see HealthcareFacilityService
 * @see RecordSharingUtility
**/

@namespaceAccessible
public with sharing class HealthcareFacilityTriggerHandler extends TriggerHandler {
    private List<HealthcareFacility> triggerNew;
    private List<HealthcareFacility> triggerOld;
    private Map<Id, HealthcareFacility> triggerMapNew;
    private Map<Id, HealthcareFacility> triggerMapOld;
    @testVisible
    private HealthcareFacilityService hcfService;

    /**
    * @description Custom exception class
    */
    @SuppressWarnings('PMD.EmptyStatementBlock')
    public class HealthcareFacilityTriggerHandlerException extends Exception {}

    /**
    * @description Default constructor (for production use)
    * Constructor that sets class variables based on Trigger context vars
    */
    @namespaceAccessible
    public HealthcareFacilityTriggerHandler() {
        this.hcfService = new HealthcareFacilityService();
        this.initializeHandlerDefaults();
    }

    /**
    * @description Constructor with dependency injection (for testing)
    * @param healthcareFacilityService Service instance to inject
    */
    @namespaceAccessible
    public HealthcareFacilityTriggerHandler(HealthcareFacilityService healthcareFacilityService) {
        this.hcfService = healthcareFacilityService;
        this.initializeHandlerDefaults();
    }

    /**
    * @description Initializes trigger context variables
    * Private helper to initialize trigger context variables and validate dependencies
    */
    @testVisible
    private void initializeHandlerDefaults() {
        this.triggerOld = (List<HealthcareFacility>) Trigger.old;
        this.triggerNew = (List<HealthcareFacility>) Trigger.new;
        this.triggerMapNew = (Map<Id, HealthcareFacility>) Trigger.newMap;
        this.triggerMapOld = (Map<Id, HealthcareFacility>) Trigger.oldMap;
        // validate dependencies
        if (hcfService == null){
            throw new HealthcareFacilityTriggerHandlerException('HealthcareFacilityService cannot be null');
        }
    }

    /**
    * @description population of TenantID__c field for HealthcareFacility records before insert.
    * we are not sharing record with any tenant group because HealthcareFacility have the Master-Detail relationship with Account.
    */
    @namespaceAccessible
    override public void beforeInsert() {
        this.hcfService.setTenantId(triggerNew);
    }

}