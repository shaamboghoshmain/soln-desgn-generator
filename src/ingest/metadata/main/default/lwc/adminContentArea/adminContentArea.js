import { LightningElement, api, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { createLogger } from 'nebula/logger';

export default class AdminContentArea extends LightningElement {
 
    @track data;
    @track componentConstructor;
    @track componentApiName;
    // @track childProps;
    @api contentComponentData(data) {
        this.data = data;
        if (data) {
            // Always resolve content when data is provided
            this.resolveSelectedContent();
        }
    }

    async logNebulaErrorLogs(errorMessage) {
        this.logger = await createLogger();
        this.logger.error(errorMessage);
        this.logger.saveLog();
    }

    /* eslint-disable @lwc/lwc-platform/no-dynamic-import-identifier*/
    async resolveSelectedContent() {
   
        // Clear previous component first
        this.componentConstructor = null;
        this.childProps = null;
 

        if (this.data && this.data.componentAPIName) {
            this.componentApiName = this.data.componentAPIName;
            const componentToRender = `th_dev/${this.componentApiName}`;
            
            try {
                 const ctor = await import(componentToRender);
                 this.componentConstructor = ctor.default; 
                
                // Parse parametersJson if it's a string, otherwise use as is
                //  if (typeof this.data?.parametersJson === 'string') {
                //     this.childProps =  JSON.parse(this.data?.parametersJson);
                //  }
     
            } catch (error) {
                this.showToast('Error', 'Error ' + error.message, 'error');
                this.logNebulaErrorLogs(error.message);       
                this.componentConstructor = null;
                this.childProps = null;
                this.data = null;
            }
        }
    }
    /* eslint-enable @lwc/lwc-platform/no-dynamic-import-identifier */

    //Currently keep toast for guidance purposes incase of any error in dynamic import
    showToast(title, message, variant) {
        const event = new ShowToastEvent({
            title: title,
            message: message,
            variant: variant
        });
        this.dispatchEvent(event);
    }

}