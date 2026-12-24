<#
.SYNOPSIS
Runs the module tests with optional detailed code coverage.

.DESCRIPTION
Writes NUnit3 test results. With -CodeCoverage, measures module source and
writes JaCoCo coverage and a CSV of missed commands when available. Run in a
fresh PowerShell process. Test failures and empty selections raise terminating
errors.

.PARAMETER CodeCoverage
Measure module source and retain coverage.xml and missed-commands.csv when available.

.PARAMETER PesterVersion
Pester version to use. Defaults to 6.2.0; specify 5.7.1 for the approved
fallback on PowerShell 7.0 through 7.3.

.PARAMETER OutputDirectory
Report directory. Defaults to TestResults in the checkout. Existing reports
may be replaced or remain from an earlier run; use a different directory for
each run.

.PARAMETER TagFilter
Includes tests with these Pester tags.

.PARAMETER ExcludeTagFilter
Excludes tests with these Pester tags. No tags are excluded by default.

.PARAMETER FullNameFilter
Includes tests whose full names match these Pester wildcard patterns.

.PARAMETER RequireLegacyCompatibility
Requires all four 1.0.4 simulated compatibility cases to pass. The verified
package must be present in artifacts; filters must include all four cases.

.EXAMPLE
pwsh -NoProfile -File .\Build\Invoke-KlipAroundTests.ps1

.EXAMPLE
.\Build\Invoke-KlipAroundTests.ps1 -FullNameFilter '*authenticated*' -OutputDirectory .\TestResults\auth
#>
[CmdletBinding()]
param(
    [ValidateNotNullOrEmpty()]
    [string]$OutputDirectory = (Join-Path (Split-Path $PSScriptRoot -Parent) 'TestResults'),

    [string[]]$TagFilter = @(),

    [string[]]$ExcludeTagFilter = @(),

    [string[]]$FullNameFilter = @(),

    [switch]$RequireLegacyCompatibility,

    [switch]$CodeCoverage,

    [ValidateSet('6.2.0', '5.7.1')]
    [string]$PesterVersion = '6.2.0'
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'TestCoverage.ps1')
Import-Module Pester -RequiredVersion $PesterVersion -ErrorAction Stop

$projectRoot = Split-Path $PSScriptRoot -Parent
$outputPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputDirectory)
$null = New-Item -ItemType Directory -Path $outputPath -Force -ErrorAction Stop

$config = New-PesterConfiguration
$config.Run.Path = @(Join-Path $projectRoot 'Tests\KlipAround.Tests.ps1')
if ($PesterVersion -eq '6.2.0') {
    $config.Run.RepoRoot = $projectRoot
    $config.Run.Parallel = $false
}
$config.Run.PassThru = $true
$config.Run.Exit = $false
$config.Run.Throw = $false
$config.Filter.Tag = $TagFilter
$config.Filter.ExcludeTag = $ExcludeTagFilter
$config.Filter.FullName = $FullNameFilter
$config.Output.Verbosity = 'Detailed'
$config.Output.StackTraceVerbosity = 'Full'
if ((Test-Path -LiteralPath (Join-Path $outputPath 'coverage.xml') -PathType Leaf) -or
    (Test-Path -LiteralPath (Join-Path $outputPath 'missed-commands.csv') -PathType Leaf)) {
    Write-Warning 'Existing coverage reports may be from an earlier run; use a separate output directory to distinguish runs.'
}
if ($CodeCoverage) {
    Set-KlipTestCoverageConfiguration -Configuration $config -ProjectRoot $projectRoot -OutputDirectory $outputPath -PesterVersion $PesterVersion
}
$config.TestResult.Enabled = $true
$config.TestResult.OutputFormat = 'NUnit3'
$config.TestResult.OutputPath = Join-Path $outputPath 'test-results.xml'

$previousLegacyRequirement = [Environment]::GetEnvironmentVariable('KLIPAROUND_REQUIRE_LEGACY_PACKAGE', 'Process')
try {
    if ($RequireLegacyCompatibility) {
        [Environment]::SetEnvironmentVariable('KLIPAROUND_REQUIRE_LEGACY_PACKAGE', '1', 'Process')
    }
    $result = Invoke-Pester -Configuration $config
    $pesterExitCode = $LASTEXITCODE
}
finally {
    [Environment]::SetEnvironmentVariable('KLIPAROUND_REQUIRE_LEGACY_PACKAGE', $previousLegacyRequirement, 'Process')
}

if ($CodeCoverage) {
    Export-KlipTestMissedCommands -Result $result -OutputDirectory $outputPath
}

Write-Host "Reports: $outputPath"
if ($pesterExitCode -ne 0 -or $result.Result -eq 'Failed') {
    throw "Pester failed: $($result.FailedCount) failed test(s). Inspect '$outputPath' for details."
}
if (($result.PassedCount + $result.FailedCount) -eq 0) {
    throw 'No tests ran. Check the test filters and skipped tests.'
}
if ($RequireLegacyCompatibility) {
    foreach ($mode in @('LegacySender', 'LegacyReceiver', 'LegacySenderAuth', 'LegacyReceiverAuth')) {
        $expectedName = 'transfers boundary-sized files with {0}, SHA256 and PrecomputeHash=$false' -f $mode
        $cases = @($result.Tests | Where-Object {
                $_.ExpandedName -eq $expectedName
            })
        if ($cases.Count -ne 1 -or $cases[0].Result -ne 'Passed') {
            throw "Required legacy compatibility case '$mode' did not pass exactly once. Check filters, skips, and the package."
        }
    }
}

$result
