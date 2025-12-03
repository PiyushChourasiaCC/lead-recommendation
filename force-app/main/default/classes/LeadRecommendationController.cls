/**
 * LeadRecommendationController
 *
 * Apex controller for the Lead Recommendation LWC component.
 * Provides @AuraEnabled methods to:
 * - Analyze a lead and get AI-powered recommendations
 * - Process follow-up questions in chat interface
 * - Retrieve lead data for the current record
 */
public with sharing class LeadRecommendationController {

    /**
     * Analyze a lead and get AI-powered recommendation.
     * @param leadId The Id of the Lead record to analyze
     * @return RecommendationResponse containing all recommendation data
     */
    @AuraEnabled
    public static RecommendationResponse analyzeLead(Id leadId) {
        RecommendationResponse response = new RecommendationResponse();
        
        try {
            // Query the Lead record with all required fields
            Lead lead = queryLead(leadId);
            
            if (lead == null) {
                response.success = false;
                response.errorMessage = 'Lead record not found';
                return response;
            }
            
            // Initialize the recommendation engine
            LeadRecommendationEngine engine = new LeadRecommendationEngine();
            
            // Get recommendation
            LeadRecommendationEngine.RecommendationResult result = engine.getRecommendationFromLead(lead);
            
            // Check for errors
            if (String.isNotBlank(result.error)) {
                response.success = false;
                response.errorMessage = result.error;
                return response;
            }
            
            // Map result to response
            response.success = true;
            response.leadName = result.leadName;
            response.leadCompany = result.leadCompany;
            response.leadScore = result.leadScore;
            response.lifts = result.lifts;
            response.convertedSimilarCount = result.convertedSimilarCount;
            response.nonConvertedSimilarCount = result.nonConvertedSimilarCount;
            response.recommendation = result.recommendation;
            response.responseId = result.responseId;
            response.isFollowUp = false;
            
        } catch (Exception e) {
            response.success = false;
            response.errorMessage = 'Error analyzing lead: ' + e.getMessage();
            System.debug('Error in analyzeLead: ' + e.getMessage() + '\n' + e.getStackTraceString());
        }
        
        return response;
    }
    
    /**
     * Process a follow-up question in the chat interface.
     * @param responseId The response ID from the previous interaction
     * @param question The follow-up question from the user
     * @return RecommendationResponse containing the answer
     */
    @AuraEnabled
    public static RecommendationResponse askFollowUpQuestion(String responseId, String question) {
        RecommendationResponse response = new RecommendationResponse();
        
        try {
            // Validate inputs
            if (String.isBlank(responseId)) {
                response.success = false;
                response.errorMessage = 'Response ID is required for follow-up questions';
                return response;
            }
            
            if (String.isBlank(question)) {
                response.success = false;
                response.errorMessage = 'Question cannot be empty';
                return response;
            }
            
            // Initialize the recommendation engine
            LeadRecommendationEngine engine = new LeadRecommendationEngine();
            
            // Get follow-up response
            LeadRecommendationEngine.RecommendationResult result = engine.getRecommendation(null, responseId, question);
            
            // Check for errors
            if (String.isNotBlank(result.error)) {
                response.success = false;
                response.errorMessage = result.error;
                return response;
            }
            
            // Map result to response
            response.success = true;
            response.recommendation = result.recommendation;
            response.responseId = result.responseId;
            response.isFollowUp = true;
            
        } catch (Exception e) {
            response.success = false;
            response.errorMessage = 'Error processing question: ' + e.getMessage();
            System.debug('Error in askFollowUpQuestion: ' + e.getMessage() + '\n' + e.getStackTraceString());
        }
        
        return response;
    }
    
    /**
     * Get basic lead information for display.
     * @param leadId The Id of the Lead record
     * @return LeadInfo containing basic lead details
     */
    @AuraEnabled(cacheable=true)
    public static LeadInfo getLeadInfo(Id leadId) {
        try {
            Lead lead = queryLead(leadId);
            
            if (lead == null) {
                return null;
            }
            
            LeadInfo info = new LeadInfo();
            info.name = lead.Name;
            info.company = lead.Company;
            info.industry = lead.Industry;
            info.title = lead.Title;
            info.email = lead.Email;
            info.phone = lead.Phone;
            info.status = lead.Status;
            info.source = lead.LeadSource;
            
            return info;
            
        } catch (Exception e) {
            System.debug('Error in getLeadInfo: ' + e.getMessage());
            return null;
        }
    }
    
    /**
     * Query Lead record with all required fields.
     */
    private static Lead queryLead(Id leadId) {
        List<Lead> leads = [
            SELECT Id, Name, Company, Industry, Title, Email, Phone, Status, LeadSource,
                   Country, AnnualRevenue,
                   Company_Size__c, Decision_Timeline__c, Budget_Range__c,
                   Product_Interest__c, Business_Need__c, Current_Vendor__c,
                   Demo_Requested__c, Trial_Requested__c, Webinar_Attended__c,
                   Content_Downloaded__c, Website_Visits__c, Email_Opens__c,
                   Page_Views_Per_Session__c, Total_Time_Spent_Website__c,
                   Days_Since_Last_Activity__c, HasOptedOutOfEmail, DoNotCall,
                   Description
            FROM Lead
            WHERE Id = :leadId
            LIMIT 1
        ];
        
        return leads.isEmpty() ? null : leads[0];
    }
    
    /**
     * Response wrapper class for recommendation results.
     */
    public class RecommendationResponse {
        @AuraEnabled public Boolean success;
        @AuraEnabled public String errorMessage;
        @AuraEnabled public String leadName;
        @AuraEnabled public String leadCompany;
        @AuraEnabled public Integer leadScore;
        @AuraEnabled public Map<String, Map<String, Object>> lifts;
        @AuraEnabled public Integer convertedSimilarCount;
        @AuraEnabled public Integer nonConvertedSimilarCount;
        @AuraEnabled public String recommendation;
        @AuraEnabled public String responseId;
        @AuraEnabled public Boolean isFollowUp;
        
        public RecommendationResponse() {
            this.success = false;
            this.isFollowUp = false;
        }
    }
    
    /**
     * Lead information wrapper class.
     */
    public class LeadInfo {
        @AuraEnabled public String name;
        @AuraEnabled public String company;
        @AuraEnabled public String industry;
        @AuraEnabled public String title;
        @AuraEnabled public String email;
        @AuraEnabled public String phone;
        @AuraEnabled public String status;
        @AuraEnabled public String source;
    }
}

