---
status: accepted
date: 2026-12-11
---

# Develop Zstandard on the compression branch

## Context and Problem Statement

[ADR 0021](0021-evaluate-compression-algorithms.md) permits Zstandard
evaluation but requires a production decision and design approval before
implementation. The operator accepted the current evaluation limitations,
deferred further T017 and T019 evaluation to pre-deployment, and authorized
code changes on the compression branch. The operator considers that branch
non-production until it is merged to main.

## Decision Outcome

Permit Zstandard implementation work on the compression feature branch
before the outstanding production decision and evaluation are complete.
This changes ADR 0021's implementation timing, not its production safety,
compatibility, distribution, or approval requirements. `ZstdSharp.Port`
0.9.1 remains the evaluation target; this decision does not approve shipping
the dependency, select a wire format, or establish that the remaining
resource bounds have been proven.

Before merge to main or deployment, complete the deferred evaluations,
resolve the documented gaps and obtain the explicit production decision and
design approval in the [compression plan](../implementation-plans/compression/plan.md).
Do not treat skipped or deferred checks as passed. If an outstanding
requirement cannot be met, obtain an explicit decision before proceeding.

### Consequences

* Development can proceed while preserving a separate production gate.
* Branch code may be incomplete and must not be represented as deployment-ready.
* Additional runtime, loading, security, and resource evidence remains needed.

### Subsequent distribution validation decision (2026-12-22)

The operator accepted the recorded offline validation for the pre-deployment
distribution evaluation. Validation of the actual PowerShell Gallery
installation is a required post-deployment gate, tracked as T022 in the
[compression plan](../implementation-plans/compression/plan.md). It is not
passing evidence until performed. The production design decision and other
pre-deployment gates remain in force; this does not authorize publication.
