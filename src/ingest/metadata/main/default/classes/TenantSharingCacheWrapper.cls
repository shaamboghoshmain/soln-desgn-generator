/**
 * @description Wrapper class for tenant sharing cache data
 * Contains tenant ID, default public group ID, record owner user ID, and last modified timestamp
 * @group Shared Code
 */
@namespaceAccessible
public class TenantSharingCacheWrapper {
    
    private String tenantId;
    private Id defaultPublicGroupId;
    private DateTime lastModified;
    private Id tenantRecordSFId;
    
    /**
     * @description Constructor for TenantSharingCacheWrapper
     * @param tenantId The tenant ID
     * @param groupId The default public group ID
     * @param ownerId The record owner user ID
     */
    @namespaceAccessible
    public TenantSharingCacheWrapper(String tenantId, Id groupId, Id tenantRecordSFId) {
        this.tenantId = tenantId;
        this.defaultPublicGroupId = groupId;
        this.lastModified = DateTime.now();
        this.tenantRecordSFId = tenantRecordSFId;
    }

     /**
     * @description Constructor for TenantSharingCacheWrapper
     * @param tenantId The tenant ID
     * @param groupId The default public group ID
     * @param ownerId The record owner user ID
     */
    @namespaceAccessible
    public TenantSharingCacheWrapper(String tenantId, Id tenantRecordSFId) {
        this.tenantId = tenantId;
        this.tenantRecordSFId = tenantRecordSFId;
        this.lastModified = DateTime.now();
    }

    /**
     * @description Getter for tenantId
     * @return String The tenant ID
     */
    @namespaceAccessible
    public String getTenantId() {
        return this.tenantId;
    }

    /**
     * @description Setter for tenantId
     * @param tenantId The tenant ID to set
     */
    @namespaceAccessible
    public void setTenantId(String tenantId) {
        this.tenantId = tenantId;
    }

    /**
     * @description Getter for defaultPublicGroupId
     * @return Id The default public group ID
     */
    @namespaceAccessible
    public Id getDefaultPublicGroupId() {
        return this.defaultPublicGroupId;
    }

    /**
     * @description Setter for defaultPublicGroupId
     * @param defaultPublicGroupId The default public group ID to set
     */
    @namespaceAccessible
    public void setDefaultPublicGroupId(Id defaultPublicGroupId) {
        this.defaultPublicGroupId = defaultPublicGroupId;
    }

    /**
     * @description Getter for lastModified
     * @return DateTime The last modified timestamp
     */
    @namespaceAccessible
    public DateTime getLastModified() {
        return this.lastModified;
    }

    /**
     * @description Setter for lastModified
     * @param lastModified The last modified timestamp to set
     */
    @namespaceAccessible
    public void setLastModified(DateTime lastModified) {
        this.lastModified = lastModified;
    }

    /**
     * @description Getter for tenantRecordSFId
     * @return Id The tenant record Salesforce ID
     */
    @namespaceAccessible
    public Id getTenantRecordSFId() {
        return this.tenantRecordSFId;
    }

    /**
     * @description Setter for tenantRecordSFId
     * @param tenantRecordSFId The tenant record Salesforce ID to set
     */
    @namespaceAccessible
    public void setTenantRecordSFId(Id tenantRecordSFId) {
        this.tenantRecordSFId = tenantRecordSFId;
    }

}