@isTest
private class AUVerifyIdentifierServiceTest {
    
    // Cached test user to avoid repeated queries
    private static User testUser;
    
    /**
     * @description Setup test data with user that has RegisterPatientPermission
     */
    @TestSetup
    static void setupTestData() {
        // Create test user with ManageDemographicPS permission set (includes RegisterPatientPermission)
        TstUtil.createRunAsUser(
            TstBase.CUSTOMER_BUSINESS_PERSONA_PROFILE,
            new List<String>{
                'ManageDemographicPS',
                'ManageDemographicPSBase',
                'Base'
            },
            new Map<String, Object>{
                'Email' => 'auverifytest@test.com',
                'LastName' => 'AUVerifyTest'
            }
        );
    }
    
    /**
     * @description Helper method to get the test user created in @TestSetup (cached)
     * @return User
     */
    private static User getTestUser() {
        if (testUser == null) {
            testUser = [SELECT Id FROM User WHERE Email = 'auverifytest@test.com' LIMIT 1];
        }
        return testUser;
    }
    
    /**
     * Test successful Medicare verification via Callable interface
     */
    @isTest
    static void testCall_VerifyMedicareDetails_Success() {
        User testUser = getTestUser();
        
        System.runAs(testUser) {
            // Given: Valid patient details with Medicare information
            PatientDetailsInput patientDetails = new PatientDetailsInput();
            patientDetails.firstName = 'John';
            patientDetails.lastName = 'Doe';
            patientDetails.birthDate = Date.newInstance(1990, 1, 1);
            patientDetails.sex = 'Male';
            patientDetails.medicareNumber = '2123456781';
            patientDetails.irn = '1';
            
            Map<String, Object> args = new Map<String, Object>();
            args.put('patientDetails', patientDetails);
            
            // Set up HTTP mock for OPVService callout using Integration Framework
            String mockResponseBody = '{"medicareStatus":{"status":{"code":0,"text":"Patient is eligible to claim for Medicare with details provided."}}}';
            HttpMock.setResponse(200, mockResponseBody);
            Test.setMock(HttpCalloutMock.class, HttpMock.getInstance());
            
            AUVerifyIdentifierService service = new AUVerifyIdentifierService();
            
            // When: Calling via Callable interface
            Test.startTest();
            Object result = service.call('verifyMedicareDetails', args);
            Test.stopTest();
            
            // Then: Should return VerificationResult with success from OPVService
            System.assert(result instanceof VerificationResult, 'Should return VerificationResult');
            VerificationResult vResult = (VerificationResult) result;
            System.assertEquals(true, vResult.isSuccess, 'Should be successful');
            System.assertNotEquals(null, vResult.responseData, 'Should have response data');
            Map<String, Object> medicareStatus = (Map<String, Object>) vResult.responseData.get('medicareStatus');
            Map<String, Object> status = (Map<String, Object>) medicareStatus.get('status');
            System.assertEquals(0, status.get('code'), 'Status code should be 0');
            System.assert(((String)status.get('text')).contains('eligible'), 'Should indicate success');
        }
    }
    
    /**
     * Test Medicare verification - missing Medicare number
     */
    @isTest
    static void testCall_VerifyMedicareDetails_MissingMedicareNumber() {
        User testUser = getTestUser();
        
        System.runAs(testUser) {
            // Given: Patient details without Medicare number
            PatientDetailsInput patientDetails = new PatientDetailsInput();
            patientDetails.firstName = 'John';
            patientDetails.lastName = 'Doe';
            patientDetails.birthDate = Date.newInstance(1990, 1, 1);
            patientDetails.sex = 'Male';
            // medicareNumber is blank
            
            Map<String, Object> args = new Map<String, Object>();
            args.put('patientDetails', patientDetails);
            
            AUVerifyIdentifierService service = new AUVerifyIdentifierService();
            
            // When: Calling verifyMedicareDetails
            Test.startTest();
            Object result = service.call('verifyMedicareDetails', args);
            Test.stopTest();
            
            // Then: Should return error result
            System.assert(result instanceof VerificationResult, 'Should return VerificationResult');
            VerificationResult vResult = (VerificationResult) result;
            System.assertEquals(false, vResult.isSuccess, 'Should fail due to missing Medicare number');
            System.assertNotEquals(null, vResult.errorData, 'Should have error data');
            System.assert(vResult.errorData.errorReason.contains('Medicare number is required'), 'Should indicate missing Medicare number');
            System.assertEquals(1, vResult.errorData.details.size(), 'Should have one error message');
            System.assertEquals('MISSING_MEDICARE', vResult.errorData.details[0].code, 'Error code should be MISSING_MEDICARE');
        }
    }
    
    /**
     * Test Callable interface - missing patient details
     */
    @isTest
    static void testCall_MissingPatientDetails() {
        User testUser = getTestUser();
        
        System.runAs(testUser) {
            // Given: Empty args map (no patient details)
            Map<String, Object> args = new Map<String, Object>();
            
            AUVerifyIdentifierService service = new AUVerifyIdentifierService();
            
            // When: Calling with null patient details
            Test.startTest();
            Object result = service.call('verifyMedicareDetails', args);
            Test.stopTest();
            
            // Then: Should return error result
            System.assert(result instanceof VerificationResult, 'Should return VerificationResult');
            VerificationResult vResult = (VerificationResult) result;
            System.assertEquals(false, vResult.isSuccess, 'Should fail due to missing patient details');
            System.assertNotEquals(null, vResult.errorData, 'Should have error data');
            System.assert(vResult.errorData.errorReason.contains('Patient details are required'), 'Should indicate missing patient details');
            System.assertEquals(1, vResult.errorData.details.size(), 'Should have one error message');
            System.assertEquals('INVALID_INPUT', vResult.errorData.details[0].code, 'Error code should be INVALID_INPUT');
        }
    }
    
    /**
     * Test Callable interface - method not found
     */
    @isTest
    static void testCall_MethodNotFound() {
        User testUser = getTestUser();
        
        System.runAs(testUser) {
            // Given: Valid patient details but invalid method name
            PatientDetailsInput patientDetails = new PatientDetailsInput();
            patientDetails.firstName = 'John';
            patientDetails.lastName = 'Doe';
            
            Map<String, Object> args = new Map<String, Object>();
            args.put('patientDetails', patientDetails);
            
            AUVerifyIdentifierService service = new AUVerifyIdentifierService();
            
            // When: Calling with non-existent method name
            Test.startTest();
            Object result = service.call('nonExistentMethod', args);
            Test.stopTest();
            
            // Then: Should return error result
            System.assert(result instanceof VerificationResult, 'Should return VerificationResult');
            VerificationResult vResult = (VerificationResult) result;
            System.assertEquals(false, vResult.isSuccess, 'Should fail due to method not found');
            System.assertNotEquals(null, vResult.errorData, 'Should have error data');
            System.assert(vResult.errorData.errorReason.contains('Method not found'), 'Should indicate method not found');
            System.assertEquals(1, vResult.errorData.details.size(), 'Should have one error message');
            System.assertEquals('METHOD_NOT_FOUND', vResult.errorData.details[0].code, 'Error code should be METHOD_NOT_FOUND');
        }
    }
    
    /**
     * Test direct method call - verifyMedicareDetails success
     */
    @isTest
    static void testVerifyMedicareDetails_DirectCall_Success() {
        // Given: Valid patient details with Medicare information
        PatientDetailsInput patientDetails = new PatientDetailsInput();
        patientDetails.firstName = 'John';
        patientDetails.lastName = 'Doe';
        patientDetails.birthDate = Date.newInstance(1990, 1, 1);
        patientDetails.sex = 'Male';
        patientDetails.medicareNumber = '2123456781';
        patientDetails.irn = '1';
        
        // Set up HTTP mock for OPVService callout using Integration Framework
        String mockResponseBody = '{"medicareStatus":{"status":{"code":0,"text":"Patient is eligible to claim for Medicare with details provided."}}}';
        HttpMock.setResponse(200, mockResponseBody);
        Test.setMock(HttpCalloutMock.class, HttpMock.getInstance());
        
        AUVerifyIdentifierService service = new AUVerifyIdentifierService();
        
        // When: Calling verifyMedicareDetails directly
        Test.startTest();
        VerificationResult result = service.verifyMedicareDetails(patientDetails);
        Test.stopTest();
        
        // Then: Should return success from OPVService
        System.assertNotEquals(null, result, 'Result should not be null');
        System.assertEquals(true, result.isSuccess, 'Should be successful');
        System.assertNotEquals(null, result.responseData, 'Should have response data');
        Map<String, Object> medicareStatus = (Map<String, Object>) result.responseData.get('medicareStatus');
        Map<String, Object> status = (Map<String, Object>) medicareStatus.get('status');
        System.assertEquals(0, status.get('code'), 'Status code should be 0');
        System.assert(((String)status.get('text')).contains('eligible'), 'Should indicate success');
    }
    
    /**
     * Test direct method call - verifyMedicareDetails with blank Medicare number
     */
    @isTest
    static void testVerifyMedicareDetails_DirectCall_BlankMedicareNumber() {
        // Given: Patient details with blank Medicare number
        PatientDetailsInput patientDetails = new PatientDetailsInput();
        patientDetails.firstName = 'John';
        patientDetails.lastName = 'Doe';
        patientDetails.medicareNumber = '';
        
        AUVerifyIdentifierService service = new AUVerifyIdentifierService();
        
        // When: Calling verifyMedicareDetails directly
        Test.startTest();
        VerificationResult result = service.verifyMedicareDetails(patientDetails);
        Test.stopTest();
        
        // Then: Should return error
        System.assertNotEquals(null, result, 'Result should not be null');
        System.assertEquals(false, result.isSuccess, 'Should fail');
        System.assertNotEquals(null, result.errorData, 'Should have error data');
        System.assert(result.errorData.errorReason.contains('Medicare number is required'), 'Should indicate missing Medicare number');
    }
    
    /**
     * Test direct method call - verifyMedicareDetails with null Medicare number
     */
    @isTest
    static void testVerifyMedicareDetails_DirectCall_NullMedicareNumber() {
        // Given: Patient details with null Medicare number
        PatientDetailsInput patientDetails = new PatientDetailsInput();
        patientDetails.firstName = 'John';
        patientDetails.lastName = 'Doe';
        patientDetails.medicareNumber = null;
        
        AUVerifyIdentifierService service = new AUVerifyIdentifierService();
        
        // When: Calling verifyMedicareDetails directly
        Test.startTest();
        VerificationResult result = service.verifyMedicareDetails(patientDetails);
        Test.stopTest();
        
        // Then: Should return error
        System.assertNotEquals(null, result, 'Result should not be null');
        System.assertEquals(false, result.isSuccess, 'Should fail');
        System.assertNotEquals(null, result.errorData, 'Should have error data');
        System.assert(result.errorData.errorReason.contains('Medicare number is required'), 'Should indicate missing Medicare number');
    }
    
    /**
     * Test Callable interface implements contract correctly
     */
    @isTest
    static void testCallableInterfaceImplementation() {
        // When: Creating service instance and casting to Callable
        AUVerifyIdentifierService service = new AUVerifyIdentifierService();
        Callable callableService = (Callable) service;
        
        // Then: Cast should succeed without exception
        System.assertNotEquals(null, callableService, 'Should implement Callable interface');
    }
    
    /**
     * Test exception handling in call method
     */
    @isTest
    static void testCall_ExceptionHandling() {
        // Given: Args that will cause an exception (invalid type)
        Map<String, Object> args = new Map<String, Object>();
        args.put('patientDetails', 'InvalidType'); // Wrong type
        
        AUVerifyIdentifierService service = new AUVerifyIdentifierService();
        
        // When: Calling with invalid args
        Test.startTest();
        Object result = service.call('verifyMedicareDetails', args);
        Test.stopTest();
        
        // Then: Exception should be caught and returned as VerificationResult
        System.assert(result instanceof VerificationResult, 'Should return VerificationResult');
        VerificationResult vResult = (VerificationResult) result;
        System.assertEquals(false, vResult.isSuccess, 'Should fail');
        System.assertNotEquals(null, vResult.errorData, 'Should have error data');
        System.assertNotEquals(null, vResult.errorData.details, 'Should have error details');
        System.assert(vResult.errorData.details.size() > 0, 'Should have at least one error message');
    }
    
    /**
     * Test custom permission check - user without RegisterPatientPermission
     * Note: This test creates a user without the permission set and runs as that user
     */
    @isTest
    static void testCall_InsufficientPermissions() {
        // Given: A user without RegisterPatientPermission (no permission sets assigned)
        User testUserWithoutPermission = TstUtil.createRunAsUser(
            TstBase.CUSTOMER_BUSINESS_PERSONA_PROFILE,
            new List<String>(), // No permission sets - user lacks RegisterPatientPermission
            new Map<String, Object>{
                'Email' => 'nopermission@test.com',
                'LastName' => 'NoPermissionTest'
            }
        );
        
        PatientDetailsInput patientDetails = new PatientDetailsInput();
        patientDetails.firstName = 'John';
        patientDetails.lastName = 'Doe';
        patientDetails.birthDate = Date.newInstance(1990, 1, 1);
        patientDetails.sex = 'Male';
        patientDetails.medicareNumber = '2123456781';
        patientDetails.irn = '1';
        
        Map<String, Object> args = new Map<String, Object>();
        args.put('patientDetails', patientDetails);
        
        // When: Running as user without permission
        Object result;
        System.runAs(testUserWithoutPermission) {
            AUVerifyIdentifierService service = new AUVerifyIdentifierService();
            Test.startTest();
            result = service.call('verifyMedicareDetails', args);
            Test.stopTest();
        }
        
        // Then: Should return permission error
        System.assert(result instanceof VerificationResult, 'Should return VerificationResult');
        VerificationResult vResult = (VerificationResult) result;
        System.assertEquals(false, vResult.isSuccess, 'Should fail due to insufficient permissions');
        System.assertNotEquals(null, vResult.errorData, 'Should have error data');
        System.assert(vResult.errorData.errorReason.contains('Insufficient permissions'), 'Should indicate permission error');
        System.assertEquals(1, vResult.errorData.details.size(), 'Should have one error message');
        System.assertEquals('INSUFFICIENT_PERMISSIONS', vResult.errorData.details[0].code, 'Error code should be INSUFFICIENT_PERMISSIONS');
        System.assert(vResult.errorData.details[0].message.contains('RegisterPatient'), 'Error message should mention permission name');
    }
    
}