# HZCC-629: Round Close Reason List Maintenance

| Field | Value |
|-------|-------|
| **Type** | Story |
| **Priority** | Medium |
| **Status** | To Do |
| **Parent** | HZCC-238 |
| **Epic** | [BUILD] (WIP) Round behaviour and execution |
| **Labels** | Horizon_Delivery, Horizon_PI3 |

## User Story

As a **TH Administrator**
 I want to **maintain the list of reasons for closing a round in a controlled non-production environment and promote changes through test and staging to production**
 So that **the operational team has an accurate, consistent, and approved set of reasons for round closure and reporting without disrupting live workflows**

 **Considerations** 
 
- **Patient Safety:** Changes to close reasons must not affect existing rounds or clinical workflows. 
- **PHI Handling:** No patient data is involved in this feature; only operational metadata. 
- **Regulatory Compliance:** Ensure auditability of changes through code repository history; comply with organizational governance for change management. 
- **Workflow Dependencies:** Inactive reasons must remain linked to historical rounds for reporting integrity. 
- **Change Management:** 
 
- Changes maintained in non-prod; promoted through test and staging to production using organizational deployment process (e.g., Change Sets or DevOps pipeline). 
  
- **Audit:** 
 
- Change history maintained in a **code repository** (e.g., Git) for compliance. 
  
- **Safety:** 
 
- Deletion of reasons is disallowed; only inactivation permitted.

## Acceptance Criteria

**Acceptance Criteria** 
 
- **Add a New Close Reason** 
 
 
- **Given** I am logged in as a TH Administrator in a non-production environment 
- **When** I add a new reason to the list of close reasons 
- **Then** the new reason should appear in the list 
- **And** the change should be exportable to a code repository 
 
 
- **Edit an Existing Close Reason** **(is edit required - solution dependent??)** 
 
 
- **Given** I am logged in as a TH Administrator in a non-production environment 
- **When** I edit an existing close reason 
- **Then** the updated reason should replace the previous value in the list 
- **And** the change should be exportable to a code repository 
 
 
- **Remove a Close Reason** 
 
 
- **Given** a close reason is currently active 
- **When** I remove the reason 
- **Then** the reason should no longer be selectable for new rounds 
- **But** it should remain linked to historical rounds for reporting 
 
 
- **Promote Changes to Production** 
 
 
- **Given** changes have been finalized in the non-production environment 
- **When** I initiate the promotion process through test and staging environments 
- **Then** the updated list should be available in production 
- **And** the promotion should follow organizational change management protocols 
 
 
- **Error Handling** **(is this required - solution dependent??)** 
 
 
- **Given** I attempt to delete a close reason that is linked to existing rounds 
- **When** the system validates the change 
- **Then** the system should prevent deletion 
- **And** display an error message: "This reason is linked to existing records and cannot be deleted. Please mark it inactive."

