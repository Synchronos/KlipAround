<#
.SYNOPSIS
Runs the module test suite in a disposable, network-disabled WSLC container.

.DESCRIPTION
Copies the current module and test inputs into the container. Native clipboard
tests run only when both native switches are supplied after operator approval.
They use a private Xvfb display and include a real synthetic file transfer.

.PARAMETER Image
Locally built Linux test image.

.PARAMETER PesterVersion
Pester version installed in the image.

.PARAMETER CodeCoverage
Measure module source and retain coverage.xml and missed-commands.csv when available.

.PARAMETER NativeClipboard
Run the opt-in native clipboard tests on a private Xvfb display.

.PARAMETER ApproveClipboardUse
Confirm explicit operator approval for clipboard probes and synthetic
transfers. The private clipboard is overwritten and is not restored.

.PARAMETER LegacyPackagePath
Optional path to the verified KlipAround 1.0.4 package. Without it, the
legacy-package cases can be skipped.

.PARAMETER OutputDirectory
Parent directory for the unique per-run test report directory. Defaults to
TestResults in the checkout.

.EXAMPLE
pwsh -NoProfile -File .\Build\Invoke-LinuxContainerTests.ps1 -Image kliparound-linux-pwsh76:local

.EXAMPLE
.\Build\Invoke-LinuxContainerTests.ps1 -Image kliparound-linux-pwsh76:local -NativeClipboard -ApproveClipboardUse
#>
[CmdletBinding()]
param(
    [ValidateNotNullOrEmpty()]
    [string]$Image = 'kliparound-linux-pwsh76:local',

    [version]$PesterVersion = '6.2.0',

    [switch]$CodeCoverage,

    [switch]$NativeClipboard,

    [switch]$ApproveClipboardUse,

    [string]$LegacyPackagePath,

    [ValidateNotNullOrEmpty()]
    [string]$OutputDirectory = (Join-Path (Split-Path $PSScriptRoot -Parent) 'TestResults')
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'TestRunNaming.ps1')
if ($NativeClipboard -and -not $ApproveClipboardUse) {
    throw 'Native clipboard tests require explicit operator approval for probes and real synthetic transfers. Supply -ApproveClipboardUse only after obtaining it.'
}
if ($ApproveClipboardUse -and -not $NativeClipboard) {
    throw '-ApproveClipboardUse requires -NativeClipboard.'
}
if ($LegacyPackagePath) {
    $LegacyPackagePath = (Resolve-Path -LiteralPath $LegacyPackagePath -ErrorAction Stop).Path
    if (-not (Test-Path -LiteralPath $LegacyPackagePath -PathType Leaf)) {
        throw 'LegacyPackagePath must identify a package file.'
    }
}

function Invoke-Wslc {
    $Arguments = @($args)
    & wslc @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "wslc $($Arguments[0]) failed with exit code $LASTEXITCODE."
    }
}

$root = Split-Path $PSScriptRoot -Parent
$name = 'kliparound-linux-' + [guid]::NewGuid().ToString('N')
$containerId = $null
$retainContainer = $false
try {
    $created = @(Invoke-Wslc create --name $name --network none --pull never --entrypoint sleep $Image 3600)
    $containerId = $name
    if ($created.Count -ne 1 -or $created[0] -notmatch '^[a-f0-9]{64}$') {
        throw 'Container creation did not return a valid container ID.'
    }
    $containerId = $created[0]
    $inspection = @(Invoke-Wslc inspect --type container $containerId | ConvertFrom-Json)
    if ($inspection.Count -ne 1) {
        throw 'Container inspection returned an unexpected result.'
    }
    $container = $inspection[0]
    if ($container.Id -ne $containerId -or $container.HostConfig.NetworkMode -ne 'none' -or
        @($container.Mounts).Count -ne 0 -or @($container.Ports.PSObject.Properties).Count -ne 0 -or
        @($container.Config.Env | Where-Object { $_ -match '^(DISPLAY|WAYLAND_DISPLAY|WSL_DISTRO_NAME)=' }).Count -ne 0) {
        throw 'Container isolation check failed; native clipboard access is unsafe.'
    }

    Invoke-Wslc start $containerId | Out-Null
    Invoke-Wslc exec $containerId sh -c 'set -e; test -z "$DISPLAY$WAYLAND_DISPLAY$WSL_DISTRO_NAME"; test ! -e /mnt/wslg; test ! -e /tmp/.X11-unix; mkdir -p /work' | Out-Null
    $runtimeVersions = @(Invoke-Wslc exec $containerId pwsh -NoLogo -NoProfile -Command '$PSVersionTable.PSVersion.ToString()')
    if ($runtimeVersions.Count -ne 1 -or -not (Test-KlipTestRunVersion -Version $runtimeVersions[0])) {
        throw 'Could not determine a safe PowerShell version for the test run directory.'
    }
    $mode = if ($NativeClipboard) { 'native' } else { 'suite' }
    $reportName = New-KlipTestRunName -Platform 'linux-container' -Mode $mode -Version $runtimeVersions[0]
    foreach ($item in @('KlipAround.psd1', 'KlipAround.psm1', 'Private', 'Public', 'lib', 'Tests', 'en-US', 'LICENSE', 'THIRD-PARTY-NOTICES.md', 'THIRD-PARTY-NOTICES.System.Threading.Tasks.Extensions.txt')) {
        Invoke-Wslc cp (Join-Path $root $item) "${containerId}:/work/" | Out-Null
    }
    if ($CodeCoverage) {
        Invoke-Wslc cp (Join-Path $PSScriptRoot 'TestCoverage.ps1') "${containerId}:/work/" | Out-Null
    }
    if ($LegacyPackagePath) {
        Invoke-Wslc exec $containerId mkdir -p /work/artifacts | Out-Null
        Invoke-Wslc cp $LegacyPackagePath "${containerId}:/work/artifacts/" | Out-Null
        $packageName = Split-Path $LegacyPackagePath -Leaf
        if ($packageName -cne 'KlipAround.1.0.4.nupkg') {
            Invoke-Wslc exec $containerId sh -c 'mv -- "$1" "$2"' sh "/work/artifacts/$packageName" /work/artifacts/KlipAround.1.0.4.nupkg | Out-Null
        }
    }

    $testEnvironment = @('--env', 'KLIPAROUND_TEST_REAL_CLIPBOARD=0')
    if ($NativeClipboard) {
        Invoke-Wslc exec $containerId sh -c 'Xvfb :99 -screen 0 1280x720x24 -nolisten tcp >/tmp/xvfb.log 2>&1 &' | Out-Null
        Start-Sleep -Seconds 2
        Invoke-Wslc exec $containerId sh -c 'set -e; test -S /tmp/.X11-unix/X99; pgrep -f "[X]vfb :99 .* -nolisten tcp" >/dev/null' | Out-Null
        $testEnvironment = @('--env', 'DISPLAY=:99', '--env', 'KLIPAROUND_TEST_REAL_CLIPBOARD=1')
    }

    $testScript = @'
$ErrorActionPreference = 'Stop'
Test-ModuleManifest -Path /work/KlipAround.psd1 -ErrorAction Stop | Out-Null
Import-Module /work/KlipAround.psd1 -Force -ErrorAction Stop
Import-Module Pester -RequiredVersion '{0}' -Force -ErrorAction Stop
$config = New-PesterConfiguration
$config.Run.Path = '/work/Tests/KlipAround.Tests.ps1'
$config.Run.Exit = $true
$config.TestResult.Enabled = $true
$config.TestResult.OutputFormat = 'NUnit3'
$config.TestResult.OutputPath = '/work/test-results.xml'
if (${1}) {{
    . /work/TestCoverage.ps1
    Set-KlipTestCoverageConfiguration -Configuration $config -ProjectRoot /work -OutputDirectory /work -PesterVersion '{0}'
    $config.Run.Exit = $false
    $config.Run.PassThru = $true
    $config.Run.Throw = $false
    $result = Invoke-Pester -Configuration $config
    Export-KlipTestMissedCommands -Result $result -OutputDirectory /work
    if ($result.Result -eq 'Failed' -or $result.FailedCount -ne 0) {{ exit 1 }}
}}
else {{
    Invoke-Pester -Configuration $config
}}
'@ -f $PesterVersion.ToString(), ([string][bool]$CodeCoverage).ToLowerInvariant()
    $encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($testScript))
    # EncodedCommand serializes diagnostic streams as CLIXML across WSLC.
    $command = '. ([scriptblock]::Create([Text.Encoding]::Unicode.GetString([Convert]::FromBase64String(''{0}''))))' -f $encoded
    $reportDirectory = Join-Path $OutputDirectory $reportName
    [void](New-Item -ItemType Directory -Path $reportDirectory -Force -ErrorAction Stop)
    $testFailure = $null
    try {
        Invoke-Wslc exec @testEnvironment $containerId pwsh -NoLogo -NoProfile -Command $command
    }
    catch {
        $testFailure = $_
    }
    try {
        $reports = @('test-results.xml')
        if ($CodeCoverage) {
            $reports += @(Invoke-Wslc exec $containerId sh -c 'for f in coverage.xml missed-commands.csv; do if [ -f "/work/$f" ]; then printf "%s\n" "$f"; fi; done')
        }
        foreach ($reportName in $reports) {
            $destination = Join-Path $reportDirectory $reportName
            Invoke-Wslc cp "${containerId}:/work/$reportName" $destination | Out-Null
            if (-not (Test-Path -LiteralPath $destination -PathType Leaf)) {
                throw "The copied report '$reportName' is missing."
            }
        }
        [xml]$report = Get-Content -LiteralPath (Join-Path $reportDirectory 'test-results.xml') -Raw
        if ($null -eq $report.DocumentElement -or $report.DocumentElement.LocalName -ne 'test-run') {
            throw 'The copied test results report is not an NUnit3 test run.'
        }
        Write-Host "Linux container test results: $reportDirectory"
    }
    catch {
        $retainContainer = $true
        if ($testFailure) {
            Write-Error -ErrorRecord $testFailure -ErrorAction Continue
        }
        throw
    }
    if ($testFailure) {
        throw $testFailure
    }
    if (@($report.SelectNodes('//test-case[@result="Passed"]')).Count -eq 0) {
        throw "No tests passed. Inspect the test results and skips in '$reportDirectory'."
    }
}
finally {
    if ($containerId -and $retainContainer) {
        Write-Warning "Test report retrieval failed; container $name was retained for inspection and manual cleanup."
    }
    elseif ($containerId) {
        & wslc remove --force $containerId | Out-Null
        if ($LASTEXITCODE -ne 0) {
            throw "Failed to remove disposable container $name; remove it manually."
        }
    }
}
