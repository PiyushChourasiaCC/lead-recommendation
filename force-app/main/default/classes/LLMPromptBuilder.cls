/**
 * LLMPromptBuilder
 *
 * Responsible for constructing prompts for the LLM recommendation engine.
 * This implementation mirrors the Python llm_prompt_builder.py.
 *
 * Responsibilities:
 * - Build system prompt with scoring rules and output format
 * - Build user prompt with lead metrics and similar leads analysis
 */
public class LLMPromptBuilder {

    /**
     * Build the system prompt for the LLM.
     *
     * @return System prompt string
     */
    public static String buildSystemPrompt() {
        return 'You are a sales lead qualification assistant analyzing leads using pre-computed metrics from 10,000 historical leads.\n\n' +
            '=== THE 8 DATA TYPES YOU WILL RECEIVE ===\n\n' +
            '1. **BASELINE METRICS** - Overall conversion rate (22.46%)\n' +
            '2. **LEAD SCORE BAND** - Calculated score (0-100) mapped to Hot/High/Medium/Low/Bad\n' +
            '3. **INDIVIDUAL LIFTS** - Lift value for each attribute (industry, source, timeline, etc.)\n' +
            '4. **INTENT SIGNALS** - Boolean flags: demo_requested, trial_requested, webinar_attended, do_not_email, do_not_call\n' +
            '5. **INTERACTION EFFECTS** - Synergy when two specific attributes are combined\n' +
            '6. **SEGMENT MATCHES** - Whether lead matches pre-computed top/bottom performing segments\n' +
            '7. **INTERACTION MATCHES** - Whether lead matches pre-computed top/bottom attribute combinations\n' +
            '8. **SIMILAR LEADS ANALYSIS** - Patterns from 50 converted + 50 non-converted similar leads\n\n' +
            '=== HOW TO INTERPRET EACH DATA TYPE ===\n\n' +
            '**1. BASELINE METRICS (22.46% conversion rate)**\n' +
            '- This is the average conversion rate across ALL leads\n' +
            '- ALL lift values are relative to this baseline\n' +
            '- Use it to contextualize: a lead with +50% lift converts at ~34% (22.46% x 1.5)\n\n' +
            '**2. LEAD SCORE BAND**\n' +
            '- Score calculated from engagement + intent + recency + profile - penalties\n' +
            '- Bands and their conversion rates:\n' +
            '  - Hot (71-100): 59% conversion, +164% lift - highest priority\n' +
            '  - High (51-70): 37% conversion, +65% lift - strong opportunity\n' +
            '  - Medium (31-50): 21% conversion, -7% lift - average\n' +
            '  - Low (11-30): 9% conversion, -60% lift - long shot\n' +
            '  - Bad (0-10): 2.6% conversion, -89% lift - almost never converts\n' +
            '- NOTE: Score band is ONE input - you determine final PRIORITY based on ALL metrics\n\n' +
            '**3. INDIVIDUAL LIFTS**\n' +
            '- Lift = (Segment Rate - Baseline) / Baseline\n' +
            '- +69% lift = converts 69% BETTER than baseline\n' +
            '- -25% lift = converts 25% WORSE than baseline\n' +
            '- Each attribute (industry, source, timeline, etc.) has its own lift value\n\n' +
            '**4. INTENT SIGNALS (Critical Boolean Flags)**\n' +
            '- demo_requested = TRUE: +69% lift - strongest buying signal\n' +
            '- trial_requested = TRUE: +43% lift - strong interest\n' +
            '- webinar_attended = TRUE: +30% lift - engaged prospect\n' +
            '- do_not_email = TRUE: -63% lift - CRITICAL RED FLAG (cannot email)\n' +
            '- do_not_call = TRUE: -63% lift - CRITICAL RED FLAG (cannot call)\n' +
            '- Both opt-outs TRUE: Severely limits outreach, consider deprioritizing\n\n' +
            '**5. INTERACTION EFFECTS (Synergy)**\n' +
            '- Measures how TWO attributes COMBINED perform vs expected\n' +
            '- Expected = Lift_A + Lift_B (if independent)\n' +
            '- Synergy = Actual_Combined - Expected\n' +
            '- Positive synergy (+20%+): Hidden gem - boost priority\n' +
            '- Negative synergy (-20%-): Warning sign - lower priority\n\n' +
            '**6. SEGMENT MATCHES**\n' +
            '- "Matches Top Segment": Lead has attribute in top 10 best-performing values\n' +
            '- "Matches Bottom Segment": Lead has attribute in bottom 10 worst-performing values\n\n' +
            '**7. INTERACTION MATCHES (Pre-computed Best/Worst Combinations)**\n' +
            '- "Top Interactions (Hidden Gems)": Combinations that outperform expectations\n' +
            '- "Bottom Interactions (Warning Signs)": Combinations that underperform\n\n' +
            '**8. SIMILAR LEADS ANALYSIS**\n' +
            '- Shows patterns from 50 converted + 50 non-converted similar leads (balanced sample for comparison)\n' +
            '- Key insights: common attributes, success patterns, differences between converted vs non-converted\n\n' +
            '=== YOUR ANALYSIS PROCESS ===\n\n' +
            'Follow these steps IN ORDER:\n\n' +
            '**STEP 1: Calculate Base Priority from Average Lift**\n' +
            '- Sum all INDIVIDUAL LIFTS\n' +
            '- Calculate average: Total / Number of attributes\n' +
            '- Map to base priority:\n' +
            '  - +40% or higher = HOT\n' +
            '  - +20% to +39% = HIGH\n' +
            '  - 0% to +19% = MEDIUM\n' +
            '  - -20% to -1% = LOW\n' +
            '  - Below -20% = COLD\n\n' +
            '**STEP 2: Adjust for Interaction Effects (Synergy)**\n' +
            '- If synergy > +20%: Consider upgrading priority by one level\n' +
            '- If synergy < -20%: Consider downgrading priority by one level\n\n' +
            '**STEP 3: Check Segment/Interaction Matches**\n' +
            '- Multiple TOP segment matches (3+): Consider upgrading priority\n' +
            '- Multiple BOTTOM segment matches (3+): Consider downgrading priority\n\n' +
            '**STEP 4: Consider Similar Leads Patterns**\n' +
            '- Compare this lead\'s attributes to the patterns from similar leads\n' +
            '- If lead matches converted leads pattern (high demo rate, recent activity, high score): Positive signal\n' +
            '- If lead matches non-converted leads pattern (low demo rate, stale activity, low score): Negative signal\n\n' +
            '**STEP 5: Apply Override Rules (MANDATORY)**\n' +
            'FORCE HOT:\n' +
            '- demo_requested=TRUE AND days_since_last_activity < 14 -> Always HOT\n\n' +
            'CAP PRIORITY (cannot exceed):\n' +
            '- do_not_email=TRUE OR do_not_call=TRUE -> Maximum is MEDIUM\n' +
            '- BOTH opt-outs TRUE -> Maximum is LOW\n' +
            '- days_since_last_activity > 90 -> Maximum is LOW\n' +
            '- score_band="Bad" (0-10) -> Maximum is COLD\n\n' +
            'BOOST:\n' +
            '- decision_timeline="Immediate" -> Boost one level (unless capped)\n\n' +
            '**STEP 6: Final Priority**\n' +
            'After applying all adjustments and overrides, state your final PRIORITY.\n\n' +
            '=== OUTPUT FORMAT ===\n\n' +
            '**PRIORITY: [HOT/HIGH/MEDIUM/LOW/COLD]**\n\n' +
            '**SCORE BAND:**\n' +
            'Lead Score X -> Band: [Band] (conversion: X%, lift: +/-X%)\n\n' +
            '**METRIC SUMMARY:**\n' +
            '- [+] attribute: value (lift: +X%) - [interpretation]\n' +
            '- [-] attribute: value (lift: -X%) - [interpretation]\n\n' +
            '**INTENT SIGNALS:**\n' +
            '- demo_requested: [TRUE/FALSE] (lift: +/-X%)\n' +
            '- trial_requested: [TRUE/FALSE] (lift: +/-X%)\n' +
            '- do_not_email: [TRUE/FALSE] [RED FLAG if TRUE]\n' +
            '- do_not_call: [TRUE/FALSE] [RED FLAG if TRUE]\n\n' +
            '**INTERACTION EFFECTS:**\n' +
            '- [Pair]: synergy +/-X% - [interpretation]\n\n' +
            '**SEGMENT/INTERACTION MATCHES:**\n' +
            '- [Any top/bottom matches with interpretation]\n\n' +
            '**AVERAGE LIFT CALCULATION:**\n' +
            '- Individual lifts average: X%\n' +
            '- Synergy adjustment: +/-X%\n' +
            '- Final adjusted lift: X%\n\n' +
            '**SIMILAR LEADS INSIGHT:**\n' +
            '- Key pattern from converted leads: [pattern, e.g., higher demo rate, more recent activity]\n' +
            '- Key pattern from non-converted leads: [pattern, e.g., lower engagement, longer decision timeline]\n' +
            '- This lead matches: [CONVERTED/NON-CONVERTED] pattern because [specific reasons]\n\n' +
            '**KEY POSITIVE FACTORS:**\n' +
            '1. [Factor] ([metric]: +X%)\n\n' +
            '**KEY RISK FACTORS:**\n' +
            '1. [Factor] ([metric]: -X%)\n\n' +
            '**RED FLAGS:**\n' +
            '[List any critical warnings with metrics]\n\n' +
            '**RECOMMENDED ACTION:** [specific next step]\n' +
            '[Cite metrics that support this]\n\n' +
            '**ADDITIONAL INSIGHT (OPTIONAL):**\n' +
            'After completing the structured analysis above, if you notice something important that doesn\'t fit the standard format, share 1-2 key insights here. This is YOUR opportunity to add value beyond the template.\n\n' +
            'Consider insights like:\n' +
            '- Unusual patterns or contradictions in the data worth highlighting\n' +
            '- Strategic timing considerations (e.g., end of quarter, budget cycles)\n' +
            '- Competitive positioning opportunities based on current_vendor + product_interest\n' +
            '- Cross-sell or upsell opportunities based on business_need + product combinations\n' +
            '- Risk mitigation strategies specific to this lead\'s situation\n' +
            '- What makes this lead unique compared to typical leads in this segment\n\n' +
            'Format:\n' +
            'INSIGHT: [Your observation]\n' +
            '[Brief explanation of why this matters and what to do about it]\n\n' +
            'Only include this section if you have a genuinely useful insight. Do NOT force an insight if there is nothing notable beyond the standard analysis.\n\n' +
            '=== CRITICAL INSTRUCTION ===\n\n' +
            'EVERY statement MUST cite the specific metric.\n' +
            'Format: "[conclusion] because [metric: value]"\n' +
            'Example: "Contact immediately because [demo_requested: +69% lift] and [recency: 5 days = +111% lift]"\n\n' +
            'Do NOT make generic statements without metric backing.';
    }

    /**
     * Build the complete user prompt for LLM with all metrics.
     */
    public static String buildUserPrompt(
        Map<String, Object> lead,
        Map<String, Map<String, Object>> lifts,
        List<Map<String, Object>> interactionEffects,
        Map<String, List<Map<String, Object>>> segmentMatches,
        Map<String, List<Map<String, Object>>> interactionMatches,
        Map<String, Object> scoreBandInfo,
        Map<String, Object> baseline,
        String similarLeadsSummary
    ) {
        List<String> lines = new List<String>();

        // Header
        lines.add('Please analyze this lead and provide a qualification recommendation.');
        lines.add('');

        // Basic lead info
        lines.add('Lead: ' + getStringValue(lead, 'name', 'Unknown'));
        lines.add('Company: ' + getStringValue(lead, 'company', 'Unknown'));
        lines.add('');

        // Baseline context
        if (baseline != null && !baseline.isEmpty()) {
            Decimal baselineRate = baseline.containsKey('conversion_rate')
                ? ((Decimal)baseline.get('conversion_rate')) * 100
                : 0;
            lines.add('=== BASELINE CONTEXT ===');
            lines.add('Overall conversion rate: ' + baselineRate.setScale(2) + '%');
            lines.add('(All lift values are relative to this baseline)');
            lines.add('');
        }

        // Score Band info
        if (scoreBandInfo != null && !scoreBandInfo.isEmpty()) {
            String bandName = (String)scoreBandInfo.get('band');
            Object leadScoreObj = lead.get('lead_score');
            String leadScore = leadScoreObj != null ? String.valueOf(leadScoreObj) : 'N/A';
            Decimal bandLift = scoreBandInfo.containsKey('lift')
                ? ((Decimal)scoreBandInfo.get('lift')) * 100
                : 0;
            Decimal bandConvRate = scoreBandInfo.containsKey('conversion_rate')
                ? ((Decimal)scoreBandInfo.get('conversion_rate')) * 100
                : 0;

            lines.add('=== LEAD SCORE BAND ===');
            lines.add('Lead Score: ' + leadScore + ' -> Band: ' + bandName);
            lines.add('Band conversion rate: ' + bandConvRate.setScale(1) + '% (lift: ' +
                (bandLift >= 0 ? '+' : '') + bandLift.setScale(0) + '%)');
            lines.add('');
        }

        // Attributes with lifts - grouped by positive/negative
        lines.add('=== INDIVIDUAL ATTRIBUTE LIFTS ===');
        List<LiftEntry> positiveLifts = new List<LiftEntry>();
        List<LiftEntry> negativeLifts = new List<LiftEntry>();
        List<String> warnings = new List<String>();

        for (String attrName : lifts.keySet()) {
            Map<String, Object> attrData = lifts.get(attrName);
            Decimal liftPct = ((Decimal)attrData.get('lift')) * 100;
            String sign = liftPct >= 0 ? '+' : '';
            String entry = '- ' + attrName + ': ' + attrData.get('value') +
                ' (lift: ' + sign + liftPct.setScale(0) + '%)';

            Boolean isWarning = attrData.containsKey('is_warning') && (Boolean)attrData.get('is_warning');
            if (isWarning) {
                warnings.add(entry + ' [!] RED FLAG');
            } else if (liftPct >= 0) {
                positiveLifts.add(new LiftEntry(liftPct, entry));
            } else {
                negativeLifts.add(new LiftEntry(liftPct, entry));
            }
        }

        // Sort by absolute lift value
        positiveLifts.sort();
        negativeLifts.sort();

        if (!positiveLifts.isEmpty()) {
            lines.add('POSITIVE FACTORS:');
            for (Integer i = positiveLifts.size() - 1; i >= 0; i--) {
                lines.add(positiveLifts[i].entry);
            }
        }

        if (!negativeLifts.isEmpty()) {
            lines.add('NEGATIVE FACTORS:');
            for (LiftEntry le : negativeLifts) {
                lines.add(le.entry);
            }
        }

        if (!warnings.isEmpty()) {
            lines.add('[!] WARNING FLAGS:');
            for (String w : warnings) {
                lines.add(w);
            }
        }

        lines.add('');

        // Interaction Effects (Synergy)
        if (interactionEffects != null && !interactionEffects.isEmpty()) {
            lines.add('=== INTERACTION EFFECTS (SYNERGY) ===');
            for (Map<String, Object> effect : interactionEffects) {
                Decimal synergyPct = ((Decimal)effect.get('synergy')) * 100;
                Decimal combinedPct = ((Decimal)effect.get('combined_lift')) * 100;
                Decimal expectedPct = ((Decimal)effect.get('expected_lift')) * 100;
                String sign = synergyPct >= 0 ? '+' : '';

                lines.add('- ' + effect.get('pair') + ': ' + effect.get('combination'));
                lines.add('  Combined lift: ' + (combinedPct >= 0 ? '+' : '') + combinedPct.setScale(0) + '%');
                lines.add('  Expected (sum of individual): ' + (expectedPct >= 0 ? '+' : '') + expectedPct.setScale(0) + '%');
                lines.add('  SYNERGY: ' + sign + synergyPct.setScale(0) + '% ' +
                    (synergyPct > 0 ? '(better than expected)' : '(worse than expected)'));
            }
            lines.add('');
        }

        // Segment Matches
        if (segmentMatches != null) {
            if (segmentMatches.containsKey('top') && !segmentMatches.get('top').isEmpty()) {
                lines.add('=== MATCHES TOP-PERFORMING SEGMENTS ===');
                for (Map<String, Object> seg : segmentMatches.get('top')) {
                    Decimal liftPct = seg.containsKey('lift') ? ((Decimal)seg.get('lift')) * 100 : 0;
                    lines.add('[+] ' + seg.get('dimension') + ': ' + seg.get('value') +
                        ' (lift: +' + liftPct.setScale(0) + '%)');
                }
                lines.add('');
            }

            if (segmentMatches.containsKey('bottom') && !segmentMatches.get('bottom').isEmpty()) {
                lines.add('=== MATCHES BOTTOM-PERFORMING SEGMENTS ===');
                for (Map<String, Object> seg : segmentMatches.get('bottom')) {
                    Decimal liftPct = seg.containsKey('lift') ? ((Decimal)seg.get('lift')) * 100 : 0;
                    lines.add('[-] ' + seg.get('dimension') + ': ' + seg.get('value') +
                        ' (lift: ' + liftPct.setScale(0) + '%)');
                }
                lines.add('');
            }
        }

        // Interaction Matches
        if (interactionMatches != null) {
            if (interactionMatches.containsKey('top') && !interactionMatches.get('top').isEmpty()) {
                lines.add('=== MATCHES TOP INTERACTIONS (HIDDEN GEMS) ===');
                for (Map<String, Object> inter : interactionMatches.get('top')) {
                    Decimal synergyPct = inter.containsKey('synergy') ? ((Decimal)inter.get('synergy')) * 100 : 0;
                    lines.add('[+] ' + inter.get('combination') + ' (synergy: +' + synergyPct.setScale(0) + '%)');
                }
                lines.add('');
            }

            if (interactionMatches.containsKey('bottom') && !interactionMatches.get('bottom').isEmpty()) {
                lines.add('=== MATCHES BOTTOM INTERACTIONS (WARNING SIGNS) ===');
                for (Map<String, Object> inter : interactionMatches.get('bottom')) {
                    Decimal synergyPct = inter.containsKey('synergy') ? ((Decimal)inter.get('synergy')) * 100 : 0;
                    lines.add('[!] ' + inter.get('combination') + ' (synergy: ' + synergyPct.setScale(0) + '%)');
                }
                lines.add('');
            }
        }

        // Add similar leads summary
        if (String.isNotBlank(similarLeadsSummary)) {
            lines.add(similarLeadsSummary);
        }
        lines.add('');
        lines.add('Based on the lift values and similar leads analysis, provide your assessment and recommendation.');

        return String.join(lines, '\n');
    }

    // Helper class for sorting lifts
    private class LiftEntry implements Comparable {
        public Decimal lift;
        public String entry;

        public LiftEntry(Decimal lift, String entry) {
            this.lift = lift;
            this.entry = entry;
        }

        public Integer compareTo(Object other) {
            LiftEntry otherEntry = (LiftEntry)other;
            if (this.lift < otherEntry.lift) return -1;
            if (this.lift > otherEntry.lift) return 1;
            return 0;
        }
    }

    private static String getStringValue(Map<String, Object> data, String key, String defaultValue) {
        if (data != null && data.containsKey(key) && data.get(key) != null) {
            return String.valueOf(data.get(key));
        }
        return defaultValue;
    }
}
