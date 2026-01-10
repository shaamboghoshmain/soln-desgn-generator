/**
 * @description Class to create persona and feature templates
 */
@namespaceAccessible
public with sharing class CreateFeatureAndPersonaService{
    public class InvalidDataException extends Exception {}
    public class UpsertResponse {
        public Integer featureCount;
        public Integer personaCount;
        public Boolean success;   
        public String  message;    
    }


    /**
     * @description FeatureWrapper class
     */
    public class FeatureWrapper {
        public String name;
        public String permissionSetAPINames;
        public String publicGroupID;
        public String description;
        public Boolean isTemplate;
        public String marketSegment;
        public Boolean isPublicGroupFeature;
        public String tenantID;
        public String parentFeature;
        public String featureTemplate;
        public String groupLevel1;
        public String groupLevel2;
        public String groupLevel2Description;
        public String groupLevel2Category;
        /** @description Getter and Setter for featureAPIName */
        public String featureAPIName { get; set; }
    }
    
    /**
     * @description PersonaWrapper class
     */
    public class PersonaWrapper {
        public String name;
        public String personaAPIName;
        public String permissionSetGroupAPIName;
        public Boolean isTemplate;
        public String tenantId;
        public String description;
    }

    /**
     * @description Method to upsert persona and feature templates
     * @param featureJson
     * @param personaJson
     * @return UpsertResponse { featureCount, personaCount, success }
     */
    public static UpsertResponse upsertFeaturesAndPersonas(String featureJson, String personaJson) {
        Savepoint sp = Database.setSavepoint();
        UpsertResponse resp = new UpsertResponse();

        try {
            // This is needed for testing and doesnt throw an actual exception.
            TstUtil.forceException('TEST_METHOD_ONLY_ERROR');
            
            UpsertResponse DataValidation = validateInputs(featureJson,personaJson);
            if(DataValidation.success == false){
                 throw new InvalidDataException(DataValidation.message);
            }

            List<FeatureWrapper> featureWrappers = parseFeatureWrappers(featureJson);
            List<PersonaWrapper> personaWrappers = parsePersonaWrappers(personaJson);

            List<Feature__c> featuresToUpsert  = buildFeatureSObjects(featureWrappers);
            List<Persona__c> personasToUpsert  = buildPersonaSObjects(personaWrappers);

            List<Database.UpsertResult> personaResults = upsertPersonas(personasToUpsert);
            Nebula.Logger.debug('Persona upsert successful', personaResults);
            List<Database.UpsertResult> featureResults = upsertFeatures(featuresToUpsert);
            Nebula.Logger.debug('Feature upsert successful', featureResults);

            // Set success response
            resp.success = true;
            resp.message = 'Template creation completed successfully';
            resp.featureCount = featureResults.size();
            resp.personaCount = personaResults.size();
        
        } catch (Exception e) {
            Database.rollback(sp);
            resp.success = false;
            resp.message = e.getMessage();
            Nebula.logger.error('Template Creation Failed for ' + e.getMessage(), e);
        } finally {
            Nebula.Logger.saveLog();
        }
        return resp;
    }

    /** @description Method to parse FeatureWrapper */
    private static List<FeatureWrapper> parseFeatureWrappers(String featureJson) {
        if (String.isBlank(featureJson)) {
            return new List<FeatureWrapper>();
        }

        return (List<FeatureWrapper>) JSON.deserialize(featureJson, List<FeatureWrapper>.class);
    }

    /** @description Method to parse PersonaWrapper */
    private static List<PersonaWrapper> parsePersonaWrappers(String personaJson) {
        if (String.isBlank(personaJson)){
            return new List<PersonaWrapper>();
        } 
        return (List<PersonaWrapper>) JSON.deserialize(personaJson, List<PersonaWrapper>.class);
    }

    /** @description Method to build Feature SObjects */
    private static List<Feature__c> buildFeatureSObjects(List<FeatureWrapper> wrappers) {
        if (wrappers == null || wrappers.isEmpty()) {
            return new List<Feature__c>();
        }
        List<Feature__c> results = new List<Feature__c>();

        for (FeatureWrapper w : wrappers){

         results.add(convertToFeatureSObject(w));
       
        }
         return results;
    }

    /** @description Method to build Persona SObjects */
    private static List<Persona__c> buildPersonaSObjects(List<PersonaWrapper> wrappers) {
        if (wrappers == null || wrappers.isEmpty()) {
            return new List<Persona__c>();
        }
        List<Persona__c> results = new List<Persona__c>();
        for (PersonaWrapper w : wrappers){
                results.add(convertToPersonaSObject(w));
        } 
        return results;
    }

    /** @description Method to upsert Feature records (returns results for counting) */
    private static List<Database.UpsertResult> upsertFeatures(List<Feature__c> featuresToUpsert) {
        if (featuresToUpsert == null || featuresToUpsert.isEmpty()) {
            return new List<Database.UpsertResult>();
        }
        Set<String> keys = collectFeatureAPIKeys(featuresToUpsert);
        if (!keys.isEmpty()) {
            Map<String, Feature__c> existingByKey = queryExistingTemplateFeatures(keys);
            assignExistingFeatureIdsByKey(featuresToUpsert, existingByKey);
        }

        List<Database.UpsertResult> results = Database.upsert(featuresToUpsert, true);

        return results;
    }

    /** @description Collect FeatureAPIName__c keys */
    private static Set<String> collectFeatureAPIKeys(List<Feature__c> features) {
        Set<String> keys = new Set<String>();
        for (Feature__c f : features) {
            if (String.isNotBlank(f.FeatureAPIName__c)){
                keys.add(f.FeatureAPIName__c);
            } 
        }
        return keys;
    }
	
    /** @description Collect PersonaAPIName__c keys */
    private static Set<String> collectPersonaAPIKeys(List<Persona__c> personas) {
        Set<String> keys = new Set<String>();
        for (Persona__c p : personas) {
            if (String.isNotBlank(p.PersonaAPIName__c)) 
            {
                keys.add(p.PersonaAPIName__c);
            }
        }
        return keys;
    }

    /** @description Query existing features by FeatureAPIName__c */
    private static Map<String, Feature__c> queryExistingTemplateFeatures(Set<String> keys) {
        Map<String, Feature__c> existingByKey = new Map<String, Feature__c>();
        for (Feature__c ex : [
            SELECT Id, FeatureAPIName__c
            FROM Feature__c
            WHERE FeatureAPIName__c IN :keys AND IsTemplate__c = TRUE
            WITH SYSTEM_MODE //These records are not shared with anyone
        ]) {
            existingByKey.put(ex.FeatureAPIName__c, ex);
        }
        return existingByKey;
    }
	
    /** @description Query existing personas by PersonaAPIName__c (renamed to avoid duplicate signature) */
    private static Map<String, Persona__c> queryExistingTemplatePersonas(Set<String> keys) {
        Map<String, Persona__c> existingByKey = new Map<String, Persona__c>();
        for (Persona__c ex : [
            SELECT Id, PersonaAPIName__c
            FROM Persona__c
            WHERE PersonaAPIName__c IN :keys AND IsTemplate__c = TRUE
            WITH SYSTEM_MODE //These records are not shared with anyone
        ]) {
            existingByKey.put(ex.PersonaAPIName__c, ex);
        }
        return existingByKey;
    }

    /** @description Align Ids for Features by FeatureAPIName__c */
    private static void assignExistingFeatureIdsByKey(List<Feature__c> featuresToUpsert, Map<String, Feature__c> existingByKey) {
        if (existingByKey == null || existingByKey.isEmpty()){
            return;
        } 
        for (Feature__c f : featuresToUpsert) {
            Feature__c match = existingByKey.get(f.FeatureAPIName__c);
            if (match != null) {
                f.Id = match.Id;
            }
        }
    }

    /** @description Align Ids for Personas by PersonaAPIName__c */
    private static void assignExistingPersonaIdsByKey(List<Persona__c> personasToUpsert, Map<String, Persona__c> existingByKey) {
        if (existingByKey == null || existingByKey.isEmpty()){
            return;
        } 
        for (Persona__c p : personasToUpsert) {
            Persona__c match = existingByKey.get(p.PersonaAPIName__c);
            if (match != null) {
                p.Id = match.Id;
            }
        }
    }

    /** @description Method to upsert Persona records (returns results for counting) */
    private static List<Database.UpsertResult> upsertPersonas(List<Persona__c> personasToUpsert) {
        if (personasToUpsert == null || personasToUpsert.isEmpty()) {
            return new List<Database.UpsertResult>();
        }
        Set<String> keys = collectPersonaAPIKeys(personasToUpsert);
        if (!keys.isEmpty()) {
            Map<String, Persona__c> existingByKey = queryExistingTemplatePersonas(keys);
            assignExistingPersonaIdsByKey(personasToUpsert, existingByKey);
        }

        List<Database.UpsertResult> results = Database.upsert(personasToUpsert, true);

        return results;
    }

    /** @description Convert FeatureWrapper to Feature__c */
    private static Feature__c convertToFeatureSObject(FeatureWrapper objF) {
        return new Feature__c(
            Name = objF.name,
            FeatureAPIName__c = objF.featureAPIName,
            PermissionSetAPINames__c = objF.permissionSetAPINames,
            Description__c = objF.description,
            IsTemplate__c = objF.isTemplate,
            MarketSegment__c = objF.marketSegment,
            IsPublicGroupFeature__c = objF.isPublicGroupFeature,
            GroupLevel1__c = objF.groupLevel1,
            GroupLevel2__c = objF.groupLevel2,
            GroupLevel2Description__c = objF.groupLevel2Description,
            GroupLevel2Category__c = objF.groupLevel2Category
        );
    }

    /** @description Convert PersonaWrapper to Persona__c */
    private static Persona__c convertToPersonaSObject(PersonaWrapper objP) {
        return new Persona__c(
            Name = objP.name,
            PersonaAPIName__c = objP.personaAPIName,
            PermissionSetGroupAPIName__c = objP.permissionSetGroupAPIName,
            IsTemplate__c = objP.isTemplate,
            TenantId__c = objP.tenantId,
            Description__c = objP.description
        );
    }
    
    /** @description data validation */
    private static UpsertResponse validateInputs(String featureJson, String personaJson) {
    	UpsertResponse response = new UpsertResponse();
        String errorMessage = '';
		if (String.isBlank(featureJson)) {
            errorMessage = 'Feature Json cannot be blank';
        }
        if (String.isBlank(personaJson)) {
            errorMessage = 'Persona Json cannot be blank';
        }
	if (String.isBlank(featureJson) && String.isBlank(personaJson)) {
        errorMessage = 'Feature Json and Persona Json cannot be blank';
    }
	
        if(String.isNotBlank(errorMessage)){
            Nebula.Logger.error(errorMessage);
            response.message = errorMessage;
            response.Success = false;
        }
        else{
            // All validations passed
            response.Success = true;
        }
        return response;
    }

}