/**
 * @description Apex Action to create users in IDP (AWS Cognito) via UserManagementIntegrationService.
 *              Updates UserProvisioningStaging record with API response.
 */
public without sharing class AttachIDPUserCreation {
    
    private static final String STAGE_CREATE_USER_IDP = 'Create User in IDP';
    private static final String STATUS_IN_PROGRESS = 'In Progress';
    private static final String STATUS_FAILED = 'Failed';
    private static final String ROLE_ORG_ADMINISTRATOR = 'Organisation Administrator';
    private static final Integer SUCCESS_STATUS_CODE = 201;

    class AttachIDPUserCreationException extends Exception {}
    public class Request {
        @InvocableVariable(required=true label='UserProvisioningStaging ID' description='UserProvisioningStaging Record ID')
        public Id userProvisioningStagingId;
        
        @InvocableVariable(required=true label='Input JSON' description='Input JSON String')
        public String inputJSON;
        
        @InvocableVariable(required=true label='Email' description='User Email')
        public String email;
        
        @InvocableVariable(label='First Name' description='First Name')
        public String firstName;
        
        @InvocableVariable(required=true label='Last Name' description='Last Name')
        public String lastName;
        
        @InvocableVariable(required=true label='Tenant ID' description='Tenant ID')
        public String tenantId;
    }
    
    public class Response {
        @InvocableVariable(label='IDP User ID' description='IDP User ID from response')
        public String idpUserId;
        
        @InvocableVariable(label='Correlation ID' description='Correlation ID from response')
        public String correlationId;
        
        @InvocableVariable(label='Success' description='Whether the API call was successful')
        public Boolean success;
        
        @InvocableVariable(label='Username' description='Generated unique username to be used in Salesforce')
        public String username;
    }
    
    @InvocableMethod(label='Attach IDP User Creation')
    public static List<Response> run(List<Request> requests) {
        List<Response> responses = new List<Response>();
        try {
            validateRequestsList(requests);
            
            for (Request req : requests) {
                Response resp = processRequest(req);
                responses.add(resp);
            }
            
        } catch (FlowException fe) {
            throw fe;
        } catch (Exception e) {
            Nebula.Logger.error('Error in AttachIDPUserCreation: ' + e.getMessage())
                .setExceptionDetails(e)
                .addTag('Exception')
                .addTag('IDPAttachUserFailure');
            throw new FlowException(e.getMessage());
        } finally {
            Nebula.Logger.saveLog();
        }
        return responses;
    }
    
    /**
     * @description Validates requests list is not null or empty
     * @param requests List of Request objects
     * @throws FlowException if validation fails
     */
    private static void validateRequestsList(List<Request> requests) {
        if (requests == null || requests.isEmpty()) {
            throw new FlowException('Requests list is null or empty');
        }
    }
    
    /**
     * @description Processes a single IDP user creation request
     * @param req Request object with user data
     * @return Response object with results
     * @throws FlowException if processing fails
     */
    private static Response processRequest(Request req) {
        validateRequest(req);
        
        Response resp = new Response();
        resp.success = false;
        
        try {
            // Parse input data and build IDP request
            AttachRequestDTO attachRequest = buildAttachRequest(req);
            
            // Store the generated username for return to Flow
            resp.username = attachRequest.getReferenceId();
            
            // Call IDP service
            AttachResponseDTO idpResponse = callIDPService(attachRequest);
            
            // Process response and update staging
            processIDPResponse(req, idpResponse, resp);
            
        }  catch (AttachIDPUserCreationException ae) {
            throw ae;
        }catch (Exception e) {
            handleRequestException(req, e);
        }
        
        return resp;
    }
    
    /**
     * @description Builds AttachRequestDTO from Request data
     * @param req Request object with user data
     * @return AttachRequestDTO with all required fields populated
     * @throws FlowException if data parsing fails
     */
    private static AttachRequestDTO buildAttachRequest(Request req) {
        // Parse inputJSON to get role and phone
        Map<String, Object> inputData = parseInputJSON(req.inputJSON);
        String role = (String) inputData.get('role');
        String phone = (String) inputData.get('phone');
        
        // Get custom Tenant ID
        String customTenantId = getTenantCustomId(req.tenantId);
        
        // Generate referenceId
        String referenceId = generateUniqueUsername(req.email, customTenantId);
        
        // Build AttachRequestDTO
        AttachRequestDTO attachRequest = new AttachRequestDTO();
        attachRequest.setReferenceId(referenceId);
        attachRequest.setGivenName(req.firstName);
        attachRequest.setFamilyName(req.lastName);
        attachRequest.setEmail(req.email);
        attachRequest.setPhone(phone);
        attachRequest.setTenantId(customTenantId);
        attachRequest.setActive(false);
        attachRequest.setPersona(role);
        attachRequest.setCanManageUsers(determineCanManageUsers(role));
        
        return attachRequest;
    }
    
    /**
     * @description Calls UserManagementIntegrationService to create user in IDP
     * @param attachRequest Request DTO with user data
     * @return AttachResponseDTO with IDP response
     * @throws Exception if service call fails
     */
    private static AttachResponseDTO callIDPService(AttachRequestDTO attachRequest) {
        UserManagementActions service = new UserManagementActions();
        BaseDTO baseResponse = service.attachUser(attachRequest);

        return (AttachResponseDTO) baseResponse;
    }
    
    /**
     * @description Processes IDP response and updates staging record
     * @param req Original request object;
     * @param idpResponse IDP service response
     * @param resp Response object to populate
     * @throws FlowException if IDP creation failed
     */
    private static void processIDPResponse(Request req, AttachResponseDTO idpResponse, Response resp) {
        try {
            Integer statusCode = idpResponse.getStatusCode();
            Boolean isSuccess = isIDPResponseSuccess(idpResponse, statusCode);
        
            if (isSuccess) {
                handleIDPSuccess(req, idpResponse, statusCode, resp);
            } else {
                handleIDPFailure(req, idpResponse, statusCode);
            }
        }catch (Exception e) {
            throw new AttachIDPUserCreationException(e.getMessage()+ ',AttachIDPUserCreationException');
        }
    }
    
    /**
     * @description Checks if IDP response indicates success
     * @param idpResponse IDP service response
     * @param statusCode HTTP status code
     * @return Boolean true if success, false otherwise
     */
    private static Boolean isIDPResponseSuccess(AttachResponseDTO idpResponse, Integer statusCode) {
        Boolean isSuccessStatusCode = (statusCode == SUCCESS_STATUS_CODE);
        Boolean hasNoError = String.isBlank(idpResponse.getError());
        return isSuccessStatusCode && hasNoError;
    }
    
    /**
     * @description Handles successful IDP user creation
     * @param req Original request object
     * @param idpResponse IDP service response
     * @param statusCode HTTP status code
     * @param resp Response object to populate
     */
    private static void handleIDPSuccess(Request req, AttachResponseDTO idpResponse, Integer statusCode, Response resp) {
        String correlationId = idpResponse.getCorrelationId();
        
        AddUserUtility.updateIDPCreationSuccess(req.userProvisioningStagingId,  idpResponse.getUsername(),  correlationId,   req.inputJSON);
        
        resp.success = true;
        resp.idpUserId = idpResponse.getUsername();
        resp.correlationId = correlationId;
        
        Nebula.Logger.info('IDP User created successfully - Username: ' + idpResponse.getUsername() + ', Status Code: ' + statusCode + ', Correlation ID: ' + correlationId)
            .setRecordId(req.userProvisioningStagingId)
            .addTag('IDPCreationSuccess');
    }
    
    /**
     * @description Handles failed IDP user creation
     * @param req Original request object
     * @param idpResponse IDP service response
     * @param statusCode HTTP status code
     * @throws FlowException with error message
     */
    private static void handleIDPFailure(Request req, AttachResponseDTO idpResponse, Integer statusCode) {
        String errorMessage = buildErrorMessage(idpResponse, statusCode);
        String correlationId = idpResponse.getCorrelationId();
        
        Nebula.Logger.error('IDP User creation failed: ' + errorMessage + ', Correlation ID: ' + correlationId)
            .setRecordId(req.userProvisioningStagingId)
            .addTag('IDPCreationFailure');
        throw new FlowException(errorMessage);
    }
    
    /**
     * @description Builds error message from IDP response
     * @param idpResponse IDP service response
     * @param statusCode HTTP status code
     * @return String formatted error message
     */
    private static String buildErrorMessage(AttachResponseDTO idpResponse, Integer statusCode) {
        String errorMessage = 'Status Code: ' + statusCode;
        if (String.isNotBlank(idpResponse.getError())) {
            errorMessage += ', Error: ' + idpResponse.getError();
        }
        if (String.isNotBlank(idpResponse.getMessage())) {
            errorMessage += ', Message: ' + idpResponse.getMessage();
        }
        return errorMessage;
    }
    
    /**
     * @description Handles exceptions during request processing
     * @param req Original request object
     * @param e Exception that occurred
     * @throws FlowException with error message
     */
    private static void handleRequestException(Request req, Exception e) {
        Nebula.Logger.error('Exception in AttachIDPUserCreation: ' + e.getMessage())
            .setExceptionDetails(e)
            .setRecordId(req.userProvisioningStagingId)
            .addTag('Exception')
            .addTag('IDPCalloutException');
        
        throw new FlowException(e.getMessage());
    }
    
    /**
     * @description Parses inputJSON to extract role, phone, and other user data
     * @param inputJSON JSON string with user data
     * @return Map<String, Object> with parsed data
     * @throws FlowException if parsing fails
     */
    private static Map<String, Object> parseInputJSON(String inputJSON) {
        try {
            Map<String, Object> inputData = (Map<String, Object>) JSON.deserializeUntyped(inputJSON);
            return inputData;
        } catch (Exception e) {
            Nebula.Logger.error('Failed to parse inputJSON: ' + e.getMessage())
                .setExceptionDetails(e)
                .addTag('InputJSON Parse Error');
            throw new FlowException('Failed to parse input JSON: ' + e.getMessage());
        }
    }
    
    /**
     * @description Gets custom Tenant ID from Tenant__c.TenantID__c field
     * First checks TenantRecordUtility cache, then queries if not available
     * @param tenantIdInput Tenant record ID
     * @return String custom Tenant ID value (TenantID__c field)
     * @throws FlowException if tenant not found or field is blank
     */
    private static String getTenantCustomId(String tenantIdInput) {
        // If input is blank, throw error
        if (String.isBlank(tenantIdInput)) {
            throw new FlowException('Tenant ID is required');
        }
        
        // Try to get from TenantRecordUtility cache first
        String cachedTenantId = TenantRecordUtility.getTenantCustomIdFromCache(tenantIdInput);
        if (String.isNotBlank(cachedTenantId)) {
            return cachedTenantId;
        }
        
        // Cache miss or mismatch - query Tenant__c to get the custom TenantID__c field value
        try {
            List<Tenant__c> tenants = [
                SELECT TenantID__c 
                FROM Tenant__c 
                WHERE Id = :tenantIdInput 
                WITH SYSTEM_MODE 
                LIMIT 1
            ];
            
            if (tenants.isEmpty()) {
                throw new FlowException('Tenant record not found for ID: ' + tenantIdInput);
            }
            
            if (String.isBlank(tenants[0].TenantID__c)) {
                throw new FlowException('Tenant record has blank TenantID__c field');
            }
            
            return tenants[0].TenantID__c;
            
        } catch (QueryException qe) {
            Nebula.Logger.error('Query exception while fetching Tenant: ' + qe.getMessage())
                .setExceptionDetails(qe)
                .addTag('Tenant Query Error');
            throw new FlowException('Failed to query Tenant record: ' + qe.getMessage());
        }
    }
    
    /**
     * @description Generates unique username using timestamp and email prefix
     * @param userEmail User email address
     * @param userAlias User alias
     * @return String generated unique username
     */
    public static String generateUniqueUsername(String userEmail, String tenantId) {
        String timestamp = String.valueOf(System.currentTimeMillis()).right(12);
        String emailPrefix = userEmail.substring(0, Math.min(20, userEmail.indexOf('@')));
        String username = timestamp + '.' + emailPrefix + '@' + tenantId + '.com';
        // Remove whitespace from the username
        username = username.replaceAll('\\s+', '');
        return username;
    }
    
    /**
     * @description Generates user alias from first and last name
     * @param firstName First name
     * @param lastName Last name
     * @return String generated alias (max 8 characters)
     */
    private static String generateAlias(String firstName, String lastName) {
        String alias = firstName.substring(0, Math.min(firstName.length(), 4)) +
            lastName.substring(0, Math.min(lastName.length(), 4));
            
        return alias.length() > 8 ? alias.substring(0, 8) : alias;
    }
    
    /**
     * @description Determines if user can manage other users based on role
     * @param role User's role/persona
     * @return Boolean true if Organisation Administrator, false otherwise
     */
    private static Boolean determineCanManageUsers(String role) {
        return String.isNotBlank(role) && role.equals(ROLE_ORG_ADMINISTRATOR);
    }
    
    /**
     * @description Validates request object has all required fields
     * @param req Request object to validate
     * @throws FlowException if validation fails
     */
    private static void validateRequest(Request req) {
        if (req.userProvisioningStagingId == null) {
            throw new FlowException('UserProvisioningStaging ID is required');
        }
        if (String.isBlank(req.inputJSON)) {
            throw new FlowException('Input JSON is required');
        }
        if (String.isBlank(req.email)) {
            throw new FlowException('Email is required');
        }
        if (String.isBlank(req.lastName)) {
            throw new FlowException('Last Name is required');
        }
        if (String.isBlank(req.tenantId)) {
            throw new FlowException('Tenant ID is required');
        }
    }
}