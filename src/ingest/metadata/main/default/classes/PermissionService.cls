public with sharing class PermissionService {
    
    // Helper method to check if user has required permission for a specific item
    public static Boolean hasRequiredPermission(String requiredPermission) {
        Boolean hasPermission = false;
        
        try {
            TstUtil.forceException('PermissionServiceException');
            
            // If no permission is required, allow access
            if (String.isBlank(requiredPermission)) {
                hasPermission = true;
                return hasPermission;
            }
            
            // Clean and trim the required permission string
            String cleanedPermission = requiredPermission.trim();
            
            // Remove trailing commas and extra spaces
            cleanedPermission = cleanedPermission.replaceAll(',+$', ''); // Remove trailing commas
            cleanedPermission = cleanedPermission.replaceAll('^,+', ''); // Remove leading commas
            cleanedPermission = cleanedPermission.replaceAll(',+', ','); // Replace multiple commas with single comma
            cleanedPermission = cleanedPermission.trim();
            
            // If after cleaning, the permission is blank, allow access
            if (String.isBlank(cleanedPermission)) {
                hasPermission = true;
                return hasPermission;
            }
            
            // Split the cleaned permission string by comma and trim whitespace
            List<String> requiredPermissions = new List<String>();
            for (String permission : cleanedPermission.split(',')) {
                String trimmedPermission = permission.trim();
                if (String.isNotBlank(trimmedPermission)) {
                    requiredPermissions.add(trimmedPermission);
                }
            }
            
            // If no valid permissions found after splitting, allow access
            if (requiredPermissions.isEmpty()) {
                hasPermission = true;
                return hasPermission;
            }
            
            // Check if user has ANY of the required permissions (OR logic)
            for (String permission : requiredPermissions) {
                if(FeatureManagement.checkPermission(permission)){
                    hasPermission = true;
                    return hasPermission;
                }
            }
            
            hasPermission = false; // User doesn't have any of the required permissions
            
        } catch (Exception e) {
            // Log error and return false
            Nebula.Logger.error('Error checking required permission: ' + e.getMessage());
            hasPermission = false;
        } finally {
            Nebula.Logger.saveLog();
        }
        
        return hasPermission;
    }
}