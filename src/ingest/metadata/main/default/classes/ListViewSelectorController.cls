@namespaceAccessible
public with sharing class ListViewSelectorController {
    /**
     * @description Retrieves active ReusableListView__mdt records based on object API name, record type, and app name
     * @param objectApiName The API name of the object to filter list views by (required)
     * @param recordType The record type name to filter list views by (required)
     * @param appName The app name to filter list views by (required)
     * @return List<ReusableListView__mdt> List of active list view metadata records
     * @throws AuraHandledException if any parameter is null or blank
     */
    
     @TestVisible
     private static List<ReusableListView__mdt> reusableListViewsMdt;

    @AuraEnabled(cacheable=true)
    public static List<ReusableListView__mdt> getActiveListViews(Map<String, Object> params) {
        String objectApiName;
        String recordType;
        String appName;
        
        try {
            TstUtil.forceException('getActiveListViewsException');
            Map<String, String> validatedParams = validateAndExtractParams(params);
            objectApiName = validatedParams.get('objectApiName');
            recordType = validatedParams.get('recordType');
            appName = validatedParams.get('appName');
            
            return queryListViews(objectApiName, recordType, appName);
        }
        catch (AuraHandledException e) {
            Nebula.Logger.error('Error in getActiveListViews - AuraHandledException: ' + e.getMessage())
                .addTag('ListViewSelector AuraHandlerError');
            throw e;
        }
        catch (Exception e) {
            Nebula.Logger.error('Error in getActiveListViews - Object: ' + objectApiName + 
                ', RecordType: ' + recordType + ', AppName: ' + appName + ' - ' + e.getMessage(), e)
                .addTag('ListViewSelector Error');
            Nebula.Logger.saveLog();
            AuraHandledException ahe = new AuraHandledException('Unable to load list views. Contact administrator.');
            ahe.setMessage('Unable to load list views. Contact administrator.');
            throw ahe;
        }
        finally {
            Nebula.Logger.saveLog();
        }
    }

    private static Map<String, String> validateAndExtractParams(Map<String, Object> params) {

        String objectApiName = (String) params.get('objectName');
        if (String.isBlank(objectApiName)) {
            Nebula.Logger.error('Error in ListViewSelector - objectName cannot be blank')
                .addTag('ListViewSelector Empty ObjectName');
            AuraHandledException ahe = new AuraHandledException('Atleast Object Name parameter is required');
            ahe.setMessage('Atleast Object Name parameter is required');
            throw ahe;
        }

        return new Map<String, String>{
            'objectApiName' => String.escapeSingleQuotes(objectApiName),
            'recordType' => String.escapeSingleQuotes((String) params.get('recordType')),
            'appName' => String.escapeSingleQuotes((String) params.get('appName'))
        };
    }

    private static List<ReusableListView__mdt> queryListViews(String objectApiName, String recordType, String appName) {
        String query = buildQuery(recordType, appName);
        Map<String, Object> bindVars = buildBindVars(objectApiName, recordType, appName);
        
        if(reusableListViewsMdt == null) {
            reusableListViewsMdt = Database.queryWithBinds(query, bindVars, AccessLevel.USER_MODE);
        }
        
        if(reusableListViewsMdt.isEmpty()) {
            Nebula.Logger.error('Error in ListViewSelector No List Views')
                .addTag('ListViewSelector No List Views');
            AuraHandledException ahe = new AuraHandledException('No list views configured for this context');
            ahe.setMessage('No list views configured for this context');
            throw ahe;
        }
        return reusableListViewsMdt;
    }

    private static String buildQuery(String recordType, String appName) {
        String query = 'SELECT Id, MasterLabel, DeveloperName, ObjectApiName__c, AppName__c, Title__c, ' +
            'IconName__c, RecordTypeName__c, RecordsPerPage__c, FieldstoDisplay__c, ' +
            'FilterCriteria__c, OrderCriteria__c, EnableSearch__c, EnableRowSelection__c, ' +
            'RowActions__c, SortOrder__c, Default__c, IsActive__c ' +
            'FROM ReusableListView__mdt ' +
            'WHERE ObjectApiName__c = :sanitizedObjectApiName ';

        if(String.isNotBlank(recordType)) {
            query += 'AND RecordTypeName__c = :sanitizedRecordType ';
        }
        if(String.isNotBlank(appName)) {
            query += 'AND AppName__c = :sanitizedAppName ';
        }
        query += 'AND IsActive__c = true ORDER BY SortOrder__c ASC NULLS LAST, DeveloperName ASC';
        
        return query;
    }

    private static Map<String, Object> buildBindVars(String objectApiName, String recordType, String appName) {
        Map<String, Object> bindVars = new Map<String, Object>{ 'sanitizedObjectApiName' => objectApiName };
        
        if(String.isNotBlank(recordType)) {
            bindVars.put('sanitizedRecordType', recordType);
        }
        if(String.isNotBlank(appName)) {
            bindVars.put('sanitizedAppName', appName);
        }
        
        return bindVars;
    }
}