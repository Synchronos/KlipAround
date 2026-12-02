# KlipAround Test Coverage Improvement Plan (Working Document)

## Purpose

Close behavior and assertion gaps identified from coverage and source inspection.
The original 2026-11-23 baseline was **905/1428 lines (63.4%)**. Phase 1 measured
**1087/1436 lines (75.7%)**; completed Phase 2 now measures
**1142/1436 lines (79.5%)**. Coverage guides
test selection; a high percentage alone does not establish protocol correctness.

## Scope

Files expected to change:

- [Module tests](../../Tests/KlipAround.Tests.ps1) (behavioral improvements).
- [Coverage runner](../../Build/Invoke-KlipAroundTests.ps1),
  [runner tests](../../Build/Invoke-KlipAroundTests.Tests.ps1), and
  [contributor instructions](../../CONTRIBUTING.md) (instrumentation and usage).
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
   summary uses commands. The latest run has **1432/1858 covered commands
   (77.07%)**, including **426 missed-command CSV records**. CSV commands may
   contain embedded newlines; physical CSV line counts are not command counts.
5. **No branch measurement:** This XML contains no branch counters. The absence
   of counters means branch coverage is unavailable, not zero or complete.
6. **Comparable evidence:** Source changes increased the line denominator from
   1428 to 1436. Record runtime, source revision/worktree state, filters, and
   instrumentation with each run; do not compare filtered or cross-platform
   results as if they were identical full-suite baselines.

## Current evidence and status

Reviewed on **2026-12-01**. The latest retained module reports are:

- [JaCoCo coverage](../../TestResults/phase2-final/coverage.xml).
- [Missed commands](../../TestResults/phase2-final/missed-commands.csv).
- [NUnit3 results](../../TestResults/phase2-final/test-results.xml).

These are ignored, replaceable local artifacts, not committed release evidence.
The full run used **PowerShell 7.7.0 on Windows / Pester 6.2.0**, without filters
or native-clipboard opt-in. It spans **2026-12-02 03:09:02Z to 03:14:12Z**
(2026-12-01 19:09:02 to 19:14:12 local) and contains
**125 cases: 120 passed, 0 failed, 5 skipped**. The runner's recorded process
exit code was **0**. Source state was commit `8f7b07e` plus the uncommitted
Phase 2 tests; no production source changed in Phase 2. All **69 selected
Phase 2/helper/receiver/sender tests** also passed on Windows PowerShell 5.1.
The five runner regression tests passed separately during runner implementation
and were not rerun in this phase.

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

The five skips are two Linux-only stalled-xclip cases and three opt-in native
Linux display/clipboard cases. Do not count them as passes or assume Windows
results establish Linux/RDP behavior. The NUnit root says `Skipped` despite 120
passed cases; interpret case counts and failure records alongside the runner
exit code, rather than treating that label as "nothing ran."

The legacy root `coverage-report.md` is absent in the current worktree. This
plan retains its historical baseline; current summaries use the runner artifacts.
Do not recreate the legacy report as a prerequisite for further test work.

| Phase | Current status |
| --- | --- |
| 1 | Delivered and validated; residual assertions explicitly carried into Phase 2. |
| 2 | Completed and validated on Windows PowerShell 7 and 5.1; Linux/native clipboard validation remains a Phase 4 platform item. |
| 3 | Completed; runner, usage documentation, runner regression tests, and evidence procedure are in place. |
| 4 | In progress; residual classifications are drafted, with supported-platform validation and final disposition still pending. |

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
  Use it to gather unfiltered full-suite evidence on Windows PowerShell 5.1,
  PowerShell 7 on Windows, and PowerShell 7 on Linux. Then inspect the missed
  commands and close Phase 4 by mapping material gaps to focused assertions,
  platform evidence, measurement limitations, or explicit deferrals. Keep
  native clipboard/RDP checks opt-in and separate from simulated transport
  results; do not claim those platforms validated without their evidence.

## Change plan

### Phase 1 — Untested protocol logic (high risk ÷ effort)

**Status:** ✅ Delivered (2026-11-23); see residual assertions below.

**Original targets:** Add in-process sender-state assertions, auth negatives,
session-less receiver discovery, and block-expansion error cases. The acceptance
review below distinguishes delivery from remaining assertions.

1. **Sender full state machine with mocked waits**
   ([`Send-KlipAround`](../../Public/Send-KlipAround.ps1))
   - Extend the existing mocked `Wait-KlipAroundMessage`/`Publish-KlipAroundMessage` harness
     to script a complete transfer: `HELLO_ACK` → `FILE_META_ACK` → partial `ACK_REPORT`
     with `MissingSeqs` → completing `ACK_REPORT` → `FILE_EOF_ACK` → `FIN_ACK`.
   - Assert published message-type order, SREJ resend of exactly the missing sequences,
     window advance, final `PassThru` file/block totals, and streamed hash.
   - One additional case: `ACK_REPORT` timeout on first attempt, success on retry
     (covers the burst retry loop without exhausting `MaxRetries`).

2. **Auth assertion negative paths**
   ([sender](../../Public/Send-KlipAround.ps1),
   [receiver](../../Public/Receive-KlipAround.ps1))
   - Sender: mocked `HELLO_ACK` with wrong/missing `AuthSenderNonce` → throws sender nonce
     validation error; mocked follow-up message with changed `AuthReceiverNonce` → throws
     receiver nonce validation error.
   - Receiver: mocked second sender message with a different `AuthSenderNonce` → throws
     rebinding rejection; mocked authenticated `HELLO` with `AuthRequired` absent/false →
     throws auth-required-HELLO error.

3. **Session-less receiver start**
   ([`Receive-KlipAround`](../../Public/Receive-KlipAround.ps1))
   - Mock `Get-KlipAroundClipboardText` to serve a valid sender `HELLO` envelope; call
     `Receive-KlipAround` without `-SessionId`; assert session binding to the HELLO's
     session and normal progression to `HELLO_ACK`.
   - Negative case: malformed clipboard payloads first, then a valid HELLO — assert the
     malformed-payload warning counter does not abort discovery.

4. **[`Expand-KlipAroundDataBlock`](../../Private/KlipAroundProtocol.ps1) error branches**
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
     [MADR 0017](../decisions/0017-decline-auth-required-by-default-evolution.md).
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
  with exit codes and skips recorded above. Linux-specific integration remains
  explicitly pending Phase 4 and is not represented as a Phase 2 failure.

### Phase 3 — Reproducible coverage runner and evidence

**Status:** ✅ Completed (2026-12-01); runner, usage guidance, runner tests, and
the current evidence summary are in place.

**Goal:** Make the coverage metric stable and honest.

Use a fresh process from the checkout root. The canonical full run includes the
matrix and uses no test filters:

```powershell
pwsh -NoProfile -File .\Build\Invoke-KlipAroundTests.ps1
```

Default outputs are the three report names under `TestResults`. Preserve
comparison runs with `-OutputDirectory` rather than overwriting evidence;
the current evidence links above point to the separate `phase2-final` run:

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
   per-file changes. Update this document's current evidence summary.
4. Run the separate runner regression suite after runner changes, using the
   documented contributor command. Packaging tests and analyzer checks remain
   separate checks; the module coverage runner does not certify them.
5. Repeat full module tests on the supported Windows PowerShell 5.1,
   PowerShell 7 on Windows, and PowerShell 7 on Linux CI matrix before claiming
   cross-platform validation. The recorded full coverage run is PowerShell 7
   on Windows; a focused Windows PowerShell 5.1 smoke test is not a full baseline.

### Phase 4 — Classify residual gaps, do not blanket-waive them

**Status:** 🟨 In progress; classification is drafted, but supported-platform
evidence and final residual-gap review remain pending.

**Goal:** With Phase 2 complete, distinguish missing assertions, tracer
limitations, platform coverage, and deliberately deferred native checks.

#### Remaining actions

1. Run the unfiltered test suite on Windows PowerShell 5.1, PowerShell 7 on
   Windows, and PowerShell 7 on Linux. Record runtime/Pester versions, skips,
   and exit codes separately; focused tests are not a substitute for a full
   platform run.
2. Review the current missed-command report alongside source and assertions.
   For each material region, add a focused test only when the behavior is
   currently unasserted; otherwise record the measurement limitation or
   evidence that supports its disposition.
3. Keep Linux xclip and native clipboard/RDP results distinct. Run native
   clipboard checks only with explicit consent and dedicated test endpoints;
   simulated clipboard transport does not satisfy this action.
4. Update the evidence summary and disposition table, then record final
   outstanding risks and any explicitly accepted deferrals.

| Area | Disposition / next evidence |
| --- | --- |
| Receiver ordering, ACK validation, replay bounds | Phase 2 mocked protocol coverage added; platform integration evidence remains separate. |
| Auth enforcement/discovery | Phase 2 assertions and full authenticated transfer regressions passed; preserve opt-in authentication. |
| Module import-time lines | Instrumentation limitation; existing import tests still matter. |
| Transfer runspaces and benchmark jobs | Measurement limitation, not permission to omit behavioral assertions. |
| Clipboard wrapper functions | Unit-test routing, missing commands, empty reads, and error propagation with native commands mocked; do not require real clipboard access for these checks. |
| Native clipboard/RDP transfers | Deferred environment validation; use explicit consent and dedicated test endpoints. The simulated matrix replaces clipboard primitives and does not establish native transport coverage. |
| Linux xclip subprocesses | Existing stalled-process tests are skipped on this Windows run. Require Linux execution evidence; not a blanket accepted gap. |
| Listener compilation/fallback | Fresh-process setup is possible; defer brittle compiler-failure simulation unless justified by risk. A cached type or failed compiler is a different condition from absent assertions. |
| Remaining benchmark/bootstrap/error paths | Review concrete missed commands after higher-risk tests; accept/defer with a reason rather than assuming entire helpers are covered. |

Final review must map material missed regions to an asserted contract, a named
platform test, a measurement limitation, or an explicit deferral. Native tests
must never be enabled automatically in a shared environment.

## Expected outcome

- Auth-enforcement and receiver recovery contracts now have direct
  positive/negative assertions without sacrificing end-to-end transfer coverage.
- Material uncovered regions have a documented disposition.
- Coverage changes are measured honestly: Phase 1 was 75.7%; the Phase 2
  kickoff was 76.7%; completed Phase 2 is 79.5%, with the production line
  denominator unchanged.
  The earlier roughly-85% forecast was not supported by a line-by-line estimate
  and is withdrawn; behavioral exit criteria govern completion.

## Validation

- Full Pester suite green after each phase, with the recorded process exit code.
- Phase 2's unfiltered coverage rerun and current metrics are recorded above.
- Before Phase 4 sign-off, complete the full supported-platform test runs and
  update residual-gap dispositions; do not infer platform coverage from the
  Windows run.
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
  Phase 3 is complete; Phase 4 remains open for full supported-platform runs
  and final residual-gap disposition.
