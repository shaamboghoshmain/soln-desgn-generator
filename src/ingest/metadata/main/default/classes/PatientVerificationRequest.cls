/**
 * @description Request wrapper for Patient Verification API
 * @group OPV Integration
 */
public class PatientVerificationRequest {
    public String verificationType;
    public String dateOfService;
    public Patient patient;
    
    //Inner class for patient information
    public class Patient {
        public Identity identity;
        public Medicare medicare;
    }
    
    //Inner class for patient identity information
    public class Identity {
        public String familyName;
        public String givenName;
        public String hasSingleNameOnly;
        public String dateOfBirth;
        public String sex;
    }
    
    //Inner class for Medicare membership details
    public class Medicare {
        public String memberNumber;
        public String memberRefNumber;
    }
}