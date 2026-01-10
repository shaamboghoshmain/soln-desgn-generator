/**
 * @description Utility class for managing UserProvisioningStaging__c records.
 *              Centralizes CRUD operations to eliminate code duplication across user provisioning classes.
 */
public without sharing class AddUserUtility {
    
    // Stage Constants
    public static final String STAGE_CREATE_USER_IDP = 'Create User in IDP';
    public static final String STAGE_USER_CREATED_IDP = 'User Created in IDP';
    public static final String STAGE_CREATE_PERSON_ACCOUNT = 'Create Person Account';
    public static final String STAGE_CREATE_USER_IN_HC = 'Create User in HC';
    
    // ProcessingStatus Constants
    public static final String STATUS_IN_PROGRESS = 'In Progress';
    public static final String STATUS_FAILED = 'Failed';
    
    /**
     * @description Creates a new UserProvisioningStaging record
     * @param tenantId Tenant ID (can be null, will be set in trigger)
     * @param stage Initial stage
     * @param status Initial status
     * @param inputJSON Optional input JSON string
     * @return Id of created staging record
     * @throws IllegalArgumentException if required parameters are invalid
     * @throws DmlException if insert fails
     */
    public static Id createStaging(String tenantId, String stage, String status, String inputJSON) {
        // Validate required parameters (tenantId can be null)
        if (String.isBlank(stage)) {
            throw new IllegalArgumentException('Stage cannot be null or blank');
        }
        if (String.isBlank(status)) {
            throw new IllegalArgumentException('Status cannot be null or blank');
        }
        
        UserProvisioningStaging__c staging = new UserProvisioningStaging__c(
            TenantId__c = tenantId,
            Stage__c = stage,
            ProcessingStatus__c = status,
            InputJSON__c = inputJSON
        );
        
        Database.insert(staging, true, AccessLevel.SYSTEM_MODE);
        
        return staging.Id;
    }
    
    /**
     * @description Bulk creates UserProvisioningStaging records
     * @param stagingRecords List of staging records to create
     * @throws IllegalArgumentException if stagingRecords is null or empty
     * @throws DmlException if insert fails
     */
    public static void createStagingRecords(List<UserProvisioningStaging__c> stagingRecords) {
        if (stagingRecords == null || stagingRecords.isEmpty()) {
            throw new IllegalArgumentException('Staging records list cannot be null or empty');
        }
        
        // Validate that records don't have null required fields (except TenantId__c)
        for (UserProvisioningStaging__c staging : stagingRecords) {
            if (staging == null) {
                throw new IllegalArgumentException('Staging records list cannot contain null records');
            }
            if (String.isBlank(staging.Stage__c)) {
                throw new IllegalArgumentException('Stage cannot be null or blank in staging records');
            }
            if (String.isBlank(staging.ProcessingStatus__c)) {
                throw new IllegalArgumentException('ProcessingStatus cannot be null or blank in staging records');
            }
        }
        
        Database.insert(stagingRecords, true, AccessLevel.SYSTEM_MODE);
    }
    
    /**
     * @description Updates UserProvisioningStaging with stage and status
     * @param stagingId Staging record ID
     * @param stage Stage value
     * @param status Status value
     * @throws IllegalArgumentException if required parameters are invalid
     */
    public static void updateStageAndStatus(Id stagingId, String stage, String status) {
        if (stagingId == null) {
            throw new IllegalArgumentException('Staging ID cannot be null');
        }
        if (String.isBlank(stage)) {
            throw new IllegalArgumentException('Stage cannot be null or blank');
        }
        if (String.isBlank(status)) {
            throw new IllegalArgumentException('Status cannot be null or blank');
        }
        
        UserProvisioningStaging__c staging = new UserProvisioningStaging__c(
            Id = stagingId,
            Stage__c = stage,
            ProcessingStatus__c = status
        );
        
        Database.update(staging, true, AccessLevel.SYSTEM_MODE);
    }
    
    /**
     * @description Updates UserProvisioningStaging to success status with IDP user details
     * @param stagingId Staging record ID
     * @param idpUserId IDP username from response
     * @param correlationId Correlation ID
     * @param inputJSON Input JSON string
     * @throws IllegalArgumentException if required parameters are invalid
     */
    public static void updateIDPCreationSuccess(Id stagingId, String idpUserId, String correlationId, String inputJSON) {
        if (stagingId == null) {
            throw new IllegalArgumentException('Staging ID cannot be null');
        }
        if (String.isBlank(idpUserId)) {
            throw new IllegalArgumentException('IDP User ID cannot be null or blank');
        }
        // correlationId and inputJSON are optional, no validation needed
        
        UserProvisioningStaging__c staging = new UserProvisioningStaging__c(
            Id = stagingId,
            Stage__c = STAGE_USER_CREATED_IDP,
            ProcessingStatus__c = STATUS_IN_PROGRESS,
            CreatedIDPUserID__c = idpUserId,
            CorrelationID__c = correlationId,
            HasError__c = false,
            InputJSON__c = inputJSON
        );
        
        Database.update(staging, true, AccessLevel.SYSTEM_MODE);
    }
    
    /**
     * @description Updates UserProvisioningStaging to HC Person Account creation stage
     * @param stagingId Staging record ID
     * @param personAccountId Created Person Account ID
     * @throws IllegalArgumentException if required parameters are invalid
     */
    public static void updateHCPersonAccountCreated(Id stagingId, Id personAccountId) {
        if (stagingId == null) {
            throw new IllegalArgumentException('Staging ID cannot be null');
        }
        if (personAccountId == null) {
            throw new IllegalArgumentException('Person Account ID cannot be null');
        }
        
        UserProvisioningStaging__c staging = new UserProvisioningStaging__c(
            Id = stagingId,
            Stage__c = STAGE_CREATE_USER_IN_HC,
            ProcessingStatus__c = STATUS_IN_PROGRESS,
            CreatedHCPersonAccount__c = personAccountId
        );
        
        Database.update(staging, true, AccessLevel.SYSTEM_MODE);
    }
    
    /**
     * @description Updates UserProvisioningStaging to failed status
     * @param stagingId Staging record ID
     * @param errorMessage Error message
     * @param correlationId Optional correlation ID
     * @throws IllegalArgumentException if required parameters are invalid
     */
    public static void updateStagingFailure(Id stagingId, String errorMessage, String correlationId) {
        if (stagingId == null) {
            throw new IllegalArgumentException('Staging ID cannot be null');
        }
        if (String.isBlank(errorMessage)) {
            throw new IllegalArgumentException('Error message cannot be null or blank');
        }
        // correlationId is optional, no validation needed
        
        UserProvisioningStaging__c staging = new UserProvisioningStaging__c(
            Id = stagingId,
            ProcessingStatus__c = STATUS_FAILED,
            HasError__c = true,
            ErrorMessage__c = errorMessage,
            CorrelationID__c = correlationId
        );
        
        Database.update(staging, true, AccessLevel.SYSTEM_MODE);
    }
    
    /**
     * @description Updates UserProvisioningStaging to failed status with stage
     * @param stagingId Staging record ID
     * @param stage Stage value
     * @param errorMessage Error message
     * @param correlationId Optional correlation ID
     * @throws IllegalArgumentException if required parameters are invalid
     */
    public static void updateStagingFailureWithStage(Id stagingId, String stage, String errorMessage, String correlationId) {
        if (stagingId == null) {
            throw new IllegalArgumentException('Staging ID cannot be null');
        }
        if (String.isBlank(stage)) {
            throw new IllegalArgumentException('Stage cannot be null or blank');
        }
        if (String.isBlank(errorMessage)) {
            throw new IllegalArgumentException('Error message cannot be null or blank');
        }
        // correlationId is optional, no validation needed
        
        UserProvisioningStaging__c staging = new UserProvisioningStaging__c(
            Id = stagingId,
            Stage__c = stage,
            ProcessingStatus__c = STATUS_FAILED,
            HasError__c = true,
            ErrorMessage__c = errorMessage,
            CorrelationID__c = correlationId
        );
        
        Database.update(staging, true, AccessLevel.SYSTEM_MODE);
    }
    
    /**
     * @description Generic update method for flexible field updates
     * @param stagingId Staging record ID
     * @param fieldsToUpdate Map of field API names to values
     * @throws IllegalArgumentException if required parameters are invalid
     */
    public static void updateStagingFields(Id stagingId, Map<String, Object> fieldsToUpdate) {
        if (stagingId == null) {
            throw new IllegalArgumentException('Staging ID cannot be null');
        }
        if (fieldsToUpdate == null || fieldsToUpdate.isEmpty()) {
            throw new IllegalArgumentException('Fields to update map cannot be null or empty');
        }
        
        UserProvisioningStaging__c staging = new UserProvisioningStaging__c(Id = stagingId);
        
        // Dynamically set fields based on map
        for (String fieldName : fieldsToUpdate.keySet()) {
            if (String.isBlank(fieldName)) {
                throw new IllegalArgumentException('Field name cannot be null or blank');
            }
            staging.put(fieldName, fieldsToUpdate.get(fieldName));
        }
        
        Database.update(staging, true, AccessLevel.SYSTEM_MODE);
    }
}