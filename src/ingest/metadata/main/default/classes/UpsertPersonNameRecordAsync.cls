public with sharing class UpsertPersonNameRecordAsync implements Queueable {
    
    private List<PersonName> personNamesToUpsert;
    
    /**
     * Constructor to initialize the queueable with PersonName records
     * @param personNamesToUpsert List of PersonName records to upsert
     */
    public UpsertPersonNameRecordAsync(List<PersonName> personNamesToUpsert) {
        this.personNamesToUpsert = personNamesToUpsert;
    }
    
    /**
     * Execute method that performs the async upsert operation
     */
    public void execute(QueueableContext context) {
        try {
            if (personNamesToUpsert != null && !personNamesToUpsert.isEmpty()) {
                upsert as user personNamesToUpsert;
                Nebula.Logger.info('Successfully upserted ' + personNamesToUpsert.size() + ' PersonName records asynchronously');
                Nebula.Logger.saveLog();
            }
        } catch (Exception e) {
            Nebula.Logger.error('Error in UpsertPersonNameRecordAsync: ' + e.getMessage());
            Nebula.Logger.error('Stack trace: ' + e.getStackTraceString());
            Nebula.Logger.saveLog();
            throw e;
        }
    }
}