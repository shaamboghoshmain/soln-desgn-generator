/**
* @description Demonstrates TenantSetupService class 
*              to Configure Tenant as per deploy-settings
*              to Configure tenant related Features by cloning Feature templates
*              to Configure tenant related Personas by cloning Persona templates
* @Note This class is using System mode for all the DML statements and SOQL statements. As the design of Tenant Setup, this class will be executed from Anonymous Apex post deployment step and user running this class will not have access to the related components. Hence we are running all the operations in system mode.
*/
@namespaceAccessible
public without sharing class TenantSetupService {
    
    /**
     * @description Exception class to handle invalid data
     */
    public class InvalidDataException extends Exception {}
    
    /**
     * @description Wrapper class to return the result of tenant setup operation
     */
    public class TenantSetupResult {
        public Boolean isSuccess;
        public String tenantId;
        public Integer numberOfFeaturesCreated;
        public Integer numberOfPublicGroupsCreated;
        public Integer numberOfPersonasCreated;
        public Integer numberOfAccountsCreated;
        public Integer numberOfHealthcareProvidersCreated;
        public String message;
        public Boolean isTenantSharedWithPublicGroups;
        
        /**
         * @description Constructor for TenantSetupResult
         */
        public TenantSetupResult() {
            this.isSuccess = false;
            this.tenantId = null;
            this.numberOfFeaturesCreated = 0;
            this.numberOfPublicGroupsCreated = 0;
            this.numberOfPersonasCreated = 0;
            this.numberOfAccountsCreated = 0;
            this.numberOfHealthcareProvidersCreated = 0;
            this.message = '';
            this.isTenantSharedWithPublicGroups = false;
        }
    }

    // ========================================
    // PUBLIC METHODS
    // ========================================

    /**
     * @description Method to Upserts Tenant as per deploy-settings
                   Create Public Groups by refering the Feature templates
     *              Upserts related Features by cloning Feature templates
     *              Upserts related Personas by cloning Persona templates
     *              Creates Organisation Account and HealthcareProvider for Tenant
     *              Returns Success status with tenant Id, No. of Features Created, No. of Public Groups Created, No. of Personas Created, No. of Accounts Created, No. of HealthcareProviders Created
     * @param tenantConfig TenantSetupConfiguration object containing all setup parameters
     * @return TenantSetupResult Result containing success status and created counts
     */
    public static TenantSetupResult configureTenantSetupStep1(AnonApexClassP1.TenantSetupConfiguration tenantConfig){
        TenantSetupResult result = new TenantSetupResult();
        
        Savepoint sp = Database.setSavepoint();
        try{                        
            // Input validation - check for null or blank values
            TenantSetupResult validationResult = validateInputs(tenantConfig);
            if (!validationResult.isSuccess) {
                throw new InvalidDataException(validationResult.message);
            }
            
            // Step 1: Upsert Tenant__c using external ID
            Tenant__c newTenant = upsertTenant(tenantConfig);
            
            // Step 2: Get template Feature__c records  & Create Public Groups
            List<Feature__c> featureTemplates = getFeatureTemplates();

            Map<String, Id> groupNameToIdMap = createPublicGroupsForTenant(tenantConfig.tenantId, featureTemplates);
            
            // Step 3 : Share Tenant Record with Public Groups
            shareTenantWithPublicGroups(newTenant, groupNameToIdMap, featureTemplates, result);
           
           // Step 4: Upsert feature records for the tenant using combination of FeatureAPIName__c and TenantID__c
           List<Feature__c> tenantFeatures = upsertFeatures(featureTemplates, groupNameToIdMap, newTenant);
           
            Nebula.Logger.debug('Feature upsert successful', tenantFeatures);
            
            // Step 4: Create and upsert Personas from templates
            List<Persona__c> tenantPersonas = createPersonasFromTemplates(newTenant);
            Nebula.Logger.debug('Persona upsert successful', tenantPersonas);
            
            // Set success result
            result.isSuccess = true;
            result.tenantId = tenantConfig.tenantId;
            result.numberOfFeaturesCreated = tenantFeatures.size();
            result.numberOfPublicGroupsCreated = groupNameToIdMap.KeySet().size();
            result.numberOfPersonasCreated = tenantPersonas.size();
            result.message = 'Tenant, Features and Personas setup successful.';
            Nebula.Logger.debug('Persona upsert successful'+result);
		}
        catch(Exception e){
            Database.rollback(sp);
            Nebula.Logger.error(e.getMessage(), e);
            result.isSuccess = false;
            result.message = (e.getMessage() != null ? e.getMessage() : 'Tenant, Features and Personas setup failed!');
        }
        finally{
            Nebula.Logger.saveLog();
        }
        return result;
    }

    // ========================================
    // PRIVATE METHODS
    // ========================================

    /**
     * @description Method to create public groups for tenant features
     * @param tenantId Unique identifier for the tenant
     * @param features List of features to create groups for
     * @return Map<String, Id> Map of group names to IDs
     */
    private static Map<String, Id> createPublicGroupsForTenant(String tenantId, List<Feature__c> features) {
        Map<String, Id> groupNameToIdMap = queryExistingGroups(tenantId, features);
        List<Group> newGroups = TenantSetupDataHelper.createNewGroupsForFeatures(tenantId, features, groupNameToIdMap);
        insertAndMapNewGroups(newGroups, groupNameToIdMap);
        return groupNameToIdMap;
    }

    /**
     * @description Create and upsert personas from templates for a tenant
     * @param newTenant The tenant to create personas for
     * @return List<Persona__c> List of created personas
     */
    private static List<Persona__c> createPersonasFromTemplates(Tenant__c newTenant) {
        List<Persona__c> personaTemplates = getPersonaTemplates();
        List<Persona__c> tenantPersonas = TenantSetupDataHelper.clonePersonasForTenant(personaTemplates, newTenant);
        upsertPersonas(tenantPersonas);
        return tenantPersonas;
    }

    /**
     * @description Method to get feature templates
     * @return List<Feature__c>
     */
    private static List<Feature__c> getFeatureTemplates() {
        // System Mode is used as per design. Please check the note at the top of file.
        List<Feature__c> featureTemplates = [SELECT Id, Name, FeatureAPIName__c, Description__c, IsPublicGroupFeature__c, FeatureTemplate__c, IsTemplate__c, MarketSegment__c, ParentFeature__c, PermissionSetAPINames__c, PublicGroupID__c, TenantID__c,
            GroupLevel1__c, GroupLevel2__c, GroupLevel2Description__c, GroupLevel2Category__c
                FROM Feature__c where IsTemplate__c = TRUE
                WITH SYSTEM_MODE];
        //Validation - Check if Feature Templates are not available in system.
        if(featureTemplates.isEmpty()){
            throw new InvalidDataException('No Feature Templates found in the system. Tenant, Features and Personas creation failed!');
        }
        return featureTemplates;
    }

    /**
     * @description Get persona templates from the system
     * @return List<Persona__c> List of persona templates
     */
    private static List<Persona__c> getPersonaTemplates() {
        // System Mode is used as per design. Please check the note at the top of file.
        List<Persona__c> personaTemplates = [
            SELECT Id, Name, PersonaAPIName__c, Description__c, PermissionSetGroupApiName__c, IsTemplate__c, TenantID__c 
            FROM Persona__c 
            WHERE IsTemplate__c = TRUE
            WITH SYSTEM_MODE
        ];
        
        if (personaTemplates.isEmpty()) {
            throw new InvalidDataException('No Persona Templates found in the system. Tenant, Features and Personas creation failed!');
        }
        return personaTemplates;
    }

    /**
     * @description Insert new groups and add them to the map
     * @param newGroups List of groups to insert
     * @param groupNameToIdMap Map to update with new group IDs
     */
    private static void insertAndMapNewGroups(List<Group> newGroups, Map<String, Id> groupNameToIdMap) {
        if (!newGroups.isEmpty()) {
            // System Mode is used as per design. Please check the note at the top of file.
            Database.insert(newGroups, true, AccessLevel.SYSTEM_MODE);
            Nebula.Logger.debug('Public groups created', newGroups);
            
            for (Group newGroup : newGroups) {
                groupNameToIdMap.put(newGroup.Name, newGroup.Id);
            }
        }
    }

    /**
     * @description Query existing groups for features
     * @param tenantId Tenant identifier
     * @param features List of features
     * @return Map<String, Id> Map of existing group names to IDs
     */
    private static Map<String, Id> queryExistingGroups(String tenantId, List<Feature__c> features) {
        List<String> groupNames = new List<String>();
        for (Feature__c feature : features) {
            groupNames.add(tenantId + feature.FeatureAPIName__c);
        }
        
        Map<String, Id> groupNameToIdMap = new Map<String, Id>();
        // System Mode is used as per design. Please check the note at the top of file.
        List<Group> existingGroups = [
            SELECT Id, Name, DeveloperName 
            FROM Group 
            WHERE Type = 'Regular' AND DeveloperName IN :groupNames 
            WITH SYSTEM_MODE
        ];
        
        for (Group existingGroup : existingGroups) {
            groupNameToIdMap.put(existingGroup.Name, existingGroup.Id);
        }
        return groupNameToIdMap;
    }

    /**
     * @description Method to share Tenant record with public groups for features
     * @param tenant The tenant record to share
     * @param groupNameToIdMap Map of group names to IDs
     * @param featureTemplates List of feature templates
     * @param result TenantSetupResult to update with sharing status
     */
    private static void shareTenantWithPublicGroups(Tenant__c tenant, Map<String, Id> groupNameToIdMap, List<Feature__c> featureTemplates, TenantSetupResult result) {
        List<Tenant__Share> tenantSharesToInsert = new List<Tenant__Share>();
        Set<Id> publicGroupIds = new Set<Id>();
        
        // Collect all public group IDs that need sharing
        for (Feature__c featureTemplate : featureTemplates) {
            // Check if this is a public group feature
            if (featureTemplate.IsPublicGroupFeature__c == true) {
                // Create combined key: tenantId + featureApiName
                String groupKey = tenant.TenantID__c + featureTemplate.FeatureAPIName__c;
                
                // Get the public group Id from the map
                Id publicGroupId = groupNameToIdMap.get(groupKey);
                
                // Collect public group IDs
                if (publicGroupId != null) {
                    publicGroupIds.add(publicGroupId);
                }
            }
        }
        
        // Query existing shares for this tenant and these public groups
        Set<Id> existingSharedGroupIds = new Set<Id>();
        if (!publicGroupIds.isEmpty()) {
            // System Mode is used as per design. Please check the note at the top of file.
            List<Tenant__Share> existingShares = [
                SELECT Id, UserOrGroupId 
                FROM Tenant__Share 
                WHERE ParentId = :tenant.Id 
                AND UserOrGroupId IN :publicGroupIds
                AND RowCause = 'Manual'
                WITH SYSTEM_MODE
            ];
            
            for (Tenant__Share existingShare : existingShares) {
                existingSharedGroupIds.add(existingShare.UserOrGroupId);
            }
        }
        
        // Create share records only for groups that don't already have access
        for (Id publicGroupId : publicGroupIds) {
            if (!existingSharedGroupIds.contains(publicGroupId)) {
                Tenant__Share tenantShare = new Tenant__Share(
                    ParentId = tenant.Id,
                    UserOrGroupId = publicGroupId,
                    AccessLevel = 'Read',
                    RowCause = 'Manual'
                );
                tenantSharesToInsert.add(tenantShare);
            }
        }
        
        // Insert only new tenant share records
        if (!tenantSharesToInsert.isEmpty()) {
            // System Mode is used as per design. Please check the note at the top of file.
            Database.insert(tenantSharesToInsert, true, AccessLevel.SYSTEM_MODE);
            result.isTenantSharedWithPublicGroups = true;
            Nebula.Logger.debug('Tenant shares created successfully', tenantSharesToInsert);
        } else if (!publicGroupIds.isEmpty()) {
            // All shares already exist
            Nebula.Logger.error('Tenant shares already exist, no new shares created');
        }
    }

    /**
     * @description Method to upsert Feature records using combination of FeatureAPIName__c and TenantID__c
     * @param featureTemplates List of feature templates to clone
     * @param groupNameToIdMap Map of group names to IDs for public groups
     * @param newTenant The tenant record to associate features with
     * @return List<Feature__c> List of upserted feature records
     */
    private static List<Feature__c> upsertFeatures(List<Feature__c> featureTemplates, Map<String, Id> groupNameToIdMap, Tenant__c newTenant) {
        List<Feature__c> featuresToUpsert = TenantSetupDataHelper.createFeatureRecordsFromTemplates(featureTemplates, groupNameToIdMap, newTenant);
        
        if (featuresToUpsert == null || featuresToUpsert.isEmpty()) {
            return featuresToUpsert;
        }

        TenantSetupDataHelper.assignExistingFeatureIds(featuresToUpsert);
        // System Mode is used as per design. Please check the note at the top of file.
        Database.upsert(featuresToUpsert, true, AccessLevel.SYSTEM_MODE);
        return featuresToUpsert;
    }

    /**
     * @description Method to upsert Persona records using combination of PersonaAPIName__c and TenantID__c
     * @param personasToUpsert List of personas to upsert
     */
     private static void upsertPersonas(List<Persona__c> personasToUpsert) {
        if (personasToUpsert == null || personasToUpsert.isEmpty()) {
            return;
        }

        TenantSetupDataHelper.assignExistingPersonaIds(personasToUpsert);
        // System Mode is used as per design. Please check the note at the top of file.
        Database.upsert(personasToUpsert, true, AccessLevel.SYSTEM_MODE);
    }

    /**
     * @description Method to upsert Tenant__c using external ID
     * @param tenantName Name of the tenant
     * @param tenantId Unique identifier for the tenant
     * @param marketSegment Market segment for the tenant
     * @return Tenant__c The upserted tenant record
     */
    private static Tenant__c upsertTenant(AnonApexClassP1.TenantSetupConfiguration tenantConfig) {
        Tenant__c newTenant = new Tenant__c(
            Name = tenantConfig.tenantName, 
            TenantID__c = tenantConfig.tenantId, 
            MarketSegment__c = tenantConfig.marketSegment,
            UserLocaleSidKey__c = tenantConfig.userLocaleSidKey,
            UserLanguageLocaleKey__c = tenantConfig.userLanguageLocaleKey,
            UserEmailEncodingKey__c = tenantConfig.userEmailEncodingKey);
        // System Mode is used as per design. Please check the note at the top of file.
        Database.upsert(newTenant, Tenant__c.TenantID__c, true, AccessLevel.SYSTEM_MODE);
        Nebula.Logger.debug('Tenant upsert successful', newTenant);
        return newTenant;
    }

    /**
     * @description Method to validate input parameters
     * @param name Tenant name to validate
     * @param tenantId Tenant ID to validate
     * @param marketSegment Market segment to validate
     * @return TenantSetupResult Validation result
     */
    private static TenantSetupResult validateInputs(AnonApexClassP1.TenantSetupConfiguration tenantConfig) {
        TenantSetupResult result = new TenantSetupResult();
        String errorMessage = '';
        if (String.isBlank(tenantConfig.tenantName)) {
            errorMessage = 'Name parameter cannot be null or blank. Tenant, Features and Personas creation failed!';
        }
        else if (String.isBlank(tenantConfig.tenantId)) {
            errorMessage = 'TenantId parameter cannot be null or blank. Tenant, Features and Personas creation failed!';
        }
        else if (String.isBlank(tenantConfig.marketSegment)) {
            errorMessage = 'MarketSegment parameter cannot be null or blank. Tenant, Features and Personas creation failed!';
        }
        
        if(String.isNotBlank(errorMessage)){
            Nebula.Logger.error(errorMessage);
            result.message = errorMessage;
            result.isSuccess = false;
        }
        else{
            // All validations passed
            result.isSuccess = true;
        }
        
        return result;
    }

}