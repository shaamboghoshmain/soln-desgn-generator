/**
 * @description Handler for Individual Healthcare Identifier (IHI) service operations.
 *              Implements validation, payload building, header configuration, and
 *              response processing specific to IHI searches.
 * 
 * @group HI Service Integration
 * @see HIServiceHandler
 * @see HIService
 */
@NamespaceAccessible
public with sharing class IHIServiceHandler extends HIServiceHandler {

    //Request Attributes
    public static final String REQUEST_ATTRIBUTE_FAMILY_NAME='familyName';
    public static final String REQUEST_ATTRIBUTE_IHI_NUMBER='ihiNumber';
    public static final String REQUEST_ATTRIBUTE_MEDICARE_NUMBER='medicareCardNumber';
    public static final String REQUEST_ATTRIBUTE_MEDICARE_IRN='medicareIRN';
    public static final String REQUEST_ATTRIBUTE_FILE_NUMBER='dvaFileNumber';
    public static final String REQUEST_ATTRIBUTE_GIVEN_NAME='givenName';
    public static final String REQUEST_ATTRIBUTE_DOB='dateOfBirth';
    public static final String REQUEST_ATTRIBUTE_SEX='sex';

    //Request Headers
    public static final String REQUEST_HEADER_HPIO='hpio';
    public static final String REQUEST_HEADER_CORRELATION_ID='x-correlation-id';
    public static final String REQUEST_HEADER_TENANT_ID='x-tenant-id';

    /**
     * @description Standard construcutor which initializes request body attributes and header related constants
     */
    public IHIServiceHandler(){
        super();
        addMandatoryHeader(REQUEST_HEADER_HPIO);// validates that HPIO is present in the header
        addMandatoryHeader(REQUEST_HEADER_TENANT_ID);// validates that Tenant ID is present in the header

        addMandatoryAttribute(REQUEST_ATTRIBUTE_FAMILY_NAME); //validates familyName is mandatory in the body
        addMandatoryAttribute(REQUEST_ATTRIBUTE_DOB); //validates DOB is mandatory in the body
        addMandatoryAttribute(REQUEST_ATTRIBUTE_SEX); //validates sex is mandatory in the body
        addOptionalMandatoryAttribute(new Set<String>{REQUEST_ATTRIBUTE_IHI_NUMBER,REQUEST_ATTRIBUTE_MEDICARE_NUMBER,REQUEST_ATTRIBUTE_MEDICARE_IRN,REQUEST_ATTRIBUTE_FILE_NUMBER}); 

        //set the defined body attributes
        addValidAttributes(REQUEST_ATTRIBUTE_FAMILY_NAME);
        addValidAttributes(REQUEST_ATTRIBUTE_IHI_NUMBER);
        addValidAttributes(REQUEST_ATTRIBUTE_MEDICARE_NUMBER);
        addValidAttributes(REQUEST_ATTRIBUTE_MEDICARE_IRN);
        addValidAttributes(REQUEST_ATTRIBUTE_FILE_NUMBER);
        addValidAttributes(REQUEST_ATTRIBUTE_GIVEN_NAME);
        addValidAttributes(REQUEST_ATTRIBUTE_DOB);
        addValidAttributes(REQUEST_ATTRIBUTE_SEX);
    }
    
    /**
     * @description Response wrapper specific to IHI Service success responses
     */
    @NamespaceAccessible
    public class SuccessResponse {
        // A 16-digit unique identifier
        @AuraEnabled public String ihiNumber { get; set; }
        // Medicare card number
        @AuraEnabled public String medicareCardNumber { get; set; }
        // Medicare IRN
        @AuraEnabled public String medicareIRN { get; set; }
        // DVA file number
        @AuraEnabled public String dvaFileNumber { get; set; }
        // Patient's family name
        @AuraEnabled public String familyName { get; set; }
        // Patient's given name
        @AuraEnabled public String givenName { get; set; }
        // Date of birth
        @AuraEnabled public String dateOfBirth { get; set; }
        // Sex
        @AuraEnabled public String sex { get; set; }
        // IHI record status (e.g., "Verified")
        @AuraEnabled public String ihiRecordStatus { get; set; }
        // IHI status (e.g., "Active")
        @AuraEnabled public String ihiStatus { get; set; }
        // Audit information
        @AuraEnabled public AuditInfo audit { get; set; }
    }
    
    /**
     * @description Audit information in IHI responses
     */
    @NamespaceAccessible
    public class AuditInfo {
        // HI Service operation invoked (e.g., "ConsumerSearchIHI")
        @AuraEnabled public String operation { get; set; }
        // HI Service version (e.g., "1.0")
        @AuraEnabled public String productVersion { get; set; }
        // Message ID from HI Service
        @AuraEnabled public String messageId { get; set; }
    }
    
    /**
     * @description Validates input parameters before making API call.
     *              Performs lightweight checks only - NO DML operations.
     *              Validates identifier presence, demographic fields, field lengths, date format, sex values, HPIO number with Luhn check, and tenant ID.
     * 
     * @param request The IHI request object (cast to IHIServiceHandler.Request)
     * @throws HIService.HIServiceException if validation fails
     */
    public override void validate(Object request) {
        HIService.ServiceRequest requestIHI = (HIService.ServiceRequest) request;
        if (requestIHI == null) {
            throw new HIService.HIServiceException('IHI request is required');
        }
        // Validate that at least one of the identifier groups is present: ihiNumber, or (medicareCardNumber and medicareIRN), or dvaFileNumber
        Boolean hasIhiNumber = !String.isBlank(String.valueOf(requestIHI.mapRequestBody.get(REQUEST_ATTRIBUTE_IHI_NUMBER)));
        String ihiNumber = String.valueOf(requestIHI.mapRequestBody.get(REQUEST_ATTRIBUTE_IHI_NUMBER));
        Boolean hasMedicare = !String.isBlank(String.valueOf(requestIHI.mapRequestBody.get(REQUEST_ATTRIBUTE_MEDICARE_NUMBER))) 
                                && !String.isBlank(String.valueOf(requestIHI.mapRequestBody.get(REQUEST_ATTRIBUTE_MEDICARE_IRN)));
        Boolean hasDva = !String.isBlank(String.valueOf(requestIHI.mapRequestBody.get(REQUEST_ATTRIBUTE_FILE_NUMBER)));
        if (!(hasIhiNumber || hasMedicare || hasDva)) {
            throw new HIService.HIServiceException('Must provide IHI Number; OR both Medicare Card Number and IRN; OR DVA File Number.');
        }
        if (hasIhiNumber && !HIServiceCommon.validateLuhnCheck(ihiNumber)) {
            throw new HIService.HIServiceException('Invalid IHI Number.');
        }
        // Check length of familyName (max 40 chars)
        if (String.valueOf(requestIHI.mapRequestBody.get(REQUEST_ATTRIBUTE_FAMILY_NAME)).length() > 40) {
            throw new HIService.HIServiceException('Family Name must not exceed 40 characters.');
        }
        // Check length of givenName (max 40 chars)
        String givenName = String.valueOf(requestIHI.mapRequestBody.get(REQUEST_ATTRIBUTE_GIVEN_NAME));
        if (!String.isBlank(givenName) && givenName.length() > 40) {
            throw new HIService.HIServiceException('Given Name must not exceed 40 characters.');
        }
        // Check that dateOfBirth is in the format YYYY-MM-DD
        // Accepts only 4-digit year, 2-digit month, and 2-digit day separated by dashes
        Pattern dobPattern = Pattern.compile('^\\d{4}-\\d{2}-\\d{2}$');
        if (!dobPattern.matcher(String.valueOf(requestIHI.mapRequestBody.get(REQUEST_ATTRIBUTE_DOB))).matches()) {
            throw new HIService.HIServiceException('Date of Birth must be in format YYYY-MM-DD.');
        }
        String sex = String.valueOf(requestIHI.mapRequestBody.get(REQUEST_ATTRIBUTE_SEX));
        // Check that sex is one of the allowed values
        if ( sex.toLowerCase() != 'male' && sex.toLowerCase() != 'female' && sex.toLowerCase() != 'other' && sex.toLowerCase() != 'unknown') {
            throw new HIService.HIServiceException('Sex must be one of: male, female, other, unknown. Found: '+sex);
        }
        //validate the HPIO number
        if (!HIServiceCommon.validateLuhnCheck(String.valueOf(requestIHI.mapRequestHeader.get(REQUEST_HEADER_HPIO)))) {
            throw new HIService.HIServiceException('Invalid HPIO Number.');
        }
    }
    
    /**
     * @description Builds the JSON payload for IHI search request.
     *              Converts sex value to HI Webservice code and serializes all request fields to JSON.
     * @param request The IHI request object (cast to IHIServiceHandler.Request)
     * @return String JSON payload for the API call
     */
    public override String buildPayload(Object request) {
        HIService.ServiceRequest requestIHI = (HIService.ServiceRequest) request;
        //convert sex value to adhere to integration
        requestIHI.mapRequestBody.put(REQUEST_ATTRIBUTE_SEX, convertSexToHICode(String.valueOf(requestIHI.mapRequestBody.get(REQUEST_ATTRIBUTE_SEX))));
        
        return JSON.serialize(requestIHI.mapRequestBody);
    }
    
    /**
     * @description Builds HTTP headers for IHI request.
     *              Includes Content-Type, hpio, product-name, product-version, user-id, vendor-id, and x-tenant-id headers.
     * @param request The IHI request object (cast to IHIServiceHandler.Request)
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
     * @description Processes the HTTP response from IHI service.
     *              Extracts response headers, determines success/failure based on HTTP 200 status,
     *              and parses response body into appropriate success or failure response structure.
     * @param response The HttpResponse from the API call
     * @return HIService.ServiceResponse The parsed and structured response
     */
    public override HIService.ServiceResponse processResponse(HttpResponse response) {
        
        HIService.ServiceResponse result = new HIService.ServiceResponse(response);
        
        if (result.isSuccess) {
            result.hiSuccessResponse = parseSuccessResponse(response.getBody());
        }

        return result;
    }
    
    /**
     * @description Gets the named credential suffix for IHI service
     * @return String The named credential suffix
     */
    public override String getNamedCredentialSuffix() {
        return '/ihi/search';
    }
    
    /**
     * @description Parses successful IHI response.
     *              Deserializes JSON response body and maps fields to SuccessResponse structure including audit information.
     * @param responseBody The response body JSON string
     * @return IHIServiceHandler.SuccessResponse The parsed success response
     */
    private IHIServiceHandler.SuccessResponse parseSuccessResponse(String responseBody) {
        Map<String, Object> responseMap = (Map<String, Object>) JSON.deserializeUntyped(responseBody);
        
        IHIServiceHandler.SuccessResponse successResponse = new IHIServiceHandler.SuccessResponse();
        successResponse.ihiNumber = (String) responseMap.get('ihiNumber');
        successResponse.medicareCardNumber = (String) responseMap.get('medicareCardNumber');
        successResponse.medicareIRN = (String) responseMap.get('medicareIRN');
        successResponse.dvaFileNumber = (String) responseMap.get('dvaFileNumber');
        successResponse.familyName = (String) responseMap.get('familyName');
        successResponse.givenName = (String) responseMap.get('givenName');
        successResponse.dateOfBirth = (String) responseMap.get('dateOfBirth');
        successResponse.sex = (String) responseMap.get('sex');
        successResponse.ihiRecordStatus = (String) responseMap.get('ihiRecordStatus');
        successResponse.ihiStatus = (String) responseMap.get('ihiStatus');
        
        // Parse audit information
        Map<String, Object> auditMap = (Map<String, Object>) responseMap.get('audit');
        if (auditMap != null) {
            successResponse.audit = new IHIServiceHandler.AuditInfo();
            successResponse.audit.operation = (String) auditMap.get('operation');
            successResponse.audit.productVersion = (String) auditMap.get('productVersion');
            successResponse.audit.messageId = (String) auditMap.get('messageId');
        }
        
        return successResponse;
    }
    
    /**
     * @description Creates audit log data for IHI service.
     *              Maps IHI-specific request and response fields to ExternalServiceLoggerController.AuditLogData structure
     *              according to External Logger Mapping specification:
     *              - Request headers: hpio, x-tenant-id, product-version, user-id
     *              - Request body: ihiNumber (if provided)
     *              - Response body: ihiNumber, ihiStatus, ihiRecordStatus
     *              - Response headers: x-correlation-id
     *              - System generated: OperationName, Status, UpdateTimestamp
     * @param request The IHI request object (cast to IHIServiceHandler.Request)
     * @param response The service response object
     * @param settings The service settings metadata
     * @return ExternalServiceLoggerController.AuditLogData Populated with IHI-specific field mappings
     */
    public override ExternalServiceLoggerController.AuditLogData createAuditLogData(
        Object request, 
        HIService.ServiceResponse response, 
        ServicesSettings__mdt settings
    ) {
        HIService.ServiceRequest ihiRequest = (HIService.ServiceRequest) request;
        ExternalServiceLoggerController.AuditLogData auditData = new ExternalServiceLoggerController.AuditLogData();
        
        // Service identification and status
        auditData.serviceType = 'IHI';
        auditData.operationName = 'POST /ihi/search';
        auditData.updateTimestamp = System.now();
        
        // Determine Status based on transaction outcome
        if (response != null && response.isSuccess && response.header?.httpStatus == 200) {
            auditData.status = 'Success';
        } else {
            auditData.status = 'Failure';
        }
        
        // Request Header Mappings
        auditData.requestorOrganisationId = String.valueOf(ihiRequest.mapRequestHeader.get(REQUEST_HEADER_HPIO));  // hpio header
        auditData.tenantId = String.valueOf(ihiRequest.mapRequestHeader.get(REQUEST_HEADER_TENANT_ID));  // x-tenant-id header
        auditData.userId = UserInfo.getUserId();  // user-id header
        auditData.serviceVersion = settings.ProductVersion__c;  // product-version header
        
        // Configuration from Custom Metadata
        auditData.cspNumber = settings.CSPNumber__c;
        
        // Request Body Mapping (only if provided in request)
        String ihiNumber = String.valueOf(ihiRequest.mapRequestBody.get(REQUEST_ATTRIBUTE_IHI_NUMBER));
        if (!String.isBlank(ihiNumber)) {
            auditData.patientIdNumber = ihiNumber;
        }
        
        // Response mappings (only if response available)
        if (response != null) {
            // Response Header Mappings
            if (response.header != null) {
                auditData.correlationId = response.header.xCorrelationId;  // x-correlation-id header
            }
            
            // Response Body Mappings - Success
            if (response.hiSuccessResponse != null) {
                // Override patientIdNumber with response value (verified IHI number)
                SuccessResponse successResponse= (SuccessResponse)response.hiSuccessResponse;
                auditData.patientIdNumber = successResponse.ihiNumber;
                auditData.idNumberStatus = successResponse.ihiStatus;  // ihiStatus
                auditData.idSystemStatus = successResponse.ihiRecordStatus;  // ihiRecordStatus
                
                // Audit information from response
                if (successResponse.audit != null) {
                    auditData.serviceMessageId = successResponse.audit.messageId;  // messageId from Mulesoft
                }
            }
        }
        
        return auditData;
    }
    
    /**
     * @description Converts FHIR sex values to HI Webservice codes.
     *              Case-insensitive conversion: male→M, female→F, other→I, unknown→N.
     *              Returns null for blank or unrecognized values.
     * @param fhirSex The FHIR sex value (male, female, other, unknown)
     * @return String The HI Webservice code (M, F, I, N) or null
     */
    @TestVisible
    private String convertSexToHICode(String fhirSex) {
        if (String.isBlank(fhirSex)) {
            return null;
        }
        
        switch on fhirSex.toLowerCase() {
            when 'male' {
                return 'M';
            }
            when 'female' {
                return 'F';
            }
            when 'other' {
                return 'I';
            }
            when 'unknown' {
                return 'N';
            }
            when else {
                return null;
            }
        }
    }
}