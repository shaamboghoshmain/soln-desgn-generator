/**
 * @description TenantAdminSetupService class 
 *              to Configure Tenant Admin Users and Public Groups
 *              Creates public groups for tenant features
 *              Creates admin and owner users for the tenant
 *              Assigns users to appropriate groups
 * @Note This class is using System mode for all the DML statements and SOQL statements. 
 * As the design of Tenant Setup, this class will be executed from Anonymous Apex post deployment step and user running this class will not have access to the related components. 
 * Hence we are running all the operations in system mode.
 */
@namespaceAccessible
public without sharing class TenantAdminSetupService {

    /**
     * @description Wrapper class to return the result of tenant admin setup operation
     */
    public class TenantSetupResult {
        public Boolean isSuccess;
        public String tenantId;
        public Boolean adminUserCreated;
        public Integer numberOfAdminPublicGroupMembersCreated;
        public Integer numberOfUserPersonasCreated;
        public String message;
        
        /**
         * @description Constructor for TenantSetupResult
         */
        public TenantSetupResult() {
            this.isSuccess = false;
            this.tenantId = null;
            this.adminUserCreated = false;
            this.numberOfAdminPublicGroupMembersCreated = 0;
            this.numberOfUserPersonasCreated = 0;
            this.message = '';
        }
    }

    // ========================================
    // PUBLIC METHODS
    // ========================================

    /**
     * @description Method to configure tenant admin setup step 2
     *              Creates admin user and adds to public groups
     *              Returns success status with counts and message
     * @param tenantId Tenant identifier
     * @param tenantAdminUserSetupStr JSON string containing admin user setup data
     * @return TenantSetupResult Result object with success status and details
     */
    public static TenantSetupResult configureTenantSetupStep2(String tenantId, String tenantAdminUserSetupStr) {
        TenantSetupResult result = new TenantSetupResult();
        
        Savepoint sp = Database.setSavepoint();
        try {
            // Convert to generic UserSetupInput format
            TenantUserSetupHelper.UserSetupInput adminInput = parseUserSetupInput(tenantAdminUserSetupStr);
            
            // Input validation
            String adminError = validateUserInput(adminInput);
            if (String.isNotBlank(adminError)) {
                throw new TenantUserSetupHelper.InvalidDataException(adminError);
            }
            
            // Step 1: Create Admin User
            User adminUser = createAdminUser(tenantId, adminInput);
            result.adminUserCreated = adminUser != null;
            
            // Step 2: Handle post-creation tasks
            result.numberOfAdminPublicGroupMembersCreated = addUserToTenantPublicGroups(adminUser, tenantId);
            
            // Set success result
            result.isSuccess = true;
            result.tenantId = tenantId;
            result.message = 'Tenant admin setup successful.';
            Nebula.Logger.debug('Tenant admin setup successful'+ result);
            
        } catch (Exception e) {
            result = handleTenantSetupError(sp, e, 'Tenant admin setup failed!');
        } finally {
            Nebula.Logger.saveLog();
        }
        return result;
    }

    /**
     * @description Method to configure tenant admin setup step 3
     *              Creates userPersona records for the admin user
     *              Returns success status with counts and message
     * @param tenantId Tenant identifier
     * @param tenantAdminUserSetupStr JSON string containing admin user setup data
     * @return TenantSetupResult Result object with success status and details
     */
    public static TenantSetupResult configureTenantSetupStep3(String tenantId, String tenantAdminUserSetupStr, 
    AnonApexClassP1.TenantSetupConfiguration tenantConfig) {
        TenantSetupResult result = new TenantSetupResult();
        Savepoint sp = Database.setSavepoint();
        try {
            TenantUserSetupHelper.UserSetupInput adminUserInput = parseUserSetupInput(tenantAdminUserSetupStr);
            // Input validation
            String message = validateUserInput(adminUserInput);
            if (String.isNotBlank(message)) {
                throw new TenantUserSetupHelper.InvalidDataException(message);
            }
            // Create Person Account for Tenant Organization Admin User 
            Account personAccount = TenantSetupDataHelper.createPersonAccountForTenantAdmin(tenantId, adminUserInput);
            // Step 1: Create UserPersona records for admin user
            result.numberOfUserPersonasCreated = createUserPersonasForAdmin(tenantId, adminUserInput, personAccount);
            TenantSetupDataHelper.createOrgAccountAndProvider(tenantId, tenantConfig);
            // Set success result
            result.isSuccess = true;
            result.tenantId = tenantId;
            result.message = 'UserPersona setup successful.';
            Nebula.Logger.debug('UserPersona setup successful: ' + result);
            
        } catch (Exception e) {
            result = handleTenantSetupError(sp, e, 'UserPersona setup failed!');
        } finally {
            Nebula.Logger.saveLog();
        }
        return result;
    }


    /**
     * @description Method to configure tenant admin setup step 4
     *              It will deactivate/activate the admin user as per the input
     *              Returns success status with counts and message
     * @param tenantAdminUserSetupStr JSON string containing admin user setup data
     * @return TenantSetupResult Result object with success status and details
     */
     public static TenantSetupResult configureTenantSetupStep4(String tenantId, String tenantAdminUserSetupStr){

        TenantSetupResult result = new TenantSetupResult();
        Savepoint sp = Database.setSavepoint();
        try{
            TenantUserSetupHelper.UserSetupInput adminInput = parseUserSetupInput(tenantAdminUserSetupStr);
            
            // Input validation
            String adminError = validateUserInput(adminInput);
            if (String.isNotBlank(adminError)) {
                throw new TenantUserSetupHelper.InvalidDataException(adminError);
            }
            
            //This method will update the person account id on org admin user and will set isActive status on the basis of input
            updateUserPersonAccountActivationStatus(adminInput);
            result.isSuccess = true;
        }catch (Exception e) {
            result =  handleTenantSetupError(sp, e, 'Tenant Admin Updation setup failed!');
        } finally {
            Nebula.Logger.saveLog();
        }
        return result;
    }

    // ========================================
    // PRIVATE METHODS
    // ========================================

    /**
     * @description Method to add user to tenant public groups
     * @param user User to add to public groups
     * @param tenantId Tenant identifier
     * @return Integer Number of group members created
     */
    private static Integer addUserToTenantPublicGroups(User user, String tenantId) {
        if (user == null) {
            Nebula.Logger.debug('Admin user not found in created users list');
            return 0;
        }
        
        // Prepare group memberships using helper
        List<GroupMember> groupMemberToInsert = TenantUserSetupHelper.prepareGroupMemberships(user.Id, tenantId);
        
        // System Mode is used as per design. Please check the note at the top of file.
        if (!groupMemberToInsert.isEmpty()) {
            Database.insert(groupMemberToInsert, true, AccessLevel.SYSTEM_MODE);
            Nebula.Logger.debug('User added to tenant public group', groupMemberToInsert);
        }

        return groupMemberToInsert.size();
    }

    /**
     * @description Generic method to assign permission set groups to a user
     * @param user User to assign permissions to
     * @param permissionSetGroupNames List of permission set group names to assign
     */
    private static void assignPermissionSetGroupToUser(User user, List<String> permissionSetGroupNames) {
        if (permissionSetGroupNames?.isEmpty() != false) {
            Nebula.Logger.debug('No permission set groups to assign for user: ' + user.Username);
            return;
        }
        
        // Prepare assignments using helper
        List<PermissionSetAssignment> newPermissionSetAssignments = TenantUserSetupHelper.preparePermissionSetAssignments(user.Id, permissionSetGroupNames);
        
        // System Mode is used as per design. Please check the note at the top of file.
        if (!newPermissionSetAssignments.isEmpty()) {
            Database.insert(newPermissionSetAssignments, true, AccessLevel.SYSTEM_MODE);
            Nebula.Logger.debug('Permission set groups assigned to user: ' + user.Username, newPermissionSetAssignments);
        }
    }

    /**
     * @description Method to create admin user with DML operations
     * @param tenantId Tenant identifier
     * @param userInput User setup input
     * @return User Created admin user or null if exists
     */
    private static User createAdminUser(String tenantId, TenantUserSetupHelper.UserSetupInput userInput) {
        // Check if admin user already exists using helper
        if (TenantUserSetupHelper.userExists(userInput.externalId)) {
            Nebula.Logger.debug('Admin user already exists with ExternalId: ' + userInput.externalId);
            return null;
        }

        // Prepare user record using helper
        User adminUser = TenantUserSetupHelper.prepareUserRecord(tenantId, userInput);
        
        // System Mode is used as per design. Please check the note at the top of file.
        Database.insert(adminUser, true, AccessLevel.SYSTEM_MODE);
        Nebula.Logger.debug('Admin user created', adminUser);
        
        // Get permission set group names from personas and assign to admin user
        List<String> adminPermissionSetGroupNames = TenantUserSetupHelper.getPermissionSetGroupNamesFromPersonas(tenantId, userInput.personaApiNames);
        assignPermissionSetGroupToUser(adminUser, adminPermissionSetGroupNames);
        
        return adminUser;
    }

    /**
     * @description Method to create UserPersona records for admin user
     * @param tenantId Tenant identifier
     * @param userInput User input data
     * @return Integer Number of UserPersona records created
     */
    private static Integer createUserPersonasForAdmin(String tenantId, TenantUserSetupHelper.UserSetupInput userInput, Account personAccount) {
        // Prepare UserPersona records using helper
        List<UserPersona__c> userPersonasToCreate = TenantUserSetupHelper.prepareUserPersonasForUser(tenantId, userInput, personAccount);
        
        // System Mode is used as per design. Please check the note at the top of file.
        if (!userPersonasToCreate.isEmpty()) {
            Database.insert(userPersonasToCreate, true, AccessLevel.SYSTEM_MODE);
            Nebula.Logger.debug('UserPersona records created', userPersonasToCreate);
        }
        
        return userPersonasToCreate.size();
    }

    /**
     * @description Handle tenant setup errors with rollback and logging
     * @param sp Database savepoint to rollback
     * @param e Exception that occurred
     * @param defaultMessage Default error message if exception message is null
     * @return TenantSetupResult Updated result with error details
     */
    private static TenantSetupResult handleTenantSetupError(Savepoint sp, Exception e, String defaultMessage) {
        Database.rollback(sp);
        Nebula.Logger.error(e.getMessage(), e);
        
        TenantSetupResult result = new TenantSetupResult();
        result.isSuccess = false;
        result.message = (e.getMessage() != null ? e.getMessage() : defaultMessage);
        return result;
    }

    /**
     * @description Method to parse UserSetupInput JSON string
     * @param userSetupJson User setup JSON string
     * @return TenantUserSetupHelper.UserSetupInput Parsed user setup input
     */
    @TestVisible
    private static TenantUserSetupHelper.UserSetupInput parseUserSetupInput(String userSetupJson) {
        if (String.isBlank(userSetupJson)) {
            throw new TenantUserSetupHelper.InvalidDataException('userSetupJson JSON string cannot be null or blank.');
        }
        return (TenantUserSetupHelper.UserSetupInput) JSON.deserialize(userSetupJson, TenantUserSetupHelper.UserSetupInput.class);
    }

    /**
     * @description Method to perform user update DML
     * @param users List of users to update
     */
    private static void performUserUpdateDML(List<User> users) {
        if(users == null || users.isEmpty()) {
            return;
        }
        Database.update(users, true, AccessLevel.SYSTEM_MODE);
        Nebula.Logger.debug('User update DML performed', users);
    }

    /**
     * @description Validate admin input data
     * @param adminInput Admin user input data to validate
     * @return String Error message if validation fails, empty string if valid
     */
    private static String validateUserInput(TenantUserSetupHelper.UserSetupInput userInput) {
        if (String.isBlank(userInput.externalId)) {
            return 'ExternalId parameter cannot be null or blank.';
        }
        if (String.isBlank(userInput.lastName)) {
            return 'LastName parameter cannot be null or blank.';
        }
        if (String.isBlank(userInput.email) || !ValidationUtility.isValidEmail(userInput.email)) {
            return 'Email parameter must be a valid email address.';
        }
        if (String.isBlank(userInput.profileName)) {
            return 'ProfileName parameter cannot be null or blank.';
        }
        return '';
    }

    /**
     * @description Method to update user person account activation status
     * @param adminInput Admin user input data
     */
    private static void updateUserPersonAccountActivationStatus(TenantUserSetupHelper.UserSetupInput adminInput) {
        
        List<String> externalIds = new List<String>{adminInput.externalId};
        Map<Id,User> users = new Map<Id,User>([SELECT Id, FirstName, LastName, ExternalId__c, PersonAccountID__c FROM User WHERE ExternalId__c IN :externalIds WITH SYSTEM_MODE]);

        if(users == null || users.isEmpty()) {
            throw new TenantUserSetupHelper.InvalidDataException('No users found with the given external IDs');
        }
        //Fetch the Person Account Id of the Admin User from User Persona Record 
        List<UserPersona__c> userPersonas = [SELECT Id, PersonAccount__c, User__c FROM UserPersona__c WHERE User__c IN :users.keySet() WITH SYSTEM_MODE];
        //Update the Person Account ID on Org Admin User
        TenantUserSetupHelper.UpdatePersonAccountIdOnOrgAdmin(userPersonas, users);
        //Update the Org Admin User isActive status on the basis of Input
        for(User user : users.values()) {
            if(user.ExternalId__c == adminInput.externalId) {
                TenantUserSetupHelper.UpdateOrgAdminActivation(user, String.valueOf(adminInput.isActive));
            }
        }
        //Perform the user update DML
        performUserUpdateDML(users.values());
        Nebula.Logger.debug('User update DML performed', users.values());
    }
}