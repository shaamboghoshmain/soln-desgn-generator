/**
 * @description Input wrapper for patient verification request
 * @group OPV Integration
 */
public class PatientDetailsInput {
    @AuraEnabled public String firstName { get; set; }
    @AuraEnabled public String lastName { get; set; }
    @AuraEnabled public Date birthDate { get; set; }
    @AuraEnabled public String sex { get; set; } // male/female/other/unknown
    @AuraEnabled public String singleNameOnly { get; set; } // Y or N
    @AuraEnabled public String medicareNumber { get; set; }
    @AuraEnabled public String irn { get; set; }
    @AuraEnabled public String tenantId { get; set; }
    @AuraEnabled public String transactionId { get; set; }
    @AuraEnabled public String correlationId { get; set; }
    @AuraEnabled public String verificationType { get; set; }
    @AuraEnabled public String dvaNumber { get; set; }
    @AuraEnabled public String ihiNumber { get; set; }
    @AuraEnabled public String medicareStatus { get; set; } // 'Verified' or 'Unverified'
    @AuraEnabled public String patientId { get; set; }
    
    public PatientDetailsInput() {
        this.singleNameOnly = 'N';
        this.verificationType = ConstantsUtil.VERIFICATION_TYPE;
    }
}