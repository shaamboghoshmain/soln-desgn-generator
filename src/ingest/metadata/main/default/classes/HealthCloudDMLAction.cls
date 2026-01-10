public with sharing class HealthCloudDMLAction {

    public class Request {
        @InvocableVariable(required=true description='List of Health Cloud records to perform DML on')
        public List<SObject> records;

        @InvocableVariable(description='Type of DML operation: insert, update, or delete. Default is update.')
        public String operation;
    }

    public class Response {
        @InvocableVariable
        public Boolean isSuccess;

        @InvocableVariable
        public String message;
    }

    @InvocableMethod(
        label='Health Cloud DML Action'
        description='Performs Insert, Update, or Delete DML operation on Health Cloud records'
    )
    public static List<Response> performDML(List<Request> requests) {
        List<Response> results = new List<Response>();
        Response res = new Response();
        List<SObject> listOfRecords = new List<SObject>();
        String op = (requests[0].operation == null) ? 'update' : requests[0].operation.toLowerCase();
        for (Request req : requests) {
            if (req.records == null || req.records.isEmpty()) {
                throw new AuraHandledException('No records provided for DML operation.');
            }
            // String op = (req.operation == null) ? 'update' : req.operation.toLowerCase();

            // if (op == 'insert') {
            //     Database.update(req.records, AccessLevel.USER_MODE);
            // } else if (op == 'delete') {
            //     Database.update(req.records, AccessLevel.USER_MODE);
            // } else {
            //     Database.update(req.records, AccessLevel.USER_MODE);
            // }
            // Database.update(req.records, AccessLevel.USER_MODE);
            listOfRecords.addAll(req.records);
        }
        try {
            Database.update(listOfRecords, AccessLevel.USER_MODE);
            res.isSuccess = true;
            res.message = 'DML operation (' + op + ') completed successfully on '
                + listOfRecords.size() + ' record(s).';
        } catch (Exception ex) {
            res.isSuccess = false;
            res.message = 'Error performing DML: ' + ex.getMessage();
        }
        Nebula.Logger.info('HealthCloudDMLAction ' + res + ' records');
        Nebula.Logger.saveLog();
        results.add(res); 
        return results;
    }
}