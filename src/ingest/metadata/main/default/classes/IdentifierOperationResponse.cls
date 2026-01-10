/**
 * @description Service layer response wrapper
 * NOT used for transport - converted to VerificationResult by controller
 */
public class IdentifierOperationResponse {
    public String status { get; set; } // 'SUCCESS' | 'DUPLICATE_IDENTIFIER' | 'ERROR'
    public String message { get; set; }
    public List<DuplicateRecordCardWrapper> duplicateCards { get; set; }
    public IdentifierOperationResponse(String status, String message, List<DuplicateRecordCardWrapper> duplicateCards) {
        this.status = status;
        this.message = message;
        this.duplicateCards = duplicateCards != null ? duplicateCards : new List<DuplicateRecordCardWrapper>();
    }
    public static IdentifierOperationResponse createSuccess() {
        return new IdentifierOperationResponse('SUCCESS', 'No duplicates found', new List<DuplicateRecordCardWrapper>());
    }
    public static IdentifierOperationResponse createDuplicate(List<DuplicateRecordCardWrapper> cards) {
        String message = cards.size() + ' potential duplicate record(s) found';
        return new IdentifierOperationResponse('DUPLICATE_IDENTIFIER', message, cards);
    }
    public static IdentifierOperationResponse createError(String errorMessage) {
        return new IdentifierOperationResponse('ERROR', errorMessage, new List<DuplicateRecordCardWrapper>());
    }
}