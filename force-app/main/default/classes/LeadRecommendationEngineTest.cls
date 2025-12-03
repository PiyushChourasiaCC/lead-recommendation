/**
 * LeadRecommendationEngineTest
 *
 * Test class for Lead Recommendation Engine components.
 * Uses mock HTTP callouts for Azure services.
 */
@isTest
public class LeadRecommendationEngineTest {

    /**
     * Test LeadScorer.calculateScore with various lead profiles.
     */
    @isTest
    static void testLeadScorer() {
        // Test high-value lead
        Map<String, Object> hotLead = new Map<String, Object>{
            'name' => 'John Smith',
            'company' => 'Acme Corp',
            'website_visits' => 10,
            'page_views_per_session' => 5,
            'email_opens' => 8,
            'total_time_spent_website' => 60,
            'demo_requested' => true,
            'trial_requested' => false,
            'webinar_attended' => true,
            'content_downloaded' => 'Case Study',
            'days_since_last_activity' => 5,
            'job_title' => 'CEO',
            'company_size' => '10000+',
            'budget_range' => '$500K+',
            'decision_timeline' => 'Immediate',
            'do_not_email' => false,
            'do_not_call' => false
        };

        Integer hotScore = LeadScorer.calculateScore(hotLead);
        System.assert(hotScore >= 70, 'Hot lead should have score >= 70, got: ' + hotScore);

        // Test low-value lead
        Map<String, Object> coldLead = new Map<String, Object>{
            'name' => 'Jane Doe',
            'company' => 'Small Co',
            'website_visits' => 1,
            'email_opens' => 0,
            'demo_requested' => false,
            'trial_requested' => false,
            'webinar_attended' => false,
            'days_since_last_activity' => 100,
            'do_not_email' => true,
            'do_not_call' => true
        };

        Integer coldScore = LeadScorer.calculateScore(coldLead);
        System.assert(coldScore <= 20, 'Cold lead should have score <= 20, got: ' + coldScore);
    }

    /**
     * Test LeadMetricsProvider functionality.
     */
    @isTest
    static void testLeadMetricsProvider() {
        LeadMetricsProvider provider = LeadMetricsProvider.getInstance();

        // Test baseline retrieval
        Map<String, Object> baseline = provider.getBaseline();
        System.assertNotEquals(null, baseline, 'Baseline should not be null');

        // Test lift value lookup
        Decimal industryLift = provider.getLiftValue('industry', 'Financial Services');
        // Note: May be null if static resource not loaded in test context

        // Test score band info
        Map<String, Object> hotBand = provider.getScoreBandInfo(80);
        Map<String, Object> coldBand = provider.getScoreBandInfo(5);

        // Test extract lifts for lead
        Map<String, Object> testLead = new Map<String, Object>{
            'industry' => 'Financial Services',
            'company_size' => '10000+',
            'source' => 'Referral',
            'demo_requested' => true,
            'days_since_last_activity' => 5
        };

        Map<String, Map<String, Object>> lifts = provider.extractLiftsForLead(testLead);
        System.assertNotEquals(null, lifts, 'Lifts should not be null');
    }

    /**
     * Test LLMPromptBuilder.
     */
    @isTest
    static void testLLMPromptBuilder() {
        // Test system prompt
        String systemPrompt = LLMPromptBuilder.buildSystemPrompt();
        System.assert(systemPrompt.contains('lead qualification'), 'System prompt should mention lead qualification');
        System.assert(systemPrompt.contains('PRIORITY'), 'System prompt should mention PRIORITY');

        // Test user prompt
        Map<String, Object> lead = new Map<String, Object>{
            'name' => 'Test Lead',
            'company' => 'Test Company',
            'lead_score' => 75
        };

        Map<String, Map<String, Object>> lifts = new Map<String, Map<String, Object>>{
            'industry' => new Map<String, Object>{'value' => 'Tech', 'lift' => 0.15}
        };

        String userPrompt = LLMPromptBuilder.buildUserPrompt(
            lead,
            lifts,
            new List<Map<String, Object>>(),
            new Map<String, List<Map<String, Object>>>{'top' => new List<Map<String, Object>>(), 'bottom' => new List<Map<String, Object>>()},
            new Map<String, List<Map<String, Object>>>{'top' => new List<Map<String, Object>>(), 'bottom' => new List<Map<String, Object>>()},
            new Map<String, Object>{'band' => 'Hot', 'lift' => 1.64, 'conversion_rate' => 0.59},
            new Map<String, Object>{'conversion_rate' => 0.2246},
            'Similar leads analysis...'
        );

        System.assert(userPrompt.contains('Test Lead'), 'User prompt should contain lead name');
        System.assert(userPrompt.contains('Test Company'), 'User prompt should contain company name');
    }

    /**
     * Test SimilarLeadAnalyzer.
     */
    @isTest
    static void testSimilarLeadAnalyzer() {
        List<Map<String, Object>> convertedLeads = new List<Map<String, Object>>{
            new Map<String, Object>{
                'name' => 'Converted 1',
                'industry' => 'Tech',
                'company_size' => '10000+',
                'demo_requested' => true,
                'lead_score' => 80,
                'days_since_last_activity' => 5
            },
            new Map<String, Object>{
                'name' => 'Converted 2',
                'industry' => 'Tech',
                'company_size' => '5001-10000',
                'demo_requested' => true,
                'lead_score' => 75,
                'days_since_last_activity' => 10
            }
        };

        List<Map<String, Object>> nonConvertedLeads = new List<Map<String, Object>>{
            new Map<String, Object>{
                'name' => 'Non-Converted 1',
                'industry' => 'Retail',
                'company_size' => '1-50',
                'demo_requested' => false,
                'lead_score' => 20,
                'days_since_last_activity' => 60
            }
        };

        SimilarLeadAnalyzer analyzer = new SimilarLeadAnalyzer(convertedLeads, nonConvertedLeads);

        // Test summary generation
        Map<String, Object> summary = analyzer.generateSummary();
        System.assertNotEquals(null, summary, 'Summary should not be null');

        Map<String, Object> summaryData = (Map<String, Object>)summary.get('summary');
        System.assertEquals(3, summaryData.get('total_similar_leads'), 'Total should be 3');
        System.assertEquals(2, summaryData.get('converted_count'), 'Converted count should be 2');

        // Test LLM format
        String llmFormat = analyzer.formatForLLM();
        System.assert(llmFormat.contains('SIMILAR LEADS ANALYSIS'), 'Should contain analysis header');
        System.assert(llmFormat.contains('CONVERTED SIMILAR LEADS'), 'Should contain converted section');
    }

    /**
     * Test AzureOpenAIService with mock callout.
     */
    @isTest
    static void testAzureOpenAIServiceEmbedding() {
        Test.setMock(HttpCalloutMock.class, new AzureOpenAIMock());

        AzureOpenAIService service = new AzureOpenAIService(
            'https://test.openai.azure.com',
            'test-key',
            'gpt-4o',
            'text-embedding-ada-002'
        );

        Test.startTest();
        List<Decimal> embedding = service.generateEmbedding('test text');
        Test.stopTest();

        System.assertNotEquals(null, embedding, 'Embedding should not be null');
        System.assert(embedding.size() > 0, 'Embedding should have values');
    }

    /**
     * Test AzureOpenAIService chat completion with mock callout.
     */
    @isTest
    static void testAzureOpenAIServiceChat() {
        Test.setMock(HttpCalloutMock.class, new AzureOpenAIMock());

        AzureOpenAIService service = new AzureOpenAIService(
            'https://test.openai.azure.com',
            'test-key',
            'gpt-4o',
            'text-embedding-ada-002'
        );

        Test.startTest();
        String response = service.chatCompletion('System prompt', 'User prompt', 0.3, 2000);
        Test.stopTest();

        System.assertNotEquals(null, response, 'Response should not be null');
        System.assert(response.contains('PRIORITY'), 'Response should contain priority');
    }

    /**
     * Test AzureSearchService with mock callout.
     */
    @isTest
    static void testAzureSearchService() {
        Test.setMock(HttpCalloutMock.class, new AzureSearchMock());

        AzureSearchService service = new AzureSearchService(
            'https://test.search.windows.net',
            'test-key',
            'test-index'
        );

        List<Decimal> embedding = new List<Decimal>();
        for (Integer i = 0; i < 10; i++) {
            embedding.add(0.1);
        }

        Test.startTest();
        List<Map<String, Object>> results = service.searchSimilarLeads(embedding, true, 10);
        Test.stopTest();

        System.assertNotEquals(null, results, 'Results should not be null');
    }

    /**
     * Mock class for Azure OpenAI API calls.
     */
    public class AzureOpenAIMock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(200);

            if (req.getEndpoint().contains('embeddings')) {
                // Mock embedding response
                List<Decimal> mockEmbedding = new List<Decimal>();
                for (Integer i = 0; i < 1536; i++) {
                    mockEmbedding.add(Math.random());
                }

                Map<String, Object> response = new Map<String, Object>{
                    'data' => new List<Object>{
                        new Map<String, Object>{
                            'embedding' => mockEmbedding
                        }
                    }
                };
                res.setBody(JSON.serialize(response));
            } else if (req.getEndpoint().contains('chat/completions')) {
                // Mock chat completion response
                Map<String, Object> response = new Map<String, Object>{
                    'choices' => new List<Object>{
                        new Map<String, Object>{
                            'message' => new Map<String, Object>{
                                'content' => '**PRIORITY: HIGH**\n\nThis is a mock recommendation.'
                            }
                        }
                    }
                };
                res.setBody(JSON.serialize(response));
            }

            return res;
        }
    }

    /**
     * Mock class for Azure Search API calls.
     */
    public class AzureSearchMock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(200);

            Map<String, Object> response = new Map<String, Object>{
                'value' => new List<Object>{
                    new Map<String, Object>{
                        'lead_id' => 'TEST001',
                        'name' => 'Test Lead',
                        'company' => 'Test Company',
                        'industry' => 'Tech',
                        'converted' => true,
                        'lead_score' => 75
                    }
                },
                '@odata.count' => 1
            };

            res.setBody(JSON.serialize(response));
            return res;
        }
    }
}
