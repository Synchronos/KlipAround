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
  Merge to main and deployment remain blocked. The later
  [distribution validation decision](0022-develop-zstandard-on-feature-branch.md#subsequent-distribution-validation-decision-2026-12-22)
  accepts the offline evidence and moves Gallery installation validation to
  the post-deployment gate.

## Confirmation

Branch tests cover codec rejection, simulated transfers, package creation,
and offline bootstrap behavior. They do not prove native clipboard or RDP
behavior, every loading conflict, or a whole-process memory bound; no such
memory bound is claimed under revised REQ-005. See the
[compression plan](../implementation-plans/compression/plan.md) for the
recorded commands, results, and remaining gaps. A production decision must be
recorded separately after the outstanding evaluation.

### Subsequent partial production approval (2026-12-18)

The operator approved the bounded-decoder controls and the tested raw fallback
and 1.0.4 interoperability behavior for Windows PowerShell 5.1 and PowerShell
7.7 on Windows and Linux. The approval is limited to the recorded evidence:
the implementation enforces the documented input, output, frame, dictionary,
and window checks, but does not claim a total decoder-allocation or
process-memory bound. The selected compression level is not established as
the fastest or best general choice; compressing only when the complete
serialized block is smaller is the approved selection policy.

The runtime-specific codec assets and notices are approved for the tested
package and offline-bootstrap paths. This does not approve the online
installation path or Windows package-manager behavior. A Linux PowerShell
7.5.0 container run can add evidence for that exact Linux configuration, but
does not promote 7.5 or establish Windows support. T017 and the overall T019
production decision remain open; this addendum is not release or publishing
authorization.

**Subsequent support update:** The operator later designated PowerShell 7.5
supported on Linux and best effort on Windows after comprehensive Linux
validation. See [ADR 0011](0011-validate-supported-platforms-in-ci.md#subsequent-linux-75-support-update-2026-12-19-utc)
and the [compatibility record](../compatibility.md). This does not extend
the partial production approval recorded above.

The later sequential validation also promoted PowerShell 7.1 through 7.4
on Linux, retaining Windows best effort. ADR 0011 and the compatibility record
contain that subsequent decision; it does not broaden this production approval.
