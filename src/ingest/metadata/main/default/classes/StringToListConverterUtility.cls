/**
 * @description Utility class to convert a comma-separated string of IDs
 * into a filtered list of SObjects. This is useful for processing
 * IDs returned from Flow Checkbox Group or Multi-Select Picklist fields or radio buttons.
 */
public with sharing class StringToListConverterUtility {

    // Inner class to hold inputs for the invocable method
    // Invocable methods must accept a List of input variables.
    public class ConvertInput {
        @InvocableVariable(required=true label='CSV String of IDs' description='Comma or custom delimiter-separated string of IDs')
        public String selectedIdsCsv;

        @InvocableVariable(required=true label='All Records' description='List of SObjects to filter')
        public List<SObject> allRecords;

        @InvocableVariable(required=false label='Delimiter' description='Delimiter used to separate IDs (default is semicolon ;)')
        public String delimiter;
    }

    /**
     * @description Filters a list of SObjects based on the IDs provided in a comma-separated string.
     * This method is decorated with @InvocableMethod to be called from a Salesforce Flow.
     * * @param inputs A List of ConvertInput objects containing the CSV string, delimiter, and the list of records.
     * @return A List<List<SObject>> containing the filtered list of SObjects.
     */
    @InvocableMethod(label='Convert CSV String of IDs to SObject List'
                     description='Filters a list of SObjects based on a custom delimiter-separated string of IDs.')
    public static List<List<SObject>> convertFromFlow(List<ConvertInput> inputs) {
        
        List<List<SObject>> results = new List<List<SObject>>();
        
        // Since flows always pass a list, we typically process the first item.
        if (inputs == null || inputs.isEmpty()) {
            return results;
        }

        ConvertInput input = inputs[0];

        // Use provided delimiter or default to semicolon
        String delimiterToUse = String.isNotBlank(input.delimiter) ? input.delimiter : ';';

        // Call the internal, reusable conversion logic
        List<SObject> filteredRecords = convert(input.selectedIdsCsv, input.allRecords, delimiterToUse);

        // Invocable methods must return a List of lists to handle bulk operations, 
        // even if the flow only calls it once.
        results.add(filteredRecords);
        
        return results;
    }

    /**
     * @description Core logic to filter a list of SObjects based on the IDs provided in a delimiter-separated string.
     * * @param selectedIdsCsv A delimiter-separated string containing the IDs (e.g., 'a01000000000001;a01000000000002').
     * @param allRecords A List of SObjects to be filtered.
     * @param delimiter The delimiter used to separate IDs in the string (e.g., ';' or ',').
     * @return A List<SObject> containing only the records whose ID matches an ID in the input string.
     */
    private static List<SObject> convert(String selectedIdsCsv, List<SObject> allRecords, String delimiter) {
        
        if (String.isBlank(selectedIdsCsv) || allRecords == null || allRecords.isEmpty()) {
            // Return an empty list if the input CSV is blank or the list of records is empty/null.
            return new List<SObject>();
        }

        // 1. Convert the delimiter-separated string to a Set of IDs for efficient lookup.
        Set<Id> targetIds = new Set<Id>();
        for (String idString : selectedIdsCsv.split(Pattern.quote(delimiter))) {
            
            // Basic validation: ensure the string is not blank and is a valid ID format
            // NOTE: Removed stripHtmlTags and trim, relying on clean input format.
            if (!String.isBlank(idString)) {
                try {
                    // Casting to Id type is safer for set comparison later
                    targetIds.add((Id)idString.trim()); 
                } catch (StringException e) {
                    Nebula.Logger.debug('Skipping invalid ID format: ' + idString);
                }
                finally {
                    Nebula.Logger.saveLog(); 
                }
            }
        }

        if (targetIds.isEmpty()) {
            return new List<SObject>();
        }

        // 2. Filter the input list based on the Set of target IDs.
        List<SObject> filteredRecords = new List<SObject>();
        for (SObject record : allRecords) {
            // Check if the record's ID is present in the targetIds set.
            if (record.Id != null && targetIds.contains(record.Id)) {
                filteredRecords.add(record);
            }
        }

        return filteredRecords;
    }
}