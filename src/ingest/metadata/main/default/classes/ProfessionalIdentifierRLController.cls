/**
 * @description Controller for Professional Identifiers Related List LWC. Retrieves Professional Identifiers for Healthcare Providers with tenant isolation.
 * 
 * Security Model:
 * - Class uses 'with sharing' to enforce record-level security
 * - Queries use SYSTEM_MODE to bypass FLS/CRUD checks, allowing all users within a tenant to view identifiers
 * - Tenant isolation is enforced through explicit TenantID__c filtering in all queries
 * - Lightning Page visibility is controlled by ManageUsersandAccess custom permission
 * 
 * Note: When using Status__c field in LWC, namespace injection is required for packaged components.
 * 
 * @see .cursor/cci-namespace-injection.md for namespace injection details
 */
@namespaceAccessible
public with sharing class ProfessionalIdentifierRLController {
    
    // Constants
    private static final String PROFESSIONAL_IDENTIFIER_CLASSIFICATION = 'Professional Identifier';
    private static final String IDENTIFIER_CONFIG_TYPE = 'Mapping';
    private static final String PRACTITIONER_RECORD_TYPE = 'Practitioner';
    
    /**
     * @description Wrapper class to structure and format Professional Identifier data for LWC display.
     */
    @namespaceAccessible
    public class ProfessionalIdentifierWrapper {
        @AuraEnabled public String identifierId { get; set; }
        @AuraEnabled public String identifierType { get; set; }
        @AuraEnabled public String identifierValue { get; set; }
        @AuraEnabled public String status { get; set; }
        
        /**
         * @description Constructor to build wrapper from Identifier and IdType data
         * 
         * @param identifier The Identifier record
         * @param idTypeName Name of the Identifier Type from CodeSet
         */
        public ProfessionalIdentifierWrapper(Identifier identifier, String idTypeName) {
            this.identifierId = identifier.Id;
            this.identifierType = idTypeName != null ? idTypeName : '';
            this.identifierValue = identifier.IdValue != null ? identifier.IdValue : '';
            this.status = identifier.Status__c != null ? identifier.Status__c : '';
        }
    }
    
    /**
     * @description Retrieves formatted Professional Identifier wrapper objects for Healthcare Provider linked to an Account, filtered by tenant.
     * 
     * Note: Records are returned unsorted. Client-side sorting is handled by the LWC datatable component.
     * Note: Null/blank Account ID check is performed in LWC before calling this method.
     * 
     * @param accountId Account record ID to retrieve identifiers for
     * @return List<ProfessionalIdentifierWrapper> Professional Identifiers
     * @throws AuraHandledException for invalid inputs or query errors
     */
    @AuraEnabled
    public static List<ProfessionalIdentifierWrapper> getIdentifierRecords(Id accountId) {
        try {
            String tenantId = getTenantIdFromAccount(accountId);
            List<HealthcareProvider> providers = getHealthcareProviders(accountId, tenantId);
            
            if (providers.isEmpty()) {
                Nebula.Logger.saveLog();
                return new List<ProfessionalIdentifierWrapper>();
            }
            
            Map<Id, String> idTypeMap = getIdentifierTypeMapping();
            
            if (idTypeMap.isEmpty()) {
                Nebula.Logger.saveLog();
                return new List<ProfessionalIdentifierWrapper>();
            }
            
            List<Identifier> identifiers = getIdentifiers(providers, idTypeMap.keySet(), tenantId);
            
            List<ProfessionalIdentifierWrapper> results = buildWrapperList(identifiers, idTypeMap, accountId);
            Nebula.Logger.saveLog();
            return results;
            
        } catch (Exception e) {
            handleException(e, accountId);
            throw new AuraHandledException('Unable to retrieve Professional Identifiers: ' + e.getMessage());
        }
    }
    
    /**
     * @description Retrieves TenantId from Account record
     * 
     * @param accountId Account record ID
     * @return String Tenant ID value
     * @throws AuraHandledException if Account doesn't have TenantID
     */
    @TestVisible
    private static String getTenantIdFromAccount(Id accountId) {
        // Check if user has read access to the specific Account record
        Id userId = UserInfo.getUserId();
        // UserRecordAccess is a system object used to check permissions - requires SYSTEM_MODE to query
        List<UserRecordAccess> recordAccess = [
            SELECT RecordId, HasReadAccess 
            FROM UserRecordAccess 
            WHERE RecordId = :accountId 
            AND UserId = :userId
            WITH SYSTEM_MODE
            LIMIT 1
        ];
        
        if (recordAccess.isEmpty() || !recordAccess[0].HasReadAccess) {
            String errorMessage = 'Insufficient permissions to access this Account record';
            Nebula.Logger.error(errorMessage)
                .addTag('ProfessionalIdentifiers')
                .addTag('Security Check')
                .addTag('Insufficient Access');
            Nebula.Logger.saveLog();
            throw new AuraHandledException(errorMessage);
        }
        
        List<Account> accounts = [
            SELECT Id, TenantID__c, TenantID__r.TenantID__c 
            FROM Account 
            WHERE Id = :accountId
            WITH SYSTEM_MODE
            LIMIT 1
        ];
        
        if (accounts.isEmpty() || String.isBlank(accounts[0].TenantID__c) || String.isBlank(accounts[0].TenantID__r.TenantID__c)) {
            String errorMessage = 'Account does not have Tenant ID set. AccountId: ' + accountId;
            Nebula.Logger.warn(errorMessage)
                .addTag('ProfessionalIdentifiers')
                .addTag('Tenant Validation');
            Nebula.Logger.saveLog();
            throw new AuraHandledException(errorMessage);
        }
        
        Nebula.Logger.info('Retrieved Tenant ID for Account: ' + accountId)
            .addTag('ProfessionalIdentifiers')
            .addTag('Tenant Retrieval');
        
        return accounts[0].TenantID__r.TenantID__c;
    }
    
    /**
     * @description Retrieves HealthcareProvider records for the given Account and Tenant
     * 
     * @param accountId Account record ID
     * @param tenantId Tenant ID value
     * @return List<HealthcareProvider> Healthcare Providers with Practitioner RecordType
     */
    @TestVisible
    private static List<HealthcareProvider> getHealthcareProviders(Id accountId, String tenantId) {
        Id practitionerRecordTypeId = Schema.SObjectType.HealthcareProvider
            .getRecordTypeInfosByDeveloperName()
            .get(PRACTITIONER_RECORD_TYPE)
            .getRecordTypeId();
        
        List<HealthcareProvider> providers = [
            SELECT Id
            FROM HealthcareProvider 
            WHERE TenantId__r.TenantID__c = :tenantId
            AND AccountId = :accountId 
            AND RecordTypeId = :practitionerRecordTypeId
            WITH SYSTEM_MODE
        ];
        
        Nebula.Logger.info('Found ' + providers.size() + ' Healthcare Provider(s)' + accountId + ', Tenant: ' + tenantId)
            .addTag('ProfessionalIdentifiers')
            .addTag('Query Results');
        return providers;
    }
    
    /**
     * @description Builds mapping of CodeSetBundle IDs to IdentifierConfiguration Names for Professional Identifier types.
     * Uses the short, user-friendly names from IdentifierConfiguration (e.g., "HPI-I", "AHPRA")
     * instead of the long CodeSetBundle names.
     * 
     * @return Map<Id, String> Map of CodeSetBundle ID to IdentifierConfiguration Name
     */
    @TestVisible
    private static Map<Id, String> getIdentifierTypeMapping() {
        List<IdentifierConfiguration__c> configs = [
            SELECT Name, IdTypeCode__c
            FROM IdentifierConfiguration__c 
            WHERE IdentifierConfigType__c = :IDENTIFIER_CONFIG_TYPE
            AND Active__c = true 
            AND Classification__c = :PROFESSIONAL_IDENTIFIER_CLASSIFICATION
            WITH SYSTEM_MODE
        ];
        
        if (configs.isEmpty()) {
            Nebula.Logger.info('No active Identifier Configurations found for Professional Identifiers')
                .addTag('ProfessionalIdentifiers')
                .addTag('No Config');
            return new Map<Id, String>();
        }
        
        return buildIdentifierTypeMap(configs);
    }
    
    /**
     * @description Builds mapping of CodeSetBundle IDs to IdentifierConfiguration Names.
     * This uses the short, user-friendly names from IdentifierConfiguration (e.g., "HPI-I number", "AHPRA number")
     * rather than the long CodeSetBundle names. Appends " number" suffix to each name.
     * 
     * @param configs List of IdentifierConfiguration records
     * @return Map<Id, String> Map of CodeSetBundle ID to IdentifierConfiguration Name with " number" suffix
     */
    @TestVisible
    private static Map<Id, String> buildIdentifierTypeMap(List<IdentifierConfiguration__c> configs) {
        Map<Id, String> idTypeMap = new Map<Id, String>();
        
        for (IdentifierConfiguration__c config : configs) {
            if (config.IdTypeCode__c != null && String.isNotBlank(config.Name)) {
                idTypeMap.put((Id)config.IdTypeCode__c, config.Name + ' number');
            }
        }
        
        Nebula.Logger.debug('Built mapping for ' + idTypeMap.size() + ' Identifier Types')
            .addTag('ProfessionalIdentifiers')
            .addTag('Query Progress');
        
        return idTypeMap;
    }
    
    /**
     * @description Retrieves Identifier records for Healthcare Providers with specified IdTypes
     * 
     * @param providers List of HealthcareProvider records
     * @param idTypeIds Set of CodeSetBundle IDs (IdTypes)
     * @param tenantId Tenant ID for filtering
     * @return List<Identifier> Identifier records
     */
    @TestVisible
    private static List<Identifier> getIdentifiers(
        List<HealthcareProvider> providers, 
        Set<Id> idTypeIds, 
        String tenantId
    ) {
        List<Identifier> identifiers = [
            SELECT Id, IdValue, IdTypeId, Status__c
            FROM Identifier 
            WHERE ParentRecordId IN :providers
            AND IdTypeId IN :idTypeIds
            AND TenantID__r.TenantID__c = :tenantId
            WITH SYSTEM_MODE
        ];
        
        Nebula.Logger.info('Retrieved ' + identifiers.size() + ' Professional Identifier records')
            .addTag('ProfessionalIdentifiers')
            .addTag('Query Progress');
        
        return identifiers;
    }
    
    /**
     * @description Builds list of ProfessionalIdentifierWrapper objects from Identifier records
     * 
     * @param identifiers List of Identifier records
     * @param idTypeMap Map of CodeSetBundle ID to Name
     * @param accountId Account ID for logging
     * @return List<ProfessionalIdentifierWrapper> Wrapper objects ready for LWC
     */
    @TestVisible
    private static List<ProfessionalIdentifierWrapper> buildWrapperList(
        List<Identifier> identifiers, 
        Map<Id, String> idTypeMap,
        Id accountId
    ) {
        List<ProfessionalIdentifierWrapper> wrapperList = new List<ProfessionalIdentifierWrapper>();
        
        for (Identifier identifier : identifiers) {
            String idTypeName = idTypeMap.get(identifier.IdTypeId);
            wrapperList.add(new ProfessionalIdentifierWrapper(identifier, idTypeName));
        }
        
        Nebula.Logger.info('Returning ' + wrapperList.size() + ' Professional Identifier wrapper records for Account: ' + accountId)
            .addTag('ProfessionalIdentifiers')
            .addTag('Query Success');
        
        return wrapperList;
    }
    
    /**
     * @description Handles exceptions and logs error details
     * 
     * @param e Exception to handle
     * @param accountId Account ID for logging context
     */
    @TestVisible
    private static void handleException(Exception e, Id accountId) {
        Nebula.Logger.error('Error retrieving Professional Identifiers for Account: ' + accountId + '. Error: ' + e.getMessage(), e)
            .addTag('ProfessionalIdentifiers')
            .addTag('Error')
            .setExceptionDetails(e);
        Nebula.Logger.saveLog();
    }
}