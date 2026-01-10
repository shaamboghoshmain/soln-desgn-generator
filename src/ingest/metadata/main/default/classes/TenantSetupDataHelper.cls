/**
 * @description Helper class for TenantSetup data operations
 *              Handles complex data processing to reduce cognitive complexity
 * @Note This class is using System mode for all the SOQL statements. As the design of Tenant Setup, this class will be executed from Anonymous Apex post deployment step and user running this class will not have access to the related components. Hence we are running all the operations in system mode.
 */
@namespaceAccessible
public with sharing class TenantSetupDataHelper {
    // Constant Regular
    private static string groupTypeRegular ='Regular';
    /**
     * @description Create new groups for features that need them
     * @param tenantId Tenant identifier
     * @param features List of features
     * @param existingGroupMap Map of existing groups
     * @return List<Group> List of new groups to create
     */
     public static List<Group> createNewGroupsForFeatures(String tenantId, List<Feature__c> features, Map<String, Id> existingGroupMap) {
        List<Group> newGroups = new List<Group>();
        for (Feature__c feature : features) {
            if (shouldCreateGroupForFeature(feature, tenantId, existingGroupMap)) {
                String groupName = tenantId + feature.FeatureAPIName__c;
                Group newGroup = new Group(
                    Name = groupName, 
                    DeveloperName = groupName, 
                    Type = groupTypeRegular,
                    Description = feature.Description__c
                );
                newGroups.add(newGroup);
            }
        }
        return newGroups;
    }

    /**
     * @description Method to create Person Account for Tenant Organization Admin User
     * @param tenantId Tenant ID
     * @param adminUserInput User setup input
     * @return Account Person Account
     */
     public static Account createPersonAccountForTenantAdmin(String tenantId, TenantUserSetupHelper.UserSetupInput adminUserInput) {
        try{
            //Get Tenant Record using tenantID
            Tenant__c newTenant = getTenantRecord(tenantId);
            if(newTenant == null){
                Nebula.Logger.error('Tenant Record not found for the given tenant ID: ' + tenantId);
                return null;
            }
            // Create Person Account
            Account personAccount = createPersonAccount(newTenant, adminUserInput);
            //Validate Person Account Creation
            TenantUserSetupHelper.validatePersonAccountCreation(adminUserInput);
            Database.insert(personAccount, true, AccessLevel.SYSTEM_MODE);
            Nebula.Logger.debug('Person Account creation successful', personAccount);
            return personAccount;
        }catch(Exception e){
            Nebula.Logger.error(e.getMessage(), e);
            return null;
        }      
    }

    /**HZCM-884: Move to TenantSetupDataHelper from TenantSetupService as TenantSetupService should be eventually deprecated
     * @description Method to update tenant admin and owner user
     * @param tenantId Tenant ID
     * @param tenantName Tenant Name
     * @param tenantConfig Tenant Configuration
     */
    public static void createOrgAccountAndProvider(String tenantId, AnonApexClassP1.TenantSetupConfiguration tenantConfig){
        try{
            //Get Tenant Record using tenantId
            Tenant__c newTenant = [SELECT Id, Name, TenantID__c FROM Tenant__c WHERE TenantID__c = :tenantId WITH SYSTEM_MODE LIMIT 1];
            // Step 2: Create Organisation Account
            Account orgAccount = createOrganisationAccount(newTenant, newTenant.Name, tenantConfig);
            Database.upsert(orgAccount, Account.ExternalID__c, true, AccessLevel.SYSTEM_MODE);
            Nebula.Logger.debug('Account creation success', orgAccount);
            // Step 3: Create HealthcareProvider
            HealthcareProvider provider = createHealthcareProvider(orgAccount, newTenant, tenantConfig);
            Database.upsert(provider, HealthcareProvider.ExternalID__c, true, AccessLevel.SYSTEM_MODE);
            Nebula.Logger.debug('HealthcareProvider creation success', provider);
            //Step 4: Create Healtcare Facility
            HealthcareFacility facility = createHealthcareFacility(orgAccount.Name, newTenant.Id,orgAccount.Id,provider.Id);
            Database.insert(facility, true, AccessLevel.SYSTEM_MODE);
            Nebula.Logger.debug('HealthcareFacility creation success', facility);
        }catch(Exception e){
            Nebula.Logger.error(e.getMessage(), e);
            throw e;
        }
    }

    /**HZCM-884: Move to TenantSetupDataHelper from TenantSetupService as TenantSetupService should be eventually deprecated
     * @description Method to create organisation account
     * @param tenant The tenant record
     * @param organisationName Name of the organisation i.e Tenant Name
     * @param tenantConfig Configuration object containing account fields
     * @return Account The created account record
     */
    private static Account createOrganisationAccount(Tenant__c tenant, String organisationName, AnonApexClassP1.TenantSetupConfiguration tenantConfig) {
        // Query for Organisation RecordType
        Id orgRecordTypeId;
        List<RecordType> recordTypes = [SELECT Id FROM RecordType WHERE SObjectType = 'Account' AND DeveloperName = 'Organisation' AND IsActive = true WITH SYSTEM_MODE LIMIT 1];   
        //Validate if Organisation RecordType for Account is available in the system.
        if (!recordTypes.isEmpty()) {
            orgRecordTypeId = recordTypes[0].Id;
        } else {
            Nebula.Logger.warn('Organisation RecordType not found, proceeding without RecordType');
        }
        //Create Organisation Account
        Account orgAccount = new Account(
            Name = organisationName,
            LegalName__c = organisationName,
            TenantID__c = tenant.Id,
            IsActive = tenantConfig.isActive,
            Status__c = tenantConfig.status,
            SourceSystem__c = tenantConfig.sourceSystem,
            BillingCountry = tenantConfig.billingCountry,
            ShippingCountry = tenantConfig.shippingCountry,
            OrganisationCountry__c = getCountryCodeSetBundleId(tenantConfig.organisationCountry),
            ExternalID__c = tenant.TenantID__c + '_PRIMARY_ACCOUNT'
        );
        
        if (orgRecordTypeId != null) {
            orgAccount.RecordTypeId = orgRecordTypeId;
        }
        Nebula.Logger.debug('Organisation account created', orgAccount);
        return orgAccount;
    }

    /**HZCM-884: Move to TenantSetupDataHelper from TenantSetupService as TenantSetupService should be eventually deprecated
     * @description Creates HealthcareProvider record linked to Account
     * @param parentAccount The parent Account record
     * @param tenant The tenant record
     * @param tenantConfig Configuration object containing healthcare provider fields
     * @return HealthcareProvider record
     */
    private static HealthcareProvider createHealthcareProvider(Account parentAccount, Tenant__c tenant, AnonApexClassP1.TenantSetupConfiguration tenantConfig) {
        HealthcareProvider provider = new HealthcareProvider(
            Name = parentAccount.Name + ' - Primary',
            InternalName__c = parentAccount.Name,
            AccountId = parentAccount.Id,
            TenantID__c = tenant.Id,
            Status = tenantConfig.providerStatus,
            EffectiveFrom = Date.today(),
            ExternalID__c = tenant.TenantID__c + '_PRIMARY_PROVIDER'
        );
        Nebula.Logger.debug('HealthcareProvider instantiated', provider);        
        return provider;
    }

    /**HZCM-884: Make HealthcareFacility instance
     * @description Creates HealthcareFacility record linked to Account
     * @param facilityName name of the Healthcare Facility
     * @param tenantId Id of the already created tenant record
     * @return HealthcareFacility record
     */
    private static HealthcareFacility createHealthcareFacility(String facilityName, Id tenantId,Id accountId,Id providerId) {
        HealthcareFacility facility = new HealthcareFacility(
            Name = facilityName,
            TenantID__c = tenantId,
            AccountId = accountId,
            HealthcareProviderId = providerId
        );
        Nebula.Logger.debug('HealthcareFacility instantiated', facility);        
        return facility;
    }

    /**HZCM-884: Move to TenantSetupDataHelper from TenantSetupService as TenantSetupService should be eventually deprecated
     * @description Helper method to get CodeSetBundle ID for country
     * @param countryName Name of the country
     * @return CodeSetBundle ID or null
     */
    private static Id getCountryCodeSetBundleId(String countryName) {
        List<CodeSetBundle> bundles = [
            SELECT Id 
            FROM CodeSetBundle 
            WHERE Name = :countryName
            WITH SYSTEM_MODE
            LIMIT 1
        ];
        return bundles.isEmpty() ? null : bundles[0].Id;
    }

    /**
     * @description Method to create Person Account for Tenant Organization Admin User
     * @param tenantId Tenant ID
     * @param tenantConfig Tenant Configuration
     */
     private static Account createPersonAccount(Tenant__c tenant, TenantUserSetupHelper.UserSetupInput adminUserInput) {
        //Query for Person Account RecordType 
        Id recordTypeId;
        List<RecordType> recordTypes = [SELECT Id FROM RecordType WHERE SObjectType = 'Account' AND DeveloperName = 'User' AND IsActive = true WITH SYSTEM_MODE LIMIT 1];
        if (!recordTypes.isEmpty()) {
            recordTypeId = recordTypes[0].Id;
        } else {
            Nebula.Logger.error('Person Account RecordType not found, Skipping Person Account creation!');
            return null;
        }
        Account personAccount = new Account(
            FirstName = adminUserInput.firstName,
            LastName = adminUserInput.lastName,
            PersonEmail = adminUserInput.email,
            TenantID__c = tenant.Id,
            RecordTypeId = recordTypeId
        );
        Nebula.Logger.debug('Person Account prepared', personAccount);
        return personAccount;
    }

    /**
     * @description Check if a group should be created for a feature
     * @param feature Feature to check
     * @param tenantId Tenant identifier
     * @param existingGroupMap Map of existing groups
     * @return Boolean True if group should be created
     */
    private static Boolean shouldCreateGroupForFeature(Feature__c feature, String tenantId, Map<String, Id> existingGroupMap) {
        return feature.IsPublicGroupFeature__c == TRUE && 
               !existingGroupMap.containsKey(tenantId + feature.FeatureAPIName__c);
    }
    
    /**
     * @description Create feature records from templates
     * @param featureTemplates List of feature templates
     * @param groupNameToIdMap Map of group names to IDs
     * @param newTenant The tenant record
     * @return List<Feature__c> Created feature records
     */
     public static List<Feature__c> createFeatureRecordsFromTemplates(List<Feature__c> featureTemplates, Map<String, Id> groupNameToIdMap, Tenant__c newTenant) {
        List<Feature__c> featuresToUpsert = new List<Feature__c>();
        for (Feature__c featureTemplate : featureTemplates) {
            Feature__c newFeature = new Feature__c(
                Name = featureTemplate.Name,
                FeatureAPIName__c = featureTemplate.FeatureAPIName__c,
                Description__c = featureTemplate.Description__c,
                IsPublicGroupFeature__c = featureTemplate.IsPublicGroupFeature__c,
                PublicGroupID__c = getPublicGroupId(groupNameToIdMap, newTenant.TenantID__c + featureTemplate.FeatureAPIName__c),
                FeatureTemplate__c = featureTemplate.Id,
                IsTemplate__c = false,
                MarketSegment__c = featureTemplate.MarketSegment__c,
                ParentFeature__c = null,
                PermissionSetAPINames__c = featureTemplate.PermissionSetAPINames__c,
                TenantID__c = newTenant.Id,
                GroupLevel1__c = featureTemplate.GroupLevel1__c,
                GroupLevel2__c = featureTemplate.GroupLevel2__c,
                GroupLevel2Description__c = featureTemplate.GroupLevel2Description__c,
                GroupLevel2Category__c = featureTemplate.GroupLevel2Category__c
            );
            featuresToUpsert.add(newFeature);
        }
        return featuresToUpsert;
    }


    /**
     * @description Get public group ID from map
     * @param groupNameToIdMap Map of group names to IDs
     * @param groupKey Group key to lookup
     * @return Id Public group ID or null
     */
    public static Id getPublicGroupId(Map<String, Id> groupNameToIdMap, String groupKey) {
        return groupNameToIdMap.containsKey(groupKey) ? groupNameToIdMap.get(groupKey) : null;
    }


    /**
     * @description Assign existing feature IDs for upsert operation
     * @param featuresToUpsert List of features to process
     */
    public static void assignExistingFeatureIds(List<Feature__c> featuresToUpsert) {
        if (featuresToUpsert?.isEmpty() != false) {
            return;
        }

        Set<String> featureApiNames = new Set<String>();
        Set<Id> tenantIds = new Set<Id>();
        
        for (Feature__c feature : featuresToUpsert) {
            if (String.isNotBlank(feature.FeatureAPIName__c) && feature.TenantID__c != null) {
                featureApiNames.add(feature.FeatureAPIName__c);
                tenantIds.add(feature.TenantID__c);
            }
        }

        if (featureApiNames.isEmpty()) {
            return;
        }

        Map<String, Feature__c> existingFeaturesByCompositeKey = new Map<String, Feature__c>();
        // System Mode is used as per design. Please check the note at the top of file.
        for (Feature__c existingFeature : [
            SELECT Id, FeatureAPIName__c, TenantID__c
            FROM Feature__c
            WHERE FeatureAPIName__c IN :featureApiNames 
            AND TenantID__c IN :tenantIds
            AND IsTemplate__c = FALSE
            WITH SYSTEM_MODE
        ]) {
            String compositeKey = existingFeature.FeatureAPIName__c + '_' + existingFeature.TenantID__c;
            existingFeaturesByCompositeKey.put(compositeKey, existingFeature);
        }

        for (Feature__c feature : featuresToUpsert) {
            String compositeKey = feature.FeatureAPIName__c + '_' + feature.TenantID__c;
            if (existingFeaturesByCompositeKey.containsKey(compositeKey)) {
                feature.Id = existingFeaturesByCompositeKey.get(compositeKey).Id;
            }
        }
    }

    /**
     * @description Clone persona templates for a specific tenant
     * @param personaTemplates List of persona templates
     * @param newTenant The tenant to create personas for
     * @return List<Persona__c> List of cloned personas
     */
     public static List<Persona__c> clonePersonasForTenant(List<Persona__c> personaTemplates, Tenant__c newTenant) {
        List<Persona__c> tenantPersonas = new List<Persona__c>();
        for (Persona__c personaTemplate : personaTemplates) {
            Persona__c newPersona = new Persona__c(
                Name = personaTemplate.Name,
                PersonaAPIName__c = personaTemplate.PersonaAPIName__c,
                Description__c = personaTemplate.Description__c,
                PermissionSetGroupApiName__c = personaTemplate.PermissionSetGroupApiName__c,
                IsTemplate__c = false,
                TenantID__c = newTenant.Id
            );
            tenantPersonas.add(newPersona);
        }
        return tenantPersonas;
    }

    /**
     * @description Assign existing persona IDs for upsert operation
     * @param personasToUpsert List of personas to process
     */
    public static void assignExistingPersonaIds(List<Persona__c> personasToUpsert) {
        if (personasToUpsert?.isEmpty() != false) {
            return;
        }

        Set<String> personaApiNames = new Set<String>();
        Set<Id> tenantIds = new Set<Id>();
        
        for (Persona__c persona : personasToUpsert) {
            if (String.isNotBlank(persona.PersonaAPIName__c) && persona.TenantID__c != null) {
                personaApiNames.add(persona.PersonaAPIName__c);
                tenantIds.add(persona.TenantID__c);
            }
        }

        if (personaApiNames.isEmpty()) {
            return;
        }

        Map<String, Persona__c> existingPersonasByCompositeKey = new Map<String, Persona__c>();
        // System Mode is used as per design. Please check the note at the top of file.
        for (Persona__c existingPersona : [
            SELECT Id, PersonaAPIName__c, TenantID__c
            FROM Persona__c
            WHERE PersonaAPIName__c IN :personaApiNames 
            AND TenantID__c IN :tenantIds
            AND IsTemplate__c = FALSE
            WITH SYSTEM_MODE
        ]) {
            String compositeKey = existingPersona.PersonaAPIName__c + '_' + existingPersona.TenantID__c;
            existingPersonasByCompositeKey.put(compositeKey, existingPersona);
        }

        for (Persona__c persona : personasToUpsert) {
            String compositeKey = persona.PersonaAPIName__c + '_' + persona.TenantID__c;
            if (existingPersonasByCompositeKey.containsKey(compositeKey)) {
                persona.Id = existingPersonasByCompositeKey.get(compositeKey).Id;
            }
        }
    }

    /**
     * @description Method to get Tenant record using tenant ID
     * @param tenantID Tenant ID
     * @return Tenant__c The tenant record
     */
     private static Tenant__c getTenantRecord(String tenantID) {
        return [
            SELECT Id, Name, TenantID__c 
            FROM Tenant__c 
            WHERE TenantID__c = :tenantID 
            WITH SYSTEM_MODE 
            LIMIT 1
        ];
    }
}