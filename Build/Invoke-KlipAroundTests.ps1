<#
.SYNOPSIS
Runs the module tests with detailed code coverage.

.DESCRIPTION
Measures module source only and writes JaCoCo coverage, NUnit3 test results,
and a CSV of missed commands. Run in a fresh PowerShell process. Test failures,
empty selections, and missing coverage data raise terminating errors.

.PARAMETER PesterVersion
Pester version to use. Defaults to 6.2.0; specify 5.7.1 for the approved
fallback on PowerShell 7.0 through 7.3.

.PARAMETER OutputDirectory
Report directory. Defaults to TestResults in the checkout. Reports are replaced
on each run; use a different directory to preserve an earlier run.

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

    [ValidateSet('6.2.0', '5.7.1')]
    [string]$PesterVersion = '6.2.0'
)

$ErrorActionPreference = 'Stop'
Import-Module Pester -RequiredVersion $PesterVersion -ErrorAction Stop

$projectRoot = Split-Path $PSScriptRoot -Parent
$outputPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputDirectory)
$null = New-Item -ItemType Directory -Path $outputPath -Force -ErrorAction Stop

$config = New-PesterConfiguration
$config.Run.Path = @(Join-Path $projectRoot 'Tests\KlipAround.Tests.ps1')
if ($PesterVersion -eq '6.2.0') {
    $config.Run.RepoRoot = $projectRoot
    $config.Run.Parallel = $false
    $config.CodeCoverage.ReportRoot = $projectRoot
}
$config.Run.PassThru = $true
$config.Run.Exit = $false
$config.Run.Throw = $false
$config.Filter.Tag = $TagFilter
$config.Filter.ExcludeTag = $ExcludeTagFilter
$config.Filter.FullName = $FullNameFilter
$config.Output.Verbosity = 'Detailed'
$config.Output.StackTraceVerbosity = 'Full'
$config.CodeCoverage.Enabled = $true
$config.CodeCoverage.Path = @(
    Join-Path $projectRoot 'KlipAround.psm1'
    Join-Path $projectRoot 'Private\*.ps1'
    Join-Path $projectRoot 'Public\*.ps1'
)
$config.CodeCoverage.ExcludeTests = $true
$config.CodeCoverage.UseBreakpoints = $false
$config.CodeCoverage.OutputFormat = 'JaCoCo'
$config.CodeCoverage.OutputPath = Join-Path $outputPath 'coverage.xml'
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

if ($null -eq $result.CodeCoverage -or $result.CodeCoverage.CommandsAnalyzedCount -eq 0) {
    throw "Pester did not produce module coverage data. Inspect test output and reports in '$outputPath'."
}

$result.CodeCoverage.CommandsMissed |
    Select-Object File, Function, Line, EndLine, StartColumn, EndColumn, Command |
    Export-Csv -LiteralPath (Join-Path $outputPath 'missed-commands.csv') -NoTypeInformation -Encoding UTF8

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
