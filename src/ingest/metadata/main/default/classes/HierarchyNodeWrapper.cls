public with sharing class HierarchyNodeWrapper {
    
    public String label;
    public String level;
    public Map<String, Object> data;
    public Map<String, HierarchyNodeWrapper> children;
    
    public HierarchyNodeWrapper(String label, String level, Map<String, Object> data) {
        this.label = label;
        this.level = level;
        this.data = data;
        this.children = new Map<String, HierarchyNodeWrapper>();
    }
    
    public Map<String, Object> toMap() {
        Map<String, Object> result = new Map<String, Object>();
        result.putAll(data);
        result.put('level', level);
        result.put('children', convertChildrenToMap());
        return result;
    }
    
    private Map<String, Map<String, Object>> convertChildrenToMap() {
        Map<String, Map<String, Object>> childrenMap = new Map<String, Map<String, Object>>();
        for (String childKey : children.keySet()) {
            childrenMap.put(childKey, children.get(childKey).toMap());
        }
        return childrenMap;
    }
}