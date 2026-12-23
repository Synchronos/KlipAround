# Implementation Plan: Opportunistic Clipboard Compression

## Purpose

**Status:** PowerShell 7.1 through 7.7 are supported on Windows and Linux.
PowerShell 7.0 on .NET Core 3.1 supports raw-only transfers; the module warns
and automatically negotiates raw blocks because Zstandard compression is
unavailable there. Other PowerShell 7 families are best effort.
The operator authorized the compression design for beta under
[ADR 0026](../../decisions/0026-approve-compression-for-beta.md). Stable
production approval remains separate. T017 is complete on the revised
offline-validation basis; T015 is complete within the evidence limits below.
Gallery installation remains untested and is a required post-deployment gate
under T022.
ADR 0018's GZip
proposal is rejected.
[ADR 0021](../../decisions/0021-evaluate-compression-algorithms.md) records
the Zstandard selection and its later partial production approval.
[ADR 0022](../../decisions/0022-develop-zstandard-on-feature-branch.md)
permitted branch implementation before its decision gate. The beta decision
does not authorize publishing or waive the remaining release checks.

The branch implements negotiated, independent Zstandard-compressed blocks
with raw fallback. The wire contract and bounded-decoder controls have
approval for beta on the documented runtime matrix; the complete feature and
its distribution are not approved for stable production.

## Scope

**In scope:** Candidate feasibility, dependency and packaging evaluation, a
production decision, and provisional branch implementation: negotiation,
per-block codec and transfer integration, overrides on all three public
commands, tests, benchmark comparisons, and related docs. Likely implementation
files are `Private/KlipAroundProtocol.ps1`, the sender, receiver, and benchmark
scripts in `Public`, and `Tests/KlipAround.Tests.ps1`.

**Out of scope:** Authentication policy changes, encryption, persistent resume,
replacement of protocol v2, and unrelated compression codecs.

**Constraints and references:** Preserve the 1.0.4 raw wire path, half-duplex
sequencing, existing authentication policy, supported Windows PowerShell 5.1,
PowerShell 7.1 through 7.7 on Windows and Linux, raw-only transfers on
PowerShell 7.0 with .NET Core 3.1, and bounded resources. Other PowerShell 7
families are best effort. Compare serialized
sizes and timings without assuming a speed improvement.
[ADR 0018](../../decisions/0018-negotiate-optional-per-block-gzip-compression.md)
records the rejected GZip proposal. Follow
[ADR 0021](../../decisions/0021-evaluate-compression-algorithms.md),
the [branch protocol](../../protocol-v2.md#optional-compression-extension),
[architecture](../../architecture.md), and
[contributor guidance](../../../CONTRIBUTING.md). This
[pilot-format plan](../README.md) records current scope and gates. ADR 0022
authorizes branch development, not production release.

## Requirements

- **REQ-001**: Capable peers negotiate a session compression format; an absent
  selection produces raw blocks, an unoffered selection is rejected, and
  negotiation remains stable through retries.
- **REQ-002**: The sender chooses compression independently per block only when
  its complete serialized representation is smaller; otherwise it uses the
  existing raw format.
- **REQ-003**: The receiver accepts mixed negotiated compressed and raw blocks,
  restores original bytes in sequence, and preserves retries and file
  boundaries.
- **REQ-004**: Lengths and block/file checksums describe original bytes; an
  unverified file is never promoted over an existing destination.
- **REQ-005**: The receiver limits compressed input and declared decompressed
  output to the negotiated block maximum, and decodes only into a bounded
  destination. It rejects unsupported dictionaries, malformed, truncated,
  non-standard, trailing, or concatenated frames, frame windows above the
  configured 1 MiB limit, unnegotiated compression, and length/checksum
  mismatches. Document the selected decoder version, any library-supported
  resource controls, and residual risks. This does not claim a hard limit on
  total process memory or unrelated clipboard and transfer buffers.
- **REQ-006**: `-NoCompression` suppresses the sender's offer or the receiver's
  selection; either endpoint forces a raw session.
- **REQ-007**: `Test-KlipAroundPerformance -NoCompression` applies the setting
  to both internal endpoints and identifies the mode in results.
- **REQ-008**: Existing v2 peers interoperate through raw fallback in both
  sender/receiver directions, including authentication where supported.
- **REQ-009**: Compression failures surface explicitly and do not silently
  masquerade as successful raw fallback.
- **REQ-010**: [Withdrawn] The no-new-runtime-dependency constraint was tied to
  the rejected GZip approach; supported-runtime and dependency requirements are
  now recorded in REQ-013 and REQ-014. Originally: the feature works on Windows
  PowerShell 5.1 and PowerShell 7 Windows/Linux without a new runtime
  dependency.
- **REQ-011**: Public help and relevant user, protocol, architecture, and
  release documentation describe implemented behavior and limitations.
- **REQ-012**: Benchmarks compare raw and opportunistic transfers using matched
  inputs and record serialized sizes, end-to-end times, environments, and
  limitations without asserting an unsupported speed guarantee.
- **REQ-013**: The feature works on Windows PowerShell 5.1 and PowerShell 7.1
  through 7.7 on Windows and Linux, including reliable
  dependency loading and the supported online and offline installation paths.
  Offline validation is required before deployment; Gallery installation is
  validated after deployment before the published release is verified.
  PowerShell 7.0 on .NET Core
  3.1 supports raw-only transfers; the module warns and negotiates raw blocks
  because Zstandard compression is unavailable. Other PowerShell 7 families
  are best effort and are not part of the compatibility guarantee.
- **REQ-014**: Before any dependency is approved for shipping, evaluate its
  provenance, known advisories, maintenance, licensing, transitive dependencies,
  packaging, and runtime-loading risks; document remaining risks and obtain an
  explicit decision.

## Change plan

Phase 1 evaluation proceeded under ADR 0021. ADR 0022 permits provisional
Phases 2–5 development on the compression branch. ADR 0026 records the later
beta decision; T015 is complete and the release checklist remains applicable.
Gallery installation is a post-deployment gate.

### Phase 1: Feasibility and baseline

**Goal:** Establish Zstandard candidate feasibility and a verified legacy
endpoint, then return for a production decision.

**Status:** Raw interoperability and simulated candidate comparisons have
been exercised on the originally scoped runtime matrix. The operator accepted
the documented evaluation limitations and deferred further T017 and T019
evaluation to pre-deployment, then requested that T017 resume on 2026-12-16.
T017 is complete on the revised offline basis; ADR 0026 records the later
beta decision. Stable production approval remains separate.

**Dependencies:** None.

**1.1 — Strict candidate decoding** (REQ-005, REQ-013). Evaluate the
Zstandard candidate in isolation on the three originally scoped runtime environments.
Establish complete single-frame detection, reject skippable or additional
frames, malformed or truncated input, corruption, and trailing bytes, and
verify exact output length and original-byte checksums. Enforce compressed
input, output, and frame-window limits, including hostile headers and
maximum-size blocks. Record the library version, API, configured resource
controls, actual results, and residual risks. Do not claim a hard bound on
all decoder-internal or process memory.

**Operator decision (2026-12-11):** Accept the remaining T016 evaluation
limitations and close the feasibility task with an exception: complete
initialization and generated-stack bounds have not been established.
The source analysis and measured cases are not proof of those bounds or a
process-memory cap. This decision does not waive REQ-005 for production or
approve a dependency, design, or implementation. T019 must explicitly
address the residual risk and how the production design will satisfy
REQ-005.

**Operator decision (2026-12-18):** Revise REQ-005 to require enforceable
compressed-input, decompressed-output, bounded-destination, frame, window,
dictionary, and integrity checks, and documentation of the selected decoder,
available library resource controls, and residual risks. A complete bound on
all decoder-internal allocations, JIT/stack use, or total process memory is
not required. This supersedes the earlier requirement to prove internal
decoder allocation bounds; it does not waive the explicit input, output,
frame, or window limits or claim a process-memory cap.

- [ ] T001 [REQ-005, REQ-010] [Plan:1.1] [Withdrawn] The GZip-specific
  validation approach and no-dependency constraint were rejected in ADR 0018.
  Originally: in `Tests/KlipAround.Tests.ps1`, prototype focused in-memory GZip
  contract cases and run them on Windows PowerShell 5.1 and PowerShell 7; record
  the actual API behavior and viable validation approach.
- [x] T016 [REQ-005, REQ-013] [Plan:1.1] Extend the isolated Zstandard prototype
  and run strict single-frame, malformed-input, checksum, boundary, and
  hostile-header resource-bound cases on Windows PowerShell 5.1 and PowerShell
  7.7 on Windows and Linux; record reproducible methods, limits, outcomes, and
  gaps.

**1.2 — Interoperability baseline** (REQ-008).
Use the retained `artifacts/KlipAround.1.0.4.nupkg` if available, verify its
identity and provenance before use, and otherwise obtain a verified release
package through the documented release process. Use isolated module paths and
distinct runspaces/processes, proving the legacy endpoint loads the extracted
package rather than the checkout. Do not publish, alter existing packages, or
use a real clipboard without explicit permission. For compatibility validation,
use the contributor-documented `-RequireLegacyCompatibility` runner mode so
missing packages, filtered-out cases, and skipped cases cannot be mistaken for
passing interoperability evidence.

- [x] T002 [REQ-008] [Plan:1.2] Extend the harness in
  `Tests/KlipAround.Tests.ps1` to exercise an isolated, verified 1.0.4 endpoint
  alongside the checkout endpoint over shared simulated transport; cover both
  directions and record package identity.

**1.3 — Dependency and deployment evaluation** (REQ-013, REQ-014). Examine
candidate package provenance, signatures, known advisories, licensing,
maintenance, and transitive dependencies before relying on or loading the
candidate; these checks do not prove safety. In an isolated prototype, verify
assembly loading and packaging options on each runtime, including offline
installation, and identify collisions with existing loaded assemblies. Do not
ship a dependency, modify production packaging, or treat a test-only resolver
as an approved loading strategy.

**Operator decision (2026-12-09):** The observed loading limitations and
remaining uncertainty are understood and accepted. Keep `ZstdSharp.Port`
0.9.1 as the evaluation target for now; this does not establish a policy
for accepting newer versions. The accepted limitations are not evidence
that every collision or interleaving is safe. T017 remains open for the
remaining distribution evaluation, and T019 still requires an explicit
production design and approval. ADR 0022 later permitted non-production
branch implementation without changing that approval requirement.

**Operator decision (2026-12-11):** Accept the current T017 evaluation
limitations and defer further evaluation to pre-deployment. This includes
untested runtime-specific loading and conflicts, the actual package and
bootstrap, and online installation. These are not passing results. T017
remains unchecked because its required evaluation is incomplete.

- [x] T017 [REQ-013, REQ-014] [Plan:1.3] Evaluate and document the Zstandard
  candidate's dependency risks and offline packaging and loading options on
  Windows PowerShell 5.1 and PowerShell 7.1 through 7.7 on Windows and Linux;
  record unresolved conflicts and a proposed distribution approach for decision.

**Operator decision (2026-12-22):** The recorded offline validation is
sufficient for the pre-deployment distribution evaluation. Gallery installation
must be validated after deployment under T022; it is not a pre-deployment
prerequisite or a passing result. This supersedes earlier T017 statements that
require Windows package-manager and online installation checks before deployment.
It does not authorize publishing, approve the complete production design, or
close T019 or T015.

The recorded offline evidence includes actual package extraction and fresh
codec round-trips on Windows PowerShell 5.1, Windows PowerShell 7.7, and Linux
PowerShell 7.7, plus isolated bootstrap installation and codec tests and
subsequent full runtime suites. Detailed reports for Windows and Linux 7.1
show seven bootstrap tests passed and 27 asset-selection tests passed; the two
dependency-conflict skips are inapplicable to their selected assets. Earlier
suite reports retained counts rather than individual outcomes, so per-test
results are inferred where detailed reports are unavailable. The shared-host
loading limitation remains accepted for the tested cases; arbitrary
interleavings are not proven safe.

The dated evidence below records task and approval status at the time; the
2026-12-22 decision above is the current distribution-validation policy.

**T017 continuation (2026-12-16):** The operator requested resumption of
T017. The following evaluates checkout commit `4983646`; it does not approve
shipping or change T019's production gate.

**Windows Sandbox check (2026-12-19):** With networking and host clipboard
redirection disabled, PowerShell 7.7.1 and Pester 6.2.0 ran the checkout
suite: 261 passed, 0 failed, and 20 skipped. Two guest processes also
completed synthetic native clipboard transfers in raw and compressed modes;
both endpoint pairs exited successfully, SHA-256 hashes matched, and the
expected block encodings were observed. The Sandbox used the default vGPU
setting. An earlier interrupted attempt is not included in these results.
The portable PowerShell archive matched the published release SHA-256.
In a separate approved run, host clipboard redirection was enabled and
networking remained disabled. Bidirectional clipboard probes and four
synthetic host-to-Sandbox and Sandbox-to-host transfers passed with both
endpoints on PowerShell 7.7.1: raw and compressed in each direction. Both
endpoint exit codes, matching SHA-256 hashes, and the expected raw or zstd
block encodings were checked. The host clipboard was overwritten and not
restored. These results do not account for the skipped cases or complete the
T017 installation and runtime matrix.

**Windows Sandbox check (2026-12-20):** PowerShell 7.6.11 with Pester 6.2.0
ran the same 28 hashed project inputs as the 7.7.1 Sandbox suite: 261 passed,
0 failed, and 20 skipped. With networking and host clipboard redirection
disabled, two guest processes completed one raw and one compressed synthetic
transfer; endpoint exit codes, hashes, and block encodings passed. In a
separate approved run with host clipboard redirection enabled and networking
disabled, both clipboard probes and all four raw/compressed transfers passed
in both directions with PowerShell 7.6.11 on both endpoints. Endpoint exit
codes, hashes, and encodings matched; the host clipboard was overwritten and
not restored. The default vGPU setting was used. The portable archive's
SHA-256 matched the published release:
`6BE9B24D7675E053209E4C7A388F01524D95C8EB083523B45EE40523D91A463A`.
At the time, these results did not change the Windows support policy. They do
not cover skipped tests or complete the T017 installation and runtime matrix.

**Operator support decision (2026-12-20):** PowerShell 7.6 on Windows is
supported, superseding its earlier best-effort classification. This decision
does not extend the earlier partial compression production approvals. The
20 skipped tests, strict 1.0.4 interoperability, and Windows 7.6 loading and
distribution checks are not established by the Sandbox runs. CI does not
pin a Windows 7.6 job. T015, T017, and T019 remain open. See
[ADR 0025](../../decisions/0025-support-windows-powershell-7-6.md).

**Windows Sandbox check (2026-12-21):** PowerShell 7.5.13 with Pester 6.2.0
ran the unfiltered checkout suite: 261 passed, 0 failed, and 20 skipped.
With networking and host clipboard redirection disabled, two guest processes
completed synthetic native transfers in raw and compressed modes; their
SHA-256 hashes and expected block encodings matched. In a separate run with
networking disabled and host clipboard redirection enabled, both clipboard
probes and all four raw/compressed host-to-Sandbox and Sandbox-to-host
transfers passed with both endpoints on PowerShell 7.5.13. Endpoint exit
codes, hashes, and block encodings matched. The host clipboard was overwritten
and not restored. The default vGPU setting was used. The portable archive
matched the published release SHA-256:
`120B8F0B04F3B3F6E8C351DDBE568BF596CDCA15EEB2ECB7E724060051A36D65`.
The 20 skipped tests remain unverified; these runs do not establish strict
legacy-package, distribution/loading, or online-installation behavior.

**Operator support decision (2026-12-21):** PowerShell 7.5 on Windows is now
supported, superseding its earlier best-effort classification. This does not
close T015, T017, or T019; the skipped tests and distribution/loading gaps
remain open. CI does not pin a Windows 7.5 job. See the
[compatibility record](../../compatibility.md#sequential-windows-validation-2026-12-21)
for the test counts and evidence limits.

**Windows Sandbox check (2026-12-21):** PowerShell 7.4.22 with Pester 6.2.0
ran the unfiltered checkout suite: 261 passed, 0 failed, and 20 skipped.
Both guest-local raw/compressed transfers and four host-to-Sandbox RDP
transfers passed with matching hashes and block encodings. The RDP endpoints
both ran PowerShell 7.4.22; clipboard probes passed in both directions.
Networking was disabled throughout and clipboard redirection was enabled
only for the separate RDP run, which overwrote the host clipboard without
restoring it. The portable archive matched the published SHA-256:
`5F89F51860A1A3B07937945663AFD7CBD44387361FF9985F5758939CB9BD6359`.
The operator-designated Windows 7.4 support does not close T015, T017, or
T019, establish the skipped tests, or prove general RDP compatibility.

**Windows Sandbox check (2026-12-22):** PowerShell 7.3.12 with Pester 5.7.1
ran the unfiltered checkout suite: 261 passed, 0 failed, and 20 skipped.
Both guest-local raw/compressed transfers and four host-to-Sandbox RDP
transfers passed with matching hashes and block encodings. Both RDP endpoints
used PowerShell 7.3.12; clipboard probes passed in both directions. Networking
was disabled throughout. The separate RDP run overwrote the host clipboard
without restoring it. The portable archive matched the published SHA-256:
`C515C7C1B5BF1E3B5AA991274E89EA0DAA8E8BD5CA08AD554ADBC514E90005F4`.
Pester 5.7.1 is a deviation from CI's version. The operator-designated Windows
7.3 support accepts the inferred skips as inapplicable to this configuration;
they do not count against the validation requirement and are not passing tests.
The decision does not close T015, T017, or T019 or prove general RDP compatibility.

**Windows Sandbox check (2026-12-22):** PowerShell 7.2.24 with Pester 5.7.1
ran the unfiltered checkout suite: 261 passed, 0 failed, and 20 skipped.
Both guest-local raw/compressed transfers and four host-to-Sandbox RDP
transfers passed with matching hashes and block encodings. Both RDP endpoints
used PowerShell 7.2.24; clipboard probes passed in both directions. Networking
was disabled throughout. The separate RDP run overwrote the host clipboard
without restoring it. The portable archive matched the published SHA-256:
`A1CCB6D8AD52F917470A136C3752AF4465F261BCBE570CF44F52AA69AE6E867E`.
The 20 Sandbox skips are inferred to be inapplicable; a separate host run
confirmed the same individual skip breakdown. Pester 5.7.1 is a deviation
from CI's version. The support decision does not close T015, T017, or T019
or prove general RDP compatibility.

**Windows 7.1 validation (2026-12-22):** PowerShell 7.1.7 with
Pester 5.7.1 passed the Sandbox suite (261 passed, 0 failed, 20 skipped) and
both guest-local transfers. The NUnit report identifies 18 Linux-only skips
and two dependency-conflict cases inapplicable because the selected asset has
no packaged `System.Memory.dll`. The verified 1.0.4 package was staged.
Pester 6.2.0 failed to import on this Windows runtime; Pester 5.7.1 is not
equivalent CI evidence.

The first RDP run passed both clipboard probes and both host-to-guest
transfers. The guest-to-host raw transfer completed with matching hashes but
the runner rejected its encoding evidence: PowerShell 7.1 serialized the
marker string with file metadata as an object, not a string. A focused
regression reproduced this on 7.1.7; the runner now converts marker values to
plain strings. A retry with PowerShell 7.7.1 on the host and 7.1.7 in the
Sandbox passed both clipboard probes and all four raw/compressed transfers,
with matching hashes and encodings. A subsequent same-version attempt was
interrupted at the operator's direction and is not passing evidence. The host
clipboard was overwritten and not restored.

**Windows 7.1 support decision (2026-12-22):** PowerShell 7.1 is supported on
Windows based on the suite, guest-local, and cross-version RDP evidence above.
The inapplicable skips are not passes. T015, T017, and T019 remain open, and
the results do not establish general RDP compatibility.

For the support documentation, local link and anchor checks passed.
`npx --no-install markdownlint-cli2` on the eight changed Markdown files
reported 382 findings, compared with 383 on the pre-update HEAD versions.
The three findings on changed lines also existed on the corresponding table
rows or plan task. The operator approved committing with this baseline and
requested a follow-up to address the findings.

- Each of the 13 bundled DLLs matched a cached NuGet asset by SHA-256:
  `ZstdSharp.Port` 0.9.1; `System.Memory`, `System.Buffers`, and
  `System.Numerics.Vectors` 4.6.0; `System.Runtime.CompilerServices.Unsafe`
  6.1.0; and `System.Threading.Tasks.Extensions` 4.5.4. The Zstandard
  package SHA-256 was
  `41620B6EF74E5E474CB73799081636324C668AB58FD126986A769A3B5E1479F6`.
  This compares bytes with the cached packages, not source reproducibility.
- `dotnet nuget verify --all --verbosity minimal` returned exit 0 for each
  of those six cached packages. Zstandard carried a repository signature;
  the Microsoft packages carried author and repository signatures. Signature
  verification alone does not establish publisher identity or safety.
  Separate paginated GitHub Advisory API `nuget`/`affects` queries for the
  six exact versions returned no active matches. A known vulnerable
  Newtonsoft.Json 12.0.1 query returned two IDs as a query sanity check.
  The upstream repository was not archived; its latest release was 0.9.1,
  published 2026-11-24, and the declared source commit existed. These are
  point-in-time signals, not a maintenance guarantee or proof of no CVEs.
- The package metadata identifies the five Microsoft packages as Microsoft
  copyrighted and MIT-licensed; Tasks.Extensions 4.5.4 contains a license
  and a separate third-party notices file. The branch's bundled notice names
  ZstdSharp only and does not include those Microsoft notices. Review the
  applicable attribution and third-party notice requirements and correct
  the distribution before shipping; this observation is not a legal opinion.
- The actual branch package built in session storage without publication.
  All 13 extracted DLLs matched the checkout hashes and its notice file was
  present. Fresh processes imported the extracted module and verified a
  codec round-trip and loaded assembly path/version on Windows PowerShell
  5.1.26100.10248 (`net462`), Windows PowerShell 7.7.1 (`net9.0`), and
  Ubuntu PowerShell 7.7.0 (`net9.0`); each exited 0. Initial probe versions
  failed on each runtime because the session-only probe first compared the
  module entry point to the manifest and then failed to pass its path
  argument; correcting the probe produced the results above. These failures
  were in the probe, not evidence that the package loaded successfully.
- On Ubuntu, `Install-PSResource -Name KlipAround -Version 1.0.4
  -Repository T017Actual -Scope CurrentUser -TrustRepository` installed that
  actual branch package from a local feed into a fresh session-only HOME.
  Its repository configuration and installed module were verified under
  that HOME; the installed codec round-trip and assembly-path check passed
  (exit 0). An initial Windows-side setup attempt failed because it tried to
  assign PowerShell's read-only `$HOME`; it made no installation. This
  local-feed test is not an online or Windows package-manager installation.
- A fresh-process probe preloaded ZstdSharp 0.9.0 and checked the actual
  extracted module's loader. Each of the three tested runtimes explicitly
  rejected the conflict (exit 0 for the expected-rejection probe). The
  targeted selector, existing conflict, and actual offline-bootstrap tests
  below passed 32, failed 0, skipped 0, and filtered 233 on each runtime;
  each process exited 0. The bootstrap test uses Pester's isolated paths and
  checks the installed codec in a fresh process. These checks do not prove
  safety for arbitrary dependency conflicts or concurrent loads.

The targeted tests used a fresh process for each runtime, added
`C:\Program Files\PowerShell\Modules` to the process-local module path on
Windows PowerShell 5.1, and ran:

```powershell
$env:KLIPAROUND_TEST_REAL_CLIPBOARD = '0'
Test-ModuleManifest -Path .\KlipAround.psd1 -ErrorAction Stop | Out-Null
Import-Module .\KlipAround.psd1 -Force -ErrorAction Stop
Import-Module Pester -RequiredVersion 6.2.0 -ErrorAction Stop
$config = New-PesterConfiguration
$config.Run.Path = '.\Tests\KlipAround.Tests.ps1'
$config.Run.Exit = $true
$config.Filter.FullName = @('*KlipAround Zstandard asset selection*', '*Offline bootstrap installer*')
Invoke-Pester -Configuration $config
```

**Microsoft attribution follow-up (2026-12-17):** The bundled notice now
lists the five Microsoft packages and their package-metadata copyright,
identifies the .NET Foundation and Contributors from the Tasks.Extensions
license, and includes the shared MIT terms. The package regression test
checks these attributions; existing package and bootstrap tests compare the
distributed notice with the source file. The Tasks.Extensions package's
separate third-party notice is linked to its recorded upstream source
revision, but is not included in the offline payload. The upstream and cached
package notice texts matched after line-ending normalization; an initial
byte-for-byte comparison failed because the line endings differ. Review of
that notice's applicability and redistribution requirements remained open at
this point; see the subsequent maintainer assessment below.

On Windows PowerShell 7, errors-only PSScriptAnalyzer reported 0 errors and
the packaging tests passed 2, failed 0, skipped 0 (exit 0). The targeted
selector and offline-bootstrap command above passed 32, failed 0, skipped 0,
with 233 filtered on Windows PowerShell 5.1, Windows PowerShell 7, and Ubuntu
PowerShell 7; each process exited 0. No clipboard access was enabled.

**Tasks.Extensions notice review (2026-12-17):** The bundled net462
`System.Threading.Tasks.Extensions.dll` matches the cached 4.5.4 package's
net461 asset by SHA-256. That package includes an MIT license and a separate
.NET Core-wide third-party notice. The notice describes itself as informational
and contains notices with different conditions; that description alone does
not establish which conditions apply to the bundled assembly. The package's
recorded source revision is
`7601f4f6225089ffb291dc7d58293c7bbf5c5d4f`. Its
[source project](https://github.com/dotnet/corefx/blob/7601f4f6225089ffb291dc7d58293c7bbf5c5d4f/src/System.Threading.Tasks.Extensions/src/System.Threading.Tasks.Extensions.csproj)
lists one package-local source file (`ThrowHelper.cs`) plus seven shared
CoreLib source files. Their pinned source headers each identify the .NET
Foundation MIT license; the package project also references
`System.Runtime.CompilerServices.Unsafe`. The pinned package source directory
contains no other C# files. This is evidence against an obvious direct use of
the third-party projects named in the broad notice, but it does not prove that
none of their code or notices applies to this compiled asset.

The package's `THIRD-PARTY-NOTICES.TXT` itself states that its attached
notices are "provided for information only"; it lists multiple upstream
projects and does not map them to this package's asset. No source-to-binary
mapping, per-package applicability statement, or legal determination was
found. Therefore the technical review cannot establish either that the named
third-party conditions apply to this DLL or that they can safely be omitted.
The exact package notice remains linked in the root notice and is now
included in both package and offline-bootstrap source payloads following the
operator's precautionary choice. The maintainer subsequently accepted the
upstream notices as applicable to the bundled assembly, based on their best
understanding; see the assessment below.

The other four bundled Microsoft packages' cached package roots contain no
separate license or notice files; their package metadata identifies MIT
licensing. This inventory does not rule out applicable notices elsewhere.
**Maintainer assessment (2026-12-17):** The maintainer accepts the upstream
notices as applicable to the bundled assembly, to the best of their
understanding. The full notice is included in both package and offline-
bootstrap payloads. This records the maintainer's assessment, not an external
legal opinion or production approval. T017 remains open for its other
validation and dependency/loading work.

The current branch proposal is to bundle runtime-specific managed assets in
both package and bootstrap and reject an already-loaded codec from a different
version or path. At this point, Windows package-manager and online distribution
validation and the expanded runtime coverage remained open. The later
2026-12-22 decision above revises the timing and accepts the offline evidence.
PowerShell 7.0 on .NET Core 3.1 has raw-only support, as recorded below.

**Operator decision (2026-12-17):** For this evaluation branch, accept the
in-process shared-host loading model with explicit rejection of conflicts
detected by the existing pre-load and post-load checks. Do not add a custom
load context or helper process for this evaluation. This accepts a bounded
limitation, not general conflict safety: the codec is not isolated from other
modules, and arbitrary load orders or concurrent assembly loads are not
proven safe. The operator accepts this limitation for T019; stronger
isolation is not required on this point. This does not complete T019 or
approve production release, and it does not close T017 or waive its remaining
runtime and distribution checks.

**Dependency conflict follow-up (2026-12-17):** A fresh Windows PowerShell
5.1 process preloaded `System.Memory.dll` from a different path, then loaded
the module's own `ZstdSharp.dll`. Before the fix, the loader reused the
expected Zstandard assembly without checking its already-loaded dependency;
a compression probe succeeded with the dependency still loaded from the
alternate path. The dependency check had been limited to the branch that loads
Zstandard itself. It now validates and loads every packaged dependency before
either loading or reusing Zstandard. A regression test covers the preloaded
Zstandard plus conflicting dependency case.

A second controlled probe loaded a duplicate `System.Memory.dll` from another
path during the `ZstdSharp` assembly-load event. Before the follow-up fix, the
loader returned successfully with both dependency paths present because its
preflight had already completed. The loader now checks dependency paths again
after Zstandard is loaded, and a fresh-process regression test covers this
interleaving.

The focused Pester filter `*KlipAround Zstandard*` passed on Windows
PowerShell 5.1.26100.10248 (49 passed, 0 failed, 0 skipped); Windows
PowerShell 7.7.1 (47 passed, 0 failed, 2 skipped); and Ubuntu PowerShell
7.7.0 (47 passed, 0 failed, 2 skipped). The two skipped cases require
`System.Memory.dll`, which is bundled only with the `net462` asset; 218
unselected tests were not run on each runtime. In fresh Windows PowerShell
5.1 processes, alternate-path conflicts for all five `net462` dependencies
were explicitly rejected (5/5). An actual cached
`System.Runtime.CompilerServices.Unsafe` 6.0.0.0 assembly was rejected
against the bundled 6.0.1.0 asset. A controlled `AssemblyLoad` event that
loaded a duplicate `ZstdSharp` assembly at a different path between dependency
preflight and the module load was rejected as an unexpected loaded path; the
probe exited 0 after observing the expected error. Errors-only PSScriptAnalyzer
reported zero errors and `git diff --check` passed.

These are targeted conflict checks, not proof against arbitrary assembly
interleavings or isolation from incompatible assemblies in the shared process.
The operator accepts that broader isolation gap for this evaluation branch;
the checks do not establish arbitrary load-order or concurrency safety. T017
remains open for the runtime and distribution checks above.

**Beta version follow-up (2026-12-17):** The manifest now declares numeric
`ModuleVersion` 1.0.5 with `PSData.Prerelease` set to `beta`, yielding package
SemVer `1.0.5-beta`. The package builder and offline bootstrap preserve that
prerelease identity; bootstrap uses the numeric version directory so PowerShell
can discover the module. Packaging tests passed 2/2 on Windows PowerShell 7;
the focused bootstrap test passed 7/7 on Windows PowerShell 5.1 and Windows
PowerShell 7. Ubuntu PowerShell 7 passed 32 focused asset-selection and
bootstrap tests, with 233 filtered. All processes exited 0. No prerelease
package was published. The beta is for evaluation only, not production
approval; previous 1.0.4 references above identify the verified compatibility
baseline. A separate operator decision remains required under T019. No native
clipboard test was needed for these dependency checks.

**Tasks.Extensions notice payload follow-up (2026-12-17):** Added the exact
upstream notice text to the module package and offline bootstrap, normalizing
line endings and trailing whitespace only, and updated the bootstrap's strict
archive allowlist to admit only that exact added filename. The normalized
notice hash is `1683e24e8a787114e9f56f73d26e66a49c893e9d85aaa35a48bc6e57f0bf7790`.
Focused bootstrap tests passed 32/32 (233 filtered) on Windows PowerShell
5.1.26100.10248, Windows PowerShell 7.7.1, and Ubuntu PowerShell 7.7.0; each
process exited 0. Package tests passed 2/2 on Windows PowerShell 7.7.1.
PSScriptAnalyzer reported zero errors, and `git diff --check` passed.
The maintainer's current assessment accepts notice applicability based on
their best understanding. These checks establish payload behavior, not an
external legal opinion or production approval.

**1.4 — Candidate comparisons** (REQ-012, REQ-013). Use matched deterministic
text, repetitive, random, and already-compressed data in an isolated prototype.
Compare full serialized representations and simulated end-to-end transfer
times for raw and candidate modes, including round-trip byte/hash verification.
Describe the simulation and its limits; do not imply an implemented protocol,
real clipboard, or RDP test.

- [x] T018 [REQ-012, REQ-013] [Plan:1.4] Measure matched raw and Zstandard
  prototype workloads on the originally scoped supported runtimes, recording
  sizes, end-to-end simulation times, integrity results, settings, and
  limitations without using a real clipboard.

**1.5 — Prototype legacy compatibility** (REQ-008, REQ-013). After T002,
exercise an isolated candidate negotiation prototype with the verified 1.0.4
endpoint in both directions, signed and unsigned, over simulated transport.
Check the loaded endpoint identity, raw fallback, absence of compressed blocks
to the legacy peer, and received hashes. Prototype results do not replace the
post-implementation legacy tests in T009 and T015.

- [x] T020 [REQ-008, REQ-013] [Plan:1.5] Run the candidate prototype against the
  verified 1.0.4 endpoint in both directions with and without authentication on
  the originally scoped supported runtime matrix; record case results, loaded
  identities, and gaps without using a real clipboard.

T016, T018, and T020 record their originally scoped completed work, not
additional Windows 7.6-specific strict-decoding, benchmark, or prototype
legacy results. Review the expanded runtime evidence and remaining gaps under
T015, T017, and T019 before production.

**1.6 — Production decision** (REQ-005, REQ-008, REQ-013, REQ-014). After
T016–T018, T020, and T017 are complete, present their recorded evidence and
gaps for an explicit decision on the production algorithm, dependency,
loading and distribution, wire format, compatibility, and revised plan.
T019 is the decision gate, not an evidence-generation task. The later
operator decision below limits its approval to beta. T014 records that design
in the protocol, architecture, and decision documentation; T015 performs
final release-quality validation after the decision. Stable production needs
separate approval; do not infer it from successful tests.

**Operator decision (2026-12-11):** Accept the current T019 evaluation
limitations and defer further evaluation to pre-deployment as well. This
does not select a production algorithm or approve a dependency, wire design,
or revised plan for production. T019 remains unchecked. ADR 0022 permits
implementation on the non-production branch before this gate. Deferred
evidence must not be reported as passing.

- [x] T019 [REQ-005, REQ-008, REQ-013, REQ-014] [Plan:1.6] Review completed
  project evidence and record an explicit production decision for the
  compression design, dependency, protocol, compatibility, and distribution
  approach. State the resource-safety claim and assumptions: decoder/API and
  pinned asset, supported runtimes, input/output/window limits, frame and
  dictionary policy, and known residual risks.
  Do not infer a hard decoder-internal or process-wide memory bound from wrapper
  limits or observed peaks. A full third-party source/JIT/stack audit is
  optional external evaluation, not required project work. Approve production
  only if revised REQ-005 and the other applicable requirements are
  substantiated. Otherwise record no-go/defer or select a design whose required
  controls can be substantiated. Any further change to REQ-005 requires its own
  explicit revision and approval. A no-go completes only the decision-recording
  task and does not permit merge to main or deployment.

**Operator beta decision (2026-12-22):** The operator authorized the beta
release. [ADR 0026](../../decisions/0026-approve-compression-for-beta.md)
records the approved beta design, distribution, limits, and residual risks.
The decision is not a stable-production GO and does not authorize publishing.
It permits beta release preparation subject to T015 and the release checklist;
T022 remains a required post-publication gate. This explicitly supersedes
the beta scope of the earlier branch-only deployment restriction, not the
requirement for a separate stable-production decision.

**Operator decision (2026-12-16):** Move the unresolved internal-resource
bound for the managed decoder from T005 to T019. T019 owns defining the
resource-bound scope, assessing the pinned managed `Unwrap` path and relevant
allocations, and considering isolated-process measurements on the supported
runtimes as corroborating evidence, not proof by themselves. Distinguish
decoder-controlled allocations from whole-process memory, including clipboard
ingestion and transfer buffering. If a defensible bound cannot be established,
present the risk and alternatives for an explicit production decision.
This transfers ownership only: it does not waive or revise REQ-005, establish
a bound, approve a design, or unblock merge or deployment.

- **T019 scope update (2026-12-18):** T019 is a project-level production
  decision, not a full audit of the third-party library. It reviews available
  project evidence and determines whether that evidence substantiates REQ-005
  for the selected decoder and stated runtime, frame, size, and concurrency
  assumptions. Record available library resource controls and residual risks;
  do not claim a process-wide memory cap. A full source/JIT/stack audit is
  optional external evaluation, not required project work. If current
  evidence does not substantiate revised REQ-005, the production decision
  must be no-go/defer or select a design whose required controls can be
  substantiated. A no-go completes only the decision-recording task; it does
  not satisfy production approval or permit merge to main or deployment.
  This update supersedes the earlier direction for T019 to prove complete
  library-internal allocation and stack bounds; the existing findings remain
  evidence for documenting residual risks. It does not change the revised
  REQ-005.

- **T019 evidence boundary (2026-12-18):** T019 synthesizes and judges
  evidence; it does not run new decoder, runtime-loading, package-manager,
  online/offline installation, benchmark, compatibility, or full-suite tests.
  Decoder evidence belongs to T016 and implementation tests T005; dependency,
  offline distribution and supported-runtime evidence belongs to T017;
  benchmark evidence belongs to T018; prototype and implemented compatibility
  evidence belongs to T020 and T009; final release-quality checks belong to
  T015. T017 is a prerequisite to a production decision because REQ-013 and
  REQ-014 include supported distribution and runtime requirements. T015 is a
  post-decision release check and does not replace T017. T014 documents the
  approved outcome. If evidence is missing or inconclusive, return the gap to
  its owning task (or add a separate evidence task); leave T019 open rather
  than treating the gap as accepted or passed.

**Operator partial approvals (2026-12-18; not a full production GO):**

- **Algorithm and dependency candidate:** Approve Zstandard and the pinned
  ZstdSharp.Port 0.9.1 as the selected production candidate for Windows
  PowerShell 5.1 and PowerShell 7.7 on Windows and Linux. This approves the
  candidate selection only; it does not authorize publishing or release.
  Supporting evidence includes matching hashes for the 13 bundled DLLs
  against six cached NuGet packages, successful NuGet signature verification,
  no active advisory matches for those exact versions, and the maintainer's
  documented notice assessment and bundled notices. These are point-in-time
  checks, not proof of safety, publisher identity, or future maintenance.
- **Wire contract and interoperability:** Approve the negotiated Zstandard
  contract and raw fallback, including simulated 1.0.4 interoperability in
  both directions with and without authentication on the recorded matrix.
  This does not claim general native clipboard or RDP compatibility.
- **Decoder controls and integrity:** Approve the tested REQ-005 behavior:
  bounded compressed input and declared output, bounded destination, frame,
  dictionary and window checks, and original-byte integrity verification.
  No total decoder-allocation or process-memory bound is claimed.
- **Selection and performance:** Approve compression only when the complete
  serialized block is smaller than the raw representation. No general speed
  improvement or optimal compression level is established; level 3 remains
  provisional rather than a performance-approved choice.
- **Packaging and loading:** Approve the runtime-specific assets and notices
  for the tested package and offline-bootstrap paths, and accept the observed
  shared-process conflict handling for tested cases. Do not infer safety for
  arbitrary assembly load orders or concurrent loads. Windows
  package-manager and online installation paths were unapproved at this
  decision; see the later T022 post-deployment gate.
- **Scope and remaining gate at the time:** The supported matrix was Windows
  PowerShell 5.1 and PowerShell 7.7 on Windows and Linux, plus raw-only
  transfers on
  PowerShell 7.0 with .NET Core 3.1. Other PowerShell 7 families were best
  effort.
  These partial approvals do not close T019, approve the
  complete feature for production, or authorize merge, deployment, or
  publication. T017 distribution validation and T015 final release checks
  remain open.

The later Linux 7.6 support decision does not extend these partial approvals.
T016, T018, and T020 record evidence for their then-current matrix; the
expanded support scope and any further evidence needed remain for T019 to
review. T017 and T015 must cover the updated scope.

**Preliminary decision brief (2026-12-11; not approved):**

This brief is historical. Its requirement to resolve initialization and
generated-stack bounds before a production choice was superseded by the
2026-12-18 REQ-005 revision above.

- **Candidate:** Continue evaluating `ZstdSharp.Port` 0.9.1; ship raw-only
  behavior if the remaining gates cannot be met. The 146 strict cases and
  simulated legacy pairings passed on the tested runtime matrix, but they
  do not prove a complete resource bound or real clipboard performance.
- **Protocol proposal:** Negotiate an optional codec, retain the current raw
  path when no codec is selected, and choose compression independently per
  block only when its full serialized form is smaller. Preserve original
  length and checksums, authentication, and explicit error behavior.
  Exact fields, compatibility and retry semantics still need a protocol
  design and approval.
- **Resource risk:** This historical proposal assumed a bounded context
  allocator; the current managed API does not use it. Require
  exact-single-frame and window preflight and bounded input/output. The operator
  accepted T016's remaining feasibility limitation, not a production
  waiver: T019 must reconcile REQ-005 and ADR 0021 with the unproved
  initialization and generated-stack costs before a production choice.
- **Distribution proposal:** Bundle pinned runtime-appropriate assemblies
  and third-party notices in both package and bootstrap, with explicit
  conflict errors and verified actual binding. Same-version reuse was
  prototyped only in limited cases; it is not an approved general
  compatibility policy. Recheck advisories and licensing before a
  production decision.
- **Open deployment evidence:** Prototype Windows offline package-manager
  installation passed on both Windows runtimes on the operator-approved
  shared host; an adapted candidate-bearing bootstrap prototype passed on
  all three tested environments. The future KlipAround package/bootstrap
  and online installation remain unverified. A disposable Windows
  environment has not been established. The net8 asset was tested in
  PowerShell on .NET 11, and standalone codec probes passed on .NET 8–11;
  other PowerShell 7 families still need in-host validation and compatible
  asset selection, without silently narrowing support.

T017 and T019 remain open. T017 evaluation later resumed as recorded above;
T019 remains deferred. This brief is preparation, not the T019 decision, and
dependency shipping is not authorized. Branch implementation is permitted by
ADR 0022.

**PowerShell 7 runtime compatibility assessment (2026-12-11):** Microsoft's
[support lifecycle table](https://learn.microsoft.com/en-us/powershell/scripting/install/powershell-support-lifecycle)
maps PowerShell release families to the .NET versions below. The locally
tested 7.7.1 reported .NET 11.0.1, and the official
[7.7.1 release](https://github.com/PowerShell/PowerShell/releases/tag/v7.7.1)
reports an update to the .NET 11 SDK. The lifecycle page consulted still
called 7.7 a preview, but the official GitHub release is newer.

| PowerShell family | Associated .NET | Nearest codec asset | Candidate evidence |
| --- | --- | --- | --- |
| 7.0 | .NET Core 3.1 | netcoreapp3.1 | Asset and Unsafe dependency cached; runtime not tested |
| 7.1 | .NET 5 | net5.0 | Asset cached; runtime not tested |
| 7.2 | .NET 6 | net6.0 | Asset cached; runtime not tested |
| 7.3 | .NET 7 | net7.0 | Asset cached; runtime not tested |
| 7.4 | .NET 8 | net8.0 | Standalone net8 asset round trip passed on .NET 8.0.34 |
| 7.5 | .NET 9 | net9.0 | Standalone net8 and net9 asset round trips passed on .NET 9.0.23 |
| 7.6 | .NET 10 | net9.0 | Standalone net8 and net9 asset round trips passed on .NET 10.0.16 |
| 7.7 | .NET 11 | net9.0 | Standalone net8 and net9 asset round trips passed on .NET 11.0.1; net8 prototype tested in Windows 7.7.1 and Ubuntu 7.7.0 |

**Operator support decision (2026-12-18):** The supported PowerShell 7
family is 7.7 on Windows and Linux, alongside Windows PowerShell 5.1 on
Windows. Recorded patch-level evidence is PowerShell 7.7.1 on Windows and
7.7.0 on Linux. PowerShell 7.0–7.6 are best effort and are not part of the
compatibility guarantee.

**Superseding operator support decision (2026-12-18):** Following the recorded
PowerShell 7.0 codec-loading failures and standalone dependency-warning
evidence, PowerShell 7.0 on .NET Core 3.1 is supported for raw-only transfers.
When compression is otherwise requested, the module warns and automatically
negotiates raw blocks. Zstandard compression remains unsupported on this
runtime; remove its codec assets and reject it in asset selection. PowerShell
7.1–7.6 remain best effort; PowerShell 7.7 remains supported on Windows and
Linux. This supersedes the earlier best-effort classification of PowerShell
7.0.

**Subsequent operator support decision (2026-12-19 UTC):** PowerShell 7.6
on Linux is supported; PowerShell 7.6 on Windows remains best effort. The
Linux 7.6.0 evidence below is from one isolated configuration and does not
establish general desktop or RDP behavior. This support designation does not
extend the previous partial compression approvals or close T017, T019, or
T015.

**Linux container feasibility (2026-12-18):** The local WSL container wrapper
was available; Docker and Podman CLIs were not. An existing Linux
PowerShell 7.5.0 image ran the network-disabled module suite with 257 passed,
13 skipped, and 0 failed. The private-Xvfb native clipboard selection passed
28 tests with 0 skips and 0 failures in its disposable Linux configuration.
Microsoft Container Registry tag inspection found Linux PowerShell images
for families 7.0–7.5. This confirms containers can add version-specific
Linux evidence, but does not establish Windows behavior or promote those
families to supported status. The 7.0–7.5 families were past upstream
end-of-support as of this assessment; container testing does not restore
servicing. Do not treat skipped tests as passes.

These are release-family mappings, not claims about every patch or host.
Windows PowerShell 5.1 is separate; its tested net48 prototype ran on .NET
Framework 4.8. The session prototype selects its net8 wrapper and codec
for every PowerShell 7 version, so the existing results do not establish
that selection works on .NET Core 3.1 or .NET 5–7. In particular, a
net8-targeted wrapper cannot simply be assumed compatible with older
runtimes. Standalone .NET tests do not themselves test a PowerShell release.

The cached `ZstdSharp.Port` 0.9.1 package contains netcoreapp3.1,
net5.0–net9.0, netstandard2.0, netstandard2.1, and net462 assets. The
installed NuGet framework reducer selected the nearest assets in the table;
this is not a package restore or proof of CLR loading. The package's
netcoreapp3.1 dependency group specifies `System.Runtime.CompilerServices.Unsafe`
6.1.0 or later; the cached 6.1.0 package contains a compatible
netstandard2.0 asset and declares no further package dependencies for it.
The net5.0–net9.0 groups declare no additional NuGet dependencies. Actual
restore, deployment and binding on .NET Core 3.1 remain unverified.

On Windows, session-only programs directly referencing the cached net8 and
net9 codec DLLs each compressed and decompressed a 4 KiB input successfully
on the installed .NET hosts indicated above, with assembly version 0.9.1.0.
These are small standalone round trips, not PowerShell integration, strict
conformance, or installation tests; no older runtimes were installed. Asset
presence does not verify a compatible wrapper. Evaluate runtime-appropriate
assets and their dependencies on any best-effort Windows and Linux PowerShell
families when additional evidence is useful, including strict decoding,
loading/conflict behavior and installation paths. Rebuild or retarget the
prototype wrapper as needed; do not assume the net8 wrapper works with an
older codec asset. Promoting a best-effort family requires a separate explicit
support-policy decision. Microsoft's
lifecycle table lists 7.0–7.5 as past end of support by 2026-12-11; if
they remain in scope, use isolated environments and record that risk
rather than presenting upstream support as current.

**Acceptance criteria:** T016–T018 record required cases, actual outcomes,
limits and deployment options on all supported environments, subject to the
operator's explicit T016 exception and the T017/T019 deferral decisions above.
Those decisions do not establish passing evidence or override ADR 0021's
production gate, whose development timing ADR 0022 changes. The T016
exception remains historical; revised REQ-005 does not require complete
internal-allocation, JIT/stack, or process-memory proof. T002 records source
and package identity, and T020 records all four simulated prototype/legacy
pairings on the supported matrix.

T017 completed its accepted offline evaluation before the beta decision.
Gallery installation is validated after deployment under T022. T019 reviews
the evidence and records the explicit beta decision; stable production
requires a separate decision. Missing or inconclusive required evidence remains
a blocker, not an implicit risk acceptance. T014 documents the approved beta
design, and T015 validates the final release candidate.

### Phase 2: Foundational block codec

**Goal:** Encode and decode independently validated raw or approved compressed blocks.

**Status:** The implemented design is approved for beta; stable production
approval remains separate.

**Dependencies:** T003 precedes T004, and T005 verifies the implementation.
T017 is complete on the revised offline basis; T019 records the beta decision.
T015's release checks are complete within the recorded evidence limits.

**2.1 — Block representation and bounded decoding** (REQ-002, REQ-003,
REQ-004, REQ-005, REQ-009, REQ-013). Extend
`New-KlipAroundDataBlock` and `Expand-KlipAroundDataBlock` in
`Private/KlipAroundProtocol.ps1`; keep the default raw path byte-compatible.
For the approved negotiated codec, checksum original bytes, compare complete serialized
block sizes including metadata/Base64, and emit the compressed form only when
strictly smaller. Check format/algorithm, integer and encoded size bounds before
allocation, compressed-length equality, single-frame completeness, declared
output length, block size, and original-byte checksum. Include safe cleanup.
Establish and document a finite input bound compatible with the sender's actual
selection rule and verify maximum-block cases.

- [x] T003 [REQ-002, REQ-003, REQ-004] [Plan:2.1] Add focused codec cases in
  `Tests/KlipAround.Tests.ps1` for raw fallback, exact serialized-size
  comparison, empty/single-byte/max blocks, both checksums, and mixed data.
<!-- markdownlint-disable-next-line MD013 -->
- [x] T004 [REQ-002, REQ-003, REQ-004, REQ-005, REQ-009, REQ-013] [Plan:2.1] Implement
  the provisional Zstandard block representation and bounded decoder in
  `Private/KlipAroundProtocol.ps1`, using the approach evaluated by T016.
  Production approval remains gated by T019.
- [x] T005 [REQ-005, REQ-009, REQ-013] [Plan:2.1] Add and verify malformed,
  truncated, corrupt frame, trailing/concatenated frame, oversized input/output,
  length mismatch, unnegotiated format, checksum mismatch, and
  compressor-failure cases in `Tests/KlipAround.Tests.ps1`; verify rejection
  and cleanup for the tested invalid inputs.

**T005 rejection and cleanup verification (2026-12-16):** Focused Pester
tests passed on Windows PowerShell 5.1, Windows PowerShell 7, and Ubuntu
PowerShell 7: each run passed 59, failed 0, skipped 0, and did not run 206
filtered tests; each process exited 0. Native clipboard tests were disabled.
The tests cover the specified frame, bounds, negotiation, checksum, and
compressor-failure cases. Simulated receiver cases verify rejection after
staging a valid first block for malformed, corrupt, truncated, trailing,
concatenated, oversized-window, oversized-input/output, and length-mismatch
frames, as well as a bad block checksum. They verify the missing sequence,
no EOF acknowledgement, preservation of an existing destination, and
removal of the observed partial file after the simulated sender stops.
A malformed-frame case also verifies that a new destination is not created.
Separate cases verify unnegotiated compression and a whole-file hash mismatch.

The fresh runtime processes imported the manifest and ran this selection:

```powershell
$env:KLIPAROUND_TEST_REAL_CLIPBOARD = '0'
Import-Module .\KlipAround.psd1 -Force -ErrorAction Stop
Import-Module Pester -RequiredVersion 6.2.0 -ErrorAction Stop
$config = New-PesterConfiguration
$config.Run.Path = '.\Tests\KlipAround.Tests.ps1'
$config.Run.Exit = $true
$config.Filter.FullName = @('*Zstandard block codec*', '*Zstandard frame header validation*', '*rejects malformed compressed length*', '*rejects checksum mismatch after negotiated decompression*', '*compressed simulated transfer*', '*Receiver recovery and metadata*')
Invoke-Pester -Configuration $config
```

Windows PowerShell 5.1 additionally included the shared PowerShell module
directory in `PSModulePath`; Ubuntu ran through WSL. In PowerShell 7,
the contributor-documented errors-only analyzer reported 0 errors and the
packaging tests passed 2/2 (exit 0). These filtered, simulated checks do not
establish native clipboard behavior or replace T015's full validation.
These results verify the listed decoder input/output, frame, integrity, and
rejection cases. They do not establish a hard bound on all decoder-internal
or process memory, which revised REQ-005 does not require. They do not approve
a production design or unblock merge or deployment.

**2.2 — Dependency distribution** (REQ-013, REQ-014). Develop a proposed
packaging and loading strategy for supported online and offline installation
paths, and test conflicts and failures on each runtime before merge or
deployment. T019 must approve the dependency before shipping. Preserve
existing packaging and installer behavior.
If a later approved design does not use a dependency, revise this item and
retain its ID and rationale rather than silently marking it complete.

- [x] T021 [REQ-013, REQ-014] [Plan:2.2] Implement and test the provisional
  dependency packaging, offline distribution, and assembly-loading strategy
  without committing generated packages or temporary outputs. Production
  approval remains gated by T019.

**Branch implementation started (2026-12-11):** A private selector maps
explicit runtime versions to the candidate package's framework assets.
It does not detect the host, load or distribute assemblies, or establish
runtime compatibility. The focused selector tests passed 14 cases with no
failures or skips in each of Windows PowerShell 5.1 and PowerShell 7; 153
other tests were filtered out in each run. Packaging tests passed 2 cases
and PowerShell 7 error-severity analysis reported no errors. Unfiltered
module runs on Windows reported 157 passed and 10 skipped in PowerShell 7,
and 156 passed and 11 skipped in Windows PowerShell 5.1; both had zero
failures and exited 0. Skipped cases are not passing evidence. The new
selector was not run on Linux. T021 remains open.

**Branch continuation (2026-12-12):** The selector now reads the host runtime
description, including the .NET Framework product version rather than its
CLR version. A separate helper compares UTF-8 sizes of complete block JSON
objects, including encoded data and metadata, and keeps raw on ties. Both
are private, currently unconnected to transfers, and do not load a codec.
The comparator counts block JSON bytes; one test confirmed the same byte
difference in an otherwise unchanged actual envelope. It is not yet integrated
with real codec data or authenticated transfer handling. Focused helper tests
passed 27 cases with no failures or skips on Windows PowerShell 5.1, Windows
PowerShell 7, and Ubuntu PowerShell 7; 153 cases were filtered in each run.
PowerShell 7 error-severity analysis reported no errors, and package tests
passed 2 cases. An unfiltered Windows PowerShell 7 run had 170 passed and
10 skipped; Windows PowerShell 5.1 had 169 passed and 11 skipped. Both
exited 0 with no failures. The concurrent unfiltered Ubuntu run exited 1
with 168 passed, 1 failed, and 11 skipped: the simulated legacy receiver
did not initialize within 10 seconds. Concurrent resource contention is
possible but unconfirmed. An isolated retry of the full parameterized
boundary-transfer group exited 0 with 23 passed and 1 skipped, including
the previously failing case; 156 other cases were filtered. A subsequent
unfiltered Ubuntu run alone exited 0 with 169 passed, 0 failed, and
11 skipped. The retries do not erase the original failure or establish its
cause. Skips are not passing evidence. These checks do not complete T003
or T021.

Separate session-only probes called the library's pointer-based APIs through
PowerShell reflection and decoded an empty synthetic frame using a fixed
262144-byte zeroed static workspace on Windows PowerShell 5.1 and Windows
PowerShell 7; the library estimated 95968 bytes for the context in each.
These exploratory results do not prove complete allocation or stack bounds,
decoder correctness, or other-runtime behavior. No static-context decoder
has been added to the module.

**Block validation continuation:** Raw block decoding now rejects an explicit
encoding field when no codec has been negotiated, including dictionary and
object inputs. The focused envelope/block group passed 40 tests on each of
Windows PowerShell 5.1, Windows PowerShell 7, and Ubuntu PowerShell 7, with
143 tests filtered out on each. This is partial regression evidence only:
compressed decoding, negotiation, and the remaining T003–T005 cases are not
implemented. An unfiltered Windows PowerShell 7 suite passed 173 tests with
10 skipped and no failures. Skipped cases are not passing evidence.

**Representation continuation (2026-12-15):** A private helper creates a
provisional encoded block from a raw block and supplied compressed bytes,
preserving the original checksum and choosing raw unless the complete encoded
block is smaller. It is not connected to a compressor or transfer path.
Focused selection tests using synthetic, non-Zstandard candidate bytes passed
11 cases on each of Windows PowerShell 5.1, Windows PowerShell 7, and Ubuntu
PowerShell 7; 179 cases were filtered out on each. These tests cover empty,
single-byte, and maximum-size original blocks, both checksum algorithms,
metadata overhead, ties, and empty candidate rejection. They do not establish
codec correctness, mixed-block decoding, or complete T003. An unfiltered
Windows PowerShell 7 suite passed 180 tests with 10 skipped and no failures;
package tests passed 2 cases, and error-severity analysis reported no errors.
Skipped cases are not passing evidence.

**Codec continuation:** The private helper now calls the bundled Zstandard
codec and compares complete serialized block sizes. The decoder validates
frame headers and size limits, rejects trailing or concatenated frames, and
verifies the original-byte checksum. Focused codec, frame, selection, and
block tests passed 74 cases with no failures or skips on Windows PowerShell
5.1, Windows PowerShell 7, and Ubuntu PowerShell 7; 139 tests were filtered
out in each run. These include actual empty, single-byte, maximum-size,
CRC32C/SHA256, raw-fallback, and mixed raw/compressed block cases. Full module
tests passed on Windows PowerShell 7 (203 passed, 10 skipped), Windows
PowerShell 5.1 (202 passed, 11 skipped), and Ubuntu PowerShell 7 (202 passed,
11 skipped), all with zero failures. Package tests passed 2/2; offline
bootstrap/codec round-trip tests passed 7/7 on all three runtimes; PowerShell 7
errors-only analysis found no errors. Native clipboard tests were disabled.
The test cases satisfy T003; they are codec/unit coverage, not negotiated
transfer or legacy-pair evidence. At that point T004/T005 remained open:
wire negotiation and transfer integration were not implemented, and T016's
decoder-internal resource proof was unresolved. T021 and the T017/T019
production gates also remained open.

**Acceptance criteria:** Focused codec tests pass with their runtimes and
outcomes recorded, provisional dependency packaging and loading work on the
supported matrix, the raw default remains compatible, and malformed or
unnegotiated input is rejected within bounds. T015's beta checks are complete
within the recorded evidence limits; stable production approval is separate.

### Phase 3: Session negotiation and transfer (P1)

**Goal:** Negotiate once and preserve integrity, retries, and legacy behavior.

**Status:** Integration, focused simulated tests, and T005's rejection and
cleanup verification are complete. T019 records the beta decision and risks;
T015 is complete within the recorded evidence limits.

**Dependencies:** T004 and T021 before codec integration;
T002 before legacy-pair tests; T006 before T007; T007 and T004 before T008;
T008 before T009.

**3.1 — Handshake and override** (REQ-001, REQ-006, REQ-008, REQ-009).
Add `[switch]$NoCompression` to `Public/Send-KlipAround.ps1` and
`Public/Receive-KlipAround.ps1`. The sender offers the provisional format in
`HELLO.Payload` unless disabled; The receiver selects it only if offered and
locally enabled. The branch-only provisional contract from
[ADR 0023](../../decisions/0023-provisional-zstandard-wire-contract.md) uses
`CompressionOffers: ["zstd"]` in `HELLO` and `Compression: "zstd"` in
`HELLO_ACK`; an absent selection means raw. ADR 0026 records beta approval;
stable production approval remains separate. Guard missing properties under
strict mode. Reject malformed or unoffered selections. Bind the first
selection for the entire session and reproduce it on every `HELLO_ACK` path,
including retries during data and FIN grace. Ensure signed messages cover the
payload fields.

- [x] T006 [REQ-001, REQ-006, REQ-008, REQ-009] [Plan:3.1] Add tests for the
  provisional `CompressionOffers`/`Compression` contract, `-NoCompression`
  separately on each endpoint, legacy-field absence, malformed/unoffered
  selection, retry consistency, and authenticated handshakes in
  `Tests/KlipAround.Tests.ps1`.
- [x] T007 [REQ-001, REQ-006, REQ-008, REQ-009] [Plan:3.1] Implement provisional
  offer and selection handling in `Public/Send-KlipAround.ps1` and
  `Public/Receive-KlipAround.ps1`, including all repeated `HELLO_ACK` paths;
  keep T019 as a production gate.

**Negotiation continuation:** Added the ADR 0023 branch-only wire contract,
`-NoCompression` on both commands, strict offer/selection parsing, and
selection stability checks for repeated HELLOs. Focused negotiation tests
passed 19 cases with no failures or skips on Windows PowerShell 5.1, Windows
PowerShell 7, and Ubuntu PowerShell 7. The full module suite passed on all
three runtimes (Windows PowerShell 7: 222 passed, 10 skipped; Windows
PowerShell 5.1 and Ubuntu PowerShell 7: 221 passed, 11 skipped). The tests
cover authenticated HELLO/HELLO_ACK signatures and repeated acknowledgments.
They do not yet test compressed DATA_BURST transfer or released-peer
interoperability. T017/T019 remain production gates.

**3.2 — Sender/receiver integration** (REQ-002, REQ-003, REQ-004, REQ-005,
REQ-008, REQ-009). Pass selected mode to the codec. Cache the chosen block
representation so retry/SREJ keeps the same original hash and encoding. Decode
only negotiated formats; preserve the receiver's corrupt-block missing-sequence
recovery while ensuring failure is observable and never counted as successful
raw decoding. Preserve whole-file SHA-256 verification over original bytes,
safe staging, explicit overwrite policy, and partial-file cleanup.

<!-- markdownlint-disable-next-line MD013 -->
- [x] T008 [REQ-002, REQ-003, REQ-004, REQ-005, REQ-008, REQ-009] [Plan:3.2] Wire
  `Private/KlipAroundProtocol.ps1` into `Public/Send-KlipAround.ps1` and
  `Public/Receive-KlipAround.ps1`; preserve cache, retries, authenticated
  messages, and original-byte hashing.
<!-- markdownlint-disable-next-line MD013 -->
- [x] T009 [REQ-001, REQ-003, REQ-004, REQ-005, REQ-008, REQ-009] [Plan:3.2] Extend
  `Tests/KlipAround.Tests.ps1` with negotiated mixed-block transfers, SREJ/lost
  ACK, authenticated transfer and tampering, malformed-block recovery, empty
  and boundary files, SHA-256 verification, overwrite policy and destination
  preservation, partial-file cleanup, and both new/1.0.4 peer directions.

**Transfer continuation:** Negotiated blocks are encoded and decoded in the
transfer path, and retries retain their cached representation. A maximum-size
incompressible candidate can exceed the raw block limit; it is now allowed
within the compressor's destination buffer so the serialized-size comparison
can select raw. Focused simulated cases exercise mixed blocks, a malformed
frame and SREJ, authenticated ACK loss and tampering, both endpoint overrides,
empty and block-boundary files, overwrite and destination preservation, cleanup,
and matching file hashes. Four verified 1.0.4 peer pairings cover both
directions with and without authentication. The package hash and loaded module
paths are checked. These results do not prove native clipboard or RDP behavior
or a hard process-memory bound; neither is established by these simulated
transfers.

With Pester 6.2.0, `KLIPAROUND_TEST_REAL_CLIPBOARD=0`, and
`KLIPAROUND_REQUIRE_LEGACY_PACKAGE=1`, the focused selection below passed 23
tests on each of Windows PowerShell 5.1, Windows PowerShell 7, and Ubuntu
PowerShell 7; each had 0 failures, 0 skips, and 229 filtered tests. The
selection also includes the benchmark cases described in Phase 4. Windows
PowerShell 5.1 used the existing Pester installation via a process-local
module path.

```powershell
Import-Module Pester -RequiredVersion 6.2.0 -ErrorAction Stop
$config = New-PesterConfiguration
$config.Run.Path = '.\Tests\KlipAround.Tests.ps1'
$config.Filter.FullName = @('*incompressible maximum-size*', '*compressed simulated transfer*', '*preserves an existing destination after*', '*refuses an existing destination without Force*', '*Benchmark safety and statistics*')
$config.Run.Exit = $true
Invoke-Pester -Configuration $config
```

Two earlier combined runs and subsequent receiver-only diagnostics failed
because a new test was accidentally nested inside another test, modifying
Pester's test collection at runtime. The test was moved to the correct scope
before the passing runs above. The
unfiltered Windows PowerShell 7 suite subsequently passed 243 tests with
0 failures and 10 skips; no tests were filtered. Skips are not passes.
The unfiltered command used the same setup above without the
`$config.Filter.FullName` assignment. Native clipboard tests were disabled.
The Windows PowerShell 7 manifest/import and errors-only PSScriptAnalyzer
checks passed, as did both package tests. Plan mapping and local link checks
passed, and `git diff --check` reported no whitespace errors.

**Acceptance criteria:** Record passing negotiation and transfer test results,
including authenticated cases. Invalid blocks are not accepted or promoted;
both legacy directions, signed and unsigned, transfer matching bytes without
sending compressed blocks to the old peer.

### Phase 4: Benchmark override and comparisons (P2)

**Goal:** Make raw-only benchmarking selectable and compare matched workloads.

**Status:** Benchmark override, focused tests, and matched simulated
measurements are complete. ADR 0026 retains level 3 for beta without a
general performance claim.

**Dependencies:** Endpoint overrides in T007 precede T010; completed
transfer integration and benchmark propagation precede T012. Use T018's
prototype measurements for the decision, then select or confirm the final
compression level using T012 measurements of the implemented feature.

**4.1 — Benchmark behavior** (REQ-006, REQ-007, REQ-012). In
`Public/Test-KlipAroundPerformance.ps1`, pass the switch to both sender and
receiver job, and identify requested mode consistently in returned results,
summary and CSV without mislabeling a raw fallback as observed compression.
Do not silently change the current random input workload. Verify that comparisons
use the same bytes, not just the same size or newly generated random files.

- [x] T010 [REQ-006, REQ-007, REQ-012] [Plan:4.1] Add `-NoCompression`
  propagation and mode labeling to `Public/Test-KlipAroundPerformance.ps1` for
  both endpoints and output shapes.
- [x] T011 [REQ-007] [Plan:4.1] Extend benchmark tests in
  `Tests/KlipAround.Tests.ps1` to assert sender/job switch propagation, default
  behavior, result/summary/CSV labels, and failure handling.

**Benchmark continuation:** `-NoCompression` reaches both endpoints.
`RequestedCompression` reports `RawOnly` or `Opportunistic` in the overall
result, per-run rows, summary, recommendation, and CSV; it is a requested mode,
not evidence that compression occurred. The existing random workload is
unchanged, and separate benchmark invocations do not use matched bytes.
Following the combined tests above, an additional receiver-job failure case
was added. The full Windows PowerShell 7 run includes it. The benchmark group
alone then passed 8 tests on each of Windows PowerShell 5.1 and Ubuntu
PowerShell 7, with 0 failures or skips and 245 filtered tests:

```powershell
Import-Module Pester -RequiredVersion 6.2.0 -ErrorAction Stop
$config = New-PesterConfiguration
$config.Run.Path = '.\Tests\KlipAround.Tests.ps1'
$config.Filter.FullName = @('*Benchmark safety and statistics*')
$config.Run.Exit = $true
Invoke-Pester -Configuration $config
```

**4.2 — Representative measurements** (REQ-012, REQ-013). Compare the same
deterministic text/repetitive, random, and already-compressed bytes in both
modes, with equivalent block/window/checksum settings and iterations. Run the
comparisons on Windows PowerShell 5.1, Windows PowerShell 7, and Linux
PowerShell 7. Record actual serialized UTF-8 envelope sizes, end-to-end transfer
time, byte/hash match, platform/runtime, and method for each. Use an isolated
simulated harness for repeatability; it does not measure real clipboard/RDP
latency. Benchmark compression levels on the supported runtimes before
selecting a default. Run any actual clipboard benchmark only with explicit
operator approval and isolated endpoints; record unavailable runtimes as gaps.

- [x] T012 [REQ-012, REQ-013] [Plan:4.2] Use `Tests/KlipAround.Tests.ps1`
  harness or a task-local measurement script to run matched simulated transfer
  comparisons of the implemented feature; record measurements and methodology in
  this plan without committing generated payloads or private data.

**Matched implementation measurements (2026-12-15 Pacific):** A session-only
PowerShell harness loaded the implemented sender and receiver in separate
runspaces and replaced their clipboard adapters with an in-memory shared
transport. It generated the inputs once and reused exactly the same files on
every runtime and in every mode: 65,536 bytes of repeated text, 65,536 bytes
from a seeded pseudorandom generator, and a 66,041-byte GZip stream made from
those two inputs. The last fixture includes a compressible tail and is not
representative of every pre-compressed file. All 108 transfers checked sender
and receiver SHA-256 against the source; each input's hash was identical
across runs and runtimes.

Each runtime ran three iterations per workload and mode, sequentially in the
fixed order raw, Zstandard level 1, level 3, then level 6. The block size was
16,384 bytes, window size 4, checksum CRC32C, timeout 6 seconds, and
authentication disabled. Level 3 used the unmodified implementation; the
session harness temporarily replaced only the sender compressor's level for
levels 1 and 6, checking that the override was installed. Raw mode used
`-NoCompression` at both endpoints. No generated inputs or outputs are
committed. The harness counted UTF-8 bytes of the actual serialized envelopes
published to the simulated transport, including metadata and acknowledgments.
No data-burst retries occurred.

| Runtime | Mode | Text: all / data bytes | Random: all / data bytes | GZip: all / data bytes |
| --- | --- | ---: | ---: | ---: |
| Windows PowerShell 5.1 and Windows PowerShell 7 | Raw | 91,234 / 88,062 | 91,236 / 88,062 | 92,678 / 89,148 |
| Windows PowerShell 5.1 and Windows PowerShell 7 | Levels 1, 3, 6 | 4,468 / 1,246 | 91,286 / 88,062 | 92,313 / 88,733 |
| Ubuntu PowerShell 7 | Raw | 91,204 / 88,060 | 91,206 / 88,060 | 92,644 / 89,144 |
| Ubuntu PowerShell 7 | Levels 1, 3, 6 | 4,438 / 1,244 | 91,256 / 88,060 | 92,279 / 88,729 |

All three levels emitted four compressed blocks for text, none for random
bytes, and one of five blocks for the GZip fixture. The random case used raw
blocks after negotiation; its total envelope size still includes negotiation
overhead. Platform envelope sizes differ in part because of line endings.

The table below gives median sender / end-to-end milliseconds from the three
runs. End-to-end starts before endpoint runspaces launch and ends after the
receiver's FIN grace period.

| Input | Mode | Windows PowerShell 5.1 | Windows PowerShell 7 | Ubuntu PowerShell 7 |
| --- | --- | ---: | ---: | ---: |
| Text | Raw | 847 / 9,207 | 757 / 9,186 | 827 / 10,778 |
| Text | Level 1 | 644 / 8,872 | 495 / 8,649 | 727 / 10,644 |
| Text | Level 3 | 413 / 8,585 | 356 / 8,528 | 544 / 10,340 |
| Text | Level 6 | 400 / 8,548 | 461 / 8,622 | 552 / 10,450 |
| Random | Raw | 391 / 8,600 | 430 / 8,575 | 568 / 10,489 |
| Random | Level 1 | 485 / 8,656 | 425 / 8,565 | 572 / 10,495 |
| Random | Level 3 | 500 / 8,721 | 382 / 8,573 | 551 / 10,423 |
| Random | Level 6 | 393 / 8,569 | 434 / 8,564 | 505 / 10,526 |
| GZip | Raw | 494 / 8,655 | 434 / 8,628 | 550 / 10,416 |
| GZip | Level 1 | 510 / 8,754 | 460 / 8,581 | 588 / 10,469 |
| GZip | Level 3 | 483 / 8,628 | 433 / 8,579 | 590 / 10,476 |
| GZip | Level 6 | 489 / 8,661 | 530 / 8,646 | 642 / 10,597 |

The runs used Windows PowerShell 5.1.26100.10248 on .NET Framework
4.8.10011.0, Windows PowerShell 7.7.1 on .NET 11.0.1, and Ubuntu under WSL
PowerShell 7.7.0 on .NET 11.0.0. Each harness invocation exited 0; nine
invocations produced 12 matching transfers apiece. The execution pattern was
`<runtime> -NoLogo -NoProfile -File <session-harness> -Repository <checkout>
-WorkDirectory <session-input-directory> -Iteration <1|2|3>`, with Linux
invoked via `wsl.exe --distribution Ubuntu --cd <checkout> --exec pwsh`.
The first Windows PowerShell 7 iteration used the same harness before the
iteration label and override assertion were added; its level override used
the same guarded replacement.

These are small, fixed-order samples affected by cold starts, polling,
runspace setup, and the FIN grace period. They do not measure native clipboard
or RDP, establish a general performance improvement, or reliably rank the
levels. T018's separate 128 KiB prototype also found substantial savings for
text and raw fallback for random data, but its codec and timing method were
different. All three measured levels produced equal serialized sizes here;
retain level 3 as the branch default rather than claiming an unsupported
speed advantage. The production design and level remain subject to T019;
larger, varied workloads and authorized native measurements would be needed
to support broader performance claims.

**Acceptance criteria:** Tests confirm that both endpoints receive the override
and output identifies the requested mode. Matched workloads on all three
supported runtimes report sizes, times, environments, integrity results, and
measurement limitations. An unavailable runtime remains an explicit validation
gap.

### Phase 5: Documentation and validation

**Goal:** Publish accurate usage and complete supported-runtime verification.

**Status:** T013 public help and README updates are complete. Module help
focuses on command usage; project documentation records the T019 beta
decision, supported runtime matrix, and remaining distribution and transport
gaps. T014 and T015 are complete within their recorded evidence limits.

**Dependencies:** Implemented and tested behavior precedes documentation;
T015 follows implementation, benchmarks, and documentation.

**5.1 — Documentation** (REQ-006, REQ-007, REQ-011). After implementation and
tests establish behavior, update command comment-based help in the three
`Public` scripts, `en-US/about_KlipAround.help.txt`, `README.md`,
`docs/protocol-v2.md`, `docs/architecture.md`, `docs/troubleshooting.md`, and
the decision record for the approved production design.
Describe default negotiation, both fallbacks, overrides, resource limits,
compatibility evidence, dependency and offline installation requirements, and
benchmark mode. Preserve rejected ADR 0018 and the scope of ADR 0021; record
the production decision in a new or superseding ADR. Add an unreleased entry
to `RELEASE-NOTES.md` without changing a published version's historical notes.

- [x] T013 [REQ-006, REQ-007, REQ-011] [Plan:5.1] Update
  `Public/Send-KlipAround.ps1`, `Public/Receive-KlipAround.ps1`,
  `Public/Test-KlipAroundPerformance.ps1`, `en-US/about_KlipAround.help.txt`,
  and `README.md` to document actual command behavior.
- [x] T014 [REQ-011, REQ-013, REQ-014] [Plan:5.1] Reconcile
  `docs/protocol-v2.md`, `docs/architecture.md`, `docs/troubleshooting.md`,
  the production decision record, installation guidance, and `RELEASE-NOTES.md`
  with verified behavior and pending evidence.

**T014 beta documentation (2026-12-22):** ADR 0026 records the operator's
beta decision and limitations. The README, protocol, architecture,
troubleshooting, installation guidance, and prerelease notes distinguish
beta approval from stable production and retain the T015 and T022 gates.
A local Markdown link and anchor check passed for 171 links and images.
The plan traceability generator completed without errors; no external quality
gate was run. Markdown lint reported the previously accepted MD033 finding
for the protocol's existing compatibility anchor and no other findings.
No executable examples changed, and no clipboard operation was performed.

**T013 documentation verification (2026-12-16):** The updated help and
README describe provisional negotiation, raw-only overrides, per-block
fallback, verification and limits, bundled runtime files, simulated legacy
evidence, and benchmark mode labels and limitations. They do not claim a
decoder-internal memory bound or production approval. Existing examples were
not changed or executed; no native clipboard was used.

Fresh Windows PowerShell 5.1, Windows PowerShell 7, and Ubuntu PowerShell 7
processes imported the manifest and checked rendered `Get-Help -Full` output
for all three commands and `about_KlipAround`; all four checks passed on each
runtime and each process exited 0. With native clipboard tests disabled, this
focused Windows PowerShell 7 selection passed 38, failed 0, skipped 0, and
filtered 227 tests (exit 0):

```powershell
Import-Module Pester -RequiredVersion 6.2.0 -ErrorAction Stop
$config = New-PesterConfiguration
$config.Run.Path = '.\Tests\KlipAround.Tests.ps1'
$config.Filter.FullName = @('*compression negotiation helpers*', '*compression negotiation endpoints*', '*compressed simulated transfer*', '*Benchmark safety and statistics*')
$config.Run.Exit = $true
Invoke-Pester -Configuration $config
```

The test runner emitted two existing `NoTypeInformation` deprecation warnings.
The PowerShell 7 errors-only analyzer reported 0 errors; packaging passed 2/2
with no skips (exit 0). Local README and plan links and anchors were checked;
no diagrams changed. These checks do not replace T014, T015, or T017/T019.

**T014 partial documentation verification (2026-12-16):** The protocol,
architecture, troubleshooting, installation guidance, and unreleased notes
describe the provisional branch and evidence limitations. Proposed
[ADR 0024](../../decisions/0024-provisional-compression-architecture.md)
records the branch architecture for review; it is not the production
decision record required to close T014. T017 and T019 remain open.

The existing plan-mapping and link script reported 14 requirements, 5 steps,
14 items, 21 tasks, and 44 local links with no errors. An additional
Markdown parser check found no errors in 135 local links and images across
the seven changed Markdown files. All six architecture Mermaid blocks match
the pre-change baseline; they were not rendered. PowerShell 7
PSScriptAnalyzer reported 0 errors, and the package tests passed 2, failed 0,
skipped 0 (exit 0). No executable examples were changed or run, and no
native clipboard operations were performed. These checks do not close T015
or establish production readiness.

**T014 documentation update verification (2026-12-18):** The runtime policy,
partial approvals, container evidence, and remaining distribution and
transport limits were reconciled across module help, README, compatibility,
protocol, architecture, troubleshooting, release notes, and ADRs. On
PowerShell 7.7.1, manifest import and rendered `Get-Help -Full` checks passed
for `Send-KlipAround`, `Receive-KlipAround`, `Test-KlipAroundPerformance`,
and `about_KlipAround`. PSScriptAnalyzer reported 0 errors; package tests
passed 2/2 with no skips. The plan traceability generator completed without
errors; its warnings correctly noted that no constitution or external quality
gate was supplied or run. A local-link and Markdown-anchor check passed for
13 changed Markdown files; external URLs were not checked. `git diff --check`
passed. No diagrams or executable examples changed, and the module suite was
not rerun because this update changed documentation only. These checks do not
close T014, T015, T017, or T019; the overall production decision remains open.

**5.2 — Release-quality verification** (active requirements). Run focused
tests first, then the existing unfiltered suite on Windows PowerShell 5.1,
PowerShell 7.1 through 7.7 on Windows and Linux, and raw-only PowerShell 7.0
on Windows and Linux; capture exact runtime
versions, commands, pass/fail/skip counts, exit codes, and evidence scope.
Other unlisted PowerShell 7 families are best effort. Run the analyzer and
package checks documented for contributors. Preserve the remaining
Windows-native clipboard gap and the limited scope of the Linux and RDP
evidence unless separately authorized and actually validated. Check local
links, examples, and `git diff --check`. Do not claim completion for
unavailable runtime or compatibility evidence.

<!-- markdownlint-disable-next-line MD013 -->
- [x] T015 [REQ-001, REQ-002, REQ-003, REQ-004, REQ-005, REQ-006, REQ-007, REQ-008, REQ-009, REQ-011, REQ-012, REQ-013, REQ-014] [Plan:5.2] Run
  focused and full checks described in `CONTRIBUTING.md` and
  `.github/workflows/ci.yml`, including both legacy endpoint pairings, approved
  dependency loading and offline packaging; review benchmark evidence
  and record results, skips, and limitations in this plan.

**Evidence reconciliation (2026-12-22):** The retained Windows 7.1–7.7
Sandbox suite input manifests each contain 28 project files; every recorded
file hash matches the current checkout. These earlier full-suite and native
results are relevant to the unchanged inputs. The operator approved reusing
applicable pre-decision evidence within its recorded limits rather than
repeating it solely for post-decision sequencing. The older 7.1 report
includes NUnit case results; the older 7.2–7.7 reports record counts rather
than individual outcomes. The operator accepted the
inferred environment-inapplicable skips; they are not passing cases.
The retained 7.3 native failures preceded a later successful run and are
not erased by it. Windows 5.1 and 7.7 have additional post-decision detailed
results below; a redundant Windows 7.6 rerun was started before this
reconciliation.

The documented Linux test subjects at commits `12bccd2`, `6213739`,
`b207e93`, and `e6f90ef` differ from the current module and test sources only
in comment-based help in the three public command files. This comparison
does not independently establish the exact copied checkout for every earlier
container run. Consider the recorded Linux results within their stated scope
before deciding whether any checks need repeating.

The earlier full suites do not by themselves establish T015's required
strict legacy-runner result on every runtime. Windows 5.1 and 7.7 passed
that runner below, and Linux 7.6 has the earlier strict result. Older
PowerShell 7.0–7.3 runs used Pester 5.7.1; the operator approved adapting
the strict runner to accept that fallback. Other runtimes without a
strict-runner result also remained to be reconciled. See the subsequent
operator-approved reconciliation below.

**Approved Pester selection (2026-12-22):** Prefer Pester 6.2.0 and use the
5.7.1 fallback for the older runtimes below. Do not repeat known Pester 6.2.0
initialization failures.

| Environment | Pester |
| --- | --- |
| Windows PowerShell 5.1 | 6.2.0 |
| PowerShell 7.0–7.3, Windows/Linux | 5.7.1 fallback |
| PowerShell 7.4–7.7, Windows/Linux | 6.2.0 |

Pester 6.2.0 failed to initialize in the tested Linux 7.0–7.3 environments
and failed on Windows 7.1 and 7.3. Its behavior on Windows 7.0 and 7.2 was
not separately verified; the table records the approved fallback choice,
not observed failures on those two Windows versions.

**T015 reconciliation and tooling verification (2026-12-22):** The operator
directed reuse of valid runs with expected pass counts instead of repeating
strict checks. The recorded full suites cover Windows PowerShell 5.1 and
PowerShell 7.0–7.7 on Windows and Linux. PowerShell 7.0 is raw-only.
Windows 7.2–7.5 retained aggregate counts rather than individual Sandbox
outcomes; their input manifests include the verified 1.0.4 package. Their
20 skips were accepted as inapplicable based on the recorded conditions.
Linux 7.1–7.7 full-suite results and their staged 1.0.4 package are recorded
in the compatibility record; their documented source revisions differ from
the current module and tests only in comment-based help. The copied checkout
was not independently identified for every historical container. Aggregate
counts do not independently prove individual legacy-case results, and these
reuse decisions do not turn skipped tests into passes.

The previously started Windows 7.6.11 Sandbox run passed 261, failed 0, and
skipped 20 with Pester 6.2.0; its NUnit report identifies all four legacy
cases as passed. The 20 skips were 18 Linux-only and two dependency-conflict
cases inapplicable to the selected asset. Guest-local raw and compressed
synthetic transfers also passed with matching hashes and encodings. The
cleanup runner removed its inputs and lock and preserved the reports. This
redundant run does not replace the earlier RDP result.

The updated coverage runner defaults to Pester 6.2.0 and accepts the approved
5.7.1 fallback. Its eight configuration and failure-handling tests passed
without skips on Windows PowerShell 7.7.1 with Pester 6.2.0 and in a
network-disabled, unmounted Linux PowerShell 7.1.0 container with Pester
5.7.1. Each real runner invocation selected the Zstandard asset tests:
27 passed, 0 failed, 2 inapplicable dependency-conflict cases skipped, and
252 not run. Both produced nonempty JaCoCo, NUnit3, and missed-command CSV
reports; these filtered checks do not replace full-suite or native evidence.
An initial report-inspection check read an XML `name` attribute instead of
the element name and failed; the corrected check passed. The disposable
Linux container was removed. Neither invocation used a native clipboard.
The runner checks used `Invoke-Pester -Path
.\Build\Invoke-KlipAroundTests.Tests.ps1 -CI` and
`.\Build\Invoke-KlipAroundTests.ps1 -FullNameFilter
'*KlipAround Zstandard asset selection*' -OutputDirectory <session-reports>`.
The Linux invocation used the copied `/work/Build` paths and added
`-PesterVersion 5.7.1`. They ran in fresh processes, with native clipboard
opt-in disabled.

PowerShell 7.7.1 packaging tests passed 2 of 2; errors-only PSScriptAnalyzer
1.25.0 reported zero errors. Markdown lint and plan traceability generation
passed; no external quality gate was run. The earlier T012 benchmark review
and the accepted T017 offline evidence remain unchanged. No online Gallery
installation was run; it remains T022. T015 is complete under the operator's
reuse decision, with the aggregate-result and transport limitations above.

**T015 post-beta Windows 7.7 verification (2026-12-22):** The checkout at
`3dcfedb` ran PowerShell 7.7.1 and Pester 6.2.0 in Windows Sandbox using the
installed runtime files. The unfiltered suite passed 261, failed 0, and
skipped 20 (exit 0). Its saved NUnit report identifies 18 Linux-only cases
and two dependency-conflict cases inapplicable to the selected asset. All
four simulated legacy sender/receiver and authentication cases passed.
Separate approved guest-local raw and compressed synthetic transfers passed
with matching hashes and the expected block encodings. Networking and host
clipboard redirection were disabled. This run did not repeat RDP tests.
The cleanup runner removed the Sandbox inputs and configuration, released
the lock, and preserved the result and NUnit reports.

```powershell
pwsh -NoLogo -NoProfile -File .\Build\Invoke-WindowsSandboxTests.ps1 -RuntimeDirectory <installed-7.7.1-directory> -ExpectedVersion 7.7.1 -PesterDirectory <pester-6.2.0-directory> -PesterVersion 6.2.0 -OutputDirectory <session-reports> -NativeClipboard -ApproveClipboardUse
```

In fresh Windows host PowerShell 7.7.1 processes, the focused selection listed
in the earlier T015 verification below passed 87, failed 0, skipped 0, and
did not run 194 (exit 0). The strict legacy runner below passed 25, failed 0,
skipped the inapplicable Linux native transfer, and did not run 255 (exit 0);
it required all four legacy cases. Both saved NUnit reports. The host ran
.NET 11.0.1 and used Pester 6.2.0; neither run accessed a native clipboard.
The runner's own tests passed 7 of 7, packaging passed 2 of 2, and the
contributor-documented errors-only PSScriptAnalyzer check found zero errors.
Both test files saved NUnit reports. All three checks exited 0.

```powershell
$env:KLIPAROUND_TEST_REAL_CLIPBOARD = '0'
pwsh -NoLogo -NoProfile -File .\Build\Invoke-KlipAroundTests.ps1 -RequireLegacyCompatibility -FullNameFilter '*Multi-file transfer*' -OutputDirectory <session-reports>
```

These are Windows 7.7 results only, not a completed supported-runtime matrix.
T015 remains open for its remaining checks.

**T015 post-beta Windows PowerShell 5.1 verification (2026-12-22):** The
checkout at `1b8c172` ran Windows PowerShell 5.1.26100.10248 with Pester
6.2.0 in Windows Sandbox. The unfiltered suite passed 262, failed 0, and
skipped 19 (exit 0). The saved NUnit report identifies all 19 as Linux-only;
all four simulated legacy sender/receiver and authentication cases passed.
Approved guest-local raw and compressed synthetic transfers passed with
matching hashes and expected block encodings. Networking and host clipboard
redirection were disabled; RDP was not repeated. Cleanup removed the staged
inputs and configuration, released the lock, and preserved the reports.

```powershell
pwsh -NoLogo -NoProfile -File .\Build\Invoke-WindowsSandboxTests.ps1 -ExpectedVersion 5.1.26100.10248 -PesterDirectory <pester-6.2.0-directory> -PesterVersion 6.2.0 -OutputDirectory <session-reports> -NativeClipboard -ApproveClipboardUse
```

In fresh host Windows PowerShell 5.1 processes, the same focused selection
passed 87, failed 0, skipped 0, and did not run 194. The strict legacy run
passed 25, failed 0, skipped the inapplicable Linux native transfer, and did
not run 255; all four required legacy cases passed. The runner's own tests
passed 7 of 7. Each saved an NUnit report and exited 0; none accessed the
native clipboard. The first strict invocation failed before testing because
Pester was not found on the child process's module path. Setting the module
path inside that process produced the passing retry:

```powershell
$env:PSModulePath = 'C:\Program Files\PowerShell\Modules;' + $env:PSModulePath
$env:KLIPAROUND_TEST_REAL_CLIPBOARD = '0'
.\Build\Invoke-KlipAroundTests.ps1 -RequireLegacyCompatibility -FullNameFilter '*Multi-file transfer*' -OutputDirectory <session-reports>
```

These results do not complete the remaining runtime matrix; T015 stays open.

**T015 branch verification (2026-12-16):** On checkout commit `933415a`,
the verified 1.0.4 package matched the previously recorded SHA-256. All runs
used Pester 6.2.0 and set `KLIPAROUND_TEST_REAL_CLIPBOARD=0`. Each runtime
ran sequentially in a fresh process, tested the manifest, and imported the
module before its module-suite run. Windows PowerShell 5.1 added
`C:\Program Files\PowerShell\Modules` to its process-local module path.
Ubuntu ran under WSL. The first Ubuntu environment probe used `--cd .` and
failed with `Wsl/E_INVALIDARG`; using the checkout's absolute Windows path
worked. No test ran in the failed probe.

| Runtime | Focused | Strict legacy | Unfiltered suite |
| --- | --- | --- | --- |
| Windows PowerShell 5.1.26100.10248, .NET Framework 4.8.10011.0 | 86 passed, 0 failed, 0 skipped, 179 not run | 25 passed, 0 failed, 1 skipped, 239 not run | 254 passed, 0 failed, 11 skipped |
| Windows PowerShell 7.7.1, .NET 11.0.1 | 86 passed, 0 failed, 0 skipped, 179 not run | 25 passed, 0 failed, 1 skipped, 239 not run | 255 passed, 0 failed, 10 skipped |
| Ubuntu PowerShell 7.7.0, .NET 11.0.0 | 86 passed, 0 failed, 0 skipped, 179 not run | 25 passed, 0 failed, 1 skipped, 239 not run | 254 passed, 0 failed, 11 skipped |

Every listed process exited 0; unfiltered runs had 0 not run. The strict
runner required all four signed and unsigned 1.0.4 sender/receiver cases to
pass; its one skip was the disabled native Linux transfer. The unfiltered
skips comprise platform-inapplicable adapter/listener cases and three
disabled native Linux clipboard cases. Skips are not passes.

The focused and full runs used this common setup in each fresh runtime:

```powershell
$env:KLIPAROUND_TEST_REAL_CLIPBOARD = '0'
Test-ModuleManifest -Path .\KlipAround.psd1 -ErrorAction Stop | Out-Null
Import-Module .\KlipAround.psd1 -Force -ErrorAction Stop
Import-Module Pester -RequiredVersion 6.2.0 -ErrorAction Stop
$config = New-PesterConfiguration
$config.Run.Path = '.\Tests\KlipAround.Tests.ps1'
$config.Run.Exit = $true
# Focused run only; omit this filter for the unfiltered run.
$config.Filter.FullName = @('*Zstandard block codec*', '*Zstandard frame header validation*', '*rejects malformed compressed length*', '*rejects checksum mismatch after negotiated decompression*', '*compressed simulated transfer*', '*Receiver recovery and metadata*', '*compression negotiation helpers*', '*compression negotiation endpoints*', '*Benchmark safety and statistics*')
Invoke-Pester -Configuration $config
```

In the same setup, the strict legacy run replaced the Pester configuration
and invocation with the following command and a distinct session-only report
directory per runtime:

```powershell
.\Build\Invoke-KlipAroundTests.ps1 -RequireLegacyCompatibility -FullNameFilter '*Multi-file transfer*' -OutputDirectory <session-report-directory>
```

The separate coverage-runner tests, `Invoke-Pester -Path
.\Build\Invoke-KlipAroundTests.Tests.ps1 -CI`, passed 7, failed 0, skipped 0
on each runtime (exit 0). In Windows PowerShell 7, the CI-documented
`Invoke-ScriptAnalyzer -Path . -Recurse -Settings
.\PSScriptAnalyzerSettings.psd1 -Severity Error -ErrorAction Stop` reported
0 errors; `Build\New-KlipAroundPackage.Tests.ps1` passed 2, failed 0,
skipped 0 (exit 0). PowerShell 7 emitted `NoTypeInformation` deprecation
warnings. The authenticated rejection test also emitted its expected warning.

The T012 benchmark review remains unchanged: the small matched simulated
samples do not establish native/RDP performance or a reliable winning level.
Live clipboard testing was authorized, but no disposable environment with
the required private X11 isolation was established, so no native probe or
transfer was run. Simulated evidence is not native support evidence.
Approved dependency loading, online/offline distribution, and the production
decision remain open under T017/T019. T015 remains unchecked.

The original T004, T005, T012, and T015 references to REQ-010 were replaced
with REQ-013 because REQ-010's no-dependency constraint was withdrawn. The
withdrawn T001 retains its historical reference.

**Acceptance criteria:** Documentation reflects verified behavior; focused and
unfiltered tests pass on the supported matrix, and analyzer and package checks
pass. Record commands, counts, skips, and remaining gaps. Required skipped
checks and unavailable platforms are not claimed as validated.

**5.3 — Post-deployment Gallery verification** (REQ-013). After an explicitly
authorized publication, validate the exact published package and its online
installation on the supported runtime matrix. The release is not verified
until these checks pass. Record failures and do not overwrite the published
version or move its tag; follow the release checklist.

- [ ] T022 [REQ-013] [Plan:5.3] Verify the published Gallery package and online
  installation on the supported Windows and Linux runtimes, including
  package-manager installation, fresh-process import and codec round-trip or
  the PowerShell 7.0 raw-only fallback. Record the package identity, commands,
  runtime versions, results, skips, and limitations.

## Validation and evidence

**Planned:** Use isolated Pester tests and the supported-runtime matrix
described in the phases above. Required cases cover strict decoding, signed
and unsigned old/new peer pairings, raw/mixed blocks, retries, malicious
inputs, staging safety, benchmark propagation, and matching file hashes. For a
required test, the named case must run and pass; an exit code alone, a skipped
case, or a filter that excludes it is not individual passing evidence.
For T015 only, the operator accepted valid full-suite aggregate counts instead
of repeating strict checks; counts do not prove unretained individual outcomes.
Record exact commands, runtimes, counts, and limitations.

The Phase 1 gate requires a verified 1.0.4 package: establish source and
published-package identity, verify which modules each endpoint loaded, and
record transfer results separately. Strict decoding and configured
input/output/frame/window limits, dependency evaluation, offline
packaging/loading, and prototype simulation must pass on the supported runtime
matrix before the explicit production decision. Gallery installation is
verified after deployment under T022. Do not claim a hard process-memory cap.
The benchmark currently creates random
bytes: use a separate matched-input harness for compressible and
already-compressed data unless the user approves an expanded benchmark
interface. Native clipboard and RDP validation are separate, explicitly
authorized activities; follow the isolation requirements in contributor
guidance. Simulated results do not prove native transport compatibility.

**Results (2026-12-04 UTC):**

- Generated an [approval-time traceability snapshot](snapshots/2026-12-04-approved-01/review.md).
  Its mappings are unreviewed and neither external quality gate was run.
  Later plan edits make that snapshot historical, not current status.
- A [post-baseline traceability snapshot](snapshots/2026-12-04-baseline-01/review.md)
  records an earlier plan state. The [updated snapshot](snapshots/2026-12-04-baseline-02/review.md)
  was reviewed against its matching plan state on 2026-12-09 UTC; subsequent
  plan edits make it historical. The review was limited to mappings and was
  not a quality-gate verdict.
- The in-memory `GZipStream feasibility characterization` Pester cases passed
  on Windows PowerShell 5.1.26100.9818 (CLR 4.0.30319.42000, .NET Framework
  release 534296) and PowerShell 7.7.0 (.NET 11.0.0): 5 passed, 0 failed,
  0 skipped, exit 0 on each; the rest of the suite was not run by this
  filter. Windows PowerShell loaded the already-installed Pester 6.2.0
  manifest by explicit path because it was not on its module search path.
- In direct in-memory probes, both runtimes accepted a complete member, a
  one-byte-truncated trailer, and trailing data, and rejected a corrupt
  trailer. Windows PowerShell returned the first member for concatenated
  input; PowerShell 7 returned both. Bounded reads detected excess output.
  These observations demonstrate that `GZipStream` alone is not the strict
  validation approach; no viable complete single-member validator has yet
  been established. T001 was later withdrawn with the rejected proposal;
  the candidate decoder remains incomplete.
- Source identity: archive metadata identifies source commit
  `61a44c6637d668ac94212ee55311b88559abc9f0`, matching remote tag `1.0.4`.
  Fifteen packaged payload files matched that tag after line-ending
  normalization.
- Published-package identity: the retained `KlipAround.1.0.4.nupkg` and an
  independent `Save-PSResource` PSGallery download both had SHA-256
  `B5480D65C6FD5AC700CF1661D502C5C2AC2FDE0DA9ADE1E3365D28E231A24063`.
- Loaded modules: installed and checkout module paths were distinct in
  separate runspaces. These identity and path checks did not themselves
  execute a transfer.
- The `*Multi-file transfer*` Pester filter ran the existing simulated matrix
  and four added 1.0.4/checkout cases (both directions, unsigned and
  authenticated) on each Windows runtime: 23 passed, 0 failed, 1 skipped,
  exit 0; 127 other cases were not run. The skipped case was the
  opt-in Linux native clipboard test. Each legacy case checked the archive
  hash, extracted it into an isolated test directory, and verified each
  endpoint's imported module path. Received file SHA-256 matched the input.
  Windows PowerShell again imported Pester 6.2.0 by explicit manifest path.
- Compression implementation, Linux runtime, native clipboard/RDP, and
  compression benchmark comparisons had not been run.

**Checkpoint review (2026-12-09 UTC):** The
[methodology snapshot](snapshots/2026-12-09-methodology-01/review.md)
was generated and its mappings reviewed against the committed plan. The
additional evidence recorded below makes it historical; its mapping review
was not a quality-gate verdict.

**Extended Zstandard feasibility (2026-12-09 Pacific):** A session-only
prototype using `ZstdSharp.Port` 0.9.1 passed 146 checks with exit 0 on each
of Windows PowerShell 5.1.26100.9818, Windows PowerShell 7.7.1, and Ubuntu
PowerShell 7.7.0. The checks include exact single-frame boundaries, every
prefix of one text frame, selected prefixes of three other fixtures, extra
frames and bytes, checksum and length mismatches, and 0-, 1-, 4096-, and
1,048,576-byte compressible inputs. The wrapper bounds compressed input and
declared output to 1 MiB, checks the frame header before decompression,
rejects nonzero dictionary IDs and windows over 1 MiB, and verifies SHA-256.
These limits are prototype assumptions, not an approved wire format.

The following investigation entries preserve their findings and task
status at the time. The 2026-12-11 operator decision above supersedes their
statements that T016 remained open; it does not change their evidence or
turn unproved bounds into passing checks.

A corrected hostile header parsed as a 2 MiB window and was rejected by the
wrapper's window check; parsed 1 KiB- and 1 MiB-window empty frames were
accepted, and a parsed nonzero dictionary ID was rejected on all three
runtimes. An earlier oversized-window probe had instead produced an
incomplete-header error, so it was not evidence of the window check. The
wrapper uses `ZSTD_getFrameHeader`, `ZSTD_findFrameCompressedSize`, and the
fixed-destination `Decompressor.Unwrap` overload. The pinned source shows
`Unwrap` calls one-shot `ZSTD_decompressDCtx`; a bounded destination and
prechecked header do not by themselves establish all internal allocation
bounds. T016 remains open until those bounds are substantiated, including
hostile inputs and maximum-size incompressible data.

The strict harness was built with `dotnet build CodecProbe.csproj
--configuration Release --no-restore --nologo` and run in fresh processes
with `Run-StrictZstd.ps1 -AssemblyDirectory <target-output>`. The build
exited 0 with the previously noted combined-project Brotli assembly warning;
the Windows PowerShell 5.1 harness used a test-only resolver. The code and
full case outputs remain in session-only files, not repository tests.

A later fresh-process rerun with staged candidate codec assets passed the
same 146 strict cases with exit 0 on both PowerShell 7 environments, using
the net8 asset on .NET 11. The combined Windows PowerShell 5.1 harness
failed before the cases because it requested `System.Memory` 4.0.5.0
instead of the candidate's 4.0.2.0. A session-only net48 build then copied
the strict cases and fixtures into a Zstandard-only harness, preserving the
Zstandard encoder branch and removing other codecs. It built offline with
zero warnings and errors, and a fresh Windows PowerShell 5.1 process
passed all 146 cases with exit 0. The runner explicitly preloaded and
checked the identities, paths and SHA-256 hashes of all six staged
candidate assemblies. This validates that harness and dependency set, not
production loading or every possible assembly-binding environment.

A separate Zstandard-only project restored from a local NuGet package feed
with `dotnet restore ZstdOffline.csproj --source <local-feed> --packages
<isolated-cache> --force --no-http-cache --nologo`, then built with `dotnet
build ZstdOffline.csproj --configuration Release --no-restore --nologo`.
Both exited 0; the build had no warnings. NuGet audit was disabled for that
offline restore; a separate paginated GitHub Advisory API query for the
resolved versions returned no matching advisories, not proof of safety.
The net48 graph resolved `System.Memory` 4.6.0, `System.Buffers` 4.6.0,
`System.Numerics.Vectors` 4.6.0, `System.Runtime.CompilerServices.Unsafe`
6.1.0, and `System.Threading.Tasks.Extensions` 4.5.4; net8.0 had no
additional NuGet package dependencies. The package declares MIT licensing
and identifies source commit `a241a74ab821c7d28fca8a04ec8e3aa0d397bad5`;
repository-signature verification was successful. The upstream repository
was not archived, and its 0.9.1 release was published 2026-11-24.

Fresh-process loading and a small byte-for-byte codec round trip from those
local build outputs passed without the combined harness's resolver on all
three runtimes. On Windows PowerShell 5.1 a separate probe preloaded
`System.Runtime.CompilerServices.Unsafe` assembly version 4.0.4.1; the round
trip succeeded and both that version and 6.0.1.0 were loaded. This one
coexistence result does not cover arbitrary collisions. Local-feed build and
loading are not module packaging or offline installation tests. T017 remains
open for installation paths, collision coverage, and a distribution proposal.

For T018, a session-only one-block simulation created and parsed actual
module envelopes, checked decoded bytes and SHA-256, and compared the full
serialized block before selecting Zstandard level 1 or raw. Each entry below
is the mean of five measured round trips after one warm-up, in milliseconds;
all 120 measured round trips verified. Each fixture was 131,072 bytes.
Times include block creation, candidate selection, envelope serialization and
parsing, decoding, and verification, but no endpoint handshake, retries,
simulated transport wait, real clipboard, or RDP.

| Runtime | Mode | Text ms / bytes | Repetitive ms / bytes | Random ms / bytes | Already-compressed-like ms / bytes |
| --- | --- | ---: | ---: | ---: | ---: |
| Windows PowerShell 5.1 | Raw | 54.278 / 175233 | 49.998 / 175233 | 43.976 / 175233 | 44.732 / 175233 |
| Windows PowerShell 5.1 | Opportunistic | 26.996 / 653 | 26.167 / 556 | 53.238 / 175233 | 49.432 / 175233 |
| Windows PowerShell 7 | Raw | 28.089 / 175233 | 27.356 / 175233 | 27.507 / 175233 | 25.452 / 175233 |
| Windows PowerShell 7 | Opportunistic | 10.364 / 653 | 13.610 / 556 | 38.434 / 175233 | 37.136 / 175233 |
| Ubuntu PowerShell 7 | Raw | 4.506 / 175231 | 6.323 / 175231 | 5.552 / 175231 | 4.596 / 175231 |
| Ubuntu PowerShell 7 | Opportunistic | 3.113 / 651 | 2.759 / 554 | 5.800 / 175231 | 5.337 / 175231 |

Opportunistic mode chose compressed for text and repetitive data, and raw
for random and already-compressed-like data. The Linux envelope is two bytes
shorter because of line endings. These small, sequential, in-process samples
do not establish end-to-end transfer performance or a general speedup.
The test command was
`Measure-ZstdEnvelopeRoundTrip.ps1 -AssemblyDirectory <target-output>
-ModuleManifest <checkout-manifest>` in a fresh process on each runtime,
with exit 0. The candidate fields were experimental and not approved.
This baseline alone does not establish candidate/legacy negotiation.

**Simulated candidate transfers (2026-12-09 Pacific):** A session-only
prototype exchanged experimental offer and selection fields, chose raw data
when a serialized compressed block was not smaller, and checked received
SHA-256 hashes. It is not an approved wire format or production code.
Separate endpoint runspaces loaded either a candidate module copy or the
verified 1.0.4 package and exchanged messages through an in-memory adapter.
Windows PowerShell 5.1, Windows PowerShell 7 and Ubuntu PowerShell 7
each exited 0 with 13 of 13 cases passing: four matched raw/candidate fixtures,
a signed
candidate pair, and signed and unsigned 1.0.4 pairings in both directions.
The candidate positive controls selected compression for repetitive text
and repeated bytes; random and previously compressed fixtures selected the
codec but sent raw blocks. Legacy pairings sent raw blocks with no selection,
including when the candidate sender offered compression. Every case verified
the received hash.

| Runtime and fixture (128 KiB) | Raw total envelope bytes | Candidate total envelope bytes | Raw / candidate elapsed ms |
| --- | ---: | ---: | ---: |
| Windows PowerShell 5.1, text | 178,410 | 3,917 | 9,201 / 8,602 |
| Windows PowerShell 5.1, repeated bytes | 178,410 | 3,820 | 8,665 / 8,771 |
| Windows PowerShell 5.1, random | 178,410 | 178,484 | 8,522 / 8,738 |
| Windows PowerShell 5.1, previously compressed | 178,410 | 178,484 | 8,757 / 8,557 |
| Windows PowerShell 7, text | 178,410 | 3,917 | 9,180 / 8,565 |
| Windows PowerShell 7, repeated bytes | 178,410 | 3,820 | 8,726 / 8,608 |
| Windows PowerShell 7, random | 178,410 | 178,484 | 8,777 / 8,573 |
| Windows PowerShell 7, previously compressed | 178,410 | 178,484 | 8,543 / 8,611 |
| Ubuntu PowerShell 7, text | 178,380 | 3,887 | 12,540 / 11,878 |
| Ubuntu PowerShell 7, repeated bytes | 178,380 | 3,790 | 12,085 / 12,108 |
| Ubuntu PowerShell 7, random | 178,380 | 178,454 | 12,252 / 11,909 |
| Ubuntu PowerShell 7, previously compressed | 178,380 | 178,454 | 11,531 / 12,101 |

These are single observations of full simulated sessions, including
handshake and polling delays, not statistically meaningful benchmarks or
native clipboard measurements. An initial Windows PowerShell 5.1 prototype
process terminated with `StackOverflowException` after its strict checks;
the cause was not established. A retry without an assembly resolver failed
to load `System.Memory`. A third run using a test-only managed resolver
passed all 13 cases; this does not establish the cause of the original
crash or a production loading strategy. Each run used `Run-TransferPrototype.ps1
-AssemblyDirectory <target-output> -ProbeRunner <session-strict-runner>`.

The original Windows PowerShell 5.1 script-resolver setup was repeated in a
fresh process with a managed assembly-resolution trace. After 146 strict
cases passed, the process again terminated with `StackOverflowException`
(exit -2147023895), following repeated requests for
`System.Management.Automation.resources` during the transfer runspaces.
Minimal missing-assembly probes using the original handler, a trivial script
handler, a managed handler, or no handler each passed in one runspace. These
results associate the crash with the full script-resolver/runspace setup.
In a further fresh process, installing the original handler for the 146
strict checks and removing it before starting endpoint runspaces produced
13 of 13 successful transfer cases with exit 0. Together with the earlier
managed-resolver run, this isolates the failure sufficiently for the
simulated T018/T020 measurements, but does not establish the exact recursive
call chain or resolve production assembly loading. Neither resolver is an
approved production loading solution.

**Follow-up resource and packaging prototypes (2026-12-09 Pacific):**
The isolated wrapper was changed to create a decoder context with a custom
allocator limiting cumulative context allocations to 262,144 bytes, while
retaining its 1 MiB input, output, and frame-window checks. The same 146
strict cases passed with exit 0 on all three runtimes. A separate direct
context test decoded a 1,032,611-byte frame to 1,048,576 bytes, verified
the result, and rejected a corrupt checksum. It observed one allocation of
95,968 bytes on each runtime. A 1-byte budget rejected context creation,
demonstrating the callback enforces that limit. The initial resource run
failed because the intended nearly incompressible frame exceeded the 1 MiB
input cap; the corrected fixture used a 16 KiB repeated suffix.
The expanded follow-up additionally verified that an incompressible
1,048,614-byte frame is rejected by the input cap and that the strict
wrapper round-trips the corrected frame to the maximum output; all three
runtimes exited 0.

These are session-only prototypes: the allocation callback limits context
allocations routed through it, not all process allocations or stack use.
Inspection of the pinned source found one-shot `ZSTD_decompressDCtx` routes
through frame and block decoding; the streaming window parameter is checked
in a different path. Further call-path analysis and hostile-input evidence
remain necessary before claiming a complete internal-memory bound or closing
T016. The previous `Decompressor.Unwrap` observations remain historical; the
follow-up prototype uses the lower-level context API.

**Additional decoder investigation (2026-12-09 Pacific):** The pinned
ZstdSharp source was examined beyond the top-level decoder. The one-shot
frame path reaches literal and sequence decoding; the context contains fixed
entropy workspace and literal scratch storage. The inspected decompression
files also contain fixed-size stack buffers and static tables outside the
custom allocator, so its 262,144-byte budget is not a bound for all decoder,
runtime, or process memory. Streaming-buffer and dictionary allocation code
exists in the same source, but was not exercised by the prototype's fresh
one-shot, no-dictionary context. This is a partial call-path review, not a
proof that every reachable allocation and stack path is bounded.

**Further allocation review (2026-12-09 Pacific):** The pinned source routes
the fresh decoder context's `sizeof(ZSTD_DCtx_s)` allocation through the
custom allocator. Its one-shot frame path dispatches compressed, raw and RLE
blocks. The decoder belongs to the shared partial static `Methods` class,
whose source also defines fixed tables through `UnsafeHelper.GetArrayPointer`
outside the context allocator, including table declarations outside decoder
files. That helper uses unmanaged `malloc` for the package's net462 and
net8.0 builds selected by the prototype, even when the net8.0 build runs on
a newer runtime. The exact initialization timing, total static allocation,
and full reachable call-path and stack bounds remain unproven; this source
review does not close T016.

An independent source review confirmed that the one-shot API can process
multiple frames and does not enforce the prototype's 1 MiB window limit
itself; the wrapper's single-frame and window prechecks are essential. The
context allocator does not cover static tables, managed allocations, stack,
or runtime costs. Fixed table sizes and stack workspaces are bounded in
principle, but their aggregate initialization costs and maximum reachable
live stack have not been established for the supported targets. The review
ran no new probes. T016 remains open pending reproducible bounds and
hostile-input evidence; the custom allocator is not a total memory cap.

**Resource-bound approach considered (2026-12-09):** For the pinned target and each
runtime asset, inventory the reachable fresh-context, no-dictionary decode
paths and account separately for fixed native and managed static state,
per-context allocations, caller buffers, and fixed stack workspaces. Trace
the allocation routes and maximum simultaneously live stack workspaces,
including malformed and maximum-size frame paths. State concurrency
assumptions and separate runtime/JIT overhead from decoder-controlled costs;
do not infer a process-memory cap from the custom allocator or from observed
high-water measurements.

Use reproducible instrumented probes on all supported runtimes to check the
accounting across raw, RLE, compressed, malformed, checksum, maximum-output,
and hostile-window cases. Measurements corroborate the source analysis but
do not prove an upper bound. T016 closes only if the resulting bounds and
their assumptions satisfy the existing acceptance criteria. If a defensible
bound cannot be established, retain the blocker and present alternatives
such as another decoder or stronger isolation for an explicit decision,
rather than weakening the requirement.

The current receiver expands blocks serially within one receive loop, with
a negotiated block size of 4,096 to 1,048,576 bytes. This is not a limit on
simultaneous receiver invocations or a guarantee about a future decoder.
The out-of-order block dictionary persists across bursts; the negotiated
window limits blocks per burst and its initial capacity, not a demonstrated
total buffered-entry bound. Account for transfer buffering separately from
the proposed per-decode bound.

Existing transport ingestion is another separate cost: clipboard text is
read before the parser checks its 100 MiB UTF-8 envelope limit; Linux reads
the xclip output to completion. The parser then normalizes and extracts
strings and parses JSON, while block base64 length is checked later. The
decoder's proposed input/output limits do not by themselves bound these
earlier allocations or establish a process-wide memory cap.

**Resource-bound continuation (2026-12-09 Pacific):** The session-only
bounded probe was rerun in a fresh process on each supported runtime:
146 strict checks passed with exit 0 on each, and the maximum-output
context test observed one 95,968-byte callback allocation under the
262,144-byte budget. A 1-byte budget rejected context creation.
Target-specific source and compiled-field inspection estimated fixed
`Methods` pointer-table payloads of 1,536 bytes for net8 and 6,257 bytes
for net48 on x64. These are payload estimates, not total allocation or
residency; shared managed arrays, allocation overhead, and other static
state are excluded. A warmed net8 initializer probe observed 9,424 managed
bytes on its first call and zero on a repeated call in one .NET 11 process;
an initial net48 probe failed to resolve the requested
`System.Runtime.CompilerServices.Unsafe` assembly. A fresh Windows
PowerShell 5.1 retry with matching candidate dependencies exited 0 and
observed 17,192 managed bytes for the first initialization and zero on
repeat. These per-thread observations are not retained-size or upper-bound
measurements and exclude native table allocations and other process costs.
The complete reachable allocation and maximum-live-stack bounds remain
unestablished; T016 remains open.

**Instrumented decoder matrix (2026-12-09 Pacific):** A session-only probe
was built with `dotnet build CodecProbe.csproj --configuration Release
--no-restore --nologo --verbosity quiet`; the corrected build exited 0 with
one existing net48 assembly-conflict warning. In fresh processes on each of
the three supported environments, the corrected matrix exited 0 and
reported 10 cases, 0 failures; that count includes a warmup and fixture
diagnostic. Each used the session-only `Run-DecoderResourceMatrix.ps1
-AssemblyDirectory <target-output> -Target <net48-or-net8.0>`, under
Windows PowerShell 5.1, Windows PowerShell 7, or Ubuntu PowerShell 7.
Initial builds failed because of probe compilation errors, and the first
matrix run failed its RLE-fixture assertion before decoder cases; the
session-only harness was corrected before the successful runs.

The raw, RLE, compressed and maximum-output fixtures decoded and matched.
Each accepted case observed a 95,968-byte custom-context allocation and
free, zero live callback bytes afterwards, and zero direct-call managed
allocation after warmup. A corrupt checksum reached the decoder, returned
an error, and freed the context. Bad magic, a truncated footer, and a 2 MiB
window were rejected by wrapper preflight; the hostile window was not
rejected by the decoder itself. These bounded examples do not establish an
exhaustive memory or malformed-input bound. The net8 asset ran on available
.NET 11 hosts, not a .NET 8 host.

The matrix used an exact-size output array. The earlier strict wrapper
instead allocates `expectedLength + 1` then resizes, so at maximum output
its two array payloads can overlap for 2,097,153 bytes, excluding headers,
compressed input, hashes, context and runtime allocations. Static
initialization measurements also varied with the net48 harness and
dependency context: the earlier exact-dependency observation was 17,192
managed bytes, whereas the matrix reported 1,736,760. Neither is a
retained-size or worst-case bound. Fixed stack workspaces were identified,
but their maximum simultaneous live extent and JIT/runtime frames remain
unproven. Complete static and allocation-route accounting and reachable
stack analysis are still needed; T016 remains open.

**Allocation-route continuation (2026-12-09 Pacific):** The pinned-source
review found no additional input-dependent heap allocation in the examined
fresh one-shot raw, RLE, compressed, HUF, FSE and checksum block paths
beyond the custom-allocated context and caller buffers. Other source heap
allocation sites serve streaming or dictionary paths outside this prototype.
This is source tracing, not exhaustive instrumentation of all runtime and
native allocations.

A corrected target-conditional source inventory retained the `Methods`
native table payload estimates of 6,257 bytes for net462 and 1,536 bytes for
net8; a net462-only `BitOperations` polyfill adds 64 bytes. These figures
exclude allocator overhead, temporary initialization objects, other static
state, and runtime costs. An initial net8 inventory was discarded because
its conditional handling was incomplete. A later fresh-process decoder
matrix again exited 0 with 10 reported cases and no failures on each
runtime; the count includes warmup and fixture diagnostics.

Windows PowerShell 5.1 first-initialization observations still differ
substantially between test setups, including an earlier 17,192-byte
observation and a later 1,735,064-byte observation. Neither is a
retained-size or worst-case bound. In a further controlled fresh-process
comparison, the same ZstdSharp binary with exact dependencies measured
17,192 bytes and triggered no resolver event. With newer staged dependencies
and a resolver forwarding an `Unsafe` version request, it measured
1,782,776 bytes; both repeat calls measured zero. Both processes exited 0.
The comparison associates the larger delta with the differing
binding/dependency setup but does not partition resolver, CLR or dependency
costs. T016 remains open for static initialization and other reachable
costs, including exceptions, hashes and CLR/JIT stack, with concurrency and
application buffers accounted for separately.

**Retained static-array inventory (2026-12-09 Pacific):** Fresh-process
reflection of the six `Methods` managed array fields found the same shapes
in the candidate net48 asset on Windows PowerShell 5.1 and the net8 asset
on Windows PowerShell 7/.NET 11: 37 distinct arrays and 223 element slots,
with 3,624 bytes of element payload on x64. This comprises 760 bytes of
managed-reference slots, 32 bytes of native-pointer slots, and 2,832 bytes
of value payload; 57 distinct non-null delegate objects were referenced.
The inventory used the matching candidate dependencies and the session-only
`MethodsArrayInventory.ps1 -AssetDirectory <target-assets> -Target
<net48-or-net8.0>`. An initial aggregation failed after enumeration;
corrected runs exited 0 on both targets.

These are observed retained array payloads, not total static memory. They
exclude array headers and alignment, delegate objects, native pointer
targets, temporary initializer allocations, other type initializers, and
runtime/JIT costs. The previously estimated native table payloads are
separate. A fresh Ubuntu PowerShell 7/.NET 11 inventory of the staged net8
candidate also exited 0 and matched those array totals.

**Explicit stack-workspace review (2026-12-09 Pacific):** For the pinned
source, fresh 64-bit no-dictionary one-shot context, and strict 1 MiB
output/window limits, source call-path analysis supports at most 114 bytes
of simultaneously live explicit `stackalloc` workspace: a 106-byte
sequence-table workspace can call an 8-byte bitstream helper. Other
identified workspaces are sequential or excluded by those assumptions;
without the wrapper limits a 192-byte long-sequence workspace can become
reachable. The previously noted 876-byte HUF statistics workspace belongs
to a compression-side path, not this decoder path.

This is not a total call-stack bound: ordinary locals, JIT frames, inlining,
spills, runtime frames, thread-stack reservations, and other architectures
are not covered. Remaining allocation routes and total stack use are not
established; T016 remains open.

**Scoped allocation accounting (2026-12-09 Pacific):** The remaining
fresh-context initialization, no-dictionary begin and output-continuity
helpers initialize or adjust the existing context without an additional
heap allocation in the reviewed source. Metadata inspection found two
package-defined types with static initializers in the net48 asset
(`Methods` and the `BitOperations` compatibility type), and one in the
net8 asset (`Methods`); external framework and dependency initializers
are not covered.

For a fresh x64 context, one exact frame, no dictionary and the 1 MiB
prototype limits, the source-backed decoder subtotal is one 95,968-byte
context request per simultaneous decode, plus fixed static data and at
most 114 bytes of identified simultaneously live explicit stack workspace.
The reviewed raw, RLE, compressed and error paths did not reveal an
input-sized decoder heap request after preflight. The 262,144-byte
custom-allocator budget applies to its requests, not all memory. Fixed
native table payload estimates are 6,321 bytes for the net48 package's two
types and 1,536 bytes for net8. On an assumed x64 layout with 24-byte array
headers and 8-byte alignment, the 37 retained `Methods` arrays are modeled
at 4,528 bytes; this is not a CLR guarantee and excludes delegates, native
targets and other objects. Initializer temporaries and allocator overhead
are additional.

For output capacity N, the wrapper's output arrays can overlap by up to
`2N + 1` payload bytes; compressed input and expected hash remain separate
caller-owned terms. Hashing, exceptions, external initializers, actual
generated stack frames, runtime costs, concurrent calls and receiver
buffering are not bounded by the decoder subtotal. The source review and
observations do not establish a total process cap or an exhaustive
hostile-input bound. T016 remains open: the remaining question is whether
the target-specific initialization and generated-stack costs can be
bounded sufficiently for the decoder requirement, without treating
application-wide retention or runtime costs as decoder allocations.

**Generated-stack diagnostic (2026-12-09 Pacific):** With tiered
compilation disabled, fresh PowerShell 7 processes on Windows .NET 11.0.1
and Ubuntu .NET 11.0.0 each passed the 146 strict cases and produced
targeted x64 JIT listings for seven decompression methods. Five selected
method prologues on a possible call chain totaled 1,048 bytes on Windows
and 824 bytes on Linux, excluding return addresses. These are sums of
selected compiled prologues, not an observed maximum; they exclude other
calls, runtime frames and alternate JIT settings. Explicitly preparing the
entry point may generate a body even where a caller inlines it.

On Windows PowerShell 5.1/.NET Framework 4.8, the JIT listing request did
not produce output even for a no-inline canary. A separate fresh process
passed the 146 strict cases and read the first 32 bytes of each of the
five explicitly prepared methods in that same process. A narrow
instruction reader reported 1,096 bytes of prologue pushes and stack
adjustments, excluding return addresses. The reader's results for the
Windows .NET 11 sample matched its JIT listings, but it is not a general
disassembler and cannot establish the remaining control flow or maximum
stack. An initial Framework attempt stopped after the public entry
method because its reflection lookup excluded nonpublic methods; the
corrected attempt succeeded. T016 remains open for generated-stack and
initialization bounds on all supported runtimes.

A separate deterministic mutation probe flipped one bit in each of 256
copies of each of four valid frames. On each of the three supported runtimes,
`Run-MutatedProbe.ps1 -AssemblyDirectory <target-output>` exited 0 after
the 146 strict cases and 1,024 mutated cases: 1,023 were rejected and one
was accepted with bytes matching the original SHA-256. The probe treats an
unexpected exception or accepted different bytes as failure. It is not
exhaustive fuzzing or a memory-safety proof. The first build attempt failed
because the downloaded source tree was unintentionally included in the
session project's default compile glob; excluding that tree fixed the build.
The net48 combined-harness build still had the previously recorded
Brotli-related assembly warning.

A separate session-only module package bundled target-specific Zstandard
and resolved dependencies. `Compress-PSResource` built it, and independently
extracted copies imported and round-tripped data on all three runtimes,
each verifying the loaded Zstandard assembly came from the extracted copy.
This tests manual local extraction, not the actual Gallery or bootstrap
installation paths. The current package builder copies only PowerShell
scripts from `Private` and `Public`, and the bootstrap generator likewise
enumerates PowerShell scripts and selected files; neither currently includes
candidate assemblies. A future packaging proposal must update and verify
both paths, include dependency license information, and address loaded
assembly conflicts. T017 remains open.

**Distribution and loading follow-up (2026-12-09 Pacific):** The existing
`Build/New-KlipAroundPackage.ps1 -OutputDirectory <session-output>` completed
on Windows and Ubuntu PowerShell 7 with exit 0; each 1.0.4 archive contained
19 entries and no DLLs. The same build attempt on Windows PowerShell 5.1
exited 1 because `Compress-PSResource` was unavailable; the project's
packaging check is intended to run on PowerShell 7, so this is not a module
compatibility failure. `New-KlipAroundBootstrap -Path <session-output>
-Confirm:$false` generated installers with exit 0 on all three runtimes;
each embedded ZIP contained 12 entries and no DLLs. The current bootstrap
extraction allowlist also rejects DLL paths. Generated installers were not
executed in that generation check.

The separate candidate archive was manually extracted, imported, and
round-tripped offline on all three runtimes, verifying its assembly path.
An actual local-feed `Install-PSResource` into an isolated Ubuntu session
HOME also exited 0 and round-tripped using the installed copy. It was a
prototype package, not the KlipAround package. On Windows, an
`Install-PSResource -Scope CurrentUser -WhatIf` probe still resolved to a
normal user-profile module path despite redirected environment variables;
no Windows package-manager install was attempted. Online installation and
actual Windows offline installation and bootstrap execution remain untested.

In a further Windows local-feed experiment, `Save-PSResource -Name
ZstdCandidate -Version 0.1.0 -Repository T017Offline -Path <session-directory>
-TemporaryPath <session-directory> -TrustRepository` saved the prototype to
an explicit session directory. A fresh process imported the saved module,
round-tripped data, and verified the loaded assembly path and version on
Windows PowerShell 7.7.1 and Windows PowerShell 5.1.26100.9818; both exited
0. The 5.1 process explicitly imported the already-installed PSResourceGet
1.3.1 manifest from the PowerShell 7 module directory. Repository
configuration and temporary output were redirected to session storage.
This tests saving and importing the prototype, not `Install-PSResource`,
bootstrap execution, or a future KlipAround package.

The existing unmodified Linux 1.0.4 bootstrap was subsequently executed
with `HOME` and `TMPDIR` set to a session-only directory on Ubuntu
PowerShell 7.7.0. The wrapper verified the installed manifest and import
path and exited 0. This is a raw baseline, not a future compression package
or a Windows bootstrap installation.

In Windows PowerShell 5.1, one older `System.Runtime.CompilerServices.Unsafe`
assembly coexisted with the candidate's newer assembly in a passing
round-trip; that does not establish general dependency compatibility. On
all three runtimes, preloading the identical ZstdSharp assembly from one
copy and importing another left the first copy bound. Round-trip succeeded,
but the path assertion failed with exit 1. That check did not test different
ZstdSharp versions.

**Different-version collision probe (2026-12-09 Pacific):** The session-only
probe preloaded ZstdSharp.Port 0.9.0 before importing the prototype built
against 0.9.1. The comparison NuGet package passed repository-signature
verification; a paginated GitHub advisory query returned no matching
advisories. These checks do not prove safety or publisher identity. Its
declared source commit was `d8c68e7f166f0abb713bc20c37bb50683b353c86`,
and its package SHA-256 was
`31F5FBEFE99DDB3B280F25CC6EB02210A407BE54915B2A8290EB82D9549E5F37`.

On Windows PowerShell 5.1, the round-trip passed with exit 0 and versions
0.9.0.0 and 0.9.1.0 both listed as loaded. On Windows PowerShell 7, two
fresh-process attempts exited 1 with a 0.9.1.0 assembly-version conflict.
An initial Ubuntu PowerShell 7 run passed with only 0.9.0.0 listed as loaded;
a modified probe that checked the candidate module and wrapper reference
before the round-trip exited 1 with a version conflict. Three further
Ubuntu runs using a different variant that deferred those checks until after
the round-trip also exited 1 with the conflict. The cause of the initial
Ubuntu result is unknown; it must not be discarded or treated as a repeatable
pass. The Windows and Ubuntu net8.0 wrapper and codec files had matching
hashes, and the wrapper referenced ZstdSharp 0.9.1.0. These experiments
cover only one version pair and preload order, not a production loading
strategy or general collision safety. T017 remains open.

An isolated preflight prototype then checked already-loaded ZstdSharp
assemblies, rejected an unexpected version or path, and verified the intended
assembly path before importing the candidate module. On each runtime, the
clean case round-tripped with exit 0; preloaded 0.9.0.0 and preloaded
0.9.1.0 from a different path were rejected before module import with
`GUARD_REJECTED_CONFLICT` and exit 1. The session-only
`Test-CandidateGuard.ps1 -Platform <runtime> -Mode <case>` was run in a
fresh process for each case. This conservative guard is only a prototype:
dependency conflicts, concurrent assembly loads, error handling in the
module, and supported installation paths remain unresolved.

A controlled session-only interleaving checked for a preloaded Zstandard
assembly, then loaded 0.9.0 on another managed thread before loading the
0.9.1 candidate. All probe processes exited 0 after reporting their
observations: Windows PowerShell 5.1 loaded both versions, while Windows and
Ubuntu PowerShell 7 reported `FileLoadException` for the candidate. A
one-time preflight therefore cannot alone rule out this interleaving. This
was not a production loader or transfer test.

A separate Windows PowerShell 5.1 round-trip passed with exit 0 after
preloading System.Memory assembly 4.0.1.2 alongside the candidate's
4.0.2.0. The comparison package's author and repository signatures verified,
and a paginated advisory query returned no matching IDs; neither establishes
safety. Its package SHA-256 was
`10F43DA352A29FB2B3188E4EDD4DCF5100194C8B526E4F61FE2E2B5623775A22`.
This covers only one dependency version pair and preload order.

**Compatible-preload follow-up (2026-12-09 Pacific):** NuGet's public
ZstdSharp.Port version index listed 0.9.1 as the latest release at the time
of the query, so no newer release was available for comparison. No general
minimum-version policy was established.

A session-only exact-version/file-hash guard and compiled helper were tested
in fresh processes on each runtime. In 12 cases, clean loads and preloaded
0.9.1 copies with matching file hashes at another path round-tripped; the
helper confirmed by object identity that it used the preloaded assembly.
Preloaded 0.9.0 was explicitly rejected. In a controlled interleaving, a
managed thread loaded 0.9.0 after the first check: Windows PowerShell 5.1
rejected it on a later rescan, and both PowerShell 7 environments reported a
load conflict converted to an explicit rejection. The matrix exited 0 after
checking all expected outcomes; rejected child cases exited 1. PowerShell 7
helper compilation reported seven CS1701 System.Runtime version warnings per
successful case. The Windows PowerShell 5.1 helper needed explicit local
transitive dependency loads; one earlier attempt failed to resolve
`System.Memory`.

This is not a production loading design or a proof against all concurrent
loads and dependency conflicts. A file hash checks the file currently at a
path, not necessarily the bytes previously loaded into memory, and is not
proof of provenance. The helper tests its own binding and a small codec
round-trip, not the actual module or a transfer. Any reuse policy must
validate actual binding, handle conflicts and dependency versions, and be
tested for each accepted version and supported runtime.

A read-only availability check found neither `WindowsSandbox.exe` nor
`Get-VM` on the current command path. No disposable Windows environment was
established by that check; actual Windows offline installation and bootstrap
execution remain unverified.

A possible distribution approach is to bundle approved, runtime-specific
DLLs and their license notices, explicitly include them in the package and
bootstrap allowlists, and use module-relative loading or reuse a verified
compatible preloaded assembly, with a clear failure for conflicts. This
is a proposal, not an approved design: exact conflict handling, licensing,
version collisions, installation paths, and online/offline validation need
resolution. Separate isolation for incompatible assemblies has not been
tested. T017 remains open.

**Windows shared-host installation follow-up (2026-12-11 Pacific):** The
operator authorized installation on the shared host. A read-only check
found no named isolation tools on PATH and no Windows Sandbox executable or
Hyper-V module at the checked standard paths; optional-feature status
required elevation and remains unknown. No disposable Windows environment
was established.

The session-only `ZstdCandidate` 0.1.0 package was installed from the local
feed with `Install-PSResource -Scope CurrentUser`, without `-Reinstall`,
on Windows PowerShell 7.7.1 and Windows PowerShell 5.1.26100.10248. Each
fresh process exited 0, imported the installed manifest, round-tripped data,
and checked the loaded ZstdSharp 0.9.1.0 identity, installed path and file
hash against the staged candidate. The test refused pre-existing candidate
module folders and redirected repository configuration and temporary files
to session storage. This tests the prototype package on the shared host,
not the future KlipAround package, an online install or a disposable Windows
environment.

The existing unmodified raw 1.0.4 bootstrap was also executed in Windows
PowerShell 5.1 CurrentUser without `-Force`; it exited 0 and the installed
manifest and imported module path matched. The test refused an existing
WindowsPowerShell KlipAround module folder. The existing PowerShell 7
KlipAround 1.0.4 installation was not replaced. This raw baseline contains
no candidate DLLs and does not validate a future candidate-bearing
bootstrap. Both prototype installations and the new raw baseline remain
on the shared host for operator-directed cleanup.

A separate session-only candidate-bearing bootstrap adapted the current
installer template to a distinct test-module name and an explicit DLL
allowlist. Its 12-entry payload had SHA-256
`75C4781EF61CC42E0DA5BE7370A47BFD354D177DD4F45AABA56DEC3A11782D49`
and a placeholder license identifying it as non-distributable. On the
operator-approved shared Windows host, fresh Windows PowerShell
5.1.26100.10248 and PowerShell 7.7.1 processes each installed the test
module to their respective CurrentUser paths, round-tripped data, and
verified the loaded ZstdSharp 0.9.1.0 path and staged file hash; both
exited 0. Ubuntu PowerShell 7.7.0 did the same under a session-only HOME
and exited 0. Existing test-module folders were rejected without
replacement. The two Windows test installations remain for
operator-directed cleanup.

This adapted prototype demonstrates a possible bundled-DLL installation
path, not the future KlipAround bootstrap, a license review, arbitrary
assembly-conflict safety, or online installation. On Windows, .NET 8–11
runtimes and PowerShell aliases were found; this does not establish that
earlier PowerShell 7 versions are available or supported by the selected
asset. The Ubuntu `dotnet` command was not on PATH. T017 remains open for
the production distribution approach and outstanding runtime and
installation evidence.

**Native Linux baseline (2026-12-09 Pacific):** With explicit operator
approval, a temporary Linux user, mount, PID and network namespace used a
private Xvfb display, an isolated X11 socket, and a disposable tmpfs/chroot
containing copies of the test module and runtime. It did not expose host
clipboard or X11 sockets; the environment and display were discarded when
the test process exited. The session-only command ran Pester 6.2.0 with
`KLIPAROUND_TEST_REAL_CLIPBOARD=1`, selecting the native clipboard probes and
`*Multi-file transfer*`. It exited 1: 27 passed, 1 failed, 0 skipped, and
125 not run. The native clipboard round trip and the boundary-sized native
transfer passed. The inaccessible-display case failed because the write
reported a broken pipe instead of the expected `xclip failed` message.
This failure was observed twice; no compression implementation was involved.
An earlier isolated run aborted before completion because the disposable
environment was missing an OpenSSL dependency; it was corrected for this run.
This is a filtered baseline, not a full suite, a compression test, or evidence
of Windows native clipboard or RDP behavior.

**Linux error diagnosis (2026-12-09 Pacific):** A second disposable private
X11 experiment compared the existing adapter with a session-only candidate
in a copied module. On an inaccessible display, each reported `xclip failed`
for 20 of 20 one-byte writes and 20 of 20 256-byte writes. With 4 MiB writes,
the existing adapter reported broken pipe in all 20 attempts while the
candidate reported `xclip failed` in all 20. Both copies passed four selected
Pester cases, with 149 not run, no skips and exit 0; this later filtered
baseline did not reproduce the earlier small-write failure.

The candidate captures stdin write/close errors, waits for the child, reports
a nonzero exit and stderr first, and otherwise rethrows the input error.
Fake-child probes checked a failing child, a successful child with a broken
pipe, and a stalled child; all candidate assertions passed in the exit-0
harness. The existing timeout budget covers the asynchronous write and later
waits but synchronous close has no independent timeout; the close-only error
path was not independently forced. The candidate was not applied to
production, and full validation remains outstanding.

A broader run of the same candidate in a disposable private-X11 environment
selected the native clipboard cases and `*Multi-file transfer*`. It exited 0
with 30 passed, 0 failed, 0 skipped, and 123 not run, including the native
boundary transfer and four legacy direction/authentication pairings.
Inaccessible-display writes reported `xclip failed` in 20 of 20 attempts at
each of 1 byte, 256 bytes, and 4 MiB. Fake-child checks for nonzero exit,
successful exit with a broken pipe, and timeout also passed. This is filtered
evidence for a disposable copy, not a production fix, full suite, compression
test, or Windows native/RDP validation; the close-only and synchronous-close
limitations above remain.

The existing raw compatibility baseline was also run on Ubuntu PowerShell
7.7.0 with `KLIPAROUND_TEST_REAL_CLIPBOARD=0` using
`.\Build\Invoke-KlipAroundTests.ps1 -RequireLegacyCompatibility
-FullNameFilter '*Multi-file transfer*' -OutputDirectory <session-report-directory>`.
It exited 0: 25 passed, 0 failed, 1 native clipboard case skipped, and 127
not run. All four 1.0.4/checkout direction and authentication pairings
passed. The retained package SHA-256 matched the expected
`B5480D65C6FD5AC700CF1661D502C5C2AC2FDE0DA9ADE1E3365D28E231A24063`.
This filtered raw baseline does not exercise a compression negotiation
prototype or count as a full suite.

An unfiltered pre-compression baseline on Ubuntu PowerShell 7.7.0 used the
same Pester configuration shown under Windows readiness checks below, with
`KLIPAROUND_TEST_REAL_CLIPBOARD=0` and
`KLIPAROUND_REQUIRE_LEGACY_PACKAGE=1` in the process environment. It exited
0 with 142 passed, 0 failed, 11 skipped, 0 inconclusive, and 0 not run.
This is not a full passing result: native and platform-specific skips are
not passes, and it does not exercise candidate compression.

**Candidate screening (2026-12-09 Pacific):** A session-only, in-memory
comparison used `ZstdSharp.Port` 0.9.1, `K4os.Compression.LZ4.Streams` 1.3.9,
and `Brotli.NET` 2.1.1. Windows PowerShell 5.1.26100.9818 and Windows
PowerShell 7.7.1 each passed 42 Zstandard, 42 LZ4, and 39 Brotli checks;
the Windows PowerShell 5.1 harness used a process-local assembly resolver.
The initial Ubuntu PowerShell 7.7.0 run passed 22 Zstandard and 22 LZ4 checks,
but Brotli failed to load `libdl.so`. After adding a test-only resolver and
expanding the cases, the Linux run passed 42 Zstandard, 42 LZ4, and 39
Brotli checks. This workaround is not a production loading solution.

The test harness combined codec APIs with explicit frame-boundary checks
(including a test-only LZ4 parser) and a SHA-256 comparison of output bytes.
It tested selected truncations and corruptions, trailing and concatenated
frames, output limits, and 1-byte and 1-MiB boundaries; it did not prove
internal decoder/window memory bounds. Length and SHA-256 mismatch cases
compared the output with an expected fixture in the test harness; they did
not validate the module's block-checksum or rejection paths. On a 128-KiB
repetitive text fixture, representative one-block UTF-8 envelope sizes were
175,233 bytes raw,
653 Zstandard, 1,368 LZ4, and 626 Brotli. Random and already-compressed-like
fixtures favored raw fallback. These are isolated samples, not end-to-end
transfer or native clipboard measurements.

NuGet repository-signature verification succeeded, and NuGet audit and queries
for the 13 resolved package versions returned no matching known advisories.
This is not proof of safety or publisher identity. The combined .NET Framework
test build reported an unresolved `System.Runtime.InteropServices.RuntimeInformation`
assembly-version warning. The harness and detailed outputs are session-only,
not checked-in reproducible tests; no production codec was implemented.

**Additional feasibility probe (2026-12-09 UTC):** A raw `DeflateStream`
probe removed the final byte from a GZip member's DEFLATE payload. On Windows
PowerShell 5.1.26100.9818 it returned no decoded bytes without an exception;
on PowerShell 7.7.1 it returned all 47 original bytes without an exception.
The complete stream returned all 47 bytes on both. Both runtimes expose no
public completion-status property on `DeflateStream`. Therefore output length
and checksum alone cannot establish that the raw DEFLATE stream reached its
final block. This probe does not prove that no strict built-in approach exists;
the original GZip task T001 was later withdrawn.

**Additional built-in API probes (2026-12-09 UTC):** A session-only PowerShell
probe wrapped the same 47-byte sample's raw DEFLATE payload in a ZIP entry,
then removed its final compressed byte while retaining the original
uncompressed length and CRC. `ZipArchive` accepted the complete entry and
returned the original 47 bytes on both Windows runtimes. It also read the
truncated entry without an exception: PowerShell 7 returned all 47 original
bytes, while Windows PowerShell returned zero bytes. This case rules out
relying on `ZipArchive` alone to establish DEFLATE completion on both runtimes.

On both runtimes, valid GZip streams made from the same 320-byte input with
`Optimal` and `NoCompression` settings differed in length but decoded to the
same input. Recompressing and comparing bytes would therefore reject valid
representations. A public API inspection found no completion-related
`DeflateStream` method or property on either runtime. These are limited
feasibility probes, not a proof that no dependency-free strict validator exists.
No native clipboard was used.

**Compatibility-runner validation (2026-12-09 UTC):**

- With `KLIPAROUND_TEST_REAL_CLIPBOARD=0`, ran the following on Windows
  PowerShell 5.1.26100.9818 and Windows PowerShell 7.7.1:

  ```powershell
  .\Build\Invoke-KlipAroundTests.ps1 -RequireLegacyCompatibility -FullNameFilter '*Multi-file transfer*' -OutputDirectory <session report directory>
  ```

  Each filtered run exited 0 with 25 passed, 0 failed, 1 skipped (the
  disabled native Linux case), and 127 not run; all four required 1.0.4
  pairings passed. The report directory above is a sanitized placeholder.
- `Invoke-Pester -Path .\Build\Invoke-KlipAroundTests.Tests.ps1 -CI` passed
  seven tests on each Windows runtime. The first Windows PowerShell attempt
  failed because the runner could not discover Pester by name; the successful
  rerun added the existing Pester module directory to the process module
  path. A filtered run excluding the legacy cases was rejected as required.
  These results cover simulated transfers only, not the full suite or native
  clipboard/RDP.
- A later recheck used the same strict `*Multi-file transfer*` command and a
  separate session report directory on each Windows runtime. Each run exited
  0 with 25 passed, 0 failed, 1 disabled native Linux case skipped, and 127
  not run; all four required legacy pairings passed. An initial `*Legacy*`
  filter selected other tests rather than the parameterized transfer cases;
  strict mode rejected the run. The first Windows PowerShell matrix attempt
  also failed to find Pester; setting its module path inside that process
  fixed the rerun.

**Windows readiness checks (2026-12-09 UTC):** In fresh processes with
`KLIPAROUND_TEST_REAL_CLIPBOARD=0`, ran the unfiltered module suite on both
Windows runtimes using:

```powershell
Import-Module Pester -RequiredVersion 6.2.0 -ErrorAction Stop
$config = New-PesterConfiguration
$config.Run.Path = '.\Tests\KlipAround.Tests.ps1'
$config.Run.Exit = $true
Invoke-Pester -Configuration $config
```

PowerShell 7.7.1 reported 143 passed, 0 failed, 10 skipped, and 0 not run;
Windows PowerShell 5.1.26100.9818 reported 142 passed, 0 failed, 11 skipped,
and 0 not run. Both exited 0; Windows PowerShell used the existing Pester
module directory in its process-local module path. These are pre-compression
Windows results, not evidence of the future feature or native transfer behavior.

In PowerShell 7, `Invoke-ScriptAnalyzer -Path . -Recurse -Settings
.\PSScriptAnalyzerSettings.psd1 -Severity Error -ErrorAction Stop` reported
zero errors. The contributor-documented Pester configuration for
`.\Build\New-KlipAroundPackage.Tests.ps1` reported 2 passed, 0 failed,
0 skipped, exit 0. At that time, Linux native validation was limited by the
inaccessible-display failure recorded above; see the later fix below. Windows native
two-process/RDP validation and compression benchmark comparisons were
unverified; see the later RDP test below.

**Windows native clipboard probe (2026-12-18 UTC):** With explicit operator
approval, ran `Test-KlipAroundTransport -ProbeClipboardBytes 4096
-NoRestoreClipboard` after importing the checkout module in Windows PowerShell
7.7.1 Core and Windows PowerShell 5.1.26100.10248 Desktop. Both exited 0 and
reported `Succeeded=True`, `RoundTripMatch=True`, and 4,096 bytes written and
read in the `Console` session (`IsRemoteDesktop=False`). Each probe left its
payload on the system clipboard; the PowerShell 5.1 probe ran last. This
verifies same-session Windows text clipboard read/write only, not a
two-process file transfer, cross-session sharing, or RDP.

**Reusable Linux test image (2026-12-18 UTC):** With operator approval,
WSLC built a local image containing PowerShell 7.5.0, Pester 6.2.0, Xvfb,
and xclip. A disposable `wslc run --rm --pull never --network none` invocation
imported Pester and found both executables, exiting 0. The image is retained
for future tests; the build recipe and isolation prerequisites are documented
in the [contributor guide](../../../CONTRIBUTING.md#reusable-wslc-test-image).
This offline tool check did not start Xvfb, verify clipboard isolation, or run
a native clipboard test or transfer.

**WSLC native clipboard tests (2026-12-18 UTC):** With explicit operator
approval, created a dedicated container from that image with network mode
`none` and copied only the checkout module, runtime assets, and tests into it.
Inspection showed no configured mounts, host display variables, WSLg mount,
or existing X11 sockets. A private Xvfb display was started with TCP
listening disabled. The session-only harness ran
`wslc exec kliparound-native-def21541 sh /work/run-native.sh`, selecting the
two native clipboard cases and the multi-file transfer group. Pester 6.2.0
on PowerShell 7.5.0 reported 23 passed, 1 failed, 4 skipped, and 239 not run;
the command exited 1. The native clipboard round-trip and native boundary
file transfer passed. The inaccessible-display case failed because a broken
pipe was reported instead of the expected `xclip failed`, reproducing the
previously recorded failure. The four legacy cases were skipped because the
legacy package was not copied into the container. Other selected transfer
cases use simulated clipboard transport.

A separate session-only harness ran
`wslc exec kliparound-native-def21541 sh /work/two-process.sh` with a fresh
private Xvfb display. Sender and receiver ran in distinct PowerShell processes
for each mode. A repetitive 20,400-byte file had matching SHA-256 hashes after
both transfers. The sender's test-only wrapper recorded five Zstandard blocks
in the compressed run and five raw blocks in the `-NoCompression` control;
both endpoint pairs exited 0 and the harness exited 0. Only block encoding
metadata was recorded, not clipboard envelopes. This is a local Linux
two-process test, not Windows, RDP, cross-desktop, or full-suite validation.
An initial shell invocation failed on CRLF line endings; after correction,
the first Pester filter selected only the two probe cases, and a later
attempt stopped before testing because the previous Xvfb run had left an
empty socket directory. The final runs above used a corrected filter and
checked for an existing socket instead. The dedicated container was stopped
and removed; the reusable image remains.

**Linux clipboard error fix (2026-12-18 UTC):** The adapter now defers
standard-input I/O errors until after checking the child exit status and
stderr; a successful child does not suppress the input error. The original
adapter failed a new fake-child regression because a broken pipe masked
exit 42 and stderr. An initial fix using the deepest exception type also
failed because the Linux exception chain contains an `IOException` wrapping
a socket exception; checking the chain corrected it. The five focused
fake-child cases passed on Linux, including nonzero and zero child exits,
stalled reads and writes, and closed input followed by a stalled child
(0 failed, 0 skipped, 265 not run; exit 0).

With operator approval, a disposable WSLC container had networking disabled,
no configured mounts, no inherited display, X11 socket, or WSLg mount, and
used a private Xvfb display with TCP disabled. The session-only
`wslc exec kliparound-linux-fix-check sh /work/run-native.sh` invocation
passed the inaccessible-display case, native clipboard round trip, and native
boundary-file transfer. The filtered run reported 24 passed, 0 failed,
4 skipped, and 242 not run, exit 0; the four legacy cases were skipped
because the package was not copied into the container. Other selected
transfer cases were simulated. Separate inaccessible-display writes
reported `xclip failed` in 20 of 20 attempts at each of 1, 256, and 4,194,304
bytes. The test container was removed.

The targeted clipboard selections on Windows PowerShell 7 and 5.1 passed
15 and 14 tests respectively, with 12 and 13 skipped and 243 not run each;
Linux-specific tests were among the skips. PowerShell 7 errors-only analysis
reported zero errors and packaging passed 2 of 2. A close-only I/O failure
was not independently forced, and synchronous input close has no independent
timeout. This filtered evidence does not establish a full runtime matrix or
Windows native two-process behavior.

After the fix, full module-suite runs with native clipboard opt-in disabled
completed on both Windows runtimes. PowerShell 7 passed 255 tests and skipped
15; Windows PowerShell 5.1 passed 256 and skipped 14. Both had zero failures
and zero filtered tests and exited 0. Skips include platform-specific and
opt-in cases; these results do not replace the native tests above.
An initial Linux full-suite attempt was stopped after bootstrap cases failed
because the disposable copy omitted the license and notice files. The retry
included those files and the about help. With native clipboard opt-in disabled,
PowerShell 7.5.0 in a network-disabled disposable container passed 257 tests,
skipped 13, failed 0, and filtered 0; it exited 0. The container was removed.

**Linux input-close follow-up (2026-12-18 UTC):** Input-pipe closure now runs
on a thread-pool worker; the caller waits using the remaining clipboard timeout
and stops a still-running child on timeout. A blocked operating-system close
cannot itself be forcibly cancelled. A synthetic blocked-pipe test confirmed
that stopping its child released the close worker in that scenario, but this
is not proof that every operating-system stall will unblock.

The Linux focused close and subprocess selection passed 11 tests, failed 0,
skipped 0, and did not run 265 (exit 0). It covered buffered-data flushing,
real blocked-pipe cleanup, close-only I/O and unexpected failures, child
error precedence, and a stalled close. Before implementation the new cases
failed because the close helper did not exist. The first blocked-pipe test
attempt failed because its writer used autoflush; disabling autoflush for
that synthetic setup produced the intended blocked-close scenario.

With explicit approval, an isolated disposable WSLC container with a private
Xvfb display ran `wslc exec kliparound-close-check sh /work/run-native.sh`.
The inaccessible-display case, native clipboard round trip, and native
boundary-file transfer passed. The filtered run passed 28, failed 0,
skipped 0, and did not run 246 (exit 0); the broader selection also included
simulated transfer and legacy cases. The temporary container was removed.
The targeted Windows PowerShell 7 and 5.1 clipboard selections passed 16
and 15 tests, with 17 and 18 skipped and 243 not run respectively. The
PowerShell 7 errors-only analyzer reported zero errors and packaging passed
2 of 2. With native clipboard opt-in disabled, full module-suite runs passed
256 and skipped 20 on Windows PowerShell 7, passed 257 and skipped 19 on
Windows PowerShell 5.1, and passed 263 and skipped 13 on Linux PowerShell
7.5.0. All three had zero failures and zero filtered tests and exited 0.
The Linux suite used a disposable network-disabled container that was removed.
Platform and opt-in skips are not native clipboard or Windows two-process
evidence.

**Windows-to-container RDP transfers (2026-12-18 UTC):** With explicit
operator approval to overwrite the Windows host clipboard without restoration,
used a disposable WSLC container with xrdp 0.9.24, xorgxrdp 0.9.19, and
xclip 0.13. Its RDP port was published to host loopback, with no configured
host mounts. The operator connected the Windows RDP client with clipboard
redirection and confirmed competing clipboard activity was paused. The Linux
endpoint used the RDP session's own Xorg display; the opt-in Linux native
tests were not run on that display. Synthetic marker checks verified
clipboard redirection in both directions.

A separate session-only PowerShell harness ran a 21,000-byte repetitive test
file from Windows PowerShell 7.7.1 to Linux PowerShell 7.5.0 and in the
reverse direction, with a 4,096-byte block size and window size 1. For each
direction it ran both opportunistic compression and `-NoCompression`.
All four transfers completed with both endpoints exiting 0 and matching
SHA-256 hashes. A test-only sender wrapper recorded six Zstandard blocks in
each compression run and six raw blocks in each control. The harness exited
0. It recorded block encoding metadata, not clipboard envelopes.

This tests one local Windows-client-to-xrdp configuration, without KlipAround
message authentication, and is not a benchmark, a full runtime matrix, or proof
of
general RDP compatibility. Windows PowerShell 5.1 and other RDP clients and
servers were not tested. An initial version-query command had a PowerShell
quoting error; the corrected query reported the versions above. The RDP
container was stopped and removed. The local xrdp test image remains, as
does the previously built private-X11 test image.

**RDP fixture reproducibility (2026-12-18 UTC):** Saved the
RDP image recipe (subsequently replaced by the
[unified recipe](../../../Build/LinuxTest.Containerfile)), the
[endpoint fixture](../../../Build/RdpClipboardEndpoint.ps1), and the
[operator procedure](../../../CONTRIBUTING.md#windows-to-container-rdp-transfer-test).
The documented build completed using cached layers:

```powershell
wslc build --file .\Build\RdpClipboard.Containerfile --tag kliparound-rdp-test:local .\Build
```

A disposable setup-check container had no
configured host mounts, published its RDP port on loopback, started xrdp,
accepted a loopback TCP connection, imported the copied module, and parsed
the fixture; it was removed without an RDP login or clipboard access.

The [mock-based fixture tests](../../../Build/RdpClipboardEndpoint.Tests.ps1)
passed 5 of 5 with no skips in fresh Windows PowerShell 5.1 and PowerShell 7
processes and in a disposable Linux container with networking disabled.
They check sender encoding markers, receiver mode, and invalid inputs without
accessing a clipboard. An initial manual invalid-input check used a
nonexistent exception type and failed; the corrected check passed. The saved
fixture has input guards absent from the session-only harness used in the
live test above. No new live RDP transfer was run with the saved fixture, so
these checks do not extend the earlier native transfer evidence.
Both Windows runtimes passed source manifest validation and import.
PowerShell 7's contributor-documented PSScriptAnalyzer errors-only check
reported zero errors, and the package test file passed 2 of 2 tests. The
focused compression block-size run passed 11 tests with 256 not run; it is
not full-suite evidence.

**Dual-role RDP image setup (2026-12-19 UTC):** Built
`kliparound-rdp-golden-pwsh76:local` using:

```powershell
wslc build --file .\Build\RdpGolden.Containerfile --build-arg NATIVE_IMAGE=kliparound-pwsh76-test:local --tag kliparound-rdp-golden-pwsh76:local .
```

The resulting image ID was
`sha256:cff5cb03f230e63387e4c67c3567b14c70d506af61ebb2d351d2a9e863bd5b60`;
it used PowerShell 7.6.0, xrdp 0.9.24, xorgxrdp 0.9.19, and FreeRDP 2.11.5.
Repository package versions are not pinned. The image includes the module,
codec assets, and endpoint fixture from the build checkout.

Network-disabled disposable containers verified manifest import, fixture
parsing, a Zstandard codec round-trip, absence of baked xrdp TLS and legacy
RSA keys, and FreeRDP startup on private Xvfb without accessing a clipboard.
Two separate disposable server instances generated their own TLS and legacy
keys, had different TLS certificate fingerprints, and started xrdp with
loopback TCP readiness. Initial setup-check commands failed due to quoting,
an immediate readiness check, and CRLF input to a shell command; corrected
checks passed. The endpoint's mock-based Pester checks passed 5 of 5 with no
skips on PowerShell 7 on Windows. No RDP login, redirected clipboard, or file
transfer was tested. The image does not establish isolation of a future
connected test, and no existing production gate is closed.

**Linux-to-Linux RDP transfer (2026-12-19 UTC):** With explicit operator
approval for native clipboard use and real transfers, two disposable
containers used `kliparound-rdp-golden-pwsh76:local` (image ID recorded
above). Both ran PowerShell 7.6.0 on .NET 10.0.5. A dedicated internal
network contained only the two test containers at the pre- and post-test
checks; neither had configured host mounts, published ports, inherited
display variables, WSLg access, or a host X11 socket. The client used
FreeRDP 2.11.5 on an Xvfb display with X authentication and TCP disabled.
The server used xrdp 0.9.24 and its Xorg session with xorgxrdp 0.9.19.
The client pinned the freshly generated server TLS certificate; the
temporary RDP account password was passed through standard input. No host
clipboard or host RDP forwarding was used. The opt-in Linux native tests were
not run on the RDP display.

Synthetic clipboard markers passed in both directions. The saved
`Build/RdpClipboardEndpoint.ps1` fixture then transferred a 21,000-byte
synthetic file in each direction, first in raw mode and then in compressed
mode. All eight endpoint processes exited 0 and all four destination
SHA-256 hashes matched. The two raw cases each recorded six raw blocks;
the two compressed cases each recorded six Zstandard blocks. Each used a
4,096-byte block size, window 1, and no KlipAround authentication.

Setup, endpoint launches, and checks used session-only `wslc` commands;
there is no saved end-to-end automation harness. One initial isolation
assertion incorrectly counted an empty PowerShell property collection; the
corrected checks passed. An Xvfb startup command remained attached and was
stopped; the private display was then verified independently. The
containers and dedicated network were removed after the run. This is one
configuration, not a benchmark, strict legacy-interoperability test, or
general RDP certification. T015, T017, and T019 remain open.

**Unified Linux test image (2026-12-19 UTC):** Replaced the three image
recipes with the [parameterized Linux test recipe](../../../Build/LinuxTest.Containerfile).
Using the 7.6.0 archive and SHA-256 in the matrix below, the documented
PowerShell 7.6 build completed as image
`sha256:94321472e4a75d3861153a0c46fc19bd83290b3422293b2e0675135a7229cdb1`.
The archive layer was cached from the previously verified build. Offline
checks confirmed PowerShell 7.6.0, Pester 6.2.0, manifest import, required
X11/RDP tools, a locked test account, and no baked server keys. A separate
container generated fresh keys and started xrdp and sesman.

With explicit approval, an isolated network-disabled container used private
Xvfb with TCP disabled and ran the unfiltered module suite with native
clipboard tests enabled: 263 passed, 0 failed, 18 skipped, and 0 not run.
The 1.0.4 package was not copied into that container. An additional focused
probe passed two tests, but an attempted third selector did not select the
parameterized native transfer case and was not counted as transfer evidence.
Two isolated Linux RDP containers using the image passed clipboard markers
both ways and one client-to-server raw synthetic transfer, with both
endpoints exiting 0, matching hashes, and six raw blocks. An initial
transfer failed because `wslc exec -d` waited for the receiver; concurrent
endpoint processes corrected it. This is not a full RDP matrix or Windows
clipboard validation.

On Windows PowerShell 7, endpoint fixture and package tests passed 7 of 7;
PSScriptAnalyzer reported zero errors. Other runtime/base combinations were
not rebuilt with the unified recipe.

**Linux test runner (2026-12-19 UTC):** The
[WSLC runner](../../../Build/Invoke-LinuxContainerTests.ps1) ran the
PowerShell 7.6 image above with explicit approval for native probes and
synthetic transfers. The full module suite passed 263, failed 0, skipped 18,
and did not run 0; the optional legacy package was not copied. The runner
removed its disposable container. A separate simulated-only runner invocation
passed 260, failed 0, skipped 21, and did not run 0; the optional legacy
package was not copied and the container was removed. Its five mock-based
safety cases passed in fresh Windows PowerShell 5.1 and PowerShell 7 processes;
PowerShell 7's package tests passed 2 of 2 and PSScriptAnalyzer reported zero
errors.
An initial Windows PowerShell test invocation could not find Pester on its
module path; importing the already installed Pester manifest by path passed.

**Linux-to-Linux RDP runner (2026-12-19 UTC):** With explicit approval for
clipboard use and synthetic transfers, the
[RDP runner](../../../Build/Invoke-LinuxRdpTests.ps1) used two disposable
PowerShell 7.6 containers from the image above on an internal network.
Clipboard markers passed in both directions. Raw and compressed transfers
passed in both directions: all eight endpoint exits were zero, all hashes
matched, and each transfer recorded six blocks. Raw transfers contained only
raw blocks; each compressed transfer contained at least one Zstandard block.
The runner pinned a fresh server certificate and removed both containers and
the network. An initial runner invocation failed before connection because a
PowerShell function interpreted `-in` as a parameter; the corrected run
passed. This is one Linux-to-Linux configuration, not Windows or general RDP
certification.

The two RDP runner safety tests and five private-Xvfb runner safety tests
passed in fresh Windows PowerShell 5.1 and PowerShell 7 processes. On
PowerShell 7, the combined safety, RDP fixture, and package tests passed
14 of 14; PSScriptAnalyzer reported zero errors.

**Linux PowerShell 7.7 harness validation (2026-12-19 UTC):** The unified
recipe built `kliparound-linux-pwsh77:local` from the pinned Ubuntu 24.04 base
and the 7.7.0 archive/hash in the matrix below. The resulting image was
`sha256:a2f80c558928a7906d0d30a9cf6d8a284ae13f5f4fe52738b58ef48d9985ee9b`.
The image contains the module and fixture from source commit
`12bccd2622f93b50c8e15747496d653ff3a5f054`. It reported PowerShell 7.7.0,
.NET 11.0.0, Ubuntu 24.04.1, Pester 6.2.0, xclip 0.13-3,
Xvfb 2:21.1.12-1ubuntu1.9, xrdp 0.9.24-4ubuntu0.1,
xorgxrdp 1:0.9.19-1, and FreeRDP 2.11.5+dfsg1-1build2.
Manifest validation/import passed; the account was locked and baked server
keys were absent.

The following commands ran from the repository root. The optional 1.0.4
package was included and its SHA-256 matched
`B5480D65C6FD5AC700CF1661D502C5C2AC2FDE0DA9ADE1E3365D28E231A24063`.
The simulated and native suites used separate network-disabled containers;
native probes and synthetic transfers had explicit operator approval and used
private Xvfb without host clipboard or RDP forwarding.

```powershell
wslc build --file .\Build\LinuxTest.Containerfile --build-arg POWERSHELL_ARCHIVE_URL=https://github.com/PowerShell/PowerShell/releases/download/v7.7.0/powershell-7.7.0-linux-x64.tar.gz --build-arg POWERSHELL_ARCHIVE_SHA256=c89d9c682d2c403dfe726f3df948e359675235a5bd6fab535776de69729ca0cb --tag kliparound-linux-pwsh77:local .
pwsh -NoLogo -NoProfile -File .\Build\Invoke-LinuxContainerTests.ps1 -Image kliparound-linux-pwsh77:local -LegacyPackagePath .\artifacts\KlipAround.1.0.4.nupkg
pwsh -NoLogo -NoProfile -File .\Build\Invoke-LinuxContainerTests.ps1 -Image kliparound-linux-pwsh77:local -LegacyPackagePath .\artifacts\KlipAround.1.0.4.nupkg -NativeClipboard -ApproveClipboardUse
pwsh -NoLogo -NoProfile -File .\Build\Invoke-LinuxRdpTests.ps1 -Image kliparound-linux-pwsh77:local -ApproveClipboardUse
```

Build exit: 0. Simulated suite: 268 passed, 0 failed, 13 skipped, 0 not run;
exit 0. Private-Xvfb suite: 271 passed, 0 failed, 10 skipped, 0 not run;
exit 0, including the native file-transfer case. RDP runner exit: 0;
all four raw/compressed transfers passed in both directions, all eight
endpoint exits were zero, hashes matched, and each recorded six blocks.
Raw runs contained only raw blocks; compressed runs included Zstandard.
The RDP test used two containers on an internal network, no published ports,
and a fresh pinned server certificate. All disposable containers and the RDP
network were removed. This is not general RDP certification, Windows native
validation, or a fresh strict legacy-runner result.

Initial module-suite attempts exited 1 before tests: the harness bound
`mkdir -p` as a PowerShell parameter; after correcting argument forwarding,
WSLC rejected copying to a nonexistent destination filename. Copying into the
existing directory and renaming separately fixed both issues in `eb6072d`.
The regression/safety tests passed 6 of 6 on Windows PowerShell 5.1 and
PowerShell 7; package tests passed 2 of 2 on PowerShell 7 and the
contributor-documented analyzer gate reported zero errors. The successful
module-suite retries emitted PowerShell 7.7 warnings that `NoTypeInformation`
is obsolete; these did not fail tests and were not changed in this task.

**Linux PowerShell 7.5 harness validation (2026-12-19 UTC):** The unified
recipe built `kliparound-linux-pwsh75:local` directly from its default pinned
PowerShell 7.5 Ubuntu 24.04 base, without an archive override. Image ID:
`sha256:f67e7b1ee13e358aba569e00826a5b36d744862d18911d4e4e215c57d6f1ee80`.
Module and fixture inputs came from source commit
`62137395f9581693bcebe205760b9e07826122f8`. Startup checks reported PowerShell
7.5.0, .NET 9.0.1, Ubuntu 24.04.1, Pester 6.2.0, xclip 0.13-3,
Xvfb 2:21.1.12-1ubuntu1.9, xrdp 0.9.24-4ubuntu0.1,
xorgxrdp 1:0.9.19-1, and FreeRDP 2.11.5+dfsg1-1build2.
Manifest validation/import passed; the account was locked and baked server
keys were absent.

These commands ran from the repository root. The optional 1.0.4 package was
included in both module suites and its SHA-256 matched
`B5480D65C6FD5AC700CF1661D502C5C2AC2FDE0DA9ADE1E3365D28E231A24063`.
Native clipboard probes and synthetic transfers had explicit operator
approval. The module suites used separate network-disabled containers;
native tests used private Xvfb without host clipboard or RDP forwarding.

```powershell
wslc build --file .\Build\LinuxTest.Containerfile --tag kliparound-linux-pwsh75:local .
pwsh -NoLogo -NoProfile -File .\Build\Invoke-LinuxContainerTests.ps1 -Image kliparound-linux-pwsh75:local -LegacyPackagePath .\artifacts\KlipAround.1.0.4.nupkg
pwsh -NoLogo -NoProfile -File .\Build\Invoke-LinuxContainerTests.ps1 -Image kliparound-linux-pwsh75:local -LegacyPackagePath .\artifacts\KlipAround.1.0.4.nupkg -NativeClipboard -ApproveClipboardUse
pwsh -NoLogo -NoProfile -File .\Build\Invoke-LinuxRdpTests.ps1 -Image kliparound-linux-pwsh75:local -ApproveClipboardUse
```

Build exit: 0. Simulated suite: 268 passed, 0 failed, 13 skipped, 0 not run;
exit 0. Private-Xvfb suite: 271 passed, 0 failed, 10 skipped, 0 not run;
exit 0, including native file transfer. RDP runner exit: 0; all four
raw/compressed transfers passed in both directions, all eight endpoint exits
were zero, hashes matched, and each recorded six blocks. Raw runs contained
only raw blocks; compressed runs included Zstandard. The RDP pair used an
internal network, no published ports, and a fresh pinned server certificate.
All disposable containers and the RDP network were removed. No retries or
code changes were needed.

At the time of this validation, PowerShell 7.5 remained best effort under
the then-current support policy. These
results do not establish Windows behavior, general RDP certification, or a
strict legacy-runner result. Analyzer and packaging checks were not rerun for
this documentation-only evidence update; no module code or validation tooling
changed.

**Subsequent operator support decision (2026-12-19 UTC):** Based on the
completed Linux 7.5 validation above, the operator designated PowerShell 7.5
supported on Linux and best effort on Windows. This supersedes the
best-effort classification recorded at the time of that validation. It does
not extend earlier partial production approvals or close T017/T019; Linux
7.5 distribution/loading coverage remains required.

### Linux PowerShell runtime matrix (2026-12-18)

**Subsequent sequential validation (2026-12-19 UTC):** The operator authorized
full Linux suites and RDP tests for remaining best-effort families, one
runtime at a time, including retries and Linux support promotion when all
tiers pass. PowerShell 7.1 passed 268 simulated tests (13 skipped) and 271
private-Xvfb tests (10 skipped), with zero failures, zero not run, and exit 0
for each suite. All four raw/compressed RDP transfers passed after correcting
Xorg display discovery; all eight endpoints exited 0 and hashes matched.
The earlier RDP attempt and its diagnostic retry exited 1 because xrdp 0.9.12
does not emit the log wording expected by the harness, although Xorg was
running. The harness now reads the actual Xorg process arguments. Its focused
regression and safety tests passed. PowerShell 7.1 is supported on Linux and
best effort on Windows; Pester 5.7.1 is a recorded tooling deviation, not
equivalent CI validation. Skips, distribution/loading gaps, and the overall
production decision remain open. See the
[compatibility record](../../compatibility.md#sequential-linux-validation-2026-12-19-utc)
for image inputs, commands, observed tools, and evidence limits.

Validation of this cohesive 7.1 update: both Linux suites and the corrected
RDP run exited 0 as recorded above. The combined Linux-harness safety and
packaging selection passed 11 tests in fresh PowerShell 7 (0 failed/skipped,
exit 0); the harness selection passed 9 tests in fresh Windows PowerShell 5.1
(0 failed/skipped, exit 0). The contributor-documented recursive errors-only
PSScriptAnalyzer check reported zero errors. Added local links/anchors,
PowerShell parsing, manifest import, rendered command help, and
`git diff --check` passed. No Windows native transfer or online distribution
test was run for this update.

**PowerShell 7.2 sequential validation (2026-12-19 UTC):** After committing
the 7.1 unit as `e6f90ef`, the unified recipe built the pinned 7.2.7 image.
The full simulated suite passed 268 tests (13 skipped); private-Xvfb passed
271 (10 skipped). Both had zero failures, zero not run, and exit 0. All four
RDP cases passed, with eight endpoint exits 0 and matching hashes. No retry
or harness/module change was needed; disposable resources were removed.
PowerShell 7.2 is now supported on Linux and best effort on Windows. Pester
5.7.1 remains a tooling deviation. These checks do not close T017/T019 or
establish Windows behavior. The compatibility record contains commands,
image/runtime inputs, and the same isolation and skip boundaries as 7.1.
This unit changes support documentation/help only; module suites were
completed before the wording changes. Parsing, help/import, and diff checks
passed; no new local links, anchors, or diagrams were added. Analyzer and
packaging were not rerun for this documentation-only unit.

**PowerShell 7.3 sequential validation (2026-12-19 UTC):** After committing
the 7.2 unit as `93524f3`, the unified recipe built the pinned 7.3.9 image.
The full simulated suite passed 268 tests (13 skipped); private-Xvfb passed
271 (10 skipped). Both had zero failures, zero not run, and exit 0. All four
RDP cases passed, with eight endpoint exits 0 and matching hashes. No retry
or harness/module change was needed; disposable resources were removed.
PowerShell 7.3 is now supported on Linux and best effort on Windows. Pester
5.7.1 remains a tooling deviation. These checks do not close T017/T019 or
establish Windows behavior. The compatibility record contains commands,
image/runtime inputs, and the same isolation and skip boundaries as 7.1.
This unit changes documentation/help only; module suites completed before
wording changes. Parsing, help/import, and diff checks passed; no new local
links, anchors, or diagrams were added. Analyzer and packaging were not
rerun for this documentation-only unit.

**PowerShell 7.4 sequential validation (2026-12-19 UTC):** After committing
the 7.3 unit as `96d1de5`, the unified recipe built the pinned 7.4.6 image
with CI's Pester 6.2.0. The full simulated suite passed 268 tests (13 skipped);
private-Xvfb passed 271 (10 skipped). Both had zero failures, zero not run,
and exit 0. All four RDP cases passed, with eight endpoint exits 0 and
matching hashes. No retry or harness/module change was needed; disposable
resources were removed. PowerShell 7.4 is now supported on Linux and best
effort on Windows. This completes the remaining-family checks, not the
production decision. T017 distribution/loading and T019 remain open.
The compatibility record contains image/runtime inputs, commands, and the
same isolation and skip boundaries as 7.1. This unit changes documentation
and help only; module suites completed before wording changes. Parsing,
help/import, and diff checks passed; no new local links, anchors, or diagrams
were added. Analyzer and packaging were not rerun for this documentation-only
unit.

The former native clipboard container recipe (subsequently replaced by the
[unified recipe](../../../Build/LinuxTest.Containerfile)) and
[contributor procedure](../../../CONTRIBUTING.md#reusable-wslc-test-image)
were used to build per-runtime disposable Linux environments. The recipe pins
the base image by digest, accepts a verified official PowerShell archive for
7.6 and 7.7, and allows Pester 5.7.1 where the CI Pester version would not
initialize. Ubuntu repository packages are not version-pinned by the recipe;
the listed package versions are observed inputs, so rebuilding later is not
guaranteed to reproduce byte-identical images.

| Runtime | PowerShell image/archive input | Pester | Observed clipboard tools |
| --- | --- | --- | --- |
| 7.0.0 | `mcr.microsoft.com/powershell:7.0.0-ubuntu-18.04@sha256:7437dcab35ce73e1a4e5a4793fa67bb527a3da7b09ce9248eb01e70c747c2ff3` | 5.7.1 | xclip 0.12; Xvfb 1.19.6 |
| 7.1.0 | `mcr.microsoft.com/powershell:7.1.0-ubuntu-20.04@sha256:4bc3e8a70dc30d0e599c84fafe2c8dd1d172a889092ae15159b4984d3f002dc1` | 5.7.1 | xclip 0.13; Xvfb 1.20.13 |
| 7.2.7 | `mcr.microsoft.com/powershell:7.2-ubuntu-22.04@sha256:eea5f6742bee136a11c91cb7ebd86dd994f3535ea72e2744be3ab15590b0500b` | 5.7.1 | xclip 0.13; Xvfb 21.1.4 |
| 7.3.9 | `mcr.microsoft.com/powershell:7.3-ubuntu-22.04@sha256:59c5176ca82751f01f8939d9c2a41cc06bcf0fd38b9d0a2eab48318756ca6a55` | 5.7.1 | xclip 0.13; Xvfb 21.1.4 |
| 7.4.6 | `mcr.microsoft.com/powershell:7.4-ubuntu-22.04@sha256:62300a213a9293916333df2b014cd3a8f22fb0b0b65f2bb446aaf436bcf8c868` | 6.2.0 | xclip 0.13; Xvfb 21.1.4 |
| 7.5.0 | `mcr.microsoft.com/powershell:7.5-ubuntu-24.04@sha256:042240d57ec9e47e511033b92625a8d95875ee5860af3015992c248b58a8be81` | 6.2.0 | xclip 0.13; Xvfb 21.1.12 |
| 7.6.0 | Base image: the pinned 7.5.0 image above. Official archive: `https://github.com/PowerShell/PowerShell/releases/download/v7.6.0/powershell-7.6.0-linux-x64.tar.gz`; SHA-256 `04517472cf57d7f9cbd93897da9bed467c73ca6063c29d7655ebc20aa1d6023f`. | 6.2.0 | xclip 0.13; Xvfb 21.1.12 |
| 7.7.0 | Base image: the pinned 7.5.0 image above. Official archive: `https://github.com/PowerShell/PowerShell/releases/download/v7.7.0/powershell-7.7.0-linux-x64.tar.gz`; SHA-256 `c89d9c682d2c403dfe726f3df948e359675235a5bd6fab535776de69729ca0cb`. | 6.2.0 | xclip 0.13; Xvfb 21.1.12 |

For registry-based versions, the documented build command is used with
`--build-arg POWERSHELL_IMAGE=<digest-pinned-image>` and the corresponding
runtime tag. For 7.6.0 and 7.7.0, use the 7.5.0 image digest together with
`--build-arg POWERSHELL_ARCHIVE_URL=<official-url>` and
`--build-arg POWERSHELL_ARCHIVE_SHA256=<listed-hash>`. Add
`--build-arg PESTER_VERSION=5.7.1` for 7.0.0–7.3.9. The Containerfile
validates archive hashes before replacing PowerShell. Native runs used
network-disabled disposable containers, no host mounts, no inherited display
or WSLg access, and private Xvfb; the RDP display was not used for these tests.

With native opt-in disabled, the focused simulated selector reported:

| Runtime | Passed | Failed | Skipped | Not run | Result |
| --- | ---: | ---: | ---: | ---: | --- |
| 7.0.0 | 53 | 29 | 4 | 190 | Failed; codec diagnostics reported that `System.Runtime.CompilerServices.Unsafe` 6.0.0.0 could not be loaded. |
| 7.1.0–7.6.0 (each runtime) | 82 | 0 | 4 | 190 | Passed. |

PowerShell 7.7.0's full simulated suite passed 255, failed 0, skipped 21,
and did not run 0. Four legacy interoperability cases were unavailable
because the package was not copied into that container. Pester 6.2.0 did not
initialize on 7.0.0–7.3.9, so those best-effort checks used Pester 5.7.1 and
are not CI-equivalent.

On each runtime from 7.0.0 through 7.7.0, the isolated native probe and
round-trip selector passed 2 tests with 0 failures and 0 skips. These tests
did not include a native file transfer. A broader 7.0 transfer-group attempt
reported 8 passed and 20 failed and was not treated as passing evidence. The
corresponding 7.1 attempt remained active for more than five minutes before
being stopped; it produced no completed result. No corresponding broad
transfer-group result was collected for 7.2–7.7. The separate earlier 7.5.0
private-Xvfb selection passed 28 tests, including native transfer, as recorded
above. Windows full-suite and native-probe results and the Windows 7.7.1 to
Linux 7.5.0 RDP pair are recorded in the compatibility matrix and the
Windows-to-container RDP evidence above.

**Linux PowerShell 7.6 follow-up (2026-12-19 UTC):** A disposable Ubuntu
24.04 container ran the committed checkout at `b207e935c5b6c68ae2f2be60aafb56526622165c`
with PowerShell 7.6.0, .NET 10.0.5, and Pester 6.2.0. The image was built
with the 7.6 inputs above; the archive hash check passed. It contained
`xclip` 0.13-3 and Xvfb `2:21.1.12-1ubuntu1.9`. The running container had
networking disabled, no configured host mounts or published ports, and no
`DISPLAY`, `WAYLAND_DISPLAY`, or `WSL_DISTRO_NAME`. The checkout was copied
from a Git archive, not mounted. Manifest validation and module import
passed. The copied 1.0.4 package SHA-256 was
`B5480D65C6FD5AC700CF1661D502C5C2AC2FDE0DA9ADE1E3365D28E231A24063`.

With native clipboard opt-in disabled and the legacy package required, the
unfiltered module suite passed 268, failed 0, skipped 13, and did not run 0;
exit 0. In a separate process the strict legacy runner passed 25, failed 0,
skipped the one native clipboard case, and did not run 255; exit 0. All four
legacy sender/receiver cases, authenticated and unauthenticated, passed.
The runner's coverage is limited to its instrumented runspace and excludes
transfer child runspaces; this focused result is not full-suite coverage.

The commands below were run from the copied checkout in separate fresh
PowerShell processes. The container paths are examples within that disposable
environment:

```powershell
$ErrorActionPreference = 'Stop'
$env:KLIPAROUND_TEST_REAL_CLIPBOARD = '0'
$env:KLIPAROUND_REQUIRE_LEGACY_PACKAGE = '1'
Import-Module Pester -RequiredVersion 6.2.0 -ErrorAction Stop
$config = New-PesterConfiguration
$config.Run.Path = './Tests/KlipAround.Tests.ps1'
$config.Run.Exit = $true
$config.Output.Verbosity = 'Normal'
Invoke-Pester -Configuration $config
```

```powershell
$ErrorActionPreference = 'Stop'
$env:KLIPAROUND_TEST_REAL_CLIPBOARD = '0'
./Build/Invoke-KlipAroundTests.ps1 -RequireLegacyCompatibility `
    -FullNameFilter '*Multi-file transfer*' -OutputDirectory /work/legacy-results
```

Those are simulated-transport results. Package tests and the analyzer were
not rerun in the container.

After explicit operator approval, a separate native test used the same
network-disabled, unmounted disposable container and a private Xvfb display
with TCP listening disabled. Before starting Xvfb, the container had no
`/mnt/wslg`, X11 socket directory, inherited display variables, host mounts,
or RDP connection. The private display's clipboard was overwritten and not
restored. Xvfb emitted nonfatal keyboard-symbol warnings and its clipboard
responded to a synthetic readiness check. The detached launch command did
not return promptly and was stopped; a separate check confirmed Xvfb was
still running. `xdpyinfo` was unavailable, so readiness used `xclip` instead.
The native probe selection passed 2, failed 0, skipped 0, and did not run
279; exit 0. An initial filter using
`*NativeLinuxClipboard*` did not select the parameterized transfer case.
The subsequent `*Multi-file transfer*` selection passed 26, failed 0,
skipped 0, and did not run 255; exit 0. Of those, one case used the native
clipboard and the other 25 used simulated transport or fixture checks.

The native case used sender and receiver runspaces, 4,096-byte blocks,
window 2, SHA-256, no authentication, and synthetic files of 0, 1, and
4,097 bytes; destination hashes matched. It did not establish which blocks
were compressed or cover a separate-process, desktop, or RDP transfer.
The command was run in a fresh process with `DISPLAY` set only inside the
container:

```powershell
$ErrorActionPreference = 'Stop'
$env:DISPLAY = ':76'
$env:KLIPAROUND_TEST_REAL_CLIPBOARD = '1'
$env:KLIPAROUND_REQUIRE_LEGACY_PACKAGE = '1'
Import-Module Pester -RequiredVersion 6.2.0 -ErrorAction Stop
$config = New-PesterConfiguration
$config.Run.Path = './Tests/KlipAround.Tests.ps1'
$config.Filter.FullName = @('*Multi-file transfer*')
$config.Run.Exit = $true
$config.Output.Verbosity = 'Detailed'
Invoke-Pester -Configuration $config
```

These results do not establish Windows 7.6, general native clipboard support,
or production approval. The subsequent operator decision designates Linux
7.6 supported; T017 and T019 remain open.

**PowerShell 7.0 raw-only follow-up (2026-12-19 UTC):** After the automatic
fallback change, the `Multi-file transfer` selector ran with the verified
1.0.4 package required and native clipboard opt-in disabled. On Linux
PowerShell 7.0.0 / .NET Core 3.1.2 it passed 25, failed 0, skipped the one
native case, and did not run 254; on Windows PowerShell 7.0.0 / .NET Core
3.1.2 it passed 25, failed 0, skipped the one native case, and did not run
255. Both runs exited 0 using Pester 5.7.1. The four legacy sender/receiver
pairings, with and without authentication, passed in each run, but the
strict compatibility runner itself was not invoked. These are simulated
transfers, not native clipboard or RDP evidence.

The new `KlipAround automatic raw-only simulated transfer` test passed 1,
failed 0, skipped 0, and did not run 280 on each of those two 7.0 runtimes.
It checks the actual 3.1 runtime's automatic negotiation, warnings, raw block
encoding, and received-file SHA-256. It also passed with a simulated
fallback on Windows PowerShell 5.1 and PowerShell 7.7.1 using Pester 6.2.0.
The prior 20 failures remain individually unattributed; a later passing run
does not establish their individual causes. No native clipboard was used.

An additional selection covering asset selection, negotiation helpers,
negotiation endpoints, and the new fallback regression initially failed
9 of 50 tests on each 7.0 platform: five assumed an installed compression
asset and four assumed compression was enabled. The tests now assert the
unsupported host, mock the asset choice for the missing-asset check, skip
three actual assembly-conflict tests on the raw-only runtime, and explicitly
simulate a compression-capable runtime in the affected negotiation tests.
With the regression included, the selection passed 48, failed 0, skipped 3,
and did not run 230 on each 7.0 platform. On Windows PowerShell 5.1 it
passed 51 with no skips; on PowerShell 7.7.1 it passed 49 and skipped 2
because those selected assets have no packaged `System.Memory` dependency.
These are filtered results, not full-suite results.

Before the later 7.0 suite adaptations, the full module suite with Pester
6.2.0 and the legacy package required passed 262, failed 0, and skipped 19
on Windows PowerShell 5.1; on Windows PowerShell 7.7.1 it passed 261,
failed 0, and skipped 20. Both exited 0 with native clipboard opt-in disabled.
The PowerShell 7 errors-only analyzer reported 0 errors, and package tests
passed 2 of 2. These do not establish native transfer support.

The initial full 7.0 suite using Pester 5.7.1 passed 229, failed 31, and
skipped 21 on Windows; it passed 236, failed 31, and skipped 14 on Linux.
The failures were compression-dependent tests, an offline installer test
that assumed the codec could run, and a test that counted warnings without
accounting for the raw-only warning. The suite now skips scenarios that
require an actual codec, tests the installed raw-only fallback on 7.0,
checks the additional warning, and uses a synthetic frame for a codec-free
header test. A focused rerun of the affected tests passed 21, failed 0,
skipped 28, and did not run 232 on each 7.0 platform. On both Windows
PowerShell 5.1 and PowerShell 7.7.1 it passed 49, failed 0, skipped 0,
and did not run 232. Skipped compression scenarios are not passing evidence.
The full rerun passed 232, failed 0, and skipped 49 on Windows 7.0; on
Linux 7.0 it passed 239, failed 0, and skipped 42. Both exited 0 with Pester
5.7.1 and the verified legacy package required. Each included 31 skipped
compression-dependent cases; the other skips included platform-specific and
native clipboard tests. No native transfer was performed.

To reproduce either selection in a fresh PowerShell 7.0 process from a module
checkout, provide Pester 5.7.1 and the verified 1.0.4 package at
`artifacts/KlipAround.1.0.4.nupkg`, then run:

```powershell
$ErrorActionPreference = 'Stop'
$env:KLIPAROUND_TEST_REAL_CLIPBOARD = '0'
$env:KLIPAROUND_REQUIRE_LEGACY_PACKAGE = '1'
Import-Module Pester -RequiredVersion 5.7.1 -ErrorAction Stop
$config = New-PesterConfiguration
$config.Run.Path = '.\Tests\KlipAround.Tests.ps1'
$config.Filter.FullName = @('*Multi-file transfer*')
$config.Run.Exit = $true
$config.Output.Verbosity = 'Detailed'
Invoke-Pester -Configuration $config
```

In another fresh process, use the same commands with
`'*KlipAround automatic raw-only simulated transfer*'` as the filter.
Omit the filter for the full suite.
For the combined selection, use:

```powershell
@('*KlipAround Zstandard asset selection*', '*KlipAround compression negotiation helpers*', '*KlipAround compression negotiation endpoints*', '*KlipAround automatic raw-only simulated transfer*')
```

If Pester is copied outside the module search path, import its 5.7.1
manifest explicitly instead. The Linux run used a network-disabled,
unmounted disposable container based on the 7.0 image and Pester version in
the table above, with the module and verified package copied in. The Windows
run used the official portable `PowerShell-7.0.0-win-x64.zip` with SHA-256
`CDA2CA2227FBEC2C753AA760859667B02007D14646A831BD908B8F749CBCC687`;
Pester 5.7.1 was copied from the cached Linux test image and imported by
manifest path. These filtered runs and their tooling deviation do not replace
the full CI suite or native tests.

**PowerShell 7.0 codec and standalone comparison (2026-12-18):** A focused
Pester 5.7.1 run filtered to `KlipAround Zstandard block codec` selected 10
tests: 1 passed, 9 failed, 0 skipped, and 266 not run. All nine failures
reported a `FileLoadException` for
`System.Runtime.CompilerServices.Unsafe, Version=6.0.0.0`, at
`Get-KlipAroundZstandardApiTypes` while loading the Zstandard API. The copied
`lib/netcoreapp3.1` asset exists and has assembly identity 6.0.0.0. PowerShell
7.0 reports .NET Core 3.1.2 and ships framework
`System.Runtime.CompilerServices.Unsafe` 4.0.6.0. Direct `Assembly.LoadFrom`
of the bundled 6.0.0.0 asset failed with `FileLoadException` (`0x80131621`).
Preloading the framework's 4.0.6.0 assembly allowed `ZstdSharp.dll` 0.9.1 to
load, but creating its compressor still failed when its static initializer
requested Unsafe 6.0.0.0.

To separate a package/runtime failure from PowerShell's loader, a temporary
console app targeting `netcoreapp3.1` referenced `ZstdSharp.Port` 0.9.1 as a
normal `PackageReference`, restored with the official
`mcr.microsoft.com/dotnet/sdk:3.1` image
(`sha256:28ab344bca8209cd67d2b1478192da7b78416a8d71ed364f0c4e004f9d7fb804`),
and performed a byte-for-byte compression round-trip. The SDK was 3.1.426;
the first run passed on its .NET Core 3.1.32 runtime. The build emitted this
dependency warning: Unsafe 6.1.0 does not support `netcoreapp3.1` and has not
been tested with it. To compare the exact PowerShell runtime, the same built
application was then run with the official .NET Core 3.1.2 Linux x64 runtime
archive from
`https://builds.dotnet.microsoft.com/dotnet/Runtime/3.1.2/dotnet-runtime-3.1.2-linux-x64.tar.gz`.
Its SHA-512 was checked against the 3.1 release metadata
(`24a8154248ed2a95b1a6c8d72e4a92d1e898393d7950da2fa103e96684784cdfe74483f2a583f6c033d61c4f9dd090b0b6bcab2062bba
c4fcd142dcb5685c7ff`). Running with `dotnet --fx-version 3.1.2` passed the
same round-trip and loaded both ZstdSharp 0.9.1 and Unsafe 6.0.0.0 from the
application output directory.

The NuGet-resolved `ZstdSharp.dll` and Unsafe assemblies in the standalone
app's output had the same SHA-256 hashes as the module's
`lib/netcoreapp3.1` files (`44CA36B400A6851F21A98BBC042DF19C67A07F0D88196074D672DD445E2239A3`
and `C0C628ECEA65B4261CB88A1C322A3596BBDE1DC2DF102B88D63BAB8C1A48D57A`,
respectively). Thus the comparison used the same codec and dependency bytes;
the differing result is associated with normal application dependency
resolution versus module loading in the PowerShell host.

In a separate network-disabled container using the exact pinned
PowerShell 7.0.0 image, the same payload and module codec calls failed on the
same .NET Core 3.1.2 runtime with the Unsafe `FileLoadException`. No clipboard
operations were run. The standalone pass narrows the observed failure to the
module's PowerShell assembly-loading path; it does not prove that the package
is generally unsupported on .NET Core 3.1. The upstream Unsafe package's
build warning remains a compatibility caveat. The current module loads the
bundled dependencies explicitly with `Assembly.LoadFrom` and does not have
the standalone application's package-resolved `.deps.json` context.

A separate standalone PowerShell 7.0 script reproduced the codec round-trip
without importing KlipAround. Direct `Assembly.LoadFrom` in the default
PowerShell context failed on Unsafe 6.0.0.0. A test-only subclass of
`AssemblyLoadContext`, whose `Load` method resolves DLLs by simple name from
the `netcoreapp3.1` asset directory, loaded ZstdSharp and Unsafe into a
separate context and passed a 42-byte input round-trip (51-byte frame,
42-byte output) on .NET Core 3.1.2. The context reported ZstdSharp 0.9.1.0
and Unsafe 6.0.0.0 from the expected asset directory. No clipboard calls
were made.

This demonstrates a possible loader approach, not a production fix: it used
a test-only resolver rather than `AssemblyDependencyResolver` and the
standalone application's `.deps.json`, and it did not test coexistence with
all module dependencies or the supported PowerShell runtimes. Adopting an
isolated load context would change the previously accepted shared-host
loading design and requires reopening that decision. At the time this
diagnostic was recorded, no module code change had been made; the later
operator decision above adds a raw-only fallback for PowerShell 7.0. Its
broader transfer run's 20 failures remain individually unattributed.

Reproduction outline: create a console project targeting `netcoreapp3.1` with
`<PackageReference Include="ZstdSharp.Port" Version="0.9.1" />`; compress and
decompress the same UTF-8 byte array using `ZstdSharp.Compressor(3)` and
`ZstdSharp.Decompressor`; restore and run it with .NET Core SDK 3.1.426, then
run the built DLL with the verified .NET Core 3.1.2 host using
`dotnet --fx-version 3.1.2 <path-to-dll>`. For the module comparison, copy
`KlipAround.psd1`, `KlipAround.psm1`, `Private`, `Public`, and `lib` into a
network-disabled PowerShell 7.0.0 container, import the module, and invoke
`Compress-KlipAroundZstandardBytes` followed by
`Expand-KlipAroundZstandardBytes` inside the module scope. These are simulated
codec calls only; they do not access a clipboard. To reproduce the isolated
PowerShell prototype without importing the module, define an
`AssemblyLoadContext` subclass whose `Load(AssemblyName)` method loads
`<asset-directory>/<name>.dll` when present and returns `null` otherwise;
load `ZstdSharp.dll` into that context, then invoke its byte-array `Wrap` and
`Unwrap` overloads by reflection with `ZstdSharp.Compressor(3)` and
`ZstdSharp.Decompressor`.

At the time of this diagnosis, 7.0.0 had a focused failure and 7.1.0–7.6.0
had not received full-suite runs; see the later 7.0 and 7.6 follow-ups above.
These results do not close T015, T017, or T019. Native Linux file-transfer
coverage was limited to the separate 7.5.0 run at that time, and online
installation remains untested. See the later 7.6 native follow-up above.

## Decisions, deviations, and open items

- The operator accepted the T017 offline evidence and moved Gallery
  installation verification to the post-deployment T022 gate. ADR 0026
  records the beta decision and residual risks. T015 is complete within its
  recorded evidence limits; do not represent the pending Gallery check as passed.
- [ADR 0018](../../decisions/0018-negotiate-optional-per-block-gzip-compression.md)
  is rejected. [ADR 0021](../../decisions/0021-evaluate-compression-algorithms.md)
  approves Zstandard for further testing only. The original GZip task T001
  and no-new-dependency requirement REQ-010 are withdrawn.
- T019 records a beta decision, not stable production approval. Complete T015
  and the release checklist before beta deployment; publication requires
  separate authorization.
- The operator accepted T016's unproved initialization and generated-stack
  bounds for the feasibility evaluation. Revised REQ-005 does not require a
  complete internal or process-memory bound. ADR 0026 records the available
  controls and residual risks for beta; do not claim a bound that the
  evidence does not establish.
- **Managed codec API change (2026-12-15):** The module now calls
  `ZstdSharp.Compressor` and `ZstdSharp.Decompressor` through their managed
  byte-array APIs instead of invoking `ZstdSharp.Unsafe.Methods` and marshalling
  unmanaged buffers. Input/output, declared content-size, and window limits
  remain. Because the managed decoder accepts concatenated frames, frame block
  headers are parsed to identify the end of one frame and reject trailing data.
  The caller-owned static decoder workspace was removed; allocations internal
  to the managed decoder are not bounded here. Per the 2026-12-16 operator
  decision, T019 owns this residual risk. T005's rejection and cleanup
  verification was still open at that point; see the later T005 evidence in
  section 2.1. REQ-005 and the T019 production gate remain unchanged.
- **Managed codec validation (2026-12-15):** The focused Zstandard tests passed
  47/47 on Windows PowerShell 7.7.1, Windows PowerShell 5.1, and Ubuntu
  PowerShell 7.7.0. The module suite excluding the existing `Slow`-tagged
  transfer matrix passed on Windows PowerShell 7 (200 passed, 9 skipped,
  26 not run), Windows PowerShell 5.1 (199 passed, 10 skipped, 26 not run),
  and Ubuntu PowerShell 7.7.0 (199 passed, 10 skipped, 26 not run).
  PowerShell 5.1 used the already-installed Pester 6.2.0 through a
  process-local module-path addition. Errors-only analysis found no errors,
  and package tests passed 2/2. The earlier unfiltered Windows PowerShell 7
  run was interrupted after five minutes, with unknown outcome. On rerun at
  the operator's request, the unfiltered suite passed (225 passed, 0 failed,
  10 skipped, 0 not run) in 373.34 seconds, including the existing slow
  transfer matrix. Native clipboard opt-in was disabled. The full unfiltered
  suite had not been run on the other supported runtimes at that point.
- **Accepted evaluation loading limitation (2026-12-17):** Retain
  module-relative in-process loading with explicit errors for conflicts
  detected by the pre-load and post-load checks. An incompatible assembly
  already loaded in the shared PowerShell process can prevent compression
  from loading. In that case, users can start a fresh process or request a
  raw-only session with `-NoCompression`. The checks do not guarantee
  isolation from arbitrary modules, load orders, or concurrent loads. The
  operator accepts this limitation for T019; stronger isolation is not
  required on this point. This does not complete T019 or approve production
  release.
- The PowerShell 5.1 prototype crash was isolated to the full
  script-resolver/runspace setup, but its exact recursive call chain remains
  unknown.
- Level 3 remains the beta default after T012; no general performance advantage
  has been established.
- **Proposed RDP test host (2026-12-18 UTC):** The maintainer waives this
  plan's isolated-Windows-endpoint requirement for the specific proposed RDP
  transfer between the current Windows host and a disposable xrdp container.
  The host is not disposable; this decision is not evidence of isolation or
  freedom from clipboard interference. The opt-in Linux probe and transfer
  cases must still follow the contributor guide's disposable private-X11
  requirements, without a forwarded host clipboard or RDP connection.
- The previously failing inaccessible-display case passed after the Linux
  clipboard fix above. Close-only failure and timeout behavior were tested;
  a blocked operating-system close still cannot be forcibly cancelled.
  A separate local Windows native two-process transfer remains unverified.
  The RDP test above covers one Windows/Linux
  configuration only; other RDP configurations remain unverified. Except for
  the RDP host decision above, the plan requires isolated endpoints.
