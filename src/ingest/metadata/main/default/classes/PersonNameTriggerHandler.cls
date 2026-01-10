/**
 * @description Trigger handler for PersonName object
 * 
 * SECURITY MODEL: with sharing
 * This class uses 'with sharing' to respect user permissions.
 * PersonName records are assigned to the org-level record owner through
 * RecordSharingUtility (without sharing) which handles permission bypass.
 * 
 * @see PersonNameHelper
 * @see RecordSharingUtility
 * @see TriggerHandler
 */
@namespaceAccessible
public with sharing class PersonNameTriggerHandler extends TriggerHandler {
    
    private List<PersonName> triggerNew;
    private List<PersonName> triggerOld;
    private Map<Id, PersonName> triggerMapNew;
    private Map<Id, PersonName> triggerMapOld;
    private PersonNameHelper personNameHelper;
    
    @namespaceAccessible
    public PersonNameTriggerHandler(PersonNameHelper personNameHelper) {
        this.personNameHelper = personNameHelper;
        this.initializeHandlerDefaults();
    }

    @namespaceAccessible
    public PersonNameTriggerHandler() {
        this.personNameHelper = new PersonNameHelper();
        this.initializeHandlerDefaults();
    }

    private void initializeHandlerDefaults() {
        this.triggerOld = (List<PersonName>) Trigger.old;
        this.triggerNew = (List<PersonName>) Trigger.new;
        this.triggerMapNew = (Map<Id, PersonName>) Trigger.newMap;
        this.triggerMapOld = (Map<Id, PersonName>) Trigger.oldMap;
        // Set maximum loop count to 1 to prevent recursion
        this.setMaxLoopCount(1);
    }

    // Always Runs before insert and before update (and before delete as well)
   
    //@namespaceAccessible
    override  public void beforeInsert() {
        this.personNameHelper.validateLastName(triggerNew);
        // Populate FullName field using name components
        this.personNameHelper.populateFullNames(triggerNew);
        // Validate Official Names - only one per person
        this.personNameHelper.validateOfficialNames(triggerNew);
        // Validate Anonymous Names - only one per person
        this.personNameHelper.checkAnonymousName(triggerNew, null);
        // Assign record owner to PersonName records via PersonNameServiceLayer
        this.personNameHelper.setRecordOwnership(triggerNew);
       
    }

    override public void beforeUpdate() {
        // Prevent NameUsageType field changes
        this.personNameHelper.preventNameUsageTypeChange(triggerNew, triggerMapOld);
        // Validate Last Name is required
        this.personNameHelper.validateLastName(triggerNew);
        // Populate FullName field using name components
        this.personNameHelper.populateFullNames(triggerNew);
        // Validate Official Names - only one per person
        this.personNameHelper.validateOfficialNames(triggerNew);
        // Validate Anonymous Names - only one per person
        this.personNameHelper.checkAnonymousName(triggerNew, triggerMapOld);
    }
    
    override public void afterInsert() {
        // Sync PersonName changes to Patient records
        this.personNameHelper.PersonNameSync(triggerNew, triggerMapOld);
        // Manage Pseudonym updates to Contact records
        this.personNameHelper.managePseudonym(triggerNew, triggerMapOld);
    }

    override public void afterUpdate() {
        // Sync PersonName changes to Patient records
        this.personNameHelper.PersonNameSync(triggerNew, triggerMapOld);
        // Manage Pseudonym updates to Contact records
        this.personNameHelper.managePseudonym(triggerNew, triggerMapOld);
    }
}