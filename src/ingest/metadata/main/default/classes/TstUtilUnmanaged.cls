@isTest
@namespaceAccessible
public without sharing class TstUtilUnmanaged implements Callable {

    /**
     * @description Creates a permission set for CRU access to Tenant__c object.
     * The permission set is intended for use in test contexts where CRU access is required on the Tenant__c object.
     * @return The created PermissionSet record.
     */
    private PermissionSet createTenantAccessPS(){
        //CRU access permissions for Tenant__c
        Map<String, Boolean> tenantPermissions = new Map<String, Boolean>{
			'read' => true,
			'create' => true,
			'edit' => true,
			'delete' => false,        // No delete access
			'viewAll' => false,        // cannot view all records
			'modifyAll' => false      // Cannot modify all records
		};

        PermissionSet ps = TstUtil.createPermissionSet('TenantAccessPS');
        // Add Tenant permissions
        TstUtil.addObjectPermissions(ps, 'th_dev__Tenant__c', tenantPermissions);
        TstUtil.addFieldPermissions(ps, 'th_dev__Tenant__c', 'th_dev__TenantID__c', new Map<String, Boolean>{'read' => true, 'edit' => true});
        return ps;
    }

    private PermissionSet createAccountContactAccessPS(){
        PermissionSet ps = TstUtil.createPermissionSet('AccountContactAccess');
        TstUtil.addObjectFullPermissions(ps,'Contact');
        TstUtil.addObjectFullPermissions(ps,'Account');
        TstUtil.addObjectFullPermissions(ps,'th_dev__Tenant__c');
        TstUtil.addObjectFullPermissions(ps,'th_dev__Feature__c');
        return ps;
    }

    
    /**
     * @description Creates a permission set for delete access along to Identifier object.
     * The permission set is intended for use in test contexts where CRU access is required on the Identifier object.
     * @return The created PermissionSet record.
     */
    private PermissionSet createIdentifierDeleteAccessPS(){
        //CRU access permissions for Tenant__c
        Map<String, Boolean> identifierPermissions = new Map<String, Boolean>{
			'read' => true,
			'create' => true,
			'edit' => true,
			'delete' => true,        // providing delete access
			'viewAll' => true,        // cannot view all records
			'modifyAll' => false      // Cannot modify all records
		};
		Map<String, Boolean> permissions = new Map<String, Boolean>{
			'read' => true,
			'create' => true,
			'edit' => true,          // Read-only for edits
			'delete' => false,        // No delete access
			'viewAll' => true,        // Can view all records
			'modifyAll' => false      // Cannot modify all records
		};

        PermissionSet ps = TstUtil.createPermissionSet('IdentifierDeletePS');
        // Add Tenant permissions
        TstUtil.addObjectReadPermissions(ps, 'Contact');
        TstUtil.addObjectPermissions(ps, 'Account', permissions);
        TstUtil.addObjectPermissions(ps, 'Identifier', identifierPermissions);        
        return ps; 
    }

   

    @namespaceAccessible
    public Object call(String action, Map<String, Object> args) {
        switch on action {
            when 'createTenantAccessPS' {
                // 'TenantAccessPS'
                return createTenantAccessPS();
            }
            when 'createAccountContactAccessPS' {
                // 'AccountContactAccess'
                return createAccountContactAccessPS();
            }
            when 'createIdentifierDeleteAccessPS' {
                // 'IdentifierDeleteAccess'
                return createIdentifierDeleteAccessPS();
            }
        }
        return null;
    }
}