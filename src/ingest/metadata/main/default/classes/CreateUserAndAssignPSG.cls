/**
 * @description Create User and Assign PSGs (setup)
 */
@SuppressWarnings('PMD.AvoidGlobalModifier')
global without sharing class CreateUserAndAssignPSG {
    private static final String TENANTID = 'th_dev__'+'TenantID__c';
    private static final String STAGE_CREATE_USER_IN_HC = 'Create User in HC';  
    private static final String STATUS_FAILED = 'Failed';
    @TestVisible static Id testProfileId;
    /**
     * @description Input class for CreateUserAndAssignPSG
     */
    global class Input {
        @InvocableVariable(required=false label='Username' description='Username') global String username;
        @InvocableVariable(required=true label='Email' description='Email') global String email;
        @InvocableVariable(required=false label='First Name' description='First Name') global String firstName;
        @InvocableVariable(required=true label='Last Name' description='Last Name') global String lastName;
        @InvocableVariable(required=true label='Time Zone SID Key' description='Time Zone SID Key') global String timeZoneSidKey;
        @InvocableVariable(required=false label='Locale SID Key' description='Locale SID Key') global String localeSidKey;
        @InvocableVariable(required=false label='Language Locale Key' description='Language Locale Key') global String languageLocaleKey;
        @InvocableVariable(required=false label='Email Encoding Key' description='Email Encoding Key') global String emailEncodingKey;
        @InvocableVariable(required=false label='Alias' description='Alias') global String alias;
        @InvocableVariable(required=false label='Contact ID' description='Contact ID') global Id contactId;
		@InvocableVariable(required=true label='Tenant ID' description='Tenant ID') global Id tenantId;
        @InvocableVariable(required=true label='Account ID' description='Account ID') global Id accountId;
        @InvocableVariable(required=false label='Permission Set Group Names' description='Permission Set Group Names') global List<String> permissionSetGroupNames;
        @InvocableVariable(required=false label='User Persona Records' description='User Persona Records') global List<UserPersona__c> userPersonaRecords;
        @InvocableVariable(required=false label='User Provisioning Staging ID' description='User Provisioning Staging Record ID') global Id userProvisioningStagingId;
    }
    /** 
     * @description Output class for CreateUserAndAssignPSG
     */
    global class Output {
        @InvocableVariable(required=true label='User ID' description='User ID') global Id userId;
        @InvocableVariable(required=true label='User First Name' description='User First Name') global String userFirstName;
        @InvocableVariable(required=true label='User Last Name' description='User Last Name') global String userLastName;        
    }
    /**
     * @description Create User and Assign PSGs (setup)
     * @param reqList List of Input requests
     * @return List of Output objects
     */
    @InvocableMethod(label='Create User and Assign PSGs (setup)')
    global static List<Output> run(List<Input> reqList) {
        List<Output> outList = new List<Output>();
        List<User> userList = new List<User>();
        Map<String, PermissionSetGroup> psgByDevName = new Map<String, PermissionSetGroup>();
        
        try {
            // Input validation - check null/empty FIRST
            if (reqList == null || reqList.isEmpty()) {
                Nebula.Logger.warn('No input requests provided to CreateUserAndAssignPSG')
                    .addTag('Input Validation');
                return outList;
            }
            
            if (!hasCustomPermission('th_dev__ManageUsersAndAccess')) {
                throw new FlowException('You do not have permission to perform this action.');
            }
            // Get PSGs by Developer Name
            psgByDevName = getPSGsByDevName(reqList);
            
            // Log PSG retrieval results
            Set<String> requestedPSGs = new Set<String>();
            for (Input i : reqList) {
                if (i.permissionSetGroupNames != null) {
                    requestedPSGs.addAll(i.permissionSetGroupNames);
                }
            }
            
            // Prepare Users to insert
            userList = prepareUsers(reqList);
            // Insert Users
            if (!userList.isEmpty()) {
                    database.insert(userList, true, AccessLevel.SYSTEM_MODE);
                    Nebula.Logger.debug('Inserted ' + userList.size() + ' users')
                        .addTag('User Creation');
                
                // Assign Permission Set Groups
                assignPSGs(reqList, userList, psgByDevName);
                
                // Add users to tenant-specific public groups
                addUsersToTenantPublicGroups(reqList, userList);
            } else {
                Nebula.Logger.warn('No valid users to create - all requests failed validation')
                    .addTag('No Users Created');
            }
            
            // Prepare Output
            for (User u : userList) {
                Output o = new Output();
                o.userId = u.Id;
                o.userFirstName = u.FirstName;
                o.userLastName = u.LastName;
                outList.add(o);
            }
        } catch (Exception e) {
            Nebula.Logger.error('Unexpected error in CreateUserAndAssignPSG.run: ' + e.getMessage())
                .setExceptionDetails(e)
                .addTag('Critical Error');
            // Update UserProvisioningStaging status to Failed
            if (reqList != null && !reqList.isEmpty() && reqList[0].userProvisioningStagingId != null) {
                AddUserUtility.updateStageAndStatus(reqList[0].userProvisioningStagingId,STAGE_CREATE_USER_IN_HC, STATUS_FAILED);
            }
            throw e;
        } finally {
            Nebula.Logger.saveLog();
        }
        return outList;
    }
    /**
     * @description Get PSGs by Developer Name
     * @param reqList List of Input requests
     * @return Map of Permission Set Group Developer Names to Permission Set Group objects
     */
    private static Map<String, PermissionSetGroup> getPSGsByDevName(List<Input> reqList) {
        
        Set<String> psgDeveloperNames = new Set<String>();
        for (Input i : reqList){
            if (i.permissionSetGroupNames != null) {
                psgDeveloperNames.addAll(i.permissionSetGroupNames);
            }
        }
        
        Map<String, PermissionSetGroup> psgByDevName = new Map<String, PermissionSetGroup>();
        if (!psgDeveloperNames.isEmpty()) {
            for (PermissionSetGroup psg : [
                SELECT Id, DeveloperName FROM PermissionSetGroup WHERE DeveloperName IN :psgDeveloperNames
            WITH SYSTEM_MODE]) {
                psgByDevName.put(psg.DeveloperName, psg);
            }
        }
        return psgByDevName;
    }

    /**
     * @description Prepare Users to insert
     * @param reqList List of Input requests
     * @return List of User objects
     */
    private static List<User> prepareUsers(List<Input> reqList) {
        List<User> userList = new List<User>();
        Map<Id, String> customTenantIdsById = new Map<Id, String>();
        // Get Profile ID - use test profile in tests, otherwise query for CustomerBusinessPersona
        Id profileId;
        if (Test.isRunningTest() && testProfileId != null) {
            profileId = testProfileId;
        } else {
            List<Profile> profiles = [SELECT Id, Name FROM Profile WHERE Name = 'CustomerBusinessPersona' WITH SYSTEM_MODE LIMIT 1];
            if (profiles.isEmpty()) {
                throw new FlowException('Required profile "CustomerBusinessPersona" not found. Please ensure it exists in the org.');
            }
            profileId = profiles[0].Id;
        }
        customTenantIdsById = getCustomTenantIdsById(reqList);
        Pattern emailPattern = Pattern.compile('^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}$');
        for (Input req : reqList) {     
            if(!emailPattern.matcher(req.email).matches()) {
                continue;
            }
            validateSystemDefaultSettings(req);
            User u = new User();
            u.Email             = req.email;
            u.FirstName         = req.firstName;
            u.LastName          = req.lastName;
            u.Alias             = generateAlias(req.firstName, req.lastName);
            u.TimeZoneSidKey    = req.timeZoneSidKey;
            u.LocaleSidKey      = req.localeSidKey;
            u.EmailEncodingKey  = req.emailEncodingKey;
            u.LanguageLocaleKey = req.languageLocaleKey;
            u.TenantID__c       = customTenantIdsById.get(req.tenantId);
            
            // Use provided username from IDP creation if available, otherwise generate one
            if(String.isBlank(req.username)){
                req.username = AttachIDPUserCreation.generateUniqueUsername(req.email, customTenantIdsById.get(req.tenantId));
            }
            u.Username = req.username;
            
            u.ProfileId         = profileId;
            u.PersonAccountID__c  = req.accountId; 
            userList.add(u);
        }
        return userList;
    }

    /**
     * @description Validate System Default Setting
     * @param req Input request
     */
    private static void validateSystemDefaultSettings(Input req){
        if(String.isBlank(req.localeSidKey)){
            throw new FlowException('Locale SID Key is null or blank in the request.');
        }
        if(String.isBlank(req.languageLocaleKey)){
            throw new FlowException('Language Locale Key is null or blank in the request.');
        }
        if(String.isBlank(req.emailEncodingKey)){
            throw new FlowException('Email Encoding Key is null or blank in the request.');
        }
    }
    
    /**
     * @description Assign PSGs to Users 
     * @param reqList List of Input requests
     * @param userList List of User objects
     * @param psgByDevName Map of Permission Set Group Developer Names to Permission Set Group objects
     */
    private static void assignPSGs(List<Input> reqList, List<User> userList, Map<String, PermissionSetGroup> psgByDevName) {
        List<PermissionSetAssignment> assignments = new List<PermissionSetAssignment>();
        for (Integer i = 0; i < reqList.size() && i < userList.size(); i++) {
            Input req = reqList[i];
            User newUser = userList[i];
            if (req.permissionSetGroupNames != null && !req.permissionSetGroupNames.isEmpty()) {
                for (String devName : req.permissionSetGroupNames) {
                    PermissionSetGroup psg = psgByDevName.get(devName);
                    if (psg != null) {
                        assignments.add(new PermissionSetAssignment(
                            AssigneeId = newUser.Id,
                            PermissionSetGroupId = psg.Id
                        ));
                    }
                }
            }
        }
        if (!assignments.isEmpty()) {
            database.insert(assignments,true,AccessLevel.SYSTEM_MODE); // allOrNone = true and in system mode
        }
    }

    /**
     * @description Check if the current user has the specified custom permission 
     * @param customPermissionApiName Custom permission API name
     * @return Boolean True if the current user has the specified custom permission
     */
    private static Boolean hasCustomPermission(String customPermissionApiName) {
        // Use FeatureManagement.checkPermission to check if the current user has the specified custom permission
        return FeatureManagement.checkPermission(customPermissionApiName);
    }

    /**
     * @description Generate Alias
     * @param firstName First name
     * @param lastName Last name
     * @return String Generated alias
     */
    private static String generateAlias(String firstName, String lastName) {
        String alias = firstName.substring(0, Math.min(firstName.length(), 4)) +
            lastName.substring(0, Math.min(lastName.length(), 4));
            
        return alias.length() > 8 ? alias.substring(0, 8) : alias;
    }

    /**
     * @description Get Custom Tenant ID Field Values by Tenant Record ID
     * @param reqList List of Input requests containing tenantIds
     * @return Map of Tenant Record IDs to their corresponding custom Tenant ID string values
     */
    private static Map<Id, String> getCustomTenantIdsById(List<Input> reqList) {
        Set<Id> tenantRecordIds = new Set<Id>();
        for (Input i : reqList) {
            if (i.tenantId != null) {
                tenantRecordIds.add(i.tenantId);
            }
        }

        Map<Id, String> customTenantIdByRecordId = new Map<Id, String>();
        if (!tenantRecordIds.isEmpty()) {
            for (SObject tenant : [
                SELECT Id, TenantID__c
                FROM Tenant__c 
                WHERE Id IN :tenantRecordIds
                WITH SYSTEM_MODE
            ]) {
                // Retrieve the custom ID string value and store it in the map
                String customId = (String)tenant.get('TenantID__c');
                if (customId != null) {
                    customTenantIdByRecordId.put(tenant.Id, customId);
                }
            }
        }
        return customTenantIdByRecordId;
    }

    /**
     * @description Add users to tenant-specific public groups
     * @param reqList List of Input requests
     * @param userList List of created User records
     */
    private static void addUsersToTenantPublicGroups(List<Input> reqList, List<User> userList) {
        List<GroupMember> groupMembersToInsert = new List<GroupMember>();
        Map<Id, String> customTenantIdsById = getCustomTenantIdsById(reqList);
        
        for (Integer i = 0; i < reqList.size() && i < userList.size(); i++) {
            Input req = reqList[i];
            User newUser = userList[i];
            String tenantId = customTenantIdsById.get(req.tenantId);
            
            if (String.isNotBlank(tenantId)) {
                // Prepare group memberships using TenantUserSetupHelper
                List<GroupMember> groupMembers = TenantUserSetupHelper.prepareGroupMemberships(newUser.Id, tenantId);
                groupMembersToInsert.addAll(groupMembers);
            }
        }
        
        if (!groupMembersToInsert.isEmpty()) {
            Database.insert(groupMembersToInsert, true, AccessLevel.SYSTEM_MODE);
            Nebula.Logger.debug('Added ' + groupMembersToInsert.size() + ' users to tenant public groups')
                .addTag('Public Group Assignment');
        }
    }
}