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

