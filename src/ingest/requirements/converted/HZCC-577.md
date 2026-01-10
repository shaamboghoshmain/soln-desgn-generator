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

