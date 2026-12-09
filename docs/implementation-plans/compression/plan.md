# Implementation Plan: Opportunistic Clipboard Compression

## Purpose

**Status:** Zstandard feasibility evaluation is in progress; implementation
is blocked. ADR 0018's GZip proposal is rejected.
[ADR 0021](../../decisions/0021-evaluate-compression-algorithms.md) approves
Zstandard for further testing only, not for implementation or a wire format.
An explicit production decision and approval of the revised design and plan
are required before implementation resumes.

Evaluate Zstandard as a candidate for negotiated, independent compressed
blocks with raw fallback. A future design may add `-NoCompression` to the
sender, receiver, and benchmark while preserving integrity, retries,
authentication, and supported platforms. No replacement design is approved.

## Scope

**In scope:** Candidate feasibility, dependency and packaging evaluation, and
an implementation decision. If subsequently approved: negotiation,
per-block codec and transfer integration, overrides on all three public
commands, tests, benchmark comparisons, and related docs. Likely implementation
files are `Private/KlipAroundProtocol.ps1`, the sender, receiver, and benchmark
scripts in `Public`, and `Tests/KlipAround.Tests.ps1`.

**Out of scope:** Authentication policy changes, encryption, persistent resume,
replacement of protocol v2, and unrelated compression codecs.

**Constraints and references:** Preserve the 1.0.4 raw wire path, half-duplex
sequencing, existing authentication policy, supported Windows PowerShell 5.1
and PowerShell 7 Windows/Linux runtimes, and bounded resources. Compare
serialized sizes and timings without assuming a speed improvement. A NuGet
dependency may be evaluated but is not approved for shipping.
[ADR 0018](../../decisions/0018-negotiate-optional-per-block-gzip-compression.md)
and the GZip-specific [protocol proposal](../../protocol-v2.md#proposed-optional-compression-extension)
are historical; follow [ADR 0021](../../decisions/0021-evaluate-compression-algorithms.md),
[architecture](../../architecture.md), and
[contributor guidance](../../../CONTRIBUTING.md). This
[pilot-format plan](../README.md) records current scope and gates; its
future implementation tasks are not authorization to proceed.

## Requirements

- **REQ-001**: Capable peers negotiate a session compression format; an absent selection produces raw blocks, an unoffered selection is rejected, and negotiation remains stable through retries.
- **REQ-002**: The sender chooses compression independently per block only when its complete serialized representation is smaller; otherwise it uses the existing raw format.
- **REQ-003**: The receiver accepts mixed negotiated compressed and raw blocks, restores original bytes in sequence, and preserves retries and file boundaries.
- **REQ-004**: Lengths and block/file checksums describe original bytes; an unverified file is never promoted over an existing destination.
- **REQ-005**: The receiver bounds compressed input, decompressed output, and internal decoder resources, and rejects malformed, truncated, trailing, concatenated, oversized, unnegotiated, or length/checksum-mismatched compressed data.
- **REQ-006**: `-NoCompression` suppresses the sender's offer or the receiver's selection; either endpoint forces a raw session.
- **REQ-007**: `Test-KlipAroundPerformance -NoCompression` applies the setting to both internal endpoints and identifies the mode in results.
- **REQ-008**: Existing v2 peers interoperate through raw fallback in both sender/receiver directions, including authentication where supported.
- **REQ-009**: Compression failures surface explicitly and do not silently masquerade as successful raw fallback.
- **REQ-010**: [Withdrawn] The no-new-runtime-dependency constraint was tied to the rejected GZip approach; supported-runtime and dependency requirements are now recorded in REQ-013 and REQ-014. Originally: the feature works on Windows PowerShell 5.1 and PowerShell 7 Windows/Linux without a new runtime dependency.
- **REQ-011**: Public help and relevant user, protocol, architecture, and release documentation describe implemented behavior and limitations.
- **REQ-012**: Benchmarks compare raw and opportunistic transfers using matched inputs and record serialized sizes, end-to-end times, environments, and limitations without asserting an unsupported speed guarantee.
- **REQ-013**: The feature works on Windows PowerShell 5.1 and PowerShell 7 on Windows and Linux, including reliable dependency loading and the supported online and offline installation paths.
- **REQ-014**: Before any dependency is approved for shipping, evaluate its provenance, known advisories, maintenance, licensing, transitive dependencies, packaging, and runtime-loading risks; document remaining risks and obtain an explicit decision.

## Change plan

Phase 1 evaluation may proceed under ADR 0021. Phases 2–5 are proposed and
blocked until the Phase 1 gates and explicit production approval in T019.
These tasks preserve the intended behavior, but the approved algorithm,
dependency, wire representation, and any implementation details must be
resolved before they become actionable.

### Phase 1: Feasibility and baseline

**Goal:** Establish Zstandard candidate feasibility and a verified legacy
endpoint, then return for a production decision.

**Status:** Interoperability baseline complete on Windows; initial candidate
screening completed, but strict decoding, dependency, packaging, simulated
performance, and production approval gates remain open.

**Dependencies:** None.

**1.1 — Strict candidate decoding** (REQ-005, REQ-013). Evaluate the
Zstandard candidate in isolation on all three supported runtime environments.
Establish complete single-frame detection, reject skippable or additional
frames, malformed or truncated input, corruption, and trailing bytes, and
verify exact output length and original-byte checksums. Establish finite
compressed-input, output, and internal decoder/window bounds, including
hostile headers and maximum-size blocks. Record the library version, APIs,
limits, actual results and failures; output buffer limits alone are not proof
of bounded internal memory.

- [ ] T001 [REQ-005, REQ-010] [Plan:1.1] [Withdrawn] The GZip-specific validation approach and no-dependency constraint were rejected in ADR 0018. Originally: in `Tests/KlipAround.Tests.ps1`, prototype focused in-memory GZip contract cases and run them on Windows PowerShell 5.1 and PowerShell 7; record the actual API behavior and viable validation approach.
- [ ] T016 [REQ-005, REQ-013] [Plan:1.1] Extend the isolated Zstandard prototype and run strict single-frame, malformed-input, checksum, boundary, and hostile-header resource-bound cases on Windows PowerShell 5.1 and PowerShell 7 on Windows and Linux; record reproducible methods, limits, outcomes, and gaps.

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

- [x] T002 [REQ-008] [Plan:1.2] Extend the harness in `Tests/KlipAround.Tests.ps1` to exercise an isolated, verified 1.0.4 endpoint alongside the checkout endpoint over shared simulated transport; cover both directions and record package identity.

**1.3 — Dependency and deployment evaluation** (REQ-013, REQ-014). Examine
candidate package provenance, signatures, known advisories, licensing,
maintenance, and transitive dependencies before relying on or loading the
candidate; these checks do not prove safety. In an isolated prototype, verify
assembly loading and packaging options on each runtime, including offline
installation, and identify collisions with existing loaded assemblies. Do not
ship a dependency, modify production packaging, or treat a test-only resolver
as an approved loading strategy.

- [ ] T017 [REQ-013, REQ-014] [Plan:1.3] Evaluate and document the Zstandard candidate's dependency risks and isolated online/offline packaging and loading options on the supported runtime matrix; record unresolved conflicts and a proposed distribution approach for decision.

**1.4 — Candidate comparisons** (REQ-012, REQ-013). Use matched deterministic
text, repetitive, random, and already-compressed data in an isolated prototype.
Compare full serialized representations and simulated end-to-end transfer
times for raw and candidate modes, including round-trip byte/hash verification.
Describe the simulation and its limits; do not imply an implemented protocol,
real clipboard, or RDP test.

- [ ] T018 [REQ-012, REQ-013] [Plan:1.4] Measure matched raw and Zstandard prototype workloads on all supported runtimes, recording sizes, end-to-end simulation times, integrity results, settings, and limitations without using a real clipboard.

**1.5 — Prototype legacy compatibility** (REQ-008, REQ-013). After T002,
exercise an isolated candidate negotiation prototype with the verified 1.0.4
endpoint in both directions, signed and unsigned, over simulated transport.
Check the loaded endpoint identity, raw fallback, absence of compressed blocks
to the legacy peer, and received hashes. Prototype results do not replace the
post-implementation legacy tests in T009 and T015.

- [ ] T020 [REQ-008, REQ-013] [Plan:1.5] Run the candidate prototype against the verified 1.0.4 endpoint in both directions with and without authentication on the supported runtime matrix; record case results, loaded identities, and gaps without using a real clipboard.

**1.6 — Production decision** (REQ-005, REQ-008, REQ-013, REQ-014). After
T016–T018 and T020, present the evidence and gaps for an
explicit decision on production algorithm, dependency, loading and offline
distribution, wire format, compatibility and the revised plan. Update the
protocol/architecture design and obtain approval before implementation; do
not infer approval from successful tests.

- [ ] T019 [REQ-005, REQ-008, REQ-013, REQ-014] [Plan:1.6] Present the candidate evidence and proposed design, record the explicit production decision and approval of the revised plan and protocol design; otherwise keep this task unchecked and implementation blocked.

**Acceptance criteria:** T016–T018 record passing required cases and their
limits on all supported environments, including bounded internal resources
and deployment options; T002 records source and package identity, and T020
records all four simulated prototype/legacy pairings on the supported matrix.
T019 records explicit approval of the production
choice and revised design. Failed, skipped, unavailable, or inconclusive
checks remain blockers and must not be represented as passing.

### Phase 2: Foundational block codec

**Goal:** Encode and decode independently validated raw or approved compressed blocks.

**Status:** Blocked pending T019.

**Dependencies:** T016–T020 establish and approve the approach before
T003/T004/T021; T003 precedes T004, and T005 verifies the implementation.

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

- [ ] T003 [REQ-002, REQ-003, REQ-004] [Plan:2.1] Add focused codec cases in `Tests/KlipAround.Tests.ps1` for raw fallback, exact serialized-size comparison, empty/single-byte/max blocks, both checksums, and mixed data.
- [ ] T004 [REQ-002, REQ-003, REQ-004, REQ-005, REQ-009, REQ-013] [Plan:2.1] Implement the approved negotiated encoding and strict bounded decoder in `Private/KlipAroundProtocol.ps1`, using the approach verified by T016 and approved by T019.
- [ ] T005 [REQ-005, REQ-009, REQ-013] [Plan:2.1] Add malformed, truncated, corrupt frame, trailing/concatenated frame, oversized input/output and internal-resource, length mismatch, unnegotiated format, checksum mismatch, and compressor-failure cases in `Tests/KlipAround.Tests.ps1`; prove invalid bytes cannot be accepted.

**2.2 — Approved dependency distribution** (REQ-013, REQ-014). Only if T019
approves a dependency, implement its approved packaging and loading strategy
for supported online and offline installation paths, and test conflicts and
failures on each runtime. Preserve existing packaging and installer behavior.
If a later approved design does not use a dependency, revise this item and
retain its ID and rationale rather than silently marking it complete.

- [ ] T021 [REQ-013, REQ-014] [Plan:2.2] Implement and test the explicitly approved dependency packaging, offline distribution, and assembly-loading strategy without committing generated packages or temporary outputs.

**Acceptance criteria:** Focused codec tests pass with their runtimes and
outcomes recorded, approved dependency packaging and loading work on the
supported matrix, the raw default remains compatible, and malformed or
unnegotiated input is rejected within bounds.

### Phase 3: Session negotiation and transfer (P1)

**Goal:** Negotiate once and preserve integrity, retries, and legacy behavior.

**Status:** Blocked pending T019 and Phase 2.

**Dependencies:** T019 before implementation; T004 and T021 before codec integration;
T002 before legacy-pair tests; T006 before T007; T007 and T004 before T008;
T008 before T009.

**3.1 — Handshake and override** (REQ-001, REQ-006, REQ-008, REQ-009).
Add `[switch]$NoCompression` to `Public/Send-KlipAround.ps1` and
`Public/Receive-KlipAround.ps1`. The sender offers the approved format in
`HELLO.Payload` unless disabled; the receiver selects it only if offered and
locally enabled. The wire identifier and field details require T019 approval.
Guard missing properties under strict mode. An absent selection is raw; reject
malformed or unoffered selections. Bind the first selection for the entire
session and reproduce it on every `HELLO_ACK` path, including retries during
data and FIN grace. Ensure signed messages cover the payload fields.

- [ ] T006 [REQ-001, REQ-006, REQ-008, REQ-009] [Plan:3.1] Add sender/receiver negotiation, `-NoCompression` separately on each endpoint, legacy-field-absence, invalid selection, retry consistency, and authenticated handshake cases in `Tests/KlipAround.Tests.ps1`.
- [ ] T007 [REQ-001, REQ-006, REQ-008, REQ-009] [Plan:3.1] Implement offer and selection handling in `Public/Send-KlipAround.ps1` and `Public/Receive-KlipAround.ps1`, including all repeated `HELLO_ACK` paths.

**3.2 — Sender/receiver integration** (REQ-002, REQ-003, REQ-004, REQ-005,
REQ-008, REQ-009). Pass selected mode to the codec. Cache the chosen block
representation so retry/SREJ keeps the same original hash and encoding. Decode
only negotiated formats; preserve the receiver's corrupt-block missing-sequence
recovery while ensuring failure is observable and never counted as successful
raw decoding. Preserve whole-file SHA-256 verification over original bytes,
safe staging, explicit overwrite policy, and partial-file cleanup.

- [ ] T008 [REQ-002, REQ-003, REQ-004, REQ-005, REQ-008, REQ-009] [Plan:3.2] Wire `Private/KlipAroundProtocol.ps1` into `Public/Send-KlipAround.ps1` and `Public/Receive-KlipAround.ps1`; preserve cache, retries, authenticated messages, and original-byte hashing.
- [ ] T009 [REQ-001, REQ-003, REQ-004, REQ-005, REQ-008, REQ-009] [Plan:3.2] Extend `Tests/KlipAround.Tests.ps1` with negotiated mixed-block transfers, SREJ/lost ACK, authenticated transfer and tampering, malformed-block recovery, empty and boundary files, SHA-256 verification, overwrite policy and destination preservation, partial-file cleanup, and both new/1.0.4 peer directions.

**Acceptance criteria:** Record passing negotiation and transfer test results,
including authenticated cases. Invalid blocks are not accepted or promoted;
both legacy directions, signed and unsigned, transfer matching bytes without
sending compressed blocks to the old peer.

### Phase 4: Benchmark override and comparisons (P2)

**Goal:** Make raw-only benchmarking selectable and compare matched workloads.

**Status:** Blocked pending T019 and endpoint integration.

**Dependencies:** T019 and endpoint overrides in T007 precede T010; completed
transfer integration and benchmark propagation precede T012. Use T018's
prototype measurements for the decision, then select or confirm the final
compression level using T012 measurements of the implemented feature.

**4.1 — Benchmark behavior** (REQ-006, REQ-007, REQ-012). In
`Public/Test-KlipAroundPerformance.ps1`, pass the switch to both sender and
receiver job, and identify requested mode consistently in returned results,
summary and CSV without mislabeling a raw fallback as observed compression.
Do not silently change the current random input workload. Verify that comparisons
use the same bytes, not just the same size or newly generated random files.

- [ ] T010 [REQ-006, REQ-007, REQ-012] [Plan:4.1] Add `-NoCompression` propagation and mode labeling to `Public/Test-KlipAroundPerformance.ps1` for both endpoints and output shapes.
- [ ] T011 [REQ-007] [Plan:4.1] Extend benchmark tests in `Tests/KlipAround.Tests.ps1` to assert sender/job switch propagation, default behavior, result/summary/CSV labels, and failure handling.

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

- [ ] T012 [REQ-012, REQ-013] [Plan:4.2] Use `Tests/KlipAround.Tests.ps1` harness or a task-local measurement script to run matched simulated transfer comparisons of the implemented feature; record measurements and methodology in this plan without committing generated payloads or private data.

**Acceptance criteria:** Tests confirm that both endpoints receive the override
and output identifies the requested mode. Matched workloads on all three
supported runtimes report sizes, times, environments, integrity results, and
measurement limitations. An unavailable runtime remains an explicit validation
gap.

### Phase 5: Documentation and validation

**Goal:** Publish accurate usage and complete supported-runtime verification.

**Status:** Blocked pending T019 and implementation.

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

- [ ] T013 [REQ-006, REQ-007, REQ-011] [Plan:5.1] Update `Public/Send-KlipAround.ps1`, `Public/Receive-KlipAround.ps1`, `Public/Test-KlipAroundPerformance.ps1`, `en-US/about_KlipAround.help.txt`, and `README.md` to document actual command behavior.
- [ ] T014 [REQ-011, REQ-013, REQ-014] [Plan:5.1] Reconcile `docs/protocol-v2.md`, `docs/architecture.md`, `docs/troubleshooting.md`, the production decision record, installation guidance, and `RELEASE-NOTES.md` with verified behavior and pending evidence.

**5.2 — Release-quality verification** (active requirements). Run focused
tests first, then the existing unfiltered suite on Windows PowerShell 5.1,
Windows PowerShell 7, and Linux PowerShell 7; capture exact runtime versions,
commands, pass/fail/skip counts, exit codes, and evidence scope. Run the
contributor-documented analyzer and package checks. Preserve the native
clipboard/RDP gap unless separately authorized and actually validated. Check
local links, examples, and `git diff --check`. Do not claim completion for
unavailable runtime or compatibility evidence.

- [ ] T015 [REQ-001, REQ-002, REQ-003, REQ-004, REQ-005, REQ-006, REQ-007, REQ-008, REQ-009, REQ-011, REQ-012, REQ-013, REQ-014] [Plan:5.2] Run focused and full checks described in `CONTRIBUTING.md` and `.github/workflows/ci.yml`, including both legacy endpoint pairings, approved dependency loading and online/offline packaging; review benchmark evidence and record results, skips, and limitations in this plan.

The original T004, T005, T012, and T015 references to REQ-010 were replaced
with REQ-013 because REQ-010's no-dependency constraint was withdrawn. The
withdrawn T001 retains its historical reference.

**Acceptance criteria:** Documentation reflects verified behavior; focused and
unfiltered tests pass on the supported matrix, and analyzer and package checks
pass. Record commands, counts, skips, and remaining gaps. Required skipped
checks and unavailable platforms are not claimed as validated.

## Validation and evidence

**Planned:** Use isolated Pester tests and the three-runtime matrix described
in the phases above. Required cases cover strict decoding, signed and unsigned
old/new peer pairings, raw/mixed blocks, retries, malicious inputs, staging
safety, benchmark propagation, and matching file hashes. For a required test,
the named case must run and pass; an exit code alone, a skipped case, or a
filter that excludes it is not passing evidence. Record exact commands,
runtimes, counts, and limitations.

The Phase 1 gate requires a verified 1.0.4 package: establish source and
published-package identity, verify which modules each endpoint loaded, and
record transfer results separately. Strict decoding and resource bounds,
dependency evaluation, packaging/loading, and prototype simulation must pass
on the supported runtime matrix before the explicit production decision.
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
repetitive text fixture, representative one-block UTF-8 envelope sizes were 175,233 bytes raw,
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

- With `KLIPAROUND_TEST_REAL_CLIPBOARD=0`, ran
  `.\Build\Invoke-KlipAroundTests.ps1 -RequireLegacyCompatibility -FullNameFilter '*Multi-file transfer*' -OutputDirectory <session report directory>`
  on Windows PowerShell 5.1.26100.9818 and Windows PowerShell 7.7.1.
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
0 skipped, exit 0. Linux, native clipboard/RDP, and compression benchmark
comparisons remain unverified.

## Decisions, deviations, and open items

- [ADR 0018](../../decisions/0018-negotiate-optional-per-block-gzip-compression.md)
  is rejected. [ADR 0021](../../decisions/0021-evaluate-compression-algorithms.md)
  approves Zstandard for further testing only. The original GZip task T001
  and no-new-dependency requirement REQ-010 are withdrawn.
- T019 must obtain explicit approval of the production design and this revised
  plan before implementation. Decide whether and how to ship a dependency;
  resolve packaging, offline installation, security, maintenance, and Windows
  PowerShell 5.1 assembly-loading risks.
- Establish strict single-frame validation and bounded compressed input,
  output, and internal decoder/window memory on all supported runtimes.
  Initial candidate probes and microbenchmarks do not close this gate.
- Compression level remains open pending representative measurements.
- Native clipboard/RDP checks remain separate and require explicit approval
  and isolated endpoints.
