> Historical snapshot of [plan.md](../../plan.md); not an authoritative plan or quality-gate verdict. Links in the copied plan may not resolve here; consult the original.

# Implementation Plan: Opportunistic Clipboard Compression

## Purpose

**Status:** Approved; Phase 1 is in progress, with strict decoding feasibility
still blocking codec implementation.

Extend protocol v2 with negotiated, independent GZip blocks and raw fallback
for unsupported peers or blocks that do not shrink. Add `-NoCompression` to
the sender, receiver, and benchmark. Preserve current integrity, retry,
authentication, and supported-platform behavior.

## Scope

**In scope:** Negotiation, per-block codec and transfer integration, overrides
on all three public commands, tests, benchmark comparisons, and related docs.
Main implementation files are `Private/KlipAroundProtocol.ps1`, the sender,
receiver, and benchmark scripts in `Public`, and `Tests/KlipAround.Tests.ps1`.

**Out of scope:** Authentication policy changes, encryption, persistent resume,
replacement of protocol v2, and unrelated compression codecs.

**Constraints and references:** Follow the
[protocol proposal](../../protocol-v2.md#proposed-optional-compression-extension),
[architecture](../../architecture.md),
[proposed ADR 0018](../../decisions/0018-negotiate-optional-per-block-gzip-compression.md),
and [contributor guidance](../../../CONTRIBUTING.md). Preserve the 1.0.4 wire
path, half-duplex sequencing, existing authentication policy, Windows
PowerShell 5.1 and PowerShell 7 on Windows/Linux, and bounded memory. Use
built-in .NET APIs without a new runtime dependency. Compare serialized sizes
and timings without assuming a speed improvement.

This plan follows the [pilot format](../README.md) and is authoritative for
compression requirements and tasks.

## Requirements

- **REQ-001**: Capable peers negotiate a session compression format; an absent selection produces raw blocks, an unoffered selection is rejected, and negotiation remains stable through retries.
- **REQ-002**: The sender chooses compression independently per block only when its complete serialized representation is smaller; otherwise it uses the existing raw format.
- **REQ-003**: The receiver accepts mixed negotiated compressed and raw blocks, restores original bytes in sequence, and preserves retries and file boundaries.
- **REQ-004**: Lengths and block/file checksums describe original bytes; an unverified file is never promoted over an existing destination.
- **REQ-005**: The receiver bounds compressed input and decompressed output and rejects malformed, truncated, trailing, oversized, unnegotiated, or length/checksum-mismatched compressed data.
- **REQ-006**: `-NoCompression` suppresses the sender's offer or the receiver's selection; either endpoint forces a raw session.
- **REQ-007**: `Test-KlipAroundPerformance -NoCompression` applies the setting to both internal endpoints and identifies the mode in results.
- **REQ-008**: Existing v2 peers interoperate through raw fallback in both sender/receiver directions, including authentication where supported.
- **REQ-009**: Compression failures surface explicitly and do not silently masquerade as successful raw fallback.
- **REQ-010**: The feature works on supported Windows PowerShell 5.1 and PowerShell 7 Windows/Linux runtimes without a new runtime dependency.
- **REQ-011**: Public help and relevant user, protocol, architecture, and release documentation describe implemented behavior and limitations.
- **REQ-012**: Benchmarks compare raw and opportunistic transfers using matched inputs and record serialized sizes, end-to-end times, environments, and limitations without asserting an unsupported speed guarantee.

## Change plan

### Phase 1: Feasibility and baseline

**Goal:** Establish strict GZip feasibility and a verified legacy endpoint.

**Status:** Interoperability baseline complete on Windows; strict decoding
feasibility remains open.

**Dependencies:** None.

**1.1 — Strict GZip feasibility** (REQ-005, REQ-010). Before implementing the
decoder, verify on both .NET Framework and modern .NET that the chosen approach
can identify a complete single GZip member, reject truncation, corrupt trailer,
concatenated members, and trailing data, and bound output during reads.
`GZipStream` alone must not be assumed to provide these guarantees; read-ahead
or runtime-specific EOF behavior can hide invalid input. If built-in APIs
cannot enforce the contract without a new dependency, stop for a design decision
instead of weakening validation or claiming compatibility.

- [ ] T001 [REQ-005, REQ-010] [Plan:1.1] In `Tests/KlipAround.Tests.ps1`, prototype focused in-memory GZip contract cases and run them on Windows PowerShell 5.1 and PowerShell 7; record the actual API behavior and viable validation approach.

**1.2 — Interoperability baseline** (REQ-008).
Use the retained `artifacts/KlipAround.1.0.4.nupkg` if available, verify its
identity and provenance before use, and otherwise obtain a verified release
package through the documented release process. Use isolated module paths and
distinct runspaces/processes, proving the legacy endpoint loads the extracted
package rather than the checkout. Do not publish, alter existing packages, or
use a real clipboard without explicit permission.

- [x] T002 [REQ-008] [Plan:1.2] Extend the harness in `Tests/KlipAround.Tests.ps1` to exercise an isolated, verified 1.0.4 endpoint alongside the checkout endpoint over shared simulated transport; cover both directions and record package identity.

**Acceptance criteria:** Record a viable, tested strict validation approach and
verified legacy endpoint identity. If either is unavailable, record the
blocker rather than claiming the gate passed.

### Phase 2: Foundational block codec

**Goal:** Encode and decode independently validated raw or GZip blocks.

**Status:** Planned.

**Dependencies:** T001 establishes the strict validation approach before T004;
T003 precedes T004, and T005 verifies the implementation.

**2.1 — Block representation and bounded decoding** (REQ-002, REQ-003,
REQ-004, REQ-005, REQ-009, REQ-010). Extend
`New-KlipAroundDataBlock` and `Expand-KlipAroundDataBlock` in
`Private/KlipAroundProtocol.ps1`; keep the default raw path byte-compatible.
For negotiated GZip, checksum original bytes, compare complete serialized
block sizes including metadata/Base64, and emit the compressed form only when
strictly smaller. Check format/algorithm, integer and encoded size bounds before
allocation, compressed-length equality, single-member completeness, declared
output length, block size, and original-byte checksum. Include safe cleanup.
Establish and document a finite input bound compatible with the sender's actual
selection rule and verify maximum-block cases.

- [ ] T003 [REQ-002, REQ-003, REQ-004] [Plan:2.1] Add focused codec cases in `Tests/KlipAround.Tests.ps1` for raw fallback, exact serialized-size comparison, empty/single-byte/max blocks, both checksums, and mixed data.
- [ ] T004 [REQ-002, REQ-003, REQ-004, REQ-005, REQ-009, REQ-010] [Plan:2.1] Implement the negotiated encoding and strict bounded decoder in `Private/KlipAroundProtocol.ps1`, using only the API approach verified by T001.
- [ ] T005 [REQ-005, REQ-009, REQ-010] [Plan:2.1] Add malformed, truncated, corrupt trailer, trailing/concatenated member, oversized input/output, length mismatch, unnegotiated format, checksum mismatch, and compressor-failure cases in `Tests/KlipAround.Tests.ps1`; prove invalid bytes cannot be accepted.

**Acceptance criteria:** Focused codec tests pass, the raw default remains
compatible, and malformed or unnegotiated input is rejected within bounds.

### Phase 3: Session negotiation and transfer (P1)

**Goal:** Negotiate once and preserve integrity, retries, and legacy behavior.

**Status:** Planned.

**Dependencies:** Phase 2 before codec integration; T002 before legacy-pair
tests; T006 before T007; T007 and T004 before T008; T008 before T009.

**3.1 — Handshake and override** (REQ-001, REQ-006, REQ-008, REQ-009).
Add `[switch]$NoCompression` to `Public/Send-KlipAround.ps1` and
`Public/Receive-KlipAround.ps1`. The sender offers `gzip` in `HELLO.Payload`
unless disabled; the receiver selects it only if offered and locally enabled.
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

**Acceptance criteria:** Negotiation and transfer tests pass, invalid blocks
are not accepted or promoted, and both legacy pairings transfer matching bytes
without sending compressed blocks to the old peer.

### Phase 4: Benchmark override and comparisons (P2)

**Goal:** Make raw-only benchmarking selectable and compare matched workloads.

**Status:** Planned.

**Dependencies:** Endpoint overrides in T007 precede T010; completed transfer
integration and benchmark propagation precede T012. Select the final
compression level only after T012 measurements.

**4.1 — Benchmark behavior** (REQ-006, REQ-007, REQ-012). In
`Public/Test-KlipAroundPerformance.ps1`, pass the switch to both sender and
receiver job, and identify requested mode consistently in returned results,
summary and CSV without mislabeling a raw fallback as observed compression.
Do not silently change the current random input workload. Verify that comparisons
use the same bytes, not just the same size or newly generated random files.

- [ ] T010 [REQ-006, REQ-007, REQ-012] [Plan:4.1] Add `-NoCompression` propagation and mode labeling to `Public/Test-KlipAroundPerformance.ps1` for both endpoints and output shapes.
- [ ] T011 [REQ-007] [Plan:4.1] Extend benchmark tests in `Tests/KlipAround.Tests.ps1` to assert sender/job switch propagation, default behavior, result/summary/CSV labels, and failure handling.

**4.2 — Representative measurements** (REQ-010, REQ-012). Compare the same
deterministic text/repetitive, random, and already-compressed bytes in both
modes, with equivalent block/window/checksum settings and iterations. Run the
comparisons on Windows PowerShell 5.1, Windows PowerShell 7, and Linux
PowerShell 7. Record actual serialized UTF-8 envelope sizes, end-to-end transfer
time, byte/hash match, platform/runtime, and method for each. Use an isolated
simulated harness for repeatability; it does not measure real clipboard/RDP
latency. Benchmark compression levels on the supported runtimes before
selecting a default. Run any actual clipboard benchmark only with explicit
operator approval and isolated endpoints; record unavailable runtimes as gaps.

- [ ] T012 [REQ-010, REQ-012] [Plan:4.2] Use `Tests/KlipAround.Tests.ps1` harness or a task-local measurement script to run matched in-memory workload comparisons; record measurements and methodology in this plan without committing generated payloads or private data.

**Acceptance criteria:** Both endpoints receive the override, output identifies
the requested mode, and matched workloads on all three supported runtimes
report sizes, times, environments, integrity results, and measurement
limitations. An unavailable runtime remains an explicit validation gap.

### Phase 5: Documentation and validation

**Goal:** Publish accurate usage and complete supported-runtime verification.

**Status:** Planned.

**Dependencies:** Implemented and tested behavior precedes documentation;
T015 follows implementation, benchmarks, and documentation.

**5.1 — Documentation** (REQ-006, REQ-007, REQ-011). After implementation and
tests establish behavior, update command comment-based help in the three
`Public` scripts, `en-US/about_KlipAround.help.txt`, `README.md`,
`docs/protocol-v2.md`, `docs/architecture.md`, `docs/troubleshooting.md`, and
`docs/decisions/0018-negotiate-optional-per-block-gzip-compression.md`.
Describe default negotiation, both fallbacks, overrides, resource limits,
compatibility evidence, and benchmark mode. Mark ADR accepted only after
approval and confirmation. Add an unreleased entry to `RELEASE-NOTES.md`
without changing a published version's historical notes.

- [ ] T013 [REQ-006, REQ-007, REQ-011] [Plan:5.1] Update `Public/Send-KlipAround.ps1`, `Public/Receive-KlipAround.ps1`, `Public/Test-KlipAroundPerformance.ps1`, `en-US/about_KlipAround.help.txt`, and `README.md` to document actual command behavior.
- [ ] T014 [REQ-011] [Plan:5.1] Reconcile `docs/protocol-v2.md`, `docs/architecture.md`, `docs/troubleshooting.md`, `docs/decisions/0018-negotiate-optional-per-block-gzip-compression.md`, and `RELEASE-NOTES.md` with verified behavior and pending evidence.

**5.2 — Release-quality verification** (REQ-001 through REQ-012). Run focused
tests first, then the existing unfiltered suite on Windows PowerShell 5.1,
Windows PowerShell 7, and Linux PowerShell 7; capture exact runtime versions,
commands, pass/fail/skip counts, exit codes, and evidence scope. Run the
contributor-documented analyzer and package checks. Preserve the native
clipboard/RDP gap unless separately authorized and actually validated. Check
local links, examples, and `git diff --check`. Do not claim completion for
unavailable runtime or compatibility evidence.

- [ ] T015 [REQ-001, REQ-002, REQ-003, REQ-004, REQ-005, REQ-006, REQ-007, REQ-008, REQ-009, REQ-010, REQ-011, REQ-012] [Plan:5.2] Run focused and full checks described in `CONTRIBUTING.md` and `.github/workflows/ci.yml`, including both legacy endpoint pairings; review the matched benchmark evidence, and record results, skips, and limitations in this plan.

**Acceptance criteria:** Documentation reflects verified behavior; focused and
unfiltered tests pass on the supported matrix, with checks, skips, and any
remaining gaps recorded. Unavailable platforms are not claimed as validated.

## Validation and evidence

**Planned:** Primary evidence is isolated Pester coverage and the documented three-runtime
matrix. Test signed and unsigned sessions, old/new peer pairings, raw/mixed
blocks, retry behavior, malicious inputs, staging safety, benchmark propagation,
and matching file hashes. Native clipboard and RDP validation are separate,
explicitly authorized activities; skipped or unavailable checks remain gaps.
The benchmark currently creates random bytes: use a separate matched-input
harness for compressible and already-compressed data unless the user approves
an expanded benchmark interface.

**Results (2026-12-04 UTC):**

- Generated an [approval-time traceability snapshot](snapshots/2026-12-04-approved-01/review.md).
  Its mappings are unreviewed and neither external quality gate was run.
  Later plan edits make that snapshot historical, not current status.
- A [post-baseline traceability snapshot](snapshots/2026-12-04-baseline-01/review.md)
  records this plan state; it is also unreviewed and is not a gate verdict.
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
  been established. T001 and the dependent decoder remain incomplete.
- The retained `KlipAround.1.0.4.nupkg` and an independent `Save-PSResource`
  PSGallery download both had SHA-256
  `B5480D65C6FD5AC700CF1661D502C5C2AC2FDE0DA9ADE1E3365D28E231A24063`.
  The archive metadata identifies source commit
  `61a44c6637d668ac94212ee55311b88559abc9f0`, matching remote tag `1.0.4`.
  A read-only agent compared 15 packaged payload files to that tag after
  line-ending normalization and confirmed distinct installed and checkout
  module paths in separate runspaces. Those checks alone did not establish
  package publication identity or execute a transfer; the Gallery hash
  comparison was performed separately.
- The `*Multi-file transfer*` Pester filter ran the existing simulated matrix
  and four added 1.0.4/checkout cases (both directions, unsigned and
  authenticated) on each Windows runtime: 23 passed, 0 failed, 1 skipped,
  exit 0; 127 other cases were not run. The skipped case was the
  opt-in Linux native clipboard test. Each legacy case checked the archive
  hash, extracted it into an isolated test directory, and verified each
  endpoint's imported module path. Received file SHA-256 matched the input.
  Windows PowerShell again imported Pester 6.2.0 by explicit manifest path.
- Compression implementation, Linux runtime, native clipboard/RDP, and
  benchmark checks have not been run.

## Decisions, deviations, and open items

- Strict single-member GZip validation across runtimes and an appropriate
  compressed-input bound remain feasibility work; do not weaken the contract.
- Compression level remains open pending representative measurements.
- Native clipboard/RDP checks remain separate and require explicit approval
  and isolated endpoints.
- Methodology pilot: the implementation skill expects a separate full feature
  specification and constitution, whereas this pilot deliberately uses the
  authoritative single plan and contributor guidance. The generated
  requirements-only snapshot is not a full specification, and no
  constitution or gate verdict was fabricated.
- Methodology pilot: the independent legacy-provenance agent returned
  source/tag and installed-module evidence but correctly left publication
  identity and transfer testing unproven; a Gallery download and separate
  tests were needed. A Pester `FullName` filter containing a parameterized
  case value selected zero tests despite exit code 0; check test counts, not
  exit codes alone.

## Requirement Mapping

Generated from task references. Task IDs describe planned work, not implementation evidence.

| REQ ID | Description | Plan Items | Implementation Evidence |
| --- | --- | --- | --- |
| REQ-001 | Capable peers negotiate a session compression format; an absent selection produces raw blocks, an unoffered selection is rejected, and negotiation remains stable through retries. | 3.1, 3.2, 5.2 | T006, T007, T009, T015 (planned) |
| REQ-002 | The sender chooses compression independently per block only when its complete serialized representation is smaller; otherwise it uses the existing raw format. | 2.1, 3.2, 5.2 | T003, T004, T008, T015 (planned) |
| REQ-003 | The receiver accepts mixed negotiated compressed and raw blocks, restores original bytes in sequence, and preserves retries and file boundaries. | 2.1, 3.2, 5.2 | T003, T004, T008, T009, T015 (planned) |
| REQ-004 | Lengths and block/file checksums describe original bytes; an unverified file is never promoted over an existing destination. | 2.1, 3.2, 5.2 | T003, T004, T008, T009, T015 (planned) |
| REQ-005 | The receiver bounds compressed input and decompressed output and rejects malformed, truncated, trailing, oversized, unnegotiated, or length/checksum-mismatched compressed data. | 1.1, 2.1, 3.2, 5.2 | T001, T004, T005, T008, T009, T015 (planned) |
| REQ-006 | `-NoCompression` suppresses the sender's offer or the receiver's selection; either endpoint forces a raw session. | 3.1, 4.1, 5.1, 5.2 | T006, T007, T010, T013, T015 (planned) |
| REQ-007 | `Test-KlipAroundPerformance -NoCompression` applies the setting to both internal endpoints and identifies the mode in results. | 4.1, 5.1, 5.2 | T010, T011, T013, T015 (planned) |
| REQ-008 | Existing v2 peers interoperate through raw fallback in both sender/receiver directions, including authentication where supported. | 1.2, 3.1, 3.2, 5.2 | T002, T006, T007, T008, T009, T015 (planned) |
| REQ-009 | Compression failures surface explicitly and do not silently masquerade as successful raw fallback. | 2.1, 3.1, 3.2, 5.2 | T004, T005, T006, T007, T008, T009, T015 (planned) |
| REQ-010 | The feature works on supported Windows PowerShell 5.1 and PowerShell 7 Windows/Linux runtimes without a new runtime dependency. | 1.1, 2.1, 4.2, 5.2 | T001, T004, T005, T012, T015 (planned) |
| REQ-011 | Public help and relevant user, protocol, architecture, and release documentation describe implemented behavior and limitations. | 5.1, 5.2 | T013, T014, T015 (planned) |
| REQ-012 | Benchmarks compare raw and opportunistic transfers using matched inputs and record serialized sizes, end-to-end times, environments, and limitations without asserting an unsupported speed guarantee. | 4.1, 4.2, 5.2 | T010, T012, T015 (planned) |
