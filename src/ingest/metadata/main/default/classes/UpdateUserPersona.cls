/**
 * @description Updates UserPersona records with User relationships and status
 * Enhanced with comprehensive Nebula Logger integration for monitoring and troubleshooting
 * @author Enhanced with Nebula Logger
 * @date 2025 
 * @version 2.0
 */
@SuppressWarnings('PMD.AvoidGlobalModifier')
global without sharing class UpdateUserPersona {
    @TestVisible static Boolean forceNPE = false;
    private static final String STAGE_UPDATE_USER_PERSONA = 'Update User Persona';
    private static final String STATUS_FAILED = 'Failed';
    private static final String STATUS_IN_PROGRESS = 'In Progress';
    global class Input {
        @InvocableVariable(required=true) global Id userId;
        @InvocableVariable(required=true) global List<UserPersona__c> userPersonaRecords;
        @InvocableVariable(required=false label='User Provisioning Staging ID' description='User Provisioning Staging Record ID') global Id userProvisioningStagingId;
    } 
    /**
     * Update UserPersona
     */
    @InvocableMethod(label='Update UserPersona')
    global static void run(List<Input> reqs) {
        if (!hasCustomPermission('th_dev__ManageUsersAndAccess')) {
            throw new FlowException('You do not have permission to perform this action.');
        }
        
        try {
		if (Test.isRunningTest() && forceNPE) { 
                String s = null;
                s.toLowerCase(); // This line is guaranteed to throw a System.NullPointerException
            }
			if (reqs == null) {
        Nebula.Logger.warn('Input list provided to UpdateUserPersona.run was null.')
            .addTag('Input Validation');
        return; // Exit method 
    }
    
            // Update UserProvisioningStaging to 'Update User Persona' stage
            if (reqs != null && !reqs.isEmpty() && reqs[0].userProvisioningStagingId != null) {
                AddUserUtility.updateStageAndStatus(reqs[0].userProvisioningStagingId, STAGE_UPDATE_USER_PERSONA, STATUS_IN_PROGRESS);
            }
			
            List<UserPersona__c> ups = new List<UserPersona__c>();
            List<UserPersona__c> listUserPersona = new List<UserPersona__c>();
            // Process input requests
            for (Input r : reqs) {
                if ( !r.userPersonaRecords.isEmpty()) {
                    listUserPersona.addAll(r.userPersonaRecords);
                }  
                // Update UserPersona records with User relationship and StartDate
                // Note: Status__c mapping removed as per HZCM-918 requirements
                for (UserPersona__c up : listUserPersona) {
                    up.User__c = r.userId;
                    up.StartDate__c = system.now();
                    ups.add(up);
                }
            }
            database.update (ups,true,AccessLevel.SYSTEM_MODE);
            
        } catch (Exception e) {
            Nebula.Logger.error('Unexpected error in UpdateUserPersona.run: ' + e.getMessage())
                .setExceptionDetails(e)
                .addTag('Exception');
            // Update UserProvisioningStaging status to Failed
            if (reqs != null && !reqs.isEmpty() && reqs[0].userProvisioningStagingId != null) {
                AddUserUtility.updateStageAndStatus(reqs[0].userProvisioningStagingId, STAGE_UPDATE_USER_PERSONA, STATUS_FAILED);
            }
            throw e;
        } finally {
            Nebula.Logger.saveLog();
        }
    }
    /**
     * Check if the current user has the specified custom permission
     */
     global static Boolean hasCustomPermission(String customPermissionApiName) {
        // Use FeatureManagement.checkPermission to check if the current user has the specified custom permission
        return FeatureManagement.checkPermission(customPermissionApiName);
    }

}