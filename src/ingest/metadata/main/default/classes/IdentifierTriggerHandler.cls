/**
 * @description Trigger Handler for Identifier object operations.
 * Handles tenant-based owner assignment and tenant ID population using
 * session cache from RecordSharingUtility.
 * Medicare Provider Number Validation
 * @group Trigger Recipes
 * @see TriggerHandler
 * @see IdentifierService
 * @see RecordSharingUtility
**/

@namespaceAccessible
public with sharing class IdentifierTriggerHandler extends TriggerHandler {
    private List<Identifier> triggerNew;
    private List<Identifier> triggerOld;
    private Map<Id, Identifier> triggerMapNew;
    private Map<Id, Identifier> triggerMapOld;

    /**
    * @description Custom exception class
    */
    @SuppressWarnings('PMD.EmptyStatementBlock')
    public class IdentifierTriggerHandlerException extends Exception {}

    /**
    * @description Constructor that sets class variables based on Trigger
    * context vars
    */
    @namespaceAccessible
    public IdentifierTriggerHandler() {
        this.triggerOld = (List<Identifier>) Trigger.old;
        this.triggerNew = (List<Identifier>) Trigger.new;
        this.triggerMapNew = (Map<Id, Identifier>) Trigger.newMap;
        this.triggerMapOld = (Map<Id, Identifier>) Trigger.oldMap;
    }

    /**
    * @description population of TenantID__c field for Identifier records before insert.
    * we are not sharing record with any tenant group because Identifier have the Master-Detail relationship.
    */
    @namespaceAccessible
    override public void beforeInsert() {
        IdentifierService.validateIdentifierRegex(triggerNew);
        IdentifierService.validateMedicareProviderIdentifier(triggerNew);
        IdentifierService.setTenantId(triggerNew);
    }
    
    /**
    * @description Regex validation on ID value of Identifier records before update
    */
    @namespaceAccessible
    override public void beforeUpdate() {
        IdentifierService.validateIdentifierRegex(triggerNew);
    }

}