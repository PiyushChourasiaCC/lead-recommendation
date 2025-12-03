/**
 * LeadMetricsProvider
 *
 * Provides all statistics lookups from pre-computed JSON.
 * This implementation mirrors the Python lead_metrics_provider.py.
 *
 * Responsibilities:
 * - Load and access pre-computed statistics from Static Resource
 * - Look up lift values for individual attributes
 * - Look up interaction effects (synergy) for attribute combinations
 * - Extract all metrics for a lead (lifts, interactions, segments)
 */
public class LeadMetricsProvider {

    private Map<String, Object> statistics;
    private Boolean isLoaded = false;

    // Singleton pattern for caching
    private static LeadMetricsProvider instance;

    public static LeadMetricsProvider getInstance() {
        if (instance == null) {
            instance = new LeadMetricsProvider();
        }
        return instance;
    }

    public LeadMetricsProvider() {
        loadStatistics();
    }

    /**
     * Load pre-computed lead statistics from Static Resource.
     */
    private void loadStatistics() {
        if (isLoaded) return;

        try {
            StaticResource sr = [SELECT Body FROM StaticResource WHERE Name = 'LeadStatistics' LIMIT 1];
            String jsonContent = sr.Body.toString();
            statistics = (Map<String, Object>)JSON.deserializeUntyped(jsonContent);
            isLoaded = true;
        } catch (Exception e) {
            System.debug('Error loading statistics: ' + e.getMessage());
            statistics = new Map<String, Object>();
        }
    }

    /**
     * Get lift value for a dimension-value pair.
     *
     * @param dimension The dimension name (e.g., 'industry', 'company_size')
     * @param value The value to look up (e.g., 'Financial Services', '10000+')
     * @return Lift value as Decimal, or null if not found
     */
    public Decimal getLiftValue(String dimension, String value) {
        if (statistics == null || String.isBlank(dimension) || String.isBlank(value)) {
            return null;
        }

        // Check in by_dimension
        Map<String, Object> byDimension = (Map<String, Object>)statistics.get('by_dimension');
        if (byDimension != null && byDimension.containsKey(dimension)) {
            Map<String, Object> dimValues = (Map<String, Object>)byDimension.get(dimension);
            if (dimValues != null && dimValues.containsKey(value)) {
                Map<String, Object> valueData = (Map<String, Object>)dimValues.get(value);
                if (valueData != null && valueData.containsKey('lift')) {
                    return (Decimal)valueData.get('lift');
                }
            }
        }

        // Check in by_intent_signal for boolean fields
        Map<String, Object> byIntent = (Map<String, Object>)statistics.get('by_intent_signal');
        if (byIntent != null && byIntent.containsKey(dimension)) {
            Map<String, Object> intentValues = (Map<String, Object>)byIntent.get(dimension);
            String key = (value == 'true' || value == 'True' || value == '1') ? 'True' : 'False';
            if (intentValues != null && intentValues.containsKey(key)) {
                Map<String, Object> keyData = (Map<String, Object>)intentValues.get(key);
                if (keyData != null && keyData.containsKey('lift')) {
                    return (Decimal)keyData.get('lift');
                }
            }
        }

        return null;
    }

    /**
     * Get full statistics object for a specific dimension and value.
     * Returns the complete stats including lift, conversion_rate, n, etc.
     *
     * @param dimension The dimension name
     * @param value The value within that dimension
     * @return Map containing all stats, or null if not found
     */
    public Map<String, Object> getStatsForValue(String dimension, String value) {
        if (statistics == null || String.isBlank(dimension) || String.isBlank(value)) {
            return null;
        }

        // Check in by_dimension
        Map<String, Object> byDimension = (Map<String, Object>)statistics.get('by_dimension');
        if (byDimension != null && byDimension.containsKey(dimension)) {
            Map<String, Object> dimValues = (Map<String, Object>)byDimension.get(dimension);
            if (dimValues != null && dimValues.containsKey(value)) {
                return (Map<String, Object>)dimValues.get(value);
            }
        }

        // Check in by_intent_signal for boolean fields
        Map<String, Object> byIntent = (Map<String, Object>)statistics.get('by_intent_signal');
        if (byIntent != null && byIntent.containsKey(dimension)) {
            Map<String, Object> intentValues = (Map<String, Object>)byIntent.get(dimension);
            String key = (value == 'true' || value == 'True' || value == '1') ? 'True' : 'False';
            if (intentValues != null && intentValues.containsKey(key)) {
                return (Map<String, Object>)intentValues.get(key);
            }
        }

        return null;
    }

    /**
     * Get lift value based on recency bucket.
     */
    public Decimal getRecencyLift(Integer daysSinceLastActivity) {
        if (statistics == null || daysSinceLastActivity == null) {
            return null;
        }

        Map<String, Object> recencyDecay = (Map<String, Object>)statistics.get('recency_decay');
        if (recencyDecay == null) return null;

        String bucket;
        if (daysSinceLastActivity <= 7) {
            bucket = '0-7 days';
        } else if (daysSinceLastActivity <= 14) {
            bucket = '8-14 days';
        } else if (daysSinceLastActivity <= 30) {
            bucket = '15-30 days';
        } else if (daysSinceLastActivity <= 60) {
            bucket = '31-60 days';
        } else if (daysSinceLastActivity <= 90) {
            bucket = '61-90 days';
        } else {
            bucket = '90+ days';
        }

        if (recencyDecay.containsKey(bucket)) {
            Map<String, Object> bucketData = (Map<String, Object>)recencyDecay.get(bucket);
            if (bucketData != null && bucketData.containsKey('lift')) {
                return (Decimal)bucketData.get('lift');
            }
        }

        return null;
    }

    /**
     * Get full statistics for recency bucket.
     * Returns the complete stats including lift, conversion_rate, n, etc.
     *
     * @param daysSinceLastActivity Days since last activity
     * @return Map containing all stats for the recency bucket, or null if not found
     */
    public Map<String, Object> getRecencyStats(Integer daysSinceLastActivity) {
        if (statistics == null || daysSinceLastActivity == null) {
            return null;
        }

        Map<String, Object> recencyDecay = (Map<String, Object>)statistics.get('recency_decay');
        if (recencyDecay == null) return null;

        String bucket;
        if (daysSinceLastActivity <= 7) {
            bucket = '0-7 days';
        } else if (daysSinceLastActivity <= 14) {
            bucket = '8-14 days';
        } else if (daysSinceLastActivity <= 30) {
            bucket = '15-30 days';
        } else if (daysSinceLastActivity <= 60) {
            bucket = '31-60 days';
        } else if (daysSinceLastActivity <= 90) {
            bucket = '61-90 days';
        } else {
            bucket = '90+ days';
        }

        if (recencyDecay.containsKey(bucket)) {
            return (Map<String, Object>)recencyDecay.get(bucket);
        }

        return null;
    }

    /**
     * Get baseline conversion metrics.
     */
    public Map<String, Object> getBaseline() {
        if (statistics == null) return new Map<String, Object>();
        Map<String, Object> baseline = (Map<String, Object>)statistics.get('baseline');
        return baseline != null ? baseline : new Map<String, Object>();
    }

    /**
     * Get interaction effect (synergy) for a pair of attributes.
     */
    public Map<String, Object> getInteractionEffect(String dim1, String val1, String dim2, String val2) {
        if (statistics == null) return null;

        Map<String, Object> interactions = (Map<String, Object>)statistics.get('interaction_effects');
        if (interactions == null) return null;

        // Try both orderings of the pair key
        String pairKey1 = dim1 + '×' + dim2;
        String pairKey2 = dim2 + '×' + dim1;

        // Try combination format: "Value1 + Value2"
        String combo1 = val1 + ' + ' + val2;
        String combo2 = val2 + ' + ' + val1;

        // Check first pair ordering
        if (interactions.containsKey(pairKey1)) {
            Map<String, Object> pairData = (Map<String, Object>)interactions.get(pairKey1);
            if (pairData.containsKey(combo1)) {
                return (Map<String, Object>)pairData.get(combo1);
            }
            if (pairData.containsKey(combo2)) {
                return (Map<String, Object>)pairData.get(combo2);
            }
        }

        // Check second pair ordering
        if (interactions.containsKey(pairKey2)) {
            Map<String, Object> pairData = (Map<String, Object>)interactions.get(pairKey2);
            if (pairData.containsKey(combo2)) {
                return (Map<String, Object>)pairData.get(combo2);
            }
            if (pairData.containsKey(combo1)) {
                return (Map<String, Object>)pairData.get(combo1);
            }
        }

        return null;
    }

    /**
     * Get score band info based on lead score.
     */
    public Map<String, Object> getScoreBandInfo(Integer leadScore) {
        if (statistics == null || leadScore == null) return null;

        Map<String, Object> scoreBands = (Map<String, Object>)statistics.get('by_score_band');
        if (scoreBands == null) return null;

        for (String bandName : scoreBands.keySet()) {
            Map<String, Object> bandData = (Map<String, Object>)scoreBands.get(bandName);
            Integer minScore = bandData.containsKey('min_score') ? Integer.valueOf(bandData.get('min_score')) : 0;
            Integer maxScore = bandData.containsKey('max_score') ? Integer.valueOf(bandData.get('max_score')) : 100;

            if (leadScore >= minScore && leadScore <= maxScore) {
                Map<String, Object> result = new Map<String, Object>();
                result.put('band', bandName);
                result.putAll(bandData);
                return result;
            }
        }

        return null;
    }

    /**
     * Check if lead attributes match any top or bottom performing segments.
     */
    public Map<String, List<Map<String, Object>>> getMatchingSegments(Map<String, Object> lead) {
        Map<String, List<Map<String, Object>>> matches = new Map<String, List<Map<String, Object>>>{
            'top' => new List<Map<String, Object>>(),
            'bottom' => new List<Map<String, Object>>()
        };

        if (statistics == null) return matches;

        List<Object> topSegments = (List<Object>)statistics.get('top_segments');
        List<Object> bottomSegments = (List<Object>)statistics.get('bottom_segments');

        // Check top segments
        if (topSegments != null) {
            for (Object segObj : topSegments) {
                Map<String, Object> segment = (Map<String, Object>)segObj;
                String dim = (String)segment.get('dimension');
                String val = (String)segment.get('value');
                if (lead.get(dim) == val) {
                    matches.get('top').add(segment);
                }
            }
        }

        // Check bottom segments
        if (bottomSegments != null) {
            for (Object segObj : bottomSegments) {
                Map<String, Object> segment = (Map<String, Object>)segObj;
                String dim = (String)segment.get('dimension');
                String val = (String)segment.get('value');
                if (lead.get(dim) == val) {
                    matches.get('bottom').add(segment);
                }
            }
        }

        return matches;
    }

    /**
     * Check if lead's attribute combinations match any top or bottom interactions.
     */
    public Map<String, List<Map<String, Object>>> getMatchingInteractions(Map<String, Object> lead) {
        Map<String, List<Map<String, Object>>> matches = new Map<String, List<Map<String, Object>>>{
            'top' => new List<Map<String, Object>>(),
            'bottom' => new List<Map<String, Object>>()
        };

        if (statistics == null) return matches;

        List<Object> topInteractions = (List<Object>)statistics.get('top_interactions');
        List<Object> bottomInteractions = (List<Object>)statistics.get('bottom_interactions');

        // Check top interactions
        if (topInteractions != null) {
            for (Object interObj : topInteractions) {
                Map<String, Object> interaction = (Map<String, Object>)interObj;
                if (checkInteractionMatch(lead, interaction)) {
                    matches.get('top').add(interaction);
                }
            }
        }

        // Check bottom interactions
        if (bottomInteractions != null) {
            for (Object interObj : bottomInteractions) {
                Map<String, Object> interaction = (Map<String, Object>)interObj;
                if (checkInteractionMatch(lead, interaction)) {
                    matches.get('bottom').add(interaction);
                }
            }
        }

        return matches;
    }

    private Boolean checkInteractionMatch(Map<String, Object> lead, Map<String, Object> interaction) {
        String combination = (String)interaction.get('combination');
        if (String.isBlank(combination) || !combination.contains(' + ')) {
            return false;
        }

        List<String> values = combination.split(' \\+ ');
        if (values.size() != 2) return false;

        String val1 = values[0].trim();
        String val2 = values[1].trim();

        String pair = (String)interaction.get('pair');
        if (String.isBlank(pair) || !pair.contains('×')) {
            return false;
        }

        List<String> dims = pair.split('×');
        if (dims.size() != 2) return false;

        String dim1 = dims[0].trim();
        String dim2 = dims[1].trim();

        String leadVal1 = String.valueOf(lead.get(dim1));
        String leadVal2 = String.valueOf(lead.get(dim2));

        return (leadVal1 == val1 && leadVal2 == val2) || (leadVal1 == val2 && leadVal2 == val1);
    }

    /**
     * Extract all relevant interaction effects for a lead's attribute combinations.
     */
    public List<Map<String, Object>> extractInteractionEffectsForLead(Map<String, Object> lead) {
        List<Map<String, Object>> effects = new List<Map<String, Object>>();

        // Define the attribute pairs to check
        List<List<String>> attributePairs = new List<List<String>>{
            new List<String>{'industry', 'company_size'},
            new List<String>{'source', 'decision_timeline'},
            new List<String>{'decision_timeline', 'demo_requested'},
            new List<String>{'company_size', 'budget_range'}
        };

        for (List<String> pair : attributePairs) {
            String dim1 = pair[0];
            String dim2 = pair[1];

            Object val1Obj = lead.get(dim1);
            Object val2Obj = lead.get(dim2);

            if (val1Obj == null || val2Obj == null) continue;

            String val1 = String.valueOf(val1Obj);
            String val2 = String.valueOf(val2Obj);

            Map<String, Object> effect = getInteractionEffect(dim1, val1, dim2, val2);
            if (effect != null) {
                Map<String, Object> effectResult = new Map<String, Object>{
                    'pair' => dim1 + ' × ' + dim2,
                    'combination' => val1 + ' + ' + val2,
                    'synergy' => effect.get('synergy'),
                    'combined_lift' => effect.get('combined_lift'),
                    'expected_lift' => effect.get('expected_lift')
                };
                effects.add(effectResult);
            }
        }

        return effects;
    }

    /**
     * Extract lift values for all known lead attributes.
     */
    public Map<String, Map<String, Object>> extractLiftsForLead(Map<String, Object> lead) {
        Map<String, Map<String, Object>> lifts = new Map<String, Map<String, Object>>();

        // Categorical dimensions
        List<List<String>> dimensions = new List<List<String>>{
            new List<String>{'industry', 'industry'},
            new List<String>{'company_size', 'company_size'},
            new List<String>{'source', 'source'},
            new List<String>{'decision_timeline', 'decision_timeline'},
            new List<String>{'budget_range', 'budget_range'},
            new List<String>{'job_title', 'job_title'},
            new List<String>{'product_interest', 'product_interest'},
            new List<String>{'business_need', 'business_need'},
            new List<String>{'current_vendor', 'current_vendor'}
        };

        for (List<String> dim : dimensions) {
            String dimKey = dim[0];
            Object dimValueObj = lead.get(dimKey);
            if (dimValueObj != null) {
                String dimValue = String.valueOf(dimValueObj);
                Map<String, Object> stats = getStatsForValue(dimKey, dimValue);
                if (stats != null) {
                    // Include all stats (lift, conversion_rate, n, etc.)
                    Map<String, Object> liftData = new Map<String, Object>(stats);
                    liftData.put('value', dimValue);
                    lifts.put(dimKey, liftData);
                }
            }
        }

        // Boolean intent signals
        List<String> boolSignals = new List<String>{
            'demo_requested', 'trial_requested', 'webinar_attended', 'do_not_email', 'do_not_call'
        };

        for (String sigName : boolSignals) {
            Object sigValueObj = lead.get(sigName);
            if (sigValueObj != null) {
                Boolean sigValue = sigValueObj instanceof Boolean
                    ? (Boolean)sigValueObj
                    : String.valueOf(sigValueObj).toLowerCase() == 'true';
                Map<String, Object> stats = getStatsForValue(sigName, String.valueOf(sigValue));
                if (stats != null) {
                    Boolean isWarning = (sigName == 'do_not_email' || sigName == 'do_not_call') && sigValue;
                    // Include all stats (lift, conversion_rate, n, etc.)
                    Map<String, Object> liftData = new Map<String, Object>(stats);
                    liftData.put('value', sigValue);
                    liftData.put('is_warning', isWarning);
                    lifts.put(sigName, liftData);
                }
            }
        }

        // Recency
        Object daysObj = lead.get('days_since_last_activity');
        if (daysObj != null) {
            Integer days = Integer.valueOf(daysObj);
            Map<String, Object> recencyStats = getRecencyStats(days);
            if (recencyStats != null) {
                // Include all stats (lift, conversion_rate, n, etc.)
                Map<String, Object> liftData = new Map<String, Object>(recencyStats);
                liftData.put('value', days + ' days');
                lifts.put('recency', liftData);
            }
        }

        return lifts;
    }
}
