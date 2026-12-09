# Contributing

KlipAround is a PowerShell module. Start with the [README](README.md),
[architecture](docs/architecture.md), and [decision index](docs/decisions/README.md).
Use the [protocol reference](docs/protocol-v2.md) for wire behavior.
For planned changes, see the [implementation plan format and template](docs/implementation-plans/README.md).
Active plans are authoritative; snapshots and archived plans are historical
context, not current instructions. AI assistants should also read
[AGENTS.md](AGENTS.md).

## Development setup

Use Windows PowerShell 5.1 or PowerShell 7 on Windows, or PowerShell 7 on Linux.
Keep runtime changes compatible with Windows PowerShell 5.1.

The [CI workflow](.github/workflows/ci.yml) is the authoritative dependency and
validation configuration:

| Tool | Purpose |
| --- | --- |
| Pester 6.2.0 | Module and package tests. |
| PSScriptAnalyzer 1.25.0 | Static analysis in PowerShell 7. |
| Microsoft.PowerShell.PSResourceGet 1.1.0 or later | Package creation in PowerShell 7. |
| Git | Repository provenance in package metadata. |
| Linux `xclip` and X11 or XWayland | Actual Linux clipboard use, not the simulated transfer suite. |

Install missing test/build dependencies using the commands and versions in CI.
Windows PowerShell and PowerShell 7 can have different module search paths:
inspect `$env:PSModulePath` if a dependency installed for one is unavailable
in the other. Do not change system execution policy just to run tests.

From the repository root, import the source and validate the manifest:

```powershell
Test-ModuleManifest -Path .\KlipAround.psd1 -ErrorAction Stop
Import-Module .\KlipAround.psd1 -Force
```

Import registers commands; it does not start a transfer.

## Run the existing checks

Run this in a fresh process for each target PowerShell runtime:

```powershell
Import-Module Pester -RequiredVersion 6.2.0 -ErrorAction Stop
$config = New-PesterConfiguration
$config.Run.Path = '.\Tests\KlipAround.Tests.ps1'
$config.Run.Exit = $true
Invoke-Pester -Configuration $config
```

`Run.Exit` exits that PowerShell process and gives CI a nonzero exit code for
failures. To inspect results interactively instead, leave `Run.Exit` false,
set `Run.PassThru` to true, and inspect `FailedCount` and `SkippedCount`.
Do not treat skipped tests as passed evidence.

### Detailed code coverage

From a source checkout, run the [coverage runner](Build/Invoke-KlipAroundTests.ps1)
in a fresh process with Pester 6.2.0 installed:

```powershell
pwsh -NoProfile -File .\Build\Invoke-KlipAroundTests.ps1
# Windows PowerShell 5.1:
powershell.exe -NoProfile -File .\Build\Invoke-KlipAroundTests.ps1
```

The runner uses detailed console output (including missed commands) and full
failure stack traces. It runs the module suite, including the transfer matrix,
and measures only the module entry point and public/private source scripts;
build tooling and tests are not included in the coverage denominator.
Packaging tests remain a separate check below.

Reports are written to the ignored `TestResults` directory:

| Report | Contents |
| --- | --- |
| `coverage.xml` | JaCoCo line/instruction coverage by file and method. |
| `test-results.xml` | NUnit3 test outcomes, including failures and skips. |
| `missed-commands.csv` | Uncovered commands with file, function, line, and column locations. |

Use `-OutputDirectory` to preserve separate runs; otherwise these reports are
replaced. `-TagFilter`, `-ExcludeTagFilter`, and `-FullNameFilter` support focused
runs, for example:

```powershell
.\Build\Invoke-KlipAroundTests.ps1 -FullNameFilter '*authenticated*' -OutputDirectory .\TestResults\auth
```

Filtered runs are partial evidence, not full-suite coverage. The runner throws
on test/discovery failures, no runnable tests, or absent coverage data; with
`-File`, this gives a nonzero process exit code. Pester's displayed coverage
target (75% by default) is informational, not an enforced threshold.

For the compression workstream's simulated 1.0.4 interoperability checks,
place the independently verified release package at
`artifacts/KlipAround.1.0.4.nupkg`; that directory is ignored by Git. Run in a
fresh process on each relevant runtime:

```powershell
$env:KLIPAROUND_TEST_REAL_CLIPBOARD = '0'
.\Build\Invoke-KlipAroundTests.ps1 -RequireLegacyCompatibility `
    -FullNameFilter '*Multi-file transfer*' -OutputDirectory .\TestResults\legacy-compat
```

The switch requires the package and all four simulated old/new sender and
receiver cases, with and without authentication, to pass. It fails if the
package hash differs or a filter excludes a required case. Without the switch,
missing-package cases are reported as skipped, not passed. This focused run
does not replace the full suite or establish native clipboard compatibility.

Coverage is limited to the instrumented runspace: transfer-matrix child
runspaces and benchmark jobs are not measured. Import-time initialization may
also appear uncovered. Pester reports command coverage in the console, which
can differ from the XML's line percentage; no branch-coverage claim is implied.
The runner does not enable native clipboard tests; their opt-in requirements
below still apply.

The runner's own configuration and failure-handling tests are separate from
the packaged module suite:

```powershell
Invoke-Pester -Path .\Build\Invoke-KlipAroundTests.Tests.ps1 -CI
```

In PowerShell 7, also run the CI analysis and packaging checks:

```powershell
$ErrorActionPreference = 'Stop'
Import-Module PSScriptAnalyzer -RequiredVersion 1.25.0
$errors = @(Invoke-ScriptAnalyzer -Path . -Recurse -Settings .\PSScriptAnalyzerSettings.psd1 -Severity Error -ErrorAction Stop)
if ($errors.Count -gt 0) {
    $errors | Format-List
    throw "PSScriptAnalyzer found $($errors.Count) error(s)."
}
Import-Module Pester -RequiredVersion 6.2.0
$config = New-PesterConfiguration
$config.Run.Path = '.\Build\New-KlipAroundPackage.Tests.ps1'
$config.Run.Exit = $true
Invoke-Pester -Configuration $config
```

Package tests build under Pester's test directory; they do not publish.
CI gates analyzer errors, not every warning; the gate is defined by the
[settings file](PSScriptAnalyzerSettings.psd1) and `-Severity Error`. Do not suppress new warnings
without understanding them or fix unrelated baseline warnings as incidental work.

### Simulated versus native testing

Most transfer cases use a shared in-memory test transport across isolated
PowerShell instances. They cover boundary sizes, checksum modes, input styles,
replacement, and dropped acknowledgments without using the desktop clipboard.
The Windows listener test starts a real listener but is not a real transfer.

The Linux native probe and transfer case are opt-in, overwrite clipboard
contents, and do not restore them. Obtain explicit operator approval before
running them; setting `KLIPAROUND_TEST_REAL_CLIPBOARD=1` is only a test gate,
not proof of consent or isolation.

Run these tests only in a disposable Linux environment using a private test
X11-compatible display (for example, Xvfb). Confirm that the display is not
the host desktop display and that no host X11 socket, clipboard, or clipboard-
enabled remote desktop is forwarded to it. Do not run them on a normal
workstation display or a shared CI runner. Destroy the disposable environment
afterward; do not rely on clipboard restoration. These tests do not certify
Windows native clipboard or RDP behavior.

```powershell
$hadClipboardOptIn = Test-Path Env:\KLIPAROUND_TEST_REAL_CLIPBOARD
$previousClipboardOptIn = $env:KLIPAROUND_TEST_REAL_CLIPBOARD
try {
    $env:KLIPAROUND_TEST_REAL_CLIPBOARD = '1'
    Invoke-Pester -Path .\Tests\KlipAround.Tests.ps1
}
finally {
    if ($hadClipboardOptIn) {
        $env:KLIPAROUND_TEST_REAL_CLIPBOARD = $previousClipboardOptIn
    }
    else {
        Remove-Item Env:\KLIPAROUND_TEST_REAL_CLIPBOARD
    }
}
```

See the [compatibility record](docs/compatibility.md) for evidence and
outstanding gaps.

## Change expectations

* Follow the existing public/private script organization and naming.
* Write the module and its dependent scripts in PowerShell. Project
  meta-tools, such as the Python planning tools in `Build/plan_tools`, may use
  another suitable language.
* Add focused regression cases to the existing test suite for changed behavior.
  Run the smallest relevant checks first, then the release matrix as appropriate.
* Keep source/received paths literal where intended; preserve filename validation,
  explicit overwrite policy, and partial-file cleanup.
* Keep platform adapters separate from protocol logic. Do not replace unavailable
  native clipboard access with a process-local fallback.
* Update comment-based command help and [about help](en-US/about_KlipAround.help.txt)
  when the public interface changes. Update the [README](README.md) and
  [release notes](RELEASE-NOTES.md) for user-visible changes.
* For wire changes, update the [protocol reference](docs/protocol-v2.md) and
  assess compatibility on both endpoints. For architectural changes, add or
  supersede an [ADR](docs/decisions/README.md) and update the
  [arc42 and its embedded C4 views](docs/architecture.md).
* Record actual runtime, test counts, skips, and limitations; do not upgrade a
  support claim based on simulated tests alone.

Documentation-only changes need link, anchor, and diagram checks rather than a
full module test run unless they change executable examples or validation tooling.
Review examples against command help; examples that publish or alter clipboard
contents must be clearly marked.

## Integrating changes with uncommitted work

Review the actual incoming PR and its base before integrating it. Before and
after the integration, compare the tracked staged and unstaged changes and
account for untracked paths and their contents. Avoid exposing sensitive
contents in records or output. Nonoverlapping paths alone do not establish that
local work survived; investigate any unexpected differences or conflicts.

## Before submitting

Use the [pull request template](.github/PULL_REQUEST_TEMPLATE.md). Report
vulnerabilities per the [security policy](SECURITY.md). Describe the problem, focused changes, validation command/results, and any
remaining gap. Exclude credentials, private paths, raw clipboard envelopes,
generated installers, and temporary outputs. Review `git diff --check` and the
staged diff. Publishing is a separate maintainer action governed by the
[release checklist](docs/releasing.md).
