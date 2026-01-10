# Requirements Summary

*Extracted from 11 JIRA exports*

## Quick Reference

| Key | Summary | Type | Priority | Epic |
|-----|---------|------|----------|------|
| HZCC-271 | Automated Round Closure | Story | Lowest | [BUILD] (WIP) Round behaviour and execution |
| HZCC-366 | Force Close Round | Story | Lowest | [BUILD] (WIP) Round behaviour and execution |
| HZCC-367 | Reopen Most Recently Closed Round | Story | Lowest | [BUILD] (WIP) Round behaviour and execution |
| HZCC-396 | Round Closure Behaviour Automation | Story | Lowest | [BUILD] (WIP) Round behaviour and execution |
| HZCC-577 | Participant Round/Case View | Story | Medium | [BUILD] (WIP) Round behaviour and execution |
| HZCC-600 | Time Travel for Testing Round Automation | Story | Medium | [BUILD] (WIP) Round behaviour and execution |
| HZCC-603 | Round rule changes apply only at next execution | Story | Medium | [BUILD] (WIP) Round behaviour and execution |
| HZCC-629 | Round Close Reason List Maintenance | Story | Medium | [BUILD] (WIP) Round behaviour and execution |
| HZCC-707 | Add Round End Date Extension Period to Program Setup | Story | Medium | [BUILD] (WIP) Round behaviour and execution |
| HZCC-783 | Create a Round after a Participant is Enrolled in a Program | Story | Medium | [BUILD] (WIP) Round behaviour and execution |
| HZCC-786 | Calculate Predicted Round End Date when Round is Opened | Story | Medium | [BUILD] (WIP) Round behaviour and execution |

---

# HZCC-271: Automated Round Closure

| Field | Value |
|-------|-------|
| **Type** | Story |
| **Priority** | Lowest |
| **Status** | To Do |
| **Parent** | HZCC-238 |
| **Epic** | [BUILD] (WIP) Round behaviour and execution |
| **Story Points** | 8.0 |
| **Labels** | Horizon_Delivery, Horizon_PI3 |

## User Story

**As a** TH Administrator,

 

**I want to** use custom and default round duration configuration for a Care Program

 

**So that** I can ensure enrolled patients rounds are closed at the appropriate time

## Acceptance Criteria

- **Close Round When Predicted Date is Reached**
 **Given** a participant is currently on an open round
 **When** the predicted round close date is reached
 **Then** the system checks if the participant round can be closed
 **And** if there is no reason to keep the round open, the round status should change to “Closed.” 
- **Create New Waitlist Round After Closure**
 **Given** the round close date is reached
 **When** the current round is closed 
 **And** the Care Program is Active 
 **And** the Care Program has not reached its End Date
 **And** the Care Program Round Cycle is configured as Cyclical
 **And** there is no other Round for the Program in Waitlist or Open status
 **Then** the system checks the participant’s eligibility in the program
 **And** if the participant is still eligible, a new round with “Waitlist” status should be created automatically. 
- **~~Delay Closure When Follow-Up Pathways Are Open~~** **MOVE TO HZCC-26**
 **~~Given~~** ~~the system checks if the participant round can be closed~~
 **~~When~~** ~~the participant is undergoing further follow-up (follow-up pathways are still open)~~
 **~~Then~~** ~~the round cannot be closed~~
 **~~And~~** ~~the predicted round end date should be delayed by the “Round End Date Extension Period” configured for the program.~~ 
- **Continue Processing After Individual Errors**
 **Given** the batch job is processing multiple participants
 **When** an error occurs for a single participant during round closure or eligibility check
 **Then** the batch logs the failure with participant ID, batch ID, program, round, reason code, timestamp
 **And** continues processing remaining participants
 **But** does not retry immediately for that participant in the same run. 
- **Log Failures with Required Details**
 **Given** an error occurs during processing
 **When** the batch logs the error
 **Then** the log entry includes participant ID, batch ID, program name, round ID, reason code, timestamp, and retry count 
- **Notify Administrator of Critical Errors and Stop Job**
 **Given** a critical error occurs (e.g., database connectivity failure, missing configuration, corrupted data)
 **When** the batch detects the error
 **Then** the batch stops further processing
 **And** logs the critical error with all required details
 **And** marks the batch as failed due to the critical error 
- **Retry Transient Errors Up to 3 Times**
 **Given** a transient error occurs (e.g., API timeout, record lock conflict)
 **When** the batch is scheduled for the next execution
 **Then** it retries the failed participant up to 3 times
 **And** logs each retry attempt with outcome and timestamp
 **But** if all retries fail, the error is flagged as a permanent failure. 
- **Batch Completes Successfully Despite Individual Failures**
 **Given** some participants fail due to non-critical errors
 **When** the batch completes processing all participants
 **Then** the batch is completed with errors
 **And** the error log is available for review.

## Key Comments

> Hi Jack,

 

We also need to add that when we force around closed then the pre-defined set of ‘close behaviour’ should occur. I am thinking in particular of the following (there may be more)

 
 
- ending pathways 
- ending round specific alerts, 
- flag participant for booking/waitlist.

> Shaambo Ghosh Mylene Manuel added failure scenario AC’s 4-8 for batch jobs here

> Hi Jacek,

 

Sorry ignore my deleted comment I just realised this is a DIFFERENT ‘extension’ time period cnfiguration (not the round duration).

 

Yes, I think that will work well. Cause even if we configure it to a week it will just keep re-setting every week until pathway ends. Great idea.


---

# HZCC-366: Force Close Round

| Field | Value |
|-------|-------|
| **Type** | Story |
| **Priority** | Lowest |
| **Status** | To Do |
| **Parent** | HZCC-238 |
| **Epic** | [BUILD] (WIP) Round behaviour and execution |
| **Story Points** | 5.0 |
| **Labels** | Horizon_Delivery, Horizon_PI3 |

## User Story

As an Contact Centre Operator, Clinical Program Officer and Operational Administrators (check multidisc requirements)
 I want to **force close rounds** 
 So that **I can manage round statuses effectively**

 

Add context re individualisation of round.

## Acceptance Criteria

- **Force Close an Open Round**
 **Given** a round is currently open
 **When** I select the option to force close the round and provide a close reason
 **Then** the round status should change to "Closed"
 **And** the system should record an audit entry which includes 
  
- User ID 
- Timestamp 
- Previous status 
- Close reason 
 
 
- **Prevent Force Close on Already Closed Round**
 **Given** a round has been closed
 **When** I attempt to force close the same round again
 **Then** I should not have the option to force close the round
 **Or** I should receive an error message: TBC "This round is already closed." 
- **Mandatory Close Reason**
 **Given** I attempt to force close a round
 **When** I do not provide a close reason
 **Then** I should receive an error message: TBC "Close reason is mandatory." 
- **Select Close Reason from Preconfigured List**
 **Given** I attempt to force close a round
 **When** I provide a close reason
 **Then** I should be able to select the close reason from a list of reasons preconfigured in the system 
- **Error Handling on System Failure**
 **Given** I attempt to force close a round
 **When** the system fails during the operation
 **Then** the round should remain open
 **And** I should receive an error message: TBC "Unable to close the round. Please try again." 
- **Check Program Status and Eligibility After Close**
 **Given** a round has been force closed
 **When** the system processes the close action
 **Then** it should also check that the associated Program is still Active and has not reached its End Date
 **And** if the Program is Active, it should check if the patient is still eligible for the program using the latest data
 **And** if the patient is eligible, it should create a new Round with status "Waitlist"
 **And** the new Round should inherit the Program and Participant details from the previous round 
- **Audit Trail for New Round Creation**
 **Given** a participant is successfully enrolled in a new Round
 **When** the Round is Created
 **Then** the system must record the exact timestamp of when the Round was created
 **And** include the Round identifier, status and timestamp in the audit log

## Key Comments

> Moving Kath’s comment from HZCC-238: We also need to add that when we force around closed then the pre-defined set of ‘close behaviour’ should occur. I am thinking in particular of the following (there may be more)

 
 
- ending pathways 
- ending round specific alerts, 
- flag participant for booking/waitlist.


---

# HZCC-367: Reopen Most Recently Closed Round

| Field | Value |
|-------|-------|
| **Type** | Story |
| **Priority** | Lowest |
| **Status** | To Do |
| **Parent** | HZCC-238 |
| **Epic** | [BUILD] (WIP) Round behaviour and execution |
| **Story Points** | 8.0 |
| **Labels** | Horizon_Delivery, Horizon_PI3 |

## User Story

As a **Contact Centre Operator, Organisation Administrator, Follow Up Officer, or TH Administrator**
 I want to **reopen the most recently closed Round (Case of type Round) from the Round View**
 So that **I can correct errors and associate newly arrived data with the appropriate Round, ensuring accurate program management and reporting for iterative Care Programs such as cancer screening or immunization programs**
 And **I can take further actions and ensure effective program management.**

 **Considerations** 
 
- Prevent reopening when a newer open Round exists to avoid duplicate care episodes. 
- Ensure audit logging for all reopening and cancellation actions for compliance and traceability. 
- User must confirm or update the Predicted Round End Date to avoid premature closure. 
- Cancellation of newer Waitlist rounds

## Acceptance Criteria

- **Reopen Most Recently Closed Round** 
 
- **Given** the most recent Round has been closed 
- **And** there is no currently open Round for the same Program and Participant 
- **When** I select the option to reopen the most recently closed Round 
- **And** I provide a free text **mandatory** Re-Open Reason 
- **Then** the Round status should change to **Open** 
- **And** the original Open Date should remain unchanged 
- **And** Predicted Round End Date should be moved out by the Round End Date Extension Period configured for the Program 
- **And** the system should log the user ID, timestamp, and reason for reopening. 
  
- **When Not viewing a Closed Round** 
 
- **Given** I attempt to reopen a Round 
- **When** the Round is not in a **Closed** status 
- **Then** I should receive an error message:
 “Only closed Rounds can be re-opened” 
- **Or** the option to Re-open should not be available 
  
- **Verify Updated Status** 
 
- **Given** I have reopened a Round 
- **When** I check the Round details 
- **Then** the status should reflect **Open** 
- **And** the round Open Date value should **NOT** be changed from the initial Open Date 
- **And** Predicted Round End Date should be the Time of the action + Round End Date Extension Period configured for the Program 
- **And** the audit log should display the reopening event. 
  
- **Cancel Waitlist Round When Reopening** 
 
- **Given** the most recently closed Round exists for a Program and Participant 
- **And** there is a newer Round with status **Waitlist** 
- **When** I attempt to reopen the most recently closed Round 
- **Then** the newer Round should be updated to **Cancelled** 
- **And** reopening the closed Round should be permitted 
- **And** the system should log the cancellation event with user ID, timestamp, and reason. 
  
- **Prevent Reopening When Newer Round is Open** 
 
- **Given** the most recently closed Round exists for a Program and Participant 
- **And** there is a newer Round with status **Open** 
- **When** I attempt to reopen the most recently closed Round 
- **Then** reopening should **NOT** be permitted 
- **And** I should receive an error message:
 “Reopening is not allowed because a newer Round is currently Open for this Program and Participant.” 
- **Or** the option to Re-open should not be available. 
  
- **Update Predicted Round End Date** 
 
- **Given** I am reopening the most recently closed Round 
- **When** the Round is reopened 
- **Then** the Predicted Round End Date should be editable by the user during the process 
- **And** the system should validate that the new date is in the future before allowing reopening.

## Key Comments

> Hi Jacek Krzychylkiewicz 

 

just noting:

 
 
- that we may have to come back and re-address this when we decide what we are doing with ‘waitlist’ items. We may need to cancel them if we have re-opened persons round. 
- that we have to consider re-setting the event for closing rounds if we re-open. If the ‘event’ is a background task that looks at ‘expected close date’ then if we don’t change that it will just close this round again (I know this because we made this mistake!). But if the expec...

> Added note regarding point 1 to waitlist placeholder epic https://th-au.atlassian.net/browse/HZCC-377

> Kathryn MacNeill Regarding point 2. When a follow up pathway is stopping a round from closing then we need to move out the Predicted Round End date by a fixed period configured for the program. Could we use the same fixed value to move out the Predicted Round End Date when a user Re-opens the most recently closed Round?


---

# HZCC-396: Round Closure Behaviour Automation

| Field | Value |
|-------|-------|
| **Type** | Story |
| **Priority** | Lowest |
| **Status** | To Do |
| **Parent** | HZCC-238 |
| **Epic** | [BUILD] (WIP) Round behaviour and execution |
| **Labels** | Horizon_Delivery, Horizon_PI3 |

## User Story

**As a** TH Administrator,

 

**I want to** configure the behavior when a round closes

 

**So that** I can ensure the data associated with the round is updated

 

**And** the next round or waitlist is triggered as needed.

 

Note: This is to automate the required data updates during round closure (e.g. round specific data/alerts may need to end with the round)

## Acceptance Criteria

- **Round Closure Automation**
 **Given** a round is closed
 **And** the program is configured with automation to update associated data 
 **When** the closure process is initiated 
 **Then** all round-specific data should be automatically updated to reflect the closure.


---

# HZCC-577: Participant Round/Case View

| Field | Value |
|-------|-------|
| **Type** | Story |
| **Priority** | Medium |
| **Status** | To Do |
| **Parent** | HZCC-238 |
| **Epic** | [BUILD] (WIP) Round behaviour and execution |
| **Story Points** | 8.0 |
| **Labels** | Horizon_Delivery, Horizon_PI3 |

## User Story

As a **Contact Centre Operator, Organisation Administrator, or TH Administrator**, (Clinician and Non-clinical in future)
 I want to **view and manage all details of a participant’s Round (Case), including care team, tasks, pathways, and view related rounds**,
 So that **I can maintain accurate care coordination, update care activities safely, and ensure continuity of care within the program**.

 **Considerations** 
 
- This view in the Patient and Program context 
- Updates to tasks, pathways, care team, and round status must be audited. 
 
- **Audit:** Log user ID, timestamp, and action for all updates (tasks, pathways, care team, round status) 
  
- Prevent conflicting states (e.g., reopening a round when another is open). 
 

Figma Link

## Acceptance Criteria

- **Display Case Header and Detail Information** 
 
- **Given** a user opens a Round (Case) record, 
- **When** the Case detail screen loads, 
- **Then** display in header: 
 
- Case Name 
- Care Program 
- Case Number 
- Status 
- Next Due Action 
  
- **And** in the detail: 
 
- Open Date 
- End Date 
- Next Due Action 
- Care Program 
  
  
- **Display and Edit Care Team** 
 
- **Given** the Care Team section is visible, 
- **When** the user edits the Care Team, 
- **Then** allow adding/removing members (Nominated Provider, Specialist), 
- **And** save changes with audit entry: UserID, Timestamp, Action, Reason. 
  
- **Display All Tasks and Pathways** 
 
- **Given** the user opens a Round (Case) detail screen and the Round is Open, 
- **When** the Care Pathways and Tasks section loads, 
- **Then** display all tasks and pathways associated with the Round, 
- **And** show for each task: 
 
- Task Name (e.g., “Initial Consultation”) 
- Record ID (And provide navigation link) 
- Status (Waiting…, Cancelled, Not Started, Variance, Error) 
- Status Date 
  
- **And** show for each pathway: 
 
- Pathway Name (And provide navigation link) 
- Record ID (And provide navigation link) 
- Status (Open, Completed) 
- Status Date 
  
  
- **Display and Edit Care Pathways and Tasks (move to own story/stories)** 
 
- **Given** the Care Pathways and Tasks section is visible and the Round is Open, 
- **When** the user clicks **Add Task**, 
- **Then** display a form to add a Task, 
- **And** save with audit entry. 
- **When** the user clicks **Cancel Task**, 
- **Then** update status to Cancelled and log audit details. 
- **When** the user clicks **Add Pathway**, 
- **Then** display a form to add a Pathway with its related Tasks, 
- **And** save with audit entry. 
- **When** the user clicks **Cancel Pathway**, 
- **Then** update status to Cancelled and Cancel any outstanding Tasks for the Pathway and log audit details. 
  
- **Display Related Rounds in Program** 
 
- **Given** the Case detail screen is visible, 
- **When** the user views the “Related Rounds” section, 
- **Then** display related rounds for the Program with: 
 
- Round Name (And provide navigation link to make that Round the focus of this screen) 
- Status 
- Start Date 
- End Date 
  
  
- **Empty State Handling** 
 
- **Given** there are no tasks or pathways, 
- **When** the user views the section, 
- **Then** display: “No tasks or pathways have been added for this Round.”

## Key Comments

> Hi Jacek Krzychylkiewicz Kane Lo Shaambo Ghosh - with AC4 is that part of this story? Or has this been separated into another story? CC: Lasantha Perera


---

# HZCC-600: Time Travel for Testing Round Automation

| Field | Value |
|-------|-------|
| **Type** | Story |
| **Priority** | Medium |
| **Status** | To Do |
| **Parent** | HZCC-238 |
| **Epic** | [BUILD] (WIP) Round behaviour and execution |
| **Labels** | Horizon_Delivery, Horizon_PI3 |

## User Story

As a **tester** using Contact Centre Operator, Organisation Administrator, Follow Up Officer, or TH Administrator, (Clinician, Non-clinical user in future)
 I want to **simulate the execution of Rounds at a future time** 
 So that **I can test Round behaviour effectively without waiting long periods for the next Round action to execute.**

## Acceptance Criteria

- **Simulate Round execution in non-production environment**
 **Given** I am in a non-production environment
 **When** I select the option to simulate a Round execution
 **And** I specify a future time for the execution
 **Then** the Round should execute as if it were happening at that specified future time 
- **Prevent simulation in production environment**
 **Given** I attempt to simulate a Round execution in a production environment
 **When** I select the option to simulate the execution
 **Then** I should receive an error message indicating that this functionality is not available in production environments 
- **Validate simulation results**
 **Given** I have successfully simulated a Round execution
 **When** I review the results of the simulation
 **Then** the results should reflect the expected outcomes as if the Round had executed at the specified future time


---

# HZCC-603: Round rule changes apply only at next execution

| Field | Value |
|-------|-------|
| **Type** | Story |
| **Priority** | Medium |
| **Status** | To Do |
| **Parent** | HZCC-238 |
| **Epic** | [BUILD] (WIP) Round behaviour and execution |
| **Labels** | Horizon_Delivery, Horizon_PI3 |

## User Story

**As a** TH Administrator

 

**I want** to apply rule (round duration) changes only to the next execution of the rule for the Round

 

**So that** the changes do not impact an enrolled patient’s round until the next execution

## Acceptance Criteria

- **Changing Round Cycle**
 **Given** an active and ongoing Care Program has at least one enrolment with an open round
 **When** a user changes the Care Program’s Round Cycle and successfully saves it
 **Then** the change should NOT affect the open round, so that: 
 
- If Round Cycle was Cyclical and changed to Non-cyclical, no new round will be created for the enrolment from the point of update, and the existing open round will remain as is until its completion 
- If Round Cycle was Non-Cyclical and changed to Cyclical, a new round will be created after the existing round has closed depending on the default or calculated round duration, whichever applies. 
  
 
 
- **Changing Default Round Duration**
 **Given** an active and ongoing Care Program has at least one enrolment with an open round
 **When** a user changes the Care Program’s Round Duration or Round Duration Unit and successfully saves it
 **Then** the change should NOT automatically adjust the predicted end date* of the enrolment’s open round
 **And** the updated round duration will only be used on the next predicted end date* calculation for the patient, if the Care Program’s default round duration applies 
 
 
- **Changing Custom Round Duration Rule**
 **Given** an active and ongoing Care Program has at least one active enrolment with an open round
 **When** a user applies changes to the Care Program’s custom round duration rule
 **Then** the change should NOT automatically adjust the predicted end date of the enrolment’s open round
 **And** the updated custom round duration rule will only be used on the next predicted end date calculation for the patient 
 

*predicted end date - this is the end date of the round calculated when the round is opened or a result arrives


---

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


---

# HZCC-707: Add Round End Date Extension Period to Program Setup

| Field | Value |
|-------|-------|
| **Type** | Story |
| **Priority** | Medium |
| **Status** | To Do |
| **Parent** | HZCC-238 |
| **Epic** | [BUILD] (WIP) Round behaviour and execution |
| **Labels** | Horizon_Delivery, Horizon_PI3 |

## User Story

As a **TH Admin**
 I want to **add and maintain a field called “Round End Date Extension Period” (in days) on the Care Program Setup UI**
 So that **I can configure how long a program round remains open when Round closure is blocked due to conditions such as active pathways, ensuring continuity of care and preventing premature closure.**
 Danielle Cori Lasantha Perera Shaambo Ghosh Mylene Manuel this is a new story to add a new program configuration field for round extension

 **Considerations** 
 
- Prevents unintended program round closure, which could disrupt patient care plans and interventions. 
- PHI is not directly stored in this field, but audit trails must capture changes for compliance and accountability. 
- Ensure validation to avoid incorrect values (negative or zero days) that could cause workflow failures. 
- Changes should be restricted to authorized TH Admins in non-production environments only

## Acceptance Criteria

- **Field Availability on Care Program Setup UI**
 **Given** the user is a TH Admin
 **When** they view the Care Program Setup UI
 **Then** they should see a field labeled “Round End Date Extension Period”
 **And** the field should be mandatory. 
- **Editable Field with Validation**
 **Given** the user is editing the Care Program Setup
 **When** they enter a value in the “Round End Date Extension Period” field
 **Then** the system should accept only positive integers greater than zero
 **And** reject negative numbers, zero, or non-numeric values with an error message:
 “Please enter a positive number of days.” 
- **Audit Trail for Updates**
 **Given** the user updates the “Round End Date Extension Period” field
 **When** the update is saved
 **Then** the system should log the change in the audit trail as per    HZCC-6  Implementing   
- **Deployment Behavior**
 **Given** the feature is deployed to lower environments
 **When** the TH Admin edits the field post-setup
 **Then** the changes should persist and be testable
 **But** in production, edits should follow governance and release management protocols.


---

# HZCC-783: Create a Round after a Participant is Enrolled in a Program

| Field | Value |
|-------|-------|
| **Type** | Story |
| **Priority** | Medium |
| **Status** | To Do |
| **Parent** | HZCC-238 |
| **Epic** | [BUILD] (WIP) Round behaviour and execution |
| **Labels** | Horizon_Delivery, Horizon_PI3 |

## User Story

As a **system process triggered by participant enrollment (Manual or Automated Enrollment) into a Care Program**
 I want to **automatically create a Round with an “Waitlist” status**
 So that **care delivery can commence and the Round timeline is accurately tracked for clinical and operational purposes**

 **Considerations** 
 
- Ensure the Round is created only for valid, active Care Programs to prevent incorrect care workflows.

## Acceptance Criteria

- **Create Waitlist Round on Enrollment**
 **Given** a participant is successfully enrolled in an active Care Program
 **When** the enrollment process completes
 **Then** the system must create a new Round with status = “Waitlist”
 **And** associate the Round with the participant and the Care Program 
- **Record Round Creation Timestamp**
 **Given** a participant is successfully enrolled in an active Care Program
 **When** the Round is Created
 **Then** the system must record the exact timestamp of when the Round was created
 **And** include the Round identifier, status and timestamp in the audit log


---

# HZCC-786: Calculate Predicted Round End Date when Round is Opened

| Field | Value |
|-------|-------|
| **Type** | Story |
| **Priority** | Medium |
| **Status** | To Do |
| **Parent** | HZCC-238 |
| **Epic** | [BUILD] (WIP) Round behaviour and execution |
| **Labels** | Horizon_Delivery, Horizon_PI3 |

## User Story

As a **system process or Contact Centre Operator, Organisation Administrator, Follow Up Officer, or TH Administrator user managing Care Program rounds**
 I want to **calculate the Predicted Round End Date when a Round is Opened (Status = “Open”) and audit the change**
 So that **care delivery timelines are accurate and all status changes are traceable for compliance and clinical safety**

## Acceptance Criteria

- **Calculate Predicted End Date when a Round is Opened**
 **Given** a Round is Opened (status = Open)
 **And** the associated Care Program has valid Round Duration and Duration Rules
 **When** the Round status is set to “Open” (on create or status change)
 **Then** the system must calculate the Predicted Round End Date using the Care Program configuration
 **And** store this date in the Round record 
- **Prevent Status Change if Rules Missing**
 **Given** a Round is Opened (status = Open)
 **And** the associated Care Program does not have valid Round Duration or Duration Rules
 **When** an attempt is made to Open the Round
 **Then** the system must prevent the change
 **And** display an error message to the user or log an error for system process
 **And** record the failed attempt in the audit log 
- **Audit Round Opening**
 **Given** a Round is Opened (status = Open)
 **When** successful
 Then the system must record in the audit log: 
  
- Previous status and new status 
- Timestamp of change 
- User or system process initiating the change 
- Predicted Round End Date calculated


---

