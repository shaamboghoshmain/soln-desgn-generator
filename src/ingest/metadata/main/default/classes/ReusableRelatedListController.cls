/**
 * @description : Class to call from reusable related list lwc component to get related records by formaing dynamic soql 
 * based on the parameter provided by admin for reusable related list lwc component
 * @see ReusableRelatedListController
 */
@namespaceAccessible
public with sharing class ReusableRelatedListController {
/* @param parentId : Id of the parent record
 * @param childObjectApiName : API name of the child object
 * @param relationshipField : Field on the child object that is the relationship to the parent
 * @param fields : Fields to return from the child object
 * @param sortBy : Field to sort by
 * @param sortDirection : Direction to sort by
 * @param maxRecords : Maximum number of records to return
 * @param recordTypeFilter : Record type filter
 * @return List of SObject*/
    @AuraEnabled
    public static List<SObject> getRelatedRecords(
        Id parentId,
        String childObjectApiName,
        String relationshipField,
        String fields,
        String sortBy,
        String sortDirection,
        String recordTypeFilter
    ) {
        String strChildObjectApiName = String.isNotBlank(childObjectApiName) ? String.escapeSingleQuotes(childObjectApiName) : '';
        String strRelationshipField = String.isNotBlank(relationshipField) ? String.escapeSingleQuotes(relationshipField) : '';
        String strFields = String.isNotBlank(fields) ? String.escapeSingleQuotes(fields) : '';
        String strSortBy = String.isNotBlank(sortBy) ? String.escapeSingleQuotes(sortBy) : '';
        String strSortDirection = String.isNotBlank(sortDirection) ? String.escapeSingleQuotes(sortDirection) : '';
        String strRecordTypeFilter = String.isNotBlank(recordTypeFilter) ? String.escapeSingleQuotes(recordTypeFilter) : '';
        if (String.isBlank(strChildObjectApiName) || String.isBlank(strRelationshipField) || String.isBlank(strFields)) {
            return new List<SObject>();
        }

        String soql = 'SELECT Id,' + strFields  + 
                      ' FROM ' + strChildObjectApiName +
                      ' WHERE ' + strRelationshipField + ' =: ParentId';
        if (String.isNotBlank(strRecordTypeFilter)) {
            soql += ' AND RecordType.DeveloperName = :strRecordTypeFilter';
        }

        if (!String.isBlank(strSortBy)) {
            soql += ' ORDER BY ' + strSortBy + ' ' + (String.isNotBlank(strSortDirection) ? strSortDirection : 'ASC');
        }        
        String queryToReturn = String.escapeSingleQuotes(soql); 
        return Database.query(queryToReturn);
    } 
}