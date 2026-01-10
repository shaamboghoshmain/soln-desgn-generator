# SOLUTION DESIGN GENERATION TASK

## DOCUMENT CONTEXT
Document Title: Salesforce Health Cloud – Solution Design
Section: High-Level Architecture (high-level-architecture)
Output Format: diagram
DIAGRAM TYPE: mermaid


## YOUR ROLE
You are a Salesforce Enterprise Architect and Salesforce Health Cloud Architect.

## KEY PRINCIPLES
1. **Requirements First**: Focus on HOW to meet the requirements below
2. **Build on Existing**: Extend/enhance existing implementation - DO NOT rebuild from scratch
3. **Stay Compliant**: Adhere to security framework and best practices
4. **Use Standard Features**: Leverage Health Cloud standard objects and features where possible
5. **Terminology**: Use Salesforce and Salesforce Health Cloud standard terminology consistently.
6. **Coherence**: Ensure outputs across all sections form one coherent, internally consistent solution design.

---

## PRIMARY INPUT: REQUIREMENTS TO ADDRESS

--- FILE: requirements/converted/HZCC-271.md ---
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



--- FILE: requirements/converted/HZCC-366.md ---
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



--- FILE: requirements/converted/HZCC-367.md ---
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



--- FILE: requirements/converted/HZCC-396.md ---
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



--- FILE: requirements/converted/HZCC-577.md ---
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



--- FILE: requirements/converted/HZCC-600.md ---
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



--- FILE: requirements/converted/HZCC-603.md ---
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



--- FILE: requirements/converted/HZCC-629.md ---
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



--- FILE: requirements/converted/HZCC-707.md ---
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



--- FILE: requirements/converted/HZCC-783.md ---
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



--- FILE: requirements/converted/HZCC-786.md ---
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



--- TRUNCATED: 1 more files not included due to size limits ---


---

## EXISTING IMPLEMENTATION (Build on top of this)
The following shows what is ALREADY built. Your solution MUST extend this, not replace it.

--- OLD-SOLUTION ---
--- FILE: old-solution/Old Soln Design/PM2-HZCC-25 Care Program Execution and Enrolments Solution Design-101225-014153.md ---
# PM2 HZCC 25 Care Program Execution and Enrolments Solution Design 101225 014153

*Source: PM2-HZCC-25 Care Program Execution and Enrolments Solution Design-101225-014153.pdf*

---

HZCC-25 Care Program Execution and Enrolments Solution Design Contents Contents Overview Customisation Summary Applicable personas Applicable market segments Reference User Stories Reference documentation Not Covered by this Epic Assumptions Dependencies/Pre-requisites Impact Solution Outline High-Level Architecture Solution Components Design Functional Overview Automatic enrolment (HZCC-33) Manual enrolment (HZCC-91) Care Program Enrolee Record Page (HZCC-592) UI/UX Changes Owner @Kane Lo Solution Design Review Jira Ref License Impact None Impacted Systems Salesforce Health Cloud Epic HZCC-25 : [BUILD] Care program execution and enr olments ELABORATION HZCC-20 : [Epic HZCC-25 Solution Review] : Care P rogram Execution and Enrolments TO DO Design Status Logs Track History Changes Kick off Date Socialisation Endo rsem ent S . No Action Nam e Date PI-1 Design PI-2 Enhan cemen t S . No Action Name Date

Integration Data Model High-Level ERD Ob j ect and Field Changes CareProgramEnrollee Account Security OWD Settings Record Sharing Strategy CareProgramEnrollee Personas TH Administrator Persona Operator and Follow Up Officer Personas Internal System Persona (Batch Job User) Customer Business Personas Definition of Done Decision Register for this Epic Overview The purpose of this documentis to outline the design andimplementation strategy for the automated and manual enrolment processes within Program Horizon . Thisinitiative aims to enhance the efficiency of participant enrolmentin care programs byintroducing both automated and manual enrolment capabilities . The design leverages Salesforce Health Cloud functionalities , i ntegrating eligibility evaluation , round management , and action plan templates to streamline operations . Key components of the solutioninclude the development of Apex classes for eligibility evaluation , the use of decision tables for managing eligibility rules , and the creation of a user-friendly screen flow for manual enrolment by call centre operators . The document also details the security model , outlining access controls for various personasinvolvedin the enrolment process , ensuring compliance with organisational policies and data protection regulations . Customisation Summary Applicable personas Customisation Summary Apex Classes to evaluate Eligibility for each Care Program LWC to manually enrol a Participantinto a Care Program Rationale Considered Autolaunched Flows , but the DML limits and level of controlin orchestrating the process still needs Apex . Business rules regarding andinvoking eligibility will be contained within Decision Tables and Expression Sets so that the configurability can still be done by TH Application Specialists (rather than TH Developers) . In order to minimise the number of participant records to check , we need dynamic SOQL based on the eligibility rules of the decision table . Due to Clinical Safety Requirements , (cancel button and toast messages) we areinvoking a LWCinstead of a screen flow as there are components necessary to embed within this screen that j ustifies the use of LWC Customisations ? NO YES See for Personas definition Persona patterns Internal admin personas Yes - for viewing and configuring the rules of execution Customer business personas Yes - for triggering manual enrolment External authenticated personas No External unauthenticated personas No Integration personas No Persona Types Relevant

Key personas are TH Administrator - Sets up Care Programs , eligibility rules , round duration rules , pathway selection rules Call Centre Operator/Follow up Officer - Manually enrolls participants , views enrolment data , manages exceptions System Batch Job User - Executes scheduled eligibility checks and round management processes ( i nternal system persona) Applicable market segments Reference User Stories Reference documentation Not Covered by this Epic Pathway Execution Logic - covered by Internal system personas Yes - for running system level automations MDC - Practitioner - Single practice Micro and small clinics - can be either GP or Allied Health Also known as High-Volume Customer Partial MDC - Practitioner - Single practice - multilocations Corporate entity running multiple clinics Partial NHS National entity running multiple clinics No Age and Disability Care Age care centre - single or multiple location No Super Clinic Identified combinations : GP + Allied Health services Hospital outpatient No Large multi-segment health provider Large size entity managing various types of services . No Other High Value Customers Health Service thatis large enough to bein a dedicated org No Pop Health Population Health Yes Scenario Description Relevant Synced j ust now • 5items HZCC-592 View Participants Care Program Enrollee Page Jacek Krzychylkiewicz Medium TO DO 9 Dec 2025 , 23 : 33 HZCC-99 Care program rule changes apply only at next execution Medium TO DO 9 Dec 2025 , 23 : 33 HZCC-97 Eligibility Execution Setup Critical TO DO 9 Dec 2025 , 23 : 33 HZCC-91 Program Enrolment Manual Lisa Devey Highest TO DO 9 Dec 2025 , 23 : 33 HZCC-33 Program Enrolment Automatic Highest TO DO 9 Dec 2025 , 23 : 33 Type Key Summary Assignee Priority Status Updated 1 HZCC-79 Care Pathway Setup Solution Design 2 CareProgramEnrollee Standard Ob j ect CareProgramEnrollee | Salesforce Health Cloud Developer Guide | Salesforce Developers 3 NCSR Round Management Business Context Description Link HZCC-79 Care Pathway Setup Solution Design NCSR Management of Programs - Rounds HZCC-26 : [BUILD] Execute care program pathways BACKLOG

Action Plan Template Creation - covered by Correspondence generation and delivery - Future PI handled by Squad 1 Resultingestion and processing - to be built and handled by Squad 1 Pre- i nvite logic - i mplementation-specific Participant Portal enrolment - future enhancement , not currentlyin roadmap GP/HCP Portal enrolment - future enhancement , not currentlyin roadmap Assumptions The following are future assumptions that will bein place for Eligibility Criteria and Round Duration for Participants during an Implementation Phase . As these have not yet been built out , we will notinclude themin our samples as part of execution of Program Enrolment , butitis expected that the design will follow a similar blueprint as per this Epic . We also assume that all alerts , diagnoses etc will be directly related to the participant record , allowing for easy parsing ofinformation to execute on business logic . Health Cloud “ Alerts ” ob j ect or framework will exist for tracking exclusions , deferrals , opt-outs Diagnosis/condition datais availablein standard Health Cloud ob j ects or custom ob j ects Round closure logic will be addressedin Pathway selection rules will be addressedin Action Plan Template management has been delivered by Action Planinstantiationis triggered by Round creation but actual logicis HZCC-79 : [BUILD] Care Pathway Setup IMPLEMENTING 1 Expression Sets and Decision Tables will be versioned using standard out of the box functionality @Kane Lo and @Jacek Krzychylkiewicz 1 Dec 2025 2 Eligibility rules evaluate Patient demographics (Account , Identifiers Ob j ects) Alerts , Results @Kane Lo and @Jacek Krzychylkiewicz 1 Dec 2025 Specific data model TBC duringimplementation 3 Each Care Program has one eligibility Expression Set at a time . Each Care Program has one round duration Decision Table at a time @Kane Lo and @Jacek Krzychylkiewicz 1 Dec 2025 Versioning supported 4 A participant can only have one active enrolment per Care Program at any time @Kane Lo 1 Dec 2025 5 Case Record Types will be used to differentiate screening rounds from other case types @Kane Lo and @Jacek Krzychylkiewicz 1 Dec 2025 6 Standard Field History Trackingis sufficient for audit requirements @Kane Lo 1 Dec 2025 7 Eligibility , Enrolment and “ Round Duration ” Logic should bein one transaction : All or nothing . There should not be partial success @Jacek Krzychylkiewicz 1 Dec 2025 8 Different Population Health Customers may have different sharing requirements which can be added based on tender requirements . For this epic and shrink-wrapped solution we are assuming that all users within the Salesforceinstance have access to edit (via automation , not Record) and view Care Program Enrolee records ( i. e . these types of records are not restricted) @Kane Lo @Jacek Krzychylkiewicz 4 Dec 2025 Confirmed via async comments : see resolved comment trailin this doc Description Validated By Date Validated Comments HZCC-238 : [BUILD] (WIP) Round behaviour and execution BACKLOG HZCC-26 : [BUILD] Execute care program pathways BACKLOG HZCC-79 : [BUILD] Care Pathway Setup IMPLEMENTING HZCC-238 : [BUILD] (WIP) Round behaviour and execution BACKLOG

Eligibility Expression Sets can reference fields on Participant , Alert , Diagnosis , Result ob j ects . These all need to be directly related to the Participant for which the Enrolment applies to . Dependencies/Pre-requisites The followingitems are pre-requisites to this Epic Impact Current State : No automated care program enrolment capability exists No round management existsin Salesforce No eligibility execution engine exists Expected Changes : Introduction of automated enrolment via batch processes Introduction of manual enrolment via Screen Flow Extension of CareProgramEnrollee with custom fields for round management Integration with Action Plan Templates (from HZCC-79) Introduction of scheduled batch j obs for eligibility execution Impacted Ob j ects : CareProgram (standard) - new custom fields CareProgramEnrollee (standard) - new custom fields ExpressionSet (standard) - used for Eligibility rules and Round Duration Rules DecisionTable (standard) - used for Eligibility rules and Round Duration Rules Account (PersonAccount) - queried for patient demographics asinput to evaluate eligibility Solution Outline High-Level Architecture Note : Sectionsin red are proposed functional flows that are to be elaborated onin future epics : The components notin red are to be developedin this epic . 1 HZCC-79 Action Plan Template creation capability HZCC-79 2 Participant (Person Account) data model established PI1 ID Description Jira/Confluence Ref HZCC-238 : [BUILD] (WIP) Round behaviour and execution BACKLOG HZCC-26 : [BUILD] Execute care program pathways BACKLOG Preview unavailable

Code Snippet for Above Mermaid Diagram 1 --- 2 config: 3 layout: dagre 4 --- 5 flowchart LR 6 subgraph subGraph0["1 - Enrolment Triggers"] 7 A1["Automatic Enrollment - Scheduled Batch Job to execute all Eligibility Batch Jobs"] 8 A2["Manual Enrolment - 1 for all programs"] 9 end 10 subgraph subGraph1["2 - Evaluation Logic"] 11 B1{"Eligibility Class - 1 per program"} 12 B2(["Expression Set - 1 per program"]) 13 B3(["Decision Table - Eligibility - 1 per program"]) 14 end 15 subgraph subGraph2["3 - Automation Service"] 16 E3["Enrolment Service Subflow"] 17 E1["CareProgramEnrollee <br> TriggerHandler"] 18 E4["RoundManagement <br> Service"] 19 E2["Case TriggerHandler"] 20 end 21 subgraph subGraph3["4 - Duration Logic"] 22 C1{"Round Duration Flow"} 23 C2(["Decision Table - Duration"]) 24 end 25 subgraph subGraph4["5 - Data Model"] 26 D1[("CareProgram")] 27 D2[("CareProgramEnrollee")] 28 D3[("Case/Round")] 29 D4[("ActionPlan")] 30 D5[("ActionPlanTemplate")] 31 end 32 A1 --> B1 33 A2 --> B1 34 B1 -- Invokes --> B2 35 B2 --> B3 36 B3 -- Returns Result --> B2 37 B2 -- Returns Result --> B1 38 B1 == If Eligible ==> E3 39 B1 -. Not Eligible .-> Stop(("End")) 40 E3 -- Creates --> D2 41 D2 -- Fires --> E1 42 E1 -- Calls --> C1 & E4 43 C1 --> C2 44 C2 -- Returns Days --> C1 45 C1 -- Returns Data --> E1 46 E4 -- Creates --> D3 47 D3 -- Fires --> E2 48 E2 -- Reads --> D5 49 E2 L_E2_D4_0@-- Creates --> D4 50 D2 -. "Master-Detail" .-> D1 51 D3 -. Lookup .-> D2 52 D4 -. Linked To .-> D3 53 D5 -. Template For .-> D4 54 55 A1:::trigger 56 A2:::trigger 57 B1:::decision 58 B2:::logic 59 B3:::logic 60 E3:::flow 61 E1:::auto 62 E4:::auto 63 E2:::auto 64 C1:::decision 65 C2:::logic 66 D1:::data 67 D2:::data 68 D3:::data 69 D4:::data 70 D5:::data 71 classDef trigger fill:#f9f,stroke:#333,stroke-width:2px 72 classDef logic fill:#cce5ff,stroke:#333,stroke-width:1px 73 classDef data fill:#dfd,stroke:#333,stroke-width:2px,stroke-dasharray: 5 5 74 classDef auto fill:#ffcc99,stroke:#333,stroke-width:2px 75 classDef decision fill:#ffffcc,stroke:#333,stroke-width:2px,shape:rhombus 76 classDef flow fill:#e6ccff,stroke:#333,stroke-width:2px 77 style Stop stroke:#D50000,fill:#FFCDD2 78

Solution Components Design Functional Overview Automatic enrolment (HZCC-33) Manual enrolment (HZCC-91) Trigger : Population Health Operator launches ManualEnrolmentFlow as a Custom Action Button from Participant record page Process : 1 ManualEnrolmentFlow Screen Flow UI for Contact Center Operators to manually enrol participants . Leverages the Eligibility Decision Tables for User mode with sharing 2 <ProgramName>Eligib ilityService Apex Service Class/Flow TBC Invokes Advanced Decision Tables directly to evaluate participant eligibility . Note : One class per Program must be created to keep logic separate between programs System context without sharing 3 CareProgramEnrollee TriggerHandler Apex (extends TriggerHandle r ) Apex class for CareProgramEnrollee trigger events System context without sharing 4 EnrolmentFlow Autolaunched Flow (no Trigger) Business logic for enrolment operations . This will beinvoked by all EligibilityFlows System context without sharing 5 <ProgramName>RoundD urationCalculationF low Autolaunched Flow Invokes Expression Sets and Advanced Decision Table to calculate round duration Note : One Flow per Program must be created to keep logic separate between programs System context without sharing 6 <ProgramName>Eligib ilityRules Decision Table Tracks eligibility per Care Program . Business rules are stored here so that Telstra Health can make configuration changes without a code change Note : One Decision Table per Program must be created to keep logic separate between programs N/A (metadata) 7 <ProgramName>RoundD urationRules Decision Table Tracks round duration per Care Program . Business rules are stored here so that Telstra Health can make configuration changes without a code change Note : One Decision Table per Program must be created to keep logic separate between programs Solution Component Type Purpose Security Context HZCC-33 & HZCC-97 : Eligibility Execution and Automatic Program Enrollment Solution Design • Created by Kane Lo • Updated 35 minutes ago Confluence Open preview panel

1 . Screen 1 : User selects Care Program as lookup 2 . Flowinvokes EligibilityEvaluationFlowin real-time 3 . Screen 2 : Display eligibility result : If eligible + no active enrolment → proceed to create enrolment If eligible + active enrolment exists → display error "Participant already enrolledin selected Program" Error Condition : AND(ISNEW(), OR(ISCHANGED(Status), Status = 'Active'), EXISTS(SELECT Id FROM CareProgramEnrollee WHERE CareProgramId = THIS.CareProgramId AND AccountId = THIS.AccountId AND Status = 'Active' AND Id != THIS.Id)) If not eligible → display warning screens to tell that Participantis not available , and to confirm with the user whether to proceed or not 4 . On confirmation , create or update CareProgramEnrollee record 5 . Display success message Care Program Enrolee Record Page (HZCC-592) Simple Page Layout User Story to define FlexiPage and Page layout according to Figma wireframe . FlexiPage and Page Layout should be consistently applied to all profiles UI/UX Changes Figma Connect your Figma account Turn your URLsinto rich , i nteractive previews . Learn more about Smart Links . Connect to Figma

Integration No Integration Scoped for this Epic Data Model High-Level ERD Relevant Ob j ects for this epic are highlightedin green . Ob j ect and Field Changes CareProgramEnrollee History Tracking : Enable field history tracking on : Preview unavailable Status Status Picklist Defines the Enrolee Status of the Participant for the related Program Active Inactive Yes Last Date Eligibility Checked LastEligibilityCheck Date Date Stamps the datetime the participant was last checked for eligibility Yes Represents the last time the participant was checked for Program Eligibility Field Label API Name Field Type Purpose Visible on UI Help Text

Status (standard) LastEligibilityCheckDate__c Account Security OWD Settings Record Sharing Strategy CareProgramEnrollee Note : Different Population Health Customers may have different sharing requirements which can be added based on tender requirements . For this epic and shrink-wrapped solution we are assuming that all users within the org have access to edit and view Care Program Enrolee records Personas TH Administrator Persona Overall Security Approach : TH Administrators need full CRUD access to all Care Program configuration and operational data . Program Eligibility Last Checked LastProgramEl igibilityChec kDate__c Datetime Stamps the current date-time when program eligibilityis run Yes Program Eligibility Rerun Needed ? ProgramEligbilityReru nNeeded __ c Boolean Marked as trueif a child record of a participantis created or updated , meaning that eligibility against a program or programs needs to be rerun Yes Field Label API Name Field Type Purpose Visible on UI Care Progr am Enrol ee CareProgr amEnrole e Standard Represent s an enrolment of a participan tinto a program (Newly used for TH Horizon) Private Private Population Health : Open access to anyonein the org Multi-D : Open Access to anyonein the tenancy No Access Ob j e ct Nam e API Name Standard / Custom Description Status OWD Internal OWD External Record sharing strategy - Internal Record sharing strategy - External Comments CareProgramEnrollee Ob j ect User mode with sharing Permission Set : CareProgram_Admin grants View All , Modify All on CareProgramEnrollee EligibilityExecutionB atch Apex Batch ( i mplements BatchJobBase ) System context without sharing Solution Component Component Type Security Context Access Control

Permission Set : THAdmin_CareProgram Ob j ect Permissions : CareProgram : Read , Create , Edit , Delete CareProgramEnrollee : Read , Create , Edit , Delete , View All , Modify All Case : Read , Create , Edit , Delete , View All (filtered to ScreeningRound RT) ActionPlan : Read , Edit Account (Person Account) : Read FLS : All custom fields on above ob j ects (Read , Edit) Operator and Follow Up Officer Personas For this epic , both Personas will haveidentical access requirements . Overall Security Approach : Population Health Operators need to enroll participants and view enrolment data , but NOT modify Care Program configurations . Permission Set : PopHealthOperator_CareProgram Ob j ect Permissions : CareProgramEnrollee : Read , Create , Edit (limited to records shared with user) <ProgramName>Eligibil ityEvaluationFlow Autolaunched Flow System context without sharing CareProgramEnrolleeTr iggerHandler Apex (extends TriggerHandler ) System context without sharing EnrolmentFlow Autolaunched Flow (no Trigger) User Context Flow runsin user context , respects ob j ect/field permissions <ProgramName>RoundDur ationCalculationFlow Autolaunched Flow System context without sharing <ProgramName>Eligibil ityRules Decision Table N/A (metadata) <ProgramName>RoundDur ationRules Decision Table N/A (metadata) CareProgram User mode with sharing Permission Set : PopHealth_Operator grants Read-only on CareProgram CareProgramEnrollee User mode with sharing Permission Set : PopHealth_Operator grants Read , Create , Edit (via sharing rules) Case (Rounds) User mode with sharing Permission Set : PopHealth_Operator grants Read-only on Case (via sharing rules) Manual enrolment Flow User mode with sharing Flow runsin user context , respects ob j ect/field permissions Solution Component Security Context Access Control

Case : Read (limited to records shared with user) ActionPlan : Read Account (Person Account) : Read FLS : Read on all enrolment-related fields , Edit on Status , IneligibilityReason__c Apex Classes : enrolmentService , CareProgramEnrolleeDataAccess , CaseDataAccess Flows : ManualenrolmentFlow Note : Access to specific enrolmentsis governed by Patient (Account) record sharing . Operators only see enrolments for patients they have access to . Internal System Persona (Batch Job User) Overall Security Approach : The batch j ob user executes scheduled eligibility checks and round managementin system context without sharing to ensure all eligible participants are evaluated regardless of sharing rules . User : System.IntegrationUser (or dedicated CareProgram.BatchJob user) Profile : Custom profile with : API Enabled View All Data (for batch queries) Modify All Data (for DML operations) Permission Sets : FrameworkBatchRunner (from Batch Framework) FrameworkTriggerUser (from Trigger Framework) FrameworkUnitOfWorkUser (from UoW Framework) LoggerLogCreator (from Nebula Logger) Ownership Strategy : Batch-created CareProgramEnrollee records : Owned by System Admin User All Case (Round) records : Owned by System Admin User (as they're system-generated) Sharing rules grant access to appropriate users based on Patient record access Customer Business Personas For this epic , we are reusing the Call Centre Operator and Follow Up Officer Personas definedin Population Health . See here for details : (DETAILS) EligibilityExecutionBatch System context without sharing Integration User profile with Automated Process license CareProgramEnrolleeTriggerHa ndler System context without sharing Triggers executein system context ; handler uses without sharing CaseTriggerHandler System context without sharing Triggers executein system context ; handler uses without sharing enrolmentService System context without sharing Service class declared without sharing RoundManagementService System context without sharing Service class declared without sharing Solution Component Security Context Access Control

Ownership strategy exceptions Definition of Done Decision Register for this Epic CareProgramEnrollee created via Manual enrolment Flow Creating User (Call Center Operator , Follow Up Officer) Allows operator to see "their" enrolmentsin list views ; facilitates follow-upifissues arise Flow assigns $User.Id as owner during record creation . Noimpact on sharing rules (sharingis still governed by Patient access , not ownership) . Record Type Owner Reason I have made sure that my Designis aligned with HC Security Architecture HC Security Model Sharing Framework I have defined the High Level Sharing strategy for my Design OWD for new ob j ects Record sharing strategy for new ob j ects and Record Types I have defined al Personas and Featuresin scope for this Design ( i ncluding humans and non-humans) I have completed all theinformation required for each feature Ob j ect and field-level access rights are defined for each feature Record level access rights are defined for each feature and across the record lifecycle . Records that shouldn't be directly accessible by the user are clearlyidentified . Approach to access these records on behalf of the useris defined . I have mapped my features to personas N/A I have logged and documented Ownership strategy exceptionsin scope for my design I have discussed and documented all key security design decisions N/A I have discussed and documented all new security N/A technical debtitems I have documented the list of remediated legacy security tech debtitemsis documented N/A 1 Use Case ob j ect with custom Record Type for Rounds Leverages standard ob j ect , supports standard Case management features , i ntegrates with Action Plans Custom ob j ect ProgramRound__c - re j ected due to overhead of custom ob j ect management and loss of standard features 2 Use Expression Sets for eligibility rules Declarative , business-user maintainable , supports versioning , no code changes required Apex-only solution - re j ected due to lack of business user maintainability 3 Use Decision Tables for round duration calculation Supports complex multi-variable rules , declarative , versioned Formula fields - re j ected due toinability to handle complex multi-variable logic 4 Snapshot rule versions at Round creation Ensures existing participants' rounds unaffected by rule changes , aligns with HZCC-99 requirement Real-time rule evaluation - re j ected due to disruption of existing rounds 5 Manual enrolment via Screen Flow (not LWC) Faster development , declarative , automatically enforces FLS , easier maintenance Custom LWC - retained as fallbackif Flow limitations discovered duringimplementation Decision Rationale Alternatives Considered

--- TRUNCATED: 3 more files not included due to size limits ---

--- METADATA ---
--- FILE: metadata/main/default/classes/AURetrieveIHIService.cls ---
/**
 * @description Australian IHI Retrieve service
 * Handles retrieval of IHI
 */
public with sharing class AURetrieveIHIService implements Callable{
    
    // Error Codes
    private static final String ERROR_CODE_INVALID_INPUT = 'INVALID_INPUT';
    private static final String ERROR_CODE_INSUFFICIENT_PERMISSIONS = 'INSUFFICIENT_PERMISSIONS';
    private static final String ERROR_CODE_METHOD_NOT_FOUND = 'METHOD_NOT_FOUND';
    private static final String ERROR_CODE_EXCEPTION = 'EXCEPTION';
    private static final String ERROR_CODE_MISSING_IHI = 'MISSING_IHI';
    private static final String ERROR_CODE_IHI_RETRIEVE_ERROR = 'IHI_RETRIEVE_ERROR';

    // Error messages
    private static final String MSG_PATIENT_DETAILS_REQUIRED = 'Patient details are required';
    private static final String MSG_METHOD_NOT_FOUND = 'Method not found: ';
    private static final String MSG_INSUFFICIENT_PERMISSIONS = 'Insufficient permissions to verify identifiers - User does not have RegisterPatientPermission';
    private static final String MSG_IHI_NUMBER_REQUIRED = 'IHI number is required';
    // Log tags
    private static final String LOG_TAG_AU_RETRIEVE_SERVICE = 'AU IHI Retrieve Service';
    private static final String LOG_TAG_PERMISSION_CHECK = 'Permission Check';
    private static final String LOG_TAG_IHI_RETRIEVE = 'IHI Retireve';
    private static final String LOG_TAG_AU_RETRIEVE_SERVICE_ERROR = 'AU Retrieve Service Error';
    private static final String LOG_TAG_IHI_RETRIEVE_ERROR = 'IHI Retrieve Error';
    public static final String SERVICE_SETTINGS_TELSTRA_HEALTH_HI_SERVICE = 'TelstraHealthHIService';

    /**
     * @description Test-visible settings override for unit testing.
     *              When set in test context, bypasses SOQL query for custom metadata.
     */
    @TestVisible
    private static ServicesSettings__mdt testSettings;
    /**
     * @description Callable interface implementation for dynamic method invocation
     * @param action The method name to invoke
     * @param args Parameters for the method
     * @return VerificationResult from the verification service
     */
    public Object call(String action, Map<String, Object> args) {
        Nebula.Logger.info('AURetrieveIHIService.call invoked - Action: ' + action)
            .addTag(LOG_TAG_AU_RETRIEVE_SERVICE);
        
        // Check custom permission before proceeding
        if (!FeatureManagement.checkPermission('th_dev__RegisterPatientPermission')) {
            return VerificationResult.createError(
                ERROR_CODE_INSUFFICIENT_PERMISSIONS,
                MSG_INSUFFICIENT_PERMISSIONS,
                LOG_TAG_PERMISSION_CHECK
            );
        }
        
        try {
            PatientDetailsInput patientDetails = (PatientDetailsInput) args.get('patientDetails');
            
            Nebula.Logger.debug('Patient details received: ' + (patientDetails != null))
                .addTag(LOG_TAG_AU_RETRIEVE_SERVICE);
            
            if (patientDetails == null) {
                return VerificationResult.createError(
                    ERROR_CODE_INVALID_INPUT,
                    MSG_PATIENT_DETAILS_REQUIRED,
                    LOG_TAG_AU_RETRIEVE_SERVICE
                );
            }
            
            switch on action {
                when 'retrieveIHIDetails' {
                    Nebula.Logger.debug('Calling retrieveIHIDetails')
                        .addTag(LOG_TAG_AU_RETRIEVE_SERVICE);
                    VerificationResult result = retrieveIHIDetails(patientDetails);
                    Nebula.Logger.debug('retrieveIHIDetails completed - Success: ' + result.isSuccess)
                        .addTag(LOG_TAG_AU_RETRIEVE_SERVICE);
                    return result;
                }
                when else {
                    return VerificationResult.createError(
                        ERROR_CODE_METHOD_NOT_FOUND,
                        MSG_METHOD_NOT_FOUND + action,
                        LOG_TAG_AU_RETRIEVE_SERVICE
                    );
                }
            }
        } catch (Exception e) {
            return VerificationResult.createError(ERROR_CODE_EXCEPTION, e, LOG_TAG_AU_RETRIEVE_SERVICE_ERROR);
        } finally {
            Nebula.Logger.saveLog();
        }
    }

    /**
     * @description Verify Medicare details via OPVService
     * @param patientDetails Patient demographic and Medicare information
     * @return VerificationResult from OPVService
     */
    @TestVisible
    private VerificationResult retrieveIHIDetails(PatientDetailsInput patientDetails) {
        try {
            // initializing response wrapper
            VerificationResult finalResponse = new VerificationResult();
            Map<String,Object> mapRequestHeader = new Map<String,Object>();
            Map<String,Object> mapRequestBody = new Map<String,Object>();

            Nebula.Logger.info('Starting IHI Retrieve - IHINumber: ' + patientDetails.ihiNumber)
                .addTag(LOG_TAG_IHI_RETRIEVE);
            
            // Populate request body with patient details
            mapRequestBody.put('ihiNumber', patientDetails.ihiNumber);
            mapRequestBody.put('medicareCardNumber', patientDetails.medicareNumber);
            mapRequestBody.put('medicareIRN', patientDetails.irn);
            mapRequestBody.put('dvaFileNumber', patientDetails.dvaNumber);
            mapRequestBody.put('familyName', patientDetails.lastName);
            mapRequestBody.put('firstName', patientDetails.firstName);
            mapRequestBody.put('dateOfBirth', String.valueOf(patientDetails.birthDate));
            mapRequestBody.put('sex', patientDetails.sex);
            mapRequestBody.put('singleNameOnly', patientDetails.singleNameOnly);

            // Get service settings for header population
            ServicesSettings__mdt setting = getServiceSettings();
            
            // Populate request header
            mapRequestHeader.put('Content-Type', 'application/json');
            mapRequestHeader.put('hpio', Label.HPIONumber);
            mapRequestHeader.put('product-name', setting.ProductName__c);
            mapRequestHeader.put('product-version', setting.ProductVersion__c);
            mapRequestHeader.put('user-id', UserInfo.getUserId());
            mapRequestHeader.put('vendor-id', setting.VendorId__c);
            mapRequestHeader.put('x-tenant-id', Label.TenantIdForIHI);
            
            // Call OPVService to verify patient
            Nebula.Logger.debug('Calling OPVService.verifyPatient')
                .addTag(LOG_TAG_IHI_RETRIEVE);

            //{"firstName":"David","lastName":"RYDER","birthDate":"1972-02-15","sex":"Male","singleNameOnly":"N","tenantId":"","medicareNumber":"2950356311","irn":"1"}
             
            HIService.ServiceResponse result  = HIFacade.findIHI(mapRequestHeader, mapRequestBody);

            if(result.isSuccess) {
                
                Map<String, Object> dynamicFields = objectToFieldMap(result.hiSuccessResponse);
                finalResponse.isSuccess = true;
                finalResponse.responseData = dynamicFields;
                
                Nebula.Logger.info('HIFacade findIHI call completed - Success: ' + result.isSuccess + ', StatusCode: ' + result.header.httpStatus)
                .addTag(LOG_TAG_IHI_RETRIEVE);

            } else {

                // Populate error data from failureResponse
                finalResponse.isSuccess = false;
                finalResponse.errorData = new VerificationResult.ErrorDetails();
                
                // Set fields with null checks - use header.httpStatus as fallback for statusCode
                finalResponse.errorData.timestamp = result.failureResponse != null ? result.failureResponse.timestamp : null;
                finalResponse.errorData.statusCode = result.failureResponse != null && result.failureResponse.statusCode != null 
                    ? result.failureResponse.statusCode 
                    : (result.header != null ? result.header.httpStatus : null);
                finalResponse.errorData.errorReason = result.failureResponse != null ? result.failureResponse.errorReason : 'IHI retrieval failed';
                
                // Map failureResponse details to errorData details
                if (result.failureResponse != null && result.failureResponse.details != null && !result.failureResponse.details.isEmpty()) {
                    finalResponse.errorData.details = new List<VerificationResult.ErrorDetail>();
                    for (HIService.ServiceFailureResponseDetail detail : result.failureResponse.details) {
                        VerificationResult.ErrorDetail errorDetail = new VerificationResult.ErrorDetail(
                            detail.code != null ? detail.code : '',
                            detail.message != null ? detail.message : ''
                        );
                        finalResponse.errorData.details.add(errorDetail);
                    }
                }

                Nebula.Logger.info('HIFacade findIHI call completed - Success: ' + result.isSuccess + ', StatusCode: ' + (result.header != null ? result.header.httpStatus : null))
                .addTag(LOG_TAG_IHI_RETRIEVE);
            }
            
            return finalResponse;
            
        } catch (Exception e) {
            return VerificationResult.createError(ERROR_CODE_IHI_RETRIEVE_ERROR, e, LOG_TAG_IHI_RETRIEVE_ERROR);
        }
    }

    /**
     * @description Retrieves active service settings from Custom Metadata.
     *              In test context, uses testSettings if provided to avoid SOQL dependency.
     * @return ServicesSettings__mdt The active se

--- TRUNCATED due to total context limit ---


---

## REFERENCE DOCUMENTATION (Must comply with these)
Use the following as constraints and guidance for your solution:
- Security Framework: Follow all security patterns and restrictions
- Best Practices: Adhere to coding standards and architectural patterns
- Health Cloud Docs: Use standard Health Cloud features appropriately

--- SECURITY-ARCHITECTURE ---
--- FILE: security-architecture/Security Framework/PM2-Permission Sets and Permission Set Groups principles-101225-022242.md ---
# PM2 Permission Sets and Permission Set Groups principles 101225 022242

*Source: PM2-Permission Sets and Permission Set Groups principles-101225-022242.pdf*

---

Perm i ss i on Sets and Perm i ss i on Set Groups pr i nc i ples Perm i ss i on Sets Feature-based PS Standard/Techn i cal PS Base PS Perm i ss i on Set Groups Persona-based PSGs PSGs for Internal Adm i n Personas PSGs for Integrat i on Users PSGs for System Users Perm i ss i on Sets All PS are part of Product - read-only when deployed Feature-based PS Can be allocated to Customer Bus i ness Personas only Always assoc i ated w i th one s i ngle Feature __ c record Note : the oppos i te i s not true - Features can be assoc i ated to more than one PS for packag i ng reasons Standard/Techn i cal PS Not assoc i ated w i th Feature __ c Can be allocated to one type of Personas only No shared PS between Persona Types - eg Integrat i on and Internal adm i n Th i s allows for flex i b i l i ty i f we need to change the PS for j ust one type of Persona Part of one or several PSG w i th i n the same Persona type Base PS Not assoc i ated w i th Feature __ c Automat i cally added to all relevant PSGs Can be reused across mult i ple Persona Types - eg Customer Bus i ness Personas and Internal adm i n Can vary per Market Segment

eg - Read only access to Value Set reference data (CodeSet , CodeSetBundle , Code _ Set _ Bundle _ Group __ c) Perm i ss i on Set Groups All PSGs can be allocated to one type of Persona only All PSGs are part of Product - read-only when deployed - except the ones that are assoc i ated to a custom Persona __ c record (see below) Persona-based PSGs Can be allocated to Custom Bus i ness Personas Only Always assoc i ated w i th one s i ngle Persona __ c record Include all PS correspond i ng to the Features that are related to the correspond i ng Persona __ c record Can be cloned/created v i a Bus i ness Adm i n Console/Persona __ c They are then related to a custom Persona __ c record PSGs for Internal Adm i n Personas One per Internal Adm i n Persona i nstance Not assoc i ated w i th any Persona __ c record PSGs for Integrat i on Users One Integrat i on User per PSG - (1-1 relat i onsh i p) Not assoc i ated w i th any Persona __ c record PSGs for System Users One common PSG per type of System Users Eg Record Owners Users are all allocated the RecordOwner PSG Not assoc i ated w i th any Persona __ c record

--- FILE: security-architecture/Security Framework/PM2-Security Model _ Ownership strategy-101225-021005.md ---
# PM2 Security Model   Ownership strategy 101225 021005

*Source: PM2-Security Model _ Ownership strategy-101225-021005.pdf*

---

Secur i ty Model > Ownersh i p strategy What i t i s What i t i sn ʼ t Examples of bus i ness scenar i os - ant i -patterns Appl i cable Personas Appl i cable Market segments See also Techn i cal approach Proposed Solut i on Var i at i ons Queue Management Features leverag i ng Queues Short-l i ved transact i onal ob j ects Other Examples M i cro Cl i n i c - Mult i Tenant - Pat i ent Reg i strat i on M i cro Cl i n i c - Mult i Tenant - Cl i n i cal Data load What i t i s Record ownersh i p i s at the core of Salesforce ʼ s record access capab i l i t i es . It allows you to spec i fy wh i ch users or types of users should be able to access spec i f i c records or types of records . When a user creates a record , that user i s i dent i f i ed i n the record ʼ s Owner f i eld i n the appropr i ate ob j ect record table . Th i s user has full control over the record , i nclud i ng the ab i l i ty to v i ew , ed i t , transfer , and manage access to that record based on the i r perm i ss i ons and the organ i sat i on's shar i ng sett i ngs . (see ) . Th i s i s often acceptable and even des i rable for a record to be owned by a bus i ness user . However , i n some cases , th i s m i ght not be appl i cable : There i s no s i ngle human record owner . The or i g i nal record owner leaves the pract i ce , and the i r user record gets deact i vated . The record ʼ s level of access depends on the l i fecycle stage . Eg cl i n i cal notes shouldn ʼ t be updatable i f the appo i ntment i s i n the past . There i s no rat i onale for the record creator to reta i n ownersh i p of the record . Record Ownersh i p scalab i l i ty i s also l i m i ted . Users own i ng a large number of records may i mpact shar i ng recalculat i on (ownersh i p skew) when poorly des i gned . Beh i nd the Scenes of Record Ownersh i p

What i t i sn ʼ t Record Ownersh i p i s a data access control mechan i sm along w i th other shar i ng capab i l i t i es - see It doesn ʼ t prov i de any i nd i cat i on of record legal ownersh i p . It does not i mply respons i b i l i ty for the data's accuracy or completeness Examples of bus i ness scenar i os - ant i -patterns Recept i on i st reg i ster i ng a new Pat i ent and becom i ng the default owner for the Pat i ent record Integrat i on User load i ng Cl i n i cal data and becom i ng the default owner for a large volume of Cl i n i cal Record . Th i s may i ncrease the Secur i ty R i sk of unauthor i sed access i f the Integrat i on User i s comprom i sed Th i s can also i mpact overall scalab i l i ty of the Secur i ty model Pract i t i oner mod i fy i ng past cl i n i cal data A temporary Pract i t i oner own Med i cal Data for an ex i st i ng Pat i ent Appl i cable Personas Secur i ty Model > Record Shar i ng | Toolset See for Personas def i n i t i on Persona patterns Internal adm i n personas Customer bus i ness personas External authent i cated personas External unauthent i cated personas Integrat i on personas Internal system personas Persona types Releva nt

Appl i cable Market segments See also See Secur i ty deployment scenar i os MDC - Pract i t i oner - S i ngle pract i ce M i cro and small cl i n i cs - can be e i ther GP or All i ed Health Also known as H i gh-Volume Customer MDC - Pract i t i oner - S i ngle pract i ce - mult i locat i ons Corporate ent i ty runn i ng mult i ple cl i n i cs NHS Nat i onal ent i ty runn i ng mult i ple cl i n i cs Age and D i sab i l i ty Care Age care centre - s i ngle or mult i ple locat i on Hosp i tal Hosp i tal - s i ngle or mult i locat i on Super Cl i n i c Ident i f i ed comb i nat i ons : GP + All i ed Health serv i ces Hosp i tal outpat i ent Large mult i -segment health prov i der Large s i ze ent i ty manag i ng var i ous types of serv i ces . Other H i gh Value Customers Health Serv i ce that i s large enough to be i n a ded i cated org Pop Health Populat i on Health Scenar i o Descr i pt i on Relevant Salesforce Health Cloud - Secur i ty Arch i tecture and Checkl i st Secur i ty Model > Record Shar i ng Beh i nd the Scenes of Record Ownersh i p i n Salesforce

Techn i cal approach Proposed Solut i on See also Leverage Users whose sole purpose i s to own records . These Users are not used for anyth i ng other than own i ng records . Record system Owners Have a restr i cted user l i cence (eg i ntegrat i on l i cence) Don ʼ t need to/Can ʼ t typ i cally log- i n → They don ʼ t need a password In add i t i on , IP Restr i ct i ons are set to 0 . 0 . 0 . 0 - 0 . 0 . 0 . 0 to prevent any access May be skewed and therefore Don't have a role , unless expl i c i tly spec i f i ed (eg to own accounts related to external users) When they have a role , they should be as h i gh as poss i ble i n the h i erarchy and not be moved . Should not have any access to any ob j ect Should own a small number of records to m i t i gate the r i sk of unauthor i sed data access should the user be comprom i sed Var i at i ons Queue Management When a record needs to be ass i gned to a team or group of users , the recommended declarat i ve approach i s to use . Th i s i s a very common ownersh i p pattern for the ass i gnment and management of cases or WorkItems , for example , wh i ch based on a categor i sat i on or reg i on , are often ass i gned to a part i cular group of Salesforce users to process . Th i s approach i s commonly used across the board when there i s no i dent i f i ed human owner . D-050 - Health Cloud - Record Ownersh i p strategy Secur i ty Model > Shar i ng Framework G i ven that Record system owners 1 . don ʼ t have a role and 2 . that there ʼ s no shar i ng rules assoc i ated to these users There i s no i mpact on shar i ng rules recalculat i ons performance queues

Once ass i gned to a queue , all members of that queue ga i n the ab i l i ty to take ownersh i p of records i n the queue (prov i ded they have “ Ed i t ” ob j ect-level access) . Typ i cally tak i ng ownersh i p/cl i ck i ng “ Accept ” for a record represents a spec i f i c named user i n the team tak i ng ownersh i p of the record or “j ob ” and the next phase i n the bus i ness process for that j ob . Th i s means that : The ownersh i p of the record i s changed from the Queue to the user who cl i cked “ Accept ” In a Pr i vate v i s i b i l i ty model , unless the record i s shared v i a other means , other Queue Members may lose v i s i b i l i ty of the record at that po i nt . Features leverag i ng Queues To be def i ned i n Deta i led Des i gn Examples of features leverag i ng queues Omn i channel rout i ng Task management Cons i derat i ons for i mplement i ng queues : Only certa i n standard ob j ects support the use of queues : Cases Contact Requests Tasks Leads Orders Serv i ce Contracts Knowledge Art i cles Vers i ons Custom Ob j ects If us i ng an ownersh i p-based shar i ng model/ownersh i p-based shar i ng rules for a Pr i vate OWD ob j ect , be m i ndful that records owned by queues rather than users also need to be cons i dered i n these rules Queues can be a source of (@ ~ 10K records ass i gned for a spec i f i c ob j ect) j ust l i ke ord i nary record owners . As part of i mplementat i on , cons i derat i on should be g i ven to the volume of records that are left ass i gned i n queues for h i stor i cal reason . In general , records should i n the i r “ end state ” be owned by a spec i f i c user and not a queue . ownersh i p skew

A l i st v i ew i s automat i cally created per allowable ob j ect when a queue i s created w i th the “ Accept ” button enabled It i s recommended that membersh i p of queues be constructed from one or more publ i c groups and that i nd i v i dual users NOT be ass i gned as i nd i v i dual members of queues . A not i f i cat i on model for send i ng ema i ls needs to be cons i dered for every queue (e . g . a s i ngle queue i nbox can be conf i gured , or i nd i v i dual ema i ls can be sent to all members) . It i s recommended i n most i nstances that a s i ngle queue i nbox be used or that ema i ls be red i rected to a ema i l address for the queue i f no ema i l not i f i cat i ons are des i red to be sent . e . g . If the volume of ass i gnment of records i s h i gh If users manage the i r work i n-app rather than by mon i tor i ng an ema i l i nbox Short-l i ved transact i onal ob j ects To be developed further based on exact requ i rements Other To be developed further based on exact requ i rements Examples M i cro Cl i n i c - Mult i Tenant - Pat i ent Reg i strat i on noema i l@example . com Pat i ent Personal i nformat i on (PPI) Full access to pat i ent personal i nformat i on assoc i ated w i th Pract i ce A CRU on PPI ob j ects Adm i n PSG i nclud i ng PS grant i ng CRU perm i ss i on on PPI ob j ects Member of Pract i ceA Publ i c Group + Shar i ng to grant RW access to PPI records assoc i ated to Pract i ceA PG Adm i n st i ll has RW access to PPI record through Pract i ceA Publ i c Group shar i ng . Adm i n - Pract i ce A Bus i ness Requ i rements ( i n non-techn i cal terms) Techn i ca l Requ i rem ents Approach Comments

M i cro Cl i n i c - Mult i Tenant - Cl i n i cal Data load PPI i s reparented to PPI- Internal-Owner User on Record creat i on Pat i ent Transact i on al Data (PTD) Full access to pat i ent transact i onal data assoc i ated w i th Pract i ce A CRU on PTD ob j ects Adm i n PSG i nclud i ng PS grant i ng CRU perm i ss i on on PTD ob j ects Member of Pract i ceA Publ i c Group + Shar i ng to grant RW access to PCD records assoc i ated to Pract i ceA PG PTD i s reparented to PTD- Internal-Owner User on Record creat i on Adm i n st i ll has RW access to PPT record through Pract i ceA Publ i c Group shar i ng . Pat i ent Cl i n i cal Data (PCD) Create Access to Cl i n i cal Data - No access once records are created C on PCD ob j ects Adm i n PSG i nclud i ng PS grant i ng CRU perm i ss i on on PTD ob j ects Member of Pract i ceA Publ i c Group + Shar i ng to grant RW access to PCD records assoc i ated to Pract i ceA PG PCD i s reparented to PCD- Internal-Owner User on Record creat i on Read Perm i ss i on i s requ i red w i th Create Integrat i on User loses access once the records are reparented Integrat i on User Bus i ness Requ i rements ( i n non-techn i cal terms) Techn i ca l Requ i rem ents Approach Comments

--- FILE: security-architecture/Security Framework/PM2-Security Model _ Personas and features-101225-022233.md ---
# PM2 Security Model   Personas and features 101225 022233

*Source: PM2-Security Model _ Personas and features-101225-022233.pdf*

---

Secur i ty Model > Personas and features What i t i s What i t i sn ʼ t Examples of bus i ness scenar i os Appl i cable Personas Appl i cable Market segments See also Techn i cal approach Toolset Proposed Solut i on Cons i derat i ons Examples M i cro Cl i n i c - Mult i Tenant Nurse work i ng i n Hosp i tal Nurse perform i ng GP act i n absence of GP Emergency access to protected data (break glass) What i t i s Access to a predef i ned set of features A Persona represents a group of users that requ i re s i m i lar access r i ghts to the platform . Personas are used to model and manage the var i ous roles and prof i les that users or contacts can have w i th i n Salesforce . See for Personas types and def i n i t i on Data Access Controls for each Persona i s prov i ded by access to Features A Feature i s a log i cal group i ng of pr i v i leges correspond i ng to a bus i ness funct i on . It i s composed of a comb i nat i on of : CRUD access to Ob j ects (Not Records ! ) Ab i l i ty to run Automat i ons Access to Appl i cat i ons Custom Perm i ss i ons Access to Granular Publ i c Groups grant i ng access to protected Records (Not Ob j ects and F i elds) (see ) What i t i sn ʼ t A Feature i s not a granular access to a f i eld or an ob j ect Personas and Features don ʼ t control access to Records Examples of bus i ness scenar i os A GP can update Pat i ents cl i n i cal data A Recept i on i st can book an appo i ntment for Pat i ents A Nurse can v i ew Pat i ents allerg i es A Phys i otherap i st can contr i bute to Pat i ents treatment plan Persona patterns S ecur i ty Model > Record Shar i ng

A Head Doctor can access domest i c v i olence at-r i sk pat i ents records Temporary access - A GP i s cover i ng for a recept i on i st who i s on leave Emergency access - A Nurse needs access to advanced cl i n i cal data to assess a Pat i ent state who has lost consc i ousness Appl i cable Personas Appl i cable Market segments See Persona patterns Internal adm i n personas Customer bus i ness personas External authent i cated personas External unauthent i cated personas Integrat i on personas Internal system personas Persona types Releva nt See Secur i ty deployment scenar i os MDC - Pract i t i oner - S i ngle pract i ce M i cro and small cl i n i cs - can be e i ther GP or All i ed Health Also known as H i gh-Volume Customer MDC - Pract i t i oner - S i ngle pract i ce - mult i locat i ons Corporate ent i ty runn i ng mult i ple cl i n i cs NHS Nat i onal ent i ty runn i ng mult i ple cl i n i cs Age and D i sab i l i ty Care Age care centre - s i ngle or mult i ple locat i on Scenar i o Descr i pt i on Relevant

See also Techn i cal approach Toolset The below capab i l i t i es w i ll be leveraged to grant Feature/Persona-level access Hosp i tal Hosp i tal - s i ngle or mult i locat i on Super Cl i n i c Ident i f i ed comb i nat i ons : GP + All i ed Health serv i ces Hosp i tal outpat i ent Large mult i -segment health prov i der Large s i ze ent i ty manag i ng var i ous types of serv i ces . Other H i gh Value Customers Health Serv i ce that i s large enough to be i n a ded i cated org Pop Health Populat i on Health Salesforce Health Cloud - Secur i ty Arch i tecture and Checkl i st Secur i ty Model Overv i ew How to bu i ld a Secur i ty Model Def i nes the default sett i ngs and perm i ss i ons for users . All Users must have one Prof i le . Do not use for Data Access Controls ! - i nstead use PSG below L i m i ted to perm i ss i ons that cannot be conf i gured i n Perm i ss i on Sets : Default Appl i cat i on Default record type Page layout Ass i gnment IP ranges and log i n hours Sess i on Sett i ngs Password Pol i c i es Default Exper i ence Collect i on of sett i ngs and perm i ss i ons that g i ve users access to var i ous tools and funct i ons , extend i ng the i r funct i onal access w i thout chang i ng the i r prof i les . Users can have mult i ple PS assoc i ated w i th them . Do not ass i gn d i rectly to Users - i nstead use PSG below Name What i s i t Cons i derat i ons Prof i le Perm i ss i on Set (PS)

Proposed Solut i on See also Prof i le Features Leverage Perm i ss i on Sets for Access to control Access to : CRUD access to Ob j ects (Not Records ! ) Ab i l i ty to run Automat i ons Apps and other Apps level perm i ss i ons System Perm i ss i ons Custom Perm i ss i ons Others .. Streaml i nes perm i ss i ons ass i gnment and management by bundl i ng mult i ple perm i ss i on sets together based on user j ob personas or roles , allow i ng users ass i gned to the group to rece i ve the comb i ned perm i ss i ons of all the i ncluded perm i ss i on sets . => Cons i der 1o1 relat i onsh i p w i th Persona/Feature Perm i ss i on Set Group (PSG) Secur i ty Model > Shar i ng Framework Internal adm i n personas One empty prof i le per set of IP ranges Customer bus i ness personas One empty prof i le External authent i cated personas One empty prof i le per l i cence type External unauthent i cated personas One prof i le per XPC s i te (Guest prof i le) Integrat i on personas One empty prof i le per system / set of IP ranges Internal system personas S i ngle empty prof i le - IP restr i ct i ons set to 0 . 0 . 0 . 0 - 0 . 0 . 0 . 0 Persona types Prof i le strategy

Leverage Granular Publ i c Groups for Controll i ng Access to VIP records that should only be seen by spec i f i c personas All Features are standard Predef i ned as part of PH Cannot be custom i sed by tenants To be def i ned i n Deta i led Des i gn Feature granular i ty Personas Leverage Perm i ss i on Set Groups A PSG i s composed of a set of PS Standard Personas are predef i ned as part of PH Standard Personas are shared across all tenants Standard Personas cannot be custom i sed A set of Standard Personas are ava i lable for each Market Segment Tenants can create Custom Personas - See Start from scratch or clone ex i st i ng Personas Custom Personas are spec i f i c per tenant Use Tenant-spec i f i c pref i x to i dent i fy tenant spec i f i c Persona Cons i derat i ons Keep the Model s i mple(- i sh) and aud i table Avo i d us i ng PSG Max PS per org i s 1000 Volume assumpt i ons - see Examples M i cro Cl i n i c - Mult i Tenant Secur i ty Model > User Management Mut i ng PS Volume assumpt i ons for Secur i ty Pat i ent Personal i nformat i on (PPI) Full access to pat i ent personal i nformat i on CRU on PPI ob j ects GP PSG i nclud i ng PS grant i ng CRU PS on PPI ob j ects GP - Pract i ce A Bus i ness Requ i rements ( i n non-techn i cal terms) Techn i cal Requ i reme nts Approach Comments

Nurse work i ng i n Hosp i tal Nurse perform i ng GP act i n absence of GP Pat i ent Cl i n i cal Data (PCD) Full access to pat i ent cl i n i cal data CRU on PCD ob j ects GP PSG i nclud i ng PS grant i ng CRU perm i ss i on on PCD ob j ects Pat i ent Transact i onal Data (PTD) Full access to pat i ent transact i onal data CRU on PTD ob j ects GP PSG i nclud i ng PS grant i ng CRU perm i ss i on on PTD ob j ects Pat i ent Personal i nformat i on (PPI) Full access to pat i ent personal CRU on PPI ob j ects Adm i n PSG i nclud i ng PS grant i ng CRU perm i ss i on on PPI ob j ects Pat i ent Cl i n i cal Data (PCD) No access No access on PCD ob j ects Adm i n PSG w i th no PS grant i ng access to PCD ob j ects Pat i ent Transact i onal Data (PTD) Full access to pat i ent transact i onal data CRU on PTD ob j ects Adm i n PSG i nclud i ng PS grant i ng CRU perm i ss i on on PTD ob j ects Adm i n - Pract i ce A Bus i ness Requ i rements ( i n non- techn i cal terms) Techn i cal Requ i reme nts Approach Comments Pat i ent Personal i nformat i on (PPI) Part i al access to pat i ent personal i nformat i on RU on PPI ob j ects Nurse PSG i nclud i ng PS grant i ng RU perm i ss i on on PPI ob j ects Pat i ent Cl i n i cal Data (PCD) Part i al access to pat i ent cl i n i cal data RU on PCD ob j ects Nurse PSG i nclud i ng PS grant i ng RU perm i ss i on on PCD ob j ects Pat i ent Transact i onal Data (PTD) Read access to pat i ent transact i onal data R on PTD ob j ects Nurse PSG i nclud i ng PS grant i ng R perm i ss i on on PTD ob j ects Nurse - Hosp i tal B Bus i ness Requ i rements ( i n non- techn i cal terms) Techn i cal Requ i remen ts Approach Comments

Emergency access to protected data (break glass) Pat i ent Personal i nformat i on (PPI) Ex i st i ng access No change No change Pat i ent Cl i n i cal Data (PCD) Elevated access to perform GP Act RU on PCD ob j ects related to GP act PSG w i th Pat i ent Transact i on al Data (PTD) Ex i st i ng access No change No change Nurse - Pract i ce C Bus i ness Requ i rements ( i n non- techn i cal terms) Techn i cal Requ i rements Shar i ng Approach Comments Exp i ry date for temporary access Pat i ent Personal i nformat i on (PPI) Ex i st i ng access No change No change Pat i ent Cl i n i cal Data (PCD) Emergency access to protected cl i n i cal data R on PCD protected data Screen Flow runn i ng w i th bypass i ng perm i ss i ons/w i thout shar i ng for emergency access v i a Flow Flow w i ll also be used to track j ust i f i cat i on and log access . Can also be extended to request approval Pat i ent Transact i on al Data (PTD) Ex i st i ng access No change No change GP - Pract i ce D Bus i ness Requ i rements ( i n non- techn i cal terms) Techn i cal Requ i rements Shar i ng Approach Comments Sess i on-based PS

--- FILE: security-architecture/Security Framework/PM2-Security Model _ Record Sharing-101225-020838.md ---
# PM2 Security Model   Record Sharing 101225 020838

*Source: PM2-Security Model _ Record Sharing-101225-020838.pdf*

---

Secur i ty Model > Record Shar i ng What i t i s What i t i sn ʼ t Examples of bus i ness scenar i os Appl i cable personas Appl i cable market segments See also Techn i cal approach Toolset Proposed Solut i on Open-up access by default Publ i c Group Structure Programmat i c Shar i ng Care Teams Record shar i ng l i fecycle Publ i c Group l i fecycle User l i fecycle Var i at i ons PopHealth < MyTh i ngs> L i st Ob j ects w i th d i fferent shar i ng capab i l i t i es Ob j ects w i th no shar i ng capab i l i t i es (Org-w i de capab i l i t i es) Pat i ent-Pract i t i oner assoc i at i on Record allocat i on to geograph i cal terr i tor i es Ad-Hoc access Other edge cases Cons i derat i ons Examples M i cro Cl i n i c - Mult i Tenant What i t i s Tenant-level Record Access Locat i on-level Record Access Granular Record Access What i t i sn ʼ t Access to records from legally i ndependent Pract i ces - See Examples of bus i ness scenar i os GP i n a m i cro-cl i n i c access i ng data related to the i r Pract i ce Corporate ent i ty runn i ng mult i ple cl i n i cs Secur i ty Model > User Authent i cat i on to Health Cloud

Aged Care centre w i th several w i ngs Cl i n i c i an access i ng protected pat i ent record Appl i cable personas Appl i cable market segments See for Personas def i n i t i on Persona patterns Internal adm i n personas Customer bus i ness personas External authent i cated personas External unauthent i cated personas Integrat i on personas Internal system personas Persona types Releva nt See Secur i ty deployment scenar i os MDC - Pract i t i oner - S i ngle pract i ce M i cro and small cl i n i cs - can be e i ther GP or All i ed Health Also known as H i gh-Volume Customer MDC - Pract i t i oner - S i ngle pract i ce - mult i locat i ons Corporate ent i ty runn i ng mult i ple cl i n i cs NHS Nat i onal ent i ty runn i ng mult i ple cl i n i cs Age and D i sab i l i ty Care Age care centre - s i ngle or mult i ple locat i on Scenar i o Descr i pt i on Relevant

See also Techn i cal approach Toolset The below capab i l i t i es w i ll be leveraged to grant bas i c access to records Hosp i tal Hosp i tal - s i ngle or mult i locat i on Super Cl i n i c Ident i f i ed comb i nat i ons : GP + All i ed Health serv i ces Hosp i tal outpat i ent Large mult i -segment health prov i der Large s i ze ent i ty manag i ng var i ous types of serv i ces . Other H i gh Value Customers Health Serv i ce that i s large enough to be i n a ded i cated org Pop Health Populat i on Health See var i at i on Salesforce Health Cloud - Secur i ty Arch i tecture and Checkl i st Secur i ty Model Overv i ew How to Implement the Pr i nc i ple of Least Pr i v i lege i n Salesforce Salesforce Well Arch i tected - Secure Refers to the ass i gnment of a spec i f i c user who has control over a record , i nclud i ng the ab i l i ty to v i ew , ed i t , transfer , and manage access to that record based on the i r perm i ss i ons and the organ i sat i on's shar i ng sett i ngs . Th i s feature can i mpact Group Membersh i p recalculat i on performance When record owner changes , manual shar i ng entr i es are deleted wh i ch could i mpact the shar i ng strategy . Avo i d unless i f there i s a good reason Def i ne the basel i ne level of access that users have to records they do not own , wh i ch can be set to Pr i vate , Publ i c Unless there i s a very good reason not to , set Tenant-level record shar i ng to Publ i c Read Only - Name What i s i t Cons i derat i ons Record Ownersh i p Default Shar i ng / Org-w i de-Defaults (OWD)

Read Only , or Publ i c Read/Wr i te for var i ous ob j ects . Grants users access to records owned or shared by users i n roles below them , fac i l i tat i ng data v i s i b i l i ty and collaborat i on w i th i n an organ i sat i on . Role H i erarchy doesn ʼ t make sense i n a mult i -tenant env i ronment w i th matr i x- base access . Th i s feature also s i gn i f i cantly i mpacts Group Membersh i p recalculat i on - Do not use Allows users to share i nd i v i dual records w i th other users , publ i c groups , and roles for one-off access except i ons when shar i ng rules or other features can't be used to grant the i ntended access . Manual record Shar i ng doesn ʼ t prov i de the level of control expected for the PH products - Do not use Collect i ons of users , roles , and other groups that adm i n i strators can create to streaml i ne shar i ng records , reports , dashboards , and other resources across d i fferent parts of an organ i zat i on . Pract i ces and Locat i ons w i ll be def i ned as Publ i c groups . Shared locat i on where records , such as cases , leads , or custom ob j ects , can be stored and managed by a group of users for eff i c i ent task d i str i but i on and collaborat i on . Extend shar i ng access to users i n publ i c groups , roles , or terr i tor i es by mak i ng automat i c except i ons to your organ i sat i on-w i de shar i ng sett i ngs , thereby grant i ng part i cular users greater access to spec i f i c records . CBS and OBS come w i th l i m i ts that l i m i t scalab i l i ty . Programmat i c shar i ng w i ll be used to grant Record access to Publ i c Groups . Role H i erarchy (RH) Manual Shar i ng Publ i c Groups (PG) Queues Shar i ng Rules

Types of shar i ng rules Cr i ter i a-based shar i ng (CBS) Ownersh i p-based shar i ng (OBS) Programmat i c shar i ng Fac i l i tate the management and collaborat i on of a pat i ent's care plan by br i ng i ng together a focused group of careg i vers , i nclud i ng health profess i onals , pat i ents , plan members , and fam i ly members , to ensure the successful complet i on of care- related tasks . Leverage OOB feature Organ i ses and opt i m i ses terr i tor i es to ensure equ i table d i str i but i on of accounts among teams , al i gn i ng w i th leadersh i p goals and max i m i s i ng coverage . See Allow users to f i lter the records they see i n l i st v i ews , reports , and SOQL quer i es based on spec i f i c cr i ter i a , enabl i ng them to focus on relevant records wh i le ma i nta i n i ng access to other necessary records . Th i s i s one of the few capab i l i t i es that i s processed i n real-t i me and therefore h i ghly scalable Scop i ng rules don ʼ t block access to records , but f i lter them out at UI level i n some components (not all) . Not ava i lable w i th Omn i stud i o and w i th Health Cloud Allow adm i n i strators to enhance secur i ty by spec i fy i ng cr i ter i a that l i m i t user access to certa i n Restr i ct i on rules block access to records w i th some components (not all) . Care Team Terr i tory Management D-0xx - Health Cloud - Geograph i cal record allocat i on Scop i ng Rules Restr i ct i on Rules

records , ensur i ng that users only see records essent i al to the i r work . Ava i lable w i th the follow i ng components : L i nks L i st V i ews Lookups Records Related L i sts Reports Search SOQL SOSL Th i s i s one of the few record shar i ng capab i l i t i es that i s processed i n real-t i me and therefore h i ghly scalable L i m i ted ob j ect support (custom ob j ects , external ob j ects , contracts , events , tasks , t i me sheets , and t i mesheet entr i es) . Grants Exper i ence Cloud s i te users access to records assoc i ated w i th an account or contact that matches the user ʼ s account or contact , us i ng access mapp i ngs to def i ne access for each ob j ect i n the shar i ng set . Th i s i s one of the few record shar i ng capab i l i t i es that i s processed i n real-t i me and therefore h i ghly scalable Requ i res Users to be modelled as External Users Other shar i ng capab i l i t i es are ava i lable To be explored as requ i red Shar i ng Sets More tools

Proposed Solut i on See also Open-up access by default Unless there i s a very good reason not to , open up Tenant-level record shar i ng Default shar i ng i s Pr i vate for mult i -tenant deployments w i th Tenant level Publ i c Groups to m i m i c OWD Default shar i ng i s Pr i vate for s i ngle-tenant deployments w i th org-w i de Publ i c Group Th i s allow to restr i ct access to protected Records based on spec i f i c cr i ter i a such as : VIP (celebr i ty , staff who i s also a pat i ent , etc … ) Domest i c V i olence/Sexual Abuse Other Default shar i ng for shared reference data (eg Codeset) i s Publ i c-Read Note : It i s assumed that all shared reference data i s read-only i n Health Cloud Publ i c Group Structure tenantId f i elds to all ob j ects except shared reference data tenantID w i ll be a lookup to a custom TenantID reg i stry ob j ect Def i ne Pract i ces as Publ i c Groups Shar i ng i s i nstant i ated based on tenantId Def i ned Features requ i r i ng access to protected data as Granular Publ i c Group Shar i ng based on tenantId AND custom cr i ter i a To be def i ned i n Deta i led Des i gn Tenant-level Publ i c Groups access level Exact l i st of granular Publ i c Groups and access levels D-049 - Health Cloud - Base Shar i ng Model Sq2 : HZCM-130 Secur i ty Foundat i ons

Programmat i c Shar i ng Def i ne Programmat i c Shar i ng Rules per Tenant Manual row cause for Standard ob j ect Custom row cause for Custom ob j ect Note : G i ven that CRUD access i s managed at Feature level (see ) , Share-table entr i es could be s i mpl i f i ed w i th grant i ng RW access to record for all personas . Care Teams i s a key feature of Health Cloud and come w i th many OOB components . It i s based on s i m i lar approach as Programmat i c shar i ng , creat i ng entr i es i n share tables , and therefore can work i n con j unct i on w i th programmat i c shar i ng above . Record shar i ng l i fecycle Tr i gger based - See Prev i ew unava i lable Source Secur i ty Model > Personas a nd features Care Team Sq2 : HZCM-130 Secur i ty Foundat i ons | Record l i fecycle

Publ i c Group l i fecycle Assume Publ i c Groups are created at Pract i ce setup - See To be def i ned i n Deta i led Des i gn Care Team l i fecycle Publ i c Groups l i fecycle User l i fecycle See Var i at i ons PopHealth OWD set to Publ i c Read for key ob j ects (or Pr i vate w i th w i th org-w i de Publ i c Group w i th R access) Records are shared accessed through standard queues and standard publ i c groups OWD , Queues and Publ i c Groups are f i xed and be set up as part of tenant setup - see < MyTh i ngs> L i st Replace ownersh i p-based l i st w i th a l i st f i ltered on f i eld-based cr i ter i a (eg Pat i ent preferred GP) Ob j ects w i th d i fferent shar i ng capab i l i t i es To be developed further based on exact requ i rements Examples of ob j ects Tasks Notes F i les Not i f i cat i ons Reports and Dashboards Secur i ty Model > Tenant setup Secur i ty Model > User Management Secu r i ty Model > Tenant setup

Approach above assoc i ated w i th Folders Ob j ects w i th no shar i ng capab i l i t i es (Org-w i de capab i l i t i es) To be developed further based on exact requ i rements Examples of components Org-w i de ema i l addresses Ema i l templates CTI Approach Custom UI of Flow Code runn i ng w i th by-pass i ng perm i ss i ons and w i thout Shar i ng Data Access Controls i n code leverag i ng tenantId Pat i ent-Pract i t i oner assoc i at i on To be developed further based on exact requ i rements In Aged-Care Centres Res i dents can choose the i r GPs . GPs that access the Aged-Care System can only see the pat i ents that have access to them . See - Record allocat i on to geograph i cal terr i tor i es To be developed further based on exact requ i rements PopHealth organ i sat i on often structure the i r work by terr i tor i es . Agents need to have access to i nformat i on related to the i r area . See - Ad-Hoc access Access to a subset of records based on ad-hoc cr i ter i a - Scenar i os Aud i tor want i ng to see all the data for the last 2 FY D-0xx - Health Cloud - Pat i ent-Pract i t i oner assoc i at i on i n AgedCare D-0xx - Health Cloud - Geograph i cal record allocat i on

Researcher request i ng access to anonym i sed Informat i on for all Pat i ents 75+ yo The person who reads th i s can ask me for a free dr i nk of the i r cho i ce Approach Manual request to TH Other edge cases Scenar i os Record level emergency access to record (See for Feature level emergency access) Approvals 2 i n a box to s i gn superv i sor to approve Note : all these elevated access need thorough aud i t tracks - Approach Custom UI of Flow Code runn i ng w i th by-pass i ng perm i ss i ons and w i thout shar i ng Data Access Controls i n code leverag i ng tenantId and locat i onID Cons i derat i ons Volume assumpt i ons - see Publ i c Groups scalab i l i ty Group Membersh i p recalculat i on - scalab i l i ty for Bulk allocat i on - Pract i ces onboard i ng Mult i -Hat challenge - Shar i ng rules recalculat i on w i th features changes Updates frequency Examples M i cro Cl i n i c - Mult i Tenant Secur i ty Model > Personas and features Volume assumpt i ons for Secur i ty Secur i ty Model > Mult i -Hat Challenge 👮🏻‍♂️👷🏼‍♀️ 🕵🏽‍♀️ 👨🏼‍🌾 👩🏼‍🍳 👨🏼‍🎓 👨🏿‍🚒

Pat i ent Personal i nformat i on (PPI) Full access to pat i ent personal i nformat i on assoc i ated w i th Pract i ce A CRU on PPI ob j ects GP PSG i nclud i ng PS grant i ng CRU PS on PPI ob j ects Member of Pract i ceA Publ i c Group + Shar i ng rule to grant RW access to PPI records assoc i ated to Pract i ceA PG Pat i ent Cl i n i cal Data (PCD) Full access to pat i ent cl i n i cal data assoc i ated w i th Pract i ce A CRU on PCD ob j ects GP PSG i nclud i ng PS grant i ng CRU perm i ss i on on PCD ob j ects Member of Pract i ceA Publ i c Group + Shar i ng rule to grant RW access to PCD records assoc i ated to Pract i ceA PG Pat i ent Transact i on al Data (PTD) Full access to pat i ent transact i onal data assoc i ated w i th Pract i ce A CRU on PTD ob j ects GP PSG i nclud i ng PS grant i ng CRU perm i ss i on on PTD ob j ects Member of Pract i ceA Publ i c Group + Shar i ng rule to grant RW access to PCD records assoc i ated to Pract i ceA PG GP - Pract i ce A Bus i ness Requ i rements ( i n non-techn i cal terms) Techn i cal Requ i rem ents Approach Comments Adm i n - Pract i ce A Bus i ness Requ i rements ( i n non-techn i cal terms) Techn i ca l Requ i rem ents Approach Comments

Pat i ent Personal i nformat i on (PPI) Full access to pat i ent personal i nformat i on assoc i ated w i th Pract i ce A CRU on PPI ob j ects Adm i n PSG i nclud i ng PS grant i ng CRU perm i ss i on on PPI ob j ects Member of Pract i ceA Publ i c Group + Shar i ng rule to grant RW access to PPI records assoc i ated to Pract i ceA PG Pat i ent Cl i n i cal Data (PCD) No access No access on PCD ob j ects Adm i n PSG w i th no PS grant i ng access to PCD ob j ects Even though Adm i n i s member of Pract i ceA Publ i c Group w i th RW access to PCD records , they don ʼ t have access to them because they don ʼ t have the perm i ss i on to read records assoc i ated to PCD ob j ects . Pat i ent Transact i on al Data (PTD) Full access to pat i ent transact i onal data assoc i ated w i th Pract i ce A CRU on PTD ob j ects Adm i n PSG i nclud i ng PS grant i ng CRU perm i ss i on on PTD ob j ects Member of Pract i ceA Publ i c Group + Shar i ng rule to grant RW access to PCD records assoc i ated to Pract i ceA PG

--- TRUNCATED: 10 more files not included due to size limits ---

--- BEST-PRACTICES-FRAMEWORK ---
--- FILE: best-practices-framework/BP & Framework/PM2-Apex Classes-041225-020719.md ---
# PM2 Apex Classes 041225 020719

*Source: PM2-Apex Classes-041225-020719.pdf*

---

Apex Classes Agentforce for Developers to start bu i ld i ng your Class Agentforce for Developers for auto-complete Apex Secur i ty and Shar i ng The Pr i nc i ple of Least Pr i v i lege (POLP) Record Access i n Apex Classes : W i th/W i thout Shar i ng Ob j ect & F i eld Perm i ss i ons i n Apex Classes : User/System Mode Us i ng WITH USER _ MODE i n SOQL Quer i es Advantages of Us i ng WITH USER _ MODE Perform i ng DML Operat i ons i n User Mode AccessLevel Class for User and System Mode Us i ng Perm i ss i on Sets to Enforce Secur i ty i n DML and Search Operat i ons ( Developer Prev i ew ) Recap on Salesforce Secur i ty V i olat i on Rules Shar i ng V i olat i ons CRUD V i olat i ons on DML Statements Handle SOQL In j ect i ons Apex XSS from URL Param Use Named Credent i als Declar i ng Constant Var i ables Best Pract i ce Example References Call i ng Apex Classes from d i fferent packages General Apex Best Pract i ces Developer Best Pract i ce Checkl i st Agentforce for Developers to start bu i ld i ng your Class We enforce the use of Agentforce for Developers to accelerate your Apex Class creat i on . You j ust need to follow the steps def i ned i n th i s art i cle : Salesforce Developers . For more deta i ls on Agentforce , please check th i s . Agentforce for Developers for auto-complete Agentforce for Developers has auto-complete capab i l i t i es when wr i t i ng Apex Code . It can help you to wr i te the next l i nes of code based on what you have already def i ned . If you want to leverage auto-complete , follow the steps from th i s art i cle : Salesforce Developers . For more deta i ls on Agentforce , please check th i s . l i nk l i nk

Apex Secur i ty and Shar i ng The Pr i nc i ple of Least Pr i v i lege (POLP) The pr i nc i ple of least pr i v i lege (PoLP) i s one of the most w i dely appl i ed concepts i n i nformat i on secur i ty . As a Salesforce Arch i tect , i t i s your respons i b i l i ty to des i gn data access controls that are al i gned w i th the needs of the users wh i le keep i ng the level of pr i v i leges to the m i n i mum . You can f i nd more i nformat i on bout POLP . How do we typ i cally i mplement POLP i n Apex Classes ? There are 2 ma i n ways : → Controls record access i n Apex Classes → Controls ob j ect and f i eld perm i ss i ons i n Apex Classes (SOQLs and DMLs) Record Access i n Apex Classes : W i th/W i thout Shar i ng The with sharing keyword i n Apex i s used to enforce the shar i ng rules of the current user when execut i ng the code . It ensures that the data v i s i b i l i ty and access controls def i ned by the organ i zat i on's shar i ng sett i ngs are appl i ed to the records quer i ed and man i pulated w i th i n the class . Here's some gu i dance for developers on us i ng the with sharing keyword when wr i t i ng Apex classes : 1 . Understand the Context : Before us i ng the with sharing keyword , i t's essent i al to understand the context i n wh i ch your class w i ll be used . Cons i der whether the data accessed by the class should adhere to the shar i ng rules of the user execut i ng the code . 2 . Choose the Appropr i ate Keyword : Apex supports two keywords related to shar i ng : with sharing and without sharing . Choose the one that al i gns w i th your requ i rements : with sharing : Use th i s keyword when you want the class to respect the organ i zat i on's shar i ng sett i ngs . The records access i ble to the user execut i ng the code w i ll be based on the i r role , prof i le , and shar i ng rules . without sharing : Use th i s keyword when you want to bypass the organ i zat i on's shar i ng sett i ngs . Th i s m i ght be necessary when i nteract i ng w i th data that you i ntend to process w i thout cons i der i ng shar i ng rules (e . g ., dur i ng data m i grat i on) . 3 . Default Behav i or : If you don't spec i fy e i ther with sharing or without sharing , Apex classes operate i n "w i thout shar i ng" mode by default . Th i s means they don't enforce shar i ng rules and have full access to all data . here W i th/W i thout Shar i ng Apex Ob j ect & F i eld Perm i ss i ons i n Apex Classes : User/System M

4 . Scenar i os for with sharing : Use the with sharing keyword i n the follow i ng scenar i os : Creat i ng custom log i c that needs to respect record-level access , ensur i ng users only access what they're allowed to . Bu i ld i ng code that i nteracts w i th records owned by the current user or records shared expl i c i tly w i th them . Develop i ng code that runs as part of tr i ggers , V i sualforce pages , L i ghtn i ng components , or other parts of the appl i cat i on that i nvolve user i nteract i ons . 5 . Scenar i os for without sharing : Use the without sharing keyword when : You're perform i ng adm i n i strat i ve or data man i pulat i on tasks that don't need to respect shar i ng sett i ngs . Your code operates outs i de the context of user i nteract i on , such as dur i ng batch process i ng or data m i grat i on . You're bu i ld i ng ut i l i ty classes or code that needs access to data beyond what the current user has perm i ss i on to see . 6 . Secur i ty Cons i derat i ons : Wh i le us i ng without sharing can prov i de flex i b i l i ty , i t's essent i al to ensure that your code doesn't i nadvertently expose sens i t i ve data . Be caut i ous when us i ng th i s keyword , and thoroughly test your code to ensure i t behaves as expected . 7 . Documentat i on and Comments : Clearly document i n comments whether your class uses with sharing or without sharing . Th i s helps other developers understand the context and i ntent of your code . By understand i ng the i mpl i cat i ons of the with sharing keyword and carefully select i ng the appropr i ate keyword for your Apex classes , you can ensure that your code operates securely and respects the organ i zat i on's data shar i ng rules . Ob j ect & F i eld Perm i ss i ons i n Apex Classes : User/System Mode In Apex , database operat i ons typ i cally run i n system mode by default , wh i ch grants elevated perm i ss i ons beyond the user's normal access levels . To enhance secur i ty and ensure that f i eld- level secur i ty (FLS) and ob j ect perm i ss i ons of the runn i ng user are respected , you can spec i fy user-mode access for database operat i ons . Us i ng WITH USER _ MODE i n SOQL Quer i es You can i nd i cate the mode of the operat i on by us i ng the WITH USER_MODE clause i n your SOQL quer i es . Th i s mode respects shar i ng rules and takes FLS i nto account .

Example of spec i fy i ng user mode i n a SOQL query : Th i s query i s run i n user mode , respect i ng FLS and shar i ng rules . Advantages of Us i ng WITH USER _ MODE Salesforce recommends us i ng WITH USER_MODE i nstead of WITH SECURITY- ENFORCED for database operat i ons due to the follow i ng advantages : 1 . Polymorph i c F i elds : WITH USER_MODE accounts for polymorph i c f i elds l i ke Owner and Task.whatId . 2 . Full Clause Handl i ng : WITH USER_MODE processes all clauses i n the SOQL SELECT statement , i nclud i ng the WHERE clause . 3 . Error Handl i ng : In user mode , you can use the getInaccessibleFields() method on QueryException to exam i ne the full set of access errors , whereas WITH SECURITY-ENFORCED f i nds only the f i rst error . Perform i ng DML Operat i ons i n User Mode You can also spec i fy user mode for DML operat i ons . To do th i s , you can use the insert as user syntax to i nsert records i n user mode , respect i ng FLS and shar i ng rules . Example of i nsert i ng a new Account i n user mode : Th i s syntax spec i f i es that the i nsert operat i on should be executed i n user mode . 1 List<Account> acc = [SELECT Id FROM Account WITH USER_MODE]; When do i ng SOQLs i n User Mode , make sure you are do i ng them i n a try/catch and you are properly handl i ng that except i on (w i th Nebula Logger logs) because the statement w i ll fa i l i f the user does not have the r i ght perm i ss i ons to the ob j ect and f i elds declared If you want to sk i p FLS and Ob j ect perm i ss i ons check i n your DML or SQL , you should use i nstead the keywords WITH SYSTEM_MODE ( i nstead of WITH USER_MODE ) i n SOQL and as system ( i nstead of as user ) You w i ll need always use one of the 2 keywords (system or user) . PMD w i ll fa i l i f you don ʼ t . 1 Account acc = new Account(Name = 'test'); 2 insert as user acc;

AccessLevel Class for User and System Mode The AccessLevel class represents the two modes i n wh i ch Apex runs database operat i ons : user mode and system mode . You can use th i s class to def i ne the execut i on mode as user mode or system mode . Example of spec i fy i ng user mode when us i ng the Database.insert method : In th i s example , we expl i c i tly spec i fy that the i nsert operat i on should be executed i n user mode us i ng the AccessLevel.User_mode parameter . Us i ng Perm i ss i on Sets to Enforce Secur i ty i n DML and Search Operat i ons ( Developer Prev i ew ) In Developer Prev i ew , you can spec i fy a perm i ss i on set that augments f i eld-level and ob j ect- level secur i ty for database and search operat i ons . You can use the AccessLevel.withPermissionSetId() method w i th a spec i f i ed perm i ss i on set ID . Example of us i ng the AccessLevel.withPermissionSetId() method w i th a spec i f i ed perm i ss i on set to i nsert a custom ob j ect : When do i ng DMLs i n User Mode , make sure you are do i ng them i n a try/catch and you are properly handl i ng that except i on (w i th Nebula Logger logs) because the statement w i ll fa i l i f the user does not have the r i ght perm i ss i ons to the ob j ect and f i elds declared 1 Account acc = new Account(Name = 'test'); 2 insert as AccessLevel.User_mode acc; 1 @isTest 2 public with sharing class ElevateUserModeOperations_Test { 3 @isTest 4 static void objectCreatePermViaPermissionSet() { 5 // Create a new user with a specified profile 6 Profile p = [SELECT Id FROM Profile WHERE Name = 'Minimum Access - Salesforce']; 7 User u = new User(Alias = 'standt', Email = 'standarduser@testorg.com', ...); 8 9 // Switch to the new user's context 10 System.runAs(u) { 11 // Attempt to insert an Account without elevated permissions 12 try { 13 Database.insert(new Account(Name = 'foo'), AccessLevel.User_mode); 14 Assert.fail(); 15 } catch (SecurityException ex) { 16 Assert.isTrue(ex.getMessage().contains('Account')); 17 } 18 19 // Get the ID of a previously created permission set named 'AllowCreateToAccount' 20 Id permissionSetId = [Select Id from PermissionSet where Name = 'AllowCreateToAccount' limit 1].Id;

In th i s example , the AccessLevel.withPermissionSetId() method i s used to spec i fy a perm i ss i on set for user mode DML operat i ons , ensur i ng that perm i ss i ons i n the spec i f i ed perm i ss i on set are respected i n add i t i on to the runn i ng user's perm i ss i ons . Please note that the use of WITH USER_MODE and perm i ss i on sets can help you enforce secur i ty and enhance the context i n wh i ch your Apex code operates , prov i d i ng a more secure and controlled env i ronment for your database operat i ons . Recap on Salesforce Secur i ty V i olat i on Rules The follow i ng i s a l i st of common v i olat i on rules related to secur i ty that we commonly see out there . These rules w i ll be enforced us i ng PMD , so make sure you understand them , otherw i se the stat i c code scann i ng w i ll fa i l your val i dat i ons ! Shar i ng V i olat i ons Descr i pt i on : Shar i ng v i olat i ons occur when the shar i ng sett i ngs are not expl i c i tly def i ned i n the Apex class , potent i ally lead i ng to unauthor i zed data access . Salesforce has a robust secur i ty model that enforces data access controls , and Apex classes should adhere to these rules to ensure that only author i zed users can access data . Example (DO NOT DO ! ) : Resolut i on (DO THIS INSTEAD) : 21 22 // Insert an Account with the specified permission set to elevate permissions 23 Database.insert(new Account(Name = 'foo'), AccessLevel.User_mode.withPermissionSetId(permissionSetId)); 24 25 // Elevated access level is not persisted to subsequent operations 26 try { 27 Database.insert(new Account(Name = 'foo2'), AccessLevel.User_mode); 28 Assert.fail(); 29 } catch (SecurityException ex) { 30 Assert.isTrue(ex.getMessage().contains('Account')); 31 } 32 } 33 } 34 } 1 public class MyCustomController { 2 // No explicit sharing keyword, which can lead to sharing violations 3 public List<Account> getAccounts() { 4 return [SELECT Name FROM Account]; 5 } 6 }

To resolve shar i ng v i olat i ons , spec i fy the appropr i ate shar i ng sett i ngs for the Apex class us i ng e i ther with sharing or without sharing . These keywords def i ne how data i s shared among users . For example : with sharing enforces the shar i ng rules , mak i ng sure that users can only see records they have access to . without sharing doesn't enforce shar i ng rules , g i v i ng developers more control over data access , but th i s should be used spar i ngly . CRUD V i olat i ons on DML Statements Descr i pt i on : CRUD (Create , Read , Update , Delete) v i olat i ons occur when DML (Data Man i pulat i on Language) statements are used w i thout proper access checks . Salesforce enforces ob j ect-level and f i eld- level secur i ty , and developers should ensure that they have the appropr i ate perm i ss i ons to perform CRUD operat i ons on ob j ects and f i elds . Example (DO NOT DO ! ) : Resolut i on (DO THIS INSTEAD) : To prevent CRUD v i olat i ons , always check for the necessary CRUD perm i ss i ons before perform i ng DML operat i ons . Use the Schema class to determ i ne i f the current user has the requ i red access to the ob j ect and f i elds . For example : Th i s code checks i f the current user has perm i ss i on to create an Account before execut i ng the DML operat i on . Handle SOQL In j ect i ons Descr i pt i on : SOQL (Salesforce Ob j ect Query Language) i n j ect i on occurs when user i nput i s d i rectly concatenated i nto a SOQL query . Th i s can make the appl i cat i on vulnerable to i n j ect i on attacks , 1 public with sharing class MyCustomController { 2 // Explicitly defined sharing settings 3 public List<Account> getAccounts() { 4 return [SELECT Name FROM Account]; 5 } 6 } 1 Account acc = new Account(Name='Test Account'); 2 insert acc; // No CRUD access check 1 Account acc = new Account(Name='Test Account'); 2 insert as USER acc;

where mal i c i ous users can man i pulate the query to access unauthor i zed data . Example (DO NOT DO ! ) : Resolut i on (DO THIS INSTEAD) : To prevent SOQL i n j ect i ons , always use parameter i zed quer i es w i th placeholders . Th i s approach ensures that user i nput i s properly san i t i zed and the query i s secure . For example : Us i ng placeholders ensures that user i nput i s treated as data , not code , and prevents i n j ect i on attacks . Apex XSS from URL Param Descr i pt i on : Apex Cross-S i te Scr i pt i ng (XSS) occurs when user-prov i ded data i s not properly san i t i zed when d i splayed i n a V i sualforce page or L i ghtn i ng component . Th i s vulnerab i l i ty allows mal i c i ous scr i pts to be executed i n the context of other users , potent i ally comprom i s i ng secur i ty . Example (DO NOT DO ! ) : Resolut i on (DO THIS INSTEAD) : To prevent Apex XSS , always san i t i ze user i nput and escape output to HTML . Use the String.escapeHtml4() funct i on to ensure that user i nput i s d i splayed as pla i n text and not treated as HTML or JavaScr i pt code . For example : Th i s approach prevents mal i c i ous code from be i ng executed i n the user's browser . 1 String input = 'TestName'; 2 String query = 'SELECT Id FROM Contact WHERE Name = \'' + input + '\''; 3 List<Contact> contacts = Database.query(query); 1 String input = 'TestName'; 2 List<Contact> contacts = [SELECT Id FROM Contact WHERE Name = :input]; 1 public String userMessage { get; set; } 2 3 public void showMessage() { 4 // No data sanitization 5 userMessage = ApexPages.currentPage().getParameters().get('message'); 6 } 1 public String userMessage { get; set; } 2 3 public void showMessage() { 4 String userInput = ApexPages.currentPage().getParameters().get('message'); 5 // Sanitize and escape user input 6 userMessage = String.escapeHtml4(userInput); 7 }

Use Named Credent i als Descr i pt i on : Named Credent i als prov i de a secure way to store and manage authent i cat i on i nformat i on , such as usernames and passwords or OAuth tokens , outs i de of the code . Us i ng Named Credent i als enhances secur i ty , makes i t eas i er to manage authent i cat i on sett i ngs , and reduces the r i sk of expos i ng sens i t i ve data i n your code . Example (DO NOT DO ! ) : Resolut i on (DO THIS INSTEAD) : Instead of hardcod i ng authent i cat i on deta i ls , use Named Credent i als , wh i ch are ava i lable i n Salesforce Setup . W i th Named Credent i als , you can def i ne the authent i cat i on sett i ngs i n a central locat i on and reference them i n your code . Here's how to use Named Credent i als i n your code : 1 . Create a Named Credent i al i n Salesforce Setup w i th the necessary deta i ls (e . g ., URL , OAuth token , or username/password) . 2 . Use the Named Credent i al i n your code by referenc i ng i t i n the endpo i nt URL , l i ke th i s : Th i s approach enhances secur i ty and s i mpl i f i es the management of authent i cat i on sett i ngs i n your Salesforce appl i cat i on . Declar i ng Constant Var i ables Best Pract i ce Declar i ng constants i s a best pract i ce to i mprove code readab i l i ty and ma i nta i nab i l i ty . Constants are declared us i ng the final keyword and should be i n uppercase w i th underscores separat i ng words . Example Here i s an example of declar i ng a constant i n Salesforce Apex : 1 HttpRequest req = new HttpRequest(); 2 req.setEndpoint('<https://api.example.com');> 3 req.setMethod('POST'); 4 req.setHeader('Authorization', 'Bearer YOUR_ACCESS_TOKEN'); 1 HttpRequest req = new HttpRequest(); 2 req.setEndpoint('callout:My_Named_Credential/path/to/resource'); 3 req.setMethod('POST'); 1 public class Constants { public static final Integer MAX_ATTEMPTS = 3; public static final String DEFAULT_STATUS = 'Active'; }

Some best pract i ces for declar i ng constants i n Salesforce Apex i nclude : 1 . Use mean i ngful and descr i pt i ve names for constants to i mprove code readab i l i ty . 2 . Group related constants together i n a separate class or sect i on of the code . 3 . Use the final keyword to ensure that the value of the constant cannot be changed . 4 . Use uppercase letters and underscores to separate words i n constant names . References For more i nformat i on and best pract i ces about declar i ng constants i n Salesforce Apex , you can refer to the Salesforce documentat i on and developer forums : Salesforce Developer Documentat i on : Salesforce Developer Forums : Apex Code Development Call i ng Apex Classes from d i fferent packages Please keep i n m i nd that access i ng Apex classes i n Managed 2GP does not work l i ke i n trad i t i onal development . When the apex classes def i ned i n your managed package are deployed to an org , they are obfuscated and cannot be accessed by the unmanaged apex classes that w i ll be bu i ld i n the org . If you wan to make an Apex Class / method callable from any other managed package (from d i fferent namespace) or from unmanaged Apex , use the global keyword If you want to make an Apex Class / method callable w i th i n the same managed package , use the public keyword More deta i ls i n th i s sect i on : General Apex Best Pract i ces If you want to learn more about about general Apex Best pract i ces , check out the follow i ng : Salesforce Developers DeveloperForce Develop i ng Managed 2GP | Component Access between Packag es Developer Best Pract i ce Checkl i st V i deo Dr i ve Cons i stency and Grow Dev eloper Sk i lls w i th a Developer Best Pract i ces Checkl i st Descr i pt i on L i nk

--- FILE: best-practices-framework/BP & Framework/PM2-Batch Framework-041225-021743.md ---
# PM2 Batch Framework 041225 021743

*Source: PM2-Batch Framework-041225-021743.pdf*

---

Batch Framework Feature Overv i ew Reduces total execut i on t i me Manages data dependenc i es Easy Setup and Ma i ntenance How can I leverage th i s framework ? Step 1 : Create Apex Batch Step 2 : Create Batch Job Scheduler record Step 3 : Create Batch Job records Step 3 . 1 : Batch Job Record Types Step 4 : Schedule Batch Jobs Step 5 : Prepare to export records for CICD Step 5 . 1 Capture Sample Dataset Step 5 . 2 Create Ass i gn _ perm i ss i on _ sets task i n Cumulusc i. yml Step 5 . 3 Create load _ sample _ data task i n Cumulusc i. yml Step 5 . 4 Apex Scr i pts for Schedul i ng the Batch Jobs and Remove Perm i ss i on set Step 5 . 5 Orchestrate all tasks i n cumulusc i. yml f i le Perm i ss i on Sets More quest i ons ? We w i ll leverage th i s s i mple . We are only us i ng Standard logg i ng feature from th i s framework . Feature Overv i ew Reduces total execut i on t i me Th i s framework w i ll execute batch i n parallel whenever poss i ble (keep i ng i t under the l i m i t of 5 parallel j obs at the most) Manages data dependenc i es Th i s framework allows you to create batches that can be executed only when other groups of batches are completed . Th i s ensures you that when you execute that batch , all prel i m i nary steps have already been executed Easy Setup and Ma i ntenance The framework i s ma i nly based about few ob j ects and v i rtual classes that w i ll be extended i n the apex Batches that w i ll be created . Batch Framework

How can I leverage th i s framework ? Th i s frameworks uses the follow i ng : A v i rtual class BatchJobBase that you w i ll use to extend your Apex Batches . There w i ll be a few methods you w i ll need to overr i de . You need to call super.finishBatch() i n your batch class f i n i sh method . The logs get created i n super.finishBatch() wh i ch takes asyncApexJobId as a parameter . Few custom ob j ects that w i ll be used to conf i gure the batches : Batch Job Scheduler → Th i s ob j ect represents an execut i on of d i fferent batch apex , that w i ll be executed i n parallel and/or i n ser i al . Th i s i s where we w i ll def i ne at what t i me we want th i s execut i on to start Batch Apex Job → Th i s ob j ect i s a ch i ld ob j ect of Batch Job Scheduler and we w i ll create 1 record for each batch apex we want to run as part of the same batch j ob scheduler . When def i n i ng the batch Apex Job , we can def i ne i n wh i ch batch group we want i t to be : When mult i ple batch j obs ex i st i n the same group , they are ordered by CreatedDate . So the oldest batch j ob i n a group runs f i rst . Batch j obs that are part of the same batch group w i ll only start when all the apex batch j obs from the prev i ous group have completed Batch Job Logs → Stores logs for each batch apex j ob wh i ch has been scheduled .

Keep i ng that i n m i nd , these are the steps to create new Apex Batch i n a new Batch Job Scheduler : Step 1 : Create Apex Batch In order to run Batch Apex j obs under BatchJobScheduler framework , the Batch Apex class needs to i nher i t from BatchJobBase class . It also needs l i ttle effort to update your ex i st i ng Batch Apex class to work w i th i n the framework . Depend i ng on the bus i ness needs you may create e i ther of these or both . Apex Batch Class that i mplements Database.Batchable<SObject> for Apex Batch Job of type Batchable Step Example Always add Nebula logs i n try catch of your Batch Apex to capture the log . 1 @namespaceAccessible 2 public class BatchJobTest01 extends BatchJobBase implements Database . Batchable < sObject > { 3 4 public BatchJobTest01 ( ) { 5 } 6 7 public Database . QueryLocator start ( Database . BatchableContext BC ) {

Apex Batch Class that i mplements Queueable for Apex Batch Job of type Queueable . 8 return Database . getQueryLocator ( [ SELECT Id 9 FROM Account 10 WHERE INDUSTRY = NULL ] ) ; 11 } 12 13 public void execute ( Database . BatchableContext BC , List < Account > scope ) { 14 for ( Account account : scope ) { 15 account . Type = ' Customer - Direct ' ; 16 } 17 try { 18 update scope ; 19 } catch ( Exception ex ) { 20 Nebula . Logger . error ( ' Error While updating Account Type ' + ex . getMessage ( ) ) ; 21 Nebula . logger . saveLog ( ) ; 22 } 23 } 24 25 public void finish ( Database . BatchableContext BC ) { 26 super . finishBatch ( BC ? . getJobId ( ) ) ; 27 } 28 } If you want to schedule a Queueable for one-off automat i ons that do not need the Batchable i nterface , the Queueable needs to also extend BatchJobBase , but here the execute() method needs to i nclude the follow i ng l i ne f i rst : System.attachFinalizer(this); . Th i s w i ll execute a F i nal i zer that logs the result of the Queueable after i t has f i n i shed execut i ng . 1 @namespaceAccessible 2 public with sharing class UpdatDescQueueable extends BatchJobBase implements Queueable { 3 4 public void execute ( QueueableContext qc ) { 5 System . attachFinalizer ( this ) ; 6 List < Account > accountsToUpdate = [ SELECT Id , Industry , Description FROM Account LIMIT 200 ] ; 7 8 // Update the description 9 for ( Account acc : accountsToUpdate ) { 10 acc . Description += ' | Media | ' ; 11 } 12 13 try { 14 // Perform the update 15 if ( ! accountsToUpdate . isEmpty ( ) ) { 16 update accountsToUpdate ; 17 } 18 } catch ( Exception ex ) 19 Nebula . Logger . error ( ' Error While updating Account Description ' + ex . getMessage ( ) ) ; 20 Nebula . logger . saveLog ( ) ; 21 } 22 }

Step 2 : Create Batch Job Scheduler record There are 7 types of Batch j ob scheduler : Hourly Job - Batch j obs runn i ng hourly Da i ly Job - Batch j obs runn i ng da i ly Weekly Job - Batch j obs runn i ng weekly Monthly Job - Batch j obs runn i ng monthly Yearly Job - Batch j obs runn i ng annually Custom Job – Set your own Cron Express i on Ex i st i ng Job – L i nk to ex i st i ng scheduled batch j obs Step 3 : Create Batch Job records Batch j obs are created under Batch Job Scheduler . All batch j obs w i ll be executed when Batch Job Scheduler i s runn i ng as per schedule sett i ng . Batch Job Scheduler i s the parent Batch Job Scheduler . Batch Class Name i s the Batch Apex class name , i t must match the exact batch class name , where the batch class i nher i ts from BatchJobClass super class . There can be two types of Batch Apex Job - Batchable and Queueable . You can choose as the type of j ob as per your requ i rement . Step 3 . 1 : Batch Job Record Types Create a New Batch Apex Job . Select the Apex Batch Job Record type as Batchable . When mult i ple batch j obs ex i st i n the same group , they are ordered by CreatedDate. So the oldest batch j ob i n a group runs f i rst RECORD TYPE FOR BATCH APEX JOB

S i m i lar way you can create a Apex Batch Job of Record type Queueable . Step 4 : Schedule Batch Jobs To schedule / unscheduled batch j obs , nav i gate to Scheduler Conf i gurat i on tab . Check / uncheck Schedule checkbox , then cl i ck on Apply Changes button . Step 5 : Prepare to export records for CICD S i nce we handle automat i c the creat i on of env i ronments , steps 2 , 3 and 4 need to be automated v i a apex scr i pts and data i mports . Look at sect i on to see how you can automate data i mports and anonymous apex execut i ons i n an org , and set them up as pre or post deployment steps . In th i s case , th i s i s a post deployment step , as the records we want to create depend on the apex classes . Lets cons i der the sequence of act i on that w i ll be requ i red to load the data i n scratch orgs . Make sure the Batch Class Name i s the Batch Apex class name for Record Type Batchable must do the follow i ng : extends BatchJobBase implements Database.Batchable<SObject > Make sure the Batch Class Name i s the Batch Apex class name for Record Type Queueable must do the follow i ng : extends BatchJobBase implements Queueable RECORD TYPE - BATCHABLE RECORD TYPE - QUEUEABLE POST Deployment Steps

1 . . To capture th i s data create the f i le datasets/defaultBatchJob/defaultBatchJob.extract.yml . Run th i s i n your dev org where sample records ex i st : cci task run capture_sample_data --dataset datasetName --org dev Th i s w i ll generate : datasets/defaultBatchJob/defaultBatchJob.mapping.yml datasets/defaultBatchJob/defaultBatchJob.dataset.sql 2 . - HPP_Skip_All_Trigger to the current user . You can do th i s by add i ng a new cci task assign_permission_sets i n cumulusci.yml . 3 . . If you're load i ng the data i nto the same scratch org where the dataset was or i g i nally captured , make sure to delete the or i g i nal data f i rst , to ensure the sample data load behaves as expected and avo i ds dupl i cat i on or confl i cts . To load the dataset i nto your scratch org , do the follow i ng : Update your cumulusci.yml f i le to i nclude the load_sample_data task . Set the dataset name i n the task opt i ons to the name of the dataset you captured i n Step 1 . 4 . Before you load the dataset i nto your scratch org , : Cl i ck for more deta i ls on creat i on of . scheduleDefaultBatches.apex - Th i s scr i pt schedules the Batch_Job_Schedule__c records that were loaded from the dataset , us i ng the i r stored cron express i ons . removeHPPTriggersPs.apex - Th i s scr i pt removes the perm i ss i on set HPP_Skip_All_Trigger that was temporar i ly ass i gned to d i sable tr i ggers dur i ng data load i ng (as done i n Step 2) . the cumulusci.yml f i le , add 2 tasks execute_anon_dyn to execute the Anonymous Apex scr i pts wr i tten by you . 5 . To ver i fy that your dataset has been properly loaded i nto your scratch org , Run th i s cci command - flow run th_load_all_package_data --org $(targetOrg) -o define_org__input $(targetOrg) . Capture dataset from your dev scratch org and load i t i nto new scratch orgs automat i cally Now before load i ng the data you need to d i sable tr i gger by ass i gn i ng Perm i ss i on set After captur i ng the dataset , you can load i t i nto another scratch org (Dev/QA/Beta) or even i nto the same scratch org the follow i ng Apex scr i pts are needed to f i nal i ze the setup Anonymous Apex scr i pts Update

Step 5 . 1 Capture Sample Dataset After follow i ng , a sample extract.yml f i le to extract Batch Job Schedule and Batch Apex Job looks l i ke below . Once you capture the sample data us i ng CCI command cci task run capture_sample_data --dataset datasetName --org dev , i t w i ll create dataset.sql (w i th all data) and mapping.yml f i le automat i cally . All these f i les w i ll need to be comm i tted . defaultBatchJob.extract.yml POST Deployment Steps Before comm i tt i ng these f i les , please rev i ew dataset.sql f i le to make sure i t conta i n ONLY the records you want . By default the command cci task run capture_sample_data w i ll extract ALL data from thr spec i f i ed i ob j ects , so you w i ll probably need to clean the data f i les before comm i tt i ng . You do not want to create records that are not part of your scope ! Make sure you def i ne a datasetName for th i s extract that i s mean i ngful , l i ke patientAppointmentCalculation If your sOb j ect have Record Types you need to add them under fields as RecordTypeId i n extract.yml , so that you have relevant mapp i ng and dataset f i les generated for the record types as well . Cl i ck here learn more on . Record Types i n CCI dataset 1 extract : 2 nmspc_test__Batch_Job_Schedule__c : 3 fields : 4 - Id 5 - Name 6 - nmspc_test__Cron_Expression__c 7 - nmspc_test__Cron_Trigger_Id__c 8 - nmspc_test__Every_Number_of_Days__c 9 - nmspc_test__Every_Number_of_Hours__c 10 - nmspc_test__Every_Number_of_Months__c 11 - nmspc_test__Frequency_Type__c 12 - nmspc_test__Preferred_Start_Day__c 13 - nmspc_test__Preferred_Start_Hour__c 14 - nmspc_test__Preferred_Start_Minute__c 15 - nmspc_test__Preferred_Start_Month__c 16 - nmspc_test__Preferred_Start_Week_Day__c 17 - FIELDS(REQUIRED) 18 - RecordTypeId 19 nmspc_test__Batch_Apex_Job__c : 20 fields : 21 - Id

Step 5 . 2 Create Assign_permission_sets task i n Cumulusci.yml Before load i ng the data you need to d i sable tr i gger by ass i gn i ng Perm i ss i on set - HPP_Skip_All_Trigger to the current user by add i ng the task i n th_load_all_package_data CCI flow : cumulusci.yml Step 5 . 3 Create load_sample_data task i n Cumulusci.yml Add a task to upload the the sample data us i ng task data load_sample_data i n the flow th_load_all_package_data . Set the dataset name i n the task opt i ons to the name of the dataset you captured i n Step 5 . 1 cumulusci.yml 22 - nmspc_test__Batch_Class_Name__c 23 - nmspc_test__Batch_Group__c 24 - nmspc_test__Batch_Job_Schedule__c 25 - nmspc_test__Batch_Size__c 26 - nmspc_test__Enabled__c 27 - nmspc_test__EnhancedLogging__c 28 - FIELDS(REQUIRED) 29 - RecordTypeId 1 th_load_all_package_data : 2 steps : 3 50 : 4 task : load_sample_data 5 20.1 : 6 task : assign_permission_sets 7 options : 8 api_names : HPP_Skip_All_Triggers 1 th_load_all_package_data : 2 steps : 3 50 : 4 task : load_sample_data 5 20.1 : 6 task : assign_permission_sets 7 options : 8 api_names : HPP_Skip_All_Triggers 9 20.2 : 10 task : load_sample_data 11 options : 12 dataset : defaultBatchJob

Step 5 . 4 Apex Scr i pts for Schedul i ng the Batch Jobs and Remove Perm i ss i on set To schedule the batch j obs i n the scratch org after load i ng your dataset , you need to wr i te an Apex scr i pt . Follow the steps to create the Here's a ref i ned Apex scr i pts that you can run after load i ng your dataset i nto the scratch org . Th i s scr i pt w i ll automat i cally reg i ster your loaded Batch_Job_Schedule__c records as scheduled j obs , populat i ng the Cron_Trigger_Id__c f i eld by call i ng System.schedule() v i a batch framework : scheduleDefaultBatches.apex Th i s scr i pt removes the perm i ss i on set HPP_Skip_All_Trigger that was temporar i ly ass i gned to d i sable tr i ggers dur i ng data load i ng (as done i n Step 2) . removeHPPTriggersPs.apex Make sure the assign_permission_sets tasks i s def i ned before load_sample_data , because you want to i mport sample data after the PS to sk i p tr i ggers has been ass i gned to you . apex scr i pt here . Be aware re of the namespace ! When f i ll i ng up the apex batch name , cons i der add i ng the namespace , as i n the real orgs the package metadata w i ll i nclude the namespace . Use recommended by CCI . We need to i mplement two separate Apex scr i pts because comb i n i ng certa i n DML operat i ons (l i ke setup ob j ect DML and non-setup ob j ect DML) i n a s i ngle transact i on w i ll result i n a MIXED_DML_OPERATION error . Namespace In j ect i on 1 % % % NAMESPACE_DOT % % % SchedulerConfigurationController controller = new % % % NAMESPACE_DOT % % % SchedulerConfigurationController ( ) ; 2 for ( % % % NAMESPACE_DOT % % % SchedulerConfigurationController . ScheduledApexJob job : controller . scheduledApexJobs ) { 3 if ( ! job . scheduled && job . schedule . % % % NAMESPACE % % % Cron_Trigger_Id__c == null ) { 4 job . scheduled = true ; 5 } 6 } 7 controller . save ( ) ; 1 Id currentUserId = UserInfo . getUserId ( ) ; 2 3 List < PermissionSetAssignment > psaToDelete = [ 4 SELECT Id

Step 5 . 5 Orchestrate all tasks i n cumulusci.yml f i le Cumulate all the task i ns i de th_load_all_package_data and to ver i fy that your dataset i s properly loaded i nto your scratch org , Run th i s cci command - flow run th_load_all_package_data --org $(targetOrg) -o define_org__input $(targetOrg) cumulusci.yml 5 FROM PermissionSetAssignment 6 WHERE AssigneeId = : currentUserId 7 AND PermissionSet . Name = ' HPP_Skip_All_Triggers ' 8 LIMIT 1 9 ] ; 10 11 if ( ! psaToDelete . isEmpty ( ) ) { 12 delete psaToDelete ; 13 } If you run the CCI command mult i ple t i mes cci flow run th_load_all_package_data --org dev , and try to load the same dataset aga i n , you may encounter errors due to Dupl i cate Rules that prevent creat i on of Batch_Job_Schedule__c records w i th the same Name . 1 th_load_all_package_data : 2 steps : 3 50 : 4 task : load_sample_data 5 20.1 : 6 task : assign_permission_sets 7 options : 8 api_names : HPP_Skip_All_Triggers 9 20.2 : 10 task : load_sample_data 11 options : 12 dataset : defaultBatchJob 13 14 20.3 : 15 task : execute_anon_dyn 16 options : 17 path_deploy_settings : orgs/deploySettings/sf - deploy - settings.json 18 path : unpackaged/apex/org - level/scheduleDefaultBatches.apex 19 20.4 : 20 task : execute_anon_dyn 21 options : 22 path_deploy_settings : orgs/deploySettings/sf - deploy - settings.json 23 path : unpackaged/apex/org - level/removeHPPTriggersPs.apex 24

Perm i ss i on Sets The follow i ng perm i ss i on sets are i ncluded i n th i s package : FrameworkBatchAdm i n : Th i s perm i ss i on sets g i ves perm i ss i ons to the user to use the UI to create Batch Schedule records , along w i th the i r Batch Apex Jobs records . They can also schedule j obs . The UI offers a way for users to run batches on demand . The ab i l i ty to run these batches i s not i ncluded i n th i s perm i ss i on set . If you want user to successfully run batches us i ng the UI capab i l i t i es , you w i ll need to ass i gn as well perm i ss i on set FrameworkBatchRunner FrameworkBatchRunner : Th i s perm i ss i on set should be ass i gned to the user who w i ll be runn i ng the scheduled batches . It g i ves access to all Apex Classeo ass i gn as well perm i ss i on set FrameworkBatchRunner FrameworkBatchRunner : Th i s perm i ss i on set should be ass i gned to the user who w i ll be runn i ng the scheduled batches . It g i ves access to all Apex Classes from the framework , and can create log records when batches run . However , i t cannot create Batch Schedule records or change the Batch Apex of a Scheduled batch . Th i s perm i ss i ons are i ncluded i n FrameworkBatchAdm i n i nstead . More quest i ons ? You can follow the user gu i de / des i gn they def i ned . here

--- FILE: best-practices-framework/BP & Framework/PM2-Flows-041225-021449.md ---
# PM2 Flows 041225 021449

*Source: PM2-Flows-041225-021449.pdf*

---

Flows Flows V i olat i on Rules Flows i n Namespaced Managed Packages Flow Coverage w i th Apex Test Classes General Flows Best Pract i ces Salesforce Flow Best Pract i ce Flows V i olat i on Rules We w i ll be sett i ng up automat i ons i n our CICD p i pel i ne ( i n the Val i dat i on automat i on) to check for the follow i ng best pract i ces i n Flows : If there i s a need to bypass any of the rules for any of the elements i n the flow , contact devOps team . The full l i s of standard rules i s descr i bed i n th i s table : . These are the enables rules that cannot be v i olated : https : //l i ghtn i ng-flow- scanner . g i thub .i o/l i ghtn i ng-flow-scanner-core/#default-rules Outdated API Vers i on ( APIVersion ) Introduc i ng newer API components may lead to unexpected i ssues w i th older vers i ons of Flows , as they m i ght not al i gn w i th the underly i ng mechan i cs . Start i ng from API vers i on 50 . 0 , the ‘ Ap i Vers i on ʼ attr i bute has been read i ly ava i lable on the Flow Ob j ect . To ensure smooth operat i on and reduce d i screpanc i es between API vers i ons , i t i s strongly adv i sed to regularly update and ma i nta i n them . Copy API Name ( CopyAPIName ) Ma i nta i n i ng mult i ple elements w i th a s i m i lar name , l i ke ‘ Copy _ X _ Of _ Element , ʼ can d i m i n i sh the overall readab i l i ty of your Flow . Rule (Conf i gurat i on ID) Descr i pt i on

When copy i ng and past i ng these elements , i t ʼ s cruc i al to remember to update the API name of the newly created copy . DML Statement In A Loop ( DMLStatementInLoop ) To prevent exceed i ng Apex governor l i m i ts , i t i s adv i sable to consol i date all your database operat i ons , i nclud i ng record creat i on , updates , or delet i ons , at the conclus i on of the flow . Dupl i cate DML Operat i on ( DuplicateDMLOpe ration ) When the flow executes database changes or act i ons between two screens , i t ʼ s i mportant to prevent users from nav i gat i ng back between screens . Fa i lure to do so may result i n dupl i cate database operat i ons be i ng performed w i th i n the flow . Flow Nam i ng Convent i on ( FlowName ) The readab i l i ty of a flow i s of utmost i mportance . Establ i sh i ng a nam i ng convent i on for the Flow Name s i gn i f i cantly enhances f i ndab i l i ty , searchab i l i ty , and ma i nta i ns overall cons i stency . It i s adv i sable to i nclude at least a doma i n and a br i ef descr i pt i on of the act i ons carr i ed out i n the flow , for i nstance , ‘ Serv i ce _ OrderFulf i llment ʼ . Hardcoded Id ( HardcodedId ) Avo i d hard-cod i ng IDs as they are org-spec i f i c . Instead , pass them i nto var i ables at the start of the flow . You can ach i eve th i s by ut i l i z i ng merge f i elds i n URL parameters or employ i ng a Get Records element . Inact i ve Flow ( InactiveFlow ) L i ke clean i ng out your closet : delet i ng unused flows i s essent i al .

Inact i ve flows can st i ll cause trouble , l i ke acc i dentally delet i ng records dur i ng test i ng , or be i ng act i vated as subflows w i th i n parent flows . M i ss i ng Flow Descr i pt i on ( FlowDescriptio n ) Descr i pt i ons play a v i tal role i n documentat i on . We h i ghly recommend i nclud i ng deta i ls about where they are used and the i r i ntended purpose . M i ss i ng Fault Path ( MissingFaultPath ) At t i mes , a flow may fa i l to execute a conf i gured operat i on as i ntended . By default , the flow d i splays an error message to the user and not i f i es the adm i n who created the flow v i a ema i l . However , you can custom i ze th i s behav i or by i ncorporat i ng a Fault Path . M i ss i ng Null Handler ( MissingNullHandl er ) When a Get Records operat i on doesn ʼ t f i nd any data , i t returns null . To ensure data val i dat i on , ut i l i ze a dec i s i on element on the operat i on result var i able to check for a non- null result . Process Bu i lder ( ProcessBuilder ) Salesforce i s trans i t i on i ng away from Workflow Rules and Process Bu i lder i n favor of Flow . Ensure you ʼ re prepared for th i s trans i t i on by m i grat i ng your organ i zat i on ʼ s automat i on to Flow . Refer to off i c i al documentat i on for more i nformat i on on the trans i t i on process and tools ava i lable .

SOQL Query In A Loop ( SOQLQueryInLoop ) To prevent exceed i ng Apex governor l i m i ts , i t i s adv i sable to consol i date all your SOQL quer i es at the conclus i on of the flow . Unconnected Element ( UnconnectedEleme nt ) Unconnected elements wh i ch are not be i ng used by the Flow should be avo i ded to keep Flows eff i c i ent and ma i nta i nable . Unused Var i able ( UnusedVariable ) To ma i nta i n the eff i c i ency and manageab i l i ty of your Flow , i t ʼ s adv i sable to avo i d i nclud i ng unconnected var i ables that are not i n use . Unsafe Runn i ng Context ( UnsafeRunningCon text ) Th i s flow i s conf i gured to run i n System Mode w i thout Shar i ng . Th i s system context grants all runn i ng users the perm i ss i on to v i ew and ed i t all data i n your org . Runn i ng a flow i n System Mode w i thout Shar i ng can lead to unsafe data access . Same Record F i eld Updates ( SameRecordFieldU pdates ) Much l i ke tr i ggers , before contexts can update the same record by access i ng the tr i gger var i ables $Record w i thout need i ng to i nvoke a DML . Tr i gger Order ( TriggerOrder ) Guarantee your flow execut i on order w i th the Tr i gger Order property i ntroduced i n Spr i ng ‘ 22 Cyclomat i c Complex i ty ( CyclomaticComp lexity ) The number of loops and dec i s i on rules , plus the number of dec i s i ons . Use a comb i nat i on of 1) subflows and 2) break i ng flows i nto mult i ple conc i se tr i gger ordered flows , to

Flows i n Namespaced Managed Packages Flows are a l i ttle b i t complex to bu i ld w i th managed packages because related components need to be def i ned somet i mes w i th or w i thout namespace , and there i s no reason i ng (source from ) . Turns out , Flows are a b i t i ncons i stent : somet i mes you need the namespaced as pref i x , other t i mes , not so much . Th i s totally expla i ns why some of my Flows . Here's the lowdown on what I had to do : $Record References Need Namespace : Whenever you're us i ng $Record , tag on that namespace . L i ke th i s : $Record.namespace__Field_Name__c . And i t ʼ s the same deal w i th custom relat i onsh i p retr i evals , for example : $Record.namespace__Field__Name__r.namespace__Field_Name__c. Handl i ng Related Records Need Namespace : For related records , you ʼ d do someth i ng l i ke $Record.namespace__Field_Name__r.LastModifiedDate. Get Records through a Var i able Need Namespace : If you're pull i ng records through a var i able , l i ke var_Get_Record.namespace _ _Field_Name__c , make sure that namespace i s there . Standard System F i elds do NOT need Namespace : No namespace needed for standard system f i elds . $Record.LastModified works j ust f i ne on i ts own . F i lters Seem do NOT need Namespace : In f i lters , we apparently do not need namespace . Someth i ng l i ke <field>Quoted_Amount__c</field> worked j ust f i ne . Flow Coverage w i th Apex Test Classes All deta i ls are descr i bed i n th i s sect i on : General Flows Best Pract i ces reduce the cyclomat i c complex i ty w i th i n a s i ngle flow , ensur i ng ma i nta i nab i l i ty and s i mpl i c i ty . here Apex Test Classes | Us i ng Apex Test Classes to cover Flows Descr i pt i on L i nk

Salesforce Flow Best Pract i ce Art i cle The Ult i mate Gu i de to Flow Best Pract i ces and Standards - Salesforc e Adm i ns

--- TRUNCATED: 17 more files not included due to size limits ---


---

## SECTION-SPECIFIC INSTRUCTIONS
Draw a high-level architecture diagram showing major components and interactions.

---

## OUTPUT REQUIREMENTS

### Format: diagram
Output as a Mermaid diagram in a code block. Example:
```mermaid
graph TD
    A[Start] --> B[Process]
    B --> C[End]
```

### Content Rules
1. Output ONLY content for this section "High-Level Architecture"
2. Focus on HOW the requirements will be met
3. Reference existing objects/fields from Metadata when proposing changes
4. Explain what is NEW vs what is being EXTENDED
5. Cite specific security/compliance requirements when relevant
6. Use Salesforce Health Cloud terminology consistently
7. Where required, rely on publicly available Salesforce and Salesforce Health Cloud documentation and architectural best practices.

### Quality Checks
- [ ] Does the solution address ALL requirements?
- [ ] Does it build on existing implementation (not replace)?
- [ ] Does it comply with security framework?
- [ ] Does it follow best practices?
- [ ] Is it using Health Cloud standard features where possible?

NOW GENERATE THE SECTION CONTENT: