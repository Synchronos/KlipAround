# Contributing

KlipAround is a PowerShell module. Start with the [README](README.md),
[architecture](docs/architecture.md), and [decision index](docs/decisions/README.md).
Use the [protocol reference](docs/protocol-v2.md) for wire behavior.
For planned changes, see the [implementation plan format and template](docs/implementation-plans/README.md).
Active plans are authoritative; snapshots and archived plans are historical
context, not current instructions. AI assistants should also read
[AGENTS.md](AGENTS.md).

## Development setup

Use Windows PowerShell 5.1 on Windows, or PowerShell 7.1 through 7.7 on
Windows or Linux. PowerShell 7.0 on .NET Core 3.1 supports raw-only transfers;
KlipAround warns and automatically negotiates raw blocks because Zstandard
compression is unavailable there. Other PowerShell 7 versions are best effort
and are not part of the compatibility guarantee. Keep runtime changes
compatible with Windows PowerShell 5.1.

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
Recorded PowerShell 7 tests include 7.6.11 and 7.7.1 on Windows and 7.6.0
and 7.7.0 on Linux.
The CI workflow uses the PowerShell version installed on each hosted runner;
record the actual version with test results. Windows PowerShell and PowerShell
7 can have different module search paths:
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
New-Item -ItemType Directory -Path '.\TestResults\module' -Force | Out-Null
$config.TestResult.Enabled = $true
$config.TestResult.OutputFormat = 'NUnit3'
$config.TestResult.OutputPath = '.\TestResults\module\test-results.xml'
Invoke-Pester -Configuration $config
```

`Run.Exit` exits that PowerShell process and gives CI a nonzero exit code for
failures. To inspect results interactively instead, leave `Run.Exit` false,
set `Run.PassThru` to true, and inspect `FailedCount` and `SkippedCount`.
The report is replaced on each run. Pester cannot write it if execution stops
before reporting; a missing report is not evidence that tests passed.
Do not treat skipped tests as passed evidence. CI uploads separate module and
packaging reports for each matrix job, including when a test step fails.
Reports can contain sensitive failure details; handle them accordingly.

### Detailed code coverage

Coverage is off by default. From a source checkout, add `-CodeCoverage` to the
[host test runner](Build/Invoke-KlipAroundTests.ps1) in a fresh process with
Pester 6.2.0 installed:

```powershell
pwsh -NoProfile -File .\Build\Invoke-KlipAroundTests.ps1 -CodeCoverage
# Windows PowerShell 5.1:
powershell.exe -NoProfile -File .\Build\Invoke-KlipAroundTests.ps1 -CodeCoverage
```

For PowerShell 7.0–7.3, use the approved Pester 5.7.1 fallback and pass
`-PesterVersion 5.7.1`. Install that exact version in the process's module
search path. Pester 5.7.1 produces the same report types, but its JaCoCo
report can use absolute source paths rather than repository-relative paths;
handle reports as sensitive. Record the fallback as a tooling deviation.

The runner uses detailed console output and full failure stack traces. It runs
the module suite, including the transfer matrix. When requested, coverage
measures only the module entry point and public/private source scripts;
build tooling and tests are not included in the coverage denominator.
Packaging tests remain a separate check below.

Reports are written to the ignored `TestResults` directory. Coverage reports
are available only when requested and Pester produces coverage data:

| Report | Contents |
| --- | --- |
| `coverage.xml` | JaCoCo line/instruction coverage by file and method. |
| `test-results.xml` | NUnit3 test outcomes, including failures and skips. |
| `missed-commands.csv` | Uncovered commands with file, function, line, and column locations. |

Use `-OutputDirectory` to preserve separate runs. Pester can replace reports in
the same directory, and older coverage files may remain if a later run does not
produce them. `-TagFilter`, `-ExcludeTagFilter`, and `-FullNameFilter` support
focused runs, for example:

```powershell
.\Build\Invoke-KlipAroundTests.ps1 -FullNameFilter '*authenticated*' -OutputDirectory .\TestResults\auth
```

Filtered runs are partial evidence, not full-suite coverage. The runner throws
on test/discovery failures or no runnable tests; with `-File`, this gives a
nonzero process exit code. A missing coverage report is not evidence of
coverage. Pester's displayed coverage target (75% by default) is informational,
not an enforced threshold.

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
New-Item -ItemType Directory -Path '.\TestResults\packaging' -Force | Out-Null
$config.TestResult.Enabled = $true
$config.TestResult.OutputFormat = 'NUnit3'
$config.TestResult.OutputPath = '.\TestResults\packaging\test-results.xml'
Invoke-Pester -Configuration $config
```

Package tests build under Pester's test directory; they do not publish.
CI gates analyzer errors, not every warning; the gate is defined by the
[settings file](PSScriptAnalyzerSettings.psd1) and `-Severity Error`. Do not
suppress new warnings without understanding them or fix unrelated baseline
warnings as incidental work.

### Markdown lint

When `markdownlint-cli2` is available, lint the documents you change, for
example:

```powershell
npx --no-install markdownlint-cli2 README.md
```

The repository configuration keeps the 80-column prose limit but exempts
tables and fenced code blocks.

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

#### Windows Sandbox tests

The [Windows Sandbox runner](Build/Invoke-WindowsSandboxTests.ps1) runs the
module suite with networking and host clipboard redirection disabled. It
copies the required project files and test dependencies into a new run
directory, maps inputs read-only, and maps a separate output directory for
results. Microsoft documents that
[Windows Sandbox cannot run multiple instances simultaneously](https://learn.microsoft.com/en-us/windows/security/application-security/application-isolation/windows-sandbox/).
Sandbox-to-Sandbox transfers therefore require separate hosts or a different
virtualization setup.

Provide a verified portable PowerShell distribution and the Pester directory
for the approved runtime matrix: Pester 5.7.1 for PowerShell 7.0–7.3, and
Pester 6.2.0 for Windows PowerShell 5.1 and PowerShell 7.4–7.7. The runner
selects the expected version from `-ExpectedVersion`, checks the supplied
manifest before staging, and checks the loaded version in the guest. To use a
different version or test a runtime outside that matrix,
specify `-PesterVersion` and `-PesterOverrideReason`; the reason is retained
in the input manifest, so do not include sensitive information.
Omit `-RuntimeDirectory` to use the Sandbox's Windows
PowerShell, and provide its exact version with `-ExpectedVersion`. To run native
synthetic transfers between two guest processes, obtain explicit approval and add
`-NativeClipboard -ApproveClipboardUse`. These tests overwrite the Sandbox
clipboard and do not restore it.

```powershell
.\Build\Invoke-WindowsSandboxTests.ps1 `
    -RuntimeDirectory C:\path\to\portable-powershell `
    -ExpectedVersion '7.7.1' `
    -PesterDirectory C:\path\to\Pester\6.2.0
```

Add `-DisableVGpu` only when software rendering is needed. The suite writes
`test-results.xml` with individual NUnit3 outcomes and `result.json` with counts
and hashes in the run's output directory; a skipped case is not a pass. If
Pester cannot produce its report, the run fails. If native transfers fail after
the suite, the result retains the suite counts and records limited failure
details without copying arbitrary exception messages. The Sandbox remains open
after the run. Staged inputs and results
persist on the host until removed; handle them as potentially sensitive test data.
The run directory defaults to the checkout's `TestResults` directory. Pass an
existing directory with `-OutputDirectory` to use another location.
`-PrepareOnly` creates the configuration without starting a Sandbox.
Add `-CodeCoverage` to a suite run to preserve `coverage.xml` and
`missed-commands.csv` in the same output directory when generated. RDP-only
runs do not run the suite and cannot request coverage.

Sandbox and Linux container report directories use
`<UTC timestamp>-<platform>-<mode>-ps<PowerShell version>-<run ID>`. The UTC
timestamp uses `yyyyMMddTHHmmssZ`, and the run ID is a 32-character GUID.
For example, `20261224T052109Z-windows-sandbox-suite-ps7.7.1-<run ID>`.
Modes are `suite`, `native`, and, for Sandbox, `rdp`. The Sandbox name uses
the requested version, which the guest checks; the Linux container name uses
the version read from the container. A name alone is not evidence that a test
passed. The Sandbox cleanup runner also accepts its earlier directory names.

After a run completes, use the cleanup runner to close its Sandbox, remove the
staged inputs and configuration, and preserve the output reports. It accepts
either the run directory or the `output` directory printed by the suite
runner. It rejects incomplete runs and paths outside this repository's
`TestResults` directory. Use `-WhatIf` to preview cleanup.

```powershell
.\Build\Invoke-WindowsSandboxCleanup.ps1 `
    -RunDirectory 'C:\path\to\TestResults\<run-directory>\output'
```

Before launching, an administrator must provision the machine-wide lock
directory. From the same Windows account that runs the agent, first identify
the account in the agent's command process with `whoami`. In an elevated
PowerShell process, preview and then run the
[setup script](Build/Initialize-WindowsSandboxLockDirectory.ps1):

```powershell
.\Build\Initialize-WindowsSandboxLockDirectory.ps1 -WhatIf
.\Build\Initialize-WindowsSandboxLockDirectory.ps1
```

Confirm that the account shown matches the agent. If elevation uses a
different account, supply the agent's account name or SID with `-AgentAccount`
on both commands. The script grants that account modify access only to the
lock directory; it does not elevate the account or change group memberships.
The Administrators group owns the directories, and Administrators and SYSTEM
receive full control. The script refuses to alter an existing KlipAround
application-data directory; inspect it and provision manually if needed. If
setup is interrupted, inspect the directories before retrying. The runner
fails if the lock directory is absent.

The lock contains the run directory, test mode, expected runtime, runner PID
and process start time, and creation time; treat it as sensitive.

The runner atomically acquires the machine-wide lock until cleanup completes,
regardless of the chosen output directory. A PID alone does not prove that a
process still owns the lock. Do not remove a stale or indeterminate lock until
the run and all Sandbox processes have been inspected. The lock coordinates
only runners using this mechanism, not older runners or manually launched
Sandboxes; continue coordinating with other users. The cleanup runner also
recognizes the earlier output-directory lock. Clean each run before starting
another.
For an abandoned run without a result file, pass `-AllowIncomplete` only after
you have verified that the run has stopped. Use `-ResultsDirectory` when the
test runner used a non-default output directory.

For a separate host-to-Sandbox RDP run, obtain explicit approval to overwrite
the host clipboard, pause competing clipboard activity, and use synthetic data.
Clean the prior Sandbox run, then run the same command with
`-RdpClipboard -ApproveHostClipboardUse`. This mode enables host clipboard
redirection, checks the clipboard in both directions, and runs raw and
compressed transfers in both directions. It does not run the module suite.
The host clipboard is overwritten and is not restored. Clean the RDP Sandbox
run afterward. RDP and guest-local native tests require separate runs.

#### Reusable WSLC test image

On Windows with the Windows Subsystem for Linux Container CLI (`wslc`), the
following builds the [container recipe](Build/LinuxTest.Containerfile)
as a reusable Linux image with PowerShell, Pester, Xvfb, `xclip`, xrdp, and
FreeRDP. Building
downloads the base image and packages. Run it from the repository root:

```powershell
wslc build --file .\Build\LinuxTest.Containerfile --tag kliparound-linux-test:local .
```

The base image is pinned by digest and the Pester version follows CI. System
packages come from the configured Ubuntu repositories and can change, so a
rebuild is not guaranteed to be byte-identical. The image persists locally
until removed. It contains the module, codec assets, and RDP endpoint fixture
from the build checkout, but not the full checkout or test results. Rebuild
after changing those inputs; keep the image local. The recipe-specific ignore
file limits the build context to those inputs.
For runtime-matrix checks, pass a digest-pinned PowerShell image with
`--build-arg POWERSHELL_IMAGE=<image@sha256:digest>`. For a PowerShell release
without a container image, the recipe can use its official Linux x64 archive
by passing both `POWERSHELL_ARCHIVE_URL` and `POWERSHELL_ARCHIVE_SHA256`; the
build verifies the archive hash before replacing the image runtime. Record
the exact image digest, archive URL/hash, and resulting `$PSVersionTable`
with test evidence.
Pester defaults to the CI version, 6.2.0. If that version cannot initialize
on an older runtime, use `--build-arg PESTER_VERSION=5.7.1` and record the
deviation; such results are not equivalent to CI validation. Support decisions
must cite actual results and skips, not infer CI compatibility. The unified
recipe has been validated for PowerShell 7.1 through 7.7; package availability
for other runtime and Ubuntu combinations has not been verified.

Check that the cached tools start without pulling an image or using a network:

```powershell
wslc run --rm --pull never --network none --entrypoint pwsh kliparound-linux-test:local -NoLogo -NoProfile -Command 'Import-Module Pester -RequiredVersion 6.2.0 -ErrorAction Stop; Get-Command Xvfb,xclip -ErrorAction Stop'
```

For each native run, create a separate disposable container from this image
with networking disabled, copy the current checkout into it rather than
mounting the host workspace, and start a private Xvfb display with TCP
listening disabled. Before enabling the native tests, inspect the container's
mounts, display settings and X11 sockets: confirm they cannot reach the host
display, WSLg clipboard, or a clipboard-enabled remote desktop. A container
or the `--network none` option alone does not prove clipboard isolation.
Obtain explicit approval for each native test activity as described above.

The [WSLC test runner](Build/Invoke-LinuxContainerTests.ps1) automates this
setup for the full module suite. It uses a fresh network-disabled container,
copies the current module and test inputs, checks for mounts and common host
display-sharing paths, and removes the container afterward. Run the simulated
suite first:

```powershell
pwsh -NoProfile -File .\Build\Invoke-LinuxContainerTests.ps1 -Image kliparound-linux-pwsh76:local
```

For the native suite, obtain explicit operator approval for clipboard probes
and real synthetic file transfers before supplying both switches:

```powershell
pwsh -NoProfile -File .\Build\Invoke-LinuxContainerTests.ps1 -Image kliparound-linux-pwsh76:local -NativeClipboard -ApproveClipboardUse
```

The approval switch records the operator's decision; it is not a substitute
for obtaining approval. The runner does not use an RDP display. It does not
copy the optional legacy package unless `-LegacyPackagePath` is supplied.
The runner copies it into the container's artifacts directory and renames it
to `KlipAround.1.0.4.nupkg` if necessary; the tests verify its SHA-256.
Check the reported skips. Use `-PesterVersion` if the image was built with a
different Pester version. Before removing the container, the runner copies its
NUnit3 `test-results.xml` into a unique directory under `TestResults`, including
after a test failure. Use `-OutputDirectory` to choose another parent directory.
Add `-CodeCoverage` to preserve `coverage.xml` and `missed-commands.csv` in
that directory when generated, including after test failures.
The runner fails if no test passed; review individual skipped cases against the
applicable evaluation criteria before treating the run as complete.
The runner reports an error if the report cannot be retrieved or is not an
NUnit3 test run; failures before Pester writes a report cannot produce one.
If retrieval or validation fails, the runner retains the container for
inspection and manual cleanup. If cleanup reports a failure, remove only the
named disposable container after inspecting it.

Run the probe and transfer cases using that private display, record actual
pass/fail/skip counts and exit codes, and discard the test container afterward.
The image remains available for later runs; do not remove other containers,
images, or volumes. Never retain clipboard envelopes or test files containing
sensitive data in reports. This setup tests Linux, not the Windows clipboard
adapter or RDP.

#### Dual-role RDP test image

The same [Linux test recipe](Build/LinuxTest.Containerfile) includes xrdp,
xorgxrdp, FreeRDP, and X authentication tools. For example, build a separate
PowerShell 7.6 image from the repository root using the
[recorded runtime inputs](docs/implementation-plans/compression/plan.md#linux-powershell-runtime-matrix-2026-12-18):

```powershell
wslc build --file .\Build\LinuxTest.Containerfile --build-arg POWERSHELL_ARCHIVE_URL=https://github.com/PowerShell/PowerShell/releases/download/v7.6.0/powershell-7.6.0-linux-x64.tar.gz --build-arg POWERSHELL_ARCHIVE_SHA256=04517472cf57d7f9cbd93897da9bed467c73ca6063c29d7655ebc20aa1d6023f --tag kliparound-linux-pwsh76:local .
```

The same image can be instantiated separately for the server and client.
No RDP services or clipboard tests start automatically. The image removes
the xrdp TLS certificate, private key, and legacy RSA key generated during
package installation; generate new keys inside each disposable server
container before starting xrdp. The `kliptest` account has no configured
password. Do not bake credentials into the image or put them in command
lines or logs. Validate the server certificate rather than disabling
certificate checks.

The image alone does not provide isolated networking, session authentication,
clipboard redirection, or automated transfers. Verify isolation before use
and obtain explicit approval before real clipboard probes or transfers.
Do not run the opt-in Linux native tests on an RDP-connected display.
The [compression plan](docs/implementation-plans/compression/plan.md)
records the image setup checks and their limits.

The [Linux RDP runner](Build/Invoke-LinuxRdpTests.ps1) creates two disposable
containers on a private internal network and runs synthetic raw and compressed
transfers in both directions. Rebuild the image when the module or fixture
changes. Obtain explicit operator approval for clipboard use and real
transfers before running:

```powershell
pwsh -NoProfile -File .\Build\Invoke-LinuxRdpTests.ps1 -Image kliparound-linux-pwsh76:local -ApproveClipboardUse
```

The switch records the operator's approval; it does not replace obtaining it.
The runner checks for unexpected network peers and host mounts, creates fresh
keys and a temporary password, pins the server certificate, discovers the
actual Xorg display without relying on xrdp log wording, and removes its
containers and network afterward. It does not expose a host clipboard or
published RDP port. Run only where other users cannot attach to the test
network or access the containers during the run; point-in-time checks alone
cannot guarantee that isolation. A cleanup error names the remaining test
resources; inspect and remove only those resources. This is Linux-to-Linux
evidence, not a Windows clipboard or general RDP compatibility test.

#### Windows-to-container RDP transfer test

This is separate from the Linux opt-in tests above: **do not run those tests
on the RDP-connected display**. Obtain explicit operator approval to use the
Windows host clipboard for the real transfer. It will be overwritten and not
restored. Pause competing clipboard activity and use only synthetic test data.
This procedure covers one Windows RDP client and one Linux xrdp server; it
does not establish general RDP compatibility.

Build the [Linux test image](Build/LinuxTest.Containerfile) as described
above. It is for local testing only; do not publish or share it. Repository
package versions may change between builds.

From the repository root, create a new container. Do not reuse an existing
container with this name. Stop if a command fails or the port is occupied:

```powershell
wslc create --name kliparound-rdp-test --pull never --publish 127.0.0.1:33989:3389 --entrypoint sleep kliparound-linux-test:local 3600
wslc inspect --type container kliparound-rdp-test
```

Before starting services, verify the inspection shows no host mounts and
publishes port 3389 only on host loopback port 33989. A loopback publication
alone does not protect the container from other containers on its bridge
network: ensure no untrusted peers can reach it. If these conditions cannot
be verified, stop; do not start the RDP server.

```powershell
wslc start kliparound-rdp-test
wslc exec kliparound-rdp-test sh -c 'set -e; openssl req -x509 -newkey rsa:2048 -nodes -keyout /etc/xrdp/key.pem -out /etc/xrdp/cert.pem -days 1 -subj /CN=localhost; chown root:ssl-cert /etc/xrdp/key.pem; chmod 640 /etc/xrdp/key.pem; xrdp-keygen xrdp auto; openssl x509 -in /etc/xrdp/cert.pem -noout -fingerprint -sha256; mkdir -p /run/xrdp /work/rdpflow/out; chown -R kliptest:kliptest /work/rdpflow; /usr/sbin/xrdp-sesman; /usr/sbin/xrdp'
Test-NetConnection -ComputerName 127.0.0.1 -Port 33989
```

Confirm `TcpTestSucceeded` is true. Set a temporary password interactively
using `wslc exec -it kliparound-rdp-test passwd kliptest`; do not place it in
commands, files, logs, or messages. Open Remote Desktop Connection to
`127.0.0.1:33989`, enable clipboard under Local Resources, and sign in as
`kliptest` with Xorg. The temporary server presents an untrusted
certificate; compare its SHA-256 fingerprint with the one printed above
before accepting it. Stop if the client cannot show a matching fingerprint.
The display number may differ between sessions.

Copy only the current module inputs and the test endpoint into the container.
Create a new, empty host test directory and synthetic fixture:

```powershell
foreach ($item in @('KlipAround.psd1', 'KlipAround.psm1', 'Public', 'Private', 'lib', 'Build\RdpClipboardEndpoint.ps1')) {
    wslc cp (Join-Path (Get-Location).Path $item) 'kliparound-rdp-test:/work/'
    if ($LASTEXITCODE -ne 0) { throw "Copy failed: $item" }
}
$testDir = Join-Path ([IO.Path]::GetTempPath()) ('kliparound-rdp-' + [guid]::NewGuid().ToString())
New-Item -ItemType Directory -Path $testDir -ErrorAction Stop | Out-Null
$fixture = Join-Path $testDir 'source.bin'
[IO.File]::WriteAllText($fixture, ('KlipAround RDP transfer test data. ' * 600))
wslc cp $fixture 'kliparound-rdp-test:/work/rdpflow/'
if ($LASTEXITCODE -ne 0) { throw 'Copying the fixture failed.' }
```

In the RDP session's xterm, verify that `DISPLAY` identifies that session's
Xorg display and that its X authority file is accessible. If `XAUTHORITY` is
unset, X clients normally use `$HOME/.Xauthority`; check that file instead.
Use the RDP session's own display, not a separate Xvfb display. Check
redirection in both directions with disposable text before starting the
endpoints:

1. In Windows PowerShell, run `Set-Clipboard 'KlipAround-Windows-check'`.
   In the RDP xterm, run `xclip -selection clipboard -o` and check for the
   same text.
2. In the RDP xterm, run
   `printf %s KlipAround-Linux-check | xclip -selection clipboard`. In
   Windows PowerShell, run `Get-Clipboard -Raw` and check for the same text.

Do not copy or log clipboard envelopes. If either direction fails, stop
rather than substituting a simulated clipboard.

The [endpoint fixture](Build/RdpClipboardEndpoint.ps1) records only block
encoding names in its marker file. For a Windows-to-Linux compressed run,
first start the receiver in the RDP xterm:

```sh
mkdir -p /work/rdpflow/out/win-zstd
pwsh -NoLogo -NoProfile -File /work/RdpClipboardEndpoint.ps1 -Role receiver -Manifest /work/KlipAround.psd1 -SessionId rdp-win-zstd -Path /work/rdpflow/out/win-zstd -Marker /work/rdpflow/unused.txt -Mode compressed
```

Promptly start the sender in Windows PowerShell 7 from the repository root;
the waiting receiver can time out:

```powershell
pwsh -NoLogo -NoProfile -File .\Build\RdpClipboardEndpoint.ps1 -Role sender -Manifest (Resolve-Path .\KlipAround.psd1).Path -SessionId rdp-win-zstd -Path $fixture -Marker (Join-Path $testDir 'win-zstd.txt') -Mode compressed
```

Wait for both endpoints and check their exit codes immediately: use
`$LASTEXITCODE` in Windows PowerShell and `echo $?` in the RDP xterm.
Both must be zero. Compare
`Get-FileHash -Algorithm SHA256 $fixture` with
`wslc exec --user kliptest kliparound-rdp-test sha256sum /work/rdpflow/out/win-zstd/source.bin`.
The sender's marker must contain `zstd` for an observed compressed block;
successful transfer alone does not prove compression was used.

For a Linux-to-Windows compressed run, prepare an empty Windows destination
and start its receiver:

```powershell
$destination = Join-Path $testDir 'linux-zstd'
New-Item -ItemType Directory -Path $destination -ErrorAction Stop | Out-Null
pwsh -NoLogo -NoProfile -File .\Build\RdpClipboardEndpoint.ps1 -Role receiver -Manifest (Resolve-Path .\KlipAround.psd1).Path -SessionId rdp-linux-zstd -Path $destination -Marker (Join-Path $testDir 'unused.txt') -Mode compressed
```

Promptly start the Linux sender in the RDP xterm:

```sh
pwsh -NoLogo -NoProfile -File /work/RdpClipboardEndpoint.ps1 -Role sender -Manifest /work/KlipAround.psd1 -SessionId rdp-linux-zstd -Path /work/rdpflow/source.bin -Marker /work/rdpflow/linux-zstd.txt -Mode compressed
```

Wait for both endpoints and check that both exit codes are zero. Compare
`Get-FileHash -Algorithm SHA256 $fixture` and
`Get-FileHash -Algorithm SHA256 (Join-Path $destination 'source.bin')`.
Read `/work/rdpflow/linux-zstd.txt` for the sender's block encodings; it must
contain `zstd`. Repeat both directions with distinct session IDs, fresh
destination directories and markers, and `-Mode raw` on both endpoints.
Each raw marker must be nonempty and contain only `raw`. Record endpoint exit
codes, hashes matching or not, and marker counts; do not record clipboard
contents.

The fixture's mock-based checks do not access a clipboard and can be run
independently in a fresh PowerShell process:

```powershell
Invoke-Pester -Path .\Build\RdpClipboardEndpoint.Tests.ps1 -CI
```

These checks do not replace a real transfer or prove RDP compatibility.

When finished, disconnect the RDP session, stop and remove only the dedicated
container with `wslc stop kliparound-rdp-test` and
`wslc remove kliparound-rdp-test`, and remove the named synthetic files and
empty directories under `$testDir`. The local images remain for future use.
Do not delete unrelated containers, images, or files.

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
vulnerabilities per the [security policy](SECURITY.md). Describe the problem,
focused changes, validation command/results, and any remaining gap. Exclude
credentials, private paths, raw clipboard envelopes,
generated installers, and temporary outputs. Review `git diff --check` and the
staged diff. Publishing is a separate maintainer action governed by the
[release checklist](docs/releasing.md).
