public with sharing class AdminConsoleService {
        
@TestVisible
private static List<AdminNavItem__mdt> nestedListAdminNav;

   // Parameter object to encapsulate hierarchy building parameters
   private class HierarchyBuildParams {
    public Map<String, HierarchyNodeWrapper> grandparentNodes;
    public Map<String, HierarchyNodeWrapper> parentNodes;
    public Map<String, HierarchyNodeWrapper> childNodes;
    
    public HierarchyBuildParams() {
        this.grandparentNodes = new Map<String, HierarchyNodeWrapper>();
        this.parentNodes = new Map<String, HierarchyNodeWrapper>();
        this.childNodes = new Map<String, HierarchyNodeWrapper>();
    }
}

@AuraEnabled(cacheable=true)
public static Map<String, Map<String, Object>> createNestedHierarchyMap() {
    try {
        TstUtil.forceException('AdminConsoleServiceException');
        List<AdminNavItem__mdt> adminNavItems = queryAdminNavItems();
        return buildNestedHierarchy(adminNavItems);
    } catch (Exception e) {
        Nebula.Logger.error('Error in createNestedHierarchyMap: ' + e.getMessage());
        return new Map<String, Map<String, Object>>();
    } finally {
        Nebula.Logger.saveLog();
    }
}

private static List<AdminNavItem__mdt> queryAdminNavItems() {
    if(nestedListAdminNav == null){
        nestedListAdminNav = [SELECT MasterLabel, DeveloperName, ComponentAPIName__c, Section__c, SubSection__c, Order__c, 
                   ParametersJSON__c, RequiredPermission__c, DefaultSelected__c, IsActive__c, Description__c
            FROM AdminNavItem__mdt WHERE IsActive__c = true WITH USER_MODE ORDER BY Order__c ASC];
    }
    return nestedListAdminNav;
}

private static Map<String, Map<String, Object>> buildNestedHierarchy(List<AdminNavItem__mdt> adminNavItems) {
    if (adminNavItems == null || adminNavItems.isEmpty()) {
        return new Map<String, Map<String, Object>>();
    }
    
    List<AdminNavItem__mdt> filteredItems = filterItemsByPermission(adminNavItems);
    if (filteredItems.isEmpty()) {
        return new Map<String, Map<String, Object>>();
    }
    
    Map<String, HierarchyNodeWrapper> hierarchy = buildHierarchyStructure(filteredItems);
    return convertHierarchyToMap(hierarchy);
}

private static List<AdminNavItem__mdt> filterItemsByPermission(List<AdminNavItem__mdt> items) {
    List<AdminNavItem__mdt> filtered = new List<AdminNavItem__mdt>();
    for (AdminNavItem__mdt item : items) {
        if (PermissionService.hasRequiredPermission(item.RequiredPermission__c)) {
            filtered.add(item);
        }
    }
    return filtered;
}

private static Map<String, HierarchyNodeWrapper> buildHierarchyStructure(List<AdminNavItem__mdt> items) {
    Map<String, HierarchyNodeWrapper> hierarchy = new Map<String, HierarchyNodeWrapper>();
    HierarchyBuildParams params = new HierarchyBuildParams();
    
    categorizeNodes(items, params);
    linkParentsToGrandparents(params);
    linkChildrenToParents(params);
    buildFinalHierarchy(hierarchy, params.grandparentNodes);
    
    return hierarchy;
}

private static void categorizeNodes(List<AdminNavItem__mdt> items, HierarchyBuildParams params) {
    for (AdminNavItem__mdt item : items) {
        if (item == null) {
            continue;
        }
        
        HierarchyNodeWrapper node = createHierarchyNode(item);
        if (node == null) {
            continue;
        }
        
        if (String.isBlank(item.Section__c)) {
            params.grandparentNodes.put(item.DeveloperName, node);
        } else if (String.isBlank(item.SubSection__c)) {
            params.parentNodes.put(item.DeveloperName, node);
        } else {
            params.childNodes.put(item.DeveloperName, node);
        }
    }
}

private static void linkParentsToGrandparents(HierarchyBuildParams params) {
    for (String parentKey : params.parentNodes.keySet()) {
        HierarchyNodeWrapper parentNode = params.parentNodes.get(parentKey);
        String grandparentKey = getGrandparentKey(parentNode);
        if (grandparentKey != null && params.grandparentNodes.containsKey(grandparentKey)) {
            params.grandparentNodes.get(grandparentKey).children.put(parentNode.label, parentNode);
        }
    }
}

private static void linkChildrenToParents(HierarchyBuildParams params) {
    for (String childKey : params.childNodes.keySet()) {
        HierarchyNodeWrapper childNode = params.childNodes.get(childKey);
        String parentKey = getParentKey(childNode);
        if (parentKey != null && params.parentNodes.containsKey(parentKey)) {
            params.parentNodes.get(parentKey).children.put(childNode.label, childNode);
        }
    }
}

private static void buildFinalHierarchy(Map<String, HierarchyNodeWrapper> hierarchy, 
                                      Map<String, HierarchyNodeWrapper> grandparentNodes) {
    for (String grandparentKey : grandparentNodes.keySet()) {
        HierarchyNodeWrapper grandparentNode = grandparentNodes.get(grandparentKey);
        if (String.isNotBlank(grandparentNode.label)) {
            hierarchy.put(grandparentNode.label, grandparentNode);
        }
    }
}

private static HierarchyNodeWrapper createHierarchyNode(AdminNavItem__mdt item) {
    if (item == null || String.isBlank(item.MasterLabel)) {
        return null;
    }
    
    Map<String, Object> data = createNodeData(item);
    String level = determineNodeLevel(item);
    
    return new HierarchyNodeWrapper(item.MasterLabel, level, data);
}

private static Map<String, Object> createNodeData(AdminNavItem__mdt item) {
    return new Map<String, Object>{
        'label' => getSafeString(item.MasterLabel),
        'developerName' => getSafeString(item.DeveloperName),
        'section' => getSafeString(item.Section__c),
        'subSection' => getSafeString(item.SubSection__c),
        'DeveloperName' => getSafeString(item.DeveloperName),
        'Order' => getSafeDecimal(item.Order__c),
        'ParametersJson' => getSafeString(item.ParametersJSON__c),
        'RequiredPermission' => getSafeString(item.RequiredPermission__c),
        // 'Icon' => getSafeString(item.Icon__c),
        'DefaultSelected' => getSafeBoolean(item.DefaultSelected__c),
        'IsActive' => getSafeBoolean(item.IsActive__c),
        'ComponentAPIName' => getSafeString(item.ComponentAPIName__c),
        'Description' => getSafeString(item.Description__c)
    };
}

private static String determineNodeLevel(AdminNavItem__mdt item) {
    if (String.isBlank(item.Section__c)) {
        return 'grandparent';
    }
    if (String.isBlank(item.SubSection__c)) {
        return 'parent';
    }
    return 'child';
}

private static String getGrandparentKey(HierarchyNodeWrapper parentNode) {
    if (parentNode == null || parentNode.data == null) {
        return null;
    }
    return (String) parentNode.data.get('section');
}

private static String getParentKey(HierarchyNodeWrapper childNode) {
    if (childNode == null || childNode.data == null) {
        return null;
    }
    return (String) childNode.data.get('subSection');
}

private static Map<String, Map<String, Object>> convertHierarchyToMap(Map<String, HierarchyNodeWrapper> hierarchy) {
    Map<String, Map<String, Object>> result = new Map<String, Map<String, Object>>();
    
    for (String key : hierarchy.keySet()) {
        HierarchyNodeWrapper node = hierarchy.get(key);
        if (node != null) {
            result.put(key, node.toMap());
        }
    }
    
    return result;
}

private static String getSafeString(Object value) {
    return value != null ? String.valueOf(value) : '';
}

private static Decimal getSafeDecimal(Object value) {
    return value != null ? (Decimal) value : 0;
}

private static Boolean getSafeBoolean(Object value) {
    return value != null ? (Boolean) value : false;
}
}