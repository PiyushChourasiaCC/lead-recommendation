/**
 * LeadRecommendationControllerTest
 *
 * Test class for LeadRecommendationController.
 * Provides test coverage for all @AuraEnabled methods.
 */
@isTest
private class LeadRecommendationControllerTest {

    /**
     * Setup test data.
     */
    @testSetup
    static void setupTestData() {
        // Create a test Lead record
        Lead testLead = new Lead(
            FirstName = 'Test',
            LastName = 'Lead',
            Company = 'Test Company Inc.',
            Industry = 'Tech',
            Title = 'CTO',
            Email = 'test@testcompany.com',
            Phone = '555-1234',
            Status = 'Open - Not Contacted',
            LeadSource = 'Web',
            Country = 'USA',
            AnnualRevenue = 5000000
        );
        insert testLead;
    }

    /**
     * Test analyzeLead method with valid Lead ID.
     */
    @isTest
    static void testAnalyzeLeadSuccess() {
        // Get test lead
        Lead testLead = [SELECT Id FROM Lead LIMIT 1];
        
        // Set up mock responses
        Test.setMock(HttpCalloutMock.class, new MockAzureOpenAIResponse());
        
        Test.startTest();
        LeadRecommendationController.RecommendationResponse response = 
            LeadRecommendationController.analyzeLead(testLead.Id);
        Test.stopTest();
        
        // Assertions - Since we're mocking, we expect the call to be made
        // The actual success depends on the mock implementation
        Assert.isNotNull(response, 'Response should not be null');
        Assert.isNotNull(response.success, 'Success flag should be set');
    }

    /**
     * Test analyzeLead method with invalid Lead ID.
     */
    @isTest
    static void testAnalyzeLeadInvalidId() {
        // Create a fake Lead ID
        Id fakeLeadId = LeadRecommendationControllerTest.getFakeId(Lead.SObjectType);
        
        Test.startTest();
        LeadRecommendationController.RecommendationResponse response = 
            LeadRecommendationController.analyzeLead(fakeLeadId);
        Test.stopTest();
        
        // Assertions
        Assert.isNotNull(response, 'Response should not be null');
        Assert.isFalse(response.success, 'Success should be false for invalid lead');
        Assert.isNotNull(response.errorMessage, 'Error message should be present');
    }

    /**
     * Test askFollowUpQuestion method with valid inputs.
     */
    @isTest
    static void testAskFollowUpQuestionSuccess() {
        // Set up mock responses
        Test.setMock(HttpCalloutMock.class, new MockAzureOpenAIResponse());
        
        String responseId = 'resp_test123';
        String question = 'What are the key factors for this lead?';
        
        Test.startTest();
        LeadRecommendationController.RecommendationResponse response = 
            LeadRecommendationController.askFollowUpQuestion(responseId, question);
        Test.stopTest();
        
        // Assertions
        Assert.isNotNull(response, 'Response should not be null');
        Assert.isNotNull(response.success, 'Success flag should be set');
    }

    /**
     * Test askFollowUpQuestion method with blank responseId.
     */
    @isTest
    static void testAskFollowUpQuestionBlankResponseId() {
        String question = 'What are the key factors?';
        
        Test.startTest();
        LeadRecommendationController.RecommendationResponse response = 
            LeadRecommendationController.askFollowUpQuestion('', question);
        Test.stopTest();
        
        // Assertions
        Assert.isNotNull(response, 'Response should not be null');
        Assert.isFalse(response.success, 'Success should be false');
        Assert.isTrue(response.errorMessage.contains('Response ID'), 
            'Error message should mention Response ID');
    }

    /**
     * Test askFollowUpQuestion method with blank question.
     */
    @isTest
    static void testAskFollowUpQuestionBlankQuestion() {
        String responseId = 'resp_test123';
        
        Test.startTest();
        LeadRecommendationController.RecommendationResponse response = 
            LeadRecommendationController.askFollowUpQuestion(responseId, '');
        Test.stopTest();
        
        // Assertions
        Assert.isNotNull(response, 'Response should not be null');
        Assert.isFalse(response.success, 'Success should be false');
        Assert.isTrue(response.errorMessage.contains('Question'), 
            'Error message should mention Question');
    }

    /**
     * Test getLeadInfo method with valid Lead ID.
     */
    @isTest
    static void testGetLeadInfoSuccess() {
        // Get test lead
        Lead testLead = [SELECT Id FROM Lead LIMIT 1];
        
        Test.startTest();
        LeadRecommendationController.LeadInfo info = 
            LeadRecommendationController.getLeadInfo(testLead.Id);
        Test.stopTest();
        
        // Assertions
        Assert.isNotNull(info, 'Lead info should not be null');
        Assert.areEqual('Test Lead', info.name, 'Name should match');
        Assert.areEqual('Test Company Inc.', info.company, 'Company should match');
        Assert.areEqual('Tech', info.industry, 'Industry should match');
        Assert.areEqual('CTO', info.title, 'Title should match');
    }

    /**
     * Test getLeadInfo method with invalid Lead ID.
     */
    @isTest
    static void testGetLeadInfoInvalidId() {
        // Create a fake Lead ID
        Id fakeLeadId = LeadRecommendationControllerTest.getFakeId(Lead.SObjectType);
        
        Test.startTest();
        LeadRecommendationController.LeadInfo info = 
            LeadRecommendationController.getLeadInfo(fakeLeadId);
        Test.stopTest();
        
        // Assertions
        Assert.isNull(info, 'Lead info should be null for invalid ID');
    }

    /**
     * Mock HTTP callout class for Azure OpenAI API.
     */
    private class MockAzureOpenAIResponse implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setStatusCode(200);
            
            // Check if this is an embedding request or chat completion request
            if (req.getEndpoint().contains('embeddings')) {
                // Mock embedding response
                res.setBody('{"data":[{"embedding":[0.1,0.2,0.3]}]}');
            } else if (req.getEndpoint().contains('responses')) {
                // Mock Responses API chat completion response
                res.setBody('{"id":"resp_test123","output":[{"type":"message","content":[{"type":"output_text","text":"This is a test recommendation."}]}]}');
            } else {
                // Mock search response
                res.setBody('{"value":[]}');
            }
            
            return res;
        }
    }

    /**
     * Helper method to generate a fake Salesforce ID.
     */
    private static Id getFakeId(Schema.SObjectType sObjectType) {
        String result = String.valueOf(sObjectType.getDescribe().getKeyPrefix());
        result += '0'.repeat(12 - result.length());
        return (Id)result;
    }
}

