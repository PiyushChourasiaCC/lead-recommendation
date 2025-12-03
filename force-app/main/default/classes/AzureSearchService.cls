/**
 * AzureSearchService
 *
 * Service class for Azure AI Search REST API calls.
 * Handles vector search for finding similar leads.
 */
public class AzureSearchService {

    private String endpoint;
    private String apiKey;
    private String indexName;
    private String apiVersion;

    /**
     * Constructor - loads configuration from Custom Metadata.
     */
    public AzureSearchService() {
        LeadPrediction_Config__mdt config = getConfig();
        this.endpoint = config.Search_Endpoint__c.removeEnd('/');
        this.apiKey = config.Search_Key__c;
        this.indexName = config.Index_Name__c;
        this.apiVersion = String.isNotBlank(config.Search_API_Version__c)
            ? config.Search_API_Version__c
            : '2024-07-01';
    }

    /**
     * Constructor with explicit configuration.
     */
    public AzureSearchService(String endpoint, String apiKey, String indexName) {
        this.endpoint = endpoint.removeEnd('/');
        this.apiKey = apiKey;
        this.indexName = indexName;
        this.apiVersion = '2024-07-01';
    }

    /**
     * Search for similar leads using vector search.
     *
     * @param embedding Query embedding vector
     * @param converted Filter for converted (true) or not converted (false) leads
     * @param topK Number of results to return
     * @return List of similar lead documents
     */
    public List<Map<String, Object>> searchSimilarLeads(List<Decimal> embedding, Boolean converted, Integer topK) {
        String url = endpoint + '/indexes/' + indexName + '/docs/search?api-version=' + apiVersion;

        // Build select fields list
        String selectFields = 'lead_id,name,company,industry,company_size,country,job_title,source,' +
            'product_interest,business_need,decision_timeline,budget_range,demo_requested,' +
            'trial_requested,webinar_attended,website_visits,email_opens,days_since_last_activity,' +
            'lead_score,converted,description';

        // Build vector query
        Map<String, Object> vectorQuery = new Map<String, Object>{
            'kind' => 'vector',
            'vector' => embedding,
            'fields' => 'text_vector',
            'k' => topK
        };

        // Build the search payload
        Map<String, Object> payload = new Map<String, Object>{
            'count' => true,
            'select' => selectFields,
            'filter' => 'converted eq ' + String.valueOf(converted).toLowerCase(),
            'vectorQueries' => new List<Object>{ vectorQuery }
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
            throw new AzureSearchException('Search API error: ' + res.getStatusCode() + ' - ' + res.getBody());
        }

        Map<String, Object> result = (Map<String, Object>)JSON.deserializeUntyped(res.getBody());
        List<Object> valueList = (List<Object>)result.get('value');

        List<Map<String, Object>> leads = new List<Map<String, Object>>();
        if (valueList != null) {
            for (Object item : valueList) {
                leads.add((Map<String, Object>)item);
            }
        }

        return leads;
    }

    /**
     * Get configuration from Custom Metadata.
     */
    private LeadPrediction_Config__mdt getConfig() {
        List<LeadPrediction_Config__mdt> configs = [
            SELECT Search_Endpoint__c, Search_Key__c, Index_Name__c, Search_API_Version__c
            FROM LeadPrediction_Config__mdt
            WHERE DeveloperName = 'Default'
            LIMIT 1
        ];

        if (configs.isEmpty()) {
            throw new AzureSearchException('LeadPrediction_Config__mdt not found. Please create a Default record.');
        }

        return configs[0];
    }

    /**
     * Custom exception for Azure Search errors.
     */
    public class AzureSearchException extends Exception {}
}
