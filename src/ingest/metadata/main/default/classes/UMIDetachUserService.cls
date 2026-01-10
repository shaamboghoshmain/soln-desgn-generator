/**
 * @description Service class for UMI Detach integration
 * Implements IntegrationServiceInterface to handle user detach requests
 */
public class UMIDetachUserService implements IntegrationServiceInterface {
    // Constants for HTTP method and endpoint
    private static final String HTTP_METHOD = 'PUT';
    private static final String ENDPOINT = '/ums/user/detach';

    /**
     * @description Returns the HTTP method for the detach request
     * @return String The HTTP method PUT
     */
    public String getMethod() {
        return HTTP_METHOD;
    }

    /**
     * @description Returns the endpoint for the detach request
     * @return String The endpoint path
     */
    public String getEndpoint() {
        return ENDPOINT;
    }

    /**
     * @description Custom exception class for UMI Detach User Service
     */
    @SuppressWarnings('PMD.EmptyStatementBlock')
    public class UMIDetachUserServiceException extends Exception {}

    /**
     * @description Builds the JSON payload from DetachRequestDTO
     * @param input The BaseDTO input (must be DetachRequestDTO)
     * @return String The serialized JSON payload
     * @throws IllegalArgumentException if input is not DetachRequestDTO or mandatory fields are missing
     */
    public String buildPayload(BaseDTO input) {
        if (!(input instanceof DetachRequestDTO)) {
            throw new IllegalArgumentException('Input must be an instance of DetachRequestDTO');
        }

        DetachRequestDTO request = (DetachRequestDTO) input;

        // Validate mandatory fields
        request.validateMandatoryFields();

        // Build JSON payload
        Map<String, Object> payload = request.getValues();
        
        return JSON.serialize(payload);
    }

    /**
     * @description Processes the HTTP response and converts it to DetachResponseDTO
     * @param response The HttpResponse received from the integration
     * @return BaseDTO The DetachResponseDTO containing the response data
     * @throws IllegalArgumentException if response body is invalid
     */
    public BaseDTO processResponse(HttpResponse response) {
        DetachResponseDTO responseDto = new DetachResponseDTO();
        Nebula.logger.debug('Processing response: ' + response);
        // Check if User Management API is enabled for mocking
        if (!OrgSettingsCache.isUserManagementAPIEnabled()) {
            // Build mock response based on request
            responseDto.setMessage('User detached successfully');
            responseDto.setStatusCode(200);
            
            Nebula.Logger.debug('User Management API is enabled - returning mock detach response')
                .addTag('UMIDetachUserService');
        } else {
            // Process actual HTTP response
            responseDto = parseResponse(response);
        }

        return responseDto;
    }

    /**
     * @description Parses the HTTP response and returns a populated DetachResponseDTO
     * @param response The HttpResponse received from the integration
     * @return DetachResponseDTO The populated response DTO
     * @throws UMIDetachUserServiceException if response body is invalid
     */
    @TestVisible
    private DetachResponseDTO parseResponse(HttpResponse response) {
        DetachResponseDTO responseDto = new DetachResponseDTO();
        
        if (response != null && String.isNotBlank(response.getBody())) {

            try {

                Map<String, Object> responseBody = (Map<String, Object>) JSON.deserializeUntyped(response.getBody());
                
                if (responseBody.containsKey('message')) {
                    responseDto.setMessage((String) responseBody.get('message'));
                }
                if (responseBody.containsKey('errorCode')) {
                    responseDto.setError((String) responseBody.get('errorCode'));
                }
                if (responseBody.containsKey('errorMessage')) {
                    responseDto.setErrorMessage((String) responseBody.get('errorMessage'));
                }

                responseDto.setStatusCode(response.getStatusCode());

            } catch (Exception e) {
                Nebula.Logger.error('Error in UMIDetachUserService.parseResponse: ' + response);
                throw new UMIDetachUserServiceException('Failed to parse response body: ' + e.getMessage());
            }
        }
        
        return responseDto;
    }

}