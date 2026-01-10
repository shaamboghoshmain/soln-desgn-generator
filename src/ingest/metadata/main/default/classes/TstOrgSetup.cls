/**
 * @description Utility class for org setup operations in test classes
 * Provides reusable methods for test data setup following Salesforce Test Framework standards
 * @group Test Utilities
 * @author Generated using Salesforce Apex Test Framework
 * @date 2025
 * @version 1.0
 */
@isTest
public without sharing class TstOrgSetup {
    
    /* @description Delete Feature Template
    */
    public static void deleteFeatureTemplate(){
        Database.delete([ SELECT Id FROM Feature__c WHERE IsTemplate__c = TRUE WITH SYSTEM_MODE ]); 
    }

    /* @description Delete Persona Template
    */
    public static void deletePersonaTemplate(){
        Database.delete([ SELECT Id FROM Persona__c WHERE IsTemplate__c = TRUE WITH SYSTEM_MODE ]); 
    }
    
    /* @description Delete Persona Template
    * @param userPersona UserPersona__c record to insert
    */
    public static void insertPersonaRecord(UserPersona__c userPersona){
        database.insert(userPersona, true, AccessLevel.SYSTEM_MODE);
    }

    /* @description Get Persona Records
    * @param userExternalId User External ID
    * @return List of UserPersona__c records
    */
    public static List<UserPersona__c> getPersonaRecord(String userExternalId){
        return [SELECT Id, Status__c, PersonAccount__c FROM UserPersona__c WHERE User__r.ExternalId__c =: userExternalId WITH SYSTEM_MODE];
    }
    
    /* @description Get Group Records
    * @param tenantId Tenant External ID
    * @return Group Record
    */
    public static Group getGroupRecord(String tenantId){
        String groupName = tenantId + 'DefaultTenantLevel';
        return [SELECT Id FROM Group WHERE Name =: groupName WITH SYSTEM_MODE LIMIT 1];
    }
}