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

