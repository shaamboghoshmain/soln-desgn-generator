/**
 * @description Facade class for HI Service integration (IHI, HPI-O, HPI-I).
 *              Acts as the primary interface for Lightning Web Components and other client code.
 *              
 *              Per PM2 Document Section 6.1 - Architecture:
 *              1. Performs client-side validation (lightweight checks)
 *              2. Calls HIService for API callout (NO DML before callout)
 *              3. Processes ServiceResult and performs DML operations (logging, Identifier updates)
 *              4. Returns structured results to caller
 *              
 *              This separation ensures:
 *              - No "DML before callout" errors
 *              - Clear separation of concerns
 *              - Transactional integrity (DML operations are atomic)
 *              - Reusability across different interfaces (LWC, Batch, etc.)
 * 
 * @group HI Service Integration
 * @see HIService
 * @see ExternalServiceAuditLogger__c
 */
@NamespaceAccessible
public with sharing class HIFacade {

    /**
     * @description Initiates IHI Search via HI Service and persists audit log based on response/result.
     *              Orchestrates the flow: retrieves settings, performs search via service handler,
     *              creates audit log data via handler, and persists via logger controller.
     * @param request IHIServiceHandler.Request payload from LWC or other caller
     * @return HIService.ServiceResponse structured response from HI Service handler
     * @throws HIService.HIServiceException for validation or callout errors
     */
    @AuraEnabled
    public static HIService.ServiceResponse findIHI(Map<String,Object> mapRequestHeader,Map<String,Object> mapRequestBody) {
        Nebula.Logger.info('Starting IHI search request for\nHeaders: ' + mapRequestHeader + '\nBody: ' + mapRequestBody)
            .addTag('HI Service')
            .addTag('IHI')
            .addTag('Facade');
        HIService.ServiceResponse response = null;
        
        try {
            HIService.ServiceRequest request= new HIService.ServiceRequest();
            request.requestType=HIService.ServiceType.IHI;
            request.mapRequestBody=mapRequestBody;
            request.mapRequestHeader=mapRequestHeader;
            
            response= new HIService().calloutHI(request);
            
            
        } catch (Exception ex) {
            Nebula.Logger.error('IHI search failed - ' + ex.getMessage(), ex)
                .addTag('HI Service')
                .addTag('IHI')
                .addTag('Error');
            throw ex;
        } finally {
            Nebula.Logger.saveLog();
        }
        return response;
    }

    /**
     * @description Initiates HPI-O Validation via HI Service and persists audit log based on response/result.
     *              Orchestrates the flow: performs validation via service handler,
     *              creates audit log data via handler, and persists via logger controller.
     * @param mapRequestHeader Map containing request header attributes (hpio, x-tenant-id, etc.)
     * @param mapRequestBody Map containing request body attributes (hpioNumber)
     * @return HIService.ServiceResponse structured response from HI Service handler
     * @throws HIService.HIServiceException for validation or callout errors
     */
    @AuraEnabled
    public static HIService.ServiceResponse validateHPIO(Map<String,Object> mapRequestHeader,Map<String,Object> mapRequestBody) {
        Nebula.Logger.info('Starting HPI-O validation for body attributes: ' + mapRequestBody)
            .addTag('HI Service')
            .addTag('HPIO')
            .addTag('Facade');
        
        HIService.ServiceResponse response = null;
        try{
            HIService.ServiceRequest request= new HIService.ServiceRequest();
            request.requestType = HIService.ServiceType.HPIO;
            request.mapRequestBody=mapRequestBody;
            request.mapRequestHeader=mapRequestHeader;
            
            response = new HIService().calloutHI(request);
        } catch (Exception ex) {
            Nebula.Logger.error('HPI-O validation failed for body attributes: ' + mapRequestBody + ' - ' + ex.getMessage(), ex)
                .addTag('HI Service')
                .addTag('HPIO')
                .addTag('Error');
            throw ex;
        } finally {
            Nebula.Logger.saveLog();
        }
        return response;
    }
    
    /**
     * @description Initiates HPII Validate via HI Service and persists audit log based on response/result.
     *              Orchestrates the flow: retrieves settings, performs search via service handler,
     * @param mapRequestHeader HIService.ServiceRequest payload from LWC or other caller
     * @return HIService.ServiceResponse structured response from HI Service handler
     * @throws HIService.HIServiceException for validation or callout errors
     */
    public static HIService.ServiceResponse findHPII(Map<String,Object> mapRequestHeader,Map<String,Object> mapRequestBody) {

        Nebula.Logger.info('Starting validate request for\nBody attributes: ' + mapRequestBody +'\nHeader attributes: ' + mapRequestHeader)
            .addTag('HI Service')
            .addTag('HPIIValidate')
            .addTag('Facade');
        
        HIService.ServiceResponse response = null;
        try{
            HIService.ServiceRequest request= new HIService.ServiceRequest();
            request.requestType=HIService.ServiceType.HPII;
            request.mapRequestBody=mapRequestBody;
            request.mapRequestHeader=mapRequestHeader;
            
            response= new HIService().calloutHI(request);

        } catch (Exception ex) {
            Nebula.Logger.error('validate failed - ' + ex.getMessage(), ex)
                .addTag('HI Service')
                .addTag('HPIIValidate')
                .addTag('Error');
            throw ex;
        } finally {
            Nebula.Logger.saveLog();
        }
        return response;
    }
}