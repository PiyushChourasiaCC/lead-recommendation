/**
 * AzureOpenAIService
 *
 * Service class for Azure OpenAI REST API calls.
 * Handles embeddings generation and chat completions using the Responses API.
 * The Responses API returns a response_id that can be used for follow-up questions
 * without needing to resend conversation history.
 */
public class AzureOpenAIService {

    private String endpoint;
    private String apiKey;
    private String chatModel;
    private String embeddingModel;
    private String apiVersion;
    // Responses API uses /openai/v1/responses endpoint
    private static final String RESPONSES_API_PATH = '/openai/v1/responses';

    /**
     * Constructor - loads configuration from Custom Metadata.
     */
    public AzureOpenAIService() {
        LeadPrediction_Config__mdt config = getConfig();
        this.endpoint = config.OpenAI_Endpoint__c.removeEnd('/');
        this.apiKey = config.OpenAI_Key__c;
        this.chatModel = config.Chat_Model__c;
        this.embeddingModel = config.Embedding_Model__c;
        // Responses API requires api-version 2025-03-01-preview or later
        this.apiVersion = String.isNotBlank(config.OpenAI_API_Version__c)
            ? config.OpenAI_API_Version__c
            : '2025-03-01-preview';
    }

    /**
     * Constructor with explicit configuration.
     */
    public AzureOpenAIService(String endpoint, String apiKey, String chatModel, String embeddingModel) {
        this.endpoint = endpoint.removeEnd('/');
        this.apiKey = apiKey;
        this.chatModel = chatModel;
        this.embeddingModel = embeddingModel;
        this.apiVersion = '2025-03-01-preview';
    }

    /**
     * Generate embedding for text using Azure OpenAI REST API.
     *
     * @param text Text to generate embedding for
     * @return List of Decimal representing the embedding vector
     */
    public List<Decimal> generateEmbedding(String text) {
        String url = endpoint + '/openai/deployments/' + embeddingModel +
            '/embeddings?api-version=' + apiVersion;

        Map<String, Object> payload = new Map<String, Object>{
            'input' => text
        };

        HttpRequest req = new HttpRequest();
        req.setEndpoint(url);
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/json');
        req.setHeader('api-key', apiKey);
        req.setBody(JSON.serialize(payload));
        req.setTimeout(120000); // 2 minute timeout

        Http http = new Http();
        HttpResponse res = http.send(req);

        if (res.getStatusCode() != 200) {
            throw new AzureOpenAIException('Embedding API error: ' + res.getStatusCode() + ' - ' + res.getBody());
        }

        Map<String, Object> result = (Map<String, Object>)JSON.deserializeUntyped(res.getBody());
        List<Object> dataList = (List<Object>)result.get('data');

        if (dataList == null || dataList.isEmpty()) {
            throw new AzureOpenAIException('No embedding data returned');
        }

        Map<String, Object> firstData = (Map<String, Object>)dataList[0];
        List<Object> embeddingList = (List<Object>)firstData.get('embedding');

        List<Decimal> embedding = new List<Decimal>();
        for (Object val : embeddingList) {
            embedding.add((Decimal)val);
        }

        return embedding;
    }

    /**
     * Generate chat completion using Azure OpenAI Responses API.
     * This is a convenience method that calls chatCompletionWithResponseId and returns only the content.
     *
     * @param systemPrompt System message for the LLM
     * @param userPrompt User message for the LLM
     * @param temperature Sampling temperature (0-1)
     * @param maxTokens Maximum tokens in response
     * @return LLM response text
     */
    public String chatCompletion(String systemPrompt, String userPrompt, Decimal temperature, Integer maxTokens) {
        ChatCompletionResult result = chatCompletionWithResponseId(systemPrompt, userPrompt, temperature, maxTokens, null);
        return result.content;
    }

    /**
     * Generate chat completion using Azure OpenAI Responses API with response_id support.
     * The Responses API returns a response_id that can be used for follow-up questions
     * without needing to resend conversation history.
     *
     * @param systemPrompt System message for the LLM
     * @param userPrompt User message for the LLM
     * @param temperature Sampling temperature (0-1)
     * @param maxTokens Maximum tokens in response
     * @param responseId Optional response_id from previous call to maintain context
     * @return ChatCompletionResult with content and response_id
     */
    public ChatCompletionResult chatCompletionWithResponseId(String systemPrompt, String userPrompt, Decimal temperature, Integer maxTokens, String responseId) {
        // Azure OpenAI Responses API uses /openai/v1/responses endpoint
        // Model is specified in the request body, not the URL
        String url = endpoint + RESPONSES_API_PATH;

        List<Map<String, String>> messages = new List<Map<String, String>>{
            new Map<String, String>{'role' => 'system', 'content' => systemPrompt},
            new Map<String, String>{'role' => 'user', 'content' => userPrompt}
        };

        Map<String, Object> payload = new Map<String, Object>{
            'model' => chatModel,  // Model specified in body for Responses API
            'input' => messages,
            'temperature' => temperature,
            'max_output_tokens' => maxTokens
        };

        // If responseId provided, include it for conversation continuity
        if (String.isNotBlank(responseId)) {
            payload.put('previous_response_id', responseId);
        }

        HttpRequest req = new HttpRequest();
        req.setEndpoint(url);
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/json');
        req.setHeader('api-key', apiKey);
        req.setBody(JSON.serialize(payload));
        req.setTimeout(120000); // 2 minute timeout

        Http http = new Http();
        HttpResponse res = http.send(req);

        if (res.getStatusCode() != 200) {
            throw new AzureOpenAIException('Responses API error: ' + res.getStatusCode() + ' - ' + res.getBody());
        }

        Map<String, Object> result = (Map<String, Object>)JSON.deserializeUntyped(res.getBody());

        // Extract response_id
        String newResponseId = (String)result.get('id');

        // Extract content from Responses API format
        // Response format: {"id": "resp_xxx", "output": [{"type": "message", "content": [{"type": "output_text", "text": "..."}]}]}
        String content = '';
        List<Object> outputList = (List<Object>)result.get('output');
        if (outputList != null) {
            for (Object outputItem : outputList) {
                Map<String, Object> outputMap = (Map<String, Object>)outputItem;
                if (outputMap.get('type') == 'message') {
                    List<Object> contentList = (List<Object>)outputMap.get('content');
                    if (contentList != null) {
                        for (Object contentItem : contentList) {
                            Map<String, Object> contentMap = (Map<String, Object>)contentItem;
                            if (contentMap.get('type') == 'output_text') {
                                content = (String)contentMap.get('text');
                                break;
                            }
                        }
                    }
                    break;
                }
            }
        }

        return new ChatCompletionResult(content, newResponseId);
    }

    /**
     * Result wrapper class for chat completion with response_id.
     */
    public class ChatCompletionResult {
        public String content { get; set; }
        public String responseId { get; set; }

        public ChatCompletionResult(String content, String responseId) {
            this.content = content;
            this.responseId = responseId;
        }
    }

    /**
     * Get configuration from Custom Metadata.
     */
    private LeadPrediction_Config__mdt getConfig() {
        List<LeadPrediction_Config__mdt> configs = [
            SELECT OpenAI_Endpoint__c, OpenAI_Key__c, Chat_Model__c,
                   Embedding_Model__c, OpenAI_API_Version__c
            FROM LeadPrediction_Config__mdt
            WHERE DeveloperName = 'Default'
            LIMIT 1
        ];

        if (configs.isEmpty()) {
            throw new AzureOpenAIException('LeadPrediction_Config__mdt not found. Please create a Default record.');
        }

        return configs[0];
    }

    /**
     * Custom exception for Azure OpenAI errors.
     */
    public class AzureOpenAIException extends Exception {}
}
