/**
 * @description Orchestrator service class for ADHA HI Service integrations (IHI, HPI-O, HPI-I).
 *              Delegates to specific handler classes for each service type.
 *              Handles HTTP callouts, processes responses, and returns structured results.
 *              
 *              
 *              Supports three service types:
 *              - IHI: Individual Healthcare Identifier verification
 *              - HPI-O: Healthcare Provider Identifier - Organisation verification
 *              - HPI-I: Healthcare Provider Identifier - Individual verification
 *              
 *              Architecture:
 *              - Acts as orchestrator, delegating to service-specific handlers
 *              - Validates request parameters, builds payload, makes HTTP callout, processes response  
 *              - Each handler (IHIServiceHandler, HPIIServiceHandler, HPIOServiceHandler) implements
 *                its own validation, payload building, header configuration, and response processing
 *              - Called by HIFacade; performs handler-specific validation before making callout
 *              - Makes HTTP callout BEFORE any DML operations
 *              - Returns ServiceResponse to HIFacade for logging operations and to pass the success/failure response to the individual LWC components
 * 
 * @group HI Service Integration
 * @see HIFacade - Facade class for HI Service integration
 * @see HIServiceHandler - Abstract base class for all HI Service handlers
 * @see IHIServiceHandler - Handler for Individual Healthcare Identifier (IHI) service operations
 * @see HPIIServiceHandler - Handler for Healthcare Provider Identifier - Individual (HPII) service operations
 * @see HPIOServiceHandler - Handler for Healthcare Provider Identifier - Organisation (HPIO) service operations
 */
@NamespaceAccessible
public with sharing class HIService {
    
    private Map<ServiceType, HIServiceHandler> handlers;
    
    /**
     * @description HI Service types supported by this integration
     */
    public enum ServiceType {
        IHI,    // Individual Healthcare Identifier
        HPIO,   // Healthcare Provider Identifier - Organisation
        HPII    // Healthcare Provider Identifier - Individual
    }
    
    /**
     * @description Response status for HI Service operations
     */
    public enum ResponseStatus {
        /** @description Service call completed successfully */
        SUCCESS,
        /** @description Service call failed */
        FAILURE
    }

    public static final String SERVICE_SETTINGS_TELSTRA_HEALTH_HI_SERVICE = 'TelstraHealthHIService';
    
    /**
     * @description Exception class for HI Service errors
     */
    public class HIServiceException extends Exception {}
    
    /**
     * @description Constructor - initializes service handlers
     * currently only IHI is implemented, but the code is designed to support all three service types by extending the HIServiceHandler abstract class.
     * @note To add a new service type, create a new handler class that extends the HIServiceHandler abstract class and implement the required methods.
     * Then add the new service type to the handlers map in the constructor. 
     * e.g. ServiceType.HPII => new HPIIServiceHandler(),
     */
    public HIService() {
        handlers = new Map<ServiceType, HIServiceHandler>{
            ServiceType.IHI => new IHIServiceHandler(),
            ServiceType.HPIO => new HPIOServiceHandler(),
            ServiceType.HPII => new HPIIServiceHandler()
        };
    }

    /**
     * @description Common request wrapper for all HI services
     */
    @NamespaceAccessible
    public class ServiceRequest {
        public ServiceType requestType;
        public Map<String,Object> mapRequestBody;
        public Map<String,Object> mapRequestHeader;
    }

    /**
     * @description Common response wrapper for all HI services
     */
    @NamespaceAccessible
    public class ServiceResponse {
        // @description Indicates if the request was successful
        @AuraEnabled public Boolean isSuccess { get; private set; }
        // @description Common response header for all HI services
        @AuraEnabled public ServiceResponseHeader header { get; set; }
        // @description Failure response wrapper for all HI services
        @AuraEnabled public ServiceFailureResponse failureResponse { get; set; }
        // @description Service-specific success response wrappers
        @AuraEnabled public Object hiSuccessResponse { get; set; }
        
        /**
         * @description Constructor for ServiceResponse
         * @param response The HttpResponse
         */
        public ServiceResponse(HttpResponse response) {
            this.header=new ServiceResponseHeader(response);
            this.isSuccess = (header.httpStatus == 200) && (response.getStatusCode()==200);
            
            if(!this.isSuccess){
                this.failureResponse=new ServiceFailureResponse(response.getBody());
            }
        }
    }
    
    /**
     * @description Common response header for all HI services
     */
    @NamespaceAccessible
    public class ServiceResponseHeader {
        // HTTP response status (e.g., 200)
        @AuraEnabled public Integer httpStatus { get; set; }
        // Content type of the response (e.g., "application/json")
        @AuraEnabled public String contentType { get; set; }
        // Unique id to track the transaction end to end (36 chars UUID)
        @AuraEnabled public String xCorrelationId { get; set; }

        public ServiceResponseHeader(HttpResponse response){
            this.httpStatus=Integer.valueOf(response.getHeader(HIServiceHandler.RESPONSE_HEADER_HTTP_STATUS));
            this.contentType=response.getHeader(HIServiceHandler.REQUEST_HEADER_CONTENT_TYPE);
            this.xCorrelationId=response.getHeader('x-correlation-id');
        }
    }
    
    /**
     * @description Common failure response wrapper for all HI services
     */
    @NamespaceAccessible
    public class ServiceFailureResponse {
        // Timestamp of the error (e.g., "2025-11-05T09:06:49Z")
        @AuraEnabled public String timestamp { get; set; }
        // HTTP status code (e.g., 422)
        @AuraEnabled public Integer statusCode { get; set; }
        // High-level error reason
        @AuraEnabled public String errorReason { get; set; }
        // List of detailed error information
        @AuraEnabled public List<ServiceFailureResponseDetail> details { get; set; }

    /**
     * @description Constructor to initialize with response body
     * @param responseBody The response body JSON string
     */
    public ServiceFailureResponse(String responseBody) {
            Map<String, Object> responseMap = (Map<String, Object>) JSON.deserializeUntyped(responseBody);
            
            this.timestamp = (String) responseMap.get('timestamp');
            this.statusCode = (Integer) responseMap.get('statusCode');
            this.errorReason = (String) responseMap.get('errorReason');
            
            // Parse error details
            List<Object> detailsList = (List<Object>) responseMap.get('details');
            if (detailsList!=null && !detailsList.isEmpty()) {
                this.details = new List<ServiceFailureResponseDetail>();
                for (Object detailObj : detailsList) {
                    Map<String, Object> detailMap = (Map<String, Object>) detailObj;
                    ServiceFailureResponseDetail detail = new ServiceFailureResponseDetail();
                    detail.code = (String) detailMap.get('code');
                    detail.message = (String) detailMap.get('message');
                    this.details.add(detail);
                }
            }
        }
    }
    
    /**
     * @description Detail wrapper for individual error details
     */
    @NamespaceAccessible
    public class ServiceFailureResponseDetail {
        // Error code (e.g., "01474_BUSINESS_ERROR")
        @AuraEnabled public String code { get; set; }
        // Error message
        @AuraEnabled public String message { get; set; }
    }

    /**
     * @description Main method for generic search for an identifier (IHI, HPI-I, or HPI-O).
     *              Gets appropriate handler, validates request, builds payload and headers,
     *              makes HTTP callout with logging, processes response, and returns structured result.
     * @param request The service-specific request object
     * @return ServiceResponse The structured response for the Facade to process
     */
    @NamespaceAccessible
    public ServiceResponse calloutHI(ServiceRequest request) {
        ServiceResponse result=null;
        
        try {
            // Get the appropriate handler
            HIServiceHandler handler = handlers.get(request.requestType);
            ServicesSettings__mdt setting=getServiceSettings();
            if (handler == null) {
                throw new HIServiceException('Unsupported service type: ' + request.requestType);
            }
            //set headers from settings
            setCommonHeaders(request.mapRequestHeader,setting);

            //concise the body map
            handler.concisePayload(request.mapRequestBody);

            // Validate Mandatory & Optional Attributes in body
            validateMandatoryAndOptional(request.mapRequestBody,handler.getMandatoryAttributes(),handler.getOptionalMandatoryAttributes(),
                                System.Label.ErrorMissingMandatoryAttribute + ' ',
                                System.Label.ErrorMissingOptionalMandatoryAttribute + ' ');
            // Validate Mandatory & Optional Attributes in Header
            validateMandatoryAndOptional(request.mapRequestHeader,handler.getMandatoryHeaders(),handler.getOptionalMandatoryHeaders(),
                                System.Label.ErrorMissingMandatoryAttribute + ' ',
                                System.Label.ErrorMissingOptionalMandatoryAttribute + ' ');
            handler.validate(request);
            
            // Build payload and headers
            String payload = handler.buildPayload(request);
            Map<String, String> headers = handler.buildHeaders(request, setting);
            
            // Create HTTP request
            HttpRequest req = buildHttpRequest(handler.getNamedCredentialSuffix(), payload, headers);
            
            // Log request
            Nebula.Logger.info('Making HI Service callout - Endpoint: ' + req.getEndpoint())
                .addTag('HI Service')
                .addTag(request.requestType.name());
            
            // Make callout
            HttpResponse response = makeHttpCallout(req);

            // Log response
            Nebula.Logger.info('Received HI Service response - StatusCode: ' + response.getStatusCode() 
                                    + '\nHeader Status Code: '+ response.getHeader(HIServiceHandler.RESPONSE_HEADER_HTTP_STATUS)
                                    + '\nBody: '+response.getBody())
                .addTag('HI Service')
                .addTag(request.requestType.name());
            
            // Process response using handler
            Exception ex;
            try{
                result = handler.processResponse(response);
            }catch(Exception e){
                Nebula.Logger.error('Response Processing failed: ' + e.getMessage(), e)
                .addTag('HI Service')
                .addTag(request.requestType.name())
                .addTag('Response Error');
                ex=e;
            }

            // Create audit log using handler
            ExternalServiceLoggerController.AuditLogData auditData = handler.createAuditLogData(request, result, setting);
            setCommonAuditLogValues(auditData, request, result, setting);
            Id auditLogId = ExternalServiceLoggerController.createAuditLog(auditData, 'HIService');
            
            if (auditLogId != null) {
                Nebula.Logger.info('IHI search completed - Success: ' + result?.isSuccess + ', StatusCode: ' + result?.header?.httpStatus + ', AuditLogId: ' + auditLogId)
                    .addTag('HI Service')
                    .addTag(request.requestType.name());
            } else {
                Nebula.Logger.warn('IHI search completed but audit log creation failed - Success: ' + result?.isSuccess)
                    .addTag('HI Service')
                    .addTag(request.requestType.name());
            }
            if(ex!=null){
                throw ex;
            }
        } catch (CalloutException e) {
            Nebula.Logger.error('HTTP callout failed: ' + e.getMessage(), e)
                .addTag('HI Service')
                .addTag(request.requestType.name())
                .addTag('Callout Error');
            throw new HIServiceException('Failed to connect to HI Service: ' + e.getMessage(), e);
        } finally {
            // Ensure all log entries are persisted
            Nebula.Logger.saveLog();
        }
        return result;
    }

    /**
     * @description Sets the common headers for all HI services
     * @param mapHeaders map of header key value pair
     * @param setting the static settings to be put in header
     */
    private void setCommonHeaders(Map<String,Object> mapHeaders,ServicesSettings__mdt setting) {
        mapHeaders.putAll(new Map<String, Object>{
            HIServiceHandler.REQUEST_HEADER_CONTENT_TYPE => 'application/json',
            HIServiceHandler.REQUEST_HEADER_PRODUCT_NAME => setting.ProductName__c,
            HIServiceHandler.REQUEST_HEADER_PRODUCT_VERSION => setting.ProductVersion__c,
            HIServiceHandler.REQUEST_HEADER_USER_ID => UserInfo.getUserId(),
            HIServiceHandler.REQUEST_HEADER_VENDOR_ID => setting.VendorId__c
        });
    }
    
    /**
     * @description Checks mandatory values are provided
     *              
     * @param mapRequest The service-specific request object
     * @param setMandatory set of mandatory values
     * @param lstOptionalMandatory list of optional mandatory values
     * @param mandatoryErrorMessage error message for mandatory values
     * @param optionalErrorMessage error message for optional values
     * @throws HIServiceException if validation fails
     */
    private void validateMandatoryAndOptional(Map<String,Object> mapRequest,
                                                Set<String> setMandatory,
                                                List<Set<String>> lstOptionalMandatory,
                                                String mandatoryErrorMessage,
                                                String optionalErrorMessage) {
        String errorMessage='';
        if(!setMandatory.isEmpty()){ //ensure this is set by handler and only if it is set then check
            errorMessage=checkForMandatory(mapRequest,setMandatory,mandatoryErrorMessage);
        }
        
        if(!lstOptionalMandatory.isEmpty()){ //ensure this is set by handler and only if it is set then check
            String optionalError=checkForOptionalMandatory(mapRequest,lstOptionalMandatory,optionalErrorMessage);
            if((!String.isBlank(optionalError)) && String.isBlank(errorMessage)){
                errorMessage=optionalError;
            }else if((!String.isBlank(optionalError)) && (!String.isBlank(errorMessage))){
                errorMessage+='\n' + optionalError;
            }
        }

        if(!String.isBlank(errorMessage)){
            throw new HIServiceException(errorMessage);
        }
    }

    /**
     * @description checks for mandatory values
     *              
     * @param mapRequest The service-specific request object
     * @param setMandatory set of mandatory values
     * @param mandatoryErrorMessage error message for mandatory values
     * @return String error message if any mandatory values are missing
     */
    private String checkForMandatory(Map<String,Object> mapRequest,
                                        Set<String> setMandatory, String mandatoryErrorMessage) {
        String errorMessage='';
        for(String mandatory : setMandatory) {
            if ((!mapRequest.containsKey(mandatory)) || String.isBlank(String.valueOf(mapRequest.get(mandatory)))) { //mandatory value not found or is blank
                if(String.isBlank(errorMessage)){
                    errorMessage= mandatoryErrorMessage + mandatory;
                }else{
                    errorMessage+= '\n' + mandatoryErrorMessage + mandatory;
                }
            }
        }
        return errorMessage;
    }

    /**
     * @description checks for optional mandatory values
     *              
     * @param mapRequest The service-specific request object
     * @param lstOptionalMandatory list of optional mandatory values
     * @param optionalErrorMessage error message for mandatory values
     * @return String error message if any optional mandatory values are missing
     */
    private String checkForOptionalMandatory(Map<String,Object> mapRequest,
                                        List<Set<String>> lstOptionalMandatory, String optionalErrorMessage) {
        String errorMessage='';
        for(Set<String> setOptionalMandatory : lstOptionalMandatory) {
            Boolean foundAtLeastOne=false;
            for(String optional : setOptionalMandatory) {
                if (mapRequest.containsKey(optional) && !String.isBlank(String.valueOf(mapRequest.get(optional)))) { //if found and value is not blank break the loop and set flag
                    foundAtLeastOne=true;
                    break;
                }
            }
            if (!foundAtLeastOne) {
                if(!String.isBlank(errorMessage)){
                    errorMessage+='\n'+optionalErrorMessage + setOptionalMandatory;
                }else{
                    errorMessage= optionalErrorMessage + setOptionalMandatory;
                }
            }
        }
        return errorMessage;
    }
    
    /**
     * @description Builds the HTTP request for HI Service API.
     *              Sets endpoint using named credential, POST method, 2-minute timeout, request body, and all headers.
     * @param namedCredentialSuffix The named credential suffix for the service
     * @param payload The request payload
     * @param headers The request headers
     * @return HttpRequest The configured HTTP request
     */
    private HttpRequest buildHttpRequest(String namedCredentialSuffix, String payload, Map<String, String> headers) {
        HttpRequest req = new HttpRequest();
        req.setEndpoint('callout:th_dev__HIServiceApi' + namedCredentialSuffix);
        req.setMethod('POST');
        req.setTimeout(120000); // 2 minutes timeout
        req.setBody(payload);
        
        // Set headers
        for (String headerName : headers.keySet()) {
            req.setHeader(headerName, headers.get(headerName));
        }
        
        return req;
    }
    
    /**
     * @description Makes the HTTP callout to the HI Service API.
     *              Creates new Http instance and sends the request.
     * @param req The HTTP request
     * @return HttpResponse The HTTP response
     */
    private HttpResponse makeHttpCallout(HttpRequest req) {
        return new Http().send(req);
    }

    /**
     * @description Sets the common audit log all HI services
     * @param auditData auditlog info
     * @param request The service-specific request object
     * @param response The service response object
     * @param settings The service settings metadata
     */
    private void setCommonAuditLogValues(ExternalServiceLoggerController.AuditLogData auditData,
                                        ServiceRequest request,HIService.ServiceResponse response,
                                        ServicesSettings__mdt settings) {
        
        auditData.serviceType = request.requestType.name();
        auditData.updateTimestamp = System.now();
        
        // Determine Status based on transaction outcome
        if (response != null && response.isSuccess) {
            auditData.status = 'Success';
        } else {
            auditData.status = 'Failure';
        }

        auditData.userId = UserInfo.getUserId();  // user-id header
        
        // Configuration from Custom Metadata
        auditData.cspNumber = settings.CSPNumber__c;
        auditData.serviceVersion = settings.ProductVersion__c;  // product-version header
        
        auditData.correlationId = response?.header?.xCorrelationId;  // x-correlation-id header
    }

    /**
     * @description Retrieves active service settings from Custom Metadata.
     *              In test context, uses testSettings if provided to avoid SOQL dependency.
     * @return ServicesSettings__mdt The active service settings
     * @throws HIService.HIServiceException if settings not found or inactive
     */
    private static ServicesSettings__mdt getServiceSettings() {
        ServicesSettings__mdt setting = ServicesSettings__mdt.getInstance(SERVICE_SETTINGS_TELSTRA_HEALTH_HI_SERVICE);
        
        return setting;
    }
}