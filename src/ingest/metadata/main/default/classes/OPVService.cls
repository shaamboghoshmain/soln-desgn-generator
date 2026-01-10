/**
 * @description Service for Online Patient Verification via MuleSoft API
 * @group OPV Integration - 
 */
public without sharing class OPVService {
    
    @AuraEnabled
    public static VerificationResult verifyPatient(PatientDetailsInput input) {
        try {
            Nebula.Logger.info('Starting patient verification').addTag('OPV Verification');
            
            PatientVerificationRequest request = buildRequestPayload(input);
            HttpResponse response = makeOPVCallout(request, input);
            VerificationResult result = parseResponse(response);
            
            return result;
                
        } catch (Exception e) {
            return VerificationResult.createError('SYSTEM_ERROR', e, 'OPV Error');
        } finally {
            Nebula.Logger.saveLog();
        }
    }
    
    // Builds request payload for OPV API
    private static PatientVerificationRequest buildRequestPayload(PatientDetailsInput input) {
        PatientVerificationRequest request = new PatientVerificationRequest();
        
        // Set hardcoded verification type
        request.verificationType = ConstantsUtil.VERIFICATION_TYPE; // 'PVM'
        
        // Set date of service to current date (YYYY-MM-DD format)
        request.dateOfService = String.valueOf(System.today());
        
        request.patient = buildPatient(input);
        return request;
    }
    
    // Builds patient object with identity and medicare details
    private static PatientVerificationRequest.Patient buildPatient(PatientDetailsInput input) {
        PatientVerificationRequest.Patient patient = new PatientVerificationRequest.Patient();
        patient.identity = buildIdentity(input);
        patient.medicare = buildMedicare(input);
        return patient;
    }
    
    // Builds identity section with single name logic
    private static PatientVerificationRequest.Identity buildIdentity(PatientDetailsInput input) {
        PatientVerificationRequest.Identity identity = new PatientVerificationRequest.Identity();
        identity.dateOfBirth = String.valueOf(input.birthDate);
        identity.familyName = input.lastName;
        
        if (input.singleNameOnly == 'Y') {
            identity.givenName = 'Onlyname';
            identity.hasSingleNameOnly = 'Y';
        } else {
            identity.givenName = input.firstName;
        }
        
        identity.sex = input.sex.toLowerCase();
        return identity;
    }
    
    // Builds Medicare details
    private static PatientVerificationRequest.Medicare buildMedicare(PatientDetailsInput input) {
        PatientVerificationRequest.Medicare medicare = new PatientVerificationRequest.Medicare();
        medicare.memberNumber = input.medicareNumber;
        medicare.memberRefNumber = input.irn;
        return medicare;
    }
    
    // Makes HTTP callout to OPV API with proper header mapping
    private static HttpResponse makeOPVCallout(PatientVerificationRequest request, PatientDetailsInput input) {
        try {
            HttpRequest req = new HttpRequest();
            req.setEndpoint('callout:th_dev__PatientVerificationApi');
            req.setMethod('POST');
            req.setTimeout(120000);
            
            // Set required headers
            req.setHeader('Content-Type', 'application/json');
            req.setHeader('Accept', 'application/json');
            
            // Map headers per API specification
            req.setHeader('location-id', 'TEH00000');
            req.setHeader('x-tenant-id', 'tenant1');

            // Generate transaction-id: locationId + 16 random digits
            String transactionId = String.isNotBlank(input.transactionId) 
                ? input.transactionId 
                : 'TEH00000' + generateRandom16DigitString();
            req.setHeader('transaction-id', transactionId);
            
            // Set x-correlation-id: use provided value or default from label
            String correlationId = String.isNotBlank(input.correlationId) 
                ? input.correlationId 
                : '57d54e1d-057d-49e9-9726-a914b3a5f65b';
            req.setHeader('x-correlation-id', correlationId);
            
            // Set request body (suppressApexObjectNulls removes null fields)
            String requestBody = JSON.serialize(request, true);
            req.setBody(requestBody);
            
            Nebula.Logger.debug('Making OPV API callout').addTag('OPV Callout');
            
            Http http = new Http();
            HttpResponse response = http.send(req);
            
            Nebula.Logger.debug('OPV API response received - StatusCode: ' + response.getStatusCode())
                .addTag('OPV Response');
            
            return response;
            
        } catch (Exception e) {
            Nebula.Logger.error('OPV API callout failed: ' + e.getMessage(), e)
                .addTag('OPV Callout Error');
            throw e;
        }
    }
    
    // Generates random 16-digit string (TEH00000 = 8 chars + 16 digits = 24 chars total for urn:uuid: format)
    private static String generateRandom16DigitString() {
        Long randomLong1 = Math.abs(Crypto.getRandomLong());
        Long randomLong2 = Math.abs(Crypto.getRandomLong());
        String part1 = String.valueOf(randomLong1).leftPad(8, '0').substring(0, 8);
        String part2 = String.valueOf(randomLong2).leftPad(8, '0').substring(0, 8);
        return part1 + part2;
    }
    
    // Parses API response into VerificationResult
    private static VerificationResult parseResponse(HttpResponse response) {
        VerificationResult result = new VerificationResult();
        result.isSuccess = response.getStatusCode() == 200;
        
        // Handle error responses (400, 500, etc.)
        if (response.getStatusCode() != 200) {
            result.errorData = new VerificationResult.ErrorDetails();
            
            // Set status code from HTTP response
            result.errorData.statusCode = response.getStatusCode();
            
            // Set timestamp to current time
            result.errorData.timestamp = System.now().formatGmt('yyyy-MM-dd\'T\'HH:mm:ss\'Z\'');
            
            // Try to parse response body as JSON
            Map<String, Object> responseBody = null;
            try {
                if (String.isNotBlank(response.getBody())) {
                    responseBody = (Map<String, Object>) JSON.deserializeUntyped(response.getBody());
                }
            } catch (Exception e) {
                // If JSON parsing fails, use plain text response as error reason
                result.errorData.errorReason = 'Error: ' + response.getBody();
                return result;
            }
            
            // Get timestamp from response if available (override default)
            if (responseBody != null && responseBody.containsKey('timestamp')) {
                result.errorData.timestamp = (String) responseBody.get('timestamp');
            }
            
            // Get error reason from response
            if (responseBody != null) {
                result.errorData.errorReason = (String) responseBody.get('errorReason');
            }
            if (String.isBlank(result.errorData.errorReason)) {
                result.errorData.errorReason = 'Error: ' + response.getStatus();
            }
            
            // Parse error details array (check both 'details' and 'serviceMessage' structures)
            if (responseBody != null) {
                List<Object> details = (List<Object>) responseBody.get('details');
                if (details != null) {
                    for (Object detailObj : details) {
                        Map<String, Object> detail = (Map<String, Object>) detailObj;
                        String errorCode = (String) detail.get('code');
                        String errorMessage = (String) detail.get('message');
                        result.errorData.details.add(new VerificationResult.ErrorDetail(errorCode, errorMessage));
                    }
                }
                
                // Also check for serviceMessage array (alternative error structure)
                List<Object> serviceMessages = (List<Object>) responseBody.get('serviceMessage');
                if (serviceMessages != null) {
                    for (Object msgObj : serviceMessages) {
                        Map<String, Object> msg = (Map<String, Object>) msgObj;
                        String msgCode = (String) msg.get('code');
                        String msgText = (String) msg.get('message');
                        result.errorData.details.add(new VerificationResult.ErrorDetail(msgCode, msgText));
                    }
                }
            }
            
            return result;
        }
        
        // Handle success response (200) - parse and store entire response in responseData
        Map<String, Object> responseBody = (Map<String, Object>) JSON.deserializeUntyped(response.getBody());
        result.responseData = responseBody;
        
        return result;
    }
}