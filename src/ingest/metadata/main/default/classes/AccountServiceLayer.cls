/**
 * @description Service Layer for Account object operations, specifically handling
 * tenant-based group sharing for person accounts. Manages caching of tenant
 * sharing information and creates AccountShare records for public group access.
 * @group Shared Code
 * @see AccountTriggerHandler
 * @see TenantSharingCacheWrapper
 * @see RecordSharingUtility
 */
@namespaceAccessible
public with sharing class AccountServiceLayer { 
       
    private static String cacheKey = 'CurrentContextUserTenantSharingCache' + UserInfo.getUserId().right(8);


    /**
     * @description Assigns owner and tenant ID to accounts records based on session cache
     * @param accounts List of Account records to process
     */
     @namespaceAccessible
     public static void setRecordOwnership(List<Account> accounts) {

        if(accounts == null || accounts.isEmpty()){
            String errorMsg = 'Account list is null or empty. Skipping owner and tenant ID assignment.';
            Nebula.Logger.warn(errorMsg)
                 .addTag('Input Validation')
                 .addTag('Account Assignment');
            return;
        }
    
        if(RecordSharingUtility.verifySkipRecordAssignTenantID()){
            RecordSharingUtility.validateAndAssignTenantOwner(accounts);
        }
        else{
            RecordSharingUtility.setRecordOwnerAndTenantId(accounts);
        }
    }

     /**
     * @description Handles tenant-based group sharing for Person Account records.
     * Uses the createTenantBasedGroupSharing method from RecordSharingUtility.
     * @param accounts List of Account records to share
     */
     @namespaceAccessible
     public static void createRecordSharing(List<Account> accounts) {
         if(accounts == null || accounts.isEmpty()){
             String errorMsg = 'Account list is null or empty. Skipping group sharing.';
             Nebula.Logger.warn(errorMsg)
                 .addTag('Input Validation')
                 .addTag('Account Group Sharing');
             return;
         }
         
         if(RecordSharingUtility.verifySkipRecordAssignTenantID()){
             RecordSharingUtility.validateAndShareRecordsWithTenantGroup(accounts);
         }else{
             handleTenantBasedGroupSharing(accounts);
             Nebula.Logger.info('Successfully processed Account group sharing for ' + accounts.size() + ' records').addTag('Account Group Sharing').addTag('Success');
         }
     }

    /**
     * @description Handles tenant-based group sharing for person accounts using the initialized static variable.
     * Gets both TenantID and PublicGroupID from cache first, then updates missing values.
     */
    @TestVisible
    private static void handleTenantBasedGroupSharing(List<Account> accounts) {
        RecordSharingUtility.createTenantBasedGroupSharing(accounts,cacheKey);
    }
    
}