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

