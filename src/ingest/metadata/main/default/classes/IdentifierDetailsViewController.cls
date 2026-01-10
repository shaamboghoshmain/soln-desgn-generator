/**
* @description  Controller class for the IdentifierDetailsView LWC component.
*               Handles record retrieval logic for a single Identifier record.
* @group        Shared Code
* @see          IdentifierDetailsView LWC
*/

public with sharing class IdentifierDetailsViewController {
    
    /**
    * @description  Returns an IdentifierResponseWrapper containing a single Identifier record.
    *               Also includes access information for the ParentRecord and returns a boolean
    *               indicating whether the user has access.
    *
    * @param        recordId   The Id of the Identifier record.
    * @return       `IdentifierResponseWrapper`  The wrapped response.
    */
    @AuraEnabled(cacheable=true)
    public static IdentifierResponseWrapper getIdentifierDetailsById(Id recordId) {
        try{
            if (recordId == null) {
                throw new AuraHandledException('Record Id Can not be null');
            }
            IdentifierResponseWrapper responseWrapper = new IdentifierResponseWrapper();
            Identifier idfRecord = new Identifier();
            idfRecord = [
                    SELECT 
                    Id,
                    Name,
                    RecordTypeId,
                    IdValue,
                    CreatedDate,
                    Status__c,
                    Type__c,
                    ParentRecordId,
                    ParentRecord.Name
                    FROM Identifier
                    WHERE Id = :recordId
                    WITH USER_MODE
                ];
                
                responseWrapper.idfRecord = idfRecord;
                responseWrapper.hasParentRecordAccess = idfRecord?.ParentRecordId != null ? checkRecordAccess(idfRecord.ParentRecordId) : false;
            return responseWrapper;
        } catch (AuraHandledException e) {
            // Re-throw AuraHandledException to preserve user-friendly message
            Nebula.Logger.error('Indentifer View Component failed with handled exception: ' + e.getMessage())
                .addTag('PRODA AuraHandled Error');
            throw e;
            
        } catch (Exception e) {
            // Handle unexpected errors
            String errorMessage = 'An unexpected error occurred during fetching the Identifier Record: ' + e.getMessage();
            Nebula.Logger.error(errorMessage, e).addTag('Identifier Unexpected Error');
            throw e;
            
        } finally {
            // Ensure all log entries are persisted
            Nebula.Logger.saveLog();
        }
    }
    
    
    /**
    * @description  Returns record access details for the current user based on the provided RecordId.
    *
    * @param        recordId   The Id of the Parent record.
    * @return       `Boolean`  true/false.
    */
    public static Boolean checkRecordAccess(Id recordId) {
        try {
            TstUtil.forceException('IdentifierParentAccessException');

            User currentUser = RecordSharingUtility.getCurrentUserWithTenantId();
            Id currentUserId = currentUser.Id;
            UserRecordAccess recordAccess = [SELECT RecordId, HasReadAccess FROM UserRecordAccess 
                                             WHERE RecordId = :recordId AND UserId = :currentUserId With USER_MODE];
            return recordAccess != null && recordAccess.HasReadAccess;
        }
        catch (Exception e) {
            Nebula.Logger.error('IdentifierDetailsViewController.checkRecordAccess: Unexpected Error - ' + e.getMessage(), e);
            Nebula.Logger.saveLog();
            return false;
        }
    }
    
    public class IdentifierResponseWrapper{
        @AuraEnabled public Identifier idfRecord;
        @AuraEnabled public Boolean hasParentRecordAccess;
    }
}