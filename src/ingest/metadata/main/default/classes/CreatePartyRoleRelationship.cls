@namespaceAccessible
public with sharing class CreatePartyRoleRelationship {
    public class InvalidDataException extends Exception {}
    
   

    /**
     * @description PartyRoleRelationWrapper class
     */
    public class PartyRoleRelationWrapper {
        public String roleName; 
        public String relatedRoleName;
        public String relationshipObjectName; 
       public String partyRoleRelationWrapper {get; set;}
    }

    public static void createPartyRoleRelationRecords(String partyRoleRelationJson) {
  

   // Savepoint sp = Database.setSavepoint();
    //UpsertResponse resp = new UpsertResponse();

    try {
        // This is needed for testing and doesnt throw an actual exception.
        List<PartyRoleRelationWrapper> PRRWrappers = parsePRRWrappers(partyRoleRelationJson);

        List<PartyRoleRelation> PRRToInsert  = buildPRRSObjects(PRRWrappers);
                List<PartyRoleRelation> partyRoleRelationRecords = new List<PartyRoleRelation>();
        if (!PRRToInsert.isEmpty()) {
               for(PartyRoleRelation partyRoleRelation : PRRToInsert){
                      PartyRoleRelation newPartyRoleRelation = new PartyRoleRelation(RoleName = partyRoleRelation.roleName, RelatedRoleName = partyRoleRelation.relatedRoleName, RelationshipObjectName = partyRoleRelation.relationshipObjectName);
            partyRoleRelationRecords.add(newPartyRoleRelation);
        }
      }
      
        Database.insert(partyRoleRelationRecords, true, AccessLevel.SYSTEM_MODE);
        Nebula.Logger.debug('party Role Relationship upsert successful', partyRoleRelationRecords);
       
    
    } catch (Exception e) {
        Nebula.logger.error('Template Creation Failed for ' + e.getMessage(), e);
    } finally {
        Nebula.Logger.saveLog();
    }
   
}

 /** @description Method to parse FeatureWrapper */
 private static List<PartyRoleRelationWrapper> parsePRRWrappers(String partyRoleRelationJson) {
    if (String.isBlank(partyRoleRelationJson)) {
        return new List<PartyRoleRelationWrapper>();
    }

    return (List<PartyRoleRelationWrapper>) JSON.deserialize(partyRoleRelationJson, List<PartyRoleRelationWrapper>.class);
}


    /** @description Method to build Feature SObjects */
    private static List<PartyRoleRelation> buildPRRSObjects(List<PartyRoleRelationWrapper> wrappers) {
        if (wrappers == null || wrappers.isEmpty()) {
            return new List<PartyRoleRelation>();
        }
        List<PartyRoleRelation> results = new List<PartyRoleRelation>();

        for (PartyRoleRelationWrapper w : wrappers){

         results.add(convertToPRRSObject(w));
       
        }
         return results;
    }

    /** @description Convert FeatureWrapper to Feature__c */
    private static PartyRoleRelation convertToPRRSObject(PartyRoleRelationWrapper objF) {
        return new PartyRoleRelation(
            RoleName = objF.roleName,
            RelatedRoleName = objF.relatedRoleName,
            RelationshipObjectName = objF.relationshipObjectName
        );
           
    }

}