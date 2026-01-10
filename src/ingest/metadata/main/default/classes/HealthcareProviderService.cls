/**
 * @description Service Layer for HealthcareProvider object operations, specifically handling
 * tenant-based owner assignment and tenant ID population using session cache from
 * RecordSharingUtility. Manages caching of tenant sharing information.
 * @group Shared Code
 * @see HealthcareProviderTriggerHandler
 * @see TenantSharingCacheWrapper
 * @see RecordSharingUtility
 */
@namespaceAccessible
public without sharing class HealthcareProviderService { 

    /**
     * @description Assigns owner and tenant ID to HealthcareProvider records based on session cache
     * @param healthcareProviders List of HealthcareProvider records to process
     */
    @namespaceAccessible
    public static void setRecordOwnership(List<HealthcareProvider> healthcareProviders) {
        if(healthcareProviders == null || healthcareProviders.isEmpty()){
            String errorMsg = 'HealthcareProvider list is null or empty. Skipping owner and tenant ID assignment.';
            Nebula.Logger.warn(errorMsg)
                .addTag('Input Validation')
                .addTag('HealthcareProvider Assignment');
            return;
        }
        if(RecordSharingUtility.verifySkipRecordAssignTenantID()){
            RecordSharingUtility.validateAndAssignTenantOwner(healthcareProviders);
        }else{
            RecordSharingUtility.setRecordOwnerAndTenantId(healthcareProviders);
        }
    }

    /**
     * @description Handles tenant-based group sharing for HealthcareProvider records.
     * Uses the createTenantBasedGroupSharing method from RecordSharingUtility.
     * @param healthcareProviders List of HealthcareProvider records to share
     */
    @namespaceAccessible
    public static void createRecordSharing(List<HealthcareProvider> healthcareProviders) {
        if(healthcareProviders == null || healthcareProviders.isEmpty()){
            String errorMsg = 'HealthcareProvider list is null or empty. Skipping group sharing.';
            Nebula.Logger.warn(errorMsg)
                .addTag('Input Validation')
                .addTag('HealthcareProvider Group Sharing');
            return;
        }
        if(RecordSharingUtility.verifySkipRecordAssignTenantID()){
            RecordSharingUtility.validateAndShareRecordsWithTenantGroup(healthcareProviders);
        }else{
            String cacheKey = 'CurrentContextUserTenantSharingCache' + UserInfo.getUserId().right(8);
            // Use the generic sharing method from RecordSharingUtility
            RecordSharingUtility.createTenantBasedGroupSharing(healthcareProviders, cacheKey);
            Nebula.Logger.info('Successfully processed HealthcareProvider group sharing for ' + healthcareProviders.size() + ' records').addTag('HealthcareProvider Group Sharing').addTag('Success');
        } 
    }

}