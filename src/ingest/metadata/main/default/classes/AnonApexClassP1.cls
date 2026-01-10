/**
 * @description Demonstrates AnonApexClassP1 class 
 * is specific to the anonymous apex scripts methods used in the org. 
 * These will be used for executing anonymous Apex code. 
 * Call the Apex Method you have implemented in AnonApex Class from your script.
 */

 @SuppressWarnings('PMD.AvoidGlobalModifier, PMD.EmptyStatementBlock')
 global with sharing class AnonApexClassP1 {
     
     /**
      * @description Custom exception for anonymous apex execution errors
      */
     public class AnonApexException extends Exception {}
     
     /**
      * @description Constructor of class
      */
     @SuppressWarnings('PMD.EmptyStatementBlock')
     global AnonApexClassP1(){
         // Constructor intentionally left blank
     }
     
 
     /**
      * @description Method to upsert persona and feature templates
      * @param featureJson
      * @param personaJson
      */
     global static void orgLevelSetup(String featureJson, String personaJson) {
         CreateFeatureAndPersonaService.upsertFeaturesAndPersonas(featureJson, personaJson);
     }
 
     /**
      * @description Method to create org-level record owner user
      *              This method should be called as part of org setup
      * @param orgLevelRecordOwnerSetupStr JSON string containing org-level record owner setup data
      */
     global static void createOrgLevelRecordOwner(String orgLevelRecordOwnerSetupStr) {
         CreateOrgRecordOwnerService.createOrgLevelRecordOwner(orgLevelRecordOwnerSetupStr);
     }
     
     /**
      * @description Method to Upserts Tenant as per deploy-settings
      *              Insert Public Group by refering Feature templates
      *              Upserts related Features by cloning Feature templates
      *              Upserts related Personas by cloning Persona templates
      *              Creates Organisation Account and HealthcareProvider
      *              Returns Success status with tenant Id, No. of Features Created, No. of Personas Created, No. of Accounts Created, No. of HealthcareProviders Created
      * @param tenantConfig TenantSetupConfiguration object containing all setup parameters
      */
     
     global static void configureTenantAdminSetup(TenantSetupConfiguration tenantConfig) {
         TenantSetupService.configureTenantSetupStep1(tenantConfig);
     }
 
     /**
      * @description Method to Insert Tenant Admin User as per deploy-settings
      *              Assign Permission Set Groups to Tenant Admin User refering to Tenant Personas
      *              Add Tenant Admin User to Public Group refering to Tenant Features
      *              Returns Success status with 
      *                  Flags - adminUserCreated 
      *                  Count - numberOfAdminPublicGroupMembersCreated
      * @param tenantId
      * @param tenantAdminUserSetupStr
      */
     global static void setupTenantAdminUser(String tenantId, String tenantAdminUserSetupStr) {
         TenantAdminSetupService.configureTenantSetupStep2(tenantId, tenantAdminUserSetupStr);
     }
 
     /**
      * @description Method to Insert User Persona for Tenant Admin User as per deploy-settings
      *              Returns Success status with tenant Id, numberOfUserPersonasCreated
      * @param tenantId
      * @param tenantAdminUserSetupStr
      */
     global static void createTenantAdminUserPersonas(String tenantId, String tenantAdminUserSetupStr, TenantSetupConfiguration tenantConfig) {
         TenantAdminSetupService.configureTenantSetupStep3(tenantId, tenantAdminUserSetupStr, tenantConfig);
     }
 
     /**
      * @description Method to deactivate/activate Tenant Admin User as per deploy-settings
      *              Returns Success status 
      * @param tenantId
      * @param tenantAdminUserSetupStr
      */
     global static void deactivateTenantAdminUser(String tenantId, String tenantAdminUserSetupStr) {
         TenantAdminSetupService.configureTenantSetupStep4(tenantId, tenantAdminUserSetupStr);
     }
 
     /**
      * @description Wrapper class for tenant setup configuration
      *              Contains all parameters needed for tenant, account, and healthcare provider creation
      */
     global class TenantSetupConfiguration {
         // Required Tenant parameters with global access
         global String tenantName;
         global String tenantId;
         global String marketSegment;
         
         // Account Configuration parameters
         public String billingCountry;
         public String shippingCountry;
         public String organisationCountry;
         public String sourceSystem;
         public String status;
         public Boolean isActive;
         
         // HealthcareProvider Configuration parameters
         public String providerStatus;

         // User Configuration parameters
        global String userLocaleSidKey;
        global String userLanguageLocaleKey;
        global String userEmailEncodingKey;
         
         /**
          * @description Default constructor with default values 
          */
         global TenantSetupConfiguration() {
             // Account configuration 
             this.billingCountry = 'Australia';
             this.shippingCountry = 'Australia';
             this.organisationCountry = 'Australia';
             this.sourceSystem = 'TenantSetup';
             this.status = 'Active';
             this.isActive = true;
             
             // HealthcareProvider configuration 
             this.providerStatus = 'Active';
         }
    }

   /**
    * @description Method to create party role relation records
    * @param partyRoleRelationJson JSON string containing party role relation setup data
    */
    global static void createPartyRoleRelation(String partyRoleRelationJson) {
        CreatePartyRoleRelationship.createPartyRoleRelationRecords(partyRoleRelationJson);
    }
 }