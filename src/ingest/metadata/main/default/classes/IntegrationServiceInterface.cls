/**
 * @description Interface for integration service implementations
 * Defines the contract for building payloads, processing responses, and configuring HTTP requests
 */
public interface IntegrationServiceInterface {
    /**
     * @description Builds the payload for the integration request
     * @param input The BaseDTO input containing request data
     * @return String The serialized payload
     */
    String buildPayload(BaseDTO input);

    /**
     * @description Processes the HTTP response and converts it to a BaseDTO
     * @param response The HttpResponse received from the integration
     * @return BaseDTO The processed response as a DTO
     */
    BaseDTO processResponse(HttpResponse response);

    /**
     * @description Gets the HTTP method for the request
     * @return String The HTTP method (e.g., GET, POST, PUT, DELETE)
     */
    String getMethod();

    /**
     * @description Gets the endpoint URL for the integration
     * @return String The endpoint URL
     */
    String getEndpoint();
}