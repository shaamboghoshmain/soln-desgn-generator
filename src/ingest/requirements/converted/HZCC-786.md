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

