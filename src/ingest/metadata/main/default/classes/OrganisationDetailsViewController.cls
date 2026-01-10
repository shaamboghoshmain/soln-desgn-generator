@namespaceAccessible
public with sharing class OrganisationDetailsViewController {

    private static final String ADMIN_CONSOLE_ORGANISATION_SETUP_ACCESS_VIEW_ONLY = 'th_dev__AdminConsoleOrganisationSetupAccessViewOnlyMode';
    
    /**
     * @description Fetches Organisation Account details based on the provided record Id.
     * @param recordId The Id of the Organisation Account to fetch.
     * @return accRecord The Account record corresponding to the provided Id.
     */ 
    // @AuraEnabled(cacheable=true)
    // public static Account getOrganisationAccounts(String recordId) {
    //     Account accRecord = new Account();
    //     // if(recordId == null || recordId == ''){
    //     //      Nebula.Logger.error('Error : Record Id is null.' );
    //     //     throw new AuraHandledException('Record Id is null.');
    //     // }
    //     try {
    //         accRecord = [
    //             SELECT Id, Name, RecordType.DeveloperName, 
    //                    BillingStreet, BillingCity, BillingState, BillingPostalCode, BillingCountry,
    //                    ShippingStreet, ShippingCity, ShippingState, ShippingPostalCode, ShippingCountry,
    //                    Phone, Fax, Website, IsPersonAccount,
    //                    OrganisationCountry__r.Name, OrganisationType__r.Name,LegalName__c, Email__c
    //             FROM Account
    //             WHERE Id = :recordId AND RecordType.DeveloperName = 'Organisation'
    //             WITH USER_MODE 
    //             LIMIT 1
    //         ];
    //     } catch (Exception ex) {
    //         Nebula.Logger.error('Error retrieving organisation account: ' + ex.getMessage());
    //         throw new AuraHandledException('Error retrieving organisation account: ' + ex.getMessage());
    //     }
    //     return accRecord;
    // }
    
     @AuraEnabled(cacheable=true)
    public static Account getOrganisationAccounts(String recordId) {
        Account accRecord = new Account();
         
        try {

            TstUtil.forceException('getLoggedInUserAccountException');
            
            // Get current user's Tenant ID
            Id userId = UserInfo.getUserId();
            User currentUser = [
                SELECT TenantID__c 
                FROM User 
                WHERE Id = :userId 
                WITH SYSTEM_MODE
                LIMIT 1
            ];
            
            // Validate Tenant ID exists
            if (currentUser == null || String.isBlank(currentUser.TenantID__c)) {
                Nebula.Logger.warn('User does not have a Tenant ID assigned: ' + userId).addTag('getLoggedInUserAccount').addTag('Missing Tenant ID');
                return null;
            }
            List<Account> accounts = [
                SELECT Id, Name, RecordType.DeveloperName, 
                       BillingStreet, BillingCity, BillingState, BillingPostalCode, BillingCountry,
                       ShippingStreet, ShippingCity, ShippingState, ShippingPostalCode, ShippingCountry,
                       Phone, Fax, Website, IsPersonAccount,
                       OrganisationCountry__r.Name, OrganisationType__r.Name,LegalName__c, Email__c,TenantID__r.TenantID__c
                FROM Account
                WHERE TenantID__r.TenantID__c = :currentUser.TenantID__c AND RecordType.DeveloperName = 'Organisation'
                WITH SYSTEM_MODE 
                LIMIT 1
            ];
             
            if (accounts.isEmpty()) {
                Nebula.Logger.warn('No Organisation Account found for Tenant ID: ' + currentUser.TenantID__c).addTag('getLoggedInUserAccount').addTag('Account Not Found');
                 throw new AuraHandledException('No Record found');
            }

            Nebula.Logger.info('Successfully retrieved Organisation Account for user: ' + userId)
                .addTag('getLoggedInUserAccount');
    
            accRecord= accounts[0];
            
        } catch (Exception ex) {
            Nebula.Logger.error('Error retrieving logged-in user account: ' + ex.getMessage())
                .setExceptionDetails(ex)
                .addTag('getLoggedInUserAccount')
                .addTag('Error');
            throw new AuraHandledException('Error retrieving logged-in user account: ' + ex.getMessage());
        } finally {
            Nebula.Logger.saveLog();
        }
        return accRecord;
    }
    /**
     * @description Updates the provided Account record if the user has the required permission.
     * @param accountRecord The Account record to be updated.
     * @return String 'Success' if update is successful, otherwise 'failed'.
     */
   @AuraEnabled
    public static String updateAccount(Account accountRecord) {
        try {
            // Check if user has permission to update Account
            Database.update(accountRecord, AccessLevel.USER_MODE);
            return 'Success';
        } catch (DmlException dex) {
            Nebula.Logger.error('Error updating account: ' + dex.getMessage());
            throw new AuraHandledException('Error update Account : ' +dex.getMessage());
        }
    }

    @AuraEnabled(cacheable=true)
    public static List<RecordType> fetchRecordTypes(String objectName) {
        List<RecordType> recordTypeList = new List<RecordType>();
        try {
            // Test framework exception hook
            TstUtil.forceException('fetchRecordTypesException');
            
            recordTypeList = [
                SELECT Id, DeveloperName 
                FROM RecordType 
                WHERE SObjectType = :objectName 
                WITH USER_MODE
            ];
        } catch (Exception ex) {
            Nebula.Logger.error('Error fetching record types: ' + ex.getMessage());
        } finally {
            Nebula.Logger.saveLog();
        }
        return recordTypeList;
    }
   

    /**
     * @description Checks if the current user has the required permission.
     * @param 
     * @return Boolean True if the user has permission, otherwise False.
     */
    @AuraEnabled(cacheable=true)
    public static Boolean hasRequiredPermission() {
        try {
            // Test framework exception hook
            TstUtil.forceException('hasRequiredPermissionException');
            Nebula.Logger.info('hasRequiredPermission ' + FeatureManagement.checkPermission(ADMIN_CONSOLE_ORGANISATION_SETUP_ACCESS_VIEW_ONLY));
            return FeatureManagement.checkPermission(ADMIN_CONSOLE_ORGANISATION_SETUP_ACCESS_VIEW_ONLY);
             
        } catch (Exception e) {
            Nebula.Logger.warn('Permission check failed for ' + ADMIN_CONSOLE_ORGANISATION_SETUP_ACCESS_VIEW_ONLY + ': ' + e.getMessage());
            return false;
        } finally {
            Nebula.Logger.saveLog();
        }
    }

}