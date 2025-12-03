/**
 * SimilarLeadAnalyzer
 *
 * Analyzes similar leads from Azure Search to provide statistical insights
 * and patterns for the LLM recommendation engine.
 * This implementation mirrors the Python similar_lead_analyzer.py.
 */
public class SimilarLeadAnalyzer {

    private List<Map<String, Object>> convertedLeads;
    private List<Map<String, Object>> nonConvertedLeads;

    /**
     * Constructor - Initialize analyzer with similar leads.
     */
    public SimilarLeadAnalyzer(List<Map<String, Object>> convertedLeads, List<Map<String, Object>> nonConvertedLeads) {
        this.convertedLeads = convertedLeads != null ? convertedLeads : new List<Map<String, Object>>();
        this.nonConvertedLeads = nonConvertedLeads != null ? nonConvertedLeads : new List<Map<String, Object>>();
    }

    /**
     * Format analysis as a text summary suitable for LLM prompt.
     */
    public String formatForLLM() {
        Map<String, Object> summary = generateSummary();
        List<String> lines = new List<String>();

        lines.add('============================================================');
        lines.add('SIMILAR LEADS ANALYSIS');
        lines.add('============================================================');
        lines.add('(Balanced sample: equal converted/non-converted for pattern comparison)');

        // Overview
        Map<String, Object> summaryData = (Map<String, Object>)summary.get('summary');
        lines.add('');
        lines.add('Total Similar Leads Analyzed: ' + summaryData.get('total_similar_leads'));
        lines.add('- Converted: ' + summaryData.get('converted_count'));
        lines.add('- Not Converted: ' + summaryData.get('non_converted_count'));

        // Converted leads analysis
        lines.add('');
        lines.add('----------------------------------------');
        lines.add('CONVERTED SIMILAR LEADS');
        lines.add('----------------------------------------');
        Map<String, Object> conv = (Map<String, Object>)summary.get('converted_analysis');
        if ((Integer)conv.get('count') > 0) {
            lines.add('Count: ' + conv.get('count'));

            if (conv.containsKey('top_industries')) {
                lines.add('Top Industries: ' + formatTopValues((List<TopValue>)conv.get('top_industries')));
            }
            if (conv.containsKey('top_company_sizes')) {
                lines.add('Top Company Sizes: ' + formatTopValues((List<TopValue>)conv.get('top_company_sizes')));
            }
            if (conv.containsKey('top_sources')) {
                lines.add('Top Sources: ' + formatTopValues((List<TopValue>)conv.get('top_sources')));
            }
            if (conv.containsKey('top_timelines')) {
                lines.add('Top Timelines: ' + formatTopValues((List<TopValue>)conv.get('top_timelines')));
            }
            if (conv.containsKey('demo_requested_rate') && conv.get('demo_requested_rate') != null) {
                lines.add('Demo Requested: ' + ((Decimal)conv.get('demo_requested_rate')).setScale(0) + '%');
            }
            if (conv.containsKey('trial_requested_rate') && conv.get('trial_requested_rate') != null) {
                lines.add('Trial Requested: ' + ((Decimal)conv.get('trial_requested_rate')).setScale(0) + '%');
            }
            if (conv.containsKey('avg_days_since_last_activity') && conv.get('avg_days_since_last_activity') != null) {
                lines.add('Avg Days Since Last Activity: ' + ((Decimal)conv.get('avg_days_since_last_activity')).setScale(0));
            }
            if (conv.containsKey('avg_lead_score') && conv.get('avg_lead_score') != null) {
                lines.add('Avg Lead Score: ' + ((Decimal)conv.get('avg_lead_score')).setScale(0));
            }
        } else {
            lines.add('No converted similar leads found');
        }

        // Non-converted leads analysis
        lines.add('');
        lines.add('----------------------------------------');
        lines.add('NON-CONVERTED SIMILAR LEADS');
        lines.add('----------------------------------------');
        Map<String, Object> nonConv = (Map<String, Object>)summary.get('non_converted_analysis');
        if ((Integer)nonConv.get('count') > 0) {
            lines.add('Count: ' + nonConv.get('count'));

            if (nonConv.containsKey('top_industries')) {
                lines.add('Top Industries: ' + formatTopValues((List<TopValue>)nonConv.get('top_industries')));
            }
            if (nonConv.containsKey('top_company_sizes')) {
                lines.add('Top Company Sizes: ' + formatTopValues((List<TopValue>)nonConv.get('top_company_sizes')));
            }
            if (nonConv.containsKey('top_sources')) {
                lines.add('Top Sources: ' + formatTopValues((List<TopValue>)nonConv.get('top_sources')));
            }
            if (nonConv.containsKey('top_timelines')) {
                lines.add('Top Timelines: ' + formatTopValues((List<TopValue>)nonConv.get('top_timelines')));
            }
            if (nonConv.containsKey('demo_requested_rate') && nonConv.get('demo_requested_rate') != null) {
                lines.add('Demo Requested: ' + ((Decimal)nonConv.get('demo_requested_rate')).setScale(0) + '%');
            }
            if (nonConv.containsKey('trial_requested_rate') && nonConv.get('trial_requested_rate') != null) {
                lines.add('Trial Requested: ' + ((Decimal)nonConv.get('trial_requested_rate')).setScale(0) + '%');
            }
            if (nonConv.containsKey('avg_days_since_last_activity') && nonConv.get('avg_days_since_last_activity') != null) {
                lines.add('Avg Days Since Last Activity: ' + ((Decimal)nonConv.get('avg_days_since_last_activity')).setScale(0));
            }
            if (nonConv.containsKey('avg_lead_score') && nonConv.get('avg_lead_score') != null) {
                lines.add('Avg Lead Score: ' + ((Decimal)nonConv.get('avg_lead_score')).setScale(0));
            }
        } else {
            lines.add('No non-converted similar leads found');
        }

        // Success patterns
        lines.add('');
        lines.add('----------------------------------------');
        lines.add('KEY SUCCESS PATTERNS');
        lines.add('----------------------------------------');
        Map<String, Object> successPatterns = (Map<String, Object>)summary.get('success_patterns');
        List<String> patterns = (List<String>)successPatterns.get('patterns');
        if (patterns != null && !patterns.isEmpty()) {
            for (String pattern : patterns) {
                lines.add('- ' + pattern);
            }
        } else {
            lines.add('No significant patterns identified');
        }

        lines.add('');
        lines.add('============================================================');

        return String.join(lines, '\n');
    }

    /**
     * Generate complete summary of similar leads analysis.
     */
    public Map<String, Object> generateSummary() {
        Map<String, Object> convertedAnalysis = analyzeGroup(convertedLeads, 'Converted Similar Leads');
        Map<String, Object> nonConvertedAnalysis = analyzeGroup(nonConvertedLeads, 'Non-Converted Similar Leads');
        Map<String, Object> successPatterns = identifySuccessPatterns();

        // Note: We fetch equal numbers of converted/non-converted leads for balanced comparison
        // so conversion rate would always be ~50% and is not meaningful here
        Integer totalSimilar = convertedLeads.size() + nonConvertedLeads.size();

        return new Map<String, Object>{
            'summary' => new Map<String, Object>{
                'total_similar_leads' => totalSimilar,
                'converted_count' => convertedLeads.size(),
                'non_converted_count' => nonConvertedLeads.size()
            },
            'converted_analysis' => convertedAnalysis,
            'non_converted_analysis' => nonConvertedAnalysis,
            'success_patterns' => successPatterns
        };
    }

    /**
     * Analyze a single group of leads.
     */
    private Map<String, Object> analyzeGroup(List<Map<String, Object>> leads, String groupName) {
        Map<String, Object> analysis = new Map<String, Object>{
            'group' => groupName,
            'count' => leads.size()
        };

        if (leads.isEmpty()) {
            analysis.put('message', 'No similar leads found');
            return analysis;
        }

        // Top values for various fields
        analysis.put('top_industries', getTopValues(leads, 'industry', 3));
        analysis.put('top_company_sizes', getTopValues(leads, 'company_size', 3));
        analysis.put('top_countries', getTopValues(leads, 'country', 3));
        analysis.put('top_sources', getTopValues(leads, 'source', 3));
        analysis.put('top_products', getTopValues(leads, 'product_interest', 3));
        analysis.put('top_business_needs', getTopValues(leads, 'business_need', 3));
        analysis.put('top_timelines', getTopValues(leads, 'decision_timeline', 3));
        analysis.put('top_budgets', getTopValues(leads, 'budget_range', 3));

        // Boolean rates
        analysis.put('demo_requested_rate', getBooleanRate(leads, 'demo_requested'));
        analysis.put('trial_requested_rate', getBooleanRate(leads, 'trial_requested'));
        analysis.put('webinar_attended_rate', getBooleanRate(leads, 'webinar_attended'));

        // Numeric averages
        analysis.put('avg_website_visits', getMean(leads, 'website_visits'));
        analysis.put('avg_email_opens', getMean(leads, 'email_opens'));
        analysis.put('avg_days_since_last_activity', getMean(leads, 'days_since_last_activity'));
        analysis.put('avg_lead_score', getMean(leads, 'lead_score'));

        return analysis;
    }

    /**
     * Identify patterns that distinguish converted leads.
     */
    private Map<String, Object> identifySuccessPatterns() {
        List<String> patterns = new List<String>();

        // Demo request comparison
        Decimal convDemo = getBooleanRate(convertedLeads, 'demo_requested');
        Decimal nonConvDemo = getBooleanRate(nonConvertedLeads, 'demo_requested');
        if (convDemo != null && nonConvDemo != null && convDemo > nonConvDemo + 10) {
            patterns.add('Converted leads had higher demo request rate (' +
                convDemo.setScale(0) + '% vs ' + nonConvDemo.setScale(0) + '%)');
        }

        // Trial request comparison
        Decimal convTrial = getBooleanRate(convertedLeads, 'trial_requested');
        Decimal nonConvTrial = getBooleanRate(nonConvertedLeads, 'trial_requested');
        if (convTrial != null && nonConvTrial != null && convTrial > nonConvTrial + 10) {
            patterns.add('Converted leads had higher trial request rate (' +
                convTrial.setScale(0) + '% vs ' + nonConvTrial.setScale(0) + '%)');
        }

        // Recency comparison
        Decimal convRecency = getMean(convertedLeads, 'days_since_last_activity');
        Decimal nonConvRecency = getMean(nonConvertedLeads, 'days_since_last_activity');
        if (convRecency != null && nonConvRecency != null && convRecency < nonConvRecency - 10) {
            patterns.add('Converted leads were more recently active (' +
                convRecency.setScale(0) + ' days vs ' + nonConvRecency.setScale(0) + ' days)');
        }

        // Lead score comparison
        Decimal convScore = getMean(convertedLeads, 'lead_score');
        Decimal nonConvScore = getMean(nonConvertedLeads, 'lead_score');
        if (convScore != null && nonConvScore != null && convScore > nonConvScore + 5) {
            patterns.add('Converted leads had higher lead scores (' +
                convScore.setScale(0) + ' vs ' + nonConvScore.setScale(0) + ')');
        }

        return new Map<String, Object>{
            'patterns' => patterns,
            'converted_count' => convertedLeads.size(),
            'non_converted_count' => nonConvertedLeads.size()
        };
    }

    /**
     * Get top N most common values for a field.
     */
    private List<TopValue> getTopValues(List<Map<String, Object>> leads, String fieldName, Integer topN) {
        Map<String, Integer> counts = new Map<String, Integer>();
        Integer total = 0;

        for (Map<String, Object> lead : leads) {
            Object val = lead.get(fieldName);
            if (val != null) {
                String strVal = String.valueOf(val);
                counts.put(strVal, counts.containsKey(strVal) ? counts.get(strVal) + 1 : 1);
                total++;
            }
        }

        // Sort by count descending
        List<TopValue> result = new List<TopValue>();
        for (String key : counts.keySet()) {
            Decimal pct = total > 0 ? (Decimal.valueOf(counts.get(key)) / Decimal.valueOf(total) * 100) : 0;
            result.add(new TopValue(key, pct));
        }

        result.sort();

        // Return top N
        List<TopValue> topResults = new List<TopValue>();
        for (Integer i = 0; i < Math.min(topN, result.size()); i++) {
            topResults.add(result[i]);
        }

        return topResults;
    }

    /**
     * Get mean value for a numeric field.
     */
    private Decimal getMean(List<Map<String, Object>> leads, String fieldName) {
        Decimal sum = 0;
        Integer count = 0;

        for (Map<String, Object> lead : leads) {
            Object val = lead.get(fieldName);
            if (val != null) {
                try {
                    sum += Decimal.valueOf(String.valueOf(val));
                    count++;
                } catch (Exception e) {
                    // Skip non-numeric values
                }
            }
        }

        return count > 0 ? sum / count : null;
    }

    /**
     * Get percentage of true values for a boolean field.
     */
    private Decimal getBooleanRate(List<Map<String, Object>> leads, String fieldName) {
        Integer trueCount = 0;
        Integer total = 0;

        for (Map<String, Object> lead : leads) {
            Object val = lead.get(fieldName);
            if (val != null) {
                Boolean boolVal = val instanceof Boolean
                    ? (Boolean)val
                    : String.valueOf(val).toLowerCase() == 'true';
                if (boolVal) {
                    trueCount++;
                }
                total++;
            }
        }

        return total > 0 ? (Decimal.valueOf(trueCount) / Decimal.valueOf(total) * 100) : null;
    }

    /**
     * Format top values list as string.
     */
    private String formatTopValues(List<TopValue> values) {
        List<String> parts = new List<String>();
        for (TopValue tv : values) {
            parts.add(tv.value + ' (' + tv.percentage.setScale(1) + '%)');
        }
        return String.join(parts, ', ');
    }

    /**
     * Helper class for top values with percentage.
     */
    public class TopValue implements Comparable {
        public String value;
        public Decimal percentage;

        public TopValue(String value, Decimal percentage) {
            this.value = value;
            this.percentage = percentage;
        }

        public Integer compareTo(Object other) {
            TopValue otherVal = (TopValue)other;
            // Sort descending by percentage
            if (this.percentage > otherVal.percentage) return -1;
            if (this.percentage < otherVal.percentage) return 1;
            return 0;
        }
    }
}
