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

