/**
 * @description Service class for checking user permissions without sharing with caching support
 * Uses SetupEntityAccess for cross-package permission checks with session caching to minimize SOQL impact
 * @author Telstra Health   
 * @date 2024
 */ 
public without sharing class AccessCheckerService {
    /**
     * @description Checks if the current user has the specified custom permissions
     * Uses session cache to improve performance by avoiding repeated permission checks
     * Implements bulkified permission checking with single SOQL query for efficiency
     * 
     * IMPORTANT: Pass only DeveloperName (e.g., 'RegisterPatientPermission'), NOT namespaced names.
     * 
     * @param setCustomPerm Set of custom permission DeveloperNames to check (without namespace prefix)
     * @return Map of permission DeveloperNames to boolean values indicating if user has the permission
     */
    public static Map<String, Boolean> customPermissionCheck(Set<String> setCustomPerm) {
        Map<String, Boolean> permissionResults = new Map<String, Boolean>();

        try {
            // Test framework exception hook
            TstUtil.forceException('AccessCheckerServiceException');

            // Handle null or empty input gracefully
            if (setCustomPerm == null || setCustomPerm.isEmpty()) {
                return permissionResults;
            }

            // Separate cached and uncached permissions
            Set<String> uncachedPermissions = new Set<String>();
            String userId = UserInfo.getUserId().right(8);

            // First pass: Check cache for all permissions
            for (String permissionName : setCustomPerm) {
                if (String.isBlank(permissionName)) {
                    permissionResults.put(permissionName, false);
                    continue;
                }

                // Build cache key (alphanumeric only for CacheManager compatibility)
                String cacheKey = 'Perm' + userId + permissionName;

                if (CacheManager.getSessionCache().contains(cacheKey) == true) {
                    Nebula.Logger.info('Returning permission from session cache for key: ' + cacheKey);
                    Boolean cachedResult = (Boolean) CacheManager.getSessionCache().get(cacheKey);
                    permissionResults.put(permissionName, cachedResult);
                } else {
                    // Mark for bulk query
                    uncachedPermissions.add(permissionName);
                }
            }

            // If there are uncached permissions, query them all at once (bulkified)
            if (!uncachedPermissions.isEmpty()) {
                Nebula.Logger.info('Bulk querying ' + uncachedPermissions.size() + ' uncached permissions');
                Map<String, Boolean> bulkResults = checkPermissionsBulk(uncachedPermissions);
                
                // Cache and add results
                for (String permissionName : uncachedPermissions) {
                    Boolean hasPermission = bulkResults.get(permissionName);
                permissionResults.put(permissionName, hasPermission);
                    
                    // Cache the result
                    String cacheKey = 'Perm' + userId + permissionName;
                    CacheManager.getSessionCache().put(cacheKey, hasPermission);
                }
            }

            return permissionResults;

        } catch (Exception e) {
            // Log error and return false for all permissions
            Nebula.Logger.error('Error checking custom permissions: ' + e.getMessage());

            // Return false for all permissions if there's an error
            if (setCustomPerm != null) {
                for (String permissionName : setCustomPerm) {
                    permissionResults.put(permissionName, false);
                }
            }
            return permissionResults;
        } finally {
            // Save log for all scenarios (info, warn, error)
            Nebula.Logger.saveLog();
        }
    }

    /**
     * @description Performs bulk permission check using SetupEntityAccess with efficient single-query pattern
     * Uses semi-join subquery to check all permissions in one SOQL query for cross-package compatibility
     * Supports test framework hooks via TstUtil for permission mocking in tests
     * @param permissionsToCheck Set of permission DeveloperNames to check (without namespace prefix)
     * @return Map of permission DeveloperNames to boolean values indicating if user has each permission
     */
    @TestVisible
    private static Map<String, Boolean> checkPermissionsBulk(Set<String> permissionsToCheck) {
        Map<String, Boolean> permissionResults = new Map<String, Boolean>();
        
        try {
            // Handle test framework hooks
            Set<String> permissionsToQuery = new Set<String>();
            
            for (String permissionName : permissionsToCheck) {
                // Test framework hook - check for forced conditions
            if (TstUtil.forceCondition('ForcePermissionSuccess_' + permissionName)) {
                Nebula.Logger.info('Test framework forcing permission success for: ' + permissionName);
                    permissionResults.put(permissionName, true);
                    continue;
            }

            if (TstUtil.forceCondition('ForcePermissionFailure_' + permissionName)) {
                Nebula.Logger.info('Test framework forcing permission failure for: ' + permissionName);
                    permissionResults.put(permissionName, false);
                    continue;
                }
                
                permissionsToQuery.add(permissionName);
            }

            // If all permissions were handled by test framework hooks, return early
            if (permissionsToQuery.isEmpty()) {
                return permissionResults;
            }

            // First, get the CustomPermission Ids for the requested permissions
            Map<Id, String> permissionIdToName = new Map<Id, String>();
            List<CustomPermission> customPermissions = [
                SELECT Id, DeveloperName
                FROM CustomPermission
                WHERE DeveloperName IN :permissionsToQuery
                WITH SYSTEM_MODE
            ];
            
            for (CustomPermission cp : customPermissions) {
                permissionIdToName.put(cp.Id, cp.DeveloperName);
            }
            
            // If no matching permissions found, all results will be false
            if (permissionIdToName.isEmpty()) {
                for (String permissionName : permissionsToQuery) {
                    permissionResults.put(permissionName, false);
                }
                return permissionResults;
            }
            
            // Single query using semi-join pattern - gets all custom permissions user has access to
            // This is the most efficient approach for bulk permission checks
            List<SetupEntityAccess> userPermissions = [
                SELECT SetupEntityId
                FROM SetupEntityAccess 
                WHERE ParentId IN (
                    SELECT PermissionSetId 
                    FROM PermissionSetAssignment 
                    WHERE AssigneeId = :UserInfo.getUserId()
                    AND IsActive = true
                ) 
                AND SetupEntityType = 'CustomPermission'
                AND SetupEntityId IN :permissionIdToName.keySet()
                WITH SYSTEM_MODE
            ];

            // Convert query results to Set for O(1) lookup
            Set<String> userHasPermissions = new Set<String>();
            for (SetupEntityAccess permission : userPermissions) {
                String permName = permissionIdToName.get(permission.SetupEntityId);
                if (String.isNotBlank(permName)) {
                    userHasPermissions.add(permName);
                }
            }

            // Check each requested permission against the results
            for (String permissionName : permissionsToQuery) {
                Boolean hasPermission = userHasPermissions.contains(permissionName);
                permissionResults.put(permissionName, hasPermission);
                
                Nebula.Logger.info('Permission check completed for ' + permissionName + ': ' + hasPermission);
                        }

            return permissionResults;

        } catch (Exception e) {
            // If error occurs, log and return false for all unchecked permissions
            Nebula.Logger.warn('Error in bulk permission check: ' + e.getMessage());
            
            for (String permissionName : permissionsToCheck) {
                if (!permissionResults.containsKey(permissionName)) {
                    permissionResults.put(permissionName, false);
                }
            }
            return permissionResults;
        }
    }
}