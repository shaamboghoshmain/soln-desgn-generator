/**
 * @description Utility class for creating sharing records for any SObject type
 * 
 * SECURITY MODEL:
 * This class operates in 'without sharing' mode and uses WITH SYSTEM_MODE for all SOQL queries.
 * This is intentional and required for the multi-tenant isolation framework to function correctly.
 * 
 * WHY WITH SYSTEM_MODE IS REQUIRED:
 * 
 * 1. **Tenant Management Fields** - Users do not have FLS (Field-Level Security) access to:
 *    - User.TenantID__c - Contains the user's tenant assignment
 *    - User.ExternalId__c - System-managed user identifier
 *    - Tenant__c.TenantID__c - External tenant identifier field
 *    - Tenant__c object - Tenant configuration records
 * 
 * 2. **Feature Configuration** - Users do not have access to:
 *    - Feature__c records - Tenant-level feature and public group configuration
 *    - Feature__c.PublicGroupID__c - Public group assignments for tenant sharing
 * 
 * 3. **System-Managed Users** - Queries for org-level record owner users must bypass security:
 *    - These are system-managed user accounts not accessible to standard users
 *    - Required for proper record ownership assignment in multi-tenant environment
 * 
 * 4. **Sharing Record Creation** - Manual sharing records must be created regardless of 
 *    user permissions to ensure proper tenant isolation and data visibility.
 * 
 * SECURITY JUSTIFICATION:
 * - All WITH SYSTEM_MODE queries are necessary for tenant isolation framework
 * - Input validation is performed before any database operations
 * - Sharing records ensure users only see data within their tenant boundaries
 * - Any changes to this security model must be reviewed by security team
 * 
 * @security This class intentionally bypasses CRUD/FLS checks. Ensure proper validation 
 *           of inputs before calling methods from this class.
 * @group Shared Code
 */
@namespaceAccessible
public without sharing class RecordSharingUtility {

    private static final String EDIT_ACCESS_LEVEL = 'Edit';
    private static final String READ_ACCESS_LEVEL = 'Read';
    private static final String NONE_ACCESS_LEVEL = 'None';
    private static String sessionCacheKey;
    private static final String ORG_OWNER_EXTERNAL_ID = 'DefaultOrgRecordOwner';
    private static final String PUBLIC_GROUP_FEATURE_API_NAME = 'DefaultTenantLevel';

    /**
     * @description Exception class for Tenant Not Found
     */
    @namespaceAccessible
    public class TenantNotFoundException extends Exception {}

    /**
     * @description Creates tenant-based group sharing for SObject using List of records variable
     * Gets both TenantID and PublicGroupID from cache first, then updates missing values.
     * @param records List of records to process
     * @param key The cache key to use for storing/getting the data from session cache
     */
    @namespaceAccessible
    public static void createTenantBasedGroupSharing(List<SObject> records, String key) {
        sessionCacheKey = key;
        try{
            
            if (records.isEmpty()) {
                Nebula.Logger.info('No SObject records to process');
                return;
            }
            
            String currentContextUserId = UserInfo.getUserId();
            
            // Get both tenantId and publicGroupId from cache, updating missing values as needed
            Map<String, String> cachedValues = getTenantAndPublicGroupFromCache(currentContextUserId);
            String publicGroupId = cachedValues.get('publicGroupId');
            
            List<SObject> shares = new List<SObject>();
            if(publicGroupId != null && publicGroupId != '' ){
                // Create Edit Access Level AccountShare records using utility
                shares = createEditSharingRecords(records, Id.valueOf(publicGroupId));
            }
            
            // Register sharing records with Unit of Work
            registerSharingRecordsWithUoW(shares);
            Nebula.Logger.info('Successfully processed SObject records for public group: ' + records.size());
        }catch(TenantNotFoundException e){
            Nebula.Logger.warn('Exception is thrown due to this reason : ' + e.getMessage());
            for(SObject acc : records){
                acc.addError(e.getMessage());
            }
            return;
        }catch(Exception e){
            Nebula.Logger.error('Error in handleTenantBasedGroupSharing: ' + e.getMessage());
            return;
        }
    }


    /**
    * @description Gets the current user's tenant sharing cache from session cache or queries from database
    * @param cacheKey The cache key to use for storing/getting the data from session cache
    * @return TenantSharingCacheWrapper Record containing tenant ID and record owner user ID
    * @throws TenantNotFoundException when user has no tenant ID or no owner user found
    */
    @namespaceAccessible
    public static TenantSharingCacheWrapper getCurrentUserSessionCache(String cacheKey) {
        // Create alphanumeric cache key
        try {
            // Check session cache first
            if (CacheManager.getSessionCache().contains(cacheKey)) {
                TenantSharingCacheWrapper tenantSharingCacheRecord = (TenantSharingCacheWrapper) CacheManager.getSessionCache().get(cacheKey);

                // Validate cached data before returning
                if (tenantSharingCacheRecord != null && 
                    String.isNotBlank(tenantSharingCacheRecord.getTenantId()) && 
                    String.isNotBlank(tenantSharingCacheRecord.getTenantRecordSFId())) {
                    Nebula.Logger.info('Retrieved tenant sharing cache from session cache for key: ' + cacheKey);
                    Nebula.Logger.debug('Tenant sharing cache record found : ' + tenantSharingCacheRecord);
                    return tenantSharingCacheRecord;
                } else {
                    Nebula.Logger.warn('Cached data is invalid, querying from database for key: ' + cacheKey);
                }
            }
            // Cache miss or invalid data - query from database
            Nebula.Logger.info('Tenant sharing cache not found in session cache. Querying from database for key: ' + cacheKey);
            return queryAndCacheTenantSharingData(cacheKey);
        } catch (Exception e) {
            Nebula.Logger.error('Error retrieving current user session cache: ' + e.getMessage());
            throw e;
        }
    }
    
    /**
    * @description Gets current user with tenant ID validation
    * @return User Current user record with tenant ID
    */
    @namespaceAccessible
    public static User getCurrentUserWithTenantId() {

        User currentUser = [
            SELECT Id, TenantID__c 
            FROM User 
            WHERE Id = :UserInfo.getUserId() 
            WITH SYSTEM_MODE 
            LIMIT 1
        ];

        if(currentUser == null || String.isBlank(currentUser.TenantID__c) && !RecordSharingUtility.verifySkipRecordAssignTenantID()){
            String errorMsg = 'Context user does not have Tenant Id set. Please set the Tenant Id on the Context user.';
            Nebula.Logger.error(errorMsg)
                .addTag('Context User Tenant Id Fetching')
                .addTag('Context User With no Tenant Id');
            return null;
        }

        return currentUser;

    }

     /**
     * @description Checks if the current context user has the verifySkipRecordAssignTenantID custom permission
     * @return Boolean True if the user has the custom permission, false otherwise
     */
    @namespaceAccessible
    public static Boolean verifySkipRecordAssignTenantID() {
        try {
            
            Boolean hasPermission = FeatureManagement.checkPermission('th_dev__SkipRecordAssignTenantID');
            Nebula.Logger.debug('User ' + UserInfo.getUserId() + ' permission check for SkipRecordAssignTenantID: ' + hasPermission)
                .addTag('Permission Check')
                .addTag('verifySkipRecordAssignTenantID');
            return hasPermission;
        } catch(Exception e) {
            String errorMsg = 'Error checking verifySkipRecordAssignTenantID permission: ' + e.getMessage();
            Nebula.Logger.error(errorMsg).addTag('Permission Check').addTag('Error');
            return false;
        } 
    }

    /**
    * @description Validates that tenant IDs provided in records exist in the database
    * This method only validates tenant IDs and does NOT set the OwnerId
    * @param records List of SObject records to validate tenant IDs for
    */
    @namespaceAccessible
    public static void validateTenantIds(List<SObject> records) {
        if(records == null || records.isEmpty()){
            Nebula.Logger.error('Records list is null or empty. Skipping tenant ID validation.')
                .addTag('Input Validation')
                .addTag('Tenant ID Validation');
            return;
        }

        try{
            
            // Collect tenant IDs from records
            Set<Id> tenantIdsFromRecords = collectTenantIdsFromRecords(records);
            
            // If no tenant IDs collected, add error to all records
            if(tenantIdsFromRecords.isEmpty()){
                String errorMsg = 'Tenant is required. Please set a Tenant ID before saving this record.';
                addErrorToRecords(errorMsg, records);
                Nebula.Logger.warn('No tenant IDs found in records')
                    .addTag('Validation Failed')
                    .addTag('Tenant ID Validation');
                return;
            }

            // Fetch tenant records from database
            Map<Id, Tenant__c> tenantRecordMap = getTenantRecordsById(tenantIdsFromRecords);
            
            // Validate each record's tenant ID
            for(SObject record : records){
                Id tenantId = (Id) record.get('TenantID__c');
                
                if(tenantId == null || !tenantRecordMap.containsKey(tenantId)){
                    String errorMsg = tenantId == null 
                        ? 'Tenant is required. Please set a Tenant ID before saving this record.'
                        : 'Invalid Tenant ID: ' + tenantId + '. This Tenant does not exist in the System.';
                    record.addError(errorMsg);
                    Nebula.Logger.warn(tenantId == null ? 'Record has null Tenant ID' : 'Invalid Tenant ID found: ' + tenantId)
                        .addTag('Validation Failed')
                        .addTag('Tenant ID Validation');
                }
            }
            
            Nebula.Logger.info('Successfully validated tenant IDs for ' + records.size() + ' records')
                .addTag('Success')
                .addTag('Tenant ID Validation');
                
        } catch(Exception e){
            Nebula.Logger.error('Error in validateTenantIds: ' + e.getMessage())
                .addTag('Exception')
                .addTag('Tenant ID Validation');
        }
    }

    /**
    * @description Validates tenant records and assigns proper owner based on tenant mapping
    * @param records List of SObject records (e.g., HealthcareProvider) to validate and assign owners
    * @throws AccountServiceLayer.TenantNotFoundException when context user has no tenant
    */
    @namespaceAccessible
    public static void validateAndAssignTenantOwner(List<SObject> records) {
        if(records == null || records.isEmpty()){
            Nebula.Logger.error('Records list is null or empty. Skipping tenant owner validation and assignment.')
                .addTag('Input Validation')
                .addTag('Tenant Owner Assignment');
            return;
        }

        try{
            
            // Collect tenant IDs and fetch tenant records
            Set<Id> tenantIdsFromRecords = collectTenantIdsFromRecords(records);
            Map<Id, Tenant__c> tenantRecordMap = getTenantRecordsById(tenantIdsFromRecords);
        
            if(tenantRecordMap.isEmpty()){

                String errorMsg = 'Tenant is required. Please set a Tenant ID before saving this record.';
                addErrorToRecords(errorMsg, records);
                return;

            }

            // Get org-level record owner user
            Id orgLevelRecordOwner = getOrgLevelRecordOwnerWithCache();

            if(orgLevelRecordOwner == null){

                String errorMsg = 'No org-level Record Owner User found with ExternalId__c "DefaultOrgRecordOwner". Please ensure org-level record owner is created.';
                addErrorToRecords(errorMsg, records);
                return;

            }
            
            // Assign owners to all records
            assignOwnersToRecords(records, tenantRecordMap, orgLevelRecordOwner);
            Nebula.Logger.info('Successfully validated and assigned owners for ' + records.size() + ' records')
                .addTag('Success')
                .addTag('Tenant Owner Assignment');
        } catch(Exception e){
            Nebula.Logger.error('Error in validateAndAssignTenantOwner: ' + e.getMessage())
                .addTag('Exception')
                .addTag('Tenant Owner Assignment');
        }
    }

    /**
     * @description Sets owner and tenant ID for SObject records
     * @param records List of SObject records to set ownership and TenantId__c for
     * @throws TenantNotFoundException when user has no tenant ID or no owner user found
     */
    @namespaceAccessible
    public static void setRecordOwnerAndTenantId(List<SObject> records) {

        try{

            // Implementation for setting owner and tenant ID
            String cacheKey = 'CurrentContextUserTenantSharingCache' + UserInfo.getUserId().right(8);

            // Get org-level record owner user
            Id orgLevelRecordOwner = getOrgLevelRecordOwnerWithCache();

            if(orgLevelRecordOwner == null){
                String errorMsg = 'No org-level Record Owner User found with ExternalId__c "DefaultOrgRecordOwner". Please ensure org-level record owner is created.';
                throw new TenantNotFoundException(errorMsg);
            }

            // Get tenant sharing cache from session
            TenantSharingCacheWrapper tenantCache = getCurrentUserSessionCache(cacheKey);
            Nebula.Logger.debug('Current user session cache: ' + tenantCache);

            // Process each SObject record
            for(SObject record : records) {

               //Set Owner Id for the record
               record.put('OwnerId', orgLevelRecordOwner);
               /* Set TenantId__c */
               record.put('TenantID__c', tenantCache.getTenantRecordSFId());

                Nebula.Logger.debug('Set TenantId and OwnerId for SObject Record: ' + record.Id, record);
            }
            
            Nebula.Logger.info('Successfully assigned owner and tenant ID for ' + records.size() + ' SObject records')
                .addTag('SObject Assignment')
                .addTag('Success');
        }catch(TenantNotFoundException e){

            Nebula.Logger.error('Tenant not found exception: ' + e.getMessage())
                .addTag('Exception')
                .addTag('SObject Assignment');

            for(SObject record : records){
                record.addError(e.getMessage());
            }

            return;

        }catch(Exception e ){

            String errorMsg = 'Error assigning owner and tenant ID to SObject records: ' + e.getMessage();
            Nebula.Logger.error(errorMsg)
                .addTag('SObject Assignment')
                .addTag('Error');
            return;

        }
    }

    /**
     * @description Validates and shares SObject records with tenant group based on Feature__c configuration
     * @param records List of SObject records to validate and share
     */
    @namespaceAccessible
    public static void validateAndShareRecordsWithTenantGroup(List<SObject> records) {
        if (records == null || records.isEmpty()) {
            Nebula.Logger.warn('SObject records list is null or empty. Skipping validation and sharing.')
                .addTag('Input Validation')
                .addTag('SObject Group Sharing');
            return;
        }

        try {
            // Collect unique tenant IDs from records
            Set<Id> tenantIds = collectTenantIdsFromRecords(records);
            
            if (tenantIds.isEmpty()) {
                Nebula.Logger.warn('No tenant IDs found in SObject records.')
                    .addTag('Tenant Validation')
                    .addTag('SObject Group Sharing');
                return; 
            }

            // Query and map Feature__c records by tenant ID
            Map<Id, Feature__c> tenantIdToFeatureMap = getFeaturesByTenantIds(tenantIds);

            // Process records and create sharing records
            List<SObject> sharesToCreate = processSObjectRecordsForSharing(records, tenantIdToFeatureMap);

            // Register sharing records with Unit of Work
            if (!sharesToCreate.isEmpty()) {
                registerSharingRecordsWithUoW(sharesToCreate);
                Nebula.Logger.info('Successfully validated and shared ' + sharesToCreate.size() + ' HealthcareProvider records')
                    .addTag('Success')
                    .addTag('SObject Group Sharing');
            }

        } catch (Exception e) {
            String errorMsg = 'Error in validateAndShareRecordsWithTenantGroup: ' + e.getMessage();
            Nebula.Logger.error(errorMsg)
                .addTag('Exception')
                .addTag('SObject Group Sharing');
            throw e;
        }
    }

     /**
     * @description Sets TenantId__c for SObject records based on current user's tenant context
     * Retrieves tenant information from session cache or queries database if not cached
     * @param records List of SObject records to set TenantId__c for
     * @throws TenantNotFoundException when current user has no tenant ID or tenant record not found
     */
    @namespaceAccessible
    public static void assignTenantIdFromContext(List<SObject> records) {
        
        if (records == null || records.isEmpty()) {
            Nebula.Logger.warn('Records list is null or empty. Skipping tenant ID assignment.')
                .addTag('Input Validation')
                .addTag('Tenant Assignment');
            return;
        }

        try {

            TstUtil.forceException('assignTenantIdFromContextException');

            // Build cache key based on current user ID
            String sessionCacheKey = 'CurrentContextUserTenantSharingCache' + UserInfo.getUserId().right(8);

            // Get tenant sharing cache from session
            TenantSharingCacheWrapper tenantCache = getCurrentUserSessionCache(sessionCacheKey);

            Id tenantRecordSFId = tenantCache.getTenantRecordSFId();
            
            Nebula.Logger.debug('Retrieved tenant record SF ID from cache: ' + tenantRecordSFId)
                .addTag('Cache Retrieval')
                .addTag('Tenant Assignment');

            // Process each SObject record and set TenantId__c
            for (SObject record : records) {
                record.put('TenantID__c', tenantRecordSFId);
            }
            
            Nebula.Logger.info('Successfully assigned tenant ID for ' + records.size() + ' SObject records')
                .addTag('Success')
                .addTag('Tenant Assignment');

        } catch (TenantNotFoundException e) {
            Nebula.Logger.error('Tenant not found exception: ' + e.getMessage())
                .addTag('Exception')
                .addTag('Tenant Assignment');

            for (SObject record : records) {
                record.addError(e.getMessage());
            }
            
        } catch (Exception e) {
            String errorMsg = 'Error assigning tenant ID to SObject records: ' + e.getMessage();
            Nebula.Logger.error(errorMsg)
                .addTag('Exception')
                .addTag('Tenant Assignment');
        }
    }

    /**
     * @description Retrieves the cached wrapper from session cache
     * @param cacheKey The cache key to look up
     * @param userId The user ID for logging purposes
     * @return The cached TenantSharingCacheWrapper or null if not found
     */
    @namespaceAccessible
    @TestVisible
    public static TenantSharingCacheWrapper getCachedWrapper(String cacheKey, String userId) {
        if(String.isBlank(cacheKey) || String.isBlank(userId)){
            return null;
        }
        try {
            if (CacheManager.getSessionCache().contains(cacheKey)) {
                Nebula.Logger.info('Found tenant sharing data in session cache for user: ' + userId);
                return (TenantSharingCacheWrapper) CacheManager.getSessionCache().get(cacheKey);
            }
        } catch (Exception e) {
            Nebula.Logger.error('Error retrieving from cache: ' + e.getMessage(), 'RecordSharingUtility', e);
        }
        return null;
    }

    /**
     * @description Sets TenantId__c for the record
     * @param record The SObject record to set TenantId__c for
     * @param tenantId The TenantId__c to set
     */
    @TestVisible
    private static void setTenantId(SObject record, Id tenantId) {
        record.put('TenantID__c', tenantId);
    }

    /**
     * @description Queries Feature__c records for given tenant IDs and returns a map
     * @param tenantIds Set of tenant IDs to query features for
     * @return Map<Id, Feature__c> Map of tenant ID to Feature record
     */
    @TestVisible
    private static Map<Id, Feature__c> getFeaturesByTenantIds(Set<Id> tenantIds) {

        if(tenantIds.isEmpty()){
            Nebula.Logger.warn('No tenant IDs found in Feature__c records.')
                .addTag('Feature Query')
                .addTag('SObject Group Sharing');
            return new Map<Id, Feature__c>();
        }

        Map<Id, Feature__c> tenantIdToFeatureMap = new Map<Id, Feature__c>();

        try{

            List<Feature__c> features = [
            SELECT Id, PublicGroupID__c,
            TenantID__c, TenantID__r.TenantID__c
            FROM Feature__c
            WHERE FeatureAPIName__c = :PUBLIC_GROUP_FEATURE_API_NAME
            AND IsPublicGroupFeature__c = true
            AND IsTemplate__c = false
            AND TenantID__c != NULL
            AND TenantID__c IN :tenantIds
            AND PublicGroupID__c != NULL
            WITH SYSTEM_MODE
            ];

            tenantIdToFeatureMap = new Map<Id, Feature__c>();
            for (Feature__c feature : features) {
                if (feature.TenantID__c != null) {
                    tenantIdToFeatureMap.put(feature.TenantID__c, feature);
                }
            }

            Nebula.Logger.info('Found ' + tenantIdToFeatureMap.size() + ' Feature records for ' + tenantIds.size() + ' tenant IDs')
                .addTag('Feature Query')
                .addTag('SObject Group Sharing');

            return tenantIdToFeatureMap;

        } catch(Exception e){
            String errorMsg = 'Error in getFeaturesByTenantIds: ' + e.getMessage();
            Nebula.Logger.error(errorMsg)
                .addTag('Exception')
                .addTag('SObject Group Sharing');
            return new Map<Id, Feature__c>();
        }

    }

    /**
     * @description Processes SObjectRecords records and creates sharing records based on Feature configuration
     * @param records List of SObject records to process
     * @param tenantIdToFeatureMap Map of tenant IDs to Feature records
     * @return List<SObject> List of sharing records to be inserted
     */
    @TestVisible
    private static List<SObject> processSObjectRecordsForSharing(
        List<SObject> records,
        Map<Id, Feature__c> tenantIdToFeatureMap
    ) {

        List<SObject> sharesToCreate = new List<SObject>();
        
        for (SObject record : records) {
            Id recordTenantId = (Id)record.get('TenantID__c');
            
            if (recordTenantId != null && tenantIdToFeatureMap.containsKey(recordTenantId)) {
                // Process record with valid feature mapping
                processRecordWithFeature(record, tenantIdToFeatureMap.get(recordTenantId), sharesToCreate);
            } else if (recordTenantId != null) {

                addPublicGroupBlankError(record, recordTenantId);

            }
        }
        
        return sharesToCreate;
    }

    /**
     * @description Processes a single SObject record with its Feature configuration
     * @param record The SObject record to process
     * @param feature The Feature record containing public group configuration
     * @param sharesToCreate List to add created sharing records to
     */
    @TestVisible
    private static void processRecordWithFeature(
        SObject record,
        Feature__c feature,
        List<SObject> sharesToCreate
    ) {
        if (String.isNotBlank(feature.PublicGroupID__c)) {
            // Create sharing record for this SObject
            List<SObject> singleRecordList = new List<SObject>{ record };
            List<SObject> shares = createEditSharingRecords(
                singleRecordList, 
                Id.valueOf(feature.PublicGroupID__c)
            );
            sharesToCreate.addAll(shares);
            
            Nebula.Logger.debug('Created sharing record for SObject with public group: ' + feature.PublicGroupID__c)
                .addTag('Sharing Created')
                .addTag('SObject Group Sharing');
        } else {
            // Add error for blank public group ID
            addPublicGroupBlankError(record, (Id)record.get('TenantID__c'));
        }
    }

    /**
     * @description Adds error to record when public group ID is blank
     * @param record The SObject record to add error to
     * @param tenantId The tenant ID for error message
     */
    @TestVisible
    private static void addPublicGroupBlankError(SObject record, Id tenantId) {
        String errorMsg = 'No public group found for Tenant Id: ' + tenantId;
        Nebula.Logger.error(errorMsg)
            .addTag('Public Group Validation')
            .addTag('SObject Group Sharing');
        record.addError(errorMsg);
        
    }

    /**
    * @description Assigns owners to all records based on tenant mapping
    * @param records List of records to assign owners to
    * @param tenantRecordMap Map of tenant IDs to tenant records
    * @param tenantExternalIdToOwnerUserMap Map of tenant external IDs to owner users
    * @param contextInfo Context user's tenant information for fallback
    */
    @TestVisible
    private static void assignOwnersToRecords(
        List<SObject> records,
        Map<Id, Tenant__c> tenantRecordMap,
        Id orgLevelRecordOwner
    ) {
        
        for(SObject record : records){

            Id recordTenantId = (Id)record.get('TenantID__c');
            
            if(recordTenantId != null && tenantRecordMap != null &&tenantRecordMap.containsKey(recordTenantId)){

                record.put('OwnerId', orgLevelRecordOwner);
                Nebula.Logger.debug('Assigned owner ' + orgLevelRecordOwner + ' for tenant ' + recordTenantId)
                    .addTag('Owner Assigned')
                    .addTag('Tenant Record Assignment');

            } else if(recordTenantId == null || tenantRecordMap == null ){

                String errorMsg = 'Tenant is required. Please set a Tenant ID before saving this record.';
                Nebula.Logger.error(errorMsg)
                    .addTag('Tenant ID Not Found ' + recordTenantId)
                    .addTag('Tenant Owner Assignment');
                record.addError(errorMsg);

            }
        }
    }
    
    /**
    * @description Gets the org-level record owner user (single owner for all tenants)
    * This replaces the previous tenant-specific owner logic with org-level ownership
    * @return User Org-level owner user record
    * return null when no owner user found
    */
    @TestVisible
    private static User getOrgLevelRecordOwner() {
        List<User> ownerUsers = [
            SELECT Id, LastName, ExternalId__c, TenantID__c 
            FROM User 
            WHERE ExternalId__c = :ORG_OWNER_EXTERNAL_ID
            AND LastName = 'RecordOwner'
            AND TenantID__c = null
            AND IsActive = true
            WITH SYSTEM_MODE 
            LIMIT 1
        ];

        if(ownerUsers.isEmpty() ){
            String errorMsg = 'No org-level Record Owner User found with ExternalId__c "DefaultOrgRecordOwner"';
            Nebula.Logger.error(errorMsg)
                .addTag('Owner User Fetching')
                .addTag('Org Owner User Not Found');
            return null;
        }
                            
        return ownerUsers[0];
    }

    /**
    * @description Fetches a Tenant record using SOQL query based on the provided tenant external ID
    * @param tenantExtId The external tenant ID to search for
    * @return Id The Salesforce ID of the Tenant record, or null if not found
    */
    @TestVisible
    private static Id getTenantRecordSFId(String tenantExtId) {
        // Input validation
        if (String.isBlank(tenantExtId)) {
            String errorMsg = 'Tenant external ID cannot be blank. Please provide a valid tenant external ID.';
            Nebula.Logger.warn(errorMsg);
            Nebula.Logger.error(errorMsg)
                    .addTag('Tenant Record SF ID Fetching')
                    .addTag('Tenant Record Not Found');
            return null;
        }
    
        try {
            List<Tenant__c> tenantRecords = [
                SELECT Id, TenantID__c 
                FROM Tenant__c 
                WHERE TenantID__c = :tenantExtId 
                WITH SYSTEM_MODE 
                LIMIT 1
            ];

            if(tenantRecords.isEmpty()){
                String errorMsg = 'No Tenant record found with TenantID__c: "' + tenantExtId + '"';
                Nebula.Logger.error(errorMsg)
                    .addTag('Tenant Record SF ID Fetching')
                    .addTag('Tenant Record Not Found');
                return null;
            }

            Tenant__c tenantRecord = tenantRecords[0];
            Nebula.Logger.info('Successfully found Tenant record with ID: ' + tenantRecord.Id + ' for TenantID__c: ' + tenantExtId);
            return tenantRecord.Id;
        } catch (Exception e) {
            Nebula.Logger.error('Error in getTenantRecordSFId: ' + e.getMessage());
            return null;
        }
    }

    /**
    * @description Fetches Tenant records using SOQL query based on the provided list of tenant IDs
    * @param tenantIds List of tenant IDs (Salesforce record IDs) to search for
    * @return Map<Id, Tenant__c> Map of Tenant record IDs to Tenant records
    */
    @TestVisible
    private static Map<Id, Tenant__c> getTenantRecordsById(Set<Id> tenantIds) {
        // Input validation
        if (tenantIds == null || tenantIds.isEmpty()) {
            Nebula.Logger.warn('Tenant IDs list is null or empty. Returning empty map.');
            return new Map<Id, Tenant__c>();
        }
        try {
            // Directly assign SOQL result to Map<Id, Tenant__c>
            Map<Id, Tenant__c> tenantMap = new Map<Id, Tenant__c>([
                SELECT Id, TenantID__c, Name
                FROM Tenant__c 
                WHERE Id IN :tenantIds 
                WITH SYSTEM_MODE
            ]);
            Nebula.Logger.info('Successfully fetched ' + tenantMap.size() + ' Tenant records out of ' + tenantIds.size() + ' requested IDs');
            return tenantMap;
        } catch (Exception e) {
            Nebula.Logger.error('Error in getTenantRecordSFId (List overload): ' + e.getMessage());
            return new Map<Id, Tenant__c>();
        }
    }

    /**
     * @description Sets the appropriate access level fields based on the SObject type
     * @param share The sharing record to set access levels on
     * @param objectType The type of SObject being shared
     * @param accessLevel The access level to grant
     */
    private static void setAccessLevels(SObject share, String objectType, String accessLevel) {
        switch on objectType {
            when 'Account' {
                share.put('AccountAccessLevel', accessLevel);
                share.put('OpportunityAccessLevel', NONE_ACCESS_LEVEL); // Required for AccountShare
            }
            when 'Opportunity' {
                share.put('OpportunityAccessLevel', accessLevel);
            }
            when else {
                // For custom objects or other standard objects, try to set a generic access level
                try {
                    share.put('AccessLevel', accessLevel);
                } catch (Exception e) {
                    Nebula.Logger.warn('Could not set access level for object type: ' + objectType + '. Error: ' + e.getMessage());
                }
            }
        }
    }

    /**
     * @description Retrieves tenantId and publicGroupId from cache, querying and caching missing values as needed.
     * Only caches data when both values are available due to TenantSharingCacheWrapper validation requirements.
     * @param userId The user ID to query
     * @return Map containing 'tenantId' and 'publicGroupId' keys (may be null if not available)
     */
    @TestVisible
    private static Map<String, String> getTenantAndPublicGroupFromCache(String userId) {
        Map<String, String> result = initializeResultMap();
        if (userId == null) {
            Nebula.Logger.warn('User ID is null');
            return result;
        }

        TenantSharingCacheWrapper cachedWrapper = getCachedWrapper(sessionCacheKey, userId);
        String tenantId = extractTenantIdFromWrapper(cachedWrapper);
        String publicGroupId = extractPublicGroupIdFromWrapper(cachedWrapper);
        Id tenantRecordSFId = extractTenantRecordSFIdFromWrapper(cachedWrapper);

        boolean needsUpdate = false;
        
        // Update missing tenantId
        if (tenantId == null) {

            User currentUser = getCurrentUserWithTenantId();
            if(currentUser == null || String.isBlank(currentUser.TenantID__c)){
                String errorMsg = 'Context user does not have Tenant Id set. Please set the Tenant Id on the Context user.';
                throw new TenantNotFoundException(errorMsg);
            }
            tenantId = currentUser.TenantID__c; 
            needsUpdate = true;
            
        }
        
        // Update missing publicGroupId
        if (publicGroupId == null && tenantId != null) {
            publicGroupId = queryPublicGroupIdForTenant(tenantId);
            needsUpdate = true;
        }

        try {
            // Update cache if needed
            if (needsUpdate && tenantId != null && publicGroupId != null) {
                updateCacheWithNewData(sessionCacheKey, tenantId, publicGroupId, userId, tenantRecordSFId);
            }
            return buildResultMap(tenantId, publicGroupId);
        } catch (Exception e) {
            Nebula.Logger.error('Error getting tenant and public group from cache: ' + e.getMessage(), 'AccountServiceLayer', e);
            return result;
        }
    }

    /**
     * @description Initializes the result map with default null values
     * @return Map with 'tenantId' and 'publicGroupId' keys set to null
     */
    private static Map<String, String> initializeResultMap() {
        Map<String, String> result = new Map<String, String>();
        result.put('tenantId', null);
        result.put('publicGroupId', null);
        return result;
    }

    /**
     * @description Builds the final result map with the retrieved values
     * @param tenantId The tenant ID to include in result
     * @param publicGroupId The public group ID to include in result
     * @return Map containing the final values
     */
    private static Map<String, String> buildResultMap(String tenantId, String publicGroupId) {
        Map<String, String> result = new Map<String, String>();
        result.put('tenantId', tenantId);
        result.put('publicGroupId', publicGroupId);
        return result;
    }

     /**
    * @description Collects all unique tenant IDs from the provided records
    * @param records List of SObject records to extract tenant IDs from
    * @return Set<Id> Set of unique tenant IDs
    */
    @TestVisible
    private static Set<Id> collectTenantIdsFromRecords(List<SObject> records) {
        // Add null/empty input validation
        if (records == null || records.isEmpty()) {
            return new Set<Id>();
        }
    
        Set<Id> tenantIdsFromRecords = new Set<Id>();
        try {
            for (SObject record : records) {
                Id tenantId = (Id) record.get('TenantID__c');
                if (tenantId != null) {
                    tenantIdsFromRecords.add(tenantId); // Remove redundant contains check
                }
            }
        } catch (Exception e) {
            Nebula.Logger.error('Error collecting tenant IDs from records: ' + e.getMessage())
                .addTag('Exception')
                .addTag('Tenant ID Collection');
        }
        return tenantIdsFromRecords;
    }

    /**
     * @description Extracts tenant ID from the cached wrapper
     * @param cachedWrapper The cached wrapper to extract from
     * @return The tenant ID or null if wrapper is null
     */
    private static String extractTenantIdFromWrapper(TenantSharingCacheWrapper cachedWrapper) {
        return cachedWrapper != null ? cachedWrapper.getTenantId() : null;
    }

    /**
     * @description Extracts public group ID from the cached wrapper
     * @param cachedWrapper The cached wrapper to extract from
     * @return The public group ID or null if wrapper is null
     */
    private static String extractPublicGroupIdFromWrapper(TenantSharingCacheWrapper cachedWrapper) {
        return cachedWrapper != null ? String.valueOf(cachedWrapper.getDefaultPublicGroupId()) : null;
    }

     /**
     * @description Updates the cache with new data if both tenantId and publicGroupId are available
     * @param cacheKey The cache key to update
     * @param tenantId The tenant ID to cache
     * @param publicGroupId The public group ID to cache
     * @param userId The user ID for logging purposes
     */
    private static void updateCacheWithNewData(String cacheKey, String tenantId, String publicGroupId, String userId, Id tenantRecordSFId) {
        try {
            // Only cache if we have both required values (TenantSharingCacheWrapper validation requirement)
            if (String.isBlank(tenantId) || String.isBlank(publicGroupId)) {
                Nebula.Logger.warn('Cannot cache partial data - both tenantId and publicGroupId required for user');
                return;
            }
            Id groupIdUpdate = Id.valueOf(publicGroupId);

            TenantSharingCacheWrapper updatedWrapper = new TenantSharingCacheWrapper(tenantId, groupIdUpdate, tenantRecordSFId); 
            CacheManager.getSessionCache().put(cacheKey, updatedWrapper);
            Nebula.Logger.info('Updated session cache with tenant sharing data for user: ' + userId);
        } catch (IllegalArgumentException e) {
            Nebula.Logger.error('Validation error creating TenantSharingCacheWrapper:' + e.getMessage(), 'RecordSharingUtility', e);
        } catch (Exception e) {
            Nebula.Logger.error('Error updating cache with new data: ' + e.getMessage(), 'RecordSharingUtility', e);
        }
    }

    /**
     * @description Registers sharing records with Unit of Work for later insertion
     * @param shares List of sharing records to register
     */
    @TestVisible
    private static void registerSharingRecordsWithUoW(List<SObject> shares) {
        if (shares == null || shares.isEmpty()) {
            return;
        }
        try {
            // Use Unit of Work for system mode operations
            UnitOfWork uow = UnitOfWorkManager.getUnitOfWork(AccessLevel.SYSTEM_MODE);
            
            for (SObject share : shares) {
                uow.registerClean(share);
            }
            // Note: In trigger context, we don't call commitWork() here
            // The MetadataTriggerHandler will call UnitOfWorkManager.commitWork() 
            // after all trigger handlers complete.
            Nebula.Logger.info('Registered ' + shares.size() + ' AccountShare records with Unit of Work');
        } catch (Exception e) {
            // Check if it's a duplicate value error (idempotent handling)
            if (e.getMessage().contains('DUPLICATE_VALUE')) {
                Nebula.Logger.warn('Duplicate sharing records detected, skipping insertion: ' + e.getMessage(), 'RecordSharingUtility');
            } else {
                Nebula.Logger.error('Error inserting sharing records: ' + e.getMessage(), 'RecordSharingUtility', e);
            }
        }
    }

    /**
     * @description Gets the parent field for the share object
     * @param objectType The type of SObject being shared
     * @return The parent field for the share object
     */
    @TestVisible
    private static String getShareObjectParentField(String objectType) {
        switch on objectType {
            when 'Account', 'Opportunity'{
                return objectType + 'Id';
            }
            when else {
                return  'ParentId';
            }
        }
    }

    /**
     * @description Creates sharing records for any SObject type with specified access level
     * @param records List of SObject records to share
     * @param publicGroupId The public group ID to share with
     * @param accessLevel The access level to grant (Edit, Read, None)
     * @return List of SObject sharing records ready for insertion
     */
    @TestVisible
    private static List<SObject> createSharingRecords(List<SObject> records, Id publicGroupId, String accessLevel) {
        List<SObject> shares = new List<SObject>();
        
        if (records == null || records.isEmpty() || publicGroupId == null) {
            Nebula.Logger.warn('Invalid input parameters for createSharingRecords');
            return shares;
        }
        
        String objectType = records[0].getSObjectType().getDescribe().getName();
        String shareObjectType = objectType + 'Share';
        
        // Move schema operations outside the loop for better performance
        Schema.SObjectType shareSObjectType = Schema.getGlobalDescribe().get(shareObjectType);
        if (shareSObjectType == null) {
            Nebula.Logger.warn('Share object type not found: ' + shareObjectType);
            return shares;
        }
        
        Nebula.Logger.info('Creating ' + records.size() + ' ' + shareObjectType + ' records for group: ' + publicGroupId);
        
        for (SObject record : records) {
            SObject share = shareSObjectType.newSObject();
            
            // Set the parent record ID field (e.g., AccountId, ContactId, etc.)
            share.put(getShareObjectParentField(objectType), record.Id);
            
            // Set common fields
            share.put('UserOrGroupId', publicGroupId);
            share.put('RowCause', 'Manual');
            
            // Set access level based on object type
            setAccessLevels(share, objectType, accessLevel);
            shares.add(share);
        }

        Nebula.Logger.info('Created ' + shares.size() + ' ' + shareObjectType + ' records for group: ' + publicGroupId);
        return shares;
    }

    /**
    * @description Queries tenant sharing data from database and caches it
    * @param cacheKey The cache key to use for storing the data
    * @return TenantSharingCacheWrapper Record containing tenant ID and record owner user ID
    * @throws TenantNotFoundException when user has no tenant ID or no owner user found
    */
    @TestVisible
    private static TenantSharingCacheWrapper queryAndCacheTenantSharingData(String cacheKey) {
        // Query current user's tenant ID
        User currentUser = getCurrentUserWithTenantId();

        if(currentUser == null || String.isBlank(currentUser.TenantID__c)){
            String errorMsg = 'Context user does not have Tenant Id set. Please set the Tenant Id on the Context user.';
            throw new TenantNotFoundException(errorMsg);
        }

        // Query tenant record
        Id tenantRecordSFId = getTenantRecordSFId(currentUser.TenantID__c);
        if(tenantRecordSFId == null){
            String errorMsg = 'No Tenant record found with TenantID__c: "' + currentUser.TenantID__c + '"';
            throw new TenantNotFoundException(errorMsg);
        }
    
        TenantSharingCacheWrapper tenantSharingCacheRecord = new TenantSharingCacheWrapper(currentUser.TenantID__c, tenantRecordSFId);
   
        CacheManager.getSessionCache().put(cacheKey, tenantSharingCacheRecord);
        Nebula.Logger.info('Stored tenant sharing cache in session cache for key: ' + cacheKey);
        return tenantSharingCacheRecord;
    }

    /**
    * @description Creates sharing records with default Edit access level for any SObject type
    * @param records List of SObject records to share
    * @param publicGroupId The public group ID to share with
    * @return List of SObject sharing records ready for insertion
    */
    @TestVisible
    private static List<SObject> createEditSharingRecords(List<SObject> records, Id publicGroupId) {
        return createSharingRecords(records, publicGroupId, EDIT_ACCESS_LEVEL);
    }

    /**
    * @description Extracts tenant record SF ID from the cached wrapper
    * @param cachedWrapper The cached wrapper to extract from
    * @return The tenant record SF ID or null if wrapper is null
    */
    @TestVisible
    private static Id extractTenantRecordSFIdFromWrapper(TenantSharingCacheWrapper cachedWrapper) {
        return cachedWrapper != null ? cachedWrapper.getTenantRecordSFId() : null;
    }


    /**
     * @description Queries public group ID for a tenant from the Feature__c object
     * @param tenantId The tenant ID to query
     * @return The PublicGroupID__c value
     */
    @TestVisible
    private static String queryPublicGroupIdForTenant(String tenantId) {
        List<Feature__c> features = new List<Feature__c>();
        if(tenantId != null){
            features = [
                SELECT PublicGroupID__c
                FROM Feature__c 
                WHERE FeatureAPIName__c = :PUBLIC_GROUP_FEATURE_API_NAME
                AND TenantID__r.TenantID__c = :tenantId
                AND IsPublicGroupFeature__c = true
                AND IsTemplate__c = false
                WITH SYSTEM_MODE
                LIMIT 1 
            ];

            if ((features == null || features.isEmpty()) ||  (!features.isEmpty() && String.isBlank(features[0].PublicGroupID__c) && features[0].PublicGroupID__c == null )) {
                String errorMsg = 'No Public Group ID found for Tenant ID: ' + tenantId;
                Nebula.Logger.error(errorMsg)
                    .addTag('Public Group ID Fetching')
                    .addTag('Public Group ID Not Found');
                throw new TenantNotFoundException(errorMsg);
            }
        }
        return features.isEmpty() ? null : features[0].PublicGroupID__c;
    }

    /**
     * @description Gets the org-level record owner user from platform cache, querying database only if not cached
     * Implements lazy loading pattern: checks cache first, then queries and caches if needed
     * @param cacheKey The cache key to use for storing/retrieving the record owner
     * @return User The org-level record owner user
     * @throws TenantNotFoundException when no org-level record owner user is found
     */
    @TestVisible
    private static Id getOrgLevelRecordOwnerWithCache() {

        Id orgLevelRecordOwner = null;

        try {

            // SECURITY: Obfuscated cache key prefix prevents unauthorized cache access and enumeration attacks
            String platformCacheKey = 'syse7b8a5f4c2d9a1b3entityref001' + UserInfo.getOrganizationId().right(8);

            // Step 1: Check platform cache first
            if (CacheManager.getOrganizationCache().contains(platformCacheKey)) {

                orgLevelRecordOwner = (Id) CacheManager.getOrganizationCache().get(platformCacheKey);
                
                // Validate cached data before returning
                if (orgLevelRecordOwner != null ) {
                    Nebula.Logger.info('Retrieved org-level record owner from platform cache with key: ' + platformCacheKey)
                        .addTag('Cache Hit')
                        .addTag('Org Level Owner Cache');
                    return orgLevelRecordOwner;
                }

            } else {
                Nebula.Logger.info('Org-level record owner not found in platform cache, querying database')
                    .addTag('Cache Miss')
                    .addTag('Org Level Owner Cache');
            }

            // Step 2: Cache miss or invalid data - query from Salesforce database
            User orgLevelRecordOwnerUser = getOrgLevelRecordOwner();
            orgLevelRecordOwner = orgLevelRecordOwnerUser.Id;

            // Step 3: Cache the queried user for subsequent access
            CacheManager.getOrganizationCache().put(platformCacheKey, orgLevelRecordOwner);
            
            Nebula.Logger.info('Queried and cached org-level record owner with key: ' + platformCacheKey)
                .addTag('Database Query')
                .addTag('Org Level Owner Cache');
            
            return orgLevelRecordOwner;
            
        } catch (Exception e) {
            String errorMsg = 'Error getting org-level record owner with cache: ' + e.getMessage();
            Nebula.Logger.error(errorMsg)
                .addTag('Exception')
                .addTag('Org Level Owner Cache');
            return orgLevelRecordOwner;
        }
    }

    /**
     * @description Adds an error message to all records in the provided list
     * @param errorMsg The error message to add to each record
     * @param records List of SObject records to add the error message to
     */
    @TestVisible
    private static void addErrorToRecords(String errorMsg, List<SObject> records) {
        if (records == null || records.isEmpty()) {
            return;
        }

        Nebula.Logger.error('Add Error Message to Records: ' + errorMsg + ' for ' + records.size() + ' records')
            .addTag('Error Assignment')
            .addTag('Tenant Assignment');
        
        for (SObject record : records) {
            record.addError(errorMsg);
        }

    }
}