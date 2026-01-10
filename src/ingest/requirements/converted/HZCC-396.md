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

