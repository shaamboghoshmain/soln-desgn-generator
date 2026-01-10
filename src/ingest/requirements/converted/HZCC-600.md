# HZCC-600: Time Travel for Testing Round Automation

| Field | Value |
|-------|-------|
| **Type** | Story |
| **Priority** | Medium |
| **Status** | To Do |
| **Parent** | HZCC-238 |
| **Epic** | [BUILD] (WIP) Round behaviour and execution |
| **Labels** | Horizon_Delivery, Horizon_PI3 |

## User Story

As a **tester** using Contact Centre Operator, Organisation Administrator, Follow Up Officer, or TH Administrator, (Clinician, Non-clinical user in future)
 I want to **simulate the execution of Rounds at a future time** 
 So that **I can test Round behaviour effectively without waiting long periods for the next Round action to execute.**

## Acceptance Criteria

- **Simulate Round execution in non-production environment**
 **Given** I am in a non-production environment
 **When** I select the option to simulate a Round execution
 **And** I specify a future time for the execution
 **Then** the Round should execute as if it were happening at that specified future time 
- **Prevent simulation in production environment**
 **Given** I attempt to simulate a Round execution in a production environment
 **When** I select the option to simulate the execution
 **Then** I should receive an error message indicating that this functionality is not available in production environments 
- **Validate simulation results**
 **Given** I have successfully simulated a Round execution
 **When** I review the results of the simulation
 **Then** the results should reflect the expected outcomes as if the Round had executed at the specified future time

