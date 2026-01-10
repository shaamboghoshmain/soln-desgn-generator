/**
 * identifierListViewActions.js
 *
 * PURPOSE
 * - Action bar for Identifier list views on App Pages. Renders a configurable "New" action that
 *   opens the addIdentifierForm modal, and an "Active Proda Devices" action that delegates to
 *   the child component `c-activate-proda-device` to open its modal via a public method.
 *
 * PUBLIC API (Design Properties)
 * - showNew (Boolean): Controls visibility of the New action.
 *
 * NOTE
 * - List view refresh is handled via LMS (Lightning Message Service) by addIdentifierForm
 *   publishing to ReusableListViewRefreshRequest channel after identifier creation.
 */
import { LightningElement, api } from 'lwc';

export default class IdentifierListViewActions extends LightningElement {
	// Public API
	@api showNew = false;
	@api showNewDevice = false;

	handleNew() {
		const modal = this.template.querySelector('[data-id="addIdentifierForm"]');
		if (modal && typeof modal.handleAddNewIdentifier === 'function') {
			modal.handleAddNewIdentifier();
		}
	}
	
	handleActiveProdaDevices() {
		const cmp = this.template.querySelector('[data-id="activateProdaDevice"]');
		if (cmp && typeof cmp.handleAddNewDevice === 'function') {
			cmp.handleAddNewDevice();
		}
	}
}