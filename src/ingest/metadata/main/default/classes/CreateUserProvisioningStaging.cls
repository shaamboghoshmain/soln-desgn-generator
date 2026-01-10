/**
 * @description Creates UserProvisioningStaging record to track user provisioning workflow.
 *              Called from Screen_CreateUser flow to initiate provisioning process.
 */
public without sharing class CreateUserProvisioningStaging {
    
    public class Request {
        @InvocableVariable(required=false label='Salutation' description='Salutation')
        public String salutation;
        
        @InvocableVariable(required=false label='Single Name Only' description='Single Name Only')
        public Boolean singleNameOnly;
        
        @InvocableVariable(required=false label='First Name' description='First Name')
        public String firstName;
        
        @InvocableVariable(required=false label='Middle Name' description='Middle Name')
        public String middleName;
        
        @InvocableVariable(required=true label='Last Name' description='Last Name')
        public String lastName;
        
        @InvocableVariable(required=true label='Email' description='Email')
        public String email;
        
        @InvocableVariable(required=true label='Timezone' description='Timezone')
        public String timezone;
        
        @InvocableVariable(required=false label='Healthcare Professional Type' description='Healthcare Professional Type')
        public String healthcareProfessionalType;
        
        @InvocableVariable(required=true label='Role' description='Role')
        public String role;
        
        @InvocableVariable(required=true label='Practices' description='List of Healthcare Facilities')
        public List<HealthcareFacility> practices;
        
        @InvocableVariable(required=true label='Tenant ID' description='Tenant ID')
        public String tenantId;
    }
    
    public class Response {
        @InvocableVariable(label='UserProvisioningStaging ID' description='UserProvisioningStaging Record ID')
        public Id userProvisioningStagingId;
        
        @InvocableVariable(label='Input JSON' description='Input JSON String')
        public String inputJSON;
    }
    
    @InvocableMethod(label='Create UserProvisioningStaging Record')
    public static List<Response> run(List<Request> requests) {
        List<Response> responses = new List<Response>();
        
        try {
            // Validate requests list
            if (requests == null || requests.isEmpty()) {
                throw new FlowException('Requests list is null or empty');
            }
            
            // Collect all unique persona ID + tenant ID pairs for bulk query
            // Using Set<String> with composite key to preserve the exact pairs
            Set<String> personaTenantPairs = new Set<String>();
            Set<String> personaIds = new Set<String>();
            Set<String> tenantIds = new Set<String>();
            
            for (Request req : requests) {
                if (!String.isBlank(req.role) && !String.isBlank(req.tenantId)) {
                    String compositeKey = req.role + '|' + req.tenantId;
                    personaTenantPairs.add(compositeKey);
                    personaIds.add(req.role);
                    tenantIds.add(req.tenantId);
                } else {
                    Nebula.Logger.warn('Request skipped: role or tenantId is blank. Role: ' + req.role + ', TenantId: ' + req.tenantId)
                        .addTag('RequestSkipped')
                        .addTag('MissingPersonaOrTenant');
                }
            }
            
            // Bulk query all personas at once using the exact pairs
            Map<String, String> personaNameMap = getPersonaNamesByIds(personaTenantPairs, personaIds, tenantIds);
            
            // Prepare collections for bulk operations
            List<UserProvisioningStaging__c> stagingRecords = new List<UserProvisioningStaging__c>();
            List<String> inputJSONList = new List<String>();
            
            // Build records to insert (no DML in loop)
            for (Request req : requests) {
                // Validate required fields
                validateRequest(req);
                
                // Create JSON string from input fields (pass map instead of querying)
                String inputJSON = createInputJSON(req, personaNameMap);
                inputJSONList.add(inputJSON);
                
                // Create UserProvisioningStaging record
                UserProvisioningStaging__c staging = new UserProvisioningStaging__c(
                    Stage__c = AddUserUtility.STAGE_CREATE_USER_IDP,
                    ProcessingStatus__c = AddUserUtility.STATUS_IN_PROGRESS,
                    TenantId__c = req.tenantId,
                    InputJSON__c = inputJSON
                );
                stagingRecords.add(staging);
            }
            
            // Bulk insert using AddUserUtility
            AddUserUtility.createStagingRecords(stagingRecords);
            
            // Process results and prepare responses
            for (Integer i = 0; i < stagingRecords.size(); i++) {
                UserProvisioningStaging__c staging = stagingRecords[i];
                Request req = requests[i];
                
                Nebula.Logger.info('UserProvisioningStaging record created: ' + staging.Id + ', Tenant ID: ' + req.tenantId + ', Stage: ' + AddUserUtility.STAGE_CREATE_USER_IDP + ', Status: ' + AddUserUtility.STATUS_IN_PROGRESS)
                    .setRecordId(staging.Id)
                    .addTag('StagingCreationSuccess');
                
                // Prepare response
                Response resp = new Response();
                resp.userProvisioningStagingId = staging.Id;
                resp.inputJSON = inputJSONList[i];
                responses.add(resp);
            }
            
        } catch (FlowException fe) {
            Nebula.Logger.error('Flow validation error in CreateUserProvisioningStaging: ' + fe.getMessage())
                .addTag('ValidationFailure');
            throw fe;
        } catch (Exception e) {
            Nebula.Logger.error('Error in CreateUserProvisioningStaging: ' + e.getMessage())
                .setExceptionDetails(e)
                .addTag('Exception')
                .addTag('UserProvisioningStagingCreationFailure');
            throw new FlowException('Error creating UserProvisioningStaging record: ' + e.getMessage());
        } finally {
            Nebula.Logger.saveLog();
        }
        
        return responses;
    }
    
    /**
     * @description Validates request object has all required fields
     * @param req Request object to validate
     * @throws FlowException if validation fails
     */
    private static void validateRequest(Request req) {
        if (String.isBlank(req.lastName)) {
            throw new FlowException('Last Name is required');
        }
        if (String.isBlank(req.email)) {
            throw new FlowException('Email is required');
        }
        if (String.isBlank(req.timezone)) {
            throw new FlowException('Timezone is required');
        }
        if (String.isBlank(req.role)) {
            throw new FlowException('Role is required');
        }
        if (req.practices == null || req.practices.isEmpty()) {
            throw new FlowException('At least one practice is required');
        }
        if (String.isBlank(req.tenantId)) {
            throw new FlowException('Tenant ID is required');
        }
    }
    
    /**
     * @description Creates JSON string from request inputs
     * @param req Request object
     * @param personaNameMap Map of persona ID + tenant ID -> persona name
     * @return String JSON representation
     */
    private static String createInputJSON(Request req, Map<String, String> personaNameMap) {
        Map<String, Object> jsonMap = new Map<String, Object>();
        
        jsonMap.put('salutation', req.salutation);
        jsonMap.put('singleNameOnly', req.singleNameOnly != null ? req.singleNameOnly : false);
        jsonMap.put('firstName', req.firstName);
        jsonMap.put('middleName', req.middleName);
        jsonMap.put('lastName', req.lastName);
        jsonMap.put('email', req.email);
        jsonMap.put('timezone', req.timezone);
        jsonMap.put('healthcareProfessionalType', req.healthcareProfessionalType);
        
        // Get Persona Name from map using composite key
        String compositeKey = req.role + '|' + req.tenantId;
        String personaName = personaNameMap.get(compositeKey);
        if (String.isBlank(personaName)) {
            throw new FlowException('Persona not found for ID: ' + req.role + ' and Tenant ID: ' + req.tenantId);
        }
        jsonMap.put('role', personaName);
        
        // Extract practice names from HealthcareFacility objects
        List<String> practiceNames = new List<String>();
        if (req.practices != null && !req.practices.isEmpty()) {
            for (HealthcareFacility facility : req.practices) {
                if (facility != null && facility.Name != null) {
                    practiceNames.add(facility.Name);
                }
            }
        }
        jsonMap.put('practices', practiceNames);
        
        return JSON.serialize(jsonMap, true);
    }
    
    /**
     * @description Bulk retrieves Persona Names from Persona IDs using exact personaId+tenantId pairs
     * @param personaTenantPairs Set of composite keys (personaId|tenantId)
     * @param personaIds Set of persona IDs
     * @param tenantIds Set of tenant IDs
     * @return Map<String, String> Map of composite key (personaId|tenantId) -> Persona Name
     */
    private static Map<String, String> getPersonaNamesByIds(
        Set<String> personaTenantPairs, 
        Set<String> personaIds, 
        Set<String> tenantIds
    ) {
        Map<String, String> personaNameMap = new Map<String, String>();
        
        if (personaTenantPairs.isEmpty()) {
            return personaNameMap;
        }
        
        // Query all personas that match any of the IDs (may return more than needed)
        List<Persona__c> personas = [
            SELECT Id, Name, TenantId__c 
            FROM Persona__c 
            WHERE Id IN :personaIds 
            AND TenantId__c IN :tenantIds 
            WITH SYSTEM_MODE
        ];
        
        // Build map only with the exact pairs we need (filters out incorrect combinations)
        for (Persona__c persona : personas) {
            String compositeKey = persona.Id + '|' + persona.TenantId__c;
            // Only add if this exact pair was requested
            if (personaTenantPairs.contains(compositeKey)) {
                personaNameMap.put(compositeKey, persona.Name);
            }
        }
        
        return personaNameMap;
    }
}