/**
 * @description Service Layer for HealthcarePractitionerFacility object operations, specifically handling
 * tenant-based owner assignment and tenant ID population using session cache from
 * RecordSharingUtility. Manages caching of tenant sharing information.
 * @group Shared Code
 * @see HPFTriggerHandler
 * @see TenantSharingCacheWrapper
 * @see RecordSharingUtility
 */
@namespaceAccessible
public without sharing class HealthcarePractitionerFacilityService { 

    /**
     * @description Assigns owner and tenant ID to HealthcarePractitionerFacility records based on session cache
     * @param healthcarePractitionerFacilities List of HealthcarePractitionerFacility records to process
     */
    @namespaceAccessible
    public static void setRecordOwnership(List<HealthcarePractitionerFacility> healthcarePractitionerFacilities) {
        if(healthcarePractitionerFacilities == null || healthcarePractitionerFacilities.isEmpty()){
            String errorMsg = 'HealthcarePractitionerFacility list is null or empty. Skipping owner and tenant ID assignment.';
            Nebula.Logger.warn(errorMsg)
                .addTag('Input Validation')
                .addTag('HealthcarePractitionerFacility Assignment');
            return;
        }
        if(RecordSharingUtility.verifySkipRecordAssignTenantID()){
            RecordSharingUtility.validateAndAssignTenantOwner(healthcarePractitionerFacilities);
        }else{
            RecordSharingUtility.setRecordOwnerAndTenantId(healthcarePractitionerFacilities);
        }
    }

    /**
     * @description Handles tenant-based group sharing for HealthcarePractitionerFacility records.
     * Uses the createTenantBasedGroupSharing method from RecordSharingUtility.
     * @param healthcarePractitionerFacilities List of HealthcarePractitionerFacility records to share
     */
    @namespaceAccessible
    public static void createRecordSharing(List<HealthcarePractitionerFacility> healthcarePractitionerFacilities) {
        if(healthcarePractitionerFacilities == null || healthcarePractitionerFacilities.isEmpty()){
            String errorMsg = 'HealthcarePractitionerFacility list is null or empty. Skipping group sharing.';
            Nebula.Logger.warn(errorMsg)
                .addTag('Input Validation')
                .addTag('HealthcarePractitionerFacility Group Sharing');
            return;
        }
        if(RecordSharingUtility.verifySkipRecordAssignTenantID()){
            RecordSharingUtility.validateAndShareRecordsWithTenantGroup(healthcarePractitionerFacilities);
        }else{
            String cacheKey = 'CurrentContextUserTenantSharingCache' + UserInfo.getUserId().right(8);
            // Use the generic sharing method from RecordSharingUtility
            RecordSharingUtility.createTenantBasedGroupSharing(healthcarePractitionerFacilities, cacheKey);
            Nebula.Logger.info('Successfully processed HealthcareProvider group sharing for ' + healthcarePractitionerFacilities.size() + ' records').addTag('HealthcareProvider Group Sharing').addTag('Success');
        } 
    }

}