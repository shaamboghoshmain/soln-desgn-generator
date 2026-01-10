/**
 * @description Service class for PRODA device activation via MuleSoft API.
 *              Handles secure callouts to PRODA activation endpoint for device registration
 *              and activation in the PRODA (Provider Digital Access) system.
 *              
 *              This service provides functionality to:
 *              - Validate activation request parameters
 *              - Make secure HTTP callouts to MuleSoft PRODA API
 *              - Process activation responses and handle errors
 *              - Return structured activation results
 * 
 * @group PRODA Integration
 * @see ActivationRequest
 * @see ActivationResult
 * @see ActivationStatus
 */
@NamespaceAccessible
public with sharing class PRODAActivationService {
    /**
     * @description Exception class for PRODA activation specific errors.
     *              Thrown when validation fails or API communication encounters issues.
     */
    public class PRODAActivationException extends Exception {}
    
    /**
     * @description Data Transfer Object (DTO) for PRODA device activation request.
     *              Contains all required parameters for device activation API call.
     */
    public class ActivationRequest {
        @AuraEnabled public String prodaOrgId;
        @AuraEnabled public String deviceName;
        @AuraEnabled public String activationCode;
        @AuraEnabled public String tenantId;
        
        /**
         * @description Constructor for ActivationRequest DTO.
         * @param prodaOrgId PRODA Organisation ID (RA Number) - Unique identifier for the healthcare provider organization
         * @param deviceName Unique Device Name - Human-readable name for the device being activated
         * @param activationCode One-time Device Activation Code (DAC) - Temporary code provided by PRODA for device activation
         * @param tenantId Tenant ID from selected Account - Salesforce record ID linking to the tenant record
         */
        public ActivationRequest(String prodaOrgId, String deviceName, String activationCode, String tenantId) {
            this.prodaOrgId = prodaOrgId;
            this.deviceName = deviceName;
            this.activationCode = activationCode;
            this.tenantId = tenantId;
        }
    }
    
    /**
     * @description Enum for activation result status.
     *              Defines the possible outcomes of a PRODA device activation attempt.
     */
    public enum ActivationStatus {
        /** @description Device activation completed successfully */
        SUCCESS,
        /** @description Device activation failed due to validation or API error */
        FAILURE
    }
    
    /**
     * @description Result wrapper for PRODA activation operations.
     *              Contains the outcome, message, and response data from activation attempts.
     */
    public class ActivationResult {
        @AuraEnabled public Boolean isSuccess { get; private set; }
        @AuraEnabled public String message { get; private set; }
        @AuraEnabled public Map<String, Object> activationResponse { get; private set; }
        
        /**
         * @description Constructor for ActivationResult wrapper.
         * @param status The activation status (SUCCESS or FAILURE)
         * @param message Human-readable result message describing the outcome
         * @param activationResponse The activation response data from PRODA API (null if failed)
         */
        public ActivationResult(ActivationStatus status, String message, Map<String, Object> activationResponse) {
            this.isSuccess = (status == ActivationStatus.SUCCESS);
            this.message = message;
            this.activationResponse = activationResponse;
        }
    }
    
    /**
     * @description Activates a PRODA device by making a secure callout to the MuleSoft API.
     *              Validates the request parameters, makes the HTTP callout, and processes the response.
     *              
     *              This method handles the complete activation workflow:
     *              1. Validates all required parameters
     *              2. Makes authenticated callout to PRODA API
     *              3. Processes successful or failed responses
     *              4. Returns structured result with status and data
     * 
     * @param request The ActivationRequest DTO containing all required data for the API call
     * @return ActivationResult The structured result containing success status, message, and response data
     * @throws PRODAActivationException If validation fails or API communication errors occur
     * @see ActivationRequest
     * @see ActivationResult
     */
    @NamespaceAccessible
    public static ActivationResult activateDevice(ActivationRequest request) {
        
        try {
            // Log method entry with request details for debugging
            String logDeviceName = (request != null && request.deviceName != null) ? request.deviceName : 'null';
            String logProdaOrgId = (request != null && request.prodaOrgId != null) ? request.prodaOrgId : 'null';
            String logTenantId = (request != null && request.tenantId != null) ? request.tenantId : 'null';
            Nebula.Logger.info('Starting PRODA device activation - DeviceName: ' + logDeviceName + ', ProdaOrgId: ' + logProdaOrgId + ', tenantId: ' + logTenantId)
                .addTag('PRODA Activation Start');
            
            // Step 1: Validate all required input parameters
            validateActivationRequest(request);
            
            // Step 2: Make secure HTTP callout to PRODA MuleSoft API
            HttpResponse response = makePRODACallout(request);
            
            // Step 3: Process response based on HTTP status code
            if (response.getStatusCode() == 200) {
                // Success: Process and return activation response data
                Map<String, Object> activationResponse = processSuccessfulActivation(request, response);
                return new ActivationResult(ActivationStatus.SUCCESS, 'Device activated successfully.', activationResponse);
            } else {
                // Failure: Process error response and return failure result
                return processFailedActivation(response);
            }
            
        } catch (PRODAActivationException e) {
            // Handle PRODA-specific validation or API errors
            String logDeviceName = (request != null && request.deviceName != null) ? request.deviceName : 'null';
            Nebula.Logger.error('PRODA activation failed: ' + e.getMessage() + ' - DeviceName: ' + logDeviceName)
                .addTag('PRODA Activation Error');
            return new ActivationResult(ActivationStatus.FAILURE, e.getMessage(), null);
            
        } catch (Exception e) {
            // Handle unexpected system errors
            String logDeviceName = (request != null && request.deviceName != null) ? request.deviceName : 'null';
            Nebula.Logger.error('Unexpected error during PRODA activation: ' + e.getMessage() + ' - DeviceName: ' + logDeviceName, e)
                .addTag('PRODA Unexpected Error');
            return new ActivationResult(ActivationStatus.FAILURE, 'An unexpected error occurred: ' + e.getMessage(), null);
            
        } finally {
            // Ensure all log entries are persisted
            Nebula.Logger.saveLog();
        }
    }
    
    /**
     * @description Validates the activation request parameters for completeness and format.
     *              Ensures all required fields are present and non-empty before making API callout.
     * 
     * @param request The activation request to validate (cannot be null)
     * @throws PRODAActivationException If any required parameter is null, empty, or invalid
     * @see ActivationRequest
     */
    private static void validateActivationRequest(ActivationRequest request) {
        // Validate request object is not null
        if (request == null) {
            throw new PRODAActivationException('Activation request cannot be null');
        }
        
        // Validate PRODA Organisation ID (RA Number) is provided
        if (String.isBlank(request.prodaOrgId)) {
            throw new PRODAActivationException('PRODA Organisation ID (RA Number) is required');
        }
        
        // Validate Device Name is provided
        if (String.isBlank(request.deviceName)) {
            throw new PRODAActivationException('Device Name is required');
        }
        
        // Validate Device Activation Code (DAC) is provided
        if (String.isBlank(request.activationCode)) {
            throw new PRODAActivationException('Device Activation Code (DAC) is required');
        }
        
        // Validate Tenant ID is provided
        if (request.tenantId == null) {
            throw new PRODAActivationException('Tenant ID is required');
        }
    }
    
    /**
     * @description Makes secure HTTP callout to PRODA MuleSoft API endpoint.
     *              Constructs the request with proper headers, authentication, and payload.
     * 
     * @param request The activation request containing all required parameters
     * @return HttpResponse The raw HTTP response from the PRODA API
     * @throws PRODAActivationException If HTTP callout fails or times out
     * @see ActivationRequest
     */
    private static HttpResponse makePRODACallout(ActivationRequest request) {
        try {
            // Step 1: Construct the HttpRequest for the MuleSoft PRODA endpoint
            HttpRequest req = new HttpRequest();
            req.setEndpoint('callout:th_dev__ProdaApi');
            req.setMethod('POST');
            req.setTimeout(120000); // 2 minutes timeout for API callout
            req.setHeader('Content-Type', 'application/json');
            req.setHeader('Accept', 'application/json');
            req.setHeader('x-tenant-id', request.tenantId);
            
            // Step 2: Build the request payload to match the MuleSoft API specification
            Map<String, Object> payload = new Map<String, Object>{
                'prodaOrgId' => request.prodaOrgId,
                'prodaDeviceName' => request.deviceName,
                'activationCode' => request.activationCode
            };
            
            req.setBody(JSON.serialize(payload));
            
            // Step 3: Log the request details for debugging
            Nebula.Logger.debug('Making PRODA API callout - Endpoint: ' + req.getEndpoint() + ', Method: ' + req.getMethod())
                .addTag('PRODA Callout');
            
            // Step 4: Execute the HTTP callout
            Http http = new Http();
            HttpResponse response = http.send(req);
            
            // Step 5: Log response details for debugging
            Nebula.Logger.debug('PRODA API response received - StatusCode: ' + response.getStatusCode() + ', ResponseSize: ' + response.getBody().length())
                .addTag('PRODA Response');
            
            return response;
            
        } catch (Exception e) {
            // Handle HTTP callout exceptions (timeout, network issues, etc.)
            Nebula.Logger.error('PRODA API callout failed: ' + e.getMessage(), e)
                .addTag('PRODA Callout Error');
            throw new PRODAActivationException('Failed to communicate with PRODA API: ' + e.getMessage());
        }
    }
    
    /**
     * @description Processes successful activation response from PRODA API.
     *              Deserializes the JSON response and validates the response format.
     * 
     * @param request The original activation request (used for logging context)
     * @param response The successful HTTP response from PRODA API (status code 200)
     * @return Map<String, Object> Deserialized response data containing activation details
     * @throws PRODAActivationException If response format is invalid or cannot be processed
     * @see ActivationRequest
     */
    private static Map<String, Object> processSuccessfulActivation(ActivationRequest request, HttpResponse response) {
        try {
            // Step 1: Deserialize the JSON response from PRODA API
            Map<String, Object> activationResponse = (Map<String, Object>) JSON.deserializeUntyped(response.getBody());
            
            // Step 2: Validate response format and content
            if (activationResponse == null || activationResponse.isEmpty()) {
                throw new PRODAActivationException('Invalid response format: deviceActivationResponse not found');
            }
            
            return activationResponse;
            
        } catch (PRODAActivationException e) {
            // Handle PRODA-specific response processing errors
            Nebula.Logger.error('Failed to process successful activation: ' + e.getMessage() + ' - DeviceName: ' + (request?.deviceName ?? 'null'))
                .addTag('PRODA Activation Error');
            throw new PRODAActivationException('Failed to process activation response: Invalid response format.');
            
        } catch (Exception e) {
            // Handle unexpected JSON parsing or processing errors
            Nebula.Logger.error('Failed to process successful activation: ' + e.getMessage(), e)
                .addTag('PRODA Processing Error');
            throw new PRODAActivationException('Failed to process activation response: ' + e.getMessage());
        }
    }
    
    /**
     * @description Processes failed activation response from PRODA API.
     *              Creates a failure result with error details from the HTTP response.
     * 
     * @param response The failed HTTP response from PRODA API (non-200 status code)
     * @return ActivationResult Failure result containing error message and null response data
     */
    private static ActivationResult processFailedActivation(HttpResponse response) {
        // Construct detailed error message with HTTP status and response body
        String errorMessage = 'Activation failed. Status: ' + response.getStatusCode() + ' Body: ' + response.getBody();
        
        // Log the failure details for debugging and monitoring
        Nebula.Logger.error('PRODA activation failed - StatusCode: ' + response.getStatusCode() + ', ResponseBody: ' + response.getBody())
            .addTag('PRODA Activation Failure');
        
        // Return failure result with error details
        return new ActivationResult(ActivationStatus.FAILURE, errorMessage, null);
    }
}