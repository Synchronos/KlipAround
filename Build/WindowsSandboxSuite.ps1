param([switch]$RunSuite)

$ErrorActionPreference = 'Stop'
$inputPath = Join-Path $env:USERPROFILE 'Desktop\KlipAroundInput'
$outputPath = Join-Path $env:USERPROFILE 'Desktop\KlipAroundOutput'
$resultPath = Join-Path $outputPath 'result.json'
if (-not $RunSuite) {
    @{ Status = 'Ready' } | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $outputPath 'ready.json') -Encoding UTF8
}
$settings = Get-Content -LiteralPath (Join-Path $inputPath 'settings.json') -Raw | ConvertFrom-Json

if (-not $RunSuite) {
    $exe = if ($settings.Portable) { Join-Path $inputPath 'runtime\pwsh.exe' } else { Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe' }
    try {
        $process = Start-Process -FilePath $exe -ArgumentList @('-NoLogo', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"", '-RunSuite') -Wait -PassThru
        if ($process.ExitCode -ne 0 -and -not (Test-Path -LiteralPath $resultPath)) {
            throw 'Suite process exited without a result.'
        }
    }
    catch {
        @{ Status = 'Failed'; Phase = 'startup' } | ConvertTo-Json | Set-Content -LiteralPath "$resultPath.tmp" -Encoding UTF8
        Move-Item -LiteralPath "$resultPath.tmp" -Destination $resultPath
        throw
    }
    return
}

$phase = 'runtime'
$summary = $null
try {
    if ($PSVersionTable.PSVersion.ToString() -ne $settings.ExpectedVersion) {
        throw "Unexpected PowerShell version: $($PSVersionTable.PSVersion)."
    }
    $phase = 'pester'
    Import-Module (Join-Path $inputPath 'Pester\Pester.psd1') -Force
    if ((Get-Module Pester).Version -ne [version]$settings.PesterVersion) {
        throw "Pester $($settings.PesterVersion) is required."
    }
    $phase = 'manifest'
    $project = Join-Path $inputPath 'project'
    Test-ModuleManifest -Path (Join-Path $project 'KlipAround.psd1') -ErrorAction Stop | Out-Null
    $phase = 'tests'
    $env:KLIPAROUND_TEST_REAL_CLIPBOARD = '0'
    $config = New-PesterConfiguration
    $config.Run.Path = Join-Path $project 'Tests\KlipAround.Tests.ps1'
    $config.Run.PassThru = $true
    $config.Run.Exit = $false
    $config.Run.Throw = $false
    $testResultsPath = Join-Path $outputPath 'test-results.xml'
    $config.TestResult.Enabled = $true
    $config.TestResult.OutputFormat = 'NUnit3'
    $config.TestResult.OutputPath = $testResultsPath
    if ($settings.CodeCoverage) {
        . (Join-Path $inputPath 'TestCoverage.ps1')
        Set-KlipTestCoverageConfiguration -Configuration $config -ProjectRoot $project -OutputDirectory $outputPath -PesterVersion $settings.PesterVersion
    }
    $result = Invoke-Pester -Configuration $config
    if ($settings.CodeCoverage) {
        Export-KlipTestMissedCommands -Result $result -OutputDirectory $outputPath
    }
    $phase = 'report'
    if (-not (Test-Path -LiteralPath $testResultsPath -PathType Leaf)) {
        throw 'Pester did not produce the test results report.'
    }
    $phase = 'tests'
    $summary = @{
        Status = if ($result.Result -eq 'Passed' -and $result.PassedCount -gt 0 -and $result.FailedCount -eq 0) { 'Passed' } else { 'Failed' }
        Phase = 'tests'
        PowerShellVersion = $PSVersionTable.PSVersion.ToString()
        PesterVersion = (Get-Module Pester).Version.ToString()
        RuntimeSHA256 = (Get-FileHash -LiteralPath (Get-Process -Id $PID).Path -Algorithm SHA256).Hash
        Passed = $result.PassedCount
        Failed = $result.FailedCount
        Skipped = $result.SkippedCount
    }
    if ($summary.Status -eq 'Passed' -and $settings.NativeClipboard) {
        $phase = 'native'
        $summary.NativeTransfers = @(& (Join-Path $inputPath 'WindowsSandboxNative.ps1') -InputPath $inputPath)
    }
}
catch {
    Write-Error -ErrorRecord $_ -ErrorAction Continue
    if ($null -eq $summary) {
        $summary = @{}
    }
    $summary.Status = 'Failed'
    $summary.Phase = $phase
    $summary.ErrorType = $_.Exception.GetType().FullName
    $summary.ErrorLine = $_.InvocationInfo.ScriptLineNumber
    $message = $_.Exception.Message
    if ($phase -eq 'native' -and $message -match '^Native (raw|compressed) (receiver exited before sender startup|transfer timed out|(?:sender|receiver) endpoint (?:failed with exit code -?\d+|exit code is unavailable)|transfer hash mismatch|transfer encoding mismatch)\.$') {
        $summary.NativeError = $message
    }
}
$summary | ConvertTo-Json | Set-Content -LiteralPath "$resultPath.tmp" -Encoding UTF8
Move-Item -LiteralPath "$resultPath.tmp" -Destination $resultPath
if ($summary.Status -ne 'Passed') { exit 1 }
