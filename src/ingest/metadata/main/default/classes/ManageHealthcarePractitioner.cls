/**
 * @description : This class is used to manage (create/update) healthcare provider records 
 *                and create associated practitioner facility records in bulk.
 *                Combines functionality of CreateHealthcareProviderApexAction and 
 *                CreateHealthCarePracFacilitiesApexAction into a single action.
 *                Supports bulkification for multiple requests.
 */
@SuppressWarnings('PMD.AvoidGlobalModifier')
global with sharing class ManageHealthcarePractitioner {
    
    private static final String PERMISSION_MANAGE_USERS = 'th_dev__ManageUsersAndAccess';
    private static final String RT_PRACTITIONER = 'Practitioner';
    private static final String ACTIVE_STATUS = 'Active';
    private static final String STAGE_CREATE_HC_PROVIDER = 'Create HC Provider';
    private static final String STATUS_IN_PROGRESS = 'In Progress';
    private static final String STATUS_FAILED = 'Failed';

    /**
     * @description : Output class for healthcare practitioner management results.
     */
    global class ActionOutput {
        @InvocableVariable(label='Success Status' description='Indicates whether the operation succeeded') 
        global Boolean success;        
        @InvocableVariable(label='HCP ID' description='The ID of the created or updated Healthcare Provider record') 
        global Id hcpId;        
        @InvocableVariable(label='Error Message' description='Error message if operation failed, or success message if succeeded') 
        global String errorMessage;
        @InvocableVariable(label='HCPF Id List' description='Error message if operation failed, or success message if succeeded') 
        global List<String> hpfList;
    }

    /**
     * @description : Input class for healthcare practitioner management request.
     */
    global class PractitionerRequest {
        @InvocableVariable(label='Healthcare Provider ID' description='Existing Healthcare Provider record ID for updates') 
        global String healthcareProviderId;        
        @InvocableVariable(label='Provider Name' description='Name for the new Healthcare Provider record') 
        global String providerName;         
        @InvocableVariable(required=true label='Account ID' description='Account ID to associate with the Healthcare Provider') 
        global String accountId; 
        @InvocableVariable(label='Contact ID' description='Contact ID to associate with the Healthcare Practitioner Facility') 
        global String contactId;
        @InvocableVariable(label='Healthcare Professional Type' description='Professional type classification for the provider') 
        global String healthcareProfessionalType;         
        @InvocableVariable(label='Tenant ID' description='Tenant ID for multi-tenancy support') 
        global String tenantId;        
        @InvocableVariable(label='Practitioner Last Name' description='Last name of the practitioner for facility naming') 
        global String practitionerLastName;        
        @InvocableVariable(label='Selected Practices' description='List of Healthcare Facilities to associate with the practitioner') 
        global List<HealthcareFacility> selectedPractices;
        @InvocableVariable(label='User Provisioning Staging ID' description='User Provisioning Staging record ID') 
        global Id userProvisioningStagingId;
    }
    
    global class FlowException extends Exception {}
    
    /**
     * @description : Manages healthcare provider records and creates practitioner facilities
     * @param requests List of PractitionerRequest objects containing input parameters
     * @return List of ActionOutput objects containing success status, HCP ID, facility count, and error messages
     */
    @InvocableMethod(label='Manage Healthcare Practitioner')
    global static List<ActionOutput> run(List<PractitionerRequest> requests) {
        List<ActionOutput> output = new List<ActionOutput>();
        
        try {
            validateAccessAndInput(requests);
            
            Id practitionerRecordTypeId = Schema.SObjectType.HealthcareProvider.getRecordTypeInfosByDeveloperName().get(RT_PRACTITIONER)?.getRecordTypeId();
            List<ActionOutput> validationResult = validateHealthcareProviderAndType(requests);
            if(!validationResult.isEmpty() && validationResult != null) {
                output = validationResult;
            }
            // Update UserProvisioningStaging to 'Create HC Provider' stage
            if (requests != null && !requests.isEmpty() && requests[0].userProvisioningStagingId != null) {
                AddUserUtility.updateStageAndStatus(requests[0].userProvisioningStagingId, STAGE_CREATE_HC_PROVIDER, STATUS_IN_PROGRESS);
            }
            List<HealthcareProvider> hcpUpsertList = new List<HealthcareProvider>();
            for (PractitionerRequest req : requests) {
                HealthcareProvider hcp;
                
                // Create or update Healthcare Provider record
                if(req.healthcareProviderId != null && String.isNotBlank(req.healthcareProviderId)) {
                    hcp = updateHealthcareProvider(req);
                } else {
                    hcp = createHealthcareProvider(req, practitionerRecordTypeId);
                }
                if(hcp != null) {
                    hcpUpsertList.add(hcp);
                }
            }
            
            if(!hcpUpsertList.isEmpty()) {
                // Upsert operation in User mode
                List<Database.UpsertResult> upsertResults = Database.upsert(hcpUpsertList, true, AccessLevel.USER_MODE);
                List<HealthcarePractitionerFacility> allFacilitiesToInsert = new List<HealthcarePractitionerFacility>();
                for (Integer i = 0; i < upsertResults.size(); i++) {
                    Database.UpsertResult upsertResult = upsertResults[i]; 
                    PractitionerRequest req = requests[i];
    
                    if (upsertResult.isSuccess()) {
                        ActionOutput action = new ActionOutput();
                        action.success = true;
                        action.hcpId = upsertResult.getId();
                        action.errorMessage = 'SUCCESS: HCP ' + (upsertResult.isCreated() ? 'created' : 'updated');
                        output.add(action);
    
                        if(upsertResult.isCreated()) {
                            List<HealthcarePractitionerFacility> newHPFList = createHPFRecords(req, upsertResult.getId());
                            allFacilitiesToInsert.addAll(newHPFList);
                        }
    
                    }
                }
                
                // Insert all HealthcarePractitionerFacility records
                if (!allFacilitiesToInsert.isEmpty()) {
                    List<Database.UpsertResult> upsertHPFResults = Database.upsert(allFacilitiesToInsert, true, AccessLevel.USER_MODE);
                    Nebula.Logger.debug('Healthcare Practitioner Facilities created: ' + allFacilitiesToInsert.size() + ' total records');
                    List<String> hcpfList = new List<String>();
                    ActionOutput action = new ActionOutput();
                    action.success = true;
                    action.errorMessage = 'SUCCESS: HPF created';
                    for (Integer i = 0; i < upsertHPFResults.size(); i++) {
                        Database.UpsertResult upsertResult = upsertHPFResults[i]; 
                        if (upsertResult.isSuccess() && upsertResult.isCreated()) {
                            hcpfList.add(upsertResult.getId());
                        }
                    }
                    action.hpfList = hcpfList;
                    output.add(action);
                } 
            }

        } catch (Exception e) {
            // Handle unexpected exceptions
            Nebula.Logger.error('Healthcare Practitioner management failed - Error: ' + e.getMessage()).addTag('HCP Management Error').setExceptionDetails(e);
            
            // Update UserProvisioningStaging status to Failed
            if (requests != null && !requests.isEmpty() && requests[0].userProvisioningStagingId != null) {
                AddUserUtility.updateStageAndStatus(requests[0].userProvisioningStagingId, STAGE_CREATE_HC_PROVIDER, STATUS_FAILED);
            }

            ActionOutput action = new ActionOutput();
            action.success = false;
            action.hcpId = null;
            action.errorMessage = System.Label.HPTErrorMessage;
            output.add(action);
           
        } finally {
            Nebula.Logger.saveLog();
        }  
        
        return output; 
    }

    /**
     * @description Creates a new Healthcare Provider record with the given request parameters
     * @param request The PractitionerRequest containing Healthcare Provider details
     * @param recordTypeId The Record Type ID for Practitioner
     * @return HealthcareProvider record ready for DML
     */
    private static HealthcareProvider createHealthcareProvider(PractitionerRequest req, Id recordTypeId) {
        HealthcareProvider newhcp = new HealthcareProvider(
            Name = req.providerName,
            RecordTypeId = recordTypeId,
            AccountId = req.accountId,
            Status = ACTIVE_STATUS,
            EffectiveFrom = System.today()
        );
        
        // Set HealthcareProfessionalType__c if provided
        if(String.isNotBlank(req.healthcareProfessionalType)) {
            newhcp.HealthcareProfessionalType__c = String.valueOf(req.healthcareProfessionalType);
        }
        
        // Set TenantID if provided
        if (RecordSharingUtility.verifySkipRecordAssignTenantID() && String.isNotBlank(req.tenantId)) {
            newhcp.TenantID__c = req.tenantId;
        }
        
        return newHcp;
    }

    /**
     * @description Creates an update record for existing Healthcare Provider
     * @param request The PractitionerRequest containing update details
     * @return HealthcareProvider record ready for update
     */
    private static HealthcareProvider updateHealthcareProvider(PractitionerRequest request) {
        HealthcareProvider hcp = new HealthcareProvider(
            Id = request.healthcareProviderId
        );
        
        // Set HealthcareProfessionalType__c only if not blank (it's a lookup field)
        if (String.isNotBlank(request.healthcareProfessionalType)) {
            hcp.HealthcareProfessionalType__c = request.healthcareProfessionalType;
        }
        
        return hcp;
    }

    /**
     * @description creates update records for Healthcare Provider
     * @param hcpRecordMap Healthcasre Provider Map with Healthcare Profession Type as value
     * @return List<healthcareProvider> indicating if user has the permission
     */
    @TestVisible
    private static List<HealthcarePractitionerFacility> createHPFRecords(PractitionerRequest request, String healthcareProviderId) {
        if(request != null) {
            List<HealthcarePractitionerFacility> allFacilitiesToInsert = new List<HealthcarePractitionerFacility>();
            for (HealthcareFacility practice : request.selectedPractices) {
                String practitionerName = request.practitionerLastName != null ? request.practitionerLastName : request.providerName;
                
                HealthcarePractitionerFacility newHCPF = new HealthcarePractitionerFacility(
                    Name = practitionerName + ' at ' + practice.Name,
                    HealthcareProviderId = healthcareProviderId,
                    AccountId = request.accountId,
                    PractitionerId= request.contactId,
                    HealthcareFacilityId = practice.Id,
                    IsActive = true,
                    EffectiveFrom = System.today()
                );
                
                // Only set TenantID if the user has skip record assign tenant ID permission
                if (RecordSharingUtility.verifySkipRecordAssignTenantID() && String.isNotBlank(request.tenantId)) {
                    newHCPF.TenantID__c = request.tenantId;
                }
                
                allFacilitiesToInsert.add(newHCPF);
            }
            return allFacilitiesToInsert;
        }
        return new List<HealthcarePractitionerFacility>();
    }

    /**
     * @description Validates that the HealthcareProvider and HealthcareProfessionalType exist 
     *              and are accessible based on the current user's tenant
     * @param request PractitionerRequest containing healthcareProviderId and healthcareProfessionalType
     * @return ActionOutput with error details if validation fails, null if validation passes
     * @throws FlowException if user lacks tenant access
     */
    @TestVisible
    private static List<ActionOutput> validateHealthcareProviderAndType(List<PractitionerRequest> requests) {
        List<ActionOutput> output = new List<ActionOutput>();

        try {
            
            Set<String> hcpIdSet = new Set<String>();
            Set<String> hptIdSet = new Set<String>();

            for (PractitionerRequest req : requests) {
                if (String.isNotBlank(req.healthcareProviderId)) {
                    hcpIdSet.add(req.healthcareProviderId);
                }
                if (String.isNotBlank(req.healthcareProfessionalType)) {
                    hptIdSet.add(req.healthcareProfessionalType);
                }
            }
            
            if(!hcpIdSet.isEmpty()) {
                // Query HealthcareProvider with tenant filtering
                List<HealthcareProvider> providers = [
                    SELECT Id, HealthcareProfessionalType__c, TenantID__r.TenantID__c
                    FROM HealthcareProvider
                    WHERE Id = :hcpIdSet
                    WITH SYSTEM_MODE
                    LIMIT 1
                ];
                
                // Validate HealthcareProvider exists and belongs to user's tenant
                if (providers.isEmpty()) {
                    ActionOutput action = new ActionOutput();
                    action.success = false;
                    action.hcpId = null;
                    action.errorMessage = 'Healthcare Provider record not found or not accessible for the current tenant';
                    
                    Nebula.Logger.warn('Healthcare Provider validation failed - ID: ' + hcpIdSet)
                        .addTag('validateHealthcareProviderAndType')
                        .addTag('Provider Not Found');
                    
                    output.add(action);
                }
            }
            
            // Validate HealthcareProfessionalType if provided
            if (!hptIdSet.isEmpty()) {

                List<CodeSetBundleGroup__c> professionalTypes = [
                    SELECT Id, Name, CodeSetBundle__c, ValueSetID__c
                    FROM CodeSetBundleGroup__c
                    WHERE ValueSetID__c  = 'PractitionerRole' and CodeSetBundle__c = :hptIdSet
                    WITH USER_MODE
                    LIMIT 1
                ];
                
                if (professionalTypes.isEmpty()) {
                    ActionOutput action = new ActionOutput();
                    action.success = false;
                    action.hcpId = null;
                    action.errorMessage = 'Healthcare Professional Type not found or not accessible';
                    
                    Nebula.Logger.warn('Healthcare Professional Type validation failed - ID: ' + hptIdSet)
                        .addTag('validateHealthcareProviderAndType')
                        .addTag('Professional Type Not Found');
                    
                    output.add(action);
                }
                
            }
            
            Nebula.Logger.info('Healthcare Provider and Type validation successful')
                .addTag('validateHealthcareProviderAndType');
            
        } catch (QueryException e) {
            ActionOutput action = new ActionOutput();
            action.success = false;
            action.hcpId = null;
            action.hpfList = null;
            action.errorMessage = 'Error querying Healthcare Provider or Professional Type: ' + e.getMessage();
            
            Nebula.Logger.error('Query exception during validation: ' + e.getMessage())
                .addTag('validateHealthcareProviderAndType')
                .setExceptionDetails(e);
            
            output.add(action);
        }
        
        return output; 
    }

    /**
     * @description Validate user permissions and input parameters
     * @param personAccountId The Person Account record ID to validate
     */
    @TestVisible
    private static void validateAccessAndInput(List<PractitionerRequest> requests) {
        // Check permission first - component visibility control
        if (!hasCustomPermission(PERMISSION_MANAGE_USERS)) {
            Nebula.Logger.error('ProfessionalInformationController.getHealthcareProfessionalType: User lacks ManageUsersAndAccess permission');
            throw new FlowException(System.Label.HPTPermissionMessage);
        }
        
        // Validate input
        if (requests.isEmpty()) {
            Nebula.Logger.error('ProfessionalInformationController.getHealthcareProfessionalType: User lacks ManageUsersAndAccess permission');
            throw new FlowException(System.Label.HPTPermissionMessage);
        }
    }

    /**
     * @description Check if the current user has the specified custom permission 
     * @param customPermissionApiName The API name of the custom permission to check
     * @return Boolean indicating if user has the permission
     */
    @TestVisible
    private static Boolean hasCustomPermission(String permissionName) {
        if (String.isBlank(permissionName)) {
            return false;
        }
        return FeatureManagement.checkPermission(permissionName);
    }
}