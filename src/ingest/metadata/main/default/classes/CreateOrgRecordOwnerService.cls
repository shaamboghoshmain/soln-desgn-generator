/**
 * @description Service class for creating and managing org-level record owner user
 * @group Org Setup
 * @since HZCM-794
 */
@namespaceAccessible
public without sharing class CreateOrgRecordOwnerService {
    // Constants for user alias generation
    private static final Integer ALIAS_PREFIX_LENGTH = 4;
    private static final Integer ALIAS_SUFFIX_LENGTH = 4;
    private static final Integer TIMESTAMP_LENGTH = 12;
    
    // Constants for default user settings
    private static final String DEFAULT_TIMEZONE_SID_KEY = 'Australia/Sydney';
    private static final String DEFAULT_LOCALE_SID_KEY = 'en_AU';
    private static final String DEFAULT_EMAIL_ENCODING_KEY = 'UTF-8';
    private static final String DEFAULT_LANGUAGE_LOCALE_KEY = 'en_US';
    
    /**
     * @description Custom exception for invalid data
     */
    public class InvalidDataException extends Exception {}
    
    /**
     * @description Response class for org-level record owner creation
     */
    public class OrgRecordOwnerResponse {
        public Boolean isSuccess;
        public String userId;
        public String message;
        
        public OrgRecordOwnerResponse() {
            this.isSuccess = false;
            this.userId = null;
            this.message = '';
        }
    }

    /**
     * @description Method to create org-level record owner user
     *              This user will be assigned as the owner for all records across all tenants
     * @param orgLevelRecordOwnerSetupStr JSON string containing org-level record owner setup data
     * @return OrgRecordOwnerResponse Result object with success status, user ID and message
     */
    public static OrgRecordOwnerResponse createOrgLevelRecordOwner(String orgLevelRecordOwnerSetupStr) {
        OrgRecordOwnerResponse result = new OrgRecordOwnerResponse();
        Savepoint sp = Database.setSavepoint();
        
        try {
            // Validate input
            if (String.isBlank(orgLevelRecordOwnerSetupStr)) {
                throw new InvalidDataException('Org-level record owner setup JSON cannot be null or blank.');
            }
            
            // Parse JSON to UserSetupInput format (reuse TenantUserSetupHelper.UserSetupInput structure)
            TenantUserSetupHelper.UserSetupInput ownerInput = 
                (TenantUserSetupHelper.UserSetupInput) JSON.deserialize(
                    orgLevelRecordOwnerSetupStr, 
                    TenantUserSetupHelper.UserSetupInput.class
                );
            
            // Set last name to 'Record Owner' as per requirement
            ownerInput.lastName = 'RecordOwner';
            
            // Set external ID as per requirement
            String externalId = 'DefaultOrgRecordOwner';
            ownerInput.externalId = externalId;
            
            // Validate required fields
            String validationError = validateOrgOwnerInput(ownerInput);
            if (String.isNotBlank(validationError)) {
                throw new InvalidDataException(validationError);
            }
            
            // Check if user with ExternalId__c = 'DefaultOrgRecordOwner' already exists
            List<User> existingUsers = [
                SELECT Id, Username, Email, ExternalId__c 
                FROM User 
                WHERE ExternalId__c = :externalId AND IsActive = true
                WITH SYSTEM_MODE
                LIMIT 1
            ];
            
            if (!existingUsers.isEmpty()) {
                // User already exists, skip creation and return existing user
                Nebula.Logger.debug('Org-level record owner user already exists with ExternalId: ' + externalId);
                result.isSuccess = true;
                result.userId = existingUsers[0].Id;
                result.message = 'Org-level record owner user already exists.';
                return result;
            }
            
            // Create User record
            User orgOwnerUser = prepareOrgLevelOwnerUserRecord(ownerInput);
            
            // Insert user in SYSTEM MODE as per design
            Database.insert(orgOwnerUser, true, AccessLevel.SYSTEM_MODE);
            Nebula.Logger.debug('Org-level record owner user created', orgOwnerUser);
            
            // Assign Permission Set Group 'RecordOwner' to created user
            assignPermissionSetGroupToOrgOwner(orgOwnerUser);
            
            // Set success result
            result.isSuccess = true;
            result.userId = orgOwnerUser.Id;
            result.message = 'Org-level record owner user created successfully.';
            Nebula.Logger.debug('Org-level record owner setup successful: ' + result.message);
            
        } catch (Exception e) {
            Database.rollback(sp);
            result.isSuccess = false;
            result.message = e.getMessage();
            Nebula.Logger.error('Org-level record owner creation failed: ' + e.getMessage(), e);
        } finally {
            Nebula.Logger.saveLog();
        }
        
        return result;
    }
    
    /**
     * @description Prepare org-level owner user record
     *              Set TenantId to blank as this is org-level user
     * @param userInput User setup input
     * @return User Prepared user record
     */
    private static User prepareOrgLevelOwnerUserRecord(TenantUserSetupHelper.UserSetupInput userInput) {
        // Get profile ID
        List<Profile> profiles = [
            SELECT Id 
            FROM Profile 
            WHERE Name = :userInput.profileName 
            WITH SYSTEM_MODE
            LIMIT 1
        ];
        
        // Validate profile exists
        if (profiles.isEmpty()) {
            throw new InvalidDataException('Profile "' + userInput.profileName + '" not found in the system.');
        }
        
        Profile ownerProfile = profiles[0];
        
        // Generate unique username with timestamp
        String timestamp = String.valueOf(Datetime.now().getTime()).substring(0, TIMESTAMP_LENGTH);
        String username = timestamp + '@' + userInput.lastName + '.com';
        // Generate alias from lastName (max 8 characters)
        String alias = userInput.lastName.left(ALIAS_PREFIX_LENGTH) + 
                      String.valueOf(System.currentTimeMillis()).right(ALIAS_SUFFIX_LENGTH);
    
        
        // Create user record - Set TenantId to blank (null) as this is org-level user
        User orgOwnerUser = new User(
            FirstName = '',
            LastName = userInput.lastName,
            Email = userInput.email,
            Username = username,
            Alias = alias,
            ProfileId = ownerProfile.Id,
            TimezoneSidKey = userInput.timezoneSidKey != null ? userInput.timezoneSidKey : DEFAULT_TIMEZONE_SID_KEY,
            LocaleSidKey = userInput.localeSidKey != null ? userInput.localeSidKey : DEFAULT_LOCALE_SID_KEY,
            EmailEncodingKey = userInput.emailEncodingKey != null ? userInput.emailEncodingKey : DEFAULT_EMAIL_ENCODING_KEY,
            LanguageLocaleKey = userInput.languageLocaleKey != null ? userInput.languageLocaleKey : DEFAULT_LANGUAGE_LOCALE_KEY,
            IsActive = userInput.isActive != null ? userInput.isActive : true,
            ExternalId__c = userInput.externalId
        );
        
        // Note: TenantID__c is intentionally NOT set (remains null) for org-level record owner
        
        return orgOwnerUser;
    }
    
    /**
     * @description Assign permission set groups to org-level owner user
     * @param user User to assign permissions to
     */
    private static void assignPermissionSetGroupToOrgOwner(User user) {
        List<String> permissionSetGroupNames = new List<String>{'RecordOwner'};
        
        // Get permission set group IDs
        List<PermissionSetGroup> permissionSetGroups = [
            SELECT Id, DeveloperName 
            FROM PermissionSetGroup 
            WHERE DeveloperName IN :permissionSetGroupNames 
            WITH SYSTEM_MODE
        ];
        
        if (permissionSetGroups.isEmpty()) {
            Nebula.Logger.warn('Permission Set Group "RecordOwner" not found for org-level owner user');
            return;
        }
        
        // Prepare permission set assignments
        List<PermissionSetAssignment> assignments = new List<PermissionSetAssignment>();
        for (PermissionSetGroup psg : permissionSetGroups) {
            assignments.add(new PermissionSetAssignment(
                AssigneeId = user.Id,
                PermissionSetGroupId = psg.Id
            ));
        }
        
        // Insert assignments in SYSTEM MODE
        if (!assignments.isEmpty()) {
            Database.insert(assignments, true, AccessLevel.SYSTEM_MODE);
            Nebula.Logger.debug('Permission Set Group assigned to org-level owner user', assignments);
        }
    }
    
    /**
     * @description Validate org owner input data
     * @param ownerInput Owner user input data to validate
     * @return String Error message if validation fails, empty string if valid
     */
    private static String validateOrgOwnerInput(TenantUserSetupHelper.UserSetupInput ownerInput) {
        if (String.isBlank(ownerInput.externalId)) {
            return 'ExternalId parameter cannot be null or blank.';
        }
        if (String.isBlank(ownerInput.email) || !ValidationUtility.isValidEmail(ownerInput.email)) {
            return 'Email parameter must be a valid email address.';
        }
        if (String.isBlank(ownerInput.profileName)) {
            return 'ProfileName parameter cannot be null or blank.';
        }
        return '';
    }
}