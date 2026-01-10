/**
 * @description Handler for Healthcare Provider Identifier - Organisation (HPI-O) service operations.
 *              Implements validation, payload building, header configuration, and
 *              response processing specific to HPI-O validation.
 * 
 *              NOTE: Both REQUEST_ATTRIBUTE_HPIO_NUMBER (body) and REQUEST_HEADER_HPIO (header) 
 *              must contain the SAME HPI-O identifier value that is manually entered by the user 
 *              in the LWC form. This value represents the organisation's HPI-O number being validated.
 * 
 * @group HI Service Integration
 * @see HIServiceHandler
 * @see HIService
 */
@NamespaceAccessible
public with sharing class HPIOServiceHandler extends HIServiceHandler {
    
    //Request Attributes (Body)
    // The HPI-O number to validate - must match the value in REQUEST_HEADER_HPIO
    public static final String REQUEST_ATTRIBUTE_HPIO_NUMBER='hpioNumber';

    //Request Headers
    // The HPI-O number from LWC - must match the value in REQUEST_ATTRIBUTE_HPIO_NUMBER
    public static final String REQUEST_HEADER_HPIO='hpio';
    public static final String REQUEST_HEADER_TENANT_ID='x-tenant-id';
    
    public HPIOServiceHandler(){
        super();
        addMandatoryHeader(REQUEST_HEADER_HPIO);// validates that HPIO is present in the header
        addMandatoryHeader(REQUEST_HEADER_TENANT_ID);// validates that tenant ID is present in the header

        addMandatoryAttribute(REQUEST_ATTRIBUTE_HPIO_NUMBER); //validates hpioNumber is mandatory in the body

        //set the defined body attributes
        addValidAttributes(REQUEST_ATTRIBUTE_HPIO_NUMBER);
    }
    
    /**
     * @description Response wrapper specific to HPI-O Service success responses
     */
    @NamespaceAccessible
    public class Response {
        // The validated HPI-O number
        @AuraEnabled public String hpioNumber { get; set; }
        // Status of the HPI-O number (e.g., "A" for Active)
        @AuraEnabled public String status { get; set; }
    }
    
    /**
     * @description Validates input parameters before making API call.
     *              Performs lightweight checks only - NO DML operations.
     *              Validates HPIO number presence and format using Luhn check.
     * 
     *              NOTE: The same HPI-O number entered in the LWC should be present in both:
     *              - mapRequestBody (REQUEST_ATTRIBUTE_HPIO_NUMBER) - the identifier being validated
     *              - mapRequestHeader (REQUEST_HEADER_HPIO) - the requestor's HPI-O identifier
     *              Since only one HPIO value is sent, consolidated error messages are used.
     * 
     * @param request The HPI-O request object (cast to HIService.ServiceRequest)
     * @throws HIService.HIServiceException if validation fails
     */
    public override void validate(Object request) {
        HIService.ServiceRequest hpioRequest = (HIService.ServiceRequest) request;
        
        // Validate mandatory fields in request body
        if(!hpioRequest.mapRequestBody.containsKey(REQUEST_ATTRIBUTE_HPIO_NUMBER) || 
           String.isBlank(String.valueOf(hpioRequest.mapRequestBody.get(REQUEST_ATTRIBUTE_HPIO_NUMBER)))){
            throw new HIService.HIServiceException(System.Label.ErrorMissingMandatoryAttribute + ' ' + REQUEST_ATTRIBUTE_HPIO_NUMBER);
        }
        
        // Validate mandatory fields in request header
        if(!hpioRequest.mapRequestHeader.containsKey(REQUEST_HEADER_HPIO) || 
           String.isBlank(String.valueOf(hpioRequest.mapRequestHeader.get(REQUEST_HEADER_HPIO)))){
            throw new HIService.HIServiceException(System.Label.ErrorMissingMandatoryAttribute + ' ' + REQUEST_HEADER_HPIO);
        }
        
        if(!hpioRequest.mapRequestHeader.containsKey(REQUEST_HEADER_TENANT_ID) || 
           String.isBlank(String.valueOf(hpioRequest.mapRequestHeader.get(REQUEST_HEADER_TENANT_ID)))){
            throw new HIService.HIServiceException(System.Label.ErrorMissingMandatoryAttribute + ' ' + REQUEST_HEADER_TENANT_ID);
        }
        
        // Validate that HPIO in header matches HPIO in body (both should be the same value from LWC)
        String bodyHPIO = String.valueOf(hpioRequest.mapRequestBody.get(REQUEST_ATTRIBUTE_HPIO_NUMBER));
        String headerHPIO = String.valueOf(hpioRequest.mapRequestHeader.get(REQUEST_HEADER_HPIO));
        if(!bodyHPIO.equals(headerHPIO)){
            throw new HIService.HIServiceException(System.Label.ErrorInvalidHPIONumber);
        }
        
        // Validate HPIO number format using Luhn check (only once since both values must match)
        if(!HIServiceCommon.validateLuhnCheck(bodyHPIO)){
            throw new HIService.HIServiceException(System.Label.ErrorInvalidHPIONumber);
        }
    }
    
    /**
     * @description Builds the JSON payload for HPI-O validation request.
     * @param request The HPI-O request object (cast to HIService.ServiceRequest)
     * @return String JSON payload for the API call
     */
    public override String buildPayload(Object request) {
        HIService.ServiceRequest hpioRequest = (HIService.ServiceRequest) request;
        return JSON.serialize(hpioRequest.mapRequestBody);
    }
    
    /**
     * @description Builds HTTP headers for HPI-O request.
     * @param request The HPI-O request object (cast to HIService.ServiceRequest)
     * @param setting The ServicesSettings__mdt configuration
     * @return Map<String, String> Headers for the HTTP request
     */
    public override Map<String, String> buildHeaders(Object request, ServicesSettings__mdt setting) {
        HIService.ServiceRequest hpioRequest = (HIService.ServiceRequest) request;
        Map<String,String> mapHeaders= new Map<String,String>();
        for(String key: hpioRequest.mapRequestHeader.keySet()){ // required as direct casting doesn't work
            mapHeaders.put(key,String.valueOf(hpioRequest.mapRequestHeader.get(key)));
        }
        return mapHeaders;
    }
    
    /**
     * @description Processes the HTTP response from HPI-O service.
     *              Uses new ServiceResponse constructor pattern following HPII framework.
     * @param response The HttpResponse from the API call
     * @return HIService.ServiceResponse The parsed and structured response
     */
    public override HIService.ServiceResponse processResponse(HttpResponse response) {
        // Use new constructor pattern that handles header and failure response automatically
        HIService.ServiceResponse result = new HIService.ServiceResponse(response);
        
        // Parse success response body if status is success
        if(result.isSuccess && String.isNotBlank(response.getBody())){
            result.hiSuccessResponse = (Response) JSON.deserialize(response.getBody(), Response.class);
        }
        
        return result;
    }
    
    /**
     * @description Gets the named credential suffix for HPI-O service
     * @return String The named credential suffix
     */
    public override String getNamedCredentialSuffix() {
        return '/hpio/validate';
    }
    
    /**
     * @description Creates audit log data for HPI-O service.
     *              Following new framework pattern where common fields are set by HIService.
     *              This method only sets service-specific fields.
     * 
     *              NOTE: Both requestorOrganisationId and patientIdNumber will contain the same 
     *              HPI-O value (entered in LWC) as it comes from REQUEST_HEADER_HPIO and 
     *              REQUEST_ATTRIBUTE_HPIO_NUMBER respectively, which should be identical.
     * 
     * @param request The HPI-O request object (cast to HIService.ServiceRequest)
     * @param serviceResponse The service response object
     * @param settings The service settings metadata
     * @return ExternalServiceLoggerController.AuditLogData Populated with HPI-O-specific field mappings
     */
    public override ExternalServiceLoggerController.AuditLogData createAuditLogData(
        Object request, 
        HIService.ServiceResponse serviceResponse, 
        ServicesSettings__mdt settings
    ) {
        HIService.ServiceRequest hpioRequest = (HIService.ServiceRequest) request;
        ExternalServiceLoggerController.AuditLogData auditData = new ExternalServiceLoggerController.AuditLogData();
        
        // Service-specific operation name
        auditData.operationName = 'POST '+getNamedCredentialSuffix();
        
        // Request Header Mappings
        // NOTE: This should be the same value as patientIdNumber below (the HPI-O entered in LWC)
        auditData.requestorOrganisationId = String.valueOf(hpioRequest.mapRequestHeader.get(REQUEST_HEADER_HPIO));  // hpio header
        auditData.tenantId = String.valueOf(hpioRequest.mapRequestHeader.get(REQUEST_HEADER_TENANT_ID));  // x-tenant-id header
        
        // Set patient ID from request body (HPIO number being validated)
        // NOTE: This should be the same value as requestorOrganisationId above (the HPI-O entered in LWC)
        auditData.patientIdNumber = String.valueOf(hpioRequest.mapRequestBody.get(REQUEST_ATTRIBUTE_HPIO_NUMBER));
        
        // Response mappings (only if response available)
        Response response = (Response) serviceResponse?.hiSuccessResponse;
        if(response!=null){  
            auditData.idNumberStatus = response.status;
        }
        
        return auditData;
    }
    
}