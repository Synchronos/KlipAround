---
status: proposed
date: 2026-12-16
---

# Record the provisional compression branch architecture

## Context and Problem Statement

[ADR 0022](0022-develop-zstandard-on-feature-branch.md) permits
non-production implementation while the production decision is deferred.
[ADR 0023](0023-provisional-zstandard-wire-contract.md) records the branch
wire contract. The branch now implements the codec and distribution approach;
this record describes that implementation for review, not a production
decision.

## Decision Drivers

* Preserve the existing raw path when compression is not negotiated or a
  compressed block is not smaller.
* Verify original bytes before promoting a received file.
* Support the branch's tested runtimes and offline installation without
  fetching codec files during installation.
* Keep unresolved dependency and resource risks visible before production.

## Decision Outcome

The current branch architecture is proposed for further production review:

* Sender and receiver negotiate the branch-only `zstd` contract. The sender
  compares complete serialized block representations and caches the chosen
  form for retries. The protocol helpers retain the existing raw path.
* The private compression component calls the managed `ZstdSharp.Compressor`
  and `ZstdSharp.Decompressor` APIs from bundled ZstdSharp.Port 0.9.1 assets.
  The receiver checks the encoded and decoded sizes, frame structure and
  window, original-byte checksum, and whole-file SHA-256.
* Runtime-specific codec assemblies and notices are included in branch
  package and offline-bootstrap payloads. The loader selects an asset for the
  runtime and rejects certain already-loaded assembly conflicts.

These are observations of the implementation, not evidence that the operator
approved each design choice for production. The historical rationale for each
implementation choice is not fully established. This proposal does not
supersede the rejected GZip decision or grant production approval.

### Consequences

* A session can carry compressed and raw blocks; a peer with no selection uses
  raw blocks. Simulated tests exercised a verified 1.0.4 peer in both
  directions, with and without authentication.
* The managed decoder API does not expose an enforced total allocation budget.
  The branch applies per-block and frame limits but does not claim a hard
  bound on all decoder or process memory. Clipboard ingestion and transfer
  buffering are distinct from those limits; document them as residual risks
  under revised REQ-005.
* T017 remains open for dependency, online/offline distribution, and
  assembly-loading evaluation. T019 owns documenting the available resource
  controls and residual risks and recording the explicit production decision.
  Merge to main and deployment remain blocked.

## Confirmation

Branch tests cover codec rejection, simulated transfers, package creation,
and offline bootstrap behavior. They do not prove native clipboard or RDP
behavior, every loading conflict, or a whole-process memory bound; no such
memory bound is claimed under revised REQ-005. See the
[compression plan](../implementation-plans/compression/plan.md) for the
recorded commands, results, and remaining gaps. A production decision must be
recorded separately after the outstanding evaluation.
