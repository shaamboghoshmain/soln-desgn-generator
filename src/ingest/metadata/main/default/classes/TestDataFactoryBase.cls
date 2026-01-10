@isTest
@namespaceAccessible
public class TestDataFactoryBase extends ItestFrameWork {

    public void populateCodeSetBundle(Map<String, Object> args) {
        // Set default values for CodeSetBundle__c
        this.builder.put('Name', 'Test Code Set Bundle');

        if(args.containsKey('Name')) {
            this.builder.put('Name', (String)args.get('Name'));
        }

        if(args.containsKey('ExternalID__c')) {
            this.builder.put('ExternalID__c', (String)args.get('ExternalID__c'));
        }
        
        return;
    }

    public void populateCodeSetBundleGroup(Map<String, Object> args) {
        // Set default values for CodeSetBundleGroup__c
        this.builder.put('ValueSetID__c', (String) FflibIdGenerator.generate(CodeSetBundleGroup__c.SObjectType));
        this.builder.put('CurrentVersion__c', true);
        this.builder.put('CodeSetBundle__c', (String) FflibIdGenerator.generate(CodeSetBundle.SObjectType));
        
        // Handle custom ValueSetID if provided
        if(args.containsKey('valueSetId')) {
            this.builder.put('ValueSetID__c', (String)args.get('valueSetId'));
        }
        // Handle custom CurrentVersion flag if provided
        if(args.containsKey('currentVersion')) {
            this.builder.put('CurrentVersion__c', (Boolean)args.get('currentVersion'));
        }
        
        // Handle custom CodeSetBundle if provided
        if(args.containsKey('codeSetBundle')) {
            this.builder.put('CodeSetBundle__c', (Id)args.get('codeSetBundle'));
        }
        
        // Handle related CodeSetBundle ID if provided
        if(args.containsKey('codeSetBundleId')) {
            this.builder.put('CodeSetBundle__c', (Id)args.get('codeSetBundleId'));
        }
        
        return;
    }
    
    @namespaceAccessible
    public void populateCodeSet(Map<String, Object> args){

        this.builder.put('Name', 'TestCS');
        this.builder.put('Code', 'TH');
        if(args.containsKey('Name')) {
          this.builder.put('Name', (String)args.get('Name'));
        }
        if(args.containsKey('Code')) {
          this.builder.put('Code', (String)args.get('Code'));
        }
        if(args.containsKey('IsActive')) {
          this.builder.put('IsActive', (Boolean)args.get('IsActive'));
        }
        
        return;
    }
    
    /**
     * @description Method to generate Test Data for Feature__c Template
     * @param args
     */
    public void populateFeatureTemplate(Map<String, Object> args) {
        // Set default values for Feature__c
        this.builder.put('Name', 'Feature Template 1');
        this.builder.put('FeatureAPIName__c', 'FeatureTemplate1');
        this.builder.put('Description__c', 'Feature Template Description');
        this.builder.put('IsPublicGroupFeature__c', TRUE);
        this.builder.put('FeatureTemplate__c', null);
        this.builder.put('IsTemplate__c', TRUE);
        this.builder.put('MarketSegment__c', 'Primary Care');
        this.builder.put('ParentFeature__c', null);
        this.builder.put('PermissionSetAPINames__c', '');
        this.builder.put('PublicGroupID__c', '');
        this.builder.put('TenantID__c', null);
        this.builder.put('GroupLevel1__c', '');
        this.builder.put('GroupLevel2__c', '');
        this.builder.put('GroupLevel2Description__c', '');
        this.builder.put('GroupLevel2Category__c', '');

        if(args.containsKey('setGroup')) {
            this.builder.put('GroupLevel1__c', 'Test');
            this.builder.put('GroupLevel2__c', 'Test');
            this.builder.put('GroupLevel2Description__c', 'Test');
            this.builder.put('GroupLevel2Category__c', 'Create');
        }

        if(args.containsKey('Name')) {
            this.builder.put('Name', (String)args.get('Name'));
        }

        if(args.containsKey('FeatureAPIName__c')) {
            this.builder.put('FeatureAPIName__c', (String)args.get('FeatureAPIName__c'));
        }
        if(args.containsKey('Description__c')) {
            this.builder.put('Description__c', (String)args.get('Description__c'));
        }
        if(args.containsKey('IsPublicGroupFeature__c')) {
            this.builder.put('IsPublicGroupFeature__c', (Boolean)args.get('IsPublicGroupFeature__c'));
        }
        if(args.containsKey('FeatureTemplate__c')) {
            this.builder.put('FeatureTemplate__c', (String)args.get('FeatureTemplate__c'));
        }
        if(args.containsKey('IsTemplate__c')) {
            this.builder.put('IsTemplate__c', (Boolean)args.get('IsTemplate__c'));
        }
        if(args.containsKey('MarketSegment__c')) {
            this.builder.put('MarketSegment__c', (String)args.get('MarketSegment__c'));
        }
        if(args.containsKey('ParentFeature__c')) {
            this.builder.put('ParentFeature__c', (String)args.get('ParentFeature__c'));
        }
        if(args.containsKey('PermissionSetAPINames__c')) {
            this.builder.put('PermissionSetAPINames__c', (String)args.get('PermissionSetAPINames__c'));
        }
        if(args.containsKey('PublicGroupID__c')) {
            this.builder.put('PublicGroupID__c', (String)args.get('PublicGroupID__c'));
        }
        if(args.containsKey('TenantID__c')) {
            this.builder.put('TenantID__c', (String)args.get('TenantID__c'));
        }
        if(args.containsKey('GroupLevel1__c')) {
            this.builder.put('GroupLevel1__c', (String)args.get('GroupLevel1__c'));
        }
        if(args.containsKey('GroupLevel2__c')) {
            this.builder.put('GroupLevel2__c', (String)args.get('GroupLevel2__c'));
        }
        if(args.containsKey('GroupLevel2Description__c')) {
            this.builder.put('GroupLevel2Description__c', (String)args.get('GroupLevel2Description__c'));
        }
        if(args.containsKey('GroupLevel2Category__c')) {
            this.builder.put('GroupLevel2Category__c', (String)args.get('GroupLevel2Category__c'));
        }
        return;
    }
    
    /**
     * @description Method to generate Test Data for Feature__c Template
     * @param args
     */
    public void populatePersonaTemplate(Map<String, Object> args) {
        // Set default values for Persona__c
        this.builder.put('Name', 'Persona Template 1');
        this.builder.put('PersonaAPIName__c', 'PersonaTemplate1');
        this.builder.put('Description__c', 'Persona Template Description');
        this.builder.put('PermissionSetGroupApiName__c', '');
        this.builder.put('IsTemplate__c', TRUE);
        this.builder.put('TenantID__c', null);

        if(args.containsKey('Name')) {
            this.builder.put('Name', (String)args.get('Name'));
        }
        if(args.containsKey('PersonaAPIName__c')) {
            this.builder.put('PersonaAPIName__c', (String)args.get('PersonaAPIName__c'));
        }
        if(args.containsKey('Description__c')) {
            this.builder.put('Description__c', (String)args.get('Description__c'));
        }
        if(args.containsKey('PermissionSetGroupApiName__c')) {
            this.builder.put('PermissionSetGroupApiName__c', (String)args.get('PermissionSetGroupApiName__c'));
        }
        if(args.containsKey('IsTemplate__c')) {
            this.builder.put('IsTemplate__c', (Boolean)args.get('IsTemplate__c'));
        }
        if(args.containsKey('TenantID__c')) {
            this.builder.put('TenantID__c', (String)args.get('TenantID__c'));
        }
        
        return;
    }
     /**
     * @description Method to generate Test Data for Tenant__c
     * @param args Map containing field values to override defaults
     */
    public void populateTenant(Map<String, Object> args) {
        // Set default values for Tenant__c
        this.builder.put('Name', 'Test Tenant');
        this.builder.put('TenantID__c', 'TEST_TENANT_' + String.valueOf(System.currentTimeMillis()).substring(8));
        this.builder.put('MarketSegment__c', 'Primary Care');

        if(args.containsKey('Name')) {
            this.builder.put('Name', (String)args.get('Name'));
        }
        if(args.containsKey('TenantID__c')) {
            this.builder.put('TenantID__c', (String)args.get('TenantID__c'));
        }
        if(args.containsKey('MarketSegment__c')) {
            this.builder.put('MarketSegment__c', (String)args.get('MarketSegment__c'));
        }
        
        return;
    }

    /**
     * @description Method to populate PermissionSetGroup test data
     * @param args Map containing field values to override defaults
     */
    public void populatePermissionSetGroup(Map<String, Object> args) {
        // Set default values for PermissionSetGroup
        this.builder.put('MasterLabel', 'Test Permission Set Group');
        this.builder.put('DeveloperName', 'TestPermissionSetGroup');

        if(args.containsKey('MasterLabel')) {
            this.builder.put('MasterLabel', (String)args.get('MasterLabel'));
        }
        if(args.containsKey('DeveloperName')) {
            this.builder.put('DeveloperName', (String)args.get('DeveloperName'));
        }
        if(args.containsKey('Description')) {
            this.builder.put('Description', (String)args.get('Description'));
        }
        
        return;
    }

    /**
     * @description Method to populate Persona__c test data
     * @param args Map containing field values to override defaults
     */
    public void populatePersona(Map<String, Object> args) {
        // Set default values for Persona__c
        this.builder.put('Name', 'Test Persona');
        this.builder.put('PersonaAPIName__c', 'TEST_PERSONA');

        if(args.containsKey('Name')) {
            this.builder.put('Name', (String)args.get('Name'));
        }
        if(args.containsKey('PersonaAPIName__c')) {
            this.builder.put('PersonaAPIName__c', (String)args.get('PersonaAPIName__c'));
        }
        if(args.containsKey('TenantID__c')) {
            this.builder.put('TenantID__c', (Id)args.get('TenantID__c'));
        }
        
        return;
    }

    /**
     * @description Method to populate UserPersona__c test data
     * @param args Map containing field values to override defaults
     */
    public void populateUserPersona(Map<String, Object> args) {
        // Set default values for UserPersona__c
        this.builder.put('Name', 'Test User Persona');
        this.builder.put('Status__c', 'Completed');
        this.builder.put('User__c', null);
        this.builder.put('Persona__c', null);
        this.builder.put('PersonAccount__c', null);

        if(args.containsKey('Name')) {
            this.builder.put('Name', (String)args.get('Name'));
        }
        if(args.containsKey('Status__c')) {
            this.builder.put('Status__c', (String)args.get('Status__c'));
        }
        if(args.containsKey('User__c')) {
            this.builder.put('User__c', (Id)args.get('User__c'));
        }
        if(args.containsKey('Persona__c')) {
            this.builder.put('Persona__c', (Id)args.get('Persona__c'));
        }
        if(args.containsKey('PersonAccount__c')) {
            this.builder.put('PersonAccount__c', (Id)args.get('PersonAccount__c'));
        }
        if(args.containsKey('TenantID__c')) {
            this.builder.put('TenantID__c', (Id)args.get('TenantID__c'));
        }
        
        return;
    }

    /* @description Method to populate Person Account test data
     * @param args Map containing field values to override defaults
     */
    @namespaceAccessible
    public void populatePersonAccount(Map<String, Object> args) {
        if(!args.containsKey('PersonAccount')){
            return;
        }
        this.builder.put('FirstName', 'John');
        this.builder.put('LastName', 'Doe');
        this.builder.put('PersonEmail', 'john.doe@example.com');
        this.builder.put('PersonMobilePhone', '+1234567890');
        this.builder.put('PreferredName__pc', 'Johnny');

        this.builder.put('RecordTypeId', Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('User').getRecordTypeId());
        if(args.containsKey('RecordTypeId')){
            this.builder.put('RecordTypeId', (Id)args.get('RecordTypeId'));
        }
    }

    /**
     * @description Populate Account test data with default and custom values
     * @param args Map containing custom field values
     */
    @namespaceAccessible
    public void populateAccount(Map<String, Object> args) {
        // Set default values for Account

        if(args.containsKey('PersonAccount')){
            return;
        }

        this.builder.put('Type', 'Other');
        this.builder.put('Industry', 'Healthcare');

        // Handle custom values
        if (args.containsKey('Type')) {
            this.builder.put('Type', (String) args.get('Type'));
        }
        
        if (args.containsKey('Industry')) {
            this.builder.put('Industry', (String) args.get('Industry'));
        }
        
        if (args.containsKey('RecordTypeId')) {
            this.builder.put('RecordTypeId', (Id) args.get('RecordTypeId'));
        }
        
        // Billing Address fields
        if (args.containsKey('BillingStreet')) {
            this.builder.put('BillingStreet', (String) args.get('BillingStreet'));
        }
        
        if (args.containsKey('BillingCity')) {
            this.builder.put('BillingCity', (String) args.get('BillingCity'));
        }
        
        if (args.containsKey('BillingState')) {
            this.builder.put('BillingState', (String) args.get('BillingState'));
        }
        
        if (args.containsKey('BillingPostalCode')) {
            this.builder.put('BillingPostalCode', (String) args.get('BillingPostalCode'));
        }
        
        if (args.containsKey('BillingCountry')) {
            this.builder.put('BillingCountry', (String) args.get('BillingCountry'));
        }
        
        // Shipping Address fields
        if (args.containsKey('ShippingStreet')) {
            this.builder.put('ShippingStreet', (String) args.get('ShippingStreet'));
        }
        
        if (args.containsKey('ShippingCity')) {
            this.builder.put('ShippingCity', (String) args.get('ShippingCity'));
        }
        
        if (args.containsKey('ShippingState')) {
            this.builder.put('ShippingState', (String) args.get('ShippingState'));
        }
        
        if (args.containsKey('ShippingPostalCode')) {
            this.builder.put('ShippingPostalCode', (String) args.get('ShippingPostalCode'));
        }
        
        if (args.containsKey('ShippingCountry')) {
            this.builder.put('ShippingCountry', (String) args.get('ShippingCountry'));
        }

        if (args.containsKey('TenantID__c')) {
            this.builder.put('TenantID__c', (String) args.get('TenantID__c'));
        }
        
        if (args.containsKey('Email__c')) {
            this.builder.put('Email__c', (String) args.get('Email__c'));
        }
        
        return;
    }

    /**
     * @description Populate ContactPointAddress test data with default and custom values
     * @param args Map containing custom field values
     */
    @namespaceAccessible
    public void populateContactPointAddress(Map<String, Object> args) {
        // Set default values for ContactPointAddress
        this.builder.put('Name', 'Test Address');
        this.builder.put('AddressType', 'Physical');
        this.builder.put('Street', '123 Test Street');
        this.builder.put('City', 'Melbourne');
        this.builder.put('State', 'VIC');
        this.builder.put('PostalCode', '3000');
        this.builder.put('Country', 'Australia');
        this.builder.put('IsPrimary', true);
        this.builder.put('ActiveFromDate', Date.today());

        // Handle ParentId (Account relationship)
        if (args.containsKey('ParentId')) {
            this.builder.put('ParentId', (Id) args.get('ParentId'));
        } else if (args.containsKey('generateParentId')) {
            // Use FflibIdGenerator for mock Account ID
            this.builder.put('ParentId', (String) FflibIdGenerator.generate(Account.SObjectType));
        }

        // Handle custom values
        if (args.containsKey('Name')) {
            this.builder.put('Name', (String) args.get('Name'));
        }
        
        if (args.containsKey('AddressType')) {
            this.builder.put('AddressType', (String) args.get('AddressType'));
        }
        
        if (args.containsKey('Street')) {
            this.builder.put('Street', (String) args.get('Street'));
        }
        
        if (args.containsKey('City')) {
            this.builder.put('City', (String) args.get('City'));
        }
        
        if (args.containsKey('State')) {
            this.builder.put('State', (String) args.get('State'));
        }
        
        if (args.containsKey('PostalCode')) {
            this.builder.put('PostalCode', (String) args.get('PostalCode'));
        }
        
        if (args.containsKey('Country')) {
            this.builder.put('Country', (String) args.get('Country'));
        }
        
        if (args.containsKey('IsPrimary')) {
            this.builder.put('IsPrimary', (Boolean) args.get('IsPrimary'));
        }
        
        if (args.containsKey('ActiveFromDate')) {
            this.builder.put('ActiveFromDate', (Date) args.get('ActiveFromDate'));
        }
        
        if (args.containsKey('ActiveToDate')) {
            this.builder.put('ActiveToDate', (Date) args.get('ActiveToDate'));
        }
        
        return;
    }

    public void populateContactPointEmail(Map<String, Object> args) {
        // Set default values for ContactPointEmail
        // Note: Name field is auto-populated by Salesforce and cannot be set manually
        this.builder.put('EmailAddress', 'test@example.com');
        this.builder.put('UsageType', 'work');
        this.builder.put('IsPrimary', true);
        this.builder.put('ActiveFromDate', Date.today());
        this.builder.put('PreferenceRank', 1);

        // Handle ParentId (Account relationship)
        if (args.containsKey('ParentId')) {
            this.builder.put('ParentId', (Id) args.get('ParentId'));
        } else if (args.containsKey('generateParentId')) {
            this.builder.put('ParentId', (String) FflibIdGenerator.generate(Account.SObjectType));
        }

        // Handle TenantID__c lookup
        if (args.containsKey('TenantID__c')) {
            this.builder.put('TenantID__c', (Id) args.get('TenantID__c'));
        }
        
        if (args.containsKey('EmailAddress')) {
            this.builder.put('EmailAddress', (String) args.get('EmailAddress'));
        }
        
        if (args.containsKey('UsageType')) {
            this.builder.put('UsageType', (String) args.get('UsageType'));
        }
        
        if (args.containsKey('IsPrimary')) {
            this.builder.put('IsPrimary', (Boolean) args.get('IsPrimary'));
        }
        
        if (args.containsKey('ActiveFromDate')) {
            this.builder.put('ActiveFromDate', (Date) args.get('ActiveFromDate'));
        }
        
        if (args.containsKey('ActiveToDate')) {
            this.builder.put('ActiveToDate', (Date) args.get('ActiveToDate'));
        }
        
        if (args.containsKey('PreferenceRank')) {
            this.builder.put('PreferenceRank', (Integer) args.get('PreferenceRank'));
        }
        
        return;
    }

    public void populateContactPointPhone(Map<String, Object> args) {
        // Set default values for ContactPointPhone
        this.builder.put('TelephoneNumber', '0398765000');
        this.builder.put('UsageType', 'work');
        this.builder.put('IsPrimary', true);
        this.builder.put('ActiveFromDate', Date.today());
        this.builder.put('PreferenceRank', 1);
        this.builder.put('IsSmsCapable', false);
        this.builder.put('IsFaxCapable', false);
        this.builder.put('IsBusinessPhone', true);
        this.builder.put('IsPersonalPhone', false);

        // Handle ParentId (Account relationship)
        if (args.containsKey('ParentId')) {
            this.builder.put('ParentId', (Id) args.get('ParentId'));
        } else if (args.containsKey('generateParentId')) {
            this.builder.put('ParentId', (String) FflibIdGenerator.generate(Account.SObjectType));
        }

        // Handle TenantID__c lookup
        if (args.containsKey('TenantID__c')) {
            this.builder.put('TenantID__c', (Id) args.get('TenantID__c'));
        }
        
        if (args.containsKey('TelephoneNumber')) {
            this.builder.put('TelephoneNumber', (String) args.get('TelephoneNumber'));
        }
        
        if (args.containsKey('UsageType')) {
            this.builder.put('UsageType', (String) args.get('UsageType'));
        }
        
        if (args.containsKey('IsPrimary')) {
            this.builder.put('IsPrimary', (Boolean) args.get('IsPrimary'));
        }
        
        if (args.containsKey('ActiveFromDate')) {
            this.builder.put('ActiveFromDate', (Date) args.get('ActiveFromDate'));
        }
        
        if (args.containsKey('ActiveToDate')) {
            this.builder.put('ActiveToDate', (Date) args.get('ActiveToDate'));
        }
        
        if (args.containsKey('PreferenceRank')) {
            this.builder.put('PreferenceRank', (Integer) args.get('PreferenceRank'));
        }
        
        if (args.containsKey('IsSmsCapable')) {
            this.builder.put('IsSmsCapable', (Boolean) args.get('IsSmsCapable'));
        }
        
        if (args.containsKey('IsFaxCapable')) {
            this.builder.put('IsFaxCapable', (Boolean) args.get('IsFaxCapable'));
        }
        
        if (args.containsKey('IsBusinessPhone')) {
            this.builder.put('IsBusinessPhone', (Boolean) args.get('IsBusinessPhone'));
        }
        
        if (args.containsKey('IsPersonalPhone')) {
            this.builder.put('IsPersonalPhone', (Boolean) args.get('IsPersonalPhone'));
        }
        
        if (args.containsKey('SystemType__c')) {
            this.builder.put('SystemType__c', (String) args.get('SystemType__c'));
        }
        
        return;
    }

    public void populateHealthcareProvider(Map<String, Object> args) {
        this.builder.put('Name', 'Test Healthcare Provider');
        this.builder.put('Status', 'Active');
        this.builder.put('EffectiveFrom', Date.today());
        if(args.containsKey('AccountId')){
            this.builder.put('AccountId', (Id)args.get('AccountId'));
        }
        if(args.containsKey('Status')){
            this.builder.put('Status', (String)args.get('Status'));
        }
        if(args.containsKey('Name')){
            this.builder.put('Name', (String)args.get('Name'));
        }
        if(args.containsKey('EffectiveFrom')){
            this.builder.put('EffectiveFrom', (Date)args.get('EffectiveFrom'));
        }
        if(args.containsKey('TenantID__c')){
            this.builder.put('TenantID__c', (String)args.get('TenantID__c'));
        }
    }

    public void populateHealthcareFacility(Map<String, Object> args) {
        this.builder.put('Name', 'Test Healthcare Facility');
        if(args.containsKey('AccountId')){
            this.builder.put('AccountId', (Id)args.get('AccountId'));
        }
        if(args.containsKey('Name')){
            this.builder.put('Name', (String)args.get('Name'));
        }
        if(args.containsKey('TenantID__c')){
            this.builder.put('TenantID__c', (String)args.get('TenantID__c'));
        }
    }

    public void populateHealthcarePractitionerFacility(Map<String, Object> args) {
        this.builder.put('Name', 'Test Healthcare Practitioner Facility');
        if(args.containsKey('AccountId')){
            this.builder.put('AccountId', (Id)args.get('AccountId'));
        }
        if(args.containsKey('HealthcareProviderId')){
            this.builder.put('HealthcareProviderId', (Id)args.get('HealthcareProviderId'));
        }
        if(args.containsKey('HealthcareFacilityId')){
            this.builder.put('HealthcareFacilityId', (Id)args.get('HealthcareFacilityId'));
        }
        if(args.containsKey('IsActive')){
            this.builder.put('IsActive', (Boolean)args.get('IsActive'));
        }
        if(args.containsKey('EffectiveFrom')){
            this.builder.put('EffectiveFrom', (Date)args.get('EffectiveFrom'));
        }
        if(args.containsKey('TenantID__c')){
            this.builder.put('TenantID__c', (String)args.get('TenantID__c'));
        }
    }

    /**
     * @description Method to generate Test Data for IdentifierConfiguration__c
     * @param args Map containing field values to override defaults
     */
    public void populateIdentifierConfiguration(Map<String, Object> args) {
        // Set default values for IdentifierConfiguration__c
        this.builder.put('Name', 'Test Identifier Config');
        this.builder.put('IdType__c', 'Medicare');
        this.builder.put('IdSubType__c', null);
        this.builder.put('Active__c', TRUE);
        this.builder.put('DisplayDefault__c', TRUE);
        this.builder.put('DisplayObject__c', null);
        this.builder.put('Verify__c', FALSE);
        this.builder.put('Retrieve__c', FALSE);
        this.builder.put('DisplayOrder__c', 1);
        this.builder.put('IdTypeCode__c', null);

        // Override defaults with provided args
        if(args.containsKey('Name')) {
            this.builder.put('Name', (String)args.get('Name'));
        }
        if(args.containsKey('IdType__c')) {
            this.builder.put('IdType__c', (String)args.get('IdType__c'));
        }
        if(args.containsKey('IdSubType__c')) {
            this.builder.put('IdSubType__c', (String)args.get('IdSubType__c'));
        }
        if(args.containsKey('Active__c')) {
            this.builder.put('Active__c', (Boolean)args.get('Active__c'));
        }
        if(args.containsKey('DisplayDefault__c')) {
            this.builder.put('DisplayDefault__c', (Boolean)args.get('DisplayDefault__c'));
        }
        if(args.containsKey('DisplayObject__c')) {
            this.builder.put('DisplayObject__c', (String)args.get('DisplayObject__c'));
        }
        if(args.containsKey('Verify__c')) {
            this.builder.put('Verify__c', (Boolean)args.get('Verify__c'));
        }
        if(args.containsKey('Retrieve__c')) {
            this.builder.put('Retrieve__c', (Boolean)args.get('Retrieve__c'));
        }
        if(args.containsKey('DisplayOrder__c')) {
            this.builder.put('DisplayOrder__c', (Integer)args.get('DisplayOrder__c'));
        }
        if(args.containsKey('IdentifierConfigType__c')) {
            this.builder.put('IdentifierConfigType__c', (String)args.get('IdentifierConfigType__c'));
        }
        if(args.containsKey('IdTypeCode__c')) {
            this.builder.put('IdTypeCode__c', (Id)args.get('IdTypeCode__c'));
        }

        return;
    }

    /**
     * @description Method to generate Test Data for IdentifierConfigurationField__c
     * @param args Map containing field values to override defaults
     */
    public void populateIdentifierConfigurationField(Map<String, Object> args) {
        // Set default values for IdentifierConfigurationField__c
        this.builder.put('Name', 'Test Field');
        this.builder.put('TargetField__c', 'IdValue');
        this.builder.put('DataType__c', 'Text');
        this.builder.put('MaxLength__c', null);
        this.builder.put('MinLength__c', null);
        this.builder.put('MandatoryValidation__c', FALSE);
        this.builder.put('Active__c', TRUE);
        this.builder.put('DisplayOrder__c', 1);
        this.builder.put('DisplayFormat__c', null);
        this.builder.put('Placeholder__c', null);

        // Override defaults with provided args
        if(args.containsKey('Name')) {
            this.builder.put('Name', (String)args.get('Name'));
        }
        if(args.containsKey('IdentifierConfiguration__c')) {
            this.builder.put('IdentifierConfiguration__c', (Id)args.get('IdentifierConfiguration__c'));
        }
        if(args.containsKey('TargetField__c')) {
            this.builder.put('TargetField__c', (String)args.get('TargetField__c'));
        }
        if(args.containsKey('DataType__c')) {
            this.builder.put('DataType__c', (String)args.get('DataType__c'));
        }
        if(args.containsKey('MaxLength__c')) {
            this.builder.put('MaxLength__c', (Integer)args.get('MaxLength__c'));
        }
        if(args.containsKey('MinLength__c')) {
            this.builder.put('MinLength__c', (Integer)args.get('MinLength__c'));
        }
        if(args.containsKey('MandatoryValidation__c')) {
            this.builder.put('MandatoryValidation__c', (Boolean)args.get('MandatoryValidation__c'));
        }
        if(args.containsKey('Active__c')) {
            this.builder.put('Active__c', (Boolean)args.get('Active__c'));
        }
        if(args.containsKey('DisplayOrder__c')) {
            this.builder.put('DisplayOrder__c', (Integer)args.get('DisplayOrder__c'));
        }
        if(args.containsKey('DisplayFormat__c')) {
            this.builder.put('DisplayFormat__c', (String)args.get('DisplayFormat__c'));
        }
        if(args.containsKey('Placeholder__c')) {
            this.builder.put('Placeholder__c', (String)args.get('Placeholder__c'));
        }

        return;
    }

    /**
     * @description Method to call Test Data for Identifier
     * @param args Map containing field values to override defaults
     * @param action Action to perform
     */
    public void populateIdentifier(Map<String, Object> args) {
        
        if(args.containsKey('ParentRecordId')){
            this.builder.put('ParentRecordId', (Id)args.get('ParentRecordId'));
        }
        if(args.containsKey('IdValue')){
            this.builder.put('IdValue', (String)args.get('IdValue'));
        }
        if(args.containsKey('RecordTypeId')){
            this.builder.put('RecordTypeId', (Id)args.get('RecordTypeId'));
        }
        if(args.containsKey('TenantID__c')){
            this.builder.put('TenantID__c', (Id)args.get('TenantID__c'));
        }
        if(args.containsKey('Status__c')){
            this.builder.put('Status__c', (String)args.get('Status__c'));
        }
        if(args.containsKey('IdTypeId')){
            this.builder.put('IdTypeId', (Id)args.get('IdTypeId'));
        }
        if(args.containsKey('RecordTypeId')){
            this.builder.put('RecordTypeId', (Id)args.get('RecordTypeId'));
        }
        if(args.containsKey('Type__c')){
            this.builder.put('Type__c', (String)args.get('Type__c'));
        }
        return;
    }
   

    /**
     * @description Method to populate PersonName test data
     * @param args Map containing field values to override defaults
     */
    public void populatePersonName(Map<String, Object> args) {
        // Set default values for PersonName
        this.builder.put('FirstName', 'Test');
        this.builder.put('LastName', 'PersonName');
        this.builder.put('MiddleName__c', null);
        this.builder.put('Prefix', null);
        this.builder.put('NameUsageType', 'Official');
        this.builder.put('FullName', null); // Will be populated by PersonNameHelper
        this.builder.put('SourceSystem', 'Self Managed');
        
        // ParentRecordId should be provided - if not, generate a mock Account ID
        if(!args.containsKey('ParentRecordId')) {
            this.builder.put('ParentRecordId', FflibIdGenerator.generate(Account.SObjectType));
        }
        
        // TenantID__c should be provided - if not, create a default tenant
        if(!args.containsKey('TenantID__c')) {
            // Create a default tenant if none provided
            Tenant__c defaultTenant = new Tenant__c(
                Name = 'Default PersonName Test Tenant',
                TenantID__c = 'PN_TEST_' + String.valueOf(Math.random()).substring(2, 8),
                MarketSegment__c = 'Primary Care',
                OwnerId = UserInfo.getUserId()
            );
            insert defaultTenant;
            this.builder.put('TenantID__c', defaultTenant.Id);
        }

        if(args.containsKey('FirstName')) {
            this.builder.put('FirstName', (String)args.get('FirstName'));
        }
        if(args.containsKey('LastName')) {
            this.builder.put('LastName', (String)args.get('LastName'));
        }
        if(args.containsKey('MiddleName__c')) {
            this.builder.put('MiddleName__c', (String)args.get('MiddleName__c'));
        }
        if(args.containsKey('Prefix')) {
            this.builder.put('Prefix', (String)args.get('Prefix'));
        }
        if(args.containsKey('NameUsageType')) {
            this.builder.put('NameUsageType', (String)args.get('NameUsageType'));
        }
        if(args.containsKey('FullName')) {
            this.builder.put('FullName', (String)args.get('FullName'));
        }
        if(args.containsKey('SourceSystem')) {
            this.builder.put('SourceSystem', (String)args.get('SourceSystem'));
        }
        if(args.containsKey('ParentRecordId')) {
            this.builder.put('ParentRecordId', (Id)args.get('ParentRecordId'));
        }
        if(args.containsKey('TenantID__c')) {
            this.builder.put('TenantID__c', (Id)args.get('TenantID__c'));
        }
        
        return;
    }
     /**
     * @description Method to call Test data generation methods
     * @param action
     * @param args
     */
    @namespaceAccessible
    public override Object call(String action, Map<String, Object> args) {
        switch on action {
               when 'populateCodeSetBundleGroup' {
                this.populateCodeSetBundleGroup(args);
               }
               when 'populateTenant' {
                this.populateTenant(args);
               }
			   when 'populateCodeSetBundle' {
                this.populateCodeSetBundle(args);       
               }
               when 'populateCodeSet' {
                this.populateCodeSet(args);       
               }
               when 'populateFeatureTemplate' {
                this.populateFeatureTemplate(args);       
               }
               when 'populatePersonaTemplate' {
                this.populatePersonaTemplate(args);       
               }
               when 'populatePermissionSetGroup' {
                this.populatePermissionSetGroup(args);       
               }
               when 'populatePersona' {
                this.populatePersona(args);       
               }
               when 'populateUserPersona' {
                this.populateUserPersona(args);       
               }
               when 'populatePersonAccount' {
                this.populatePersonAccount(args);       
               }
               when 'populateAccount' {
                this.populateAccount(args);       
               }
               when 'populateContactPointAddress' {
                this.populateContactPointAddress(args);       
               }
               when 'populateContactPointEmail' {
                this.populateContactPointEmail(args);       
               }
               when 'populateContactPointPhone' {
                this.populateContactPointPhone(args);       
               }
               when 'populateHealthcareProvider' {
                this.populateHealthcareProvider(args);       
               }
               when 'populateHealthcareFacility' {
                this.populateHealthcareFacility(args);       
               }
               when 'populateHealthcarePractitionerFacility' {
                this.populateHealthcarePractitionerFacility(args);       
               }
               when 'populateIdentifierConfiguration' {
                this.populateIdentifierConfiguration(args);       
               }
               when 'populateIdentifierConfigurationField' {
                this.populateIdentifierConfigurationField(args);       
               }
               when 'populateIdentifier' {
                this.populateIdentifier(args);       
               }
               when 'populatePersonName' {
                this.populatePersonName(args);       
               }
        }
        return this;
    }
}