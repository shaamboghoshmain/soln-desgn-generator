/**
 * @description Helper class for TenantAdminSetupService to reduce complexity
 *              Handles utility methods, data preparation, and validation (no DML operations)
 * @Note This class is using System mode for all the SOQL statements. As the design of Tenant Setup, this class will be executed from Anonymous Apex post deployment step and user running this class will not have access to the related components. Hence we are running all the operations in system mode.
 */
@namespaceAccessible
public without sharing class TenantUserSetupHelper {
    //Here is a dummy commit to remove later
    /**
     * @description Custom exception for invalid data scenarios
     */
     public class InvalidDataException extends Exception {}

    /**
     * @description Generic wrapper class for User Setup Input JSON structure
     */
    public class UserSetupInput {
        public String externalId;
        public String firstName;
        public String lastName;
        public String email;
        public String profileName;
        public String timezoneSidKey;
        public String localeSidKey;
        public String emailEncodingKey;
        public String languageLocaleKey;
        public Boolean isActive;
        public List<String> personaApiNames;
    }

    // ========================================
    // PUBLIC METHODS
    // ========================================

    /**
     * @description Get permission set group names from personas
     * @param tenantId Tenant identifier
     * @param personaApiNames List of persona API names
     * @return List<String> Permission set group names
     */
    public static List<String> getPermissionSetGroupNamesFromPersonas(String tenantId, List<String> personaApiNames) {
        List<String> permissionSetGroupNames = new List<String>();
        
        if (personaApiNames?.isEmpty() != false) {
            return permissionSetGroupNames;
        }
        
        // System Mode is used as per design. Please check the note at the top of file.
        List<Persona__c> personas = [
            SELECT PermissionSetGroupApiName__c
            FROM Persona__c 
            WHERE PersonaAPIName__c IN :personaApiNames 
            AND TenantID__r.TenantID__c = :tenantId 
            AND IsTemplate__c = FALSE
            WITH SYSTEM_MODE
        ];
        
        for (Persona__c persona : personas) {
            if (String.isNotBlank(persona.PermissionSetGroupApiName__c)) {
                permissionSetGroupNames.add(persona.PermissionSetGroupApiName__c);
            }
        }
        
        return permissionSetGroupNames;
    }

    /**
     * @description Prepare group memberships for user
     * @param userId User ID
     * @param tenantId Tenant identifier
     * @return List<GroupMember> Prepared group memberships (not inserted)
     */
    public static List<GroupMember> prepareGroupMemberships(Id userId, String tenantId) {
        List<Feature__c> features = getTenantPublicGroupFeatures(tenantId);
        List<GroupMember> groupMembers = new List<GroupMember>();
        
        for (Feature__c feature : features) {
            if (feature.PublicGroupID__c != null) {
                groupMembers.add(new GroupMember(
                    GroupId = feature.PublicGroupID__c,
                    UserOrGroupId = userId
                ));
            }
        }
        
        return groupMembers;
    }

    /**
     * @description Prepare permission set assignments for user
     * @param userId User ID
     * @param permissionSetGroupNames List of permission set group names
     * @return List<PermissionSetAssignment> Prepared assignments (not inserted)
     */
    public static List<PermissionSetAssignment> preparePermissionSetAssignments(Id userId, List<String> permissionSetGroupNames) {
        if (permissionSetGroupNames?.isEmpty() != false) {
            return new List<PermissionSetAssignment>();
        }
        
        Map<String, Id> permissionSetGroupMap = getPermissionSetGroupMap(permissionSetGroupNames);
        List<PermissionSetAssignment> assignments = new List<PermissionSetAssignment>();
        
        for (String psgName : permissionSetGroupNames) {
            if (permissionSetGroupMap.containsKey(psgName)) {
                assignments.add(new PermissionSetAssignment(
                    AssigneeId = userId,
                    PermissionSetGroupId = permissionSetGroupMap.get(psgName)
                ));
            }
        }
        
        return assignments;
    }

    /**
     * @description Prepare user record for creation (supports both admin and owner users)
     * @param tenantId Tenant identifier
     * @param userInput User input data
     * @return User Prepared user record (not inserted)
     */
    public static User prepareUserRecord(String tenantId, UserSetupInput userInput) {
        String username = generateUsername(userInput.email, tenantId);
        
        // Generate alias from lastName
        String alias = userInput.lastName.left(4) + String.valueOf(System.currentTimeMillis()).right(4);
        
        return new User(
            FirstName = userInput.firstName,
            LastName = userInput.lastName,
            Email = userInput.email,
            Username = username,
            Alias = alias,
            TimeZoneSidKey = userInput.timezoneSidKey,
            LocaleSidKey = userInput.localeSidKey,
            EmailEncodingKey = userInput.emailEncodingKey,
            LanguageLocaleKey = userInput.languageLocaleKey,
            ProfileId = getProfileId(userInput.profileName),
            IsActive = true,
            TenantID__c = tenantId,
            ExternalId__c = userInput.externalId
        );
    }

    /**
     * @description Prepare UserPersona records for user
     * @param tenantId Tenant identifier
     * @param userInput User input data
     * @return List<UserPersona__c> Prepared UserPersona records (not inserted)
     */
    public static List<UserPersona__c> prepareUserPersonasForUser(String tenantId, UserSetupInput userInput, Account personAccount) {
        List<Persona__c> personas = getTenantPersonas(tenantId, userInput.personaApiNames);
        User user = getUserByExternalId(userInput.externalId);
        validateUserPersonaCreation(user, userInput.personaApiNames);
        return createUserPersonaRecordsForOrgAdmin(user, personas, personAccount);
    }

    /**
     * @description Check if user already exists
     * @param externalId External ID to check
     * @return Boolean True if user exists
     */
    public static Boolean userExists(String externalId) {
        // System Mode is used as per design. Please check the note at the top of file.
        List<User> existingUsers = [
            SELECT Id FROM User 
            WHERE ExternalId__c = :externalId
            WITH SYSTEM_MODE LIMIT 1
        ];
        return !existingUsers.isEmpty();
    }

    /**
     * @description Validate person account creation
     * @param adminUserInput User setup input
     */
    public static void validatePersonAccountCreation(UserSetupInput adminUserInput) {
        User adminUser = getUserByExternalId(adminUserInput.externalId);
        if(adminUser == null) {
            throw new InvalidDataException('Admin User Account not found for the given criteria '+adminUserInput.externalId);
        }
    }

    /**
     * @description Update Person Account ID on Org Admin User
     * @param userPersonas List of UserPersona records
     * @param users Map of User records
     */
    public static void UpdatePersonAccountIdOnOrgAdmin(List<UserPersona__c> userPersonas, Map<Id,User> users) {
        if( ( userPersonas == null || ( userPersonas != null && userPersonas.isEmpty() ) )  || ( users == null || ( users != null && users.isEmpty() ) ) ) {
            return;
        }
        for (UserPersona__c userPersona : userPersonas) {
            User adminUser = users.get(userPersona.User__c);
            adminUser.PersonAccountID__c = userPersona.PersonAccount__c;
            users.put(adminUser.Id, adminUser);
        }
    }

    /**
     * @description Update Org Admin User activation status
     * @param userRecord User record
     * @param isActive Activation status
     */
    public static void UpdateOrgAdminActivation(User userRecord, String isActive){
        if(isActive == null ||isActive == 'true' || userRecord == null) {
            return;
        }
        userRecord.IsActive = Boolean.valueOf(isActive);
    }

    // ========================================
    // PRIVATE METHODS
    // ========================================

    /**
     * @description Create UserPersona records
     * @param user User
     * @param personas List of personas
     * @return List<UserPersona__c> Created UserPersona records
     */
    private static List<UserPersona__c> createUserPersonaRecords(User user, List<Persona__c> personas) {
        List<UserPersona__c> userPersonas = new List<UserPersona__c>();
        
        for (Persona__c persona : personas) {
            userPersonas.add(new UserPersona__c(
                Name = user.Username + ' ' + persona.Name,
                User__c = user.Id,
                Persona__c = persona.Id,
                StartDate__c = DateTime.now(),
                TenantID__c = persona.TenantID__c,
                Status__c = 'Completed'
            ));
        }
        
        return userPersonas;
    }

    /**
     * @description Create UserPersona records for Organization Admin User
     * @param user User
     * @param personas List of personas
     * @return List<UserPersona__c> Created UserPersona records
     */
     private static List<UserPersona__c> createUserPersonaRecordsForOrgAdmin(User user, List<Persona__c> personas, Account personAccount) {
        List<UserPersona__c> userPersonas = new List<UserPersona__c>();
        
        for (Persona__c persona : personas) {
            UserPersona__c userPersona = new UserPersona__c(
                Name = user.Username + ' ' + persona.Name,
                User__c = user.Id,
                Persona__c = persona.Id,
                StartDate__c = Date.today(),
                TenantID__c = persona.TenantID__c,
                Status__c = 'Completed'
            );
            if(personAccount != null) {
                userPersona.PersonAccount__c = personAccount.Id;
            }
            userPersonas.add(userPersona);
        }
        
        return userPersonas;
    }

    /**
     * @description Generate username based on email and tenant ID
     * @param email Email address
     * @param tenantId Tenant identifier
     * @return String Generated username
     */
    private static String generateUsername(String email, String tenantId) {
        String timestamp = String.valueOf(System.currentTimeMillis()).right(12);
        String emailPrefix = email.substring(0, Math.min(20, email.indexOf('@')));
        return timestamp + '.' + emailPrefix + '@' + tenantId + '.com';
    }

    /**
     * @description Get permission set group map by names
     * @param permissionSetGroupNames List of permission set group names
     * @return Map<String, Id> Map of names to IDs
     */
    private static Map<String, Id> getPermissionSetGroupMap(List<String> permissionSetGroupNames) {
        Map<String, Id> permissionSetGroupMap = new Map<String, Id>();
        
        // System Mode is used as per design. Please check the note at the top of file.
        for (PermissionSetGroup psg : [
            SELECT Id, DeveloperName
            FROM PermissionSetGroup 
            WHERE DeveloperName IN :permissionSetGroupNames 
            WITH SYSTEM_MODE
        ]) {
            permissionSetGroupMap.put(psg.DeveloperName, psg.Id);
        }
        
        return permissionSetGroupMap;
    }

    /**
     * @description Get profile ID map for specified profile names
     * @param profileNames Set of profile names to query
     * @return Map<String, Id> Map of profile names to IDs
     */
    private static Id getProfileId(String profileName) {
        if(String.isBlank(profileName)) {
            return null;
        }
        // System Mode is used as per design. Please check the note at the top of file.
        Profile p = [
            SELECT Id, Name 
            FROM Profile 
            WHERE Name = :profileName
            WITH SYSTEM_MODE
            LIMIT 1
        ];
        if(p == null) {
            return null;
        }
        return p.Id;
    }

    /**
     * @description Get tenant personas by API names
     * @param tenantId Tenant identifier
     * @param personaApiNames List of persona API names
     * @return List<Persona__c> List of personas
     */
    private static List<Persona__c> getTenantPersonas(String tenantId, List<String> personaApiNames) {
        // System Mode is used as per design. Please check the note at the top of file.
        return [
            SELECT Id, Name, PersonaAPIName__c, TenantID__c
            FROM Persona__c 
            WHERE PersonaAPIName__c IN :personaApiNames 
            AND TenantID__r.TenantID__c = :tenantId 
            AND IsTemplate__c = FALSE
            WITH SYSTEM_MODE
        ];
    }

    /**
     * @description Get tenant public group features
     * @param tenantId Tenant identifier
     * @return List<Feature__c> List of features with public groups
     */
    private static List<Feature__c> getTenantPublicGroupFeatures(String tenantId) {
        // System Mode is used as per design. Please check the note at the top of file.
        return [
            SELECT Id, PublicGroupID__c 
            FROM Feature__c 
            WHERE TenantID__r.TenantID__c = :tenantId 
            AND IsTemplate__c = FALSE 
            AND IsPublicGroupFeature__c = TRUE 
            WITH SYSTEM_MODE
        ];
    }

    /**
     * @description Get user by external ID
     * @param externalId External ID
     * @return User User record
     */
    private static User getUserByExternalId(String externalId) {
        // System Mode is used as per design. Please check the note at the top of file.
        return [
            SELECT Id, FirstName, LastName, Email, Username
            FROM User 
            WHERE ExternalId__c = :externalId
            WITH SYSTEM_MODE
            LIMIT 1
        ];
    }

    /**
     * @description Validate UserPersona creation
     * @param user User
     * @param personaApiNames List of persona API names
     */
    private static void validateUserPersonaCreation(User user, List<String> personaApiNames) {
        if (user == null) {
            throw new InvalidDataException('User not found for the given criteria');
        }
        
        // System Mode is used as per design. Please check the note at the top of file.
        List<UserPersona__c> existingUserPersonas = [
            SELECT Persona__c 
            FROM UserPersona__c 
            WHERE User__c = :user.Id 
            AND Persona__r.PersonaAPIName__c IN :personaApiNames 
            WITH SYSTEM_MODE
        ];
        
        if (!existingUserPersonas.isEmpty()) {
            throw new InvalidDataException('UserPersona records already exist for the given criteria');
        }
    }
}