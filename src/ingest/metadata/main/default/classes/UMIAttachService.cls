/**
 * @description Service class for UMI Attach integration
 * Implements IntegrationServiceInterface to handle user attach requests
 */
public class UMIAttachService implements IntegrationServiceInterface {
    // Constants for HTTP method and endpoint
    private static final String HTTP_METHOD = 'POST';
    private static final String ENDPOINT = '/ums/user/attach';

    // HZCM-1289: store Request DTO for mock response
    private AttachRequestDTO request;

    /**
     * @description Returns the HTTP method for the attach request
     * @return String The HTTP method POST
     */
    public String getMethod() {
        return HTTP_METHOD;
    }

    /**
     * @description Returns the endpoint for the attach request
     * @return String The endpoint path
     */
    public String getEndpoint() {
        return ENDPOINT;
    }

    /**
     * @description Builds the JSON payload from AttachRequestDTO
     * @param input The BaseDTO input (must be AttachRequestDTO)
     * @return String The serialized JSON payload
     * @throws IllegalArgumentException if input is not AttachRequestDTO or mandatory fields are missing
     */
    public String buildPayload(BaseDTO input) {
        if (!(input instanceof AttachRequestDTO)) {
            throw new IllegalArgumentException('Input must be an instance of AttachRequestDTO');
        }

        request = (AttachRequestDTO) input;

        // Build JSON payload
        Map<String, Object> payload = request.getValues();
        
        return JSON.serialize(payload);
    }

    /**
     * @description Processes the HTTP response and converts it to AttachResponseDTO
     * @param response The HttpResponse received from the integration
     * @return BaseDTO The AttachResponseDTO containing the response data
     * @throws IllegalArgumentException if response body is invalid
     */
    public BaseDTO processResponse(HttpResponse response) {
        AttachResponseDTO responseDto = new AttachResponseDTO();
        Nebula.logger.debug('Processing response: ' + response);
        if (response != null && String.isNotBlank(response.getBody())) {
            responseDto = parseResponse(response);
        }else if(response==null && (!OrgSettingsCache.isUserManagementAPIEnabled())){//HZCM-1289: handle mock response 
            responseDto.setUsername(request.getEmail());
            responseDto.setStatusCode(201);
        }
        else{
            throw new IllegalArgumentException('Failed to process response : ' + response);
        }

        return responseDto;
    }

    /**
     * @description Parses the response body and converts it to AttachResponseDTO
     * @param response The HttpResponse received from the integration
     * @return AttachResponseDTO The AttachResponseDTO containing the response data
     * @throws IllegalArgumentException if response body is invalid
     */
    private AttachResponseDTO parseResponse(HttpResponse response) {
        AttachResponseDTO responseDto = new AttachResponseDTO();
        try {

            Map<String, Object> responseBody = (Map<String, Object>) JSON.deserializeUntyped(response.getBody());
            
            if (responseBody.containsKey('username')) {
                responseDto.setUsername((String) responseBody.get('username'));
            }
            if (responseBody.containsKey('errorCode')) {
                responseDto.setError((String) responseBody.get('errorCode'));
            }
            if (responseBody.containsKey('message')) {
                responseDto.setMessage((String) responseBody.get('message'));
            }

            responseDto.setStatusCode(response.getStatusCode());

        } catch (Exception e) {
            throw new IllegalArgumentException('Failed to parse response body: ' + e.getMessage());
        }
        return responseDto;
    }


}