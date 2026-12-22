---
status: accepted
---

# Validate supported PowerShell platforms in CI

The later [ADR 0025](0025-support-windows-powershell-7-6.md) supersedes this
record's Windows PowerShell 7.6 support classification; the CI decision below
is unchanged.

## Context and Problem Statement

The module supports Windows PowerShell 5.1 and PowerShell 7 on Windows and
Linux. Platform-specific clipboard and packaging behavior makes a single local
test environment insufficient for routine regression checks.

## Considered Options

* Run a GitHub Actions matrix across the supported PowerShell environments.

## Decision Outcome

Chosen option: "Run a GitHub Actions matrix across the supported PowerShell
environments", because a single local environment is insufficient for routine
platform regression checks. The workflow validates the manifest and runs
Pester on Windows PowerShell 5.1, Windows PowerShell 7, and Linux PowerShell 7.
PowerShell 7 jobs also run packaging tests and check PSScriptAnalyzer errors.

### Consequences

* Good, because supported runtime regressions are checked on pushes and pull
  requests, independently of a developer's local platform.
* Bad, because CI depends on Gallery-hosted test tooling and does not by itself
  prove real clipboard or Remote Desktop behavior. Native Linux clipboard tests
  are opt-in.

### Confirmation

See [ci.yml](../../.github/workflows/ci.yml) and the
[Linux test instructions](../../README.md#offline-bootstrap).

### Subsequent runtime scope update (2026-12-18)

The initial update designated PowerShell 7.7 on Windows and Linux as the
supported PowerShell 7 family and kept Windows PowerShell 5.1 supported on
Windows. Other PowerShell 7 families were best effort at that point. The CI
workflow still uses the PowerShell version installed on each hosted runner
and does not pin PowerShell 7.7. Record the actual runtime version for each
run; CI coverage on another family is best-effort evidence, not proof of
support for that family. See the [compatibility record](../compatibility.md)
and [contributor guidance](../../CONTRIBUTING.md).

The later support decision retains PowerShell 7.0 on .NET Core 3.1 for
raw-only transfers; compression is unavailable there. This exception is not
covered by a pinned CI job. See the [compression plan](../implementation-plans/compression/plan.md)
and [compatibility record](../compatibility.md) for the decision and evidence.

### Subsequent Linux 7.6 support update (2026-12-19 UTC)

The operator designated PowerShell 7.6 on Linux supported; 7.6 on Windows
remains best effort. CI still uses the hosted runner's installed PowerShell
and does not pin a Linux 7.6 job. The isolated Linux 7.6 evidence and its
limits are recorded in the [compatibility record](../compatibility.md).

### Subsequent Linux 7.5 support update (2026-12-19 UTC)

After full simulated, private-Xvfb, and Linux-to-Linux RDP validation, the
operator designated PowerShell 7.5 supported on Linux and best effort on
Windows. CI still uses the hosted runner's installed PowerShell and does not
pin a Linux 7.5 job. See the [compatibility record](../compatibility.md) for
the evidence and its limits. This support update does not extend the
compression feature's partial production approvals.

### Sequential Linux support expansion (2026-12-19 UTC)

The operator authorized full simulated, private-Xvfb, and Linux-to-Linux RDP
testing one runtime at a time, with Linux support conditional on passing all
three tiers. PowerShell 7.1 passed and is now supported on Linux; at the time
it remained best effort on Windows. These checks used Pester 5.7.1 because
CI's Pester version did not initialize on this older runtime. This is not a
pinned CI job or equivalent CI evidence. See the
[compatibility record](../compatibility.md#sequential-linux-validation-2026-12-19-utc)
for exact results, retries, and limits. Distribution/loading validation and
the compression feature's overall production decision remain open.

PowerShell 7.2 subsequently passed all three tiers and is also supported on
Linux, with Windows best effort. It used Pester 5.7.1, not equivalent CI
tooling; the same evidence boundaries and open gates apply.

PowerShell 7.3 subsequently passed all three tiers and is also supported on
Linux, with Windows best effort. It used Pester 5.7.1; the same evidence
boundaries, tooling deviation, and open gates apply.

PowerShell 7.4 subsequently passed all three tiers with CI's Pester 6.2.0 and
is also supported on Linux, with Windows best effort. This completes the
sequential expansion: PowerShell 7.1 through 7.7 are supported on Linux,
while 7.1 through 7.6 were then best effort on Windows. The workflow does not
pin individual runtime-family jobs; the support decision does not close
distribution/loading or overall production gates.

### Subsequent Windows PowerShell 7.5 support update (2026-12-21)

The operator authorized Windows Sandbox testing one runtime at a time.
PowerShell 7.5.13 passed the full suite (261 passed, 0 failed, 20 skipped),
guest-local raw and compressed transfers, and all four host-to-Sandbox RDP
transfers in both directions. The skipped cases remain unverified. PowerShell
7.5 is now supported on Windows; at that time 7.1 through 7.4 remained best
effort there.
The RDP checks do not establish general RDP compatibility, and the update does
not close distribution/loading or production gates. CI does not pin a Windows
7.5 job. See the [compatibility record](../compatibility.md#sequential-windows-validation-2026-12-21)
for the exact evidence and limits.

### Subsequent Windows PowerShell 7.4 support update (2026-12-21)

PowerShell 7.4.22 passed the Sandbox suite (261 passed, 0 failed, 20 skipped),
both guest-local raw/compressed transfers, and four host-to-Sandbox RDP
transfers. PowerShell 7.4 is now supported on Windows; at that time 7.1 through
7.3 remained best effort. Skips remain unverified, CI does not pin Windows
7.4, and the distribution/loading and production gates remain open. See the
[compatibility record](../compatibility.md#sequential-windows-validation-2026-12-21).

### Subsequent Windows PowerShell 7.3 support update (2026-12-22)

PowerShell 7.3.12 passed the Sandbox suite (261 passed, 0 failed, 20 skipped),
both guest-local transfers, and four host-to-Sandbox RDP transfers. PowerShell
7.3 is supported on Windows; at that time 7.1 and 7.2 remained best effort.
The suite used Pester 5.7.1 rather than CI's version. The operator accepted the
inferred
skip breakdown as inapplicable to this environment; those skips do not count
against the validation requirement and are not passing tests. CI does not pin
Windows 7.3, and distribution/loading and production gates remain open.
See the [compatibility record](../compatibility.md#sequential-windows-validation-2026-12-21).

### Subsequent Windows PowerShell 7.2 support update (2026-12-22)

PowerShell 7.2.24 passed the Sandbox suite (261 passed, 0 failed, 20 skipped),
both guest-local transfers, and four host-to-Sandbox RDP transfers. PowerShell
7.2 is supported on Windows; at that time 7.1 remained best effort. The suite
used Pester 5.7.1 rather than CI's version. The inferred skips are
inapplicable to the tested configuration and do not count against validation;
they are not passing tests. CI does not pin Windows 7.2, and
distribution/loading and production gates remain open. See the
[compatibility record](../compatibility.md#sequential-windows-validation-2026-12-21).

### Subsequent Windows PowerShell 7.1 support update (2026-12-22)

PowerShell 7.1.7 passed the Sandbox suite (261 passed, 0 failed, 20 skipped),
both guest-local transfers, and four RDP transfers with a 7.7.1 host. PowerShell
7.1 is supported on Windows. The detailed suite report identifies 18 Linux-only
and two inapplicable dependency-conflict skips; these are not passing tests.
The suite used Pester 5.7.1, not CI's version. CI does not pin Windows 7.1,
and distribution/loading and production gates remain open. See the
[compatibility record](../compatibility.md#sequential-windows-validation-2026-12-21).
