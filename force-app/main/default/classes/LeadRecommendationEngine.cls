/**
 * LeadRecommendationEngine
 *
 * AI-powered lead qualification and recommendation engine.
 * This implementation mirrors the Python LeadRecommendationEngine.py.
 *
 * Orchestrates:
 * - Vector similarity search for finding similar leads (AzureSearchService)
 * - Pre-computed lift statistics for data-driven scoring (LeadMetricsProvider)
 * - Lead score calculation (LeadScorer)
 * - LLM reasoning for contextual recommendations (LLMPromptBuilder, AzureOpenAIService)
 *
 * Usage:
 *     LeadRecommendationEngine engine = new LeadRecommendationEngine();
 *     LeadRecommendationEngine.RecommendationResult result = engine.getRecommendation(leadData);
 */
public class LeadRecommendationEngine {

    private AzureOpenAIService openAIService;
    private AzureSearchService searchService;
    private LeadMetricsProvider metricsProvider;
    private Integer similarLeadsCount;
    private String systemPrompt;

    /**
     * Constructor - Initialize the recommendation engine with default configuration.
     */
    public LeadRecommendationEngine() {
        this(50); // Default similar leads count
    }

    /**
     * Constructor - Initialize with custom similar leads count.
     *
     * @param similarLeadsCount Number of similar leads to retrieve per group
     */
    public LeadRecommendationEngine(Integer similarLeadsCount) {
        this.similarLeadsCount = similarLeadsCount;
        this.openAIService = new AzureOpenAIService();
        this.searchService = new AzureSearchService();
        this.metricsProvider = LeadMetricsProvider.getInstance();
        this.systemPrompt = LLMPromptBuilder.buildSystemPrompt();
    }

    /**
     * Check if response_id is valid (starts with 'resp_').
     */
    private Boolean isValidResponseId(String responseId) {
        return String.isNotBlank(responseId) && responseId.startsWith('resp_');
    }

    /**
     * Generate a recommendation for a lead or answer a follow-up question.
     *
     * @param leadData Map containing lead attributes (required for new lead analysis)
     * @param responseId Optional response_id from previous call to maintain chat context
     * @param question Follow-up question text (required when responseId is provided)
     * @return RecommendationResult with recommendation details
     *
     * Decision Logic:
     *   - If valid responseId (resp_*) + question: Follow-up mode (skip lead processing)
     *   - If valid responseId (resp_*) + no question: Error response
     *   - If no valid responseId + leadData: New lead analysis mode
     *   - If no valid responseId + no leadData: Error response
     */
    public RecommendationResult getRecommendation(Map<String, Object> leadData, String responseId, String question) {
        RecommendationResult result = new RecommendationResult();
        // Check if this is a follow-up question (valid responseId present)
        if (isValidResponseId(responseId)) {
            System.debug('Follow-up request with responseId: ' + responseId);

            // Validate question is present
            if (String.isBlank(question)) {
                System.debug('Error: No follow-up question provided with responseId');
                
                return result.errorResult('No follow up question present with response_id', responseId);
            }

            // Process follow-up question
            System.debug('Processing follow-up question: ' + question.left(100) + '...');

            AzureOpenAIService.ChatCompletionResult llmResult = openAIService.chatCompletionWithResponseId(
                systemPrompt,
                question.trim(),
                0.1, // temperature - low for consistency
                2000, // max tokens
                responseId
            );

            System.debug('Follow-up response received. New responseId: ' + llmResult.responseId);

            return result.followUpResult(llmResult.content, llmResult.responseId);
        }

        // New lead analysis mode - validate lead data is present
        if (leadData == null || leadData.isEmpty()) {
            System.debug('Error: No lead data present to analyze');

            return result.errorResult('No Lead data present to analyze', null);
        }

        String leadName = getStringValue(leadData, 'name', 'Unknown');
        String leadCompany = getStringValue(leadData, 'company', 'Unknown');

        System.debug('Processing new lead recommendation for: ' + leadName + ' (' + leadCompany + ')');

        // Step 1: Calculate lead score FIRST (before embedding)
        Integer calculatedScore = LeadScorer.calculateScore(leadData);
        leadData.put('lead_score', calculatedScore);

        // Step 2: Create embedding for the lead
        String content = createLeadContentForEmbedding(leadData);
        List<Decimal> embedding = openAIService.generateEmbedding(content);
        System.debug('Generated embedding for lead content (including lead_score=' + calculatedScore + ')');

        // Step 3: Search for similar leads (converted and not converted)
        List<Map<String, Object>> convertedSimilar = searchService.searchSimilarLeads(
            embedding, true, similarLeadsCount
        );
        List<Map<String, Object>> nonConvertedSimilar = searchService.searchSimilarLeads(
            embedding, false, similarLeadsCount
        );
        System.debug('Found similar leads - Converted: ' + convertedSimilar.size() +
            ', Non-converted: ' + nonConvertedSimilar.size());

        // Step 4: Analyze similar leads
        SimilarLeadAnalyzer analyzer = new SimilarLeadAnalyzer(convertedSimilar, nonConvertedSimilar);
        String similarLeadsSummary = analyzer.formatForLLM();

        // Step 5: Extract all metrics using metrics provider
        Map<String, Map<String, Object>> lifts = metricsProvider.extractLiftsForLead(leadData);
        List<Map<String, Object>> interactionEffects = metricsProvider.extractInteractionEffectsForLead(leadData);
        Map<String, List<Map<String, Object>>> segmentMatches = metricsProvider.getMatchingSegments(leadData);
        Map<String, List<Map<String, Object>>> interactionMatches = metricsProvider.getMatchingInteractions(leadData);
        Map<String, Object> scoreBandInfo = metricsProvider.getScoreBandInfo(calculatedScore);
        Map<String, Object> baseline = metricsProvider.getBaseline();

        // Step 6: Build user prompt with all metrics
        String userPrompt = LLMPromptBuilder.buildUserPrompt(
            leadData, lifts, interactionEffects, segmentMatches,
            interactionMatches, scoreBandInfo, baseline, similarLeadsSummary
        );

        // Step 7: Get LLM recommendation using Responses API
        System.debug('Sending request to LLM via Responses API...');
        AzureOpenAIService.ChatCompletionResult llmResult = openAIService.chatCompletionWithResponseId(
            systemPrompt,
            userPrompt,
            0.1, // temperature - low for data-grounded responses
            2000, // max tokens
            null  // no previous responseId for new lead
        );

        System.debug('Recommendation complete for ' + leadName + '. ResponseId: ' + llmResult.responseId);

        // Step 8: Return results
        return new RecommendationResult(
            leadName,
            leadCompany,
            calculatedScore,
            lifts,
            convertedSimilar.size(),
            nonConvertedSimilar.size(),
            llmResult.content,
            llmResult.responseId
        );
    }

    /**
     * Generate a recommendation for a lead (convenience method without follow-up support).
     *
     * @param leadData Map containing lead attributes
     * @return RecommendationResult with recommendation details
     */
    public RecommendationResult getRecommendation(Map<String, Object> leadData) {
        return getRecommendation(leadData, null, null);
    }

    /**
     * Generate recommendation for a standard Salesforce Lead.
     *
     * @param lead Standard Salesforce Lead object
     * @return RecommendationResult with recommendation details
     */
    public RecommendationResult getRecommendationFromLead(Lead lead) {
        Map<String, Object> leadData = convertLeadToMap(lead);
        return getRecommendation(leadData);
    }

    /**
     * Create content string for embedding from lead data.
     * IMPORTANT: This must match the format used in data upload.
     */
    private String createLeadContentForEmbedding(Map<String, Object> lead) {
        List<String> parts = new List<String>();

        // Company information
        addIfPresent(parts, lead, 'company', 'Company');
        addIfPresent(parts, lead, 'industry', 'Industry');
        addIfPresent(parts, lead, 'company_size', 'Company Size');

        if (lead.containsKey('annual_revenue') && lead.get('annual_revenue') != null) {
            Decimal revenue = Decimal.valueOf(String.valueOf(lead.get('annual_revenue')));
            parts.add('Annual Revenue: $' + revenue.format());
        }

        addIfPresent(parts, lead, 'country', 'Country');
        addIfPresent(parts, lead, 'job_title', 'Job Title');
        addIfPresent(parts, lead, 'source', 'Source');
        addIfPresent(parts, lead, 'decision_timeline', 'Decision Timeline');
        addIfPresent(parts, lead, 'product_interest', 'Product Interest');
        addIfPresent(parts, lead, 'business_need', 'Business Need');
        addIfPresent(parts, lead, 'budget_range', 'Budget Range');
        addIfPresent(parts, lead, 'current_vendor', 'Current Vendor');

        // Intent signals
        List<String> intentSignals = new List<String>();
        if (getBooleanValue(lead, 'demo_requested', false)) {
            intentSignals.add('Demo Requested');
        }
        if (getBooleanValue(lead, 'trial_requested', false)) {
            intentSignals.add('Trial Requested');
        }
        if (getBooleanValue(lead, 'webinar_attended', false)) {
            intentSignals.add('Webinar Attended');
        }
        if (!intentSignals.isEmpty()) {
            parts.add('Intent Signals: ' + String.join(intentSignals, ', '));
        }

        addIfPresent(parts, lead, 'content_downloaded', 'Content Downloaded');

        // Engagement fields
        if (lead.containsKey('website_visits') && lead.get('website_visits') != null) {
            Integer visits = Integer.valueOf(lead.get('website_visits'));
            if (visits > 0) {
                parts.add('Website Visits: ' + visits);
            }
        }

        if (lead.containsKey('email_opens') && lead.get('email_opens') != null) {
            Integer opens = Integer.valueOf(lead.get('email_opens'));
            if (opens > 0) {
                parts.add('Email Opens: ' + opens);
            }
        }

        addIfPresent(parts, lead, 'lead_status', 'Lead Status');

        if (lead.containsKey('lead_score') && lead.get('lead_score') != null) {
            parts.add('Lead Score: ' + Integer.valueOf(lead.get('lead_score')));
        }

        addIfPresent(parts, lead, 'description', 'Description');

        return String.join(parts, '. ');
    }

    /**
     * Add field to parts list if present and not null.
     */
    private void addIfPresent(List<String> parts, Map<String, Object> data, String key, String label) {
        if (data.containsKey(key) && data.get(key) != null && String.isNotBlank(String.valueOf(data.get(key)))) {
            parts.add(label + ': ' + data.get(key));
        }
    }

    /**
     * Convert Salesforce Lead to Map for processing.
     */
    private Map<String, Object> convertLeadToMap(Lead lead) {
        return new Map<String, Object>{
            'name' => lead.Name,
            'company' => lead.Company,
            'industry' => lead.Industry,
            'company_size' => lead.Company_Size__c,
            'annual_revenue' => lead.AnnualRevenue,
            'country' => lead.Country,
            'job_title' => lead.Title,
            'source' => lead.LeadSource,
            'decision_timeline' => lead.Decision_Timeline__c,
            'product_interest' => lead.Product_Interest__c,
            'business_need' => lead.Business_Need__c,
            'budget_range' => lead.Budget_Range__c,
            'current_vendor' => lead.Current_Vendor__c,
            'demo_requested' => lead.Demo_Requested__c,
            'trial_requested' => lead.Trial_Requested__c,
            'webinar_attended' => lead.Webinar_Attended__c,
            'content_downloaded' => lead.Content_Downloaded__c,
            'website_visits' => lead.Website_Visits__c,
            'email_opens' => lead.Email_Opens__c,
            'page_views_per_session' => lead.Page_Views_Per_Session__c,
            'total_time_spent_website' => lead.Total_Time_Spent_Website__c,
            'days_since_last_activity' => lead.Days_Since_Last_Activity__c,
            'do_not_email' => lead.HasOptedOutOfEmail,
            'do_not_call' => lead.DoNotCall,
            'description' => lead.Description
        };
    }

    // Helper methods
    private String getStringValue(Map<String, Object> data, String key, String defaultValue) {
        if (data.containsKey(key) && data.get(key) != null) {
            return String.valueOf(data.get(key));
        }
        return defaultValue;
    }

    private Boolean getBooleanValue(Map<String, Object> data, String key, Boolean defaultValue) {
        if (data.containsKey(key) && data.get(key) != null) {
            Object value = data.get(key);
            if (value instanceof Boolean) {
                return (Boolean)value;
            }
            return String.valueOf(value).toLowerCase() == 'true';
        }
        return defaultValue;
    }

    /**
     * Result wrapper class for recommendation output.
     */
    public class RecommendationResult {
        public String leadName { get; set; }
        public String leadCompany { get; set; }
        public Integer leadScore { get; set; }
        public Map<String, Map<String, Object>> lifts { get; set; }
        public Integer convertedSimilarCount { get; set; }
        public Integer nonConvertedSimilarCount { get; set; }
        public String recommendation { get; set; }
        public String responseId { get; set; }
        public String error { get; set; }
        public Boolean isFollowUp { get; set; }

        /**
         * Constructor for new lead analysis result.
         */
        public RecommendationResult(
            String leadName,
            String leadCompany,
            Integer leadScore,
            Map<String, Map<String, Object>> lifts,
            Integer convertedSimilarCount,
            Integer nonConvertedSimilarCount,
            String recommendation,
            String responseId
        ) {
            this.leadName = leadName;
            this.leadCompany = leadCompany;
            this.leadScore = leadScore;
            this.lifts = lifts;
            this.convertedSimilarCount = convertedSimilarCount;
            this.nonConvertedSimilarCount = nonConvertedSimilarCount;
            this.recommendation = recommendation;
            this.responseId = responseId;
            this.isFollowUp = false;
            this.error = null;
        }

        /**
         * Factory method for follow-up question result.
         * Returns only recommendation and responseId (no lead details).
         */
        public RecommendationResult followUpResult(String recommendation, String responseId) {
            RecommendationResult result = new RecommendationResult();
            result.recommendation = recommendation;
            result.responseId = responseId;
            result.isFollowUp = true;
            result.error = null;
            return result;
        }

        /**
         * Factory method for error result.
         */
        public RecommendationResult errorResult(String errorMessage, String responseId) {
            RecommendationResult result = new RecommendationResult();
            result.error = errorMessage;
            result.responseId = responseId;
            result.isFollowUp = false;
            return result;
        }

        /**
         * Private default constructor for factory methods.
         */
        private RecommendationResult() {}
    }
}
