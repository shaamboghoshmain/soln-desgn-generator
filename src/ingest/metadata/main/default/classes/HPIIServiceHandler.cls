/** Created as part of HZCM-467
 * @description Handler for Healthcare Provider Identifier - Individual (HPI-I) Management service operations.
 *              Implements validation, payload building, header configuration, and
 *              response processing specific to HPII searches.
 * 
 * @group HI Service Integration
 * @see HIServiceHandler
 * @see HIService
 */
@NamespaceAccessible
public with sharing class HPIIServiceHandler extends HIServiceHandler{
    
    //Request Attributes
    public static final String REQUEST_ATTRIBUTE_FAMILY_NAME='familyName';
    public static final String REQUEST_ATTRIBUTE_REGISTRATION_ID='registrationId';
    public static final String REQUEST_ATTRIBUTE_HPII_NUMBER='hpiiNumber';

    //Request Headers
    public static final String REQUEST_HEADER_HPIO='hpio';
    public static final String REQUEST_HEADER_CORRELATION_ID='x-correlation-id';
    public static final String REQUEST_HEADER_TENANT_ID='x-tenant-id';

    private Boolean hasHPII=false;
    
    /**
     * @description Standard construcutor which initializes request body attributes and header related constants
     */
    public HPIIServiceHandler(){
        super();
        addMandatoryHeader(REQUEST_HEADER_HPIO);// validates that HPIO is present in the header

        addMandatoryAttribute(REQUEST_ATTRIBUTE_FAMILY_NAME); //validates familyName is mandatory in the body
        addOptionalMandatoryAttribute(new Set<String>{REQUEST_ATTRIBUTE_REGISTRATION_ID,REQUEST_ATTRIBUTE_HPII_NUMBER}); //Validates either registrationId(AHPRA Number) or hpiiNumber should be available in body

        //set the defined body attributes
        addValidAttributes(REQUEST_ATTRIBUTE_FAMILY_NAME);
        addValidAttributes(REQUEST_ATTRIBUTE_REGISTRATION_ID);
        addValidAttributes(REQUEST_ATTRIBUTE_HPII_NUMBER);
    }
    
    /**
     * @description Response wrapper specific to HPII Service responses
     * @see https://th-au.atlassian.net/wiki/spaces/PM2/pages/4004839426/s-api+Validate+HPI-I#Response-Body
     */
    @NamespaceAccessible
    public class Response {
        // The fully qualified 16-digit HPI-I number of the matched provider record.
        @AuraEnabled public String hpiiNumber { get; set; }
        // The current status of the provider's record. This can be (A), (D), or (R)
        public String status { get; set; }
        // The computed status of the provider's record. This can be Active (A), Deactivated (D), or Retired (R)
        @AuraEnabled public String providerStatus { get; set; }
        // The family name of the provider that was found in the search.
        @AuraEnabled public String familyName { get; set; }
        // The registration ID (e.g., AHPRA number) will be returned only if it was used as part of the search criteria.
        @AuraEnabled public String registrationId { get; set; }
        // The given name(s) of the provider. This field is returned if it exists on the matched record, regardless of whether it was in your search request.
        @AuraEnabled public String givenName { get; set; }
        // An indicator that is true if the provider only has a single name. This is returned based on the matched record's data.
        @SuppressWarnings('PMD.AvoidBooleanMethodParameters') //need to suppress to match the api definition
        @AuraEnabled public Boolean onlyNameIndicator { get; set; }
    }

    /**
     * @description Validates input parameters before making API call.
     *              Performs lightweight checks only - NO DML operations.
     *              Validates :
     *                  1. AHPRA Number
     *                  2. HPI-I Number
     * 
     * @param request The HPII request object (cast to HPIIServiceHandler.Request)
     * @throws HIService.HIServiceException if validation fails
     */
    public override void validate(Object request) {
        HIService.ServiceRequest requestHPII = (HIService.ServiceRequest) request;
        if(requestHPII.mapRequestBody.containsKey(REQUEST_ATTRIBUTE_REGISTRATION_ID)){
            if(!HIServiceCommon.isValidAHPRA(String.valueOf(requestHPII.mapRequestBody.get(REQUEST_ATTRIBUTE_REGISTRATION_ID)))){
                throw new HIService.HIServiceException(System.Label.ErrorInvalidAHPRANumber);
            }
        }

        if(requestHPII.mapRequestBody.containsKey(REQUEST_ATTRIBUTE_HPII_NUMBER)){
            if(!HIServiceCommon.isValidHPII(String.valueOf(requestHPII.mapRequestBody.get(REQUEST_ATTRIBUTE_HPII_NUMBER)))){
                throw new HIService.HIServiceException(System.Label.ErrorInvalidHPIINumber);
            }
            hasHPII=true;
        }
    }

    /**
     * @description Builds the JSON payload for HPII search request.
     * @see https://th-au.atlassian.net/wiki/spaces/PM2/pages/4004839426/s-api+Validate+HPI-I#Request-Body
     * @param request The HPII request object (cast to HPIIServiceHandler.Request)
     * @return String JSON payload for the API call
     
     */
    public override String buildPayload(Object request) {
        HIService.ServiceRequest requestHPII = (HIService.ServiceRequest) request;
        
        return JSON.serialize(requestHPII.mapRequestBody);
    }

    /**
     * @description Builds HTTP headers for HPII request.
     * @see https://th-au.atlassian.net/wiki/spaces/PM2/pages/4004839426/s-api+Validate+HPI-I#Request-Headers        
     * @param request The HPII request object (cast to HPIIServiceHandler.Request)
     * @param setting The ServicesSettings__mdt configuration
     * @return Map<String, String> Headers for the HTTP request
     */
    public override Map<String, String> buildHeaders(Object request, ServicesSettings__mdt setting) {
        HIService.ServiceRequest requestHPII = (HIService.ServiceRequest) request;
        Map<String,String> mapHeaders= new Map<String,String>();
        for(String key: requestHPII.mapRequestHeader.keySet()){ // required as direct casting doesn't work
            mapHeaders.put(key,String.valueOf(requestHPII.mapRequestHeader.get(key)));
        }
        return mapHeaders;
    }

    /**
     * @description Processes the HTTP response from HPII service.
     *              Extracts response headers, determines success/failure based on HTTP 200 status,
     *              and parses response body into appropriate success or failure response structure.
     * @see https://th-au.atlassian.net/wiki/spaces/PM2/pages/4004839426/s-api+Validate+HPI-I#Error-Payload-Response-Example
     * @param response The HttpResponse from the API call
     * @return HIService.ServiceResponse The parsed and structured response
     */
    public override HIService.ServiceResponse processResponse(HttpResponse response) {
        // Determine response status based on HTTP status code
        HIService.ServiceResponse result = new HIService.ServiceResponse(response);
        if(result.isSuccess){
            result.hiSuccessResponse=parseResponse(response.getBody());
        }
        return result;
    }

    /**
     * @description Parses the response body from HPII service.
     *              Deserializes JSON response and maps IHI-specific fields to Response structure.
     * @param responseBody The HttpResponse Body from the API call
     * @return HPIIServiceHandler.Response The parsed and structured response
     */
    public Response parseResponse(String responseBody) {
        try{
            Response response = (Response) JSON.deserialize(responseBody, Response.class);
            switch on response.status{
                when 'A' {
                    response.providerStatus='Active';
                }
                when 'D' {
                    response.providerStatus='Deactivated';
                }
                when 'R' {
                    response.providerStatus='Retired';
                }
                when else{
                    throw new HIService.HIServiceException(System.Label.ErrorInvalidHPIIServiceResponseStatus+' '+ response.status);
                }
            }
            return response;
        }catch(HIService.HIServiceException e){
            Nebula.Logger.error('HTTP response parsing failed: ' + e.getMessage()+'\nResponse: '+responseBody, e)
                .addTag('HI Service')
                .addTag('HPIIServiceHandler')
                .addTag('Callout Error');
            throw e;
        }catch(Exception e){
            Nebula.Logger.error('HTTP response parsing failed: ' + e.getMessage()+'\nResponse: '+responseBody, e)
                .addTag('HI Service')
                .addTag('HPIIServiceHandler')
                .addTag('Callout Error');
            throw new HIService.HIServiceException(System.Label.ErrorInvalidHPIIServiceResponse);
        }
    }

    /**
     * @description Gets the named credential endpoint for HPII service
     * @return String The named credential relative endpoint
     */
    public override String getNamedCredentialSuffix() {
        return '/hpii/validate';
    }

    /**
     * @description Creates audit log data for HPII service.
     *              Maps HPII-specific request and response fields to ExternalServiceLoggerController.AuditLogData structure
     *              according to External Logger Mapping specification:
     * @param request The HPII request object (cast to HIService.Request)
     * @param serviceResponse The service response object
     * @param settings The service settings metadata
     * @return ExternalServiceLoggerController.AuditLogData Populated with IHI-specific field mappings
     */
    public override ExternalServiceLoggerController.AuditLogData createAuditLogData(
        Object request, 
        HIService.ServiceResponse serviceResponse, 
        ServicesSettings__mdt settings
    ) {
        HIService.ServiceRequest hpiiRequest = (HIService.ServiceRequest) request;
        ExternalServiceLoggerController.AuditLogData auditData = new ExternalServiceLoggerController.AuditLogData();
    
        // Service identification and status
        
        auditData.operationName = 'POST '+getNamedCredentialSuffix();
        
        // Request Header Mappings
        auditData.requestorOrganisationId = String.valueOf(hpiiRequest.mapRequestHeader.get(REQUEST_HEADER_HPIO));  // hpio header
        auditData.tenantId = String.valueOf(hpiiRequest.mapRequestHeader.get(REQUEST_HEADER_TENANT_ID));  // x-tenant-id header
        
        // Response mappings (only if response available)
        Response response = (Response) serviceResponse?.hiSuccessResponse;
        if(response!=null){
            auditData.patientIdNumber = response.hpiiNumber;
            auditData.idNumberStatus = response.status;  
            auditData.idSystemStatus = response.providerStatus;  // computed status
        }else if(hasHPII){
            auditData.patientIdNumber = String.valueOf(hpiiRequest.mapRequestBody.get(REQUEST_ATTRIBUTE_HPII_NUMBER)); //set HPII number
        }else{
            auditData.patientIdNumber = String.valueOf(hpiiRequest.mapRequestBody.get(REQUEST_ATTRIBUTE_REGISTRATION_ID)); //if HPII number was not sent then has to be registration ID otherwise validate will throw exception
        }
        
        return auditData;
    }

}