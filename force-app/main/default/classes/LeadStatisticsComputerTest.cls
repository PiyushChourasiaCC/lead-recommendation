/**
 * LeadStatisticsComputerTest
 *
 * Test class for LeadStatisticsComputer, LeadDataParser, and LeadStatisticsController.
 * Tests the ComputeMetrices functionality in Salesforce.
 */
@isTest
public class LeadStatisticsComputerTest {

    /**
     * Test CSV parsing with simple data.
     */
    @isTest
    static void testCSVParsing() {
        String csvContent = 'lead_id,name,company,industry,converted\n' +
            'LEAD001,John Smith,Acme Corp,Technology,true\n' +
            'LEAD002,Jane Doe,Big Corp,Healthcare,false\n' +
            'LEAD003,Bob Wilson,Small Inc,Retail,true';

        Test.startTest();
        List<Map<String, Object>> leads = LeadDataParser.parseCSV(csvContent);
        Test.stopTest();

        System.assertEquals(3, leads.size(), 'Should parse 3 records');

        Map<String, Object> firstLead = leads[0];
        System.assertEquals('LEAD001', firstLead.get('lead_id'), 'Lead ID should match');
        System.assertEquals('John Smith', firstLead.get('name'), 'Name should match');
        System.assertEquals(true, firstLead.get('converted'), 'Converted should be true');
    }

    /**
     * Test CSV parsing with quoted fields containing commas.
     */
    @isTest
    static void testCSVParsingWithQuotes() {
        String csvContent = 'lead_id,name,company,notes\n' +
            'LEAD001,"Smith, John","Acme, Corp","Notes with, comma"';

        Test.startTest();
        List<Map<String, Object>> leads = LeadDataParser.parseCSV(csvContent);
        Test.stopTest();

        System.assertEquals(1, leads.size(), 'Should parse 1 record');
        System.assertEquals('Smith, John', leads[0].get('name'), 'Name with comma should be parsed correctly');
        System.assertEquals('Acme, Corp', leads[0].get('company'), 'Company with comma should be parsed correctly');
    }

    /**
     * Test data validation.
     */
    @isTest
    static void testDataValidation() {
        // Valid data with converted column
        List<Map<String, Object>> validLeads = new List<Map<String, Object>>{
            new Map<String, Object>{'lead_id' => 'L1', 'converted' => true},
            new Map<String, Object>{'lead_id' => 'L2', 'converted' => false}
        };

        LeadDataParser.ValidationResult result = LeadDataParser.validateData(validLeads);

        System.assertEquals(true, result.isValid, 'Should be valid');
        System.assertEquals(2, result.recordCount, 'Should have 2 records');
        System.assertEquals(1, result.convertedCount, 'Should have 1 converted');
        System.assertEquals(50.00, result.conversionRate, 'Should have 50% conversion rate');

        // Invalid data without converted column
        List<Map<String, Object>> invalidLeads = new List<Map<String, Object>>{
            new Map<String, Object>{'lead_id' => 'L1', 'name' => 'Test'}
        };

        LeadDataParser.ValidationResult invalidResult = LeadDataParser.validateData(invalidLeads);
        System.assertEquals(false, invalidResult.isValid, 'Should be invalid without converted column');
    }

    /**
     * Test sample data generation.
     */
    @isTest
    static void testSampleDataGeneration() {
        Test.startTest();
        List<Map<String, Object>> leads = LeadDataParser.getSampleData(100);
        Test.stopTest();

        System.assertEquals(100, leads.size(), 'Should generate 100 records');

        // Verify structure
        Map<String, Object> firstLead = leads[0];
        System.assert(firstLead.containsKey('lead_id'), 'Should have lead_id');
        System.assert(firstLead.containsKey('industry'), 'Should have industry');
        System.assert(firstLead.containsKey('converted'), 'Should have converted');
        System.assert(firstLead.containsKey('lead_score'), 'Should have lead_score');
    }

    /**
     * Test baseline computation.
     */
    @isTest
    static void testBaselineComputation() {
        List<Map<String, Object>> leads = new List<Map<String, Object>>();

        // Create 100 leads with 30% conversion rate
        for (Integer i = 0; i < 100; i++) {
            leads.add(new Map<String, Object>{
                'lead_id' => 'L' + i,
                'converted' => i < 30 // First 30 are converted
            });
        }

        Test.startTest();
        LeadStatisticsComputer computer = new LeadStatisticsComputer(leads);
        Map<String, Object> stats = computer.computeAll();
        Test.stopTest();

        Map<String, Object> baseline = (Map<String, Object>)stats.get('baseline');
        System.assertEquals(100, baseline.get('total_leads'), 'Should have 100 total leads');
        System.assertEquals(30, baseline.get('total_converted'), 'Should have 30 converted');
        System.assertEquals(0.3000, baseline.get('conversion_rate'), 'Should have 30% conversion rate');
    }

    /**
     * Test dimension-based statistics.
     */
    @isTest
    static void testDimensionStatistics() {
        List<Map<String, Object>> leads = new List<Map<String, Object>>();

        // Create leads with different industries and conversion rates
        // Technology: 50% conversion (high performer)
        for (Integer i = 0; i < 60; i++) {
            leads.add(new Map<String, Object>{
                'lead_id' => 'TECH' + i,
                'industry' => 'Technology',
                'converted' => i < 30 // 30/60 = 50%
            });
        }

        // Healthcare: 20% conversion (low performer)
        for (Integer i = 0; i < 40; i++) {
            leads.add(new Map<String, Object>{
                'lead_id' => 'HEALTH' + i,
                'industry' => 'Healthcare',
                'converted' => i < 8 // 8/40 = 20%
            });
        }

        Test.startTest();
        LeadStatisticsComputer computer = new LeadStatisticsComputer(leads);
        Map<String, Object> stats = computer.computeAll();
        Test.stopTest();

        // Overall: 38/100 = 38% conversion
        Map<String, Object> baseline = (Map<String, Object>)stats.get('baseline');
        System.assertEquals(0.3800, baseline.get('conversion_rate'), 'Baseline should be 38%');

        // Check industry stats
        Map<String, Object> byDimension = (Map<String, Object>)stats.get('by_dimension');
        Map<String, Object> industryStats = (Map<String, Object>)byDimension.get('industry');

        Map<String, Object> techStats = (Map<String, Object>)industryStats.get('Technology');
        System.assertEquals(0.5000, techStats.get('conversion_rate'), 'Tech should have 50% conversion');
        System.assert((Decimal)techStats.get('lift') > 0, 'Tech should have positive lift');

        Map<String, Object> healthStats = (Map<String, Object>)industryStats.get('Healthcare');
        System.assertEquals(0.2000, healthStats.get('conversion_rate'), 'Healthcare should have 20% conversion');
        System.assert((Decimal)healthStats.get('lift') < 0, 'Healthcare should have negative lift');
    }

    /**
     * Test boolean/intent signal statistics.
     */
    @isTest
    static void testBooleanDimensionStatistics() {
        List<Map<String, Object>> leads = new List<Map<String, Object>>();

        // demo_requested = true: 60% conversion
        for (Integer i = 0; i < 50; i++) {
            leads.add(new Map<String, Object>{
                'lead_id' => 'DEMO_Y_' + i,
                'demo_requested' => true,
                'converted' => i < 30 // 30/50 = 60%
            });
        }

        // demo_requested = false: 10% conversion
        for (Integer i = 0; i < 50; i++) {
            leads.add(new Map<String, Object>{
                'lead_id' => 'DEMO_N_' + i,
                'demo_requested' => false,
                'converted' => i < 5 // 5/50 = 10%
            });
        }

        Test.startTest();
        LeadStatisticsComputer computer = new LeadStatisticsComputer(leads);
        Map<String, Object> stats = computer.computeAll();
        Test.stopTest();

        Map<String, Object> byIntentSignal = (Map<String, Object>)stats.get('by_intent_signal');
        Map<String, Object> demoStats = (Map<String, Object>)byIntentSignal.get('demo_requested');

        Map<String, Object> trueStats = (Map<String, Object>)demoStats.get('True');
        System.assertEquals(0.6000, trueStats.get('conversion_rate'), 'Demo=true should have 60% conversion');

        Map<String, Object> falseStats = (Map<String, Object>)demoStats.get('False');
        System.assertEquals(0.1000, falseStats.get('conversion_rate'), 'Demo=false should have 10% conversion');
    }

    /**
     * Test score band statistics.
     */
    @isTest
    static void testScoreBandStatistics() {
        List<Map<String, Object>> leads = new List<Map<String, Object>>();

        // Hot leads (71-100): 70% conversion
        for (Integer i = 0; i < 30; i++) {
            leads.add(new Map<String, Object>{
                'lead_id' => 'HOT' + i,
                'lead_score' => 75 + Math.mod(i, 25),
                'converted' => i < 21 // 21/30 = 70%
            });
        }

        // Low leads (11-30): 15% conversion
        for (Integer i = 0; i < 40; i++) {
            leads.add(new Map<String, Object>{
                'lead_id' => 'LOW' + i,
                'lead_score' => 15 + Math.mod(i, 15),
                'converted' => i < 6 // 6/40 = 15%
            });
        }

        Test.startTest();
        LeadStatisticsComputer computer = new LeadStatisticsComputer(leads);
        Map<String, Object> stats = computer.computeAll();
        Test.stopTest();

        Map<String, Object> byScoreBand = (Map<String, Object>)stats.get('by_score_band');

        Map<String, Object> hotBand = (Map<String, Object>)byScoreBand.get('Hot');
        System.assertEquals(0.7000, hotBand.get('conversion_rate'), 'Hot band should have 70% conversion');

        Map<String, Object> lowBand = (Map<String, Object>)byScoreBand.get('Low');
        System.assertEquals(0.1500, lowBand.get('conversion_rate'), 'Low band should have 15% conversion');
    }

    /**
     * Test recency decay statistics.
     */
    @isTest
    static void testRecencyDecayStatistics() {
        List<Map<String, Object>> leads = new List<Map<String, Object>>();

        // Recent (0-7 days): 50% conversion
        for (Integer i = 0; i < 60; i++) {
            leads.add(new Map<String, Object>{
                'lead_id' => 'RECENT' + i,
                'days_since_last_activity' => Math.mod(i, 7),
                'converted' => i < 30
            });
        }

        // Stale (90+ days): 10% conversion
        for (Integer i = 0; i < 40; i++) {
            leads.add(new Map<String, Object>{
                'lead_id' => 'STALE' + i,
                'days_since_last_activity' => 100 + i,
                'converted' => i < 4
            });
        }

        Test.startTest();
        LeadStatisticsComputer computer = new LeadStatisticsComputer(leads);
        Map<String, Object> stats = computer.computeAll();
        Test.stopTest();

        Map<String, Object> recencyDecay = (Map<String, Object>)stats.get('recency_decay');

        Map<String, Object> recentBucket = (Map<String, Object>)recencyDecay.get('0-7 days');
        System.assertEquals(0.5000, recentBucket.get('conversion_rate'), 'Recent bucket should have 50% conversion');

        Map<String, Object> staleBucket = (Map<String, Object>)recencyDecay.get('90+ days');
        System.assertEquals(0.1000, staleBucket.get('conversion_rate'), 'Stale bucket should have 10% conversion');
    }

    /**
     * Test JSON serialization.
     */
    @isTest
    static void testJsonSerialization() {
        List<Map<String, Object>> leads = LeadDataParser.getSampleData(100);

        Test.startTest();
        LeadStatisticsComputer computer = new LeadStatisticsComputer(leads);
        computer.computeAll();
        String json = computer.toJson();
        Test.stopTest();

        System.assert(String.isNotBlank(json), 'JSON should not be empty');
        System.assert(json.contains('baseline'), 'JSON should contain baseline');
        System.assert(json.contains('by_dimension'), 'JSON should contain by_dimension');
        System.assert(json.contains('_metadata'), 'JSON should contain _metadata');
    }

    /**
     * Test controller computeFromCSV method.
     */
    @isTest
    static void testControllerComputeFromCSV() {
        // Build CSV content
        String csv = 'lead_id,name,industry,company_size,demo_requested,lead_score,converted\n';
        for (Integer i = 0; i < 100; i++) {
            String industry = Math.mod(i, 2) == 0 ? 'Technology' : 'Healthcare';
            Boolean demo = i < 40;
            Boolean converted = (i < 30 && demo) || (i < 10 && !demo);
            Integer score = demo ? 70 + Math.mod(i, 20) : 30 + Math.mod(i, 20);

            csv += 'L' + i + ',Name' + i + ',' + industry + ',10000+,' +
                   demo + ',' + score + ',' + converted + '\n';
        }

        Test.startTest();
        LeadStatisticsController.ComputeResult result = LeadStatisticsController.computeFromCSV(csv);
        Test.stopTest();

        System.assertEquals(true, result.success, 'Computation should succeed');
        System.assertEquals(100, result.recordCount, 'Should have 100 records');
        System.assert(String.isNotBlank(result.statisticsJson), 'Should have JSON output');
    }

    /**
     * Test controller with sample data.
     */
    @isTest
    static void testControllerComputeFromSampleData() {
        Test.startTest();
        LeadStatisticsController.ComputeResult result = LeadStatisticsController.computeFromSampleData(500);
        Test.stopTest();

        System.assertEquals(true, result.success, 'Computation should succeed');
        System.assertEquals(500, result.recordCount, 'Should have 500 records');
        System.assert(result.convertedCount > 0, 'Should have some converted leads');
        System.assert(result.conversionRate > 0, 'Should have positive conversion rate');
    }

    /**
     * Test saving statistics as file.
     */
    @isTest
    static void testSaveStatisticsAsFile() {
        String testJson = '{"baseline": {"conversion_rate": 0.25}}';

        Test.startTest();
        Id docId = LeadStatisticsController.saveStatisticsAsFile(testJson, 'TestStats.json');
        Test.stopTest();

        System.assertNotEquals(null, docId, 'Should return ContentDocument Id');

        // Verify the file was created
        ContentDocument doc = [SELECT Title FROM ContentDocument WHERE Id = :docId];
        System.assertEquals('TestStats.json', doc.Title, 'File name should match');
    }

    /**
     * Test error handling for empty data.
     */
    @isTest
    static void testEmptyDataHandling() {
        Test.startTest();

        // Empty CSV
        LeadStatisticsController.ComputeResult result = LeadStatisticsController.computeFromCSV('');
        System.assertEquals(false, result.success, 'Should fail with empty CSV');

        // Empty lead list
        try {
            LeadStatisticsComputer computer = new LeadStatisticsComputer(new List<Map<String, Object>>());
            computer.computeAll();
            System.assert(false, 'Should throw exception for empty data');
        } catch (LeadStatisticsComputer.ComputeException e) {
            System.assert(e.getMessage().contains('No lead data'), 'Should have appropriate error message');
        }

        Test.stopTest();
    }

    /**
     * Test top and bottom segments identification.
     */
    @isTest
    static void testExtremeSegmentsIdentification() {
        List<Map<String, Object>> leads = new List<Map<String, Object>>();

        // Create multiple industries with varying conversion rates
        List<String> industries = new List<String>{'Tech', 'Finance', 'Health', 'Retail', 'Manufacturing'};
        List<Decimal> convRates = new List<Decimal>{0.7, 0.5, 0.3, 0.2, 0.1};

        for (Integer ind = 0; ind < industries.size(); ind++) {
            for (Integer i = 0; i < 60; i++) {
                Boolean converted = (Decimal)i / 60 < convRates[ind];
                leads.add(new Map<String, Object>{
                    'lead_id' => industries[ind] + '_' + i,
                    'industry' => industries[ind],
                    'converted' => converted
                });
            }
        }

        Test.startTest();
        LeadStatisticsComputer computer = new LeadStatisticsComputer(leads);
        Map<String, Object> stats = computer.computeAll();
        Test.stopTest();

        List<Map<String, Object>> topSegments = (List<Map<String, Object>>)stats.get('top_segments');
        List<Map<String, Object>> bottomSegments = (List<Map<String, Object>>)stats.get('bottom_segments');

        System.assert(!topSegments.isEmpty(), 'Should have top segments');
        System.assert(!bottomSegments.isEmpty(), 'Should have bottom segments');

        // Top segment should be Tech (highest conversion)
        System.assertEquals('Tech', topSegments[0].get('value'), 'Top segment should be Tech');
    }
}
