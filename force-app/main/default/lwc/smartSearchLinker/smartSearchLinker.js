import { LightningElement, api, track, wire } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { refreshApex } from '@salesforce/apex';
import searchRecords from '@salesforce/apex/SmartSearchController.searchRecords';
import linkLeadToAccount from '@salesforce/apex/SmartSearchController.linkLeadToAccount';
import linkOpportunityToAccount from '@salesforce/apex/SmartSearchController.linkOpportunityToAccount';

export default class SmartSearchLinker extends LightningElement {
  @api recordId; // Current Account ID
  @track searchTerm = '';
  @track leads = [];
  @track opportunities = [];
  @track isLoading = false;
  @track isLinking = false;
  @track showResults = false;
  
  searchTimeout;
  
  get hasLeads() {
    return this.leads && this.leads.length > 0;
  }
  
  get hasOpportunities() {
    return this.opportunities && this.opportunities.length > 0;
  }
  
  get showNoResults() {
    return this.showResults && !this.hasLeads && !this.hasOpportunities && !this.isLoading;
  }
  
  handleSearchChange(event) {
    const searchValue = event.target.value;
    this.searchTerm = searchValue;
    
    // Clear previous timeout
    if (this.searchTimeout) {
      clearTimeout(this.searchTimeout);
    }
    
    // Reset results if search term is too short
    if (searchValue.length < 3) {
      this.showResults = false;
      this.leads = [];
      this.opportunities = [];
      return;
    }
    
    // Debounce search - wait 300ms after user stops typing
    this.searchTimeout = setTimeout(() => {
      this.performSearch(searchValue);
    }, 300);
  }
  
  async performSearch(searchValue) {
    this.isLoading = true;
    try {
      const result = await searchRecords({ 
        searchTerm: searchValue,
        accountId: this.recordId 
      });
      
      // Process leads with status variants and linking status
      this.leads = result.leads.map(lead => ({
        ...lead,
        statusVariant: this.getLeadStatusVariant(lead.Status),
        isLinked: lead.AccountId === this.recordId
      }));
      
      // Process opportunities with stage variants and formatting
      this.opportunities = result.opportunities.map(opp => ({
        ...opp,
        stageVariant: this.getOpportunityStageVariant(opp.StageName),
        formattedAmount: this.formatCurrency(opp.Amount),
        formattedCloseDate: this.formatDate(opp.CloseDate),
        isLinked: opp.AccountId === this.recordId
      }));
      
      this.showResults = true;
    } catch (error) {
      console.error('Search error:', error);
      this.showToast('Search Error', 'Unable to search records. Please try again.', 'error');
    } finally {
      this.isLoading = false;
    }
  }
  
  async handleLinkLead(event) {
    const leadId = event.target.dataset.id;
    this.isLinking = true;
    
    try {
      await linkLeadToAccount({ 
        leadId: leadId, 
        accountId: this.recordId 
      });
      
      // Update the lead's linked status
      this.leads = this.leads.map(lead => 
        lead.Id === leadId ? { ...lead, isLinked: true } : lead
      );
      
      this.showToast('Success', 'Lead linked to Account successfully!', 'success');
      this.clearSearchAfterDelay();
    } catch (error) {
      console.error('Link error:', error);
      let errorMessage = 'Unable to link Lead to Account.';
      if (error.body && error.body.message) {
        if (error.body.message.includes('already linked')) {
          errorMessage = 'This Lead is already linked to another Account.';
        } else if (error.body.message.includes('converted')) {
          errorMessage = 'Cannot link converted Lead.';
        }
      }
      this.showToast('Link Error', errorMessage, 'error');
    } finally {
      this.isLinking = false;
    }
  }
  
  async handleLinkOpportunity(event) {
    const oppId = event.target.dataset.id;
    this.isLinking = true;
    
    try {
      await linkOpportunityToAccount({ 
        opportunityId: oppId, 
        accountId: this.recordId 
      });
      
      // Update the opportunity's linked status
      this.opportunities = this.opportunities.map(opp => 
        opp.Id === oppId ? { ...opp, isLinked: true } : opp
      );
      
      this.showToast('Success', 'Opportunity linked to Account successfully!', 'success');
      this.clearSearchAfterDelay();
    } catch (error) {
      console.error('Link error:', error);
      let errorMessage = 'Unable to link Opportunity to Account.';
      if (error.body && error.body.message) {
        if (error.body.message.includes('already linked')) {
          errorMessage = 'This Opportunity is already linked to another Account.';
        }
      }
      this.showToast('Link Error', errorMessage, 'error');
    } finally {
      this.isLinking = false;
    }
  }
  
  getLeadStatusVariant(status) {
    const lowerStatus = status ? status.toLowerCase() : '';
    if (lowerStatus.includes('qualified')) return 'success';
    if (lowerStatus.includes('unqualified') || lowerStatus.includes('disqualified')) return 'error';
    if (lowerStatus.includes('working') || lowerStatus.includes('contacted')) return 'brand';
    return 'base';
  }
  
  getOpportunityStageVariant(stageName) {
    const lowerStage = stageName ? stageName.toLowerCase() : '';
    if (lowerStage.includes('closed won') || lowerStage.includes('won')) return 'success';
    if (lowerStage.includes('closed lost') || lowerStage.includes('lost')) return 'error';
    if (lowerStage.includes('proposal') || lowerStage.includes('negotiation')) return 'warning';
    return 'brand';
  }
  
  formatCurrency(amount) {
    if (!amount) return '$0';
    return new Intl.NumberFormat('en-US', {
      style: 'currency',
      currency: 'USD',
      minimumFractionDigits: 0,
      maximumFractionDigits: 0
    }).format(amount);
  }
  
  formatDate(dateString) {
    if (!dateString) return '';
    return new Date(dateString).toLocaleDateString('en-US', {
      month: 'short',
      day: 'numeric',
      year: 'numeric'
    });
  }
  
  clearSearchAfterDelay() {
    setTimeout(() => {
      this.searchTerm = '';
      this.showResults = false;
      this.leads = [];
      this.opportunities = [];
    }, 2000);
  }
  
  showToast(title, message, variant) {
    const event = new ShowToastEvent({
      title: title,
      message: message,
      variant: variant
    });
    this.dispatchEvent(event);
  }
}
