---
status: accepted
date: 2026-12-09
---

# Evaluate compression algorithms

## Context and Problem Statement

The [GZip proposal](0018-negotiate-optional-per-block-gzip-compression.md) was
rejected after built-in decoding failed to establish the required strict
single-member validation across the supported Windows runtime families. The
goal of reducing clipboard payload size remains, but an algorithm and its
implementation must be evaluated without weakening validation, interoperability,
or resource limits.

## Decision Drivers

* Support Windows PowerShell 5.1 and PowerShell 7 on Windows and Linux.
* Reject invalid, incomplete, extra, and oversized input with bounded resource use.
* Preserve original-byte integrity and raw fallback for existing peers.
* Compare serialized size and transfer costs without assuming a speedup.
* Account for dependency provenance, security, maintenance, and packaging.

## Considered Options

* Retain raw blocks only.
* Use built-in GZip with additional validation.
* Evaluate Zstandard using a NuGet library.
* Evaluate LZ4 using a NuGet library.
* Evaluate Brotli using a NuGet library.

## Decision Outcome

Chosen option: **Evaluate Zstandard further**. It is the approved candidate
for further testing, not an approved production algorithm, dependency, API,
or wire format. The GZip approach in ADR 0018 is rejected; the evidence does
not prove that all possible GZip validators are impossible.

Initial isolated probes of `ZstdSharp.Port` 0.9.1 passed the exercised
round-trip, malformed-input, trailing/concatenated-frame, checksum and output
limit cases on Windows PowerShell 5.1 and PowerShell 7 on Windows and Linux.
The probe combined library calls with explicit single-frame checks; the
results do not establish that the library alone enforces the full contract.
Zstandard also produced much smaller serialized representations than LZ4 on
the highly repetitive sample. These limited tests justify further evaluation,
not a general performance or security claim.

LZ4 also passed the exercised cases with a test-only frame-boundary parser.
Brotli passed them on Windows, but its tested `Brotli.NET` 2.1.1 package
failed to load on the tested Linux runtime without a process-local diagnostic
workaround. Its older bundled native library also merits maintenance and
security review. Raw-only operation remains the current behavior.

The NuGet packages used in the comparison passed repository-signature
verification and no matching known advisories were found for the resolved
package versions. These checks do not prove safety or publisher identity.
The Windows PowerShell 5.1 probe needed a test-only assembly resolver, and
the combined test project had an unresolved assembly-version build warning.
Neither establishes a production deployment strategy.

The earlier plan's GZip and no-new-dependency assumptions are no longer an
approved implementation path. This decision permits evaluation of a NuGet
dependency; it does not authorize shipping one. Any production selection
requires a revised plan and explicit approval after the outstanding gates.
See the [plan's evidence and open items](../implementation-plans/compression/plan.md#decisions-deviations-and-open-items).

### Consequences

* Good, because further work focuses on a candidate that passed the initial
  cases across the tested runtime matrix.
* Bad, because packaging and maintaining a dependency may add complexity,
  including offline installation and PowerShell 5.1 assembly loading.
* Bad, because successful probes do not establish hostile-input memory bounds,
  interoperability, or real transport performance.

### Confirmation

Before any production selection, demonstrate strict complete single-frame
decoding and input, output, and frame-window limits for hostile headers on
the supported runtimes. Validate actual packaging, dependency loading,
integrity checks, and raw interoperability; compare matched serialized sizes
and simulated end-to-end transfers. Record failures, skips, dependency
security and maintenance review, and remaining gaps. Native clipboard or RDP
measurements require separate explicit approval and isolation. Update the
plan and protocol design and obtain approval before implementation.

### Confirmation scope update (2026-12-18)

The approved REQ-005 revision supersedes the earlier requirement to prove a
complete bound on all decoder-internal allocations. Production evidence must
show the receiver-enforced compressed-input, decompressed-output, bounded
destination, frame, dictionary, and window controls; document the selected
decoder version, any library-supported resource controls, and residual risks.
Do not claim a hard limit on total process memory or unrelated clipboard and
transfer buffers. The remaining production gates for dependency, packaging,
loading, integrity, compatibility, and performance evidence still apply.

### Subsequent partial production approval (2026-12-18)

The operator approved Zstandard and ZstdSharp.Port 0.9.1 as the selected
production candidate for the tested support matrix: Windows PowerShell 5.1
and PowerShell 7.7 on Windows and Linux. This supersedes the earlier
"further evaluation only" status for algorithm and dependency selection; it
does not authorize publishing or release. T017's Windows package-manager and
online installation checks remain open, as do the overall T019 decision and
final validation. PowerShell 7.5.0 Linux container results remain
best-effort evidence and do not promote other PowerShell 7 families.
The later [distribution validation decision](0022-develop-zstandard-on-feature-branch.md#subsequent-distribution-validation-decision-2026-12-22)
moves Gallery installation validation to the post-deployment gate.

**Subsequent support update:** The operator later designated PowerShell 7.5
supported on Linux and best effort on Windows after comprehensive Linux
validation. See [ADR 0011](0011-validate-supported-platforms-in-ci.md#subsequent-linux-75-support-update-2026-12-19-utc)
and the [compatibility record](../compatibility.md). This does not extend
the partial production approval recorded above.

The later sequential validation also promoted PowerShell 7.1 through 7.4
on Linux, retaining Windows best effort. ADR 0011 and the compatibility record
contain that subsequent decision; it does not broaden this production approval.
