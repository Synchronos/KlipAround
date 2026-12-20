---
status: accepted
date: 2026-12-20
---

# Support PowerShell 7.6 on Windows

## Context and Problem Statement

PowerShell 7.6 on Windows was classified as best effort in the earlier
support decisions recorded in [ADR 0011](0011-validate-supported-platforms-in-ci.md).
PowerShell 7.6.11 subsequently passed the Sandbox suite, guest-local transfers,
and host-to-Sandbox RDP transfers described in the
[compatibility record](../compatibility.md).

## Decision Outcome

The operator designates PowerShell 7.6 on Windows as supported. This
supersedes the earlier Windows 7.6 best-effort classification without changing
ADR 0011's CI decision or the support status of other runtimes.

The Sandbox suite passed 261 tests with 20 skipped. Two guest-local transfers
and four host-to-Sandbox RDP transfers passed in raw and compressed modes.
These results cover the recorded configurations, not every Windows desktop or
RDP product. The strict 1.0.4 interoperability runner was not used.

### Consequences

* The supported Windows matrix now includes Windows PowerShell 5.1 and
  PowerShell 7.6 and 7.7. CI still uses the hosted runner's PowerShell and
  does not pin a 7.6 job.
* This support decision does not extend the earlier partial compression
  production approvals. Distribution and loading evaluation, final validation,
  and the overall production decision remain open under T017, T015, and T019
  in the [compression plan](../implementation-plans/compression/plan.md).
