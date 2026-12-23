---
status: accepted
date: 2026-12-22
---

# Approve the compression design for beta

## Context and Problem Statement

The [compression plan](../implementation-plans/compression/plan.md) records
the codec, protocol, compatibility, distribution evidence, and limitations.
Earlier decisions approved branch development and parts of the design, but
not the complete feature. The operator has authorized a beta release, not a
general production release.

## Decision Outcome

Approve the implemented design for the `1.0.5-beta` prerelease, subject to
the remaining release checks. This is a beta decision, not approval of a
stable production release or permission to publish without the separate
authorization required by the [release checklist](../releasing.md).

* Use Zstandard with the bundled, pinned ZstdSharp.Port 0.9.1 runtime assets
  and their notices. The package and offline bootstrap carry these assets;
  supported runtime selection and raw-only PowerShell 7.0 behavior are
  described in the plan.
* Negotiate the optional `zstd` wire format; otherwise use the existing raw
  format. Independently select a compressed block only when its complete
  serialized representation is smaller. Retain level 3 without claiming it
  is optimal. Simulated 1.0.4 interoperability covers both directions, with
  and without authentication, on the recorded runtimes.
* Use the managed byte-array codec API with bounded compressed input and
  declared output, a bounded destination, a maximum 1 MiB frame window, and
  checks for a single valid frame, unsupported dictionaries, lengths, and
  original-byte integrity. These controls do not establish a bound on all
  decoder allocations, process memory, clipboard ingestion, or transfer
  buffering.
* Keep in-process loading and explicit errors for detected assembly conflicts.
  The observed tests do not establish safety for arbitrary load orders or
  concurrent loads. A fresh process or a raw-only session is the documented
  workaround for a detected conflict.

The operator accepted the recorded offline distribution evidence for the
pre-deployment evaluation. Gallery installation remains untested and must be
verified after publication under T022. T015 remains the release-quality
validation gate; its skipped or unavailable applicable checks are not passes.
The beta decision does not waive it or the release checklist. Stable
production approval remains a separate decision.

### Consequences

The selected dependency's signature, advisory, maintenance, and notice checks
are point-in-time evidence, not proof of safety or future maintenance. Native
clipboard and RDP results apply only to the configurations actually tested;
they are not a general compatibility or performance guarantee. The recorded
benchmark samples do not establish a general speed improvement.

## Confirmation

Use the evidence and commands in the
[compression plan](../implementation-plans/compression/plan.md), including
the outstanding T015 and T022 gates. This decision supersedes the
branch-only limitation of [ADR 0024](0024-provisional-compression-architecture.md)
for the beta scope; it preserves that record as history.
