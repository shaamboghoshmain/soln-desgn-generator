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

