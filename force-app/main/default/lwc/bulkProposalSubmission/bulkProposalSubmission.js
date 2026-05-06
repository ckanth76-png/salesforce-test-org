import { LightningElement, wire, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import checkBulkSubmissionAccess from '@salesforce/apex/BulkProposalSubmissionController.checkBulkSubmissionAccess';
import getDraftProposals from '@salesforce/apex/BulkProposalSubmissionController.getDraftProposals';
import submitProposalsForApproval from '@salesforce/apex/BulkProposalSubmissionController.submitProposalsForApproval';

export default class BulkProposalSubmission extends LightningElement {
  @track hasAccess = false;
  @track showModal = false;
  @track draftProposals = [];
  @track selectedProposalIds = [];
  @track isLoading = true;
  @track isLoadingProposals = false;
  @track isSubmitting = false;

  @wire(checkBulkSubmissionAccess)
  wiredAccessCheck({ data, error }) {
    this.isLoading = false;
    if (data) {
      this.hasAccess = data;
    } else if (error) {
      console.error('Error checking bulk submission access:', error);
      this.hasAccess = false;
    }
  }

  async handleShowModal() {
    this.showModal = true;
    this.isLoadingProposals = true;
    try {
      const proposals = await getDraftProposals();
      this.draftProposals = proposals || [];
    } catch (error) {
      console.error('Error loading draft proposals:', error);
      this.dispatchEvent(new ShowToastEvent({
        title: 'Error',
        message: 'Failed to load draft proposals. Please try again.',
        variant: 'error'
      }));
      this.draftProposals = [];
    } finally {
      this.isLoadingProposals = false;
    }
  }

  handleCloseModal() {
    this.showModal = false;
    this.selectedProposalIds = [];
    this.draftProposals = [];
  }

  handleProposalSelection(event) {
    const proposalId = event.target.value;
    const isChecked = event.target.checked;
    
    if (isChecked) {
      this.selectedProposalIds = [...this.selectedProposalIds, proposalId];
    } else {
      this.selectedProposalIds = this.selectedProposalIds.filter(id => id !== proposalId);
    }
  }

  async handleBulkSubmit() {
    if (this.selectedProposalIds.length === 0) {
      this.dispatchEvent(new ShowToastEvent({
        title: 'Warning',
        message: 'Please select at least one proposal to submit.',
        variant: 'warning'
      }));
      return;
    }

    this.isSubmitting = true;
    try {
      const result = await submitProposalsForApproval({ proposalIds: this.selectedProposalIds });
      
      this.dispatchEvent(new ShowToastEvent({
        title: 'Success',
        message: `Successfully submitted ${this.selectedProposalIds.length} proposal(s) for approval.`,
        variant: 'success'
      }));
      
      this.handleCloseModal();
      
    } catch (error) {
      console.error('Error submitting proposals:', error);
      this.dispatchEvent(new ShowToastEvent({
        title: 'Error',
        message: error.body?.message || 'Failed to submit proposals. Please try again.',
        variant: 'error'
      }));
    } finally {
      this.isSubmitting = false;
    }
  }
}
