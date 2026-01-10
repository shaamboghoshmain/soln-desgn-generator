/**
 * @description Service class for UMI Reactivate User integration
 * Implements IntegrationServiceInterface to handle user reactivation requests
 */
public class UMIReactivateUserService implements IntegrationServiceInterface {
    // Constants for HTTP method and endpoint
    private static final String HTTP_METHOD = 'PUT';
    private static final String ENDPOINT = '/ums/user/reactivate';

    // Store Request DTO
    private UserStatusRequestDTO request;

    /**
     * @description Custom exception class for UMI Reactivate User Service
     */
    @SuppressWarnings('PMD.EmptyStatementBlock')
    public class UMIReactivateUserServiceException extends Exception {}

    /**
     * @description Returns the HTTP method for the reactivate user request
     * @return String The HTTP method PUT
     */
    public String getMethod() {
        return HTTP_METHOD;
    }

    /**
     * @description Returns the endpoint for the reactivate user request
     * @return String The endpoint path
     */
    public String getEndpoint() {
        return ENDPOINT;
    }

    /**
     * @description Builds the JSON payload from UserStatusRequestDTO
     * @param input The BaseDTO input (must be UserStatusRequestDTO)
     * @return String The serialized JSON payload
     * @throws IllegalArgumentException if input is not UserStatusRequestDTO
     */
    public String buildPayload(BaseDTO input) {
        if (!(input instanceof UserStatusRequestDTO)) {
            throw new IllegalArgumentException('Input must be an instance of UserStatusRequestDTO');
        }

        request = (UserStatusRequestDTO) input;

        // Build JSON payload
        Map<String, Object> payload = request.getValues();
        
        return JSON.serialize(payload);
    }

    /**
     * @description Processes the HTTP response and converts it to UserStatusResponseDTO
     * @param response The HttpResponse received from the integration
     * @return BaseDTO The UserStatusResponseDTO containing the response data
     * @throws IllegalArgumentException if response body is invalid
     */
    public BaseDTO processResponse(HttpResponse response) {

        UserStatusResponseDTO responseDto = new UserStatusResponseDTO();
        Nebula.logger.debug('Processing response: ' + response);
        
        if (response != null && String.isNotBlank(response.getBody())) {
            responseDto = parseResponse(response);
        } else if(response==null && (!OrgSettingsCache.isUserManagementAPIEnabled())){//HZCM-1289: handle mock response 
            // Set success message for successful reactivation
            responseDto.setMessage('User reactivated successfully');
            responseDto.setStatusCode(200);
        } else{
            Nebula.Logger.error('Error in UMIReactivateUserService.processResponse: ' + response).addTag('UMIReactivateUserService');
            throw new UMIReactivateUserServiceException('Failed to process response : ' + response);
        }

        return responseDto;
    }

    /**
     * @description Parses the response body and converts it to UserStatusResponseDTO
     * @param response The HttpResponse received from the integration
     * @return UserStatusResponseDTO The UserStatusResponseDTO containing the response data
     * @throws IllegalArgumentException if response body is invalid
     */
    private UserStatusResponseDTO parseResponse(HttpResponse response) {
        UserStatusResponseDTO responseDto = new UserStatusResponseDTO();
        try {
            Map<String, Object> responseBody = (Map<String, Object>) JSON.deserializeUntyped(response.getBody());
            
            if (responseBody.containsKey('message')) {
                responseDto.setMessage((String) responseBody.get('message'));
            }
            if (responseBody.containsKey('errorCode')) {
                responseDto.setErrorCode((String) responseBody.get('errorCode'));
            }

            responseDto.setStatusCode(response.getStatusCode());

        } catch (Exception e) {
            Nebula.Logger.error('Error in UMIReactivateUserService.parseResponse: ' + e.getMessage(), e).addTag('UMIReactivateUserService');
            throw new UMIReactivateUserServiceException('Failed to parse response body: ' + e.getMessage());
        }
        return responseDto;
    }
}