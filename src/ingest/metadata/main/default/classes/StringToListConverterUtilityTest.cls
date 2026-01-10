/**
* @description Comprehensive test class for StringToListConverterUtility following Salesforce Test Framework standards
* Covers: Successful conversion, edge cases, and error handling
*/

@IsTest
private class StringToListConverterUtilityTest {
    
    /**
* @description Test setup method to create required records and user context.
* Following framework pattern, we create the runAs user here.
*/
    @TestSetup
    static void setupTestData() {
        // Create permission set needed for testing - moved from class level to avoid duplicates
       //PermissionSet manageUserAndAccessStdPS = TstUtilUnmanaged.createManageUsersAndAccessStdPS();
        
        User TEST_USER_ADMIN1 = TstAccountUtil.createUserWithTenantGroupOwner('TEST_TENANT_STL');

        System.runAs(TEST_USER_ADMIN1) {
            // Create test accounts
            List<Account> testAccounts = TstAccountUtil.createTestAccounts(3);
            insert testAccounts;
        }
    }
    // Helper method to retrieve the test user for the runAs context
    private static User getTestUserAdmin() {
        return [select Id from user where LastName='TestUserRecord' LIMIT 1];
    }
    
    /**
* @description Test successful conversion of CSV string to a filtered list of SObjects.
*/
    @IsTest
    static void testConversionSuccess() {
        User testAdmin = getTestUserAdmin();
        System.runAs(testAdmin) {
            // Retrieve all records created in the setup
            List<Account> allAccounts = [SELECT Id FROM Account ORDER BY CreatedDate ASC];
            
            System.assertEquals(3, allAccounts.size(), 'Expected 3 Accounts for test setup.');
            
            // IDs to select (IDs 1 and 3)
            Id accountId1 = allAccounts[0].Id;
            Id accountId3 = allAccounts[2].Id;
            
            // CSV string simulating Flow output (includes a non-ID string which should be filtered out)
            String selectedIdsCsv = accountId1 + ';' + 'INVALID_ID_STRING' + ';' + accountId3 + ';' + '';
            
            // Prepare the input structure required by the @InvocableMethod
            StringToListConverterUtility.ConvertInput input = new StringToListConverterUtility.ConvertInput();
            input.selectedIdsCsv = selectedIdsCsv;
            input.allRecords = allAccounts;
            input.delimiter = ';'; // Explicitly pass semicolon delimiter
            
            List<StringToListConverterUtility.ConvertInput> inputs = new List<StringToListConverterUtility.ConvertInput>{input};
                
                Test.startTest();
            // Execute method under test
            List<List<SObject>> results = StringToListConverterUtility.convertFromFlow(inputs);
            Test.stopTest();
            
            // 1. Assert the overall structure
            System.assertNotEquals(null, results, 'Results list should not be null.');
            System.assertEquals(1, results.size(), 'Results list should contain one inner list.');
            
            // Get the inner list of filtered records
            List<SObject> filteredList = results[0];
            
            // 2. Assert the filtering accuracy
            System.assertEquals(2, filteredList.size(), 'Filtered list should contain exactly 2 selected IDs.');
            
            // 3. Assert the correct IDs are present
            Set<Id> filteredIds = (new Map<Id, SObject>(filteredList)).keySet();
            System.assert(filteredIds.contains(accountId1), 'Filtered list must contain Account 1.');
            System.assert(filteredIds.contains(accountId3), 'Filtered list must contain Account 3.');
            System.assert(!filteredIds.contains(allAccounts[1].Id), 'Filtered list must NOT contain Account 2.');
        }
    }
    
    /**
* @description Test various edge cases like empty inputs, invalid IDs, and polymorphism.
*/
    @IsTest
    static void testEdgeCases() {
        User testAdmin = getTestUserAdmin();
        System.runAs(testAdmin) { // Adopting the System.runAs framework pattern
            List<Account> allAccounts = [SELECT Id FROM Account];
            Id validId = allAccounts[0].Id;
            // Test 1: Empty CSV string
            StringToListConverterUtility.ConvertInput input1 = new StringToListConverterUtility.ConvertInput();
            input1.selectedIdsCsv = '';
            input1.allRecords = allAccounts;
            input1.delimiter = ';';
            List<List<SObject>> result1 = StringToListConverterUtility.convertFromFlow(new List<StringToListConverterUtility.ConvertInput>{input1});
            System.assertEquals(0, result1[0].size(), 'Test 1 failed: Should return empty list for empty CSV.');
            
            // Test 2: CSV string with only invalid IDs/blank entries (semicolon delimiter)
            StringToListConverterUtility.ConvertInput input2 = new StringToListConverterUtility.ConvertInput();
            input2.selectedIdsCsv = '001000000000000; ; INVALID'; // Example invalid IDs
            input2.allRecords = allAccounts;
            input2.delimiter = ';';
            List<List<SObject>> result2 = StringToListConverterUtility.convertFromFlow(new List<StringToListConverterUtility.ConvertInput>{input2});
            System.assertEquals(0, result2[0].size(), 'Test 2 failed: Should return empty list for invalid/non-existent IDs.');
            
            // Test 3: Null input list
            StringToListConverterUtility.ConvertInput input3 = new StringToListConverterUtility.ConvertInput();
            input3.selectedIdsCsv = validId;
            input3.allRecords = null;
            input3.delimiter = ';';
            List<List<SObject>> result3 = StringToListConverterUtility.convertFromFlow(new List<StringToListConverterUtility.ConvertInput>{input3});
            System.assertEquals(0, result3[0].size(), 'Test 3 failed: Should return empty list for null record input.');
            
            // Test 4: Different SObject Type (Contact) - Polymorphism test
            List<Contact> allContacts = [SELECT Id FROM Contact];
            Id contactId = allContacts[0].Id;
            
            StringToListConverterUtility.ConvertInput input4 = new StringToListConverterUtility.ConvertInput();
            input4.selectedIdsCsv = contactId + ''; // CSV contains a valid Contact ID
            input4.allRecords = allContacts; // Pass the list of Contact records
            input4.delimiter = ';';
            List<List<SObject>> result4 = StringToListConverterUtility.convertFromFlow(new List<StringToListConverterUtility.ConvertInput>{input4});
            
            System.assertEquals(1, result4[0].size(), 'Test 4 failed: Should return one Contact record.');
            System.assertEquals(contactId, result4[0][0].Id, 'Test 4 failed: Returned record should be the correct Contact.');
            
            // Test 5: Multiple valid IDs with semicolon delimiter
            StringToListConverterUtility.ConvertInput input5 = new StringToListConverterUtility.ConvertInput();
            input5.selectedIdsCsv = allAccounts[0].Id + ';' + allAccounts[1].Id + ';' + allAccounts[2].Id;
            input5.allRecords = allAccounts;
            input5.delimiter = ';';
            List<List<SObject>> result5 = StringToListConverterUtility.convertFromFlow(new List<StringToListConverterUtility.ConvertInput>{input5});
            System.assertEquals(3, result5[0].size(), 'Test 5 failed: Should return three Account records.');
        }
    }
    
    /**
* @description Test custom delimiter functionality with different delimiters
*/
    @IsTest
    static void testCustomDelimiters() {
        User testAdmin = getTestUserAdmin();
        System.runAs(testAdmin) {
            List<Account> allAccounts = [SELECT Id FROM Account ORDER BY CreatedDate ASC];
            Id accountId1 = allAccounts[0].Id;
            Id accountId2 = allAccounts[1].Id;
            Id accountId3 = allAccounts[2].Id;
            
            // Test with comma delimiter
            StringToListConverterUtility.ConvertInput input1 = new StringToListConverterUtility.ConvertInput();
            input1.selectedIdsCsv = accountId1 + ',' + accountId2;
            input1.allRecords = allAccounts;
            input1.delimiter = ',';
            List<List<SObject>> result1 = StringToListConverterUtility.convertFromFlow(new List<StringToListConverterUtility.ConvertInput>{input1});
            System.assertEquals(2, result1[0].size(), 'Test with comma delimiter failed: Should return 2 records.');
            
            // Test with pipe delimiter
            StringToListConverterUtility.ConvertInput input2 = new StringToListConverterUtility.ConvertInput();
            input2.selectedIdsCsv = accountId1 + '|' + accountId3;
            input2.allRecords = allAccounts;
            input2.delimiter = '|';
            List<List<SObject>> result2 = StringToListConverterUtility.convertFromFlow(new List<StringToListConverterUtility.ConvertInput>{input2});
            System.assertEquals(2, result2[0].size(), 'Test with pipe delimiter failed: Should return 2 records.');
            
            // Test with colon delimiter
            StringToListConverterUtility.ConvertInput input3 = new StringToListConverterUtility.ConvertInput();
            input3.selectedIdsCsv = accountId1 + ':' + accountId2 + ':' + accountId3;
            input3.allRecords = allAccounts;
            input3.delimiter = ':';
            List<List<SObject>> result3 = StringToListConverterUtility.convertFromFlow(new List<StringToListConverterUtility.ConvertInput>{input3});
            System.assertEquals(3, result3[0].size(), 'Test with colon delimiter failed: Should return 3 records.');
            
            // Test with tilde delimiter
            StringToListConverterUtility.ConvertInput input4 = new StringToListConverterUtility.ConvertInput();
            input4.selectedIdsCsv = accountId1 + '~' + accountId2;
            input4.allRecords = allAccounts;
            input4.delimiter = '~';
            List<List<SObject>> result4 = StringToListConverterUtility.convertFromFlow(new List<StringToListConverterUtility.ConvertInput>{input4});
            System.assertEquals(2, result4[0].size(), 'Test with tilde delimiter failed: Should return 2 records.');
        }
    }
    
    /**
* @description Test default delimiter behavior when delimiter is null or blank
*/
    @IsTest
    static void testDefaultDelimiter() {
        User testAdmin = getTestUserAdmin();
        System.runAs(testAdmin) {
            List<Account> allAccounts = [SELECT Id FROM Account ORDER BY CreatedDate ASC];
            Id accountId1 = allAccounts[0].Id;
            Id accountId2 = allAccounts[1].Id;
            
            // Test with null delimiter - should default to semicolon
            StringToListConverterUtility.ConvertInput input1 = new StringToListConverterUtility.ConvertInput();
            input1.selectedIdsCsv = accountId1 + ';' + accountId2;
            input1.allRecords = allAccounts;
            input1.delimiter = null;
            List<List<SObject>> result1 = StringToListConverterUtility.convertFromFlow(new List<StringToListConverterUtility.ConvertInput>{input1});
            System.assertEquals(2, result1[0].size(), 'Test with null delimiter failed: Should default to semicolon and return 2 records.');
            
            // Test with blank delimiter - should default to semicolon
            StringToListConverterUtility.ConvertInput input2 = new StringToListConverterUtility.ConvertInput();
            input2.selectedIdsCsv = accountId1 + ';' + accountId2;
            input2.allRecords = allAccounts;
            input2.delimiter = '';
            List<List<SObject>> result2 = StringToListConverterUtility.convertFromFlow(new List<StringToListConverterUtility.ConvertInput>{input2});
            System.assertEquals(2, result2[0].size(), 'Test with blank delimiter failed: Should default to semicolon and return 2 records.');
            
            // Test with whitespace-only delimiter - should default to semicolon
            StringToListConverterUtility.ConvertInput input3 = new StringToListConverterUtility.ConvertInput();
            input3.selectedIdsCsv = accountId1 + ';' + accountId2;
            input3.allRecords = allAccounts;
            input3.delimiter = '   ';
            List<List<SObject>> result3 = StringToListConverterUtility.convertFromFlow(new List<StringToListConverterUtility.ConvertInput>{input3});
            System.assertEquals(2, result3[0].size(), 'Test with whitespace delimiter failed: Should default to semicolon and return 2 records.');
        }
    }
}