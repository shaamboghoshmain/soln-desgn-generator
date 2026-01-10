@isTest
private class CreatePartyRoleRelationshipTest {
    
    private static final User TEST_USER_ADMIN = TstUtil.createRunAsUser(TstUtil.ADMINISTRATOR_PROFILE);

    
    @isTest
    static void testCreatePartyRoleRelationRecords_Success() {
        // Test data setup - create JSON string for the new method signature
        String partyRoleRelationJson = '[{"RoleName": "Emergency Contact", "RelatedRoleName": "Emergency Contact2", "RelationshipObjectName": "Contact_Contact_Relationship"}]';
     System.runAs(TEST_USER_ADMIN) {
        
        Test.startTest();
        
        try {
            // Call the method with JSON parameter
            CreatePartyRoleRelationship.createPartyRoleRelationRecords(partyRoleRelationJson);
            
            // Verify records were created
            List<PartyRoleRelation> createdRecords = [
                SELECT Id, RoleName, RelatedRoleName, RelationshipObjectName
                FROM PartyRoleRelation
                WHERE RoleName = 'Emergency Contact'
                AND RelatedRoleName = 'Emergency Contact2'
                AND RelationshipObjectName = 'Contact_Contact_Relationship'
            ];
            
            System.assertEquals(1, createdRecords.size(), 'Should create exactly 1 PartyRoleRelation record');
            
            // Verify the created record
            PartyRoleRelation createdRecord = createdRecords[0];
            System.assertEquals('Emergency Contact', createdRecord.RoleName, 'RoleName should match');
            System.assertEquals('Emergency Contact2', createdRecord.RelatedRoleName, 'RelatedRoleName should match');
            System.assertEquals('Contact_Contact_Relationship', createdRecord.RelationshipObjectName, 'RelationshipObjectName should match');
           
            
        } catch (Exception e) {
            System.assert(false, 'No exception should be thrown for valid inputs: ' + e.getMessage());
        }
        
        Test.stopTest();
    }
    }
    
    @isTest
    static void testCreatePartyRoleRelationRecords_NextOfKinSuccess() {
        // Test data setup with different role names - create JSON string for the new method signature
        String partyRoleRelationJson = '[{"RoleName": "Next of Kin2", "RelatedRoleName": "Next of Kin", "RelationshipObjectName": "Contact_Contact_Relationship"}]';
        
        System.runAs(TEST_USER_ADMIN) {
        Test.startTest();
        
        try {
            // Call the method with JSON parameter
            CreatePartyRoleRelationship.createPartyRoleRelationRecords(partyRoleRelationJson);
            
            // Verify records were created
            List<PartyRoleRelation> createdRecords = [
                SELECT Id, RoleName, RelatedRoleName, RelationshipObjectName
                FROM PartyRoleRelation
                WHERE RoleName = 'Next of Kin2'
                AND RelatedRoleName = 'Next of Kin'
                AND RelationshipObjectName = 'Contact_Contact_Relationship'
            ];
            
            System.assertEquals(1, createdRecords.size(), 'Should create exactly 1 PartyRoleRelation record');
            
        } catch (Exception e) {
            System.assert(false, 'No exception should be thrown for valid inputs: ' + e.getMessage());
        }
        
        Test.stopTest();
    }
    }
 @isTest
    static void testCreatePartyRoleRelationRecords_SameRoleNames() {
        // Test data setup with same role names - create JSON string for the new method signature
        String partyRoleRelationJson = '[{"RoleName": "Emergency Contact", "RelatedRoleName": "Emergency Contact", "RelationshipObjectName": "Contact_Contact_Relationship"}]';
        System.runAs(TEST_USER_ADMIN) {
        Test.startTest();
 
        try {
            // Call the method with JSON parameter
            CreatePartyRoleRelationship.createPartyRoleRelationRecords(partyRoleRelationJson);
            
            // Verify records were created
            List<PartyRoleRelation> createdRecords = [
                SELECT Id, RoleName, RelatedRoleName, RelationshipObjectName
                FROM PartyRoleRelation
                WHERE RoleName = 'Emergency Contact'
                AND RelatedRoleName = 'Emergency Contact'
                AND RelationshipObjectName = 'Contact_Contact_Relationship'
            ];
            
            System.assertEquals(1, createdRecords.size(), 'Should create exactly 1 PartyRoleRelation record even with same role names');
            
        } catch (Exception e) {
            System.assert(false, 'System.DmlException ' + e.getMessage());
        }
        
        Test.stopTest();
    }
    }
    
    @isTest
    static void testCreatePartyRoleRelationRecords_MultipleRecords() {
        // Test data setup with multiple records in JSON array
        String partyRoleRelationJson = '[' +
            '{"RoleName": "Guardian", "RelatedRoleName": "Ward", "RelationshipObjectName": "Contact_Contact_Relationship"},' +
            '{"RoleName": "Power of Attorney", "RelatedRoleName": "Principal", "RelationshipObjectName": "Contact_Contact_Relationship"}' +
            ']';
        System.runAs(TEST_USER_ADMIN) {
        
        Test.startTest();
        
        try {
            // Call the method with multiple records
            CreatePartyRoleRelationship.createPartyRoleRelationRecords(partyRoleRelationJson);
            
            // Verify records were created
            List<PartyRoleRelation> createdRecords = [
                SELECT Id, RoleName, RelatedRoleName, RelationshipObjectName
                FROM PartyRoleRelation
                WHERE RelationshipObjectName = 'Contact_Contact_Relationship'
                AND (
                    (RoleName = 'Guardian' AND RelatedRoleName = 'Ward') OR
                    (RoleName = 'Power of Attorney' AND RelatedRoleName = 'Principal')
                )
            ];
            
            System.assertEquals(2, createdRecords.size(), 'Should create exactly 2 PartyRoleRelation records');
            
        } catch (Exception e) {
            System.assert(false, 'No exception should be thrown for valid JSON with multiple records: ' + e.getMessage());
        }
        
        Test.stopTest();
    }
    }

    @isTest
    static void testCreatePartyRoleRelationRecords_EmptyJson() {
        // Test with empty JSON string
        String partyRoleRelationJson = '';
        System.runAs(TEST_USER_ADMIN) {
        Test.startTest();
        
        try {
            // Call the method with empty JSON
            CreatePartyRoleRelationship.createPartyRoleRelationRecords(partyRoleRelationJson);
            
            // Should not throw exception and no records should be created
            List<PartyRoleRelation> createdRecords = [
                SELECT Id FROM PartyRoleRelation
                WHERE RelationshipObjectName = 'Contact_Contact_Relationship'
            ];
            
            // No records should be created for empty JSON
            System.assertEquals(0, createdRecords.size(), 'No records should be created for empty JSON');
            
        } catch (Exception e) {
            System.assert(false, 'No exception should be thrown for empty JSON: ' + e.getMessage());
        }
        
        Test.stopTest();
    }
    }
  
}