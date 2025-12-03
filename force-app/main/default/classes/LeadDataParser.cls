/**
 * LeadDataParser
 *
 * Utility class to parse CSV data containing historical lead information.
 * Handles CSV parsing with proper handling of quoted fields, commas within fields,
 * and type conversion for lead attributes.
 */
public class LeadDataParser {

    // Expected CSV columns (matching lead_historical_data.csv)
    private static final List<String> EXPECTED_COLUMNS = new List<String>{
        'lead_id', 'name', 'email', 'company', 'job_title', 'industry',
        'company_size', 'source', 'product_interest', 'decision_timeline',
        'budget_range', 'current_vendor', 'business_need', 'demo_requested',
        'trial_requested', 'webinar_attended', 'content_downloaded',
        'website_visits', 'page_views_per_session', 'total_time_spent_website',
        'email_opens', 'days_since_last_activity', 'do_not_email', 'do_not_call',
        'lead_score', 'converted'
    };

    // Boolean fields that need special parsing
    private static final Set<String> BOOLEAN_FIELDS = new Set<String>{
        'demo_requested', 'trial_requested', 'webinar_attended',
        'do_not_email', 'do_not_call', 'converted'
    };

    // Numeric fields (integer)
    private static final Set<String> INTEGER_FIELDS = new Set<String>{
        'website_visits', 'email_opens', 'days_since_last_activity', 'lead_score'
    };

    // Numeric fields (decimal)
    private static final Set<String> DECIMAL_FIELDS = new Set<String>{
        'page_views_per_session', 'total_time_spent_website'
    };

    /**
     * Parse CSV content into a list of lead maps.
     * @param csvContent The full CSV content as a string
     * @return List of maps, each representing a lead record
     */
    public static List<Map<String, Object>> parseCSV(String csvContent) {
        List<Map<String, Object>> leads = new List<Map<String, Object>>();

        if (String.isBlank(csvContent)) {
            return leads;
        }

        // Split into lines
        List<String> lines = csvContent.split('\n');
        if (lines.isEmpty()) {
            return leads;
        }

        // Parse header row
        List<String> headers = parseCSVLine(lines[0]);

        // Normalize headers (lowercase, trim)
        for (Integer i = 0; i < headers.size(); i++) {
            headers[i] = headers[i].toLowerCase().trim();
        }

        // Parse data rows
        for (Integer i = 1; i < lines.size(); i++) {
            String line = lines[i].trim();
            if (String.isBlank(line)) continue;

            List<String> values = parseCSVLine(line);

            // Create lead map
            Map<String, Object> lead = new Map<String, Object>();

            for (Integer j = 0; j < Math.min(headers.size(), values.size()); j++) {
                String header = headers[j];
                String value = values[j].trim();

                // Convert value based on field type
                Object convertedValue = convertValue(header, value);
                lead.put(header, convertedValue);
            }

            leads.add(lead);
        }

        return leads;
    }

    /**
     * Parse a single CSV line handling quoted fields.
     * @param line The CSV line to parse
     * @return List of field values
     */
    private static List<String> parseCSVLine(String line) {
        List<String> result = new List<String>();

        if (String.isBlank(line)) {
            return result;
        }

        Boolean inQuotes = false;
        String currentField = '';

        for (Integer i = 0; i < line.length(); i++) {
            String ch = line.substring(i, i + 1);

            if (ch == '"') {
                // Check for escaped quote ("")
                if (i + 1 < line.length() && line.substring(i + 1, i + 2) == '"') {
                    currentField += '"';
                    i++; // Skip next quote
                } else {
                    inQuotes = !inQuotes;
                }
            } else if (ch == ',' && !inQuotes) {
                result.add(currentField);
                currentField = '';
            } else {
                currentField += ch;
            }
        }

        // Add last field
        result.add(currentField);

        return result;
    }

    /**
     * Convert a string value to the appropriate type based on field name.
     * @param fieldName The field name
     * @param value The string value
     * @return Converted value (Boolean, Integer, Decimal, or String)
     */
    private static Object convertValue(String fieldName, String value) {
        if (String.isBlank(value)) {
            return null;
        }

        // Boolean fields
        if (BOOLEAN_FIELDS.contains(fieldName)) {
            return parseBoolean(value);
        }

        // Integer fields
        if (INTEGER_FIELDS.contains(fieldName)) {
            return parseInteger(value);
        }

        // Decimal fields
        if (DECIMAL_FIELDS.contains(fieldName)) {
            return parseDecimal(value);
        }

        // Default to string
        return value;
    }

    /**
     * Parse boolean value from various formats.
     */
    private static Boolean parseBoolean(String value) {
        if (String.isBlank(value)) return false;

        String lower = value.toLowerCase().trim();
        return lower == 'true' || lower == '1' || lower == 'yes' || lower == 't';
    }

    /**
     * Parse integer value.
     */
    private static Integer parseInteger(String value) {
        try {
            // Handle decimal strings by truncating
            if (value.contains('.')) {
                return Decimal.valueOf(value).intValue();
            }
            return Integer.valueOf(value.trim());
        } catch (Exception e) {
            return 0;
        }
    }

    /**
     * Parse decimal value.
     */
    private static Decimal parseDecimal(String value) {
        try {
            return Decimal.valueOf(value.trim());
        } catch (Exception e) {
            return 0;
        }
    }

    /**
     * Validate that parsed data has required columns.
     * @param leads The parsed lead data
     * @return Validation result with any warnings
     */
    public static ValidationResult validateData(List<Map<String, Object>> leads) {
        ValidationResult result = new ValidationResult();
        result.isValid = true;
        result.warnings = new List<String>();
        result.recordCount = leads.size();

        if (leads.isEmpty()) {
            result.isValid = false;
            result.warnings.add('No records found in CSV');
            return result;
        }

        // Check first record for required columns
        Map<String, Object> firstLead = leads[0];

        // Must have 'converted' column for statistics computation
        if (!firstLead.containsKey('converted')) {
            result.isValid = false;
            result.warnings.add('Missing required column: converted');
        }

        // Check for recommended columns
        List<String> recommendedColumns = new List<String>{
            'industry', 'company_size', 'source', 'lead_score',
            'demo_requested', 'days_since_last_activity'
        };

        for (String col : recommendedColumns) {
            if (!firstLead.containsKey(col)) {
                result.warnings.add('Missing recommended column: ' + col);
            }
        }

        // Count converted records
        Integer convertedCount = 0;
        for (Map<String, Object> lead : leads) {
            Object converted = lead.get('converted');
            if (converted != null && (Boolean)converted) {
                convertedCount++;
            }
        }

        result.convertedCount = convertedCount;
        result.conversionRate = leads.size() > 0 ?
            ((Decimal)convertedCount / leads.size() * 100).setScale(2) : 0;

        return result;
    }

    /**
     * Parse CSV from a Blob (e.g., from file upload).
     * @param fileBlob The file content as Blob
     * @return List of parsed lead maps
     */
    public static List<Map<String, Object>> parseCSVBlob(Blob fileBlob) {
        String csvContent = fileBlob.toString();
        return parseCSV(csvContent);
    }

    /**
     * Get sample data for testing (mimics a few rows from lead_historical_data.csv).
     * @param count Number of sample records to generate
     * @return List of sample lead maps
     */
    public static List<Map<String, Object>> getSampleData(Integer count) {
        List<Map<String, Object>> leads = new List<Map<String, Object>>();

        List<String> industries = new List<String>{
            'Financial Services', 'Technology', 'Healthcare',
            'Manufacturing', 'Retail', 'Professional Services'
        };

        List<String> companySizes = new List<String>{
            '1-50', '51-200', '201-500', '501-1000',
            '1001-5000', '5001-10000', '10000+'
        };

        List<String> sources = new List<String>{
            'Website Form', 'Referral', 'Social Media',
            'Paid Advertising', 'Trade Show', 'Cold Outreach'
        };

        List<String> timelines = new List<String>{
            'Immediate', '1-3 months', '3-6 months',
            '6-12 months', 'Just researching'
        };

        for (Integer i = 0; i < count; i++) {
            Boolean isHighValue = Math.random() > 0.7;
            Boolean converted = (isHighValue && Math.random() > 0.4) ||
                               (!isHighValue && Math.random() > 0.85);

            Map<String, Object> lead = new Map<String, Object>{
                'lead_id' => 'LEAD-' + String.valueOf(i + 1).leftPad(5, '0'),
                'name' => 'Test Lead ' + (i + 1),
                'company' => 'Company ' + (i + 1),
                'industry' => industries[Math.mod(i, industries.size())],
                'company_size' => companySizes[Math.mod(i, companySizes.size())],
                'source' => sources[Math.mod(i, sources.size())],
                'decision_timeline' => timelines[Math.mod(i, timelines.size())],
                'demo_requested' => isHighValue && Math.random() > 0.5,
                'trial_requested' => Math.random() > 0.7,
                'webinar_attended' => Math.random() > 0.6,
                'website_visits' => isHighValue ? (Integer)(Math.random() * 15 + 5) : (Integer)(Math.random() * 5),
                'email_opens' => isHighValue ? (Integer)(Math.random() * 10 + 3) : (Integer)(Math.random() * 3),
                'page_views_per_session' => isHighValue ? Math.random() * 5 + 2 : Math.random() * 2,
                'total_time_spent_website' => isHighValue ? Math.random() * 40 + 10 : Math.random() * 10,
                'days_since_last_activity' => isHighValue ? (Integer)(Math.random() * 14) : (Integer)(Math.random() * 60 + 14),
                'do_not_email' => Math.random() > 0.9,
                'do_not_call' => Math.random() > 0.9,
                'lead_score' => isHighValue ? (Integer)(Math.random() * 30 + 60) : (Integer)(Math.random() * 50 + 10),
                'converted' => converted
            };

            leads.add(lead);
        }

        return leads;
    }

    /**
     * Validation result wrapper class.
     */
    public class ValidationResult {
        @AuraEnabled public Boolean isValid;
        @AuraEnabled public List<String> warnings;
        @AuraEnabled public Integer recordCount;
        @AuraEnabled public Integer convertedCount;
        @AuraEnabled public Decimal conversionRate;
    }
}
