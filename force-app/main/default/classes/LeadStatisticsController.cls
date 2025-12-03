/**
 * LeadStatisticsController
 *
 * Controller class for computing and managing lead statistics.
 * Provides methods for:
 * - Uploading CSV data
 * - Computing statistics
 * - Saving results to Static Resource or ContentDocument
 * - Retrieving computed statistics
 *
 * Can be used from:
 * - Lightning Web Components (via @AuraEnabled methods)
 * - REST API (via custom REST endpoints)
 * - Apex directly
 */
public with sharing class LeadStatisticsController {

    /**
     * Compute statistics from uploaded CSV file.
     * @param csvContent The CSV content as a string
     * @return ComputeResult containing statistics and metadata
     */
    @AuraEnabled
    public static ComputeResult computeFromCSV(String csvContent) {
        ComputeResult result = new ComputeResult();

        try {
            // Parse CSV
            List<Map<String, Object>> leads = LeadDataParser.parseCSV(csvContent);

            // Validate data
            LeadDataParser.ValidationResult validation = LeadDataParser.validateData(leads);

            if (!validation.isValid) {
                result.success = false;
                result.errorMessage = 'Validation failed: ' + String.join(validation.warnings, ', ');
                return result;
            }

            // Compute statistics
            LeadStatisticsComputer computer = new LeadStatisticsComputer(leads);
            Map<String, Object> statistics = computer.computeAll();

            result.success = true;
            result.statistics = statistics;
            result.statisticsJson = computer.toJson();
            result.recordCount = validation.recordCount;
            result.convertedCount = validation.convertedCount;
            result.conversionRate = validation.conversionRate;
            result.warnings = validation.warnings;

        } catch (Exception e) {
            result.success = false;
            result.errorMessage = e.getMessage();
        }

        return result;
    }

    /**
     * Compute statistics from a ContentDocument (uploaded file).
     * @param contentDocumentId The Id of the uploaded ContentDocument
     * @return ComputeResult containing statistics
     */
    @AuraEnabled
    public static ComputeResult computeFromContentDocument(Id contentDocumentId) {
        try {
            // Get the latest version
            ContentVersion cv = [
                SELECT VersionData
                FROM ContentVersion
                WHERE ContentDocumentId = :contentDocumentId
                AND IsLatest = true
                LIMIT 1
            ];

            String csvContent = cv.VersionData.toString();
            return computeFromCSV(csvContent);

        } catch (Exception e) {
            ComputeResult result = new ComputeResult();
            result.success = false;
            result.errorMessage = 'Error reading file: ' + e.getMessage();
            return result;
        }
    }

    /**
     * Compute statistics from the LeadHistoricalData static resource.
     * This is the RECOMMENDED method after initial deployment.
     * The static resource contains the lead_historical_data.csv file.
     * @return ComputeResult containing statistics
     */
    @AuraEnabled
    public static ComputeResult computeFromHistoricalData() {
        return computeFromStaticResource('LeadHistoricalData');
    }

    /**
     * Compute statistics from a Static Resource containing CSV data.
     * @param resourceName Name of the static resource (without extension)
     * @return ComputeResult containing statistics
     */
    @AuraEnabled
    public static ComputeResult computeFromStaticResource(String resourceName) {
        ComputeResult result = new ComputeResult();

        try {
            // Query the static resource
            List<StaticResource> resources = [
                SELECT Body
                FROM StaticResource
                WHERE Name = :resourceName
                LIMIT 1
            ];

            if (resources.isEmpty()) {
                result.success = false;
                result.errorMessage = 'Static resource not found: ' + resourceName +
                    '. Make sure the LeadHistoricalData static resource is deployed.';
                return result;
            }

            // Get CSV content from the static resource
            String csvContent = resources[0].Body.toString();

            // Use the existing CSV parsing method
            return computeFromCSV(csvContent);

        } catch (Exception e) {
            result.success = false;
            result.errorMessage = 'Error reading static resource: ' + e.getMessage();
            return result;
        }
    }

    /**
     * Compute statistics from Lead records in Salesforce.
     * Uses custom fields that map to the statistical dimensions.
     * @param whereClause Optional SOQL WHERE clause to filter leads
     * @return ComputeResult containing statistics
     */
    @AuraEnabled
    public static ComputeResult computeFromLeadRecords(String whereClause) {
        ComputeResult result = new ComputeResult();

        try {
            // Build query
            String query = 'SELECT Id, Name, Company, Industry, Title, LeadSource, ' +
                'Company_Size__c, Decision_Timeline__c, Budget_Range__c, ' +
                'Product_Interest__c, Business_Need__c, Current_Vendor__c, ' +
                'Demo_Requested__c, Trial_Requested__c, Webinar_Attended__c, ' +
                'Content_Downloaded__c, Website_Visits__c, Email_Opens__c, ' +
                'Page_Views_Per_Session__c, Total_Time_Spent_Website__c, ' +
                'Days_Since_Last_Activity__c, HasOptedOutOfEmail, DoNotCall, ' +
                'IsConverted ' +
                'FROM Lead';

            if (String.isNotBlank(whereClause)) {
                query += ' WHERE ' + whereClause;
            }

            query += ' LIMIT 50000'; // Governor limit consideration

            List<Lead> leads = Database.query(query);

            // Convert to maps
            List<Map<String, Object>> leadMaps = new List<Map<String, Object>>();
            for (Lead l : leads) {
                leadMaps.add(convertLeadToMap(l));
            }

            // Validate
            LeadDataParser.ValidationResult validation = LeadDataParser.validateData(leadMaps);

            if (!validation.isValid) {
                result.success = false;
                result.errorMessage = 'Validation failed: ' + String.join(validation.warnings, ', ');
                return result;
            }

            // Compute statistics
            LeadStatisticsComputer computer = new LeadStatisticsComputer(leadMaps);
            Map<String, Object> statistics = computer.computeAll();

            result.success = true;
            result.statistics = statistics;
            result.statisticsJson = computer.toJson();
            result.recordCount = validation.recordCount;
            result.convertedCount = validation.convertedCount;
            result.conversionRate = validation.conversionRate;
            result.warnings = validation.warnings;

        } catch (Exception e) {
            result.success = false;
            result.errorMessage = e.getMessage();
        }

        return result;
    }

    /**
     * Convert a Lead sObject to a map format for statistics computation.
     */
    private static Map<String, Object> convertLeadToMap(Lead l) {
        Map<String, Object> leadMap = new Map<String, Object>();

        leadMap.put('lead_id', l.Id);
        leadMap.put('name', l.Name);
        leadMap.put('company', l.Company);
        leadMap.put('industry', l.Industry);
        leadMap.put('job_title', l.Title);
        leadMap.put('source', l.LeadSource);
        leadMap.put('company_size', l.Company_Size__c);
        leadMap.put('decision_timeline', l.Decision_Timeline__c);
        leadMap.put('budget_range', l.Budget_Range__c);
        leadMap.put('product_interest', l.Product_Interest__c);
        leadMap.put('business_need', l.Business_Need__c);
        leadMap.put('current_vendor', l.Current_Vendor__c);
        leadMap.put('demo_requested', l.Demo_Requested__c);
        leadMap.put('trial_requested', l.Trial_Requested__c);
        leadMap.put('webinar_attended', l.Webinar_Attended__c);
        leadMap.put('content_downloaded', l.Content_Downloaded__c);
        leadMap.put('website_visits', l.Website_Visits__c);
        leadMap.put('email_opens', l.Email_Opens__c);
        leadMap.put('page_views_per_session', l.Page_Views_Per_Session__c);
        leadMap.put('total_time_spent_website', l.Total_Time_Spent_Website__c);
        leadMap.put('days_since_last_activity', l.Days_Since_Last_Activity__c);
        leadMap.put('do_not_email', l.HasOptedOutOfEmail);
        leadMap.put('do_not_call', l.DoNotCall);
        leadMap.put('converted', l.IsConverted);

        // Calculate lead score using LeadScorer
        leadMap.put('lead_score', LeadScorer.calculateScore(leadMap));

        return leadMap;
    }

    /**
     * Save computed statistics as a ContentDocument.
     * @param statisticsJson The JSON string of computed statistics
     * @param fileName Name for the file (default: LeadStatistics.json)
     * @return The ContentDocument Id
     */
    @AuraEnabled
    public static Id saveStatisticsAsFile(String statisticsJson, String fileName) {
        if (String.isBlank(fileName)) {
            fileName = 'LeadStatistics_' + Datetime.now().format('yyyyMMdd_HHmmss') + '.json';
        }

        ContentVersion cv = new ContentVersion();
        cv.Title = fileName;
        cv.PathOnClient = fileName;
        cv.VersionData = Blob.valueOf(statisticsJson);
        cv.IsMajorVersion = true;
        insert cv;

        // Get the ContentDocumentId
        cv = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id];
        return cv.ContentDocumentId;
    }

    /**
     * Update the LeadStatistics static resource with new statistics.
     * Note: This requires deployment or manual update - static resources
     * cannot be updated via Apex in production.
     * This method is provided for sandbox/dev environments.
     * @param statisticsJson The JSON string of computed statistics
     * @return Success status
     */
    @AuraEnabled
    public static Boolean updateStaticResource(String statisticsJson) {
        // In production, static resources cannot be updated via Apex.
        // This is a placeholder - the JSON should be:
        // 1. Downloaded and manually updated in the static resource
        // 2. Or stored in a custom object/ContentDocument and loaded from there

        // For now, save as ContentDocument
        Id docId = saveStatisticsAsFile(statisticsJson, 'LeadStatistics.json');
        return docId != null;
    }

    /**
     * Get sample statistics computation using test data.
     * Useful for testing and demonstration.
     * @param sampleSize Number of sample records to generate
     * @return ComputeResult with statistics from sample data
     */
    @AuraEnabled
    public static ComputeResult computeFromSampleData(Integer sampleSize) {
        ComputeResult result = new ComputeResult();

        try {
            if (sampleSize == null || sampleSize < 100) {
                sampleSize = 1000; // Default
            }
            if (sampleSize > 10000) {
                sampleSize = 10000; // Max for sync processing
            }

            // Generate sample data
            List<Map<String, Object>> leads = LeadDataParser.getSampleData(sampleSize);

            // Compute statistics
            LeadStatisticsComputer computer = new LeadStatisticsComputer(leads);
            Map<String, Object> statistics = computer.computeAll();

            // Validate for counts
            LeadDataParser.ValidationResult validation = LeadDataParser.validateData(leads);

            result.success = true;
            result.statistics = statistics;
            result.statisticsJson = computer.toJson();
            result.recordCount = validation.recordCount;
            result.convertedCount = validation.convertedCount;
            result.conversionRate = validation.conversionRate;
            result.warnings = new List<String>{'Generated from sample data - not real historical data'};

        } catch (Exception e) {
            result.success = false;
            result.errorMessage = e.getMessage();
        }

        return result;
    }

    /**
     * Result wrapper class for statistics computation.
     */
    public class ComputeResult {
        @AuraEnabled public Boolean success;
        @AuraEnabled public String errorMessage;
        @AuraEnabled public Map<String, Object> statistics;
        @AuraEnabled public String statisticsJson;
        @AuraEnabled public Integer recordCount;
        @AuraEnabled public Integer convertedCount;
        @AuraEnabled public Decimal conversionRate;
        @AuraEnabled public List<String> warnings;
    }
}
