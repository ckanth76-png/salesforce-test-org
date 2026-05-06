public with sharing class SmartSearchController {
    
    @AuraEnabled(cacheable=true)
    public static SearchResults searchRecords(String searchTerm) {
        if (String.isBlank(searchTerm) || searchTerm.length() < 3) {
            return new SearchResults();
        }
        
        try {
            String searchQuery = 'FIND \'' + String.escapeSingleQuotes(searchTerm) + '*\' IN ALL FIELDS ' +
                'RETURNING Lead(Id, Name, Status, Company, Phone, Email), ' +
                'Opportunity(Id, Name, StageName, AccountId, Account.Name, Amount, CloseDate) ' +
                'LIMIT 50';
            
            List<List<SObject>> searchResults = Search.query(searchQuery);
            
            SearchResults results = new SearchResults();
            results.leads = (List<Lead>) searchResults[0];
            results.opportunities = (List<Opportunity>) searchResults[1];
            
            return results;
        } catch (Exception e) {
            throw new AuraHandledException('Search failed: ' + e.getMessage());
        }
    }
    
    @AuraEnabled
    public static LinkResult linkRecords(String accountId, List<String> leadIds, List<String> opportunityIds) {
        if (String.isBlank(accountId)) {
            throw new AuraHandledException('Account ID is required');
        }
        
        LinkResult result = new LinkResult();
        result.success = true;
        result.messages = new List<String>();
        
        try {
            // Get Account name for Lead Company field
            Account targetAccount = [SELECT Name FROM Account WHERE Id = :accountId LIMIT 1];
            
            List<SObject> recordsToUpdate = new List<SObject>();
            
            // Process Leads
            if (leadIds != null && !leadIds.isEmpty()) {
                List<Lead> leadsToUpdate = [SELECT Id, Status FROM Lead WHERE Id IN :leadIds];
                for (Lead lead : leadsToUpdate) {
                    lead.Company = targetAccount.Name;
                    if (Schema.sObjectType.Lead.fields.getMap().containsKey('Account__c')) {
                        lead.put('Account__c', accountId);
                    }
                }
                recordsToUpdate.addAll(leadsToUpdate);
                result.messages.add('Prepared ' + leadsToUpdate.size() + ' Leads for linking');
            }
            
            // Process Opportunities
            if (opportunityIds != null && !opportunityIds.isEmpty()) {
                List<Opportunity> oppsToUpdate = [SELECT Id, AccountId FROM Opportunity WHERE Id IN :opportunityIds];
                for (Opportunity opp : oppsToUpdate) {
                    opp.AccountId = accountId;
                }
                recordsToUpdate.addAll(oppsToUpdate);
                result.messages.add('Prepared ' + oppsToUpdate.size() + ' Opportunities for linking');
            }
            
            // Bulk update all records
            if (!recordsToUpdate.isEmpty()) {
                update recordsToUpdate;
                result.messages.add('Successfully linked ' + recordsToUpdate.size() + ' records to Account');
            } else {
                result.messages.add('No records to update');
            }
            
        } catch (Exception e) {
            result.success = false;
            result.messages.add('Error linking records: ' + e.getMessage());
        }
        
        return result;
    }
    
    public class SearchResults {
        @AuraEnabled public List<Lead> leads { get; set; }
        @AuraEnabled public List<Opportunity> opportunities { get; set; }
        
        public SearchResults() {
            this.leads = new List<Lead>();
            this.opportunities = new List<Opportunity>();
        }
    }
    
    public class LinkResult {
        @AuraEnabled public Boolean success { get; set; }
        @AuraEnabled public List<String> messages { get; set; }
    }
}
