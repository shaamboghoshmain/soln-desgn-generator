import { LightningElement, api } from 'lwc';

export default class ListViewHeader extends LightningElement {
    @api weakTitle;
    @api title;
    @api iconName = 'standard:account';
    @api iconSize = 'medium';
    @api showRecordCount = false;
    @api recordCount = 0;
    @api recordCountLabel = 'items';

    get displayRecordCount() {
        return this.showRecordCount && this.recordCount !== undefined;
    }

    get recordCountText() {
        return `${this.recordCount} ${this.recordCountLabel}`;
    }

    //If needed add a slot change handler in future
}