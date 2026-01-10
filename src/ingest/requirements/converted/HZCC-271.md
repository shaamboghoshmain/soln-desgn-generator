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

