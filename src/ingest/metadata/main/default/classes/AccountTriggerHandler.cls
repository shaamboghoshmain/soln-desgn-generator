/**
 * @description Demonstrates how to construct a TriggerHandler using the
 * trigger handler framework found in Shared Code/TriggerHandler.cls
 * @group Trigger Recipes
 * @see TriggerHandler
 * @see AccountServiceLayer
**/

 @namespaceAccessible
 public with sharing class AccountTriggerHandler extends TriggerHandler {
     private List<Account> triggerNew;
     private List<Account> triggerOld;
     private Map<Id, Account> triggerMapNew;
     private Map<Id, Account> triggerMapOld;

     /**
     * @description Static variable to control recursion for Account trigger
     * Used to prevent infinite loops when updating accounts from within the trigger
     */
     private static Boolean checkAccountRecursion = false;

    /**
    * @description Custom exception class
    */
    @SuppressWarnings('PMD.EmptyStatementBlock')
    public class AccountTriggerHandlerException extends Exception {}
 
    /**
    * @description Constructor that sets class variables based on Trigger
    * context vars
    */
    @namespaceAccessible
    public AccountTriggerHandler() {
        this.triggerOld = (List<Account>) Trigger.old;
        this.triggerNew = (List<Account>) Trigger.new;
        this.triggerMapNew = (Map<Id, Account>) Trigger.newMap;
        this.triggerMapOld = (Map<Id, Account>) Trigger.oldMap;
    }

    /**
    * @description Assigns owner to Person Accounts based on Tenant ID criteria
    * It will populate the OwnerId and TenantID__c fields for the Person Accounts
    * @param accounts List of Account records to process
    */
    @namespaceAccessible
    override public void beforeInsert() {
        AccountServiceLayer.setRecordOwnership(triggerNew);
    }

        /**
    * @description Handles tenant-based group sharing for person accounts.
    * First initializes person accounts, then processes sharing.
    * Generates internal Patient IDs with recursion control after accounts are inserted.
    */
    @namespaceAccessible
    override public void afterInsert() {
        PatientNameHelper.PatientNameSync(triggerNew, triggerMapOld);

        //* Create record sharing
        AccountServiceLayer.createRecordSharing(triggerNew);
        
        // Generate internal Patient IDs with recursion control
        if (!checkAccountRecursion) {
            checkAccountRecursion = true;
            InternalIDGeneratorHelper.internalIDGenerator(triggerNew);
            checkAccountRecursion = false;
        }
        
        Nebula.Logger.saveLog();
    }

    @namespaceAccessible
    override public void afterUpdate() {
        PatientNameHelper.PatientNameSync(triggerNew, triggerMapOld);
    }

}