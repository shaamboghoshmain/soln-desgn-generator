/**
 * @description Abstract base class for all HI Service handlers.
 *              Defines the contract that all service-specific handlers must implement.
 *              Each handler (IHI, HPI-I, HPI-O) extends this class and provides
 *              service-specific implementations for validation, payload building,
 *              header configuration, response processing, and audit log data creation.
 * 
 * @group HI Service Integration
 * @see IHIServiceHandler
 * @see HPIIServiceHandler
 * @see HPIOServiceHandler
 */
@NamespaceAccessible
public abstract class HIServiceHandler {

    //Common Request Headers
    public static final String REQUEST_HEADER_VENDOR_ID='vendor-id';
    public static final String REQUEST_HEADER_PRODUCT_NAME='product-name';
    public static final String REQUEST_HEADER_PRODUCT_VERSION='product-version';
    public static final String REQUEST_HEADER_USER_ID='user-id';
    public static final String REQUEST_HEADER_CONTENT_TYPE='Content-Type';

    //Common Response Headers
    public static final String RESPONSE_HEADER_HTTP_STATUS='httpstatus';
    

    // stores collection of mandatory attributes
    private Set<String> setMandatoryAttributes;
    private Set<String> setMandatoryHeaders;
    private Set<String> setValidAttributes;

    // stores collection of optional mandatory attributes. At least 1 item in the Set<String> must be found
    private List<Set<String>> lstOptionalMandatoryAttributes;
    private List<Set<String>> lstOptionalMandatoryHeaders;

    public HIServiceHandler(){
        this.setMandatoryAttributes=new Set<String>(); // Initialize Mandatory attributes
        this.setMandatoryHeaders=new Set<String>{HIServiceHandler.REQUEST_HEADER_VENDOR_ID, // set Mandatory headers for HI
                                            HIServiceHandler.REQUEST_HEADER_PRODUCT_NAME,
                                            HIServiceHandler.REQUEST_HEADER_PRODUCT_VERSION,
                                            HIServiceHandler.REQUEST_HEADER_USER_ID};
        this.setValidAttributes=new Set<String>(); // Initialize Valid attributes
        this.lstOptionalMandatoryAttributes=new List<Set<String>>(); // Initialize Optional Mandatory attributes
        this.lstOptionalMandatoryHeaders=new List<Set<String>>(); // Initialize Optional Mandatory headers
    }

    /**
     * @description Adds Mandatory header. Should be called by class extending this class 
     * @param strHeader The header to add
     */
    public void addMandatoryHeader(String strHeader){
        this.setMandatoryHeaders.add(strHeader);
    }

    /**
     * @description gets the mandatory headers
     * @return Set<String> The mandatory headers
     */
    public Set<String> getMandatoryHeaders(){
        return new Set<String>(this.setMandatoryHeaders); // don't return the actual collection to protect it from manipulation
    }

    /**
     * @description Adds Mandatory attribute. Should be called by class extending this class 
     * @param strAttribute The attribute to add
     */
    public void addMandatoryAttribute(String strAttribute){
        this.setMandatoryAttributes.add(strAttribute);
    }

    /**
     * @description gets the mandatory Attributes
     * @return Set<String> The mandatory Attributes
     */
    public Set<String> getMandatoryAttributes(){
        return new Set<String>(this.setMandatoryAttributes); // don't return the actual collection to protect it from manipulation
    }
    
    /**
     * @description Adds Optional Mandatory header. Should be called by class extending this class 
     * @param setMandatoryOptional The optional mandatory header to add
     */
    public void addOptionalMandatoryHeader(Set<String> setMandatoryOptional){
        this.lstOptionalMandatoryHeaders.add(setMandatoryOptional);
    }

    /**
     * @description Gets the optional mandatory headers 
     * @return List<Set<String>> The optional mandatory headers
     */
    public List<Set<String>> getOptionalMandatoryHeaders(){
        return new List<Set<String>>(this.lstOptionalMandatoryHeaders); // don't return the actual collection to protect it from manipulation
    }

    /**
     * @description Adds Optional Mandatory header. Should be called by class extending this class 
     * @param setMandatoryOptional The optional mandatory header to add
     */
    public void addOptionalMandatoryAttribute(Set<String> setMandatoryOptional){
        this.lstOptionalMandatoryAttributes.add(setMandatoryOptional);
    }

    /**
     * @description Gets the optional mandatory attributes  
     * @return List<Set<String>> The optional mandatory attributes
     */
    public List<Set<String>> getOptionalMandatoryAttributes(){
        return new List<Set<String>>(this.lstOptionalMandatoryAttributes); // don't return the actual collection to protect it from manipulation
    }

    /**
     * @description Adds the valid Attribute 
     * @param strAttribute The valid attributes
     */
    public void addValidAttributes(String strAttribute){
        this.setValidAttributes.add(strAttribute);
    }

    /**
     * @description Validates the request object for the specific service type
     * @param request The service-specific request object to validate
     * @throws HIService.HIServiceException if validation fails
     */
    public abstract void validate(Object request);
    
    /**
     * @description Builds the JSON payload for the HTTP request
     * @param request The service-specific request object
     * @return String JSON payload for the API call
     */
    public abstract String buildPayload(Object request);
    
    /**
     * @description Builds the HTTP headers for the request
     * @param request The service-specific request object
     * @param setting The ServicesSettings__mdt configuration
     * @return Map<String, String> Headers for the HTTP request
     */
    public abstract Map<String, String> buildHeaders(Object request, ServicesSettings__mdt setting);
    
    /**
     * @description Processes the HTTP response and returns a structured response object
     * @param response The HttpResponse from the API call
     * @return HIService.ServiceResponse The parsed and structured response
     */
    public abstract HIService.ServiceResponse processResponse(HttpResponse response);
    
    /**
     * @description Gets the named credential suffix for this service type
     * @return String The named credential suffix (e.g., '/ihi/search')
     */
    public abstract String getNamedCredentialSuffix();
    
    /**
     * @description Creates audit log data specific to each service type.
     *              Each handler implements service-specific mapping logic to populate
     *              the AuditLogData with values from the request, response, and settings.
     * @param request The service-specific request object
     * @param response The service response object
     * @param settings The service settings metadata
     * @return AuditLogData Populated audit log data ready for persistence
     */
    public abstract ExternalServiceLoggerController.AuditLogData createAuditLogData(
        Object request, 
        HIService.ServiceResponse response, 
        ServicesSettings__mdt settings
    );

    /**
     * @description Gets the payload without null attributes and only authorized attributes
     * @param mapRequestBody to concise
     */
    public void concisePayload(Map<String,Object> mapRequestBody){
        for(String key: mapRequestBody.keySet()){ // remove incorrect attributes or blank attributes
            if( (!setValidAttributes.contains(key)) || String.isBlank(String.valueOf(mapRequestBody.get(key)))){
                mapRequestBody.remove(key);
                Nebula.Logger.warn(key+ ' attribute removed from payload as it\'s either blank or not accepted')
                    .addTag('HI Service');
            }
        }
    }
    
    /**
     * @description Exception class for HI Service handler errors
     */
    public class HIServiceException extends Exception {}
}