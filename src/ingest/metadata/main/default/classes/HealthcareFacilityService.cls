/**
 * @description Service Layer for HealthcareFacility object operations, specifically handling
 * tenant-based owner assignment and tenant ID population using session cache from
 * RecordSharingUtility. Manages caching of tenant sharing information.
 * Instance pattern is used for testability and dependency injection, not for state management.
 * This class is designed for dependency injection and instance usage for testing purposes.
 * @group Shared Code
 * @see HealthcareFacilityTriggerHandler
 * @see TenantSharingCacheWrapper
 * @see RecordSharingUtility
 */
@namespaceAccessible
public without sharing class HealthcareFacilityService { 

    /**
     * @description Assigns owner and tenant ID to HealthcareFacility records based on session cache
     * @param healthcareFacilities List of HealthcareFacility records to process
     */
    @namespaceAccessible
    public void setTenantId(List<HealthcareFacility> healthcareFacilities) {
        if(healthcareFacilities == null || healthcareFacilities.isEmpty()){
            String errorMsg = 'HealthcareFacility list is null or empty. Skipping owner and tenant ID assignment.';
            Nebula.Logger.warn(errorMsg)
                .addTag('Input Validation')
                .addTag('HealthcareFacility Assignment');
            return;
        }
        if(RecordSharingUtility.verifySkipRecordAssignTenantID()){
            RecordSharingUtility.validateTenantIds(healthcareFacilities);
        }else{
            RecordSharingUtility.assignTenantIdFromContext(healthcareFacilities);
        }
    }

}