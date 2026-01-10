/**
 * @description Apex action class for managing Permission Set Group assignments
 * This class handles updating user Permission Set Group assignments
 * Logic extracted from managePermissionSetAssignments method
 * @group Flow Actions
 * @author Salesforce Development Team
 * @date 2025
 */
@namespaceAccessible
public without sharing class UpdateUserPSG {
    
    /**
     * @description Custom exception class for UpdateUserPSG operations
     */
    public class UpdateUserPSGException extends Exception {}
    
    /**
     * @description Input wrapper class for the invocable method
     */
    public class Request {
        @InvocableVariable(
            label='Old Permission Set Group API Name' 
            description='Developer name of the old Permission Set Group to remove' 
            required=true
        )
        public String oldPermissionSetGroupApiName;
        
        @InvocableVariable(
            label='New Permission Set Group API Name' 
            description='Developer name of the new Permission Set Group to assign' 
            required=true
        )
        public String newPermissionSetGroupApiName;
        
        @InvocableVariable(
            label='User ID' 
            description='ID of the user to update Permission Set Group assignment' 
            required=true
        )
        public String userId;
    }
    
    /**
     * @description Output wrapper class for the invocable method
     */
    public class Response {
        @InvocableVariable(
            label='Success' 
            description='Indicates if operation was successful'
        )
        public Boolean success;
        
        @InvocableVariable(
            label='Error Message' 
            description='Error message if operation failed'
        )
        public String errorMessage;
        
        @InvocableVariable(
            label='New Permission Set Assignment ID' 
            description='ID of the newly created Permission Set Assignment'
        )
        public String newPermissionSetAssignmentId;
    }
    
    /**
     * @description Invocable method to manage Permission Set Group assignments
     * Deletes old Permission Set Group assignment and creates new one
     * @param requests List of Request objects
     * @return List<Response> containing success status, error message, and assignment ID
     * @throws UpdateUserPSGException if validation fails or operations fail
     */
    @InvocableMethod(
        label='Update User Permission Set Group' 
        description='Manages user Permission Set Group assignments by removing old and adding new' 
        category='User Management'
    )
    public static List<Response> updateUserPermissionSetGroup(List<Request> requests) {
        List<Response> responses = new List<Response>();
        
        for (Request request : requests) {
            Response response = new Response();
            response.success = false; // Default to false
            
            try {
                Nebula.Logger.info('Starting UpdateUserPSG.updateUserPermissionSetGroup')
                    .addTag('UpdateUserPSG');
                
                // Validate input
                validateRequest(request);
                
                // Step 1 & 2: Query both Permission Set Groups in a single query
                Map<String, PermissionSetGroup> psgMap = getPermissionSetGroups(
                    request.oldPermissionSetGroupApiName,
                    request.newPermissionSetGroupApiName
                );

                if (!psgMap.containsKey(request.oldPermissionSetGroupApiName) || 
                    !psgMap.containsKey(request.newPermissionSetGroupApiName)) {
                    throw new UpdateUserPSGException('One or both Permission Set Groups not found: ' + request.oldPermissionSetGroupApiName + ' or ' + request.newPermissionSetGroupApiName);
                }
                
                PermissionSetGroup oldPSG = psgMap.get(request.oldPermissionSetGroupApiName);
                PermissionSetGroup newPSG = psgMap.get(request.newPermissionSetGroupApiName);
                
                // Step 3: Get existing permission set assignment for old PSG
                PermissionSetAssignment existingAssignment = getExistingPermissionSetAssignment(
                    request.userId,
                    oldPSG.Id
                );
                
                // Step 4: Delete existing permission set assignment
                if (existingAssignment != null) {
                    deletePermissionSetAssignment(existingAssignment.Id, request.userId);
                } else {
                    String errorMsg = 'Old Permission Set Assignment not found for user: ' + request.userId;
                    Nebula.Logger.error(errorMsg)
                        .addTag('UpdateUserPSG');
                    throw new UpdateUserPSGException(errorMsg);
                }
                
                // Step 5: Create new permission set assignment
                String newAssignmentId = createPermissionSetAssignment(
                    newPSG.Id,
                    request.userId
                );
                
                // Set success response
                response.success = true;
                response.newPermissionSetAssignmentId = newAssignmentId;
                
                Nebula.Logger.info('Successfully completed UpdateUserPSG.updateUserPermissionSetGroup')
                    .addTag('UpdateUserPSG');
                
            } catch (UpdateUserPSGException e) {
                handleException(response, e, 'Permission Set Group assignment error');
            } catch (QueryException e) {
                handleException(response, e, 'Database query error');
            } catch (DmlException e) {
                handleException(response, e, 'Database operation error');
            } catch (Exception e) {
                handleException(response, e, 'Unexpected error');
            }
            
            responses.add(response);
        }
        
        // Save all logs at once
        Nebula.Logger.saveLog();
        
        return responses;
    }
    
    /**
     * @description Validates the input request parameters
     * @param request Request object to validate
     * @throws UpdateUserPSGException if validation fails
     */
    @TestVisible
    private static void validateRequest(Request request) {
        if (request == null) {
            Nebula.Logger.error('Request object is null')
                .addTag('UpdateUserPSG')
                .addTag('Input Validation');
            throw new UpdateUserPSGException('Request cannot be null');
        }
        
        if (String.isBlank(request.oldPermissionSetGroupApiName)) {
            Nebula.Logger.error('Old Permission Set Group API Name is blank or null')
                .addTag('UpdateUserPSG')
                .addTag('Input Validation');
            throw new UpdateUserPSGException('Old Permission Set Group API Name is required');
        }
        
        if (String.isBlank(request.newPermissionSetGroupApiName)) {
            Nebula.Logger.error('New Permission Set Group API Name is blank or null')
                .addTag('UpdateUserPSG')
                .addTag('Input Validation');
            throw new UpdateUserPSGException('New Permission Set Group API Name is required');
        }
        
        if (String.isBlank(request.userId)) {
            Nebula.Logger.error('User ID is blank or null')
                .addTag('UpdateUserPSG')
                .addTag('Input Validation');
            throw new UpdateUserPSGException('User ID is required');
        }
    }
    
    /**
     * @description Queries and retrieves both old and new Permission Set Groups
     * @param oldPSGApiName Developer name of the old Permission Set Group
     * @param newPSGApiName Developer name of the new Permission Set Group
     * @return Map<String, PermissionSetGroup> with developer names as keys
     * @throws UpdateUserPSGException if query fails
     */
    @TestVisible
    private static Map<String, PermissionSetGroup> getPermissionSetGroups(
        String oldPSGApiName, 
        String newPSGApiName
    ) {
        Set<String> psgDeveloperNames = new Set<String>{oldPSGApiName, newPSGApiName};
        
        List<PermissionSetGroup> psgs = [
            SELECT Id, DeveloperName
            FROM PermissionSetGroup
            WHERE DeveloperName IN :psgDeveloperNames
            WITH SYSTEM_MODE
        ];
        
        Map<String, PermissionSetGroup> psgMap = new Map<String, PermissionSetGroup>();
        for (PermissionSetGroup psg : psgs) {
            psgMap.put(psg.DeveloperName, psg);
        }
        
        Nebula.Logger.info('Retrieved ' + psgMap.size() + ' Permission Set Groups')
            .addTag('UpdateUserPSG');
        
        return psgMap;
    }
    
    /**
     * @description Retrieves existing Permission Set Assignment for a user
     * @param userId User ID
     * @param permissionSetGroupId Permission Set Group ID
     * @return PermissionSetAssignment record or null if not found
     * @throws UpdateUserPSGException if query fails
     */
    @TestVisible
    private static PermissionSetAssignment getExistingPermissionSetAssignment(
        String userId, 
        String permissionSetGroupId
    ) {
        List<PermissionSetAssignment> existingAssignments = [
            SELECT Id, PermissionSetGroupId
            FROM PermissionSetAssignment
            WHERE AssigneeId = :userId
                AND PermissionSetGroupId = :permissionSetGroupId
            WITH SYSTEM_MODE
            LIMIT 1
        ];
        
        if (!existingAssignments.isEmpty()) {
            Nebula.Logger.info('Found existing Permission Set Assignment for user: ' + userId)
                .addTag('UpdateUserPSG');
            return existingAssignments[0];
        }
        
        Nebula.Logger.info('No existing Permission Set Assignment found for user: ' + userId)
            .addTag('UpdateUserPSG');
        return null;
    }
    
    /**
     * @description Deletes existing Permission Set Assignment
     * @param assignmentId Permission Set Assignment ID to delete
     * @param userId User ID for logging purposes
     * @throws UpdateUserPSGException if delete operation fails
     */
    @TestVisible
    private static void deletePermissionSetAssignment(String assignmentId, String userId) {
        try {
            PermissionSetAssignment assignmentToDelete = new PermissionSetAssignment(Id = assignmentId);
            Database.delete(assignmentToDelete, AccessLevel.SYSTEM_MODE);
            
            Nebula.Logger.info('Deleted old Permission Set Assignment for user: ' + userId)
                .addTag('UpdateUserPSG');
            
        } catch (DmlException e) {
            Nebula.Logger.error('Error deleting Permission Set Assignment: ' + e.getMessage())
                .setExceptionDetails(e)
                .addTag('UpdateUserPSG');
            throw new UpdateUserPSGException('Error deleting Permission Set Assignment: ' + e.getMessage());
        }
    }
    
    /**
     * @description Creates new Permission Set Assignment
     * @param permissionSetGroupId Permission Set Group ID
     * @param userId User ID
     * @return ID of the newly created Permission Set Assignment
     * @throws UpdateUserPSGException if insert operation fails
     */
    @TestVisible
    private static String createPermissionSetAssignment(String permissionSetGroupId, String userId) {
        try {
            PermissionSetAssignment newAssignment = new PermissionSetAssignment(
                PermissionSetGroupId = permissionSetGroupId,
                AssigneeId = userId
            );
            
            Database.insert(newAssignment, AccessLevel.SYSTEM_MODE);
            
            Nebula.Logger.info('Created new Permission Set Assignment for user: ' + userId)
                .addTag('UpdateUserPSG');
            
            return newAssignment.Id;
            
        } catch (DmlException e) {
            Nebula.Logger.error('Error creating Permission Set Assignment: ' + e.getMessage())
                .setExceptionDetails(e)
                .addTag('UpdateUserPSG');
            throw new UpdateUserPSGException('Error creating Permission Set Assignment: ' + e.getMessage());
        }
    }
    
    /**
     * @description Handles exceptions and populates response with error details
     * @param response Response object to populate with error information
     * @param e Exception that was thrown
     * @param context Context description for the error
     */
    @TestVisible
    private static void handleException(Response response, Exception e, String context) {
        response.success = false;
        response.errorMessage = label.UpdateRoleErrorUpdatingRole;
        
        Nebula.Logger.error(context + ': ' + e.getMessage())
            .setExceptionDetails(e)
            .addTag('UpdateUserPSG')
            .addTag('Error Handling');
    }
}