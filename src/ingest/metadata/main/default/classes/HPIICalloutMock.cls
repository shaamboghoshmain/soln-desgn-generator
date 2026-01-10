/**
 * @description Mock class container for HPII callouts
 */
public with sharing class HPIICalloutMock {

    /**
     * @description Mock class for successful HPII HTTP callouts
     */
    public virtual class Success {
        public HttpResponse getSuccessResponse(){
            HttpResponse res = new HttpResponse();
            res.setStatusCode(200);
            res.setHeader(HIServiceHandler.RESPONSE_HEADER_HTTP_STATUS, '200');
            res.setHeader(HIServiceHandler.REQUEST_HEADER_CONTENT_TYPE, 'application/json');
            res.setHeader(HPIIServiceHandler.REQUEST_HEADER_CORRELATION_ID, 'mock-correlation-123');
            return res;
        }
    }
    /**
     * @description Mock class for Retired Result
     */
    public class RetiredSuccess extends Success implements HttpCalloutMock  {
        public HttpResponse respond(HttpRequest req) {
            
            HttpResponse res= getSuccessResponse();

            String responseBody = JSON.serialize(new Map<String, Object>{
                'hpiiNumber' => '8003614900029404',
                'status' => 'R',
                'familyName' => 'Crawford',
                'registrationId' => null,
                'givenName' => null,
                'onlyNameIndicator' => null
            });
            res.setBody(responseBody);
            return res;
        }
    }

    /**
     * @description Mock class for Active Result
     */
    public class ActiveSuccess extends Success implements HttpCalloutMock  {
        public HttpResponse respond(HttpRequest req) {
            
            HttpResponse res= getSuccessResponse();

            String responseBody = JSON.serialize(new Map<String, Object>{
                'hpiiNumber' => '8003614900029404',
                'status' => 'A',
                'familyName' => 'Crawford',
                'registrationId' => null,
                'givenName' => null,
                'onlyNameIndicator' => null
            });
            res.setBody(responseBody);
            return res;
        }
    }

    /**
     * @description Mock class for Deactivated Result
     */
    public class DeactivatedSuccess extends Success implements HttpCalloutMock  {
        public HttpResponse respond(HttpRequest req) {
            
            HttpResponse res= getSuccessResponse();

            String responseBody = JSON.serialize(new Map<String, Object>{
                'hpiiNumber' => '8003614900029404',
                'status' => 'D',
                'familyName' => 'Crawford',
                'registrationId' => 'TES0000000012',
                'givenName' => 'something',
                'onlyNameIndicator' => true
            });
            res.setBody(responseBody);
            return res;
        }
    }

    /**
     * @description Mock class for Deactivated Result
     */
    public class InvalidStateSuccess extends Success implements HttpCalloutMock  {
        public HttpResponse respond(HttpRequest req) {
            
            HttpResponse res= getSuccessResponse();

            String responseBody = JSON.serialize(new Map<String, Object>{
                'hpiiNumber' => '8003614900029404',
                'status' => 'V',
                'familyName' => 'Crawford',
                'registrationId' => null,
                'givenName' => null,
                'onlyNameIndicator' => null
            });
            res.setBody(responseBody);
            return res;
        }
    }

    public static HIService.ServiceRequest getSuccessRequest(){
        HIService.ServiceRequest request= new HIService.ServiceRequest();
        //set HPII Validate type
        request.requestType=HIService.ServiceType.HPII;
        //set the headers
        request.mapRequestHeader= new Map<String,Object>{
            HPIIServiceHandler.REQUEST_HEADER_HPIO => '8003621566684083',
            HPIIServiceHandler.REQUEST_HEADER_TENANT_ID => 'd7e8f9a0-b1c2-3d4e-5f6a-7b8c9d0e1f2g'
        };
        //set the body
        request.mapRequestBody= new Map<String,Object>{
            HPIIServiceHandler.REQUEST_ATTRIBUTE_HPII_NUMBER => '8003614900029404',
            HPIIServiceHandler.REQUEST_ATTRIBUTE_FAMILY_NAME => 'Crawford'
        };

        return request;
    }

    public static HIService.ServiceRequest getMissingValuesRequest(){
        HIService.ServiceRequest request= new HIService.ServiceRequest();
        //set HPII Validate type
        request.requestType=HIService.ServiceType.HPII;
        //set the headers
        request.mapRequestHeader= new Map<String,Object>{
            HPIIServiceHandler.REQUEST_HEADER_TENANT_ID => 'd7e8f9a0-b1c2-3d4e-5f6a-7b8c9d0e1f2g'
        };
        //set the body
        request.mapRequestBody= new Map<String,Object>{
            HPIIServiceHandler.REQUEST_HEADER_HPIO => 'Crawford'
        };

        return request;
    }

    public static HIService.ServiceRequest getFailRequest(){
        HIService.ServiceRequest request= new HIService.ServiceRequest();
        //set HPII Validate type
        request.requestType=HIService.ServiceType.HPII;
        //set the headers
        request.mapRequestHeader= new Map<String,Object>{
            HPIIServiceHandler.REQUEST_HEADER_HPIO => '8003621566684083',
            HPIIServiceHandler.REQUEST_HEADER_TENANT_ID => 'd7e8f9a0-b1c2-3d4e-5f6a-7b8c9d0e1f2g'
        };
        //set the body
        request.mapRequestBody= new Map<String,Object>{
            HPIIServiceHandler.REQUEST_ATTRIBUTE_REGISTRATION_ID => 'TES0000000012',
            HPIIServiceHandler.REQUEST_ATTRIBUTE_FAMILY_NAME => 'Crawford'
        };

        return request;
    }

    /**
     * @description Mock class for successful HPII HTTP callouts
     */
    public virtual class Fail {
        public HttpResponse getFailResponse(){
            HttpResponse res = new HttpResponse();
            res.setStatusCode(400);
            res.setHeader(HIServiceHandler.RESPONSE_HEADER_HTTP_STATUS, '400');
            res.setHeader(HIServiceHandler.REQUEST_HEADER_CONTENT_TYPE, 'application/json');
            res.setHeader(HPIIServiceHandler.REQUEST_HEADER_CORRELATION_ID, 'mock-correlation-123');
            return res;
        }
    }

    /**
     * @description Mock class for Fail without details
     */
    public class Failed extends Fail implements HttpCalloutMock  {
        public HttpResponse respond(HttpRequest req) {
            
            HttpResponse res= getFailResponse();

            String responseBody = JSON.serialize(new Map<String, Object>{
                'timestamp' => String.valueOf(System.now()),
                'statusCode' => 400,
                'errorReason' => 'Some Error'
            });

            res.setBody(responseBody);
            return res;
        }
    }

    /**
     * @description Mock class for Fail without details
     */
    public class FailedWithDetails extends Fail implements HttpCalloutMock  {
        public HttpResponse respond(HttpRequest req) {
            
            HttpResponse res= getFailResponse();

            Map<String,Object> detailMap = new Map<String,Object>{
                'code' => '101',
                'message' => 'Some Error'
            };

            String responseBody = JSON.serialize(new Map<String, Object>{
                'timestamp' => String.valueOf(System.now()),
                'statusCode' => 400,
                'errorReason' => 'Some Error',
                'details' => new List<Object>{detailMap}
            });

            res.setBody(responseBody);
            return res;
        }
    }
}