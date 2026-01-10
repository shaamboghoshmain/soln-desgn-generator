import { LightningElement, api, wire, track } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import getIdentifierDetailsById from '@salesforce/apex/IdentifierDetailsViewController.getIdentifierDetailsById'

export default class IdentifierDetailsView extends NavigationMixin(LightningElement) {
  @api recordId;
  @track isOpen = false;

  identifierDetals = [];
  hasParentRecordAccess = false;
  parentRecord = '';

  $Labels = {
    title: "Identifier",
    generalSection: "Details",
    name: "Name",
    type: "Type",
    related: "Parent Record",
    CreatedDate: "Created Date",
    value: "Value",
    status: "Status",
  };

  get sectionClass() {
    return this.isOpen
      ? "slds-accordion__section slds-is-open"
      : "slds-accordion__section";
  }

  get chevronClass() {
    return this.isOpen ? "chevron rotate" : "chevron";
  }

  @wire(getIdentifierDetailsById, { recordId: "$recordId" })
  getIdentifierRecord({ data }) {
    if (data) {
      this.hasParentRecordAccess = data?.hasParentRecordAccess;
      this.parentRecord = data?.idfRecord?.ParentRecord?.Id;
      const formattedData = {
          ...data?.idfRecord,
          parentName: data?.idfRecord?.ParentRecord?.Name,
          parentId: data?.idfRecord?.ParentRecord?.Id,
          CreatedDate: this.formatDate(data?.idfRecord?.CreatedDate),
        };
      this.identifierDetals = formattedData;
    }
  }

  connectedCallback(){
    this.toggleSection();
  }

  toggleSection() {
    this.isOpen = !this.isOpen;
  }

  @api openParentRecordPage(){
    if(this.hasParentRecordAccess){
        this[NavigationMixin.Navigate]({
            type: 'standard__webPage',
            attributes: {
                url: '/' + this.parentRecord
            }
        });
    }
  }

  formatDate(dateString) {
    if(!dateString){
      return '';
    }
    const date = new Date(dateString);

    const day = String(date.getUTCDate()).padStart(2, "0"); // day 01 - 31
    const month = String(date.getUTCMonth() + 1).padStart(2, "0"); // month 1 - 12
    const year = date.getUTCFullYear(); // year i.e 2025
  
    return `${day}/${month}/${year}`;
  }
}