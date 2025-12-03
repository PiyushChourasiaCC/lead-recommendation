/**
 * LeadStatisticsComputer
 *
 * Computes conversion statistics and lift values from historical lead data.
 * This mirrors the Python ComputeMetrices/computeLeadStatistics.py implementation.
 *
 * Analyzes historical lead data to compute:
 * 1. Baseline conversion rate
 * 2. Conversion rates by dimension (industry, source, company_size, etc.)
 * 3. Lift values (how much better/worse than baseline)
 * 4. 2-way interaction effects (synergies)
 * 5. Recency decay analysis
 * 6. Engagement tier analysis
 * 7. Top/bottom performing segments
 */
public class LeadStatisticsComputer {

    // Minimum sample size for statistical reliability
    private static final Integer MIN_SAMPLE_SIZE = 50;

    // Categorical dimensions to analyze
    private static final List<String> CATEGORICAL_DIMENSIONS = new List<String>{
        'industry',
        'company_size',
        'source',
        'job_title',
        'product_interest',
        'decision_timeline',
        'budget_range',
        'current_vendor',
        'business_need',
        'content_downloaded'
    };

    // Boolean dimensions (intent signals)
    private static final List<String> BOOLEAN_DIMENSIONS = new List<String>{
        'demo_requested',
        'trial_requested',
        'webinar_attended',
        'do_not_email',
        'do_not_call'
    };

    // Score band definitions
    private static final List<Map<String, Object>> SCORE_BANDS = new List<Map<String, Object>>{
        new Map<String, Object>{'name' => 'Bad', 'min' => 0, 'max' => 10},
        new Map<String, Object>{'name' => 'Low', 'min' => 11, 'max' => 30},
        new Map<String, Object>{'name' => 'Medium', 'min' => 31, 'max' => 50},
        new Map<String, Object>{'name' => 'High', 'min' => 51, 'max' => 70},
        new Map<String, Object>{'name' => 'Hot', 'min' => 71, 'max' => 100}
    };

    // 2-way interaction pairs to analyze
    private static final List<List<String>> INTERACTION_PAIRS = new List<List<String>>{
        new List<String>{'industry', 'company_size'},
        new List<String>{'source', 'decision_timeline'},
        new List<String>{'source', 'demo_requested'},
        new List<String>{'industry', 'demo_requested'},
        new List<String>{'company_size', 'budget_range'},
        new List<String>{'decision_timeline', 'demo_requested'}
    };

    // Recency buckets for decay analysis
    private static final List<Map<String, Object>> RECENCY_BUCKETS = new List<Map<String, Object>>{
        new Map<String, Object>{'name' => '0-7 days', 'min' => 0, 'max' => 7},
        new Map<String, Object>{'name' => '8-14 days', 'min' => 8, 'max' => 14},
        new Map<String, Object>{'name' => '15-30 days', 'min' => 15, 'max' => 30},
        new Map<String, Object>{'name' => '31-60 days', 'min' => 31, 'max' => 60},
        new Map<String, Object>{'name' => '61-90 days', 'min' => 61, 'max' => 90},
        new Map<String, Object>{'name' => '90+ days', 'min' => 91, 'max' => 9999}
    };

    // Engagement tier definitions
    private static final List<Map<String, Object>> ENGAGEMENT_TIERS = new List<Map<String, Object>>{
        new Map<String, Object>{'name' => 'Very Low', 'min' => 0.0, 'max' => 0.2},
        new Map<String, Object>{'name' => 'Low', 'min' => 0.2, 'max' => 0.4},
        new Map<String, Object>{'name' => 'Medium', 'min' => 0.4, 'max' => 0.6},
        new Map<String, Object>{'name' => 'High', 'min' => 0.6, 'max' => 0.8},
        new Map<String, Object>{'name' => 'Very High', 'min' => 0.8, 'max' => 1.0}
    };

    // Lead data to analyze
    private List<Map<String, Object>> leadData;

    // Computed statistics
    private Map<String, Object> statistics;

    // Baseline conversion rate (cached for reuse)
    private Decimal baselineRate;

    /**
     * Constructor with lead data.
     * @param leads List of lead records as maps
     */
    public LeadStatisticsComputer(List<Map<String, Object>> leads) {
        this.leadData = leads;
        this.statistics = new Map<String, Object>();
    }

    /**
     * Main entry point - compute all statistics.
     * @return Map containing all computed statistics
     */
    public Map<String, Object> computeAll() {
        if (leadData == null || leadData.isEmpty()) {
            throw new ComputeException('No lead data provided');
        }

        // Initialize statistics structure
        initializeStatistics();

        // Compute baseline
        computeBaseline();

        // Compute by categorical dimensions
        computeCategoricalDimensions();

        // Compute by boolean dimensions (intent signals)
        computeBooleanDimensions();

        // Compute by score bands
        computeScoreBands();

        // Compute 2-way interaction effects
        computeInteractionEffects();

        // Compute recency decay
        computeRecencyDecay();

        // Compute engagement tiers
        computeEngagementTiers();

        // Identify top and bottom segments
        identifyExtremeSegments();

        return statistics;
    }

    /**
     * Initialize the statistics structure.
     */
    private void initializeStatistics() {
        Integer totalConverted = 0;
        for (Map<String, Object> lead : leadData) {
            if (getBooleanValue(lead, 'converted')) {
                totalConverted++;
            }
        }

        statistics.put('_metadata', new Map<String, Object>{
            'computed_date' => Datetime.now().format('yyyy-MM-dd HH:mm:ss'),
            'source_records' => leadData.size(),
            'converted_records' => totalConverted,
            'version' => '2.0',
            'min_sample_size' => MIN_SAMPLE_SIZE
        });

        statistics.put('baseline', new Map<String, Object>());
        statistics.put('by_dimension', new Map<String, Object>());
        statistics.put('by_intent_signal', new Map<String, Object>());
        statistics.put('by_score_band', new Map<String, Object>());
        statistics.put('interaction_effects', new Map<String, Object>());
        statistics.put('recency_decay', new Map<String, Object>());
        statistics.put('engagement_tiers', new Map<String, Object>());
        statistics.put('top_segments', new List<Map<String, Object>>());
        statistics.put('bottom_segments', new List<Map<String, Object>>());
        statistics.put('top_interactions', new List<Map<String, Object>>());
        statistics.put('bottom_interactions', new List<Map<String, Object>>());
    }

    /**
     * Compute baseline conversion rate.
     */
    private void computeBaseline() {
        Integer totalLeads = leadData.size();
        Integer totalConverted = 0;

        for (Map<String, Object> lead : leadData) {
            if (getBooleanValue(lead, 'converted')) {
                totalConverted++;
            }
        }

        baselineRate = totalLeads > 0 ? (Decimal)totalConverted / totalLeads : 0;

        Map<String, Object> baseline = new Map<String, Object>{
            'conversion_rate' => baselineRate.setScale(4),
            'total_leads' => totalLeads,
            'total_converted' => totalConverted
        };

        statistics.put('baseline', baseline);
    }

    /**
     * Compute statistics for each categorical dimension.
     */
    private void computeCategoricalDimensions() {
        Map<String, Object> byDimension = new Map<String, Object>();

        for (String dimension : CATEGORICAL_DIMENSIONS) {
            Map<String, Object> dimensionStats = computeDimensionStats(dimension);
            if (!dimensionStats.isEmpty()) {
                byDimension.put(dimension, dimensionStats);
            }
        }

        statistics.put('by_dimension', byDimension);
    }

    /**
     * Compute statistics for a single dimension.
     */
    private Map<String, Object> computeDimensionStats(String dimension) {
        // Group leads by dimension value
        Map<String, List<Map<String, Object>>> grouped = new Map<String, List<Map<String, Object>>>();

        for (Map<String, Object> lead : leadData) {
            String value = getStringValue(lead, dimension);
            if (String.isBlank(value)) continue;

            if (!grouped.containsKey(value)) {
                grouped.put(value, new List<Map<String, Object>>());
            }
            grouped.get(value).add(lead);
        }

        // Calculate stats for each value
        Map<String, Object> dimensionStats = new Map<String, Object>();

        for (String value : grouped.keySet()) {
            List<Map<String, Object>> subset = grouped.get(value);
            Integer n = subset.size();
            Integer converted = 0;

            for (Map<String, Object> lead : subset) {
                if (getBooleanValue(lead, 'converted')) {
                    converted++;
                }
            }

            Decimal convRate = n > 0 ? (Decimal)converted / n : 0;
            Decimal lift = baselineRate > 0 ? (convRate / baselineRate) - 1 : 0;
            Boolean isReliable = n >= MIN_SAMPLE_SIZE;

            dimensionStats.put(value, new Map<String, Object>{
                'conversion_rate' => convRate.setScale(4),
                'lift' => lift.setScale(4),
                'n' => n,
                'converted' => converted,
                'reliable' => isReliable
            });
        }

        return dimensionStats;
    }

    /**
     * Compute statistics for boolean dimensions (intent signals).
     */
    private void computeBooleanDimensions() {
        Map<String, Object> byIntentSignal = new Map<String, Object>();

        for (String dimension : BOOLEAN_DIMENSIONS) {
            Map<String, Object> signalStats = new Map<String, Object>();

            // Group by true/false
            List<Map<String, Object>> trueLeads = new List<Map<String, Object>>();
            List<Map<String, Object>> falseLeads = new List<Map<String, Object>>();

            for (Map<String, Object> lead : leadData) {
                if (lead.containsKey(dimension)) {
                    if (getBooleanValue(lead, dimension)) {
                        trueLeads.add(lead);
                    } else {
                        falseLeads.add(lead);
                    }
                }
            }

            // Calculate stats for true
            if (!trueLeads.isEmpty()) {
                signalStats.put('True', calculateGroupStats(trueLeads));
            }

            // Calculate stats for false
            if (!falseLeads.isEmpty()) {
                signalStats.put('False', calculateGroupStats(falseLeads));
            }

            if (!signalStats.isEmpty()) {
                byIntentSignal.put(dimension, signalStats);
            }
        }

        statistics.put('by_intent_signal', byIntentSignal);
    }

    /**
     * Calculate stats for a group of leads.
     */
    private Map<String, Object> calculateGroupStats(List<Map<String, Object>> leads) {
        Integer n = leads.size();
        Integer converted = 0;

        for (Map<String, Object> lead : leads) {
            if (getBooleanValue(lead, 'converted')) {
                converted++;
            }
        }

        Decimal convRate = n > 0 ? (Decimal)converted / n : 0;
        Decimal lift = baselineRate > 0 ? (convRate / baselineRate) - 1 : 0;
        Boolean isReliable = n >= MIN_SAMPLE_SIZE;

        return new Map<String, Object>{
            'conversion_rate' => convRate.setScale(4),
            'lift' => lift.setScale(4),
            'n' => n,
            'converted' => converted,
            'reliable' => isReliable
        };
    }

    /**
     * Compute statistics by lead score bands.
     */
    private void computeScoreBands() {
        Map<String, Object> bandStats = new Map<String, Object>();

        for (Map<String, Object> band : SCORE_BANDS) {
            String bandName = (String)band.get('name');
            Integer minScore = (Integer)band.get('min');
            Integer maxScore = (Integer)band.get('max');

            // Filter leads in this band
            List<Map<String, Object>> bandLeads = new List<Map<String, Object>>();
            for (Map<String, Object> lead : leadData) {
                Integer score = getIntegerValue(lead, 'lead_score');
                if (score >= minScore && score <= maxScore) {
                    bandLeads.add(lead);
                }
            }

            if (bandLeads.isEmpty()) continue;

            Map<String, Object> stats = calculateGroupStats(bandLeads);
            stats.put('min_score', minScore);
            stats.put('max_score', maxScore);

            bandStats.put(bandName, stats);
        }

        statistics.put('by_score_band', bandStats);
    }

    /**
     * Compute 2-way interaction effects between dimension pairs.
     * Synergy = Actual Combined Lift - (Lift_A + Lift_B)
     */
    private void computeInteractionEffects() {
        Map<String, Object> interactionStats = new Map<String, Object>();
        List<Map<String, Object>> allInteractions = new List<Map<String, Object>>();

        Map<String, Object> byDimension = (Map<String, Object>)statistics.get('by_dimension');
        Map<String, Object> byIntentSignal = (Map<String, Object>)statistics.get('by_intent_signal');

        for (List<String> pair : INTERACTION_PAIRS) {
            String dim1 = pair[0];
            String dim2 = pair[1];
            String pairKey = dim1 + '×' + dim2;

            Map<String, Object> pairStats = new Map<String, Object>();

            // Get unique values for each dimension
            Set<String> values1 = getUniqueValues(dim1);
            Set<String> values2 = getUniqueValues(dim2);

            for (String val1 : values1) {
                for (String val2 : values2) {
                    // Filter leads matching both values
                    List<Map<String, Object>> subset = filterLeads(dim1, val1, dim2, val2);

                    if (subset.size() < 10) continue; // Skip very small samples

                    // Compute combined stats
                    Map<String, Object> stats = calculateGroupStats(subset);
                    Decimal combinedLift = (Decimal)stats.get('lift');

                    // Get individual lifts
                    Decimal lift1 = getDimensionLift(dim1, val1, byDimension, byIntentSignal);
                    Decimal lift2 = getDimensionLift(dim2, val2, byDimension, byIntentSignal);

                    if (lift1 == null || lift2 == null) continue;

                    // Calculate synergy
                    Decimal expectedCombined = lift1 + lift2;
                    Decimal synergy = combinedLift - expectedCombined;

                    String comboKey = val1 + ' + ' + val2;

                    Map<String, Object> comboStats = new Map<String, Object>{
                        'conversion_rate' => stats.get('conversion_rate'),
                        'combined_lift' => combinedLift.setScale(4),
                        dim1 + '_lift' => lift1.setScale(4),
                        dim2 + '_lift' => lift2.setScale(4),
                        'expected_lift' => expectedCombined.setScale(4),
                        'synergy' => synergy.setScale(4),
                        'n' => stats.get('n'),
                        'converted' => stats.get('converted'),
                        'reliable' => stats.get('reliable')
                    };

                    pairStats.put(comboKey, comboStats);

                    allInteractions.add(new Map<String, Object>{
                        'pair' => pairKey,
                        'combination' => comboKey,
                        'synergy' => synergy,
                        'combined_lift' => combinedLift,
                        'n' => stats.get('n'),
                        'reliable' => stats.get('reliable')
                    });
                }
            }

            if (!pairStats.isEmpty()) {
                interactionStats.put(pairKey, pairStats);
            }
        }

        statistics.put('interaction_effects', interactionStats);

        // Sort and identify top/bottom interactions
        List<Map<String, Object>> reliableInteractions = new List<Map<String, Object>>();
        for (Map<String, Object> inter : allInteractions) {
            if ((Boolean)inter.get('reliable')) {
                reliableInteractions.add(inter);
            }
        }

        // Sort by synergy descending
        reliableInteractions.sort(new SynergyComparator());

        // Top 10
        List<Map<String, Object>> topInteractions = new List<Map<String, Object>>();
        for (Integer i = 0; i < Math.min(10, reliableInteractions.size()); i++) {
            topInteractions.add(reliableInteractions[i]);
        }

        // Bottom 10
        List<Map<String, Object>> bottomInteractions = new List<Map<String, Object>>();
        for (Integer i = Math.max(0, reliableInteractions.size() - 10); i < reliableInteractions.size(); i++) {
            bottomInteractions.add(reliableInteractions[i]);
        }

        statistics.put('top_interactions', topInteractions);
        statistics.put('bottom_interactions', bottomInteractions);
    }

    /**
     * Compute recency decay analysis.
     */
    private void computeRecencyDecay() {
        Map<String, Object> decayStats = new Map<String, Object>();

        for (Map<String, Object> bucket : RECENCY_BUCKETS) {
            String bucketName = (String)bucket.get('name');
            Integer minDays = (Integer)bucket.get('min');
            Integer maxDays = (Integer)bucket.get('max');

            // Filter leads in this bucket
            List<Map<String, Object>> bucketLeads = new List<Map<String, Object>>();
            for (Map<String, Object> lead : leadData) {
                Integer days = getIntegerValue(lead, 'days_since_last_activity');
                if (days >= minDays && days <= maxDays) {
                    bucketLeads.add(lead);
                }
            }

            if (bucketLeads.isEmpty()) continue;

            Map<String, Object> stats = calculateGroupStats(bucketLeads);
            stats.put('min_days', minDays);
            stats.put('max_days', maxDays);

            decayStats.put(bucketName, stats);
        }

        statistics.put('recency_decay', decayStats);
    }

    /**
     * Compute engagement tier analysis.
     */
    private void computeEngagementTiers() {
        // Calculate engagement scores for all leads
        List<Decimal> engagementScores = new List<Decimal>();
        Map<Integer, Decimal> leadEngagement = new Map<Integer, Decimal>();

        for (Integer i = 0; i < leadData.size(); i++) {
            Map<String, Object> lead = leadData[i];
            Decimal engagement = calculateEngagementScore(lead);
            engagementScores.add(engagement);
            leadEngagement.put(i, engagement);
        }

        // Sort to get percentiles
        engagementScores.sort();

        // Calculate stats for each tier
        Map<String, Object> tierStats = new Map<String, Object>();

        for (Map<String, Object> tier : ENGAGEMENT_TIERS) {
            String tierName = (String)tier.get('name');
            Decimal minPct = (Decimal)tier.get('min');
            Decimal maxPct = (Decimal)tier.get('max');

            // Get threshold values from sorted scores
            Integer minIdx = (Integer)(minPct * (engagementScores.size() - 1));
            Integer maxIdx = (Integer)(maxPct * (engagementScores.size() - 1));
            Decimal minThreshold = engagementScores[minIdx];
            Decimal maxThreshold = engagementScores[Math.min(maxIdx, engagementScores.size() - 1)];

            // Filter leads in this tier
            List<Map<String, Object>> tierLeads = new List<Map<String, Object>>();
            for (Integer i = 0; i < leadData.size(); i++) {
                Decimal score = leadEngagement.get(i);
                if (score >= minThreshold && (maxPct >= 1.0 ? score <= maxThreshold : score < maxThreshold)) {
                    tierLeads.add(leadData[i]);
                }
            }

            if (tierLeads.isEmpty()) continue;

            Map<String, Object> stats = calculateGroupStats(tierLeads);
            stats.put('percentile_min', minPct);
            stats.put('percentile_max', maxPct);

            tierStats.put(tierName, stats);
        }

        statistics.put('engagement_tiers', tierStats);
    }

    /**
     * Calculate engagement score for a lead.
     */
    private Decimal calculateEngagementScore(Map<String, Object> lead) {
        Decimal score = 0;
        Integer factors = 0;

        // Website visits (normalized 0-20 -> 0-1)
        Integer visits = getIntegerValue(lead, 'website_visits');
        if (visits > 0) {
            score += Math.min(visits, 20) / 20.0;
            factors++;
        }

        // Page views per session (normalized 0-10 -> 0-1)
        Decimal pageViews = getDecimalValue(lead, 'page_views_per_session');
        if (pageViews > 0) {
            score += Math.min(pageViews, 10) / 10.0;
            factors++;
        }

        // Total time spent (normalized 0-60 -> 0-1)
        Decimal timeSpent = getDecimalValue(lead, 'total_time_spent_website');
        if (timeSpent > 0) {
            score += Math.min(timeSpent, 60) / 60.0;
            factors++;
        }

        // Email opens (normalized 0-20 -> 0-1)
        Integer emailOpens = getIntegerValue(lead, 'email_opens');
        if (emailOpens > 0) {
            score += Math.min(emailOpens, 20) / 20.0;
            factors++;
        }

        return factors > 0 ? score / factors : 0;
    }

    /**
     * Identify top and bottom performing segments.
     */
    private void identifyExtremeSegments() {
        List<Map<String, Object>> allSegments = new List<Map<String, Object>>();

        Map<String, Object> byDimension = (Map<String, Object>)statistics.get('by_dimension');

        for (String dimension : byDimension.keySet()) {
            Map<String, Object> values = (Map<String, Object>)byDimension.get(dimension);
            for (String value : values.keySet()) {
                Map<String, Object> stats = (Map<String, Object>)values.get(value);
                allSegments.add(new Map<String, Object>{
                    'dimension' => dimension,
                    'value' => value,
                    'conversion_rate' => stats.get('conversion_rate'),
                    'lift' => stats.get('lift'),
                    'n' => stats.get('n'),
                    'reliable' => stats.get('reliable')
                });
            }
        }

        // Sort by lift descending
        allSegments.sort(new LiftComparator());

        // Top 10 reliable segments
        List<Map<String, Object>> topSegments = new List<Map<String, Object>>();
        for (Map<String, Object> seg : allSegments) {
            if ((Boolean)seg.get('reliable') && topSegments.size() < 10) {
                topSegments.add(seg);
            }
        }

        // Bottom 10 reliable segments (reverse iteration)
        List<Map<String, Object>> bottomSegments = new List<Map<String, Object>>();
        for (Integer i = allSegments.size() - 1; i >= 0 && bottomSegments.size() < 10; i--) {
            Map<String, Object> seg = allSegments[i];
            if ((Boolean)seg.get('reliable')) {
                bottomSegments.add(seg);
            }
        }

        statistics.put('top_segments', topSegments);
        statistics.put('bottom_segments', bottomSegments);
    }

    // ==================== Helper Methods ====================

    private Set<String> getUniqueValues(String dimension) {
        Set<String> values = new Set<String>();

        // For boolean dimensions
        if (BOOLEAN_DIMENSIONS.contains(dimension)) {
            values.add('True');
            values.add('False');
            return values;
        }

        // For categorical dimensions
        for (Map<String, Object> lead : leadData) {
            String value = getStringValue(lead, dimension);
            if (String.isNotBlank(value)) {
                values.add(value);
            }
        }
        return values;
    }

    private List<Map<String, Object>> filterLeads(String dim1, String val1, String dim2, String val2) {
        List<Map<String, Object>> result = new List<Map<String, Object>>();

        for (Map<String, Object> lead : leadData) {
            Boolean match1 = matchesDimensionValue(lead, dim1, val1);
            Boolean match2 = matchesDimensionValue(lead, dim2, val2);

            if (match1 && match2) {
                result.add(lead);
            }
        }

        return result;
    }

    private Boolean matchesDimensionValue(Map<String, Object> lead, String dimension, String value) {
        if (BOOLEAN_DIMENSIONS.contains(dimension)) {
            Boolean boolVal = getBooleanValue(lead, dimension);
            return (value == 'True' && boolVal) || (value == 'False' && !boolVal);
        }

        String leadVal = getStringValue(lead, dimension);
        return value.equals(leadVal);
    }

    private Decimal getDimensionLift(String dimension, String value,
                                     Map<String, Object> byDimension,
                                     Map<String, Object> byIntentSignal) {
        // Check categorical dimensions
        if (byDimension.containsKey(dimension)) {
            Map<String, Object> dimStats = (Map<String, Object>)byDimension.get(dimension);
            if (dimStats.containsKey(value)) {
                Map<String, Object> stats = (Map<String, Object>)dimStats.get(value);
                return (Decimal)stats.get('lift');
            }
        }

        // Check boolean dimensions
        if (byIntentSignal.containsKey(dimension)) {
            Map<String, Object> sigStats = (Map<String, Object>)byIntentSignal.get(dimension);
            if (sigStats.containsKey(value)) {
                Map<String, Object> stats = (Map<String, Object>)sigStats.get(value);
                return (Decimal)stats.get('lift');
            }
        }

        return null;
    }

    private String getStringValue(Map<String, Object> lead, String field) {
        Object val = lead.get(field);
        return val != null ? String.valueOf(val) : null;
    }

    private Integer getIntegerValue(Map<String, Object> lead, String field) {
        Object val = lead.get(field);
        if (val == null) return 0;
        if (val instanceof Integer) return (Integer)val;
        if (val instanceof Decimal) return ((Decimal)val).intValue();
        if (val instanceof String) {
            try {
                return Integer.valueOf((String)val);
            } catch (Exception e) {
                return 0;
            }
        }
        return 0;
    }

    private Decimal getDecimalValue(Map<String, Object> lead, String field) {
        Object val = lead.get(field);
        if (val == null) return 0;
        if (val instanceof Decimal) return (Decimal)val;
        if (val instanceof Integer) return Decimal.valueOf((Integer)val);
        if (val instanceof String) {
            try {
                return Decimal.valueOf((String)val);
            } catch (Exception e) {
                return 0;
            }
        }
        return 0;
    }

    private Boolean getBooleanValue(Map<String, Object> lead, String field) {
        Object val = lead.get(field);
        if (val == null) return false;
        if (val instanceof Boolean) return (Boolean)val;
        if (val instanceof String) {
            String strVal = ((String)val).toLowerCase();
            return strVal == 'true' || strVal == '1' || strVal == 'yes';
        }
        if (val instanceof Integer) return (Integer)val == 1;
        return false;
    }

    /**
     * Convert statistics to JSON string.
     */
    public String toJson() {
        return JSON.serializePretty(statistics);
    }

    /**
     * Comparator for sorting by lift.
     */
    private class LiftComparator implements Comparator<Map<String, Object>> {
        public Integer compare(Map<String, Object> a, Map<String, Object> b) {
            Decimal liftA = (Decimal)a.get('lift');
            Decimal liftB = (Decimal)b.get('lift');
            // Descending order
            if (liftB > liftA) return 1;
            if (liftB < liftA) return -1;
            return 0;
        }
    }

    /**
     * Comparator for sorting by synergy.
     */
    private class SynergyComparator implements Comparator<Map<String, Object>> {
        public Integer compare(Map<String, Object> a, Map<String, Object> b) {
            Decimal synA = (Decimal)a.get('synergy');
            Decimal synB = (Decimal)b.get('synergy');
            // Descending order
            if (synB > synA) return 1;
            if (synB < synA) return -1;
            return 0;
        }
    }

    /**
     * Custom exception for computation errors.
     */
    public class ComputeException extends Exception {}
}
