/**
 * @description Controller for Medicare Provider Numbers Related List LWC. Retrieves Medicare Provider Number identifiers for Healthcare Practitioner Facilities with tenant isolation.
 * 
 * Note: Uses SYSTEM_MODE for queries to ensure proper tenant isolation across all records.
 * When using Status__c field in LWC, namespace injection is required for packaged components.
 * 
 * @see .cursor/cci-namespace-injection.md for namespace injection details
 */
@namespaceAccessible
public with sharing class MedicareProviderNumbersRLController {
    
    // Constants
    private static final String MEDICARE_PROVIDER_NUMBER_TYPE = 'AU Medicare Provider Number';
    
    /**
     * @description Wrapper class to structure and format Medicare Provider Number data for LWC display.
     */
    @namespaceAccessible
    public class MedicareProviderNumberWrapper {
        @AuraEnabled public String identifierId { get; set; }
        @AuraEnabled public String identifierValue { get; set; }
        @AuraEnabled public String practiceName { get; set; }
        @AuraEnabled public String effectiveDate { get; set; }
        @AuraEnabled public String status { get; set; }
        
        /**
         * @description Constructor to build wrapper from Identifier and HealthcareFacility data
         * 
         * @param identifier The Identifier record
         * @param facilityName Name of the Healthcare Facility from HPF lookup
         */
        public MedicareProviderNumberWrapper(Identifier identifier, String facilityName) {
            this.identifierId = identifier.Id;
            this.identifierValue = identifier.IdValue;
            this.practiceName = facilityName != null ? facilityName : '';
            
            // Format date inline: DD MMM YYYY (e.g., "04 Jun 2025")
            if (identifier.EffectiveDate != null) {
                Datetime dt = Datetime.newInstance(
                    identifier.EffectiveDate.year(), 
                    identifier.EffectiveDate.month(), 
                    identifier.EffectiveDate.day()
                );
                this.effectiveDate = dt.format('dd MMM yyyy');
            } else {
                this.effectiveDate = '';
            }
            
            this.status = identifier.Status__c != null ? identifier.Status__c : '';
        }
    }
    
    /**
     * @description Retrieves formatted Medicare Provider Number wrapper objects for active Healthcare Practitioner Facilities linked to an Account, filtered by current user's tenant.
     * 
     * Note: Records are returned unsorted. Client-side sorting is handled by the LWC datatable component.
     * 
     * @param accountId Account record ID to retrieve identifiers for
     * @return List<MedicareProviderNumberWrapper> Medicare Provider Numbers
     * @throws AuraHandledException for invalid inputs or query errors
     */
    @AuraEnabled
    public static List<MedicareProviderNumberWrapper> getIdentifierRecords(Id accountId) {
        try {
            // Validate input
            if (accountId == null || String.isBlank(accountId)) {
                Nebula.Logger.warn('Account ID is null in getIdentifierRecords')
                    .addTag('MedicareProviderNumbers')
                    .addTag('Validation Error');
                Nebula.Logger.saveLog();
                return new List<MedicareProviderNumberWrapper>();
            }
            
            // Validate accountId is an Account ID
            String accountIdStr = String.valueOf(accountId);
            if (!accountIdStr.startsWith('001')) {
                throw new IllegalArgumentException('Invalid Account ID provided: ' + accountId);
            }
            
            // Get current user's tenant ID
            User currentUser = [
                SELECT Id, TenantID__c 
                FROM User 
                WHERE Id = :UserInfo.getUserId()
                WITH SYSTEM_MODE
                LIMIT 1
            ];
            
            if (currentUser == null || String.isBlank(currentUser.TenantID__c)) {
                Nebula.Logger.warn('Current user does not have Tenant ID set. UserId: ' + UserInfo.getUserId())
                    .addTag('MedicareProviderNumbers')
                    .addTag('Tenant Validation');
                Nebula.Logger.saveLog();
                return new List<MedicareProviderNumberWrapper>();
            }
            
            String userTenantId = currentUser.TenantID__c;
            
            Nebula.Logger.info('Querying Medicare Provider Numbers for Account: ' + accountId + ', Tenant: ' + userTenantId)
                .addTag('MedicareProviderNumbers')
                .addTag('Query Start');
            
            // Step 1: Query Healthcare Practitioner Facilities with HealthcareFacility lookup
            List<HealthcarePractitionerFacility> hpfList = [
                SELECT Id, HealthcareFacilityId, HealthcareFacility.Name
                FROM HealthcarePractitionerFacility 
                WHERE TenantId__r.TenantID__c = :userTenantId
                AND AccountId = :accountId 
                AND IsActive = true
                WITH SYSTEM_MODE
            ];
            
            if (hpfList.isEmpty()) {
                Nebula.Logger.info('No active Healthcare Practitioner Facilities found for Account: ' + accountId + ', Tenant: ' + userTenantId)
                    .addTag('MedicareProviderNumbers')
                    .addTag('No Results');
                Nebula.Logger.saveLog();
                return new List<MedicareProviderNumberWrapper>();
            }
            
            // Build map of HPF ID to Healthcare Facility Name
            Map<Id, String> hpfIdToFacilityName = new Map<Id, String>();
            Set<Id> hpfIds = new Set<Id>();
            for (HealthcarePractitionerFacility hpf : hpfList) {
                hpfIds.add(hpf.Id);
                // Get Healthcare Facility name from the lookup relationship
                String facilityName = hpf.HealthcareFacility != null ? hpf.HealthcareFacility.Name : '';
                hpfIdToFacilityName.put(hpf.Id, facilityName);
            }
            
            Nebula.Logger.info('Found ' + hpfIds.size() + ' Healthcare Practitioner Facilities')
                .addTag('MedicareProviderNumbers')
                .addTag('Query Progress');
            
            // Step 2 : Query Identifier Configuration for Medicare Provider Number IdType
            IdentifierConfiguration__c idConfig = IdentifierService.getMedicareProviderNumberIdConfig();
            if (idConfig == null) {
                Nebula.Logger.error('Identifier Configuration not found for Medicare Provider Number: ' + MEDICARE_PROVIDER_NUMBER_TYPE)
                    .addTag('MedicareProviderNumbers')
                    .addTag('Identifier Configuration Not Found');
                Nebula.Logger.saveLog();
                return new List<MedicareProviderNumberWrapper>();
            }

            // Step 3: Query Identifiers with the specific IdType (CodeSet)
            List<Identifier> identifiers = [
                SELECT Id, 
                       IdValue, 
                       ParentRecordId,
                       EffectiveDate,
                       Status__c
                FROM Identifier 
                WHERE ParentRecordId IN :hpfIds
                AND IdTypeId = :idConfig.IdTypeCode__c
                AND TenantID__r.TenantID__c = :userTenantId
                WITH SYSTEM_MODE
            ];
            
            Nebula.Logger.info('Retrieved ' + identifiers.size() + ' Medicare Provider Number records')
                .addTag('MedicareProviderNumbers')
                .addTag('Query Progress');
            
            // Step 4: Build wrapper objects with Healthcare Facility names
            List<MedicareProviderNumberWrapper> wrapperList = new List<MedicareProviderNumberWrapper>();
            for (Identifier identifier : identifiers) {
                String facilityName = hpfIdToFacilityName.get(identifier.ParentRecordId);
                MedicareProviderNumberWrapper wrapper = new MedicareProviderNumberWrapper(identifier, facilityName);
                wrapperList.add(wrapper);
            }
            
            Nebula.Logger.info('Returning ' + wrapperList.size() + ' Medicare Provider Number wrapper records for Account: ' + accountId)
                .addTag('MedicareProviderNumbers')
                .addTag('Query Success');
            Nebula.Logger.saveLog();
            
            return wrapperList;
            
        } catch (Exception e) {
            Nebula.Logger.error('Error retrieving Medicare Provider Numbers for Account: ' + accountId + ', User: ' + UserInfo.getUserId() + '. Error: ' + e.getMessage(), e)
                .addTag('MedicareProviderNumbers')
                .addTag('Error')
                .setExceptionDetails(e);
            Nebula.Logger.saveLog();
            
            throw new AuraHandledException('Unable to retrieve Medicare Provider Numbers: ' + e.getMessage());
        }
    }
}