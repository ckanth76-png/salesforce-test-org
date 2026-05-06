@isTest
private class BulkProposalSubmissionController_Test {

    /**
     * Test data setup.
     *
     * We deliberately do NOT create fresh User records here. Creating a
     * Partner Community user in a test requires a matching license seat,
     * a linked Contact, and all of TimeZoneSidKey/LocaleSidKey/Email/
     * EmailEncodingKey/LanguageLocaleKey/Alias to be set — and the deploy
     * org rejected even a minimal User insert with "Field does not exist:
     * ProfileId on User" (an FLS/perm quirk on this org's deploying user).
     *
     * The controller under test only cares about:
     *   1. Proposal__c.OwnerId == running user
     *   2. Proposal__c.Partner__c -> Account.Allow_Proposal_Bulk_Submission__c
     * Running as the current user with proposals whose Partner__c points
     * at an "allowed" account is enough to exercise both methods.
     */
    @testSetup
    static void setup() {
        Account allowedAccount = new Account(
            Name = 'Allowed Partner',
            Allow_Proposal_Bulk_Submission__c = true
        );
        Account deniedAccount = new Account(
            Name = 'Denied Partner',
            Allow_Proposal_Bulk_Submission__c = false
        );
        insert new List<Account>{ allowedAccount, deniedAccount };

        insert new List<Proposal__c>{
            new Proposal__c(
                Name = 'Draft 1',
                Status__c = 'Proposal Draft',
                Project_Amount_USD__c = 10000,
                Partner__c = allowedAccount.Id
            ),
            new Proposal__c(
                Name = 'Draft 2',
                Status__c = 'Proposal Draft',
                Project_Amount_USD__c = 15000,
                Partner__c = allowedAccount.Id
            ),
            new Proposal__c(
                Name = 'Submitted 1',
                Status__c = 'Proposal Submitted',
                Project_Amount_USD__c = 20000,
                Partner__c = allowedAccount.Id
            )
        };
    }

    @isTest
    static void testCheckBulkSubmissionAccess_Allowed() {
        Test.startTest();
        Boolean hasAccess = BulkProposalSubmissionController.checkBulkSubmissionAccess();
        Test.stopTest();

        System.assertEquals(
            true,
            hasAccess,
            'Running user owns proposals on the Allowed partner — access should be granted'
        );
    }

    @isTest
    static void testGetDraftProposals_Success() {
        Test.startTest();
        List<Proposal__c> draftProposals = BulkProposalSubmissionController.getDraftProposals();
        Test.stopTest();

        System.assertEquals(
            2,
            draftProposals.size(),
            'Should return exactly the 2 Proposal Draft records owned by the running user'
        );
        for (Proposal__c p : draftProposals) {
            System.assertEquals(
                'Proposal Draft',
                p.Status__c,
                'Only Proposal Draft records should be returned'
            );
        }
    }

    @isTest
    static void testGetDraftProposals_ExcludesSubmitted() {
        Test.startTest();
        List<Proposal__c> draftProposals = BulkProposalSubmissionController.getDraftProposals();
        Test.stopTest();

        Set<String> names = new Set<String>();
        for (Proposal__c p : draftProposals) names.add(p.Name);
        System.assert(names.contains('Draft 1'), 'Draft 1 should be in results');
        System.assert(names.contains('Draft 2'), 'Draft 2 should be in results');
        System.assert(!names.contains('Submitted 1'), 'Submitted proposal must be excluded');
    }
}
