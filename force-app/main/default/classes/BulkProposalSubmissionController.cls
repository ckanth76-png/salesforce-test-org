public with sharing class BulkProposalSubmissionController {
    
    @AuraEnabled(cacheable=true)
    public static Boolean checkBulkSubmissionAccess() {
        try {
            // Since User doesn't have AccountId, we need to find the partner account differently
            // This assumes proposals have a Partner__c lookup field that connects to Account
            List<Proposal__c> userProposals = [SELECT Partner__c FROM Proposal__c WHERE OwnerId = :UserInfo.getUserId() LIMIT 1];
            
            if (userProposals.isEmpty() || userProposals[0].Partner__c == null) {
                return false;
            }
            
            Account partnerAccount = [SELECT Id, Allow_Proposal_Bulk_Submission__c 
                                    FROM Account 
                                    WHERE Id = :userProposals[0].Partner__c 
                                    LIMIT 1];
            
            return partnerAccount.Allow_Proposal_Bulk_Submission__c == true;
        } catch (Exception e) {
            System.debug('Error checking bulk submission access: ' + e.getMessage());
            return false;
        }
    }
    
    @AuraEnabled(cacheable=true)
    public static List<Proposal__c> getDraftProposals() {
        try {
            // Return draft proposals owned by the current user
            return [SELECT Id, Name, Status__c, Project_Amount_USD__c, CreatedDate, LastModifiedDate, Partner__c
                   FROM Proposal__c 
                   WHERE Status__c = 'Proposal Draft' 
                   AND OwnerId = :UserInfo.getUserId()
                   ORDER BY LastModifiedDate DESC];
        } catch (Exception e) {
            throw new AuraHandledException('Error retrieving draft proposals: ' + e.getMessage());
        }
    }
    
    @AuraEnabled
    public static String submitProposalsForApproval(List<Id> proposalIds) {
        if (proposalIds == null || proposalIds.isEmpty()) {
            throw new AuraHandledException('No proposals selected for submission');
        }
        
        try {
            // Validate access
            if (!checkBulkSubmissionAccess()) {
                throw new AuraHandledException('Bulk submission is not enabled for your account');
            }
            
            // Validate proposals belong to current user and are in draft status
            List<Proposal__c> proposalsToUpdate = [SELECT Id, Status__c, Partner__c, OwnerId
                                                  FROM Proposal__c 
                                                  WHERE Id IN :proposalIds];
            
            List<Proposal__c> validProposals = new List<Proposal__c>();
            for (Proposal__c prop : proposalsToUpdate) {
                if (prop.OwnerId != UserInfo.getUserId()) {
                    throw new AuraHandledException('You can only submit your own proposals');
                }
                if (prop.Status__c != 'Proposal Draft') {
                    throw new AuraHandledException('Only draft proposals can be submitted for approval');
                }
                prop.Status__c = 'Submitted for Approval';
                validProposals.add(prop);
            }
            
            // Update proposal status
            update validProposals;
            
            // Create approval process submissions
            for (Proposal__c prop : validProposals) {
                try {
                    Approval.ProcessSubmitRequest submitRequest = new Approval.ProcessSubmitRequest();
                    submitRequest.setObjectId(prop.Id);
                    submitRequest.setSubmitterId(UserInfo.getUserId());
                    Approval.process(submitRequest);
                } catch (Exception approvalEx) {
                    System.debug('Error submitting proposal ' + prop.Id + ' for approval: ' + approvalEx.getMessage());
                }
            }
            
            return 'Successfully submitted ' + validProposals.size() + ' proposals for approval';
            
        } catch (Exception e) {
            throw new AuraHandledException('Error submitting proposals: ' + e.getMessage());
        }
    }
}
