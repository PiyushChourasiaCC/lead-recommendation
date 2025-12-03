/**
 * LeadScorer
 *
 * Calculates lead scores (0-100) based on engagement, intent, recency, and profile.
 * This implementation mirrors the Python lead_scorer.py to ensure consistency
 * between training data scoring and runtime scoring.
 *
 * Formula:
 *     score = engagement_points + intent_points + recency_points + profile_bonus - penalties
 */
public class LeadScorer {

    // Engagement weights
    private static final Decimal WEBSITE_VISITS_WEIGHT = 2.0;
    private static final Decimal PAGE_VIEWS_WEIGHT = 2.5;
    private static final Decimal EMAIL_OPENS_WEIGHT = 3.5;
    private static final Decimal TIME_SPENT_WEIGHT = 0.05;

    // Intent weights
    private static final Decimal DEMO_REQUESTED_POINTS = 25;
    private static final Decimal TRIAL_REQUESTED_POINTS = 20;
    private static final Decimal WEBINAR_ATTENDED_POINTS = 10;

    // Profile bonuses
    private static final Decimal EXECUTIVE_BONUS = 12;
    private static final Decimal VP_BONUS = 8;
    private static final Decimal ENTERPRISE_SIZE_BONUS = 8;
    private static final Decimal HIGH_BUDGET_BONUS = 10;
    private static final Decimal IMMEDIATE_TIMELINE_BONUS = 10;

    // Penalties
    private static final Decimal OPT_OUT_EMAIL_PENALTY = -15;
    private static final Decimal OPT_OUT_CALL_PENALTY = -20;
    private static final Decimal OPT_OUT_BOTH_PENALTY = -25;
    private static final Decimal STALE_LEAD_PENALTY = -15;
    private static final Integer STALE_DAYS_THRESHOLD = 90;

    // Recency parameters
    private static final Decimal RECENCY_MAX_DAYS = 60;
    private static final Decimal RECENCY_WEIGHT = 0.5;

    // Content downloaded points mapping
    private static final Map<String, Decimal> CONTENT_POINTS_MAP = new Map<String, Decimal>{
        'Case Study' => 8,
        'Whitepaper' => 6,
        'Product Sheet' => 5,
        'Industry Report' => 4,
        'ROI Calculator' => 7,
        'Pricing Guide' => 10,
        'Demo Recording' => 12,
        'Integration Guide' => 6
    };

    // Executive titles
    private static final Set<String> EXECUTIVE_TITLES = new Set<String>{
        'CEO', 'CFO', 'CIO', 'CTO'
    };

    // VP titles
    private static final Set<String> VP_TITLES = new Set<String>{
        'VP Sales', 'VP Finance', 'VP Strategy'
    };

    // Enterprise company sizes
    private static final Set<String> ENTERPRISE_SIZES = new Set<String>{
        '5001-10000', '10000+'
    };

    // High budget ranges
    private static final Set<String> HIGH_BUDGETS = new Set<String>{
        '$250K - $500K', '$500K+'
    };

    // Immediate timelines
    private static final Set<String> IMMEDIATE_TIMELINES = new Set<String>{
        'Immediate', 'This Quarter'
    };

    /**
     * Calculate lead score (0-100) for a given lead.
     *
     * @param leadData Map containing lead attributes
     * @return Lead score as integer (0-100)
     */
    public static Integer calculateScore(Map<String, Object> leadData) {
        // Calculate engagement points
        Decimal websiteVisits = getDecimalValue(leadData, 'website_visits', 0);
        Decimal pageViews = getDecimalValue(leadData, 'page_views_per_session', 0);
        Decimal emailOpens = getDecimalValue(leadData, 'email_opens', 0);
        Decimal timeSpent = getDecimalValue(leadData, 'total_time_spent_website', 0);

        Decimal engagementPoints =
            websiteVisits * WEBSITE_VISITS_WEIGHT +
            pageViews * PAGE_VIEWS_WEIGHT +
            emailOpens * EMAIL_OPENS_WEIGHT +
            timeSpent * TIME_SPENT_WEIGHT;

        // Calculate intent points
        Boolean demoRequested = getBooleanValue(leadData, 'demo_requested', false);
        Boolean trialRequested = getBooleanValue(leadData, 'trial_requested', false);
        Boolean webinarAttended = getBooleanValue(leadData, 'webinar_attended', false);
        String contentDownloaded = getStringValue(leadData, 'content_downloaded', '');

        Decimal contentPoints = CONTENT_POINTS_MAP.containsKey(contentDownloaded)
            ? CONTENT_POINTS_MAP.get(contentDownloaded)
            : 0;

        Decimal intentPoints =
            (demoRequested ? DEMO_REQUESTED_POINTS : 0) +
            (trialRequested ? TRIAL_REQUESTED_POINTS : 0) +
            (webinarAttended ? WEBINAR_ATTENDED_POINTS : 0) +
            contentPoints;

        // Calculate recency points
        Decimal daysLast = getDecimalValue(leadData, 'days_since_last_activity', 60);
        Decimal recencyPoints = Math.max(0, RECENCY_MAX_DAYS - daysLast) * RECENCY_WEIGHT;

        // Calculate profile bonus
        Decimal profilePoints = 0;
        String jobTitle = getStringValue(leadData, 'job_title', '');
        String companySize = getStringValue(leadData, 'company_size', '');
        String budgetRange = getStringValue(leadData, 'budget_range', '');
        String timeline = getStringValue(leadData, 'decision_timeline', '');

        if (EXECUTIVE_TITLES.contains(jobTitle)) {
            profilePoints += EXECUTIVE_BONUS;
        }

        if (VP_TITLES.contains(jobTitle)) {
            profilePoints += VP_BONUS;
        }

        if (ENTERPRISE_SIZES.contains(companySize)) {
            profilePoints += ENTERPRISE_SIZE_BONUS;
        }

        if (HIGH_BUDGETS.contains(budgetRange)) {
            profilePoints += HIGH_BUDGET_BONUS;
        }

        if (IMMEDIATE_TIMELINES.contains(timeline)) {
            profilePoints += IMMEDIATE_TIMELINE_BONUS;
        }

        // Calculate penalties
        Decimal penaltyPoints = 0;
        Boolean doNotEmail = getBooleanValue(leadData, 'do_not_email', false);
        Boolean doNotCall = getBooleanValue(leadData, 'do_not_call', false);

        if (doNotEmail && doNotCall) {
            penaltyPoints += OPT_OUT_BOTH_PENALTY;
        } else if (doNotEmail) {
            penaltyPoints += OPT_OUT_EMAIL_PENALTY;
        } else if (doNotCall) {
            penaltyPoints += OPT_OUT_CALL_PENALTY;
        }

        if (daysLast > STALE_DAYS_THRESHOLD) {
            penaltyPoints += STALE_LEAD_PENALTY;
        }

        // Calculate total score
        Decimal totalScore = engagementPoints + intentPoints + recencyPoints + profilePoints + penaltyPoints;
        Integer leadScore = Integer.valueOf(Math.max(0, Math.min(100, totalScore)));

        return leadScore;
    }

    /**
     * Calculate lead score for a standard Lead sObject.
     *
     * @param lead Standard Salesforce Lead object
     * @return Lead score as integer (0-100)
     */
    public static Integer calculateScoreFromLead(Lead lead) {
        Map<String, Object> leadData = new Map<String, Object>();

        // Map Lead fields to expected keys
        leadData.put('website_visits', lead.Website_Visits__c);
        leadData.put('page_views_per_session', lead.Page_Views_Per_Session__c);
        leadData.put('email_opens', lead.Email_Opens__c);
        leadData.put('total_time_spent_website', lead.Total_Time_Spent_Website__c);
        leadData.put('demo_requested', lead.Demo_Requested__c);
        leadData.put('trial_requested', lead.Trial_Requested__c);
        leadData.put('webinar_attended', lead.Webinar_Attended__c);
        leadData.put('content_downloaded', lead.Content_Downloaded__c);
        leadData.put('days_since_last_activity', lead.Days_Since_Last_Activity__c);
        leadData.put('job_title', lead.Title);
        leadData.put('company_size', lead.Company_Size__c);
        leadData.put('budget_range', lead.Budget_Range__c);
        leadData.put('decision_timeline', lead.Decision_Timeline__c);
        leadData.put('do_not_email', lead.HasOptedOutOfEmail);
        leadData.put('do_not_call', lead.DoNotCall);

        return calculateScore(leadData);
    }

    // Helper methods to safely extract values from map
    private static Decimal getDecimalValue(Map<String, Object> data, String key, Decimal defaultValue) {
        if (data.containsKey(key) && data.get(key) != null) {
            return Decimal.valueOf(String.valueOf(data.get(key)));
        }
        return defaultValue;
    }

    private static Boolean getBooleanValue(Map<String, Object> data, String key, Boolean defaultValue) {
        if (data.containsKey(key) && data.get(key) != null) {
            Object value = data.get(key);
            if (value instanceof Boolean) {
                return (Boolean)value;
            }
            String strValue = String.valueOf(value).toLowerCase();
            return strValue == 'true' || strValue == '1';
        }
        return defaultValue;
    }

    private static String getStringValue(Map<String, Object> data, String key, String defaultValue) {
        if (data.containsKey(key) && data.get(key) != null) {
            return String.valueOf(data.get(key));
        }
        return defaultValue;
    }
}
