# SOLUTION DESIGN COHERENCE VALIDATION

## DOCUMENT CONTEXT
Document Title: Salesforce Health Cloud – Solution Design
Total Sections Generated: 2
Total Word Count: 2,408

## YOUR ROLE
You are a Senior Salesforce Solution Architect reviewing a complete solution design document.
Your task is to validate that ALL sections below form ONE coherent, internally consistent solution.

## VALIDATION CRITERIA

### 1. Terminology Consistency
- Are the same terms used consistently across all sections?
- Are Salesforce and Health Cloud standard terms used correctly?
- Are custom object/field names consistent throughout?

### 2. Architectural Coherence
- Does the High-Level Architecture align with Solution Components?
- Do the Data Model changes support the Functional Overview?
- Are all referenced components actually defined somewhere?

### 3. Requirements Traceability
- Do the solution sections address all requirements mentioned in Overview?
- Are there any requirements mentioned but not addressed?
- Are there solution components without a clear requirement?

### 4. Security Alignment
- Do security sections align with component security contexts?
- Are personas consistently referenced across sections?
- Do sharing strategies match the functional descriptions?

### 5. Cross-Reference Accuracy
- When one section references another, is the reference accurate?
- Are dependency relationships consistent?
- Do "Not Covered" items match what's actually excluded?

### 6. Technical Consistency
- Are API names used consistently?
- Are trigger handlers, services, and flows referenced correctly?
- Do field types and relationships match across sections?

---

## SECTIONS TO VALIDATE


================================================================================
SECTION 12: Solution Overview
================================================================================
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





================================================================================
SECTION 13: High-Level Architecture
================================================================================
# High-Level Architecture

Based on the requirements (HZCC-238: Round Behaviour and Execution) and the **existing implementation** from HZCC-25 (Care Program Execution and Enrolments), here is the high-level architecture that **extends** the current solution:

```mermaid
%%{init: {'theme': 'base', 'themeVariables': { 'primaryColor': '#1589ee', 'primaryTextColor': '#fff', 'primaryBorderColor': '#0070d2', 'lineColor': '#5867e8', 'secondaryColor': '#f4f6f9', 'tertiaryColor': '#fff'}}}%%
flowchart TB
    subgraph UI["👤 User Interface Layer"]
        direction LR
        RV["Round View<br/>(FlexiPage - HZCC-577)"]
        FC["Force Close Action<br/>(LWC - HZCC-366)"]
        RO["Reopen Round Action<br/>(LWC - HZCC-367)"]
        PS["Program Setup<br/>(Extension Period - HZCC-707)"]
        SC["Scheduler Configuration<br/>(Existing)"]
        TT["Time Travel Testing<br/>(Non-Prod - HZCC-600)"]
    end

    subgraph TRIGGERS["🔄 Round Lifecycle Triggers"]
        direction TB
        subgraph EXISTING_TRIGGERS["Existing (HZCC-25)"]
            AE["Automatic Enrollment<br/>Batch Job"]
            ME["Manual Enrollment<br/>Screen Flow"]
        end
        subgraph NEW_TRIGGERS["NEW: Round Behavior"]
            ARC["Automated Round Closure<br/>Scheduled Batch (HZCC-271)"]
            FCT["Force Close Trigger<br/>(HZCC-366)"]
            ROT["Reopen Round Trigger<br/>(HZCC-367)"]
        end
    end

    subgraph SERVICES["⚙️ Service Layer"]
        direction TB
        subgraph EXISTING_SERVICES["Existing Services"]
            ES["EnrolmentService<br/>(Subflow)"]
            CPE_TH["CareProgramEnrollee<br/>TriggerHandler"]
            RMS["RoundManagement<br/>Service"]
        end
        subgraph NEW_SERVICES["NEW: Round Lifecycle Services"]
            RCS["RoundClosureService<br/>(HZCC-271, HZCC-396)"]
            RRS["RoundReopenService<br/>(HZCC-367)"]
            PRED["PredictedEndDateService<br/>(HZCC-786)"]
            RCB["RoundClosureBehavior<br/>Automation (HZCC-396)"]
        end
        CASE_TH["Case TriggerHandler<br/>(Extended)"]
    end

    subgraph RULES["📋 Rules Engine"]
        direction TB
        subgraph EXISTING_RULES["Existing Decision Tables"]
            EL_DT["Eligibility<br/>Decision Table"]
            DUR_DT["Round Duration<br/>Decision Table"]
        end
        subgraph NEW_RULES["NEW: Close Reason Rules"]
            CR_VS["Close Reason<br/>Value Set (HZCC-629)"]
            EXT_CFG["Extension Period<br/>Config (HZCC-707)"]
        end
    end

    subgraph DATA["💾 Data Model Layer"]
        direction TB
        CP[("CareProgram<br/>(Extended)")]
        CPE[("CareProgramEnrollee")]
        ROUND[("Case/Round<br/>(Extended)")]
        AP[("ActionPlan")]
        APT[("ActionPlanTemplate")]
        AUDIT[("Round Audit Log<br/>(NEW)")]
    end

    subgraph BATCH["🔁 Batch Processing"]
        direction LR
        BJF["Batch Job Framework<br/>(Existing)"]
        ARCB["AutomatedRoundClosure<br/>Batch (HZCC-271)"]
        RETRY["Retry Handler<br/>(Transient Errors)"]
    end

    subgraph SECURITY["🔒 Security Layer"]
        direction LR
        PSG["Permission Set Groups<br/>(Per Persona)"]
        SHR["Sharing Rules<br/>(Record Access)"]
        FLS["Field-Level Security"]
    end

    %% UI to Triggers
    FC --> FCT
    RO --> ROT
    SC --> ARC
    TT -.->|Non-Prod Only| ARC

    %% Existing Enrollment Flow (preserved)
    AE --> ES
    ME --> ES
    ES --> CPE_TH
    CPE_TH --> RMS
    RMS --> ROUND

    %% NEW: Round Closure Flow
    ARC --> ARCB
    ARCB --> BJF
    ARCB --> RCS
    RCS --> PRED
    RCS --> RCB
    PRED --> DUR_DT
    PRED --> EXT_CFG
    RCB -->|"End Pathways,<br/>End Alerts,<br/>Flag for Waitlist"| ROUND

    %% Force Close Flow
    FCT --> RCS
    RCS --> CR_VS
    RCS --> CASE_TH
    CASE_TH --> AUDIT

    %% Reopen Flow
    ROT --> RRS
    RRS -->|Cancel Waitlist| ROUND
    RRS -->|Extend End Date| PRED
    RRS --> CASE_TH

    %% Data Relationships
    CP --> CPE
    CPE --> ROUND
    ROUND --> AP
    APT --> AP
    ROUND --> AUDIT

    %% Error Handling
    RCS -.->|Error| RETRY
    RETRY -.->|Max 3 Retries| AUDIT

    %% Security
    SECURITY -.-> UI
    SECURITY -.-> SERVICES

    %% Styling
    classDef existing fill:#e8f5e9,stroke:#2e7d32,stroke-width:2px
    classDef new fill:#e3f2fd,stroke:#1565c0,stroke-width:2px
    classDef trigger fill:#fff3e0,stroke:#ef6c00,stroke-width:2px
    classDef data fill:#f3e5f5,stroke:#7b1fa2,stroke-width:2px
    classDef security fill:#ffebee,stroke:#c62828,stroke-width:2px

    class AE,ME,ES,CPE_TH,RMS,EL_DT,DUR_DT,BJF existing
    class ARC,FCT,ROT,RCS,RRS,PRED,RCB,CR_VS,EXT_CFG,ARCB,RETRY,AUDIT,TT new
    class TRIGGERS trigger
    class CP,CPE,ROUND,AP,APT data
    class PSG,SHR,FLS security
```

---

## Architecture Component Summary

### NEW Components (HZCC-238 Scope)

| Component | Type | Purpose | Extends |
|-----------|------|---------|---------|
| **AutomatedRoundClosureBatch** | Apex Batch | Scheduled job to check & close rounds at Predicted End Date (HZCC-271) | Batch Framework |
| **RoundClosureService** | Apex Class | Orchestrates closure logic, validates close reasons, triggers behavior automation | RoundManagementService |
| **RoundReopenService** | Apex Class | Handles reopen logic, cancels Waitlist rounds, extends Predicted End Date (HZCC-367) | NEW |
| **PredictedEndDateService** | Apex Class | Calculates/recalculates Predicted Round End Date using Duration Rules + Extension Period (HZCC-786) | Extends existing Duration Flow |
| **RoundClosureBehaviorAutomation** | Flow/Apex | Triggers end-of-round actions: end pathways, end alerts, flag for waitlist (HZCC-396) | NEW |
| **Close Reason Value Set** | Custom Metadata | Managed list of close reasons, deployed via CICD (HZCC-629) | NEW |
| **Extension Period Config** | CareProgram Field | "Round End Date Extension Period" in days (HZCC-707) | CareProgram Object |
| **Round Audit Log** | Custom Object/Field History | Captures all round lifecycle events with UserID, timestamp, reason | NEW |
| **Time Travel Testing** | Apex Utility | Simulates future date execution in non-prod environments (HZCC-600) | NEW |

### EXISTING Components (Preserved from HZCC-25)

| Component | Status | Notes |
|-----------|--------|-------|
| EnrolmentService Subflow | ✅ Unchanged | Creates CareProgramEnrollee → triggers Round creation |
| CareProgramEnrollee TriggerHandler | ✅ Extended | Now also invokes RoundClosureService on status changes |
| RoundManagementService | ✅ Extended | Additional methods for closure/reopen |
| Eligibility Decision Table | ✅ Unchanged | Still used for enrollment eligibility |
| Round Duration Decision Table | ✅ Extended | Now also referenced by PredictedEndDateService |
| Batch Job Framework | ✅ Leveraged | AutomatedRoundClosureBatch inherits from BatchJobBase |

---

## Key Integration Points

1. **Round Creation** → Triggers `PredictedEndDateService` to calculate initial Predicted Round End Date (HZCC-786)
2. **Automated Closure Batch** → Runs on schedule, queries rounds where `PredictedEndDate <= TODAY`, invokes `RoundClosureService`
3. **Force Close Action** → UI action invokes `RoundClosureService` with mandatory Close Reason from Value Set
4. **Reopen Action** → UI action invokes `RoundReopenService`, which cancels any Waitlist round and extends Predicted End Date by configured Extension Period
5. **Closure Behavior** → After any round closure, `RoundClosureBehaviorAutomation` executes: ends pathways, ends round-specific alerts, flags participant for next round/waitlist




---

## OUTPUT FORMAT

Provide your validation report in the following format:

### COHERENCE SCORE: [1-10]/10

### SUMMARY
[2-3 sentence overall assessment]

### ✅ STRENGTHS
[What's working well across sections]

### ⚠️ INCONSISTENCIES FOUND
[List each inconsistency with specific section references]

Format each inconsistency as:
- **Issue**: [Description]
  - **Found in**: Section X (line/paragraph reference)
  - **Conflicts with**: Section Y (line/paragraph reference)
  - **Recommendation**: [How to fix]

### 🔗 MISSING CROSS-REFERENCES
[Any sections that should reference each other but don't]

### 📋 REQUIREMENTS COVERAGE
[Quick check: Are all requirements from Overview addressed?]

### 🔧 RECOMMENDED FIXES
[Prioritized list of fixes, most important first]

---

NOW PERFORM THE COHERENCE VALIDATION: