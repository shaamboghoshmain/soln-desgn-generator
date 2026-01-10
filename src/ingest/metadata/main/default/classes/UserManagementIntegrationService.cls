/**
 * @description Service class for User Management Integration
 * Handles integration-related operations including correlation ID generation
 */
public class UserManagementIntegrationService {
    
    // Static cache to store correlation ID per transaction
    private static String correlationIdCache = null;
    
    // Header constants
    private static final String HEADER_CONTENT_TYPE = 'Content-Type';
    private static final String HEADER_ACCEPT = 'Accept';
    private static final String HEADER_CORRELATION_ID = 'x-correlation-id';
    private static final String CONTENT_TYPE_JSON = 'application/json';

    /**
     * @description Attaches a user to the User Management system
     * Sets the handler class and makes the callout to attach the user
     * @param request The AttachRequestDTO containing user details
     * @return BaseDTO The response DTO (AttachResponseDTO) containing the username, errorCode, and message
     * @throws IllegalArgumentException if request is null or invalid
     */
    public AttachResponseDTO attachUser(AttachRequestDTO request) {
        if (request == null) {
            throw new IllegalArgumentException('AttachRequestDTO cannot be null');
        }

        // Set the handler class for this operation
        request.setHandlerClass('UMIAttachService');

        // Make the callout using the integration framework
        AttachResponseDTO response = (AttachResponseDTO) callout(request);

        return response;
    }

    /** HZCM-850
     * @description Detaches a user from the User Management system
     * Sets the handler class and makes the callout to detach the user
     * @param request The DetachRequestDTO containing user details
     * @return DetachResponseDTO The response DTO containing the message, errorCode, and errorMessage
     * @throws IllegalArgumentException if request is null or invalid
     */
    public DetachResponseDTO detachUser(DetachRequestDTO request) {
        if (request == null) {
            throw new IllegalArgumentException('DetachRequestDTO cannot be null');
        }

        // Set the handler class for this operation
        request.setHandlerClass('UMIDetachUserService');

        // Make the callout using the integration framework
        DetachResponseDTO response = (DetachResponseDTO) callout(request);

        return response;
    }

    /**
     * @description HZCM-935:Deactivates a user in the User Management system
     * Sets the handler class and makes the callout to deactivate the user
     * @param request The UserStatusRequestDTO containing user details
     * @return UserStatusResponseDTO The response DTO (UserStatusResponseDTO) containing the message and error code
     * @throws IllegalArgumentException if request is null or invalid
     */
    public UserStatusResponseDTO deactivateUser(UserStatusRequestDTO request) {
        if (request == null) {
            throw new IllegalArgumentException('UserStatusRequestDTO cannot be null');
        }

        // Set the handler class for this operation
        request.setHandlerClass('UMIDeactivateUserService');

        // Make the callout using the integration framework
        UserStatusResponseDTO response = (UserStatusResponseDTO) callout(request);

        return response;
    }

    /**
     * @description HZCM-935: Reactivates a user in the User Management system
     * Sets the handler class and makes the callout to reactivate the user
     * @param request The UserStatusRequestDTO containing user details
     * @return UserStatusResponseDTO The response DTO (UserStatusResponseDTO) containing the message and error code
     * @throws IllegalArgumentException if request is null or invalid
     */
    public UserStatusResponseDTO reactivateUser(UserStatusRequestDTO request) {
        if (request == null) {
            throw new IllegalArgumentException('UserStatusRequestDTO cannot be null');
        }

        // Set the handler class for this operation
        request.setHandlerClass('UMIReactivateUserService');

        // Make the callout using the integration framework
        UserStatusResponseDTO response = (UserStatusResponseDTO) callout(request);

        return response;
    }

    /**
     * @description Creates a correlation ID based on user's session ID and current timestamp
     * The correlation ID is stored in a static cache to prevent multiple generations in a single transaction
     * @return String The correlation ID
     */
    @TestVisible
    private String getCorrelationId() {

        // Check if correlation ID already exists in static cache
        if ( correlationIdCache != null ) {
            return correlationIdCache;
        }

        // Generate correlation ID using secure random value, user ID, and timestamp
        String randomValue = String.valueOf(Crypto.getRandomLong());
        String userId = UserInfo.getUserId();
        Long timestamp = System.currentTimeMillis();
        correlationIdCache = userId + '_' + randomValue + '_' + timestamp;

        return correlationIdCache;
    }

    /**
     * @description Sets the required headers on the HTTP request
     * Includes Content-Type, Accept, and x-correlation-id headers
     * @param request The HttpRequest object to set headers on
     */
    @TestVisible
    private void setHeaders(Rst request) {

        // Set standard headers
        request.setHeader(HEADER_CONTENT_TYPE, CONTENT_TYPE_JSON);
        request.setHeader(HEADER_ACCEPT, CONTENT_TYPE_JSON);
        
        // Set correlation ID for request tracking
        String correlationId = getCorrelationId();
        request.setHeader(HEADER_CORRELATION_ID, correlationId);
    }

    /**HZCM-1289: handle callout check for Org wide default for custom setting OrgSetting__c
     * @description Makes the callout to the User Management API or mock callout
     * @param input The BaseDTO containing request data and handler class reference
     * @return BaseDTO The processed response DTO
     */
    @TestVisible
    private BaseDTO callout(BaseDTO input) {
        if (OrgSettingsCache.isUserManagementAPIEnabled()) {
            return doCallout(input);
        } else {
            return doMockCallout(input);
        }
    }

    /**HZCM-1289: handle mock callout 
     * @description Makes the mock callout to the User Management API
     * @param input The BaseDTO containing request data and handler class reference
     * @return BaseDTO The processed response DTO
     */
    private BaseDTO doMockCallout(BaseDTO input) {

        // Step 1: Get handler class name from DTO
        String handlerClassName = input.getHandlerClass();

        // Step 2: Dynamically instantiate IntegrationServiceInterface
        IntegrationServiceInterface handler = instantiateHandler(handlerClassName);

        // Step 3: Process mock response
        handler.buildPayload(input);
        return handler.processResponse(null);
    }

    /**
     * @description Makes HTTP callout using dynamically instantiated service handler
     * Uses the integration framework pattern to build request, make callout, and process response
     * @param input The BaseDTO containing request data and handler class reference
     * @return BaseDTO The processed response DTO
     * @throws IllegalArgumentException if input or handler class is invalid
     */
    private BaseDTO doCallout(BaseDTO input) {

        BaseDTO result = null;
        Rst request = null;

        try {

            // Step 1: Get handler class name from DTO
            String handlerClassName = input.getHandlerClass();

            // Step 2: Dynamically instantiate IntegrationServiceInterface
            IntegrationServiceInterface handler = instantiateHandler(handlerClassName);

            // Step 3: Build Rst request using Integration Framework Pattern
            request = new Rst('th_dev__UserManagementApi');
            request.setEndpoint(handler.getEndpoint());
            
            // Set HTTP method
            request.setMethod(handler.getMethod());
            
            // Set headers (includes correlation ID)
            setHeaders(request);

            // Validate the mandatory fields 
            input.validateMandatoryFields();
            
            // Set body using handler's buildPayload method and this method will Validate the mandatory fields
            String payload = handler.buildPayload(input);
            request.setBody(payload);

            // Log Request 
            Nebula.logger.debug('Making Cognito User Management API Callout - Request : '+request)
                .addTag('Cognito User Management Integration Callout')
                .addTag(handlerClassName);

            // Step 4: Make callout
            Rst response = request.call();

            // Log Response 
            Nebula.logger.debug('Received Cognito User Management API Response - StatusCode: ' + response.getResponse().getStatusCode() + ' Response : '+response)
                .addTag('Cognito User Management Integration Response')
                .addTag(handlerClassName);

            // Step 5: Process Response using handler's processResponse method
            result = handler.processResponse(response.getResponse());

            // Log Attach Response DTO 
            Nebula.logger.debug('Attach Response DTO ' + result)
                .addTag('Cognito User Management Integration Response')
                .addTag(handlerClassName);
                
            result.setCorrelationId(getCorrelationId());
            result.validateMandatoryFields();

        } catch(Exception e) {
            String requestDetails = (request != null ? String.valueOf(request.getRequest()) : 'Request not initialized');
            Nebula.Logger.error('Received Error in Cognito User Management API Callout - Error : ' + e.getMessage() + ' Request : ' + requestDetails, e)
                .addTag('Cognito User Management Integration Error');
            throw new IllegalArgumentException('Error :'+e.getMessage());
        } finally {
            // Ensure all log entries are persisted
            Nebula.Logger.saveLog();
        }

        return result;
    }

    /**
     * @description Dynamically instantiates the handler class
     * @param handlerClassName The fully qualified class name
     * @return IntegrationServiceInterface The instantiated handler
     * @throws IllegalArgumentException if class cannot be instantiated
     */
    @TestVisible
    private IntegrationServiceInterface instantiateHandler(String handlerClassName) {
        try {
            Type handlerType = Type.forName(handlerClassName);

            IntegrationServiceInterface instance = (IntegrationServiceInterface) handlerType.newInstance();
            
            return instance;

        } catch (Exception e) {
            Nebula.Logger.error('Failed to instantiate handler class: ' + handlerClassName + ' - ' + e.getMessage(), e)
                .addTag('Handler Instantiation Error');
            throw new IllegalArgumentException('Failed to instantiate handler: ' + handlerClassName + ' - ' + e.getMessage());
        }
    }

}