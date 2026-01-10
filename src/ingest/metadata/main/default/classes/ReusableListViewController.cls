/**
* @description : Controller for reusableListView LWC component to fetch records
* based on dynamic SOQL queries with support for filtering, sorting, searching, 
* @see ReusableListViewController
*/
@namespaceAccessible
public with sharing class ReusableListViewController {
    
    /**
* @description Fetches records for list view based on provided parameters
* @param objectApiName API name of the object to query
* @param fields Comma-separated list of field API names to retrieve
* @param whereClause Optional WHERE clause for filtering (without WHERE keyword)
* @param searchTerm Optional search term to filter across specified fields
* @param searchFields Comma-separated list of fields to search in
* @param sortBy Field to sort by
* @param sortDirection Sort direction (ASC or DESC)
* @param limitRecords Maximum number of records to return
* @return List of SObject records
*/
    @AuraEnabled(cacheable=false)
    public static List<SObject> getRecords(
        String objectApiName,
        String fields,
        String whereClause,
        String searchTerm,
        String searchFields,
        String sortBy,
        String sortDirection,
        Integer limitRecords
    ) {
        try {
            // Validate required parameters
            String strObjectApiName = String.isNotBlank(objectApiName) ? String.escapeSingleQuotes(objectApiName) : '';
            String strFields = String.isNotBlank(fields) ? String.escapeSingleQuotes(fields) : '';
            String strSortBy = String.isNotBlank(sortBy) ? String.escapeSingleQuotes(sortBy) : '';          
            
            if (String.isBlank(strObjectApiName) || String.isBlank(strFields)) {
                return new List<SObject>();
            }            
            // Build SOQL query
            String soql = 'SELECT Id,' + strFields + ' FROM ' + strObjectApiName;            
            // Add WHERE clause if provided
            List<String> conditions = new List<String>();            
            if (String.isNotBlank(whereClause)) {
                conditions.add('(' + whereClause + ')');
            }
            // Add search filter if provided
            if (String.isNotBlank(searchTerm) && String.isNotBlank(searchFields)) {
                List<String> searchConditions = new List<String>();
                String sanitizedSearchTerm = '%' + String.escapeSingleQuotes(searchTerm) + '%';
                for (String field : searchFields.split(',')) {
                    String trimmedField = field.trim();
                    if (String.isNotBlank(trimmedField)) {
                        searchConditions.add(String.escapeSingleQuotes(trimmedField) + ' LIKE \'' + sanitizedSearchTerm + '\'');
                    }
                }
                
                if (!searchConditions.isEmpty()) {
                    conditions.add('(' + String.join(searchConditions, ' OR ') + ')');
                }
            }
            
            if (String.isNotBlank(whereClause)) {
                soql += ' WHERE ' + whereClause;
            }
            
            // Add ORDER BY clause
            if (String.isNotBlank(strSortBy)) {
                soql += ' ORDER BY ' + sortBy + ' ' + sortDirection;
            }
            
            // Add LIMIT clause
            if (limitRecords != null && limitRecords > 0) {
                soql += ' LIMIT ' + limitRecords;
            }
            
            return Database.query(SOQL, AccessLevel.USER_MODE);            
        } catch (Exception e) {
            Nebula.Logger.error('Error in fetching records from reusable list view: ' + e.getMessage());
            return new List<SObject>();
        }
    }
    
    /**
* @description Deletes records based on provided IDs
* @param recordIds List of record IDs to delete
* @return Boolean indicating success
*/
    @AuraEnabled
    public static Boolean deleteRecords(List<Id> recordIds) {
        try {
            if (recordIds == null || recordIds.isEmpty()) {
                return false;
            }
            
            List<SObject> recordsToDelete = new List<SObject>();
            for (Id recordId : recordIds) {
                // Get the SObject type from the first record ID
                String objectType = recordId.getSObjectType().getDescribe().getName();
                SObject record = (SObject) Type.forName(objectType).newInstance();
                record.put('Id', recordId);
                recordsToDelete.add(record);
            }
            
            Database.delete(recordsToDelete,AccessLevel.USER_MODE);
            return true;
            
        } catch (Exception e) {
            Nebula.Logger.error('Error in deleting record from reusable list view: ' + e.getMessage());
            return false;
        }
    }
    
    /**
* @description Gets field metadata for the specified object
* @param objectApiName API name of the object
* @return Map of field API names to field metadata
*/
    @AuraEnabled(cacheable=true)
    public static Map<String, Object> getObjectFieldMetadata(String objectApiName) {
        try {
            if (String.isBlank(objectApiName)) {
                return new Map<String, Object>();
            }
            
            Schema.SObjectType objectType = Schema.getGlobalDescribe().get(objectApiName);
            if (objectType == null) {
                return new Map<String, Object>();
            }
            
            Map<String, Object> fieldMetadata = new Map<String, Object>();
            Map<String, Schema.SObjectField> fieldMap = objectType.getDescribe().fields.getMap();
            
            for (String fieldName : fieldMap.keySet()) {
                Schema.SObjectField field = fieldMap.get(fieldName);
                Schema.DescribeFieldResult fieldDescribe = field.getDescribe();
                
                Map<String, Object> fieldInfo = new Map<String, Object>();
                fieldInfo.put('label', fieldDescribe.getLabel());
                fieldInfo.put('type', fieldDescribe.getType().name());
                fieldInfo.put('required', fieldDescribe.isNillable() == false);
                fieldInfo.put('updateable', fieldDescribe.isUpdateable());
                fieldInfo.put('createable', fieldDescribe.isCreateable());
                
                // Add relationship information
                if (fieldDescribe.getType() == Schema.DisplayType.REFERENCE) {
                    List<Schema.SObjectType> referenceTo = fieldDescribe.getReferenceTo();
                    if (referenceTo != null && !referenceTo.isEmpty()) {
                        String relatedObjectName = referenceTo[0].getDescribe().getName();
                        fieldInfo.put('referenceTo', relatedObjectName);
                        // Get the relationship name (e.g., "ParentRecord" from "ParentRecord__c")
                        String relationshipName = fieldDescribe.getRelationshipName();
                        if (String.isNotBlank(relationshipName)) {
                            fieldInfo.put('relationshipName', relationshipName);
                            // Get the Name field label from the related object
                            Schema.SObjectType relatedObjectType = referenceTo[0];
                            Schema.SObjectField nameField = relatedObjectType.getDescribe().fields.getMap().get('Name');
                            if (nameField != null) {
                                Schema.DescribeFieldResult nameFieldDescribe = nameField.getDescribe();
                                Map<String, Object> relationshipInfo = new Map<String, Object>();
                                relationshipInfo.put('relationshipName', relationshipName);
                                relationshipInfo.put('relatedObjectName', relatedObjectName);
                                relationshipInfo.put('nameFieldLabel', nameFieldDescribe.getLabel());
                                fieldInfo.put('relationshipInfo', relationshipInfo);
                            }
                        }
                    }
                }
                
                fieldMetadata.put(fieldName, fieldInfo);
            }
            
            return fieldMetadata;
            
        } catch (Exception e) {
            Nebula.Logger.error('Error in fetching field metadata in reusable list view: ' + e.getMessage());
            return new Map<String, Object>();
        }
    }
    
    /**
* @description Gets field label for a relationship field path (e.g., "ParentRecord.Name")
* @param objectApiName API name of the object
* @param fieldPath Field path (e.g., "ParentRecord.Name" or "RANumber__c")
* @return Field label string
*/
    @AuraEnabled(cacheable=true)
    public static String getFieldLabel(String objectApiName, String fieldPath) {
        try {
            if (String.isBlank(objectApiName) || String.isBlank(fieldPath)) {
                return fieldPath;
                //throw error. 
            }
            
            Schema.SObjectType objectType = Schema.getGlobalDescribe().get(objectApiName);
            if (objectType == null) {
                return fieldPath;
                //throw error. 
            }
            
            // Handle relationship fields (e.g., "ParentRecord.Name" , AccountID.Name)
            // __r gets replaced __c in the field path , if doesn't have __r , and we need to add Id at the end. 
            // For relationship fields, return the relationship field's label only
            if (fieldPath.contains('.')) {
                List<String> parts = fieldPath.split('\\.');
                if (parts.size() == 2) {
                    String relationshipFieldName = parts[0];
                    
                    // Prefer using field metadata to resolve the relationship field label (e.g., "Parent Record")
                    Map<String, Object> metadata = getObjectFieldMetadata(objectApiName);
                    if (metadata != null && !metadata.isEmpty()) {
                        // Candidate keys for direct metadata hit
                        List<String> candidateKeys = new List<String>{
                            relationshipFieldName,
                            relationshipFieldName + '__c',
                            'th_dev__' + relationshipFieldName,
                            'th_dev__' + relationshipFieldName + '__c',
                            relationshipFieldName+'Id'
                        };
                       
                        for (String keyCandidate : candidateKeys) {
                            if (keyCandidate != null && keyCandidate != '') {
                                // Try exact key first (metadata map preserves original casing)
                                Map<String, Object> info = (Map<String, Object>) metadata.get(keyCandidate);
                                if (info == null) {
                                    // Fallback: case-insensitive match across keys
                                    String matchedKey;
                                    for (String k : metadata.keySet()) {
                                        if (k != null && k.equalsIgnoreCase(keyCandidate)) {
                                            matchedKey = k;
                                            break;
                                        }
                                    }
                                    info = (matchedKey != null) ? (Map<String, Object>) metadata.get(matchedKey) : null;
                                }
                                Object lbl = info != null ? info.get('label') : null;
                                if (lbl != null) {
                                    return String.valueOf(lbl);
                                }
                            }
                        }
                        // Scan by relationshipName in metadata
                        for (String key : metadata.keySet()) {
                            Map<String, Object> info = (Map<String, Object>) metadata.get(key);
                            if (info != null && info.containsKey('relationshipName')) {
                                String relName = (String) info.get('relationshipName');
                                if (String.isNotBlank(relName) && relName.equalsIgnoreCase(relationshipFieldName)) {
                                    Object lbl = info.get('label');
                                    if (lbl != null) {
                                        return String.valueOf(lbl);
                                    }
                                }
                            }
                        }
                    }
                    
                    Map<String, Schema.SObjectField> fieldMap = objectType.getDescribe().fields.getMap();
                    Schema.SObjectField relationshipField = null;
                    
                    // Try exact match first
                    relationshipField = fieldMap.get(relationshipFieldName);
                    
                    // Try with __c suffix (lookup field name)
                    if (relationshipField == null) {
                        relationshipField = fieldMap.get(relationshipFieldName + '__c');
                    }
                    
                    // Try with __r suffix (relationship name)
                    if (relationshipField == null) {
                        relationshipField = fieldMap.get(relationshipFieldName + '__r');
                    }
                    
                    // Try namespace variations with different field name formats
                    if (relationshipField == null) {
                        List<String> namespacePrefixes = new List<String>{ 'th_dev__' };
                        List<String> fieldSuffixes = new List<String>{ '', '__c', '__r' };
                        
                        for (String prefix : namespacePrefixes) {
                            for (String suffix : fieldSuffixes) {
                                String prefixedName = prefix + relationshipFieldName + suffix;
                                relationshipField = fieldMap.get(prefixedName);
                                if (relationshipField != null) {
                                    break;
                                }
                            }
                            // Exit outer loop early if field found
                            if (relationshipField != null) {
                                break;
                            }
                        }
                    }
                    
                    // Try finding by relationship name (search all REFERENCE fields)
                    if (relationshipField == null) {
                        for (String key : fieldMap.keySet()) {
                            Schema.SObjectField field = fieldMap.get(key);
                            Schema.DescribeFieldResult fieldDescribe = field.getDescribe();
                            if (fieldDescribe.getType() == Schema.DisplayType.REFERENCE) {
                                String relName = fieldDescribe.getRelationshipName();
                                if (String.isNotBlank(relName) && relName.equalsIgnoreCase(relationshipFieldName)) {
                                    relationshipField = field;
                                    break;
                                }
                            }
                        }
                    }
                    
                    // If found and it's a relationship field, return its label
                    if (relationshipField != null) {
                        Schema.DescribeFieldResult fieldDescribe = relationshipField.getDescribe();
                        // Check if it's a reference/relationship field
                        if (fieldDescribe.getType() == Schema.DisplayType.REFERENCE) {
                            return fieldDescribe.getLabel();
                        }
                    }
                }
                return fieldPath;
            }
            
            // Handle direct fields
            Map<String, Schema.SObjectField> fieldMap = objectType.getDescribe().fields.getMap();
            Schema.SObjectField field = fieldMap.get(fieldPath);
            
            if (field == null) {
                // Try case-insensitive match
                for (String key : fieldMap.keySet()) {
                    if (key.equalsIgnoreCase(fieldPath)) {
                        field = fieldMap.get(key);
                        break;
                    }
                }
            }
                        
            if (field == null && (fieldPath.endsWith('__c') || fieldPath.endsWith('__r'))) {
                List<String> namespacePrefixes = new List<String>{ 'th_dev__'};
                for (String prefix : namespacePrefixes) {
                    String prefixedPath = prefix + fieldPath;
                    field = fieldMap.get(prefixedPath);
                    if (field != null) {
                        break;
                    }
                }
            }
            
            if (field != null) {
                return field.getDescribe().getLabel();
            }
            
            return fieldPath;
            
        } catch (Exception e) {
            Nebula.Logger.error('Error in getting field label: ' + e.getMessage());
            return fieldPath;
        }
    }
}