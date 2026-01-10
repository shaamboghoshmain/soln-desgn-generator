/**
 * @description Apex action class for retrieving user roles (personas) and account information
 * This class is designed to be called from Flow as an Invocable Action
 * @group Flow Actions
 * @author Salesforce Development Team
 * @date 2025
 */
@namespaceAccessible
public without sharing class GetUserRoles {
    
    /**
     * @description Custom exception class for GetUserRoles operations
     */
    public class GetUserRolesException extends Exception {}
    
    /**
     * @description Input wrapper class for the invocable method
     */
    public class Request {
        @InvocableVariable(
            label='Account ID' 
            description='ID of the Account record to retrieve' 
            required=true
        )
        public String accountId;
    }
    
    /**
     * @description Output wrapper class for the invocable method
     */
    public class Response {
        @InvocableVariable(
            label='Available Roles' 
            description='List of available Persona/Roles for the tenant'
        )
        public List<Persona__c> availableRoles;
        
        @InvocableVariable(
            label='User Persona Record' 
            description='Current active UserPersona record for the account'
        )
        public UserPersona__c userPersonaRecord;
        
        @InvocableVariable(
            label='Tenant ID' 
            description='TenantID__c value from the current user'
        )
        public String tenantId;
        
        @InvocableVariable(
            label='Success' 
            description='Indicates if operation was successful'
        )
        public Boolean success;
        
        @InvocableVariable(
            label='Error Message' 
            description='Error message if operation failed'
        )
        public String errorMessage;
    }
    
    /**
     * @description Invocable method to retrieve user roles and persona information
     * This method fetches the UserPersona record and available Persona roles for the current user's tenant
     * @param requests List of Request objects containing accountId
     * @return List<Response> containing UserPersona record, available roles, tenant ID, success status, and error message
     * @throws GetUserRolesException if validation fails or required data is not found
     */
    @InvocableMethod(
        label='Get User Roles' 
        description='Retrieves user persona and available persona roles for the user' 
        category='User Management'
    )
    public static List<Response> getAccountAndRelatedData(List<Request> requests) {
        List<Response> responses = new List<Response>();
        
        for (Request request : requests) {
            Response response = new Response();
            response.success = false; // Default to false
            
            try {
                Nebula.Logger.info('Starting GetUserRoles.getAccountAndRelatedData')
                    .addTag('GetUserRoles');
                
                // Validate input
                validateRequest(request);
                
                // Step 1: Retrieve current user's Tenant ID
                String userTenantId = retrieveUserTenantId();
                response.tenantId = userTenantId; // Populate tenantId in response
                
                // Step 2: Retrieve User Persona Record
                response.userPersonaRecord = retrieveUserPersonaRecord(request.accountId, userTenantId);
                
                // Step 3: Retrieve Available Roles for the tenant using TenantID relationship
                if (String.isNotBlank(userTenantId)) {
                    response.availableRoles = retrieveAvailableRoles(userTenantId);
                }
                
                // Set success flag
                response.success = true;
                
                Nebula.Logger.info('Successfully completed GetUserRoles.getAccountAndRelatedData')
                    .addTag('GetUserRoles');
                
            } catch (GetUserRolesException e) {
                handleException(response, e, 'Validation or data retrieval error');
            } catch (QueryException e) {
                handleException(response, e, 'Database query error');
            } catch (Exception e) {
                handleException(response, e, 'Unexpected error');
            }
            
            responses.add(response);
        }
        
        // Save all logs at once
        Nebula.Logger.saveLog();
        
        return responses;
    }
    
    /**
     * @description Validates the input request parameters
     * @param request Request object to validate
     * @throws GetUserRolesException if validation fails
     */
    @TestVisible
    private static void validateRequest(Request request) {
        if (request == null) {
            Nebula.Logger.error('Request object is null')
                .addTag('GetUserRoles')
                .addTag('Input Validation');
            throw new GetUserRolesException('Request cannot be null');
        }
        
        if (String.isBlank(request.accountId)) {
            Nebula.Logger.error('Account ID is blank or null')
                .addTag('GetUserRoles')
                .addTag('Input Validation');
            throw new GetUserRolesException('Account ID is required');
        }
    }
    
    
    /**
     * @description Retrieves the TenantID__c value from the current running user
     * This value is used to query Personas via the TenantID__r relationship
     * @return TenantID__c string value from User record
     * @throws GetUserRolesException if user does not have TenantID assigned
     */
    @TestVisible
    private static String retrieveUserTenantId() {
        String currentUserId = UserInfo.getUserId();
        
        // Query current user's TenantID
        List<User> users = [
            SELECT TenantID__c
            FROM User
            WHERE Id = :currentUserId
            WITH SYSTEM_MODE
            LIMIT 1
        ];
        
        if (users.isEmpty() || String.isBlank(users[0].TenantID__c)) {
            Nebula.Logger.warn('Current user does not have TenantID__c field populated')
                .addTag('GetUserRoles')
                .addTag('Data Retrieval');
            throw new GetUserRolesException('User does not have a Tenant assigned');
        }
        
        String tenantIdValue = users[0].TenantID__c;
        
        Nebula.Logger.info('Successfully retrieved User TenantID: ' + tenantIdValue)
            .addTag('GetUserRoles');
        
        return tenantIdValue;
    }
    
    /**
     * @description Retrieves the current active UserPersona record for the account
     * @param accountId Account SF Record ID
     * @param userTenantId TenantID__c value from User record
     * @return UserPersona__c record
     * @throws GetUserRolesException if UserPersona is not found
     */
    @TestVisible
    private static UserPersona__c retrieveUserPersonaRecord(String accountId, String userTenantId) {
        if (String.isBlank(accountId) || String.isBlank(userTenantId)) {
            Nebula.Logger.error('Account ID or Tenant ID is blank in retrieveUserPersonaRecord')
                .addTag('GetUserRoles')
                .addTag('Data Retrieval');
            throw new GetUserRolesException('Account ID and Tenant ID are required');
        }
        
        // Query active UserPersona using TenantID relationship
        List<UserPersona__c> userPersonas = [
            SELECT Id, PersonaName__c, Persona__c, Persona__r.PersonaAPIName__c, 
                   Persona__r.PermissionSetGroupApiName__c, User__c, User__r.Id, User__r.Username
            FROM UserPersona__c
            WHERE PersonAccount__c = :accountId
                AND StartDate__c <= TODAY
                AND EndDate__c = null
                AND TenantID__r.TenantID__c = :userTenantId
                AND User__c != null
            WITH SYSTEM_MODE
            ORDER BY CreatedDate DESC
            LIMIT 1
        ];
        
        if (userPersonas.isEmpty()) {
            Nebula.Logger.error('UserPersona not found for Account: ' + accountId)
                .addTag('GetUserRoles')
                .addTag('Data Retrieval');
            throw new GetUserRolesException('UserPersona not found for Account ID: ' + accountId);
        }
        
        Nebula.Logger.info('Successfully retrieved UserPersona: ' + userPersonas[0].Id)
            .addTag('GetUserRoles');
        
        return userPersonas[0];
    }
    
    /**
     * @description Retrieves available Persona roles for a given tenant using TenantID relationship
     * @param userTenantId TenantID__c value from User record
     * @return List of Persona__c records available for the tenant
     * @throws GetUserRolesException if tenant ID is blank or no roles are found
     */
    @TestVisible
    private static List<Persona__c> retrieveAvailableRoles(String userTenantId) {
        if (String.isBlank(userTenantId)) {
            Nebula.Logger.error('User Tenant ID is blank in retrieveAvailableRoles')
                .addTag('GetUserRoles')
                .addTag('Data Retrieval');
            throw new GetUserRolesException('Tenant ID is required');
        }
        
        // Query available personas/roles using the TenantID relationship
        List<Persona__c> availableRoles = [
            SELECT Id, Name, PersonaAPIName__c, PermissionSetGroupApiName__c, TenantID__r.TenantID__c
            FROM Persona__c
            WHERE TenantID__r.TenantID__c = :userTenantId
                AND IsTemplate__c = false
            WITH SYSTEM_MODE
            ORDER BY Name
        ];
        
        if (availableRoles.isEmpty()) {
            Nebula.Logger.error('No available roles found for TenantID: ' + userTenantId)
                .addTag('GetUserRoles')
                .addTag('Data Retrieval');
            throw new GetUserRolesException('No available roles found for Tenant ID: ' + userTenantId);
        }
        
        Nebula.Logger.info('Retrieved ' + availableRoles.size() + ' available roles for TenantID: ' + userTenantId)
            .addTag('GetUserRoles');
        
        return availableRoles;
    }
    
    /**
     * @description Handles exceptions and populates response with error details
     * @param response Response object to populate with error information
     * @param e Exception that was thrown
     * @param context Context description for the error
     */
    @TestVisible
    private static void handleException(Response response, Exception e, String context) {
        response.success = false;
        response.errorMessage = label.UpdateRoleErrorUpdatingRole;
        response.availableRoles = new List<Persona__c>(); // Ensure empty list on error
        
        Nebula.Logger.error(context + ': ' + e.getMessage())
            .setExceptionDetails(e)
            .addTag('GetUserRoles')
            .addTag('Error Handling');
    }
}