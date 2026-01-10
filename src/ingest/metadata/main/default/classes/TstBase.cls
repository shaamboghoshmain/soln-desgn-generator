/**
 * @description Base test utility class providing common constants and utilities for test classes
 * Contains static variables for commonly used profile names and other test constants
 *
 * @group Test Classes
 * @author Generated using Salesforce Apex Test Framework
 * @version 1.0
 */
@isTest
@namespaceAccessible
public class TstBase {

    /**
     * @description Profile name for Admin profile
     * This profile is created during post-deployment from unpackaged metadata
     */
    public static final String TELSTRA_ADMIN_PROFILE = 'Admin';

    /**
     * @description Profile name for CustomerBusinessPersona profile
     * This profile is created during post-deployment from unpackaged metadata
     */
    public static final String CUSTOMER_BUSINESS_PERSONA_PROFILE = 'CustomerBusinessPersona';

    /**
     * @description Creates a system public group of type Regular
     * @param groupName The name of the public group
     * @return The created public group
     */
    @namespaceAccessible
    public static Group createRegularPublicGroup(String groupName) {
        return createPublicGroup(groupName, groupName + ' group', 'Regular');
    }

    /**
     * @description Creates a system public group of type Regular
     * @param groupName The name of the public group
     * @param groupDescription The description of the public group
     * @return The created public group
     */
    @namespaceAccessible
    public static Group createRegularPublicGroup(String groupName, String groupDescription) {
        return createPublicGroup(groupName, groupDescription, 'Regular');
    }

    /**
     * @description Creates a system public group
     * @param groupName The name of the public group
     * @param groupDescription The description of the public group
     * @param groupType The type of the public group
     * @return The created public group
     */
    @namespaceAccessible
    public static Group createPublicGroup(String groupName, String groupDescription, String groupType) {
        Group publicGroup = new Group();
        publicGroup.Name = groupName;
        publicGroup.DeveloperName = groupName.replace(' ', '_') + System.currentTimeMillis();
        publicGroup.Description = groupDescription;
        publicGroup.Type = groupType; 

        insert as system publicGroup;

        return publicGroup;
    }

    /**
     * @description Creates a permission set group
     * @param permissionSetGroupName The name of the permission set group
     * @return The created permission set group
     */
    @namespaceAccessible
    public static PermissionSetGroup createPermissionSetGroup(String permissionSetGroupName) {
        // Create Permission Set Group (standard object - direct creation)
        PermissionSetGroup permissionSetGroupRecord = new PermissionSetGroup(
            MasterLabel = permissionSetGroupName,
            DeveloperName = permissionSetGroupName
        );
        insert as system permissionSetGroupRecord;
        
        // Update status to 'Updated' to make them available for assignment
        if (permissionSetGroupRecord.Status != 'Updated') {
            Test.calculatePermissionSetGroup(permissionSetGroupRecord.Id);
        }

        return permissionSetGroupRecord;
    }
}