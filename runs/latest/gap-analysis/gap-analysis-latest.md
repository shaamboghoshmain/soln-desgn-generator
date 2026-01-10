# Gap Analysis & Questions for HZCC-238

## Overview

This gap analysis reviews all requirements from the HZCC-238 epic against:
- Existing implementation (metadata, old solution)
- Security architecture constraints
- Best practices framework

---

## User Stories Analyzed

| Story | Title |
|-------|-------|
| HZCC-271 | Automated Round Closure |
| HZCC-271 | Automated Round Closure |
| HZCC-366 | Force Close Round |
| HZCC-367 | Reopen Most Recently Closed Round |
| HZCC-396 | Round Closure Behaviour Automation |
| HZCC-577 | Participant Round/Case View |
| HZCC-600 | Time Travel for Testing Round Automation |
| HZCC-603 | Round rule changes apply only at next execution |
| HZCC-629 | Round Close Reason List Maintenance |
| HZCC-707 | Add Round End Date Extension Period to Program Setup |
| HZCC-783 | Create a Round after a Participant is Enrolled in a Program |
| HZCC-786 | Calculate Predicted Round End Date when Round is Opened |

---

## Identified Gaps

### 🟡 Medium Priority Gaps

- **HZCC-271** [Integration]: Story mentions API/integration but no existing callout components found
- **HZCC-271** [Audit & Logging]: Story requires audit trail - confirm logging strategy (Field History vs Custom Object vs Nebula Logger)
- **HZCC-271** [Integration]: Story mentions API/integration but no existing callout components found
- **HZCC-271** [Audit & Logging]: Story requires audit trail - confirm logging strategy (Field History vs Custom Object vs Nebula Logger)
- **HZCC-366** [Audit & Logging]: Story requires audit trail - confirm logging strategy (Field History vs Custom Object vs Nebula Logger)
- **HZCC-367** [Audit & Logging]: Story requires audit trail - confirm logging strategy (Field History vs Custom Object vs Nebula Logger)
- **HZCC-577** [User Interface]: Story requires UI components - confirm LWC implementation approach
- **HZCC-577** [Audit & Logging]: Story requires audit trail - confirm logging strategy (Field History vs Custom Object vs Nebula Logger)
- **HZCC-629** [Audit & Logging]: Story requires audit trail - confirm logging strategy (Field History vs Custom Object vs Nebula Logger)
- **HZCC-707** [Audit & Logging]: Story requires audit trail - confirm logging strategy (Field History vs Custom Object vs Nebula Logger)
- **HZCC-783** [Audit & Logging]: Story requires audit trail - confirm logging strategy (Field History vs Custom Object vs Nebula Logger)
- **HZCC-786** [Audit & Logging]: Story requires audit trail - confirm logging strategy (Field History vs Custom Object vs Nebula Logger)

### 🟢 Low Priority / Considerations

- **HZCC-366** [Validation]: Story mentions validation rules - document field-level and record-level validations
- **HZCC-367** [Validation]: Story mentions validation rules - document field-level and record-level validations
- **HZCC-707** [Validation]: Story mentions validation rules - document field-level and record-level validations

---

## Questions by User Story

### HZCC-271: Automated Round Closure

**Questions to Clarify:**

1. What new fields or objects are required? Are there any field dependencies?
2. What error scenarios should be handled? What are the error messages?
3. What are the edge cases for Automated Round Closure?
4. What is the expected data volume? Are there performance requirements?
5. Which user personas can perform this action? Are there different behaviors per role?
6. What triggers this automation? What is the expected schedule/frequency?
7. What external systems are involved? Are there existing Named Credentials?
8. What is the authentication method? What are the API rate limits?
9. What fields need history tracking? Is there a compliance requirement?
10. Should we use Nebula Logger, Field History, or Custom Audit Object?

### HZCC-271: Automated Round Closure

**Questions to Clarify:**

1. What new fields or objects are required? Are there any field dependencies?
2. What error scenarios should be handled? What are the error messages?
3. What are the edge cases for Automated Round Closure?
4. What is the expected data volume? Are there performance requirements?
5. Which user personas can perform this action? Are there different behaviors per role?
6. What triggers this automation? What is the expected schedule/frequency?
7. What external systems are involved? Are there existing Named Credentials?
8. What is the authentication method? What are the API rate limits?
9. What fields need history tracking? Is there a compliance requirement?
10. Should we use Nebula Logger, Field History, or Custom Audit Object?

### HZCC-366: Force Close Round

**Questions to Clarify:**

1. What new fields or objects are required? Are there any field dependencies?
2. What error scenarios should be handled? What are the error messages?
3. What are the edge cases for Force Close Round?
4. Which user personas can perform this action? Are there different behaviors per role?
5. What fields need history tracking? Is there a compliance requirement?
6. Should we use Nebula Logger, Field History, or Custom Audit Object?

### HZCC-367: Reopen Most Recently Closed Round

**Questions to Clarify:**

1. What error scenarios should be handled? What are the error messages?
2. What are the edge cases for Reopen Most Recently Closed Round?
3. Which user personas can perform this action? Are there different behaviors per role?
4. What fields need history tracking? Is there a compliance requirement?
5. Should we use Nebula Logger, Field History, or Custom Audit Object?

### HZCC-396: Round Closure Behaviour Automation

**Questions to Clarify:**

1. What happens when an error occurs? How should failures be communicated to users?
2. What are the edge cases for Round Closure Behaviour Automation?
3. What triggers this automation? What is the expected schedule/frequency?

### HZCC-577: Participant Round/Case View

**Questions to Clarify:**

1. What new fields or objects are required? Are there any field dependencies?
2. What error scenarios should be handled? What are the error messages?
3. What are the edge cases for Participant Round/Case View?
4. Which user personas can perform this action? Are there different behaviors per role?
5. Is there a wireframe/mockup for the UI? What is the expected UX flow?
6. Should this be a Quick Action, FlexiPage component, or standalone page?
7. What fields need history tracking? Is there a compliance requirement?
8. Should we use Nebula Logger, Field History, or Custom Audit Object?

### HZCC-600: Time Travel for Testing Round Automation

**Questions to Clarify:**

1. What error scenarios should be handled? What are the error messages?
2. What are the edge cases for Time Travel for Testing Round Automation?

### HZCC-603: Round rule changes apply only at next execution

**Questions to Clarify:**

1. What happens when an error occurs? How should failures be communicated to users?
2. What are the edge cases for Round rule changes apply only at next execution?
3. Which user personas can perform this action? Are there different behaviors per role?
4. What triggers this automation? What is the expected schedule/frequency?

### HZCC-629: Round Close Reason List Maintenance

**Questions to Clarify:**

1. What new fields or objects are required? Are there any field dependencies?
2. What error scenarios should be handled? What are the error messages?
3. What are the edge cases for Round Close Reason List Maintenance?
4. Which user personas can perform this action? Are there different behaviors per role?
5. What fields need history tracking? Is there a compliance requirement?
6. Should we use Nebula Logger, Field History, or Custom Audit Object?

### HZCC-707: Add Round End Date Extension Period to Program Setup

**Questions to Clarify:**

1. What new fields or objects are required? Are there any field dependencies?
2. What error scenarios should be handled? What are the error messages?
3. What are the edge cases for Add Round End Date Extension Period to Program Setup?
4. Which user personas can perform this action? Are there different behaviors per role?
5. What fields need history tracking? Is there a compliance requirement?
6. Should we use Nebula Logger, Field History, or Custom Audit Object?

### HZCC-783: Create a Round after a Participant is Enrolled in a Program

**Questions to Clarify:**

1. What new fields or objects are required? Are there any field dependencies?
2. What happens when an error occurs? How should failures be communicated to users?
3. What are the edge cases for Create a Round after a Participant is Enrolled in a Program?
4. What fields need history tracking? Is there a compliance requirement?
5. Should we use Nebula Logger, Field History, or Custom Audit Object?

### HZCC-786: Calculate Predicted Round End Date when Round is Opened

**Questions to Clarify:**

1. What new fields or objects are required? Are there any field dependencies?
2. What error scenarios should be handled? What are the error messages?
3. What are the edge cases for Calculate Predicted Round End Date when Round is Opened?
4. Which user personas can perform this action? Are there different behaviors per role?
5. What fields need history tracking? Is there a compliance requirement?
6. Should we use Nebula Logger, Field History, or Custom Audit Object?

---

## Existing Components Reference

The following components already exist and may be relevant:

**Referenced:** TriggerHandler, EligibilityExecutionBatch, CaseTriggerHandler, RoundManagementService

---

## Security Constraints (from Security Architecture)

- must have one Prof i le .
- mandatory for all ob j ects w i th tenant-spec i f i c records and should be populated on record creat i on Sq3 : HZBF-34 Bu i ld Adm i n Console Structure : Solut i on Des i gn Do cument

Note : TenantId table i s expected to be heav i ly skewed .
- MUST i nclude pre-author i sed external apps Perm i ss i ons Sets should al i gn w i th POLP Grant access to requ i red f i elds only If the Integrat i on User needs to have Read access to absolutely all records for that ob j ect : V i ew All Do not use Mod i fy All unless the Integrat i on User also needs Delete access for that ob j ects Only grant access to System Perm i ss i ons as requ i red - See Record Access Shar i ng Rules should be ded i cated to Integrat i on to allow for flex i b i l i ty and future proof Use Cr i ter i a Based Shar i ng Rules to grant Ed i t Access to all records V i ew Access to a subset of records Deta i ls CBS Name : Integ <FeatureAccess> API Name : Integ<FeatureAccess> Ownersh i p Integrat i on Users should not own any Records - See External Apps One External App per System Key Perm i ss i ons to Watch for l i st Secur i ty Model > Ownersh i p strategy i s st i ll requ i red even w i th External Apps to prevent remote connected apps to be deployed .

---

## Best Practices Reminders

- should adhere to the shar i ng rules of the user execut i ng the code .
- recommends us i ng WITH USER_MODE i nstead of WITH SECURITY- ENFORCED for database operat i ons due to the follow i ng advantages : 1 .
- should be executed i n user mode .
- should use i nstead the keywords WITH SYSTEM_MODE ( i nstead of WITH USER_MODE ) i n SOQL and as system ( i nstead of as user ) You w i ll need always use one of the 2 keywords (system or user) .
- should be executed i n user mode us i ng the AccessLevel.
- should adhere to these rules to ensure that only author i zed users can access data .
- should be used spar i ngly .
- should ensure that they have the appropr i ate perm i ss i ons to perform CRUD operat i ons on ob j ects and f i elds .
- always check for the necessary CRUD perm i ss i ons before perform i ng DML operat i ons .
- always use parameter i zed quer i es w i th placeholders .

---

## Instructions for LLM

Based on the gaps and questions above, please:

1. Review each user story's questions and provide answers where possible based on the context
2. Highlight any CRITICAL gaps that would block solution design
3. Suggest clarification questions to ask the BA/PO
4. Recommend any additional technical considerations
5. Identify any dependencies between stories that affect implementation order

Output a structured response with:
- Answers to questions (where inferable from context)
- Remaining open questions (need BA/PO input)
- Recommended implementation sequence
- Risk assessment
