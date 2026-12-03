# KlipAround Test Coverage Improvement Plan (Archived)

## Purpose

Close behavior and assertion gaps identified from coverage and source inspection.
The original 2026-11-23 baseline was **905/1428 lines (63.4%)**. Phase 1 measured
**1087/1436 lines (75.7%)**; completed Phase 2 measured
**1142/1436 lines (79.5%)**. Coverage guides
test selection; a high percentage alone does not establish protocol correctness.

## Scope

Files expected to change:

- [Module tests](../../../Tests/KlipAround.Tests.ps1) (behavioral improvements).
- [Coverage runner](../../../Build/Invoke-KlipAroundTests.ps1),
  [runner tests](../../../Build/Invoke-KlipAroundTests.Tests.ps1), and
  [contributor instructions](../../../CONTRIBUTING.md) (instrumentation and usage).
- [Packaging tests](../../../Build/New-KlipAroundPackage.Tests.ps1) (keep release
  metadata assertions aligned with the module manifest).
- This document (status, evidence summary, and gap classification).

Tests and documentation are the primary scope. If a regression test reveals a
production defect, record expected versus actual behavior, the minimal fix, and
validation as a deviation. Do not weaken assertions or increase timeouts merely
to obtain a passing run.

## Measurement caveats (read before interpreting coverage numbers)

1. **Execution is not assertion:** A covered line can lack a meaningful check;
   an uncovered line can run in an uninstrumented child runspace. Inspect both
   source and tests before classifying a gap.
2. **Tracer scope:** The canonical runner is sequential and uses Pester's
   profiler-based tracer. Transfer-matrix child runspaces and benchmark jobs are
   not measured by this run. Their tests still provide behavioral evidence.
3. **Import-time artifacts:** Module discovery/import can precede tracing.
   Script-level initialization may therefore appear uncovered. Do not remove
   these files from the denominator just to improve the percentage.
4. **Different units:** JaCoCo reports line/instruction counts; Pester's console
   summary uses commands. The Phase 2 full run had **1432/1858 covered commands
   (77.07%)**, including **426 missed-command CSV records**. CSV commands may
   contain embedded newlines; physical CSV line counts are not command counts.
5. **No branch measurement:** This XML contains no branch counters. The absence
   of counters means branch coverage is unavailable, not zero or complete.
6. **Comparable evidence:** Source changes increased the line denominator from
   1428 to 1436. Record runtime, source revision/worktree state, filters, and
   instrumentation with each run; do not compare filtered or cross-platform
   results as if they were identical full-suite baselines.

## Evidence and status at completion

Reviewed on **2026-12-01**. The retained Phase 2 baseline reports are:

- [JaCoCo coverage](../../../TestResults/phase2-final/coverage.xml).
- [Missed commands](../../../TestResults/phase2-final/missed-commands.csv).
- [NUnit3 results](../../../TestResults/phase2-final/test-results.xml).

These Phase 2 artifacts are ignored, replaceable local files, not committed
release evidence. The full baseline run used **PowerShell 7.7.0 on Windows /
Pester 6.2.0**, without filters or native-clipboard opt-in. It spans
**2026-12-02 03:09:02Z to 03:14:12Z** (2026-12-01 19:09:02 to 19:14:12 local)
and contains **125 cases: 120 passed, 0 failed, 5 skipped**. The runner's
recorded process exit code was **0**. Source state was commit `8f7b07e` plus
the uncommitted Phase 2 tests; no production source changed in Phase 2. All
**69 selected Phase 2/helper/receiver/sender tests** also passed on Windows
PowerShell 5.1. The five runner regression tests passed separately during
runner implementation and were not rerun in this phase.

The Phase 2 full run measured **1142/1436 lines (79.5%)** and
**1432/1858 commands (77.07%)**, including **426 missed-command CSV records**.
Its per-file line-coverage breakdown was:

| Module source | Covered / total lines | Coverage |
| --- | ---: | ---: |
| `Public/Receive-KlipAround.ps1` | 271/351 | 77.2% |
| `Private/KlipAroundProtocol.ps1` | 305/368 | 82.9% |
| `Public/Send-KlipAround.ps1` | 282/331 | 85.2% |
| `Private/Clipboard.ps1` | 48/95 | 50.5% |
| `Public/Test-KlipAroundPerformance.ps1` | 122/153 | 79.7% |
| `KlipAround.psm1` | 0/12 | 0.0% |
| `Public/New-KlipAroundBootstrap.ps1` | 59/66 | 89.4% |
| `Private/Hashing.ps1` | 28/32 | 87.5% |
| `Public/Test-KlipAroundTransport.ps1` | 27/28 | 96.4% |
| **Total** | **1142/1436** | **79.5%** |

Phase 2's five skips were two Linux-only stalled-xclip cases and three opt-in
native Linux display/clipboard cases. Do not count them as passes or assume
Windows results establish Linux/RDP behavior. The NUnit root says `Skipped`
despite 120 passed cases; interpret case counts and failure records alongside
the runner exit code, rather than treating that label as "nothing ran."

The legacy root `coverage-report.md` was absent when this plan was completed.
This plan retains its historical baseline; subsequent summaries use runner artifacts.
Do not recreate the legacy report as a prerequisite for further test work.

### Phase 4 full-platform evidence

The unfiltered full suite ran with Pester 6.2.0 on all three supported
runtimes. For the Windows PowerShell 5.1 run, the process-local `PSModulePath`
included the existing Pester installation. Each run exited **0** with **0
failed** cases; the NUnit root is `Skipped` because each matrix run includes
expected platform-specific skips.

| Runtime | Pester | Cases (passed / failed / skipped) | Exit | Lines | Instructions | Missed commands |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| Windows PowerShell 5.1.26100.9818 | 6.2.0 | 142 (131 / 0 / 11) | 0 | 1141/1436 (79.5%) | 1451/1858 (78.1%) | 407 |
| PowerShell 7.7.0 on Windows | 6.2.0 | 142 (132 / 0 / 10) | 0 | 1175/1436 (81.8%) | 1492/1858 (80.3%) | 366 |
| PowerShell 7.7.0 on Ubuntu/WSL | 6.2.0 | 142 (131 / 0 / 11) | 0 | 1162/1436 (80.9%) | 1478/1858 (79.5%) | 380 |

Per-file line counts show the expected platform-specific clipboard difference;
the measured source denominator remains **1436 lines** on each runtime.

| Module source | Windows PowerShell 5.1 | PowerShell 7 on Windows | PowerShell 7 on Ubuntu |
| --- | ---: | ---: | ---: |
| `KlipAround.psm1` | 0/12 (0.0%) | 0/12 (0.0%) | 0/12 (0.0%) |
| `Private/Clipboard.ps1` | 26/95 (27.4%) | 59/95 (62.1%) | 46/95 (48.4%) |
| `Private/Hashing.ps1` | 30/32 (93.8%) | 30/32 (93.8%) | 30/32 (93.8%) |
| `Private/KlipAroundProtocol.ps1` | 304/368 (82.6%) | 305/368 (82.9%) | 305/368 (82.9%) |
| `Public/New-KlipAroundBootstrap.ps1` | 60/66 (90.9%) | 60/66 (90.9%) | 60/66 (90.9%) |
| `Public/Receive-KlipAround.ps1` | 271/351 (77.2%) | 271/351 (77.2%) | 271/351 (77.2%) |
| `Public/Send-KlipAround.ps1` | 282/331 (85.2%) | 282/331 (85.2%) | 282/331 (85.2%) |
| `Public/Test-KlipAroundPerformance.ps1` | 141/153 (92.2%) | 141/153 (92.2%) | 141/153 (92.2%) |
| `Public/Test-KlipAroundTransport.ps1` | 27/28 (96.4%) | 27/28 (96.4%) | 27/28 (96.4%) |
| **Total** | **1141/1436 (79.5%)** | **1175/1436 (81.8%)** | **1162/1436 (80.9%)** |

Windows runs skip Linux-only xclip cases; the Windows PowerShell 5.1 run also
skips the Core-only xclip-unavailable case. Ubuntu skips Windows clipboard
cmdlet/listener cases. Native X11 clipboard transfers remain opt-in and were
skipped; no native clipboard or RDP endpoint was exercised. Linux xclip
unavailable/display/timeout subprocess tests did run on Ubuntu/WSL, which
validates those subprocess error cases but does not certify native clipboard
integration. These reports are ignored local artifacts under `TestResults`:

- [Windows PowerShell 5.1 coverage](../../../TestResults/phase4-windows-pwsh51-final-rerun/coverage.xml),
  [missed commands](../../../TestResults/phase4-windows-pwsh51-final-rerun/missed-commands.csv),
  [NUnit results](../../../TestResults/phase4-windows-pwsh51-final-rerun/test-results.xml).
- [Windows PowerShell 7 coverage](../../../TestResults/phase4-windows-pwsh7-final/coverage.xml),
  [missed commands](../../../TestResults/phase4-windows-pwsh7-final/missed-commands.csv),
  [NUnit results](../../../TestResults/phase4-windows-pwsh7-final/test-results.xml).
- [Ubuntu PowerShell 7 coverage](../../../TestResults/phase4-linux-pwsh7-final/coverage.xml),
  [missed commands](../../../TestResults/phase4-linux-pwsh7-final/missed-commands.csv),
  [NUnit results](../../../TestResults/phase4-linux-pwsh7-final/test-results.xml).

| Phase | Status at completion |
| --- | --- |
| 1 | Delivered and validated; residual assertions explicitly carried into Phase 2. |
| 2 | Completed; Windows PowerShell 7 and 5.1 were validated in Phase 2, and the Phase 4 matrix now also validates Ubuntu PowerShell 7. Native clipboard/RDP checks remain opt-in. |
| 3 | Completed; runner, usage documentation, runner regression tests, and evidence procedure are in place. |
| 4 | Completed with full-platform evidence and explicit residual dispositions; native clipboard/RDP integration remains deferred. |

## Coverage goals

1. Every auth-enforcement throw path (nonce validation, mixed-mode, rebinding) has a direct
   negative test.
2. The sender retransmission/ACK state machine has in-process assertions on published message
   order and retry behavior.
3. Documented user entry points (session-less receiver start) are tested.
4. Remaining regions are classified as testable gaps, measurement limitations,
   pending platform checks, or explicit deferrals with rationale.

## Testing strategy and execution order

- **App type:** PowerShell CLI using a clipboard-based messaging protocol;
  containers and browser testing are not applicable.
- **Reuse:** Extend the existing Pester suite and in-memory transport harness.
  Keep real protocol/checksum/auth helpers under test; mock clipboard access and
  scripted waits only where appropriate for the contract being asserted.
- **Critical journeys:** authenticated/unauthenticated transfer; selective
  retransmission and corruption recovery; malformed/auth-context rejection;
  session-less binding; platform-specific transport failure and cleanup.
- **Isolation:** Use `TestDrive`, fresh sessions, and deterministic payloads.
  Restore changed environment variables and dispose streams/processes in cleanup.
  Native integration requires separate consent and dedicated endpoints; mocked
  clipboard transport is not equivalent evidence.
- **Order:** Phases 1 and 2 are complete, and Phase 3's runner is available.
  Phase 4 used it for unfiltered full-suite evidence on Windows PowerShell 5.1,
  PowerShell 7 on Windows, and PowerShell 7 on Linux, then mapped remaining
  command gaps to assertions, measurement limitations, or explicit deferrals.
  Keep native clipboard/RDP checks opt-in and separate from simulated transport
  results; do not claim those platforms validated without their evidence.

## Change plan

### Phase 1 — Untested protocol logic (high risk ÷ effort)

**Status:** ✅ Delivered (2026-11-23); see residual assertions below.

**Original targets:** Add in-process sender-state assertions, auth negatives,
session-less receiver discovery, and block-expansion error cases. The acceptance
review below distinguishes delivery from remaining assertions.

1. **Sender full state machine with mocked waits**
   ([`Send-KlipAround`](../../../Public/Send-KlipAround.ps1))
   - Extend the existing mocked `Wait-KlipAroundMessage`/`Publish-KlipAroundMessage` harness
     to script a complete transfer: `HELLO_ACK` → `FILE_META_ACK` → partial `ACK_REPORT`
     with `MissingSeqs` → completing `ACK_REPORT` → `FILE_EOF_ACK` → `FIN_ACK`.
   - Assert published message-type order, SREJ resend of exactly the missing sequences,
     window advance, final `PassThru` file/block totals, and streamed hash.
   - One additional case: `ACK_REPORT` timeout on first attempt, success on retry
     (covers the burst retry loop without exhausting `MaxRetries`).

2. **Auth assertion negative paths**
   ([sender](../../../Public/Send-KlipAround.ps1),
   [receiver](../../../Public/Receive-KlipAround.ps1))
   - Sender: mocked `HELLO_ACK` with wrong/missing `AuthSenderNonce` → throws sender nonce
     validation error; mocked follow-up message with changed `AuthReceiverNonce` → throws
     receiver nonce validation error.
   - Receiver: mocked second sender message with a different `AuthSenderNonce` → throws
     rebinding rejection; mocked authenticated `HELLO` with `AuthRequired` absent/false →
     throws auth-required-HELLO error.

3. **Session-less receiver start**
   ([`Receive-KlipAround`](../../../Public/Receive-KlipAround.ps1))
   - Mock `Get-KlipAroundClipboardText` to serve a valid sender `HELLO` envelope; call
     `Receive-KlipAround` without `-SessionId`; assert session binding to the HELLO's
     session and normal progression to `HELLO_ACK`.
   - Negative case: malformed clipboard payloads first, then a valid HELLO — assert the
     malformed-payload warning counter does not abort discovery.

4. **[`Expand-KlipAroundDataBlock`](../../../Private/KlipAroundProtocol.ps1) error branches**
   - Single `-TestCases` table: checksum mismatch, declared-length vs actual mismatch,
     unsupported/unexpected checksum algorithm, oversize declared length.

#### Phase 1 acceptance review

- Sender state-machine, retry, discovery, and the implemented rejection cases
  pass; the exact published message-type sequence is asserted.
- The original "all listed throw paths" criterion was broader than the delivered
  assertions. Missing sender nonce at the sender, missing/wrong receiver nonce at
  the receiver, and absent `AuthRequired` are not all directly tested yet.
  Phase 2 carries these forward; Phase 1 delivery is not an all-auth-path sign-off.
  The Phase 2 kickoff below adds the nonce cases and records existing
  omitted-flag acceptance without tightening authentication policy.

#### Phase 1 implementation notes

- Added **10 `It` definitions / 15 expanded cases**: sender state machine and
  ACK-timeout retry, three sender auth negatives, three receiver auth negatives,
  session-less discovery, and a six-case malformed-block table. The mixed-mode
  rejection test predates Phase 1 and is not one of these additions.
- Sender assertions check publish order, retransmitted sequences, window
  progress, file/block counts, and streamed SHA-256. Cache reuse is exercised,
  but cache-hit/hash-helper invocation counts are not independently asserted.
- The discovery case feeds malformed text before a valid unauthenticated HELLO.
  It asserts HELLO_ACK/FIN_ACK publication, not warning contents or rate limiting.
- The block table checks checksum/length mismatch, invalid declared length,
  expected-algorithm mismatch, missing checksum, and oversized encoded content.
  Declared-length maximum enforcement already had a separate test.

#### Phase 1 deviations from original plan

- **Production fix (strict-mode safe property access):** The auth assertion scriptblocks in
  `Send-KlipAround.ps1` and `Receive-KlipAround.ps1` read `AuthSenderNonce`/`AuthReceiverNonce`
  directly; under `Set-StrictMode`, messages genuinely missing those properties threw
  `PropertyNotFound` instead of the intended diagnostic errors, making the friendly
  "missing nonce" paths unreachable. Changed to guarded `PSObject.Properties.Name` lookups so
  the documented validation errors fire. Behavior for well-formed messages is unchanged.

#### Phase 1 validation evidence

- Full Pester suite after Phase 1: **92 passed, 0 failed, 5 skipped** (previously 77 passed).

### Phase 2 — Remaining protocol assertions and focused unit tests

**Status:** ✅ Completed and validated (2026-12-01).

**Goal:** Prioritize remaining receiver/auth contracts over inexpensive
percentage gains. Extend existing tests where practical; do not multiply every
case across the whole transfer matrix.

1. **Auth-enforcement assertions (completed)**
   - Sender tests cover absent and wrong `AuthSenderNonce` in HELLO_ACK.
   - Receiver tests cover missing and changed `AuthReceiverNonce` after a valid
     HELLO, using the bound sender nonce so the intended validation is reached.
   - Authenticated HELLO tests distinguish omitted `AuthRequired` from explicit
     `false`. Existing acceptance of omission with valid signature/nonces is
     preserved, while explicit `false` still rejects in authenticated mode.
     Authentication remains opt-in under
     [MADR 0017](../../decisions/0017-decline-auth-required-by-default-evolution.md).
     That decision does not itself specify the omitted-field rule; no new
     wire-policy tightening is introduced by this test-improvement batch.
   - Session-less auth discovery tests reject unsigned/invalidly signed HELLO
     before a valid signed HELLO and verify bound session/nonce context. The
     malformed-discovery warning is asserted separately.
   - `Wait-KlipAroundMessage` tests verify malformed/invalidly signed warning
     throttling and eventual acceptance using deterministic polling mocks.

2. **Receiver ordering, corruption recovery, and metadata guardrails
   (completed)**
   - Reverse-order, gap/duplicate, and corrupt-then-retransmit scenarios all
     verify output ordering/integrity and exact ACK/SREJ progress through a full
     mocked transfer.
   - Six metadata rejection cases assert no FILE_META_ACK or destination
     replacement; they cover invalid index, negative length, invalid/mismatched
     block size, zero blocks, and inconsistent total-block count.

3. **Real publish and wire-round-trip auth behavior (completed)**
   - `Publish-KlipAroundMessage` is now covered **6/6 measured lines** by the
     authenticated/unauthenticated tests with only clipboard writes mocked.
   - Captured envelopes parse successfully; authenticated signatures verify,
     unauthenticated messages omit Auth metadata, and null fields plus empty,
     singleton, and multiple block collections preserve signed array shape.
     The existing deterministic timestamp regression remains in place.

4. **ACK invariants and bounded replay history (completed)**
   - Five invalid ACK cases cover file/total-block context, regressing
     progress, and missing sequences below/above valid bounds; none publishes
     FILE_EOF or FIN.
   - A small digest-history bound verifies set/queue eviction and retained
     digest replay rejection independently of monotonic-ID filtering.

5. **Nonce contract (completed; not a 0%-coverage gap)**
   - `New-KlipAroundAuthNonce` has **5/5 measured lines** and a focused
     assertion that a non-default 32-byte nonce decodes to 32 bytes. No
     probabilistic uniqueness sampling or framework-only range test was added.

#### Test organization

- **Completed in the kickoff:** mocked sender tests now have their own
  `Mocked sender protocol` group outside the `TransferMatrix` parent. Excluding
  the matrix no longer excludes these in-process state-machine/auth assertions.
  The actual transfer matrix retains its tags and cases.
- Keep fixtures schema-complete (including `MessageType`) and use real signing,
  parsing, and checksum helpers where those contracts are under test. Avoid
  mocks at the very boundary the test claims to validate.

#### Phase 2 kickoff delivery

- Eight additional expanded cases: missing sender nonce at the sender,
  missing/changed receiver nonce after HELLO, three signed session-less
  discovery cases, and two warning-throttling/reset cases.
- Discovery rejects unsigned or incorrectly signed HELLO before accepting a
  correctly signed HELLO. Assertions verify the selected session, echoed
  sender nonce, receiver nonce, and authenticated follow-up wait. A deliberate
  fixture exception stops immediately after binding; these are not claimed
  as complete authenticated transfers. The full transfer matrix remains the
  separate end-to-end regression evidence.
- The omitted-flag discovery case records compatibility; the explicit-false
  rejection test was renamed to describe its actual input.
- The existing unauthenticated malformed-first discovery test now asserts its
  warning text/count instead of discarding warnings.
- Real parsing/signature validation and mocked polling establish warnings at
  invalid counts 1 and 10, reset after valid traffic from another session, and
  eventual acceptance of the valid intended-session message.
- Focused validation: **18/0/0** on PowerShell 7 and Windows PowerShell 5.1.
  The initial 5.1 attempt could not discover Pester; exposing the existing
  module directory inside that process resolved it without installation.
- Tag-isolation check: **10/0/0**, exit **0**, for `Mocked sender protocol`
  with `TransferMatrix` excluded.
- Full coverage validation: **100/0/5**, exit **0**, **1102/1436 lines (76.7%)**;
  instruction/command coverage **1372/1858 (73.84%)**, **486** missed commands.
  An interrupted first attempt was discarded and rerun to completion.
- **Receiver recovery (item 2):** reverse-order sorting, a sequence gap with
  duplicate buffered blocks, and checksum corruption followed by retransmission
  each complete a real mocked-protocol transfer. Tests assert exact ACK watermarks
  and missing sequences, destination bytes/hash, EOF/FIN acknowledgments, and
  cleanup. Six invalid metadata cases assert rejection before FILE_META_ACK and
  preserve any existing destination file.
- **Publishing and wire round trips (item 3):** authenticated and unauthenticated
  `Publish-KlipAroundMessage` paths parse back from the captured envelope; the
  signed form verifies against the configured key and the unsigned form omits
  Auth. Null payload fields and empty/singleton/multiple generic block collections
  preserve signature validity and array shape after serialization.
- **ACK/replay bounds (item 4):** five invalid sender ACK cases cover file index,
  total blocks, regressing watermark, and missing sequence values below/above
  valid bounds; assertions ensure no FILE_EOF or FIN is published. A bounded
  authentication-digest history test independently exercises eviction and
  retained-digest replay rejection without a message watermark.
- **Nonce contract (item 5):** a 32-byte decoded nonce is asserted directly.
  No probabilistic uniqueness test was added.
- Final validation: **120 passed / 0 failed / 5 skipped**, exit code **0**;
  line coverage **1142/1436 (79.5%)**, command/instruction coverage
  **1432/1858 (77.07%)**, **426** missed-command records. The five skips are
  the two Linux-only stalled-xclip tests and three opt-in native Linux clipboard
  tests listed above.
- The focused Phase 2/helper/receiver/sender set passed **69/0/0** on Windows
  PowerShell 5.1. PSScriptAnalyzer error-level checks and `git diff --check`
  passed. The first targeted receiver run exposed shared `TestDrive` paths;
  per-case destination isolation fixed the test fixture, and all receiver cases
  then passed on both Windows runtimes. No production fix or auth-policy change
  was required.

#### Phase 2 exit criteria

- **Met:** planned auth, ACK, replay, receiver recovery/metadata, publication,
  serialization, and nonce cases have focused assertions.
- **Met:** real publication and receiver ordering/recovery execute in-process;
  clipboard calls alone are mocked.
- **Met:** no new production defect was exposed; optional AuthKey behavior
  remains unchanged under MADR 0017.
- **Met:** focused Phase 2 tests and unfiltered full suite pass on Windows,
  with exit codes and skips recorded above. At Phase 2 close, Linux-specific
  validation was reserved for Phase 4 and was not represented as a Phase 2
  failure; Phase 4 later validated Linux unit/subprocess tests, while native
  clipboard/RDP integration remains deferred.

### Phase 3 — Reproducible coverage runner and evidence

**Status:** ✅ Completed (2026-12-01); runner, usage guidance, runner tests, and
the completion evidence summary are in place.

**Goal:** Make the coverage metric stable and honest.

Use a fresh process from the checkout root. The canonical full run includes the
matrix and uses no test filters:

```powershell
pwsh -NoProfile -File .\Build\Invoke-KlipAroundTests.ps1
```

Default outputs are the three report names under `TestResults`. Preserve
comparison runs with `-OutputDirectory` rather than overwriting evidence;
the Phase 2 evidence links above point to the separate `phase2-final` run:

```powershell
pwsh -NoProfile -File .\Build\Invoke-KlipAroundTests.ps1 -OutputDirectory .\TestResults\phase2-final
```

The runner fails on test/discovery failure, no runnable tests, or absent
coverage. Its displayed coverage target is informational, not an enforced gate.
Do not add an arbitrary percentage gate until behavior gaps and platform
baselines are understood.

#### Coverage runner implementation

- Added `Build/Invoke-KlipAroundTests.ps1` using Pester 6.2.0 configuration,
  detailed console output, module-only coverage, JaCoCo XML, NUnit3 results,
  and a missed-command CSV under `TestResults` by default.
- The default run includes the transfer matrix; optional filters select partial
  runs. Child-runspace and import-time measurement limitations are documented in
  `CONTRIBUTING.md`.
- Validation: default runner completed with **92 passed, 0 failed, 5 skipped**
  and exit code 0; generated JaCoCo reports **1087/1436 lines (75.7%)**. Five
  runner regression tests passed, including failure and empty-selection handling.
  Focused coverage runs passed on PowerShell 7 and Windows PowerShell 5.1
  (the latter required exposing the existing Pester installation through its
  process-local `PSModulePath`).

#### Evidence procedure for subsequent work

1. Run targeted names during implementation, then the unfiltered runner for
   each completed phase. A filtered success is not a full-suite result.
2. Record PowerShell/Pester versions, operating system, commit plus dirty-tree
   state, exact command/filters, native-clipboard opt-in state, and exit code.
   The Phase 1 baseline predates its commit; the Phase 2 baseline is `8f7b07e`
   plus uncommitted tests. Do not attribute either solely to a commit.
3. Record per-case pass/fail/skip counts and reasons, plus JaCoCo totals and
   per-file changes. Update this document's evidence summary.
4. Run the separate runner regression suite after runner changes, using the
   documented contributor command. Packaging tests and analyzer checks remain
   separate checks; the module coverage runner does not certify them.
5. Repeat full module tests on the supported Windows PowerShell 5.1,
   PowerShell 7 on Windows, and PowerShell 7 on Linux CI matrix before claiming
   cross-platform validation. At Phase 3 completion the full run was only
   recorded on Windows PowerShell 7; Phase 4's matrix above now provides the
   required full-suite evidence for all three runtimes.

### Phase 4 — Classify residual gaps, do not blanket-waive them

**Status:** ✅ Completed (2026-12-01); full supported-platform runs and residual
dispositions are recorded above. Native clipboard/RDP integration remains
explicitly deferred.

**Goal:** With Phase 2 complete, distinguish missing assertions, tracer
limitations, platform coverage, and deliberately deferred native checks.

#### Completed actions

1. Ran the unfiltered suite on Windows PowerShell 5.1, PowerShell 7 on Windows,
   and PowerShell 7 on Ubuntu/WSL. Versions, skips, exit codes, and coverage
   are recorded in the platform evidence table.
2. Reviewed the missed-command reports against source and tests. Added direct
   clipboard-wrapper assertions, benchmark bounds and successful-result
   coverage, a file-hash assertion, and a bootstrap output-extension guard.
3. Kept Linux xclip subprocess cases separate from native clipboard/RDP
   integration. Linux-only missing-tool, display, and timeout tests passed;
   native checks remain opt-in and were not enabled.
4. Updated the evidence summary and classified the remaining instrumentation
   limits and deferred error paths below.

| Area | Final disposition |
| --- | --- |
| Receiver ordering, ACK validation, replay bounds | Phase 2 mocked protocol coverage added; platform integration evidence remains separate. |
| Auth enforcement/discovery | Phase 2 assertions and full authenticated transfer regressions passed; preserve opt-in authentication. |
| Module import-time lines | `KlipAround.psm1` remains 0/12 on all runtimes because import-time initialization precedes tracing; the module import-path behavior test passes. Keep these lines in the denominator. |
| Transfer runspaces and benchmark jobs | The transfer matrix passes on all runtimes, and a deterministic mocked benchmark-success case asserts transfer/hash results, summary, recommendation, CSV output, and cleanup. Child-job import/receiver work is not measured by the profiler. |
| Clipboard wrapper functions | Added mocked routing, command-missing, empty-read, and error-propagation tests for the platform-specific clipboard wrappers. They do not access a native clipboard. |
| Linux xclip subprocesses | Linux-only missing-tool, missing-display, and timeout tests pass on Ubuntu/WSL. Process-start failures, unexpected nonzero exits, and exceptional cleanup remain unforced; no real X11 clipboard was used. |
| Native clipboard/RDP transfers | Explicitly deferred: no consent or isolated test endpoints were provided. The Linux opt-in flag enables tests but does not establish consent or isolation. Any future native run requires explicit operator approval and a disposable, isolated endpoint; see the [contributor instructions](../../../CONTRIBUTING.md#simulated-versus-native-testing). Simulated transport and xclip error tests do not establish native clipboard or RDP behavior. |
| Benchmark receiver-job errors | The success path and existing sender/cleanup failures are asserted. The missed-command report still includes receiver-job timeout/state errors, missing output files, and hash-mismatch paths; these diagnostic cases are deferred and are not represented as covered. |
| Bootstrap and hashing | Existing installer integrity/overwrite/WhatIf tests remain in place; added a `.ps1` extension guard and direct existing/missing-file SHA-256 helper assertions. Other temporary-file cleanup warnings remain residual error paths. |
| Listener compilation/fallback | Compiler-failure simulation remains deferred; the operational listener and normal import paths are exercised. No compiler failure was observed or claimed as tested. |

Final review must map material missed regions to an asserted contract, a named
platform test, a measurement limitation, or an explicit deferral. Native tests
must never be enabled automatically in a shared environment; any manual run
must follow the consent and isolation procedure in the
[contributor instructions](../../../CONTRIBUTING.md#simulated-versus-native-testing).

## Expected outcome

- Auth-enforcement and receiver recovery contracts now have direct
  positive/negative assertions without sacrificing end-to-end transfer coverage.
- Material uncovered regions have a documented disposition, including
  runspace/tracer limitations and native integration deferrals.
- Coverage changes are measured honestly: Phase 1 was 75.7%; the Phase 2
  kickoff was 76.7%; completed Phase 2 is 79.5%, with the production line
  denominator unchanged. Phase 4 measured 79.5% on Windows PowerShell 5.1,
  81.8% on Windows PowerShell 7, and 80.9% on Ubuntu PowerShell 7.
  The earlier roughly-85% forecast was not supported by a line-by-line estimate
  and is withdrawn; behavioral exit criteria govern completion.

## Validation

- Full unfiltered Pester suite: **142 cases, 0 failures, exit 0** on all three
  supported runtimes; platform-specific skips and coverage are listed above.
- Packaging regression tests: **2 passed, 0 failed**.
- CI-equivalent PSScriptAnalyzer run: **0 errors**; `git diff --check` passed.
- Native clipboard/RDP integration was not run and remains deferred; do not
  infer it from the simulated transfer matrix.
- Plan-only revisions do not imply a fresh test execution.

## Status log

- 2026-11-23: Plan created from coverage analysis of `coverage.xml`
  (905/1428 lines, 63.4%). No phases started.
- 2026-11-23: Phase 1 delivered — 10 new definitions / 15 expanded cases
  (97 total), full suite 92/0/5. One production deviation: strict-mode-safe
  nonce property access in auth assertions. Residual assertions are now listed
  under Phase 2.
- 2026-11-24: Reconciled the plan with supplied reports and current tests: 75.7%
  line coverage, 72.87% command coverage, 504 missed commands, no branch counters.
  Corrected Phase 1 assertion/count claims, recognized the implemented runner,
  reprioritized Phase 2, and refined residual-gap classification. Reports were
  inspected, not regenerated; the legacy summary's deletion was preserved.
- 2026-11-24: Committed/pushed Phase 1, runner, and plan as `ff656bd`, then
  began Phase 2. Auth/discovery assertions add eight cases; mocked sender tests
  are no longer matrix-tagged. MADR 0017 remains in force with no production
  authentication-policy changes. Full suite **100/0/5**, line coverage
  **76.7%**, focused tests **18/0/0** on PowerShell 7 and Windows PowerShell 5.1.
- 2026-12-01: Completed remaining Phase 2 receiver recovery/metadata,
  publication/wire-round-trip, ACK/replay, and nonce-contract cases. Full suite
  **120/0/5**, exit **0**, line coverage **79.5%**, command coverage **77.07%**.
  Focused Phase 2 tests **69/0/0** on Windows PowerShell 5.1; analyzer errors
  and whitespace checks **0**. No production changes; MADR 0017 preserved.
  Phase 3 is complete; at this point Phase 4 remained open for full
  supported-platform runs and final residual-gap disposition.
- 2026-12-01: Completed Phase 4 with **142 cases / 0 failures / exit 0** on
  Windows PowerShell 5.1, Windows PowerShell 7, and Ubuntu PowerShell 7.
  Added focused clipboard-wrapper, benchmark, hashing, and bootstrap tests;
  aligned the packaging release-notes assertion with the module manifest.
  Package tests passed **2/0**, PSScriptAnalyzer reported **0 errors**, and
  whitespace validation passed. No production source changed. Native
  clipboard/RDP checks and listed benchmark/xclip error branches remain
  explicitly deferred or unmeasured.
