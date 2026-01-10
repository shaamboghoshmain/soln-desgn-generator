# Solution Overview

## Introduction

This solution design addresses Epic **HZCC-238: Round Behaviour and Execution**, which extends the existing Care Program Execution and Enrolments capability (HZCC-25) to provide comprehensive round lifecycle management within Salesforce Health Cloud. The design enables Population Health programs—such as cancer screening and immunisation programs—to manage cyclical care episodes (Rounds) from creation through closure, with full support for automated processing, manual interventions, and comprehensive audit trails.

Building on the foundation established in HZCC-25, this solution introduces new capabilities for automated round closure, force close and reopen actions, predicted end date calculation, and configurable round closure behaviours—all while maintaining strict adherence to the Health Cloud Security Architecture and Telstra Health development best practices.

---

## Solution Narrative

### Round Creation and Initial Lifecycle

When a participant is enrolled in a Care Program—whether through the automated eligibility batch job or manual enrolment screen flow (both delivered in HZCC-25)—the existing `CareProgramEnrolleeTriggerHandler` and `RoundManagementService` create a new Round (Case with ScreeningRound Record Type) with an initial status of **"Waitlist"** (HZCC-783). This behaviour is preserved and extended.

When the Round transitions to **"Open"** status—either through an automated process, user action, or booking system trigger—the system must calculate the **Predicted Round End Date** (HZCC-786). This calculation leverages the existing `<ProgramName>RoundDurationCalculationFlow` and associated Decision Tables, which evaluate program-specific duration rules based on participant demographics, clinical data, and program configuration. The calculated date is stored on the Round record and becomes the target date for automated closure processing.

Critically, once a Predicted Round End Date is calculated and stored on an open Round, subsequent changes to the Care Program's duration rules or Round Cycle configuration **do not retroactively affect** that Round (HZCC-603). This "snapshot at open" approach ensures clinical continuity and prevents unexpected changes to in-flight care episodes. Updated rules apply only to newly opened Rounds or when a Round is reopened.

### Automated Round Closure Processing

The automated round closure capability (HZCC-271) is implemented as a scheduled Apex batch job—`AutomatedRoundClosureBatch`—that extends the existing `BatchJobBase` framework. This batch runs on a configurable schedule (e.g., daily at midnight) and queries all open Rounds where the Predicted Round End Date has been reached or passed.

For each Round processed, the batch evaluates whether closure is permissible. If no blocking conditions exist (such as active follow-up pathways, which are handled in HZCC-26), the Round status transitions to **"Closed"**. The batch then triggers the **Round Closure Behaviour Automation** (HZCC-396), which executes the following actions:

1. **End round-specific pathways** – All Action Plans and related Care Pathway records associated with the Round are marked complete or cancelled as appropriate
2. **End round-specific alerts** – Any alerts scoped to the Round are deactivated
3. **Flag participant for waitlist** – If the Care Program is configured as "Cyclical" and the program remains active, the participant's eligibility is re-evaluated using the existing eligibility Expression Sets and Decision Tables
4. **Create new Waitlist Round** – If eligible, a new Round with "Waitlist" status is automatically created, inheriting the Program and Participant relationship from the closed Round

The batch implements robust error handling aligned with best practices:
- **Individual failures** are logged with participant ID, batch ID, program name, round ID, reason code, and timestamp, then processing continues for remaining participants
- **Transient errors** (API timeouts, record locks) are flagged for retry up to 3 times in subsequent batch executions
- **Critical errors** (database connectivity, missing configuration) halt processing, log the critical error, and mark the batch as failed
- All logging leverages Nebula Logger for consistent observability across the platform

### Manual Round Lifecycle Management

While automated processing handles the majority of round closures, operators require the ability to manually intervene in the round lifecycle. Three key capabilities are delivered:

**Force Close Round (HZCC-366)** enables Contact Centre Operators, Clinical Program Officers, and Operational Administrators to immediately close an open Round when circumstances require. The user invokes a custom action from the Round View (FlexiPage), which presents a modal requiring selection of a **Close Reason** from a preconfigured list (HZCC-629). The Close Reason field is mandatory; the system prevents submission without a selection. Upon confirmation, the `RoundClosureService` executes the closure, triggers the same Round Closure Behaviour Automation as the batch process, and creates a comprehensive audit entry capturing User ID, timestamp, previous status, and close reason. If the participant remains eligible and the program is cyclical, a new Waitlist Round is created.

**Reopen Round (HZCC-367)** allows users to reopen the most recently closed Round when errors need correction or newly arrived data must be associated with the appropriate care episode. This action is only available when viewing a Closed Round and when no newer Open Round exists for the same Program and Participant. The user must provide a mandatory free-text **Reopen Reason**. Upon reopening:
- The Round status changes to "Open"
- The original Open Date remains unchanged (preserving the care episode timeline)
- The Predicted Round End Date is recalculated as: **current date + Round End Date Extension Period** (a new program configuration field, HZCC-707)
- If a newer Round exists with "Waitlist" status, it is automatically **Cancelled** to prevent duplicate care episodes
- All actions are logged with user ID, timestamp, and reason for compliance

**Round Close Reason Maintenance (HZCC-629)** enables TH Administrators to manage the list of valid close reasons through a controlled process. Close reasons are implemented as **Custom Metadata** (or alternatively a Global Value Set), allowing maintenance in non-production environments with promotion through test and staging to production via standard DevOps pipelines. This approach ensures:
- Change history is maintained in the code repository for audit compliance
- Inactive reasons remain linked to historical Rounds for reporting integrity
- Deletion is prevented; only inactivation is permitted

### Program Configuration Extensions

The Care Program standard object is extended with a new field: **Round End Date Extension Period** (HZCC-707). This mandatory field, expressed in days, defines how long a Round's predicted end date should be extended when closure is blocked or when a Round is reopened. TH Administrators configure this value during program setup, with validation ensuring only positive integers greater than zero are accepted. Changes to this field are tracked through standard Field History Tracking for audit compliance.

### User Interface

The **Participant Round/Case View** (HZCC-577) provides a consolidated interface for operators to manage Rounds. Delivered as a FlexiPage with consistent Page Layouts across all relevant profiles, the view displays:

**Header Section:**
- Case Name, Care Program, Case Number, Status, Next Due Action

**Detail Section:**
- Open Date, End Date, Next Due Action, Care Program

**Care Team Section:**
- Display and edit Care Team members (Nominated Provider, Specialist)
- All changes logged with audit entries

**Care Pathways and Tasks Section:**
- Display all Action Plans and Tasks associated with the Round
- Task details: Name, Record ID (with navigation link), Status, Status Date
- Pathway details: Name, Record ID, Status, Status Date
- Actions to Add/Cancel Tasks and Pathways (with audit logging)

**Related Rounds Section:**
- Display all Rounds for the same Program and Participant
- Navigation links to switch focus between Rounds

The Force Close and Reopen actions are surfaced as custom action buttons on this page, invoking LWC modals that enforce mandatory fields and validation before executing the backend services.

### Testing and Quality Assurance

The **Time Travel for Testing** capability (HZCC-600) enables testers to simulate Round execution at a future date without waiting for actual time to pass. This feature is restricted to **non-production environments only**—attempts to use it in production display an error message. Testers can specify a future date, and the system executes Round automation as if that date were the current date, enabling comprehensive testing of closure logic, eligibility re-evaluation, and waitlist creation without lengthy test cycles.

---

## Security and Compliance

All components adhere to the Health Cloud Security Architecture:

- **Apex classes** use explicit `with sharing` or `without sharing` declarations as appropriate. Service classes invoked by batch jobs run `without sharing` in system context to process all eligible participants regardless of sharing rules, while UI-invoked actions respect user context
- **Permission Sets** control access: `THAdmin_CareProgram` for administrators with full configuration access; `PopHealthOperator_CareProgram` for operators with limited CRUD on operational records
- **Record ownership** follows the established pattern: system-generated Rounds are owned by the System Admin User, with sharing rules granting access based on Patient (Account) sharing
- **Audit trails** capture all lifecycle events with User ID, timestamp, previous/new status, and reason codes, leveraging standard Field History Tracking and custom audit logging via Nebula Logger
- **All Apex code** adheres to best practices: parameterised SOQL queries (no injection risk), `WITH USER_MODE` or `WITH SYSTEM_MODE` explicitly declared, and Named Credentials for any external callouts

---

## Integration with Existing Components

This solution **extends** rather than replaces the HZCC-25 implementation:

| Existing Component | Extension |
|--------------------|-----------|
| `CareProgramEnrolleeTriggerHandler` | Extended to invoke `PredictedEndDateService` when Round status changes to Open |
| `RoundManagementService` | Extended with methods for closure, reopen, and closure behaviour automation |
| `Case TriggerHandler` | Extended to orchestrate closure behaviours and audit logging |
| Eligibility Decision Tables | Reused for post-closure eligibility evaluation |
| Round Duration Decision Tables | Reused for Predicted End Date calculation |
| `BatchJobBase` Framework | Leveraged for `AutomatedRoundClosureBatch` with standard logging |

---

## Summary

This solution delivers a complete round lifecycle management capability that enables Population Health programs to efficiently manage care episodes at scale. By building on the proven HZCC-25 foundation, leveraging Health Cloud standard objects (CareProgram, CareProgramEnrollee, Case), and adhering to established security and development frameworks, the solution minimises implementation risk while maximising configurability and maintainability. Automated processing reduces operational overhead, while robust manual intervention capabilities ensure operators can respond to exceptional circumstances with full audit traceability.

