import { LightningElement, api, track, wire } from "lwc";

import { createLogger } from "nebula/logger";
import getOrganisationAccounts from "@salesforce/apex/OrganisationDetailsViewController.getOrganisationAccounts";
import fetchRecordTypes from '@salesforce/apex/OrganisationDetailsViewController.fetchRecordTypes';
import { refreshApex } from "@salesforce/apex";
import hasRequiredPermission from '@salesforce/apex/OrganisationDetailsViewController.hasRequiredPermission';
// import getLoggedInUserAccountId from '@salesforce/apex/OrganisationDetailsViewController.getLoggedInUserAccountId';
const numberZero = 0;
export default class OrganisationDetailsView extends LightningElement {
  @api recordId = "";
  @track accountData = {};
  @track isLoading = true;
  @track isError = false;
  @track wireAccountData;
  @track isEditMode = false;
  @track hasViewOnlyPermission = false;
  @track hasRendered= false;
  @track sectionsExpanded = [
    "NamesType",
    "AddressDetails",
    "ContactDetails",
    "Settings",
  ];
  
  identifiersConfig = {
    actionLabel: "New",
    actionName: "new_identifier",
    fields: "Name, IdValue, IdTypeId, EffectiveDate, th_dev__Status__c",
    objectApiName: "Identifier",
    relationshipField: "ParentRecordId",
    recordTypeFilter : "General",
  };
  deviceConfig = {
    actionLabel: "New Device",
    actionName: "New",
    fields: "Name, IdValue, th_dev__RANumber__c, EffectiveDate,th_dev__ExpiryDate__c, th_dev__Status__c",
    objectApiName: "Identifier",
    relationshipField: "ParentRecordId", 
    recordTypeFilter : "NonTerminology",
  };

  //recordTypeFilter:"NonTerminologyType",
  async logNebulaErrorLogs(errorMessage) {
    this.logger = await createLogger();
    this.logger.error(errorMessage);
    this.logger.saveLog();
  }
  // @wire(getLoggedInUserAccountId)
  // getAccountId(result) {
  //   const recordTypes = result.data;
  //   if(result.data){
  //   }
  // }
  @wire(hasRequiredPermission)
    hasPermission({ error, data }) {
        if (data) {
            this.hasViewOnlyPermission = data;
            this.error = undefined;
        } else if (error) {
            this.error = error;
            this.hasViewOnlyPermission = false;
        }
    }
 
  @wire(fetchRecordTypes, { objectName: "Identifier" })
  RecordTypes(result) {
    const recordTypes = result.data;
    if(result.data){
        recordTypes.forEach(rt => {
          if(rt.DeveloperName === 'General'){
            this.identifiersConfig.recordTypeId = rt.Id;
          }else if(rt.DeveloperName === 'NonTerminology'){
            this.deviceConfig.recordTypeId = rt.Id;
          }
      })
    }
  }
  @wire(getOrganisationAccounts, { recordId: "$recordId" })
  wiredAccount(result) {
    this.isLoading = true;
    this.wireAccountData = result;
    if (result?.data) {
      if(Object.entries(result.data).length > 0){
          this.handleAccountData(result.data);
      }else{
          this.handleAccountError('No Record Found.');
      }    
      this.isLoading = false;
    } else if (result.error || result.data === null) {
      this.handleAccountError(result.error ?? 'No Record Found.');
      this.isLoading = false;
    }
  }
 handleAccountData(data) {
    try {
        if (data.RecordType?.DeveloperName !== 'Organisation' ) {
            if(data.IsPersonAccount === false){
                 this.handleInvalidAccount();
            return;
            }                        
        }
        this.handleValidAccount(data);
    } catch (error) {
        this.handleAccountError(error);
    } finally {
        this.isLoading = false;
    }
}
handleEditVisibility(event){
    this.isEditMode = event.detail.isEditMode;
}
handleInvalidAccount() {
    this.isError = "This page is only for Organisation accounts.";
    this.accountData = null;
}

handleValidAccount(data) {
    this.processAccountData(data);
    this.isError = null;
}

  handleAccountError(error) {    
    this.isError = error?.body?.message ?? error?.message ?? error ??"An unexpected error occurred. Please contact your system administrator.";
    this.logNebulaErrorLogs(this.isError);
    this.accountData = null;
    this.isLoading = false;
  }

 processAccountData(data) {
    this.accountData = {
        billingAddress: this.buildBillingAddress(data),
        email: data["th_dev__Email__c"] ?? "" ,
        businessName: data.Name ?? "",
        fax: data.Fax ?? "",
        legalName: data["th_dev__LegalName__c"] ?? "",
        mailingAddress: this.formatAddress([data.ShippingStreet ?? "",
            data.ShippingCity ?? "",
            data.ShippingState ?? "",
            data.ShippingPostalCode ?? "",
            data.ShippingCountry ?? ""]
            
        ),
        phone: data.Phone ?? "",
        physicalAddress: this.formatAddress( [ data.BillingStreet ?? "",
            data.BillingCity ?? "",
            data.BillingState ?? "",
            data.BillingPostalCode ?? "",
            data.BillingCountry ?? ""]          
        ),
        shippingAddress: this.buildShippingAddress(data),
        thOrganisationId: data.Id ?? "",
        organisationCountry: data["th_dev__OrganisationCountry__r"]?.Id ?? "",  
        organisationCountryName: data["th_dev__OrganisationCountry__r"]?.Name ?? "",  
        organisationType: data["th_dev__OrganisationType__r"]?.Id ?? "",       
       organisationTypeName: data["th_dev__OrganisationType__r"]?.Name ?? "",  
        website: data.Website ?? ""
    };
}

  buildBillingAddress(data) {
    return {
        city: data.BillingCity ?? "",
        country: data.BillingCountry ?? "",
        postalCode: data.BillingPostalCode ?? "",
        state: data.BillingState ?? "",
        street: data.BillingStreet ?? ""
    };
  }

  buildShippingAddress(data) {
    return {
        city: data.ShippingCity ?? "",
        country: data.ShippingCountry ?? "",
        postalCode: data.ShippingPostalCode ?? "",
        state: data.ShippingState ?? "",
        street: data.ShippingStreet ?? ""
    };
  }

  formatAddress(addressParts) {
    
    const parts = addressParts.filter(
      (part) => part && part.trim()
    );
    if (parts.length > numberZero) {
      return  parts.join(", ")
    } 
    return "";
  }

  handleEdit() {
    const orgGeneralInfo = this.template.querySelector(
      "c-organisation-general-info"
    );
    if (orgGeneralInfo) {
      orgGeneralInfo.handleEditClick();
    }
  }

  handleAccountUpdated() {
    refreshApex(this.wireAccountData);
  }
  renderedCallback() {
    if(this.hasRendered) {
      this.handleAccountUpdated();
      this.hasRendered = false;
    }else{
      this.hasRendered = true;
    }
  }
}