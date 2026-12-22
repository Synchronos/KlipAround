# KlipAround release notes

## 1.0.5-beta (beta prerelease; compression development branch only)

- Added Zstandard negotiation and per-block compression, with raw
  fallback when no codec is selected or a compressed block is not smaller.
  `-NoCompression` requests raw blocks on the sender, receiver, or both
  benchmark endpoints. Benchmark results label the requested mode, not
  observed compression.
- The wire contract and bounded-decoder controls have partial approval for the
  tested runtime matrix: Windows PowerShell 5.1 and PowerShell 7.7 on Windows
  and Linux. PowerShell 7.7.1 was tested on Windows and 7.7.0 on Linux.
  At that decision, PowerShell 7.1–7.6 were best effort. A Linux PowerShell
  7.5.0 container run is evidence for that configuration only.
- The operator subsequently designated PowerShell 7.6 on Linux supported;
  at that time, PowerShell 7.6 on Windows remained best effort. The Linux
  7.6.0 checks included simulated transfers and one private-Xvfb native
  transfer. This support decision does not extend the earlier partial
  production approvals.
- PowerShell 7.5 is also supported on Linux.
  The Linux 7.5.0 validation passed full simulated and private-Xvfb suites,
  including native file transfer, and raw/compressed RDP transfers in both
  directions. That Linux evidence did not establish Windows behavior or
  general RDP support; Windows support is based on the separate 7.5.13 run
  below.
- PowerShell 7.1 is supported on Linux after full simulated/private-Xvfb
  suites and all four Linux-to-Linux RDP transfers passed. At that time it
  remained best effort on Windows. The RDP harness now discovers the actual
  Xorg process rather than depending on version-specific xrdp log wording.
  These checks used Pester 5.7.1, not CI's Pester version; skipped tests are
  not passes.
- PowerShell 7.2 is also supported on Linux after both full suites and all
  four RDP transfers passed with Pester 5.7.1. At that time Windows remained
  best effort; this does not extend production approvals or establish general
  RDP support.
- PowerShell 7.3 is also supported on Linux after both full suites and all
  four RDP transfers passed with Pester 5.7.1. At that time Windows remained
  best effort; the same evidence limits and open production gates apply.
- PowerShell 7.4 is also supported on Linux after both full suites and all
  four RDP transfers passed with CI's Pester 6.2.0. This completes sequential
  validation of the remaining Linux families: 7.1 through 7.7 are supported
  on Linux; at that time, 7.1 through 7.6 remained best effort on Windows.
  Raw-only 7.0 support and the open production gates were unchanged.
- PowerShell 7.6 is now also supported on Windows. PowerShell 7.6.11 passed
  the Sandbox suite (261 passed, 20 skipped), guest-local raw/compressed
  transfers, and four host-to-Sandbox RDP transfers. This does not establish
  general RDP compatibility, extend the partial compression production
  approvals, or complete the remaining distribution and loading checks.
- PowerShell 7.5 is now also supported on Windows. PowerShell 7.5.13 passed
  the Sandbox suite (261 passed, 0 failed, 20 skipped), guest-local
  raw/compressed transfers, and four host-to-Sandbox RDP transfers with
  matching hashes. The skipped tests remain unverified; this does not establish
  general RDP compatibility or complete the distribution and loading checks.
- PowerShell 7.4 is now also supported on Windows. PowerShell 7.4.22 passed
  the Sandbox suite (261 passed, 0 failed, 20 skipped), guest-local
  raw/compressed transfers, and four host-to-Sandbox RDP transfers with
  matching hashes. The same skipped-test, RDP, and distribution limits apply.
- PowerShell 7.3 is now also supported on Windows. PowerShell 7.3.12 passed
  the Sandbox suite (261 passed, 0 failed, 20 skipped), guest-local
  raw/compressed transfers, and four host-to-Sandbox RDP transfers. The suite
  used Pester 5.7.1 rather than CI's version. The operator accepted the
  inferred skips as inapplicable; they are not passing tests. The same RDP
  and distribution limits apply.
- PowerShell 7.2 is now also supported on Windows. PowerShell 7.2.24 passed
  the Sandbox suite (261 passed, 0 failed, 20 skipped), guest-local
  raw/compressed transfers, and four host-to-Sandbox RDP transfers. The suite
  used Pester 5.7.1; the inferred skips and evidence limits match the 7.3 run.
- PowerShell 7.1 is now also supported on Windows. PowerShell 7.1.7 passed
  the Sandbox suite (261 passed, 0 failed, 20 inapplicable skips), guest-local
  raw/compressed transfers, and four RDP transfers with a 7.7.1 host.
  The suite used Pester 5.7.1, not CI's version. Skips are not passes; general
  RDP compatibility and the distribution and production gates remain open.
- PowerShell 7.0 on .NET Core 3.1 supports raw-only transfers. Zstandard
  compression is unavailable there, so KlipAround warns and automatically
  negotiates raw blocks when compression is requested.
- Bundled branch-only codec runtime assets and notices in package and offline
  bootstrap payloads, including the upstream Tasks.Extensions notice,
  consistent with the maintainer's current applicability assessment.
  Simulated tests exercised raw fallback with a verified 1.0.4 peer in both
  directions, with and without authentication.
- Fixed Linux clipboard writes masking an `xclip` failure with a broken-pipe
  error when the X11 display is inaccessible.
- Applied the Linux clipboard timeout while waiting for the `xclip` input
  pipe to close, and stop the stalled child when that timeout expires.
- This beta prerelease is not approved for production as a complete feature.
  The managed decoder API does not expose an enforced total allocation
  budget, and no process-memory cap is claimed. The branch enforces per-block
  and frame limits. Offline distribution validation is accepted for the
  pre-deployment evaluation. Gallery installation is a required
  post-deployment check, and the overall production review remains incomplete.
  Codec loading shares
  the PowerShell process:
  detected conflicts fail explicitly, but the codec is not isolated from
  arbitrary modules or load orders. Start a fresh process or use
  `-NoCompression` after a conflict. The shared-process loading limitation is
  accepted for the tested cases, but arbitrary load orders are not proven.
  Separate native evidence covers one isolated Linux PowerShell 7.5.0
  configuration and one unauthenticated RDP configuration; see the
  [compatibility record](docs/compatibility.md). Neither establishes general
  native clipboard or Remote Desktop compatibility.

## 1.0.4

- Fixed authenticated-mode session nonce binding: sender/receiver nonce captures
  now persist correctly across validation scriptblock scopes, restoring full
  authenticated transfers.
- Fixed auth digest canonicalization failures for payloads containing
  null-valued fields and generic enumerable block collections (e.g. `DATA_BURST`
  blocks).
- Fixed intermittent authenticated signature rejections caused by
  nondeterministic timestamp canonicalization: parsed `[datetime]` values now
  canonicalize to the exact 7-digit `'o'` UTC string form used at signing time,
  eliminating trailing-zero-tick signature drift (~10% of messages previously
  failed verification and relied on retries).
- Added regression tests for null-field, enumerable-payload, and
  trailing-zero-timestamp canonicalization.
- Added authenticated end-to-end transfer coverage: `Authenticated` and
  `DropFinalAckAuth` (retry-under-auth) cases in the transfer matrix, plus a
  mixed-mode rejection test for auth-required senders against unconfigured
  receivers.
- Quick 10MB local benchmark (BlockSize 128KB, Window 16, CRC32C): 9.11s
  unauthenticated vs 10.44s with `-AuthKey` (~15% send-path overhead).
- Release notes metadata links to [RELEASE-NOTES.md for the `1.0.4` Git tag](https://github.com/Synchronos/KlipAround/blob/1.0.4/RELEASE-NOTES.md).

## 1.0.3

- `1.0.3` was manually unlisted from PowerShell Gallery after publication; this
  tag remains the historical source snapshot for that package.
- Hardened protocol validation paths from Phase 1 of the injection remediation
  plan and added stricter ACK/metadata guardrails.
- Message IDs now use monotonic UUIDv7 generation with deterministic rollover
  coverage in tests.
- Optimized UUIDv7 generation throughput by reusing script-scope RNG state,
  reducing lock scope, and tightening formatting allocations.
- Added monotonic-ID-aware protocol fast paths: stale-message watermark checks
  and bounded seen-message tracking in wait handling.
- Simplified duplicate-message handling in protocol waits and bounded
  sender/receiver self-message ID tracking to prevent unbounded growth.
- Optimized sender/receiver hot paths with lower-overhead
  timeout/progress/update loops while preserving wire behavior.
- Reduced protocol wait-loop overhead by centralizing poll backoff jitter
  generation in a lightweight in-process helper.
- Refined protocol wait-loop exception scoping by narrowing parse/read try
  blocks, surfacing listener initialization fallback diagnostics, and rethrowing
  unexpected envelope-processing exceptions.
- Implemented opt-in authenticated mode (`-AuthKey`) with per-message HMAC
  signatures, nonce-bound session context, deterministic mixed-mode rejection
  behavior, and replay-digest filtering in wait handling.
- Hardened authenticated digest stability by canonicalizing payload object
  shapes consistently and normalizing `TimestampUtc` canonicalization so
  signatures remain valid across envelope parse round-trips.
- Final validation after authenticated-mode fixes: full Pester suite **71
  passed, 0 failed, 5 skipped**.
- Decision tracking and roadmap state for auth evolution are captured in ADRs
  [0016](docs/decisions/0016-add-optional-authkey-authentication-mode.md) and
  [0017](docs/decisions/0017-decline-auth-required-by-default-evolution.md);
  implementation/decision updates were pushed in commit `d654356` with release
  tag intentionally deferred.
- Release notes metadata links to [RELEASE-NOTES.md for the `1.0.3` Git tag](https://github.com/Synchronos/KlipAround/blob/1.0.3/RELEASE-NOTES.md).

## 1.0.2

- Receiver FIN-grace waits now use polling-only mode to reduce listener fallback
  noise while preserving protocol behavior.
- Added debug ignore-reason diagnostics for self-published, duplicate, and
  mismatch messages in protocol waits.
- Improved wait-loop timing reliability by using monotonic stopwatch timeouts
  (immune to wall-clock jumps) and UTC timestamp generation.
- Release notes metadata links to [RELEASE-NOTES.md for the `1.0.2` Git tag](https://github.com/Synchronos/KlipAround/blob/1.0.2/RELEASE-NOTES.md).

## 1.0.1

- Documentation metadata references the packaged `README.md`; the project URL
  points to the GitHub repository.
- Release notes metadata links to [RELEASE-NOTES.md for the `1.0.1` Git tag](https://raw.githubusercontent.com/Synchronos/KlipAround/refs/tags/1.0.1/RELEASE-NOTES.md).
- Package metadata uses the SPDX `MIT` license expression and records the Git
  repository, release tag, and source commit. The deprecated license URL and
  owners fields are omitted from the nuspec.
- Included these release notes in the package. Clipboard transfer behavior is
  unchanged from `1.0.0`.

## 1.0.0

- Initial PowerShell Gallery release. Send and receive files over a shared
  clipboard, including through Remote Desktop clipboard redirection. Transfers
  use bounded retries, per-block checksums, and SHA-256 verification before
  accepting a file.
- Supports Windows PowerShell 5.1 and PowerShell 7 on Windows. On Linux,
  PowerShell 7 requires `xclip` and an accessible X11 or XWayland display.
- Includes an offline bootstrap generator that lets you install the module
  without Internet or file-share access.
- The transport probe requires `-NoRestoreClipboard` because it replaces the
  clipboard contents without restoring them.
