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

