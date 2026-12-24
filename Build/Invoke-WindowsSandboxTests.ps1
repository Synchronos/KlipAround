<#
.SYNOPSIS
Runs the module test suite in a disposable Windows Sandbox.

.DESCRIPTION
Stages only the test inputs, disables networking, and writes a summary to a
separate host directory. Optional native tests overwrite the Sandbox clipboard.
The separate RDP mode enables host clipboard redirection and overwrites the
host clipboard. Neither mode restores clipboard contents. Close the Sandbox
after the run; it is not closed automatically.

.PARAMETER RuntimeDirectory
Directory containing a portable PowerShell distribution and pwsh.exe. Omit
this parameter to use Windows PowerShell 5.1 inside the Sandbox.

.PARAMETER ExpectedVersion
Exact PowerShell version expected inside the Sandbox.

.PARAMETER PesterDirectory
Directory containing the selected Pester module.

.PARAMETER PesterVersion
Expected Pester version. Defaults to the approved version for the runtime.

.PARAMETER PesterOverrideReason
Reason for using a different version or testing a runtime outside the approved
matrix. Recorded in the run's input manifest; do not include sensitive data.

.PARAMETER OutputDirectory
Parent directory in which a unique run directory will be created. Defaults to
TestResults in the checkout; an explicitly supplied directory must exist.

.PARAMETER DisableVGpu
Disable the virtual GPU. By default the Sandbox setting is unchanged.

.PARAMETER CodeCoverage
Measure module source and retain coverage.xml and missed-commands.csv when available.

.PARAMETER NativeClipboard
Run synthetic native transfers between two Sandbox processes.

.PARAMETER ApproveClipboardUse
Confirm explicit operator approval for native clipboard use and transfers.

.PARAMETER RdpClipboard
Run synthetic transfers between the host and Sandbox using clipboard redirection
instead of running the suite.

.PARAMETER ApproveHostClipboardUse
Confirm explicit operator approval for host clipboard use and transfers.

.PARAMETER PrepareOnly
Stage inputs and create the configuration without launching the Sandbox.
#>
[CmdletBinding()]
param(
    [string]$RuntimeDirectory,
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$ExpectedVersion,
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$PesterDirectory,
    [version]$PesterVersion,
    [string]$PesterOverrideReason,
    [ValidateNotNullOrEmpty()]
    [string]$OutputDirectory = (Join-Path (Split-Path $PSScriptRoot -Parent) 'TestResults'),
    [ValidateRange(60, 7200)]
    [int]$TimeoutSeconds = 1800,
    [switch]$DisableVGpu,
    [switch]$CodeCoverage,
    [switch]$NativeClipboard,
    [switch]$ApproveClipboardUse,
    [switch]$RdpClipboard,
    [switch]$ApproveHostClipboardUse,
    [switch]$PrepareOnly
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'WindowsSandboxLock.ps1')
. (Join-Path $PSScriptRoot 'TestRunNaming.ps1')
if (-not (Test-KlipTestRunVersion -Version $ExpectedVersion)) {
    throw 'ExpectedVersion is not safe for a test run directory name.'
}
$recommendedPester = $null
if ($ExpectedVersion -match '^(\d+)\.(\d+)(?:\.|$)') {
    $runtimeMajor = [int]$Matches[1]
    $runtimeMinor = [int]$Matches[2]
    if ($runtimeMajor -eq 5 -and $runtimeMinor -eq 1) {
        $recommendedPester = [version]'6.2.0'
    }
    elseif ($runtimeMajor -eq 7 -and $runtimeMinor -le 3) {
        $recommendedPester = [version]'5.7.1'
    }
    elseif ($runtimeMajor -eq 7 -and $runtimeMinor -le 7) {
        $recommendedPester = [version]'6.2.0'
    }
}
if (-not $PSBoundParameters.ContainsKey('PesterVersion')) {
    if ($null -eq $recommendedPester) {
        throw 'The runtime is outside the approved Pester matrix; specify -PesterVersion and -PesterOverrideReason.'
    }
    $PesterVersion = $recommendedPester
}
if (($null -eq $recommendedPester -or $PesterVersion -ne $recommendedPester) -and
    [string]::IsNullOrWhiteSpace($PesterOverrideReason)) {
    throw 'Using a Pester version outside the approved matrix requires -PesterOverrideReason.'
}
if ($NativeClipboard -and $RdpClipboard) {
    throw 'Native and RDP clipboard modes require separate Sandbox runs.'
}
if ($CodeCoverage -and $RdpClipboard) {
    throw 'Code coverage requires a suite run; RDP mode does not run the suite.'
}
if ($NativeClipboard -and -not $ApproveClipboardUse) {
    throw 'Native transfers require explicit operator approval. Supply -ApproveClipboardUse after obtaining it.'
}
if ($ApproveClipboardUse -and -not $NativeClipboard) {
    throw '-ApproveClipboardUse requires -NativeClipboard.'
}
if ($RdpClipboard -and -not $ApproveHostClipboardUse) {
    throw 'RDP transfers require explicit operator approval for host clipboard use. Supply -ApproveHostClipboardUse after obtaining it.'
}
if ($ApproveHostClipboardUse -and -not $RdpClipboard) {
    throw '-ApproveHostClipboardUse requires -RdpClipboard.'
}
$root = Split-Path $PSScriptRoot -Parent
if (-not $PSBoundParameters.ContainsKey('OutputDirectory') -and
    -not (Test-Path -LiteralPath $OutputDirectory -PathType Container)) {
    [void](New-Item -ItemType Directory -Path $OutputDirectory -Force)
}
if (-not (Test-Path -LiteralPath $OutputDirectory -PathType Container)) {
    throw 'OutputDirectory must be an existing directory.'
}
$pesterManifestPath = Join-Path $PesterDirectory 'Pester.psd1'
if (-not (Test-Path -LiteralPath $pesterManifestPath -PathType Leaf)) {
    throw 'PesterDirectory must contain Pester.psd1.'
}
$pesterManifest = Import-PowerShellDataFile -LiteralPath $pesterManifestPath -ErrorAction Stop
$manifestVersion = $null
if (-not [version]::TryParse([string]$pesterManifest.ModuleVersion, [ref]$manifestVersion)) {
    throw 'PesterDirectory must contain a manifest with a valid ModuleVersion.'
}
if ($manifestVersion -ne $PesterVersion) {
    throw "PesterDirectory contains version $manifestVersion, but version $PesterVersion was selected."
}
if ($RuntimeDirectory -and -not (Test-Path -LiteralPath (Join-Path $RuntimeDirectory 'pwsh.exe') -PathType Leaf)) {
    throw 'RuntimeDirectory must contain pwsh.exe.'
}
$outputRoot = (Resolve-Path -LiteralPath $OutputDirectory).Path
$legacyLockPath = Join-Path $outputRoot '.windows-sandbox.lock'
$lockPath = Get-KlipSandboxMachineLockPath
if (-not $PrepareOnly -and (Test-Path -LiteralPath $legacyLockPath)) {
    throw 'A Windows Sandbox run is locked in this output directory. Clean its completed run before starting another.'
}
if (-not $PrepareOnly) {
    Assert-KlipSandboxLockDirectory -LockPath $lockPath
    if (Test-Path -LiteralPath $lockPath) {
        throw 'A Windows Sandbox run owns the machine-wide lock. Clean its completed run before starting another.'
    }
}
if (-not $PrepareOnly -and @(Get-Process -Name WindowsSandbox, WindowsSandboxClient, WindowsSandboxRemoteSession, WindowsSandboxServer, vmmemWindowsSandbox -ErrorAction SilentlyContinue).Count -gt 0) {
    throw 'Close the existing Windows Sandbox before starting a new run.'
}

$mode = if ($RdpClipboard) { 'rdp' } elseif ($NativeClipboard) { 'native' } else { 'suite' }
$run = Join-Path $outputRoot (New-KlipTestRunName -Platform 'windows-sandbox' -Mode $mode -Version $ExpectedVersion)
$inputPath = Join-Path $run 'input'
$outputPath = Join-Path $run 'output'
[void](New-Item -ItemType Directory -Path $inputPath, $outputPath)
$project = Join-Path $inputPath 'project'
[void](New-Item -ItemType Directory -Path $project)
foreach ($item in @('KlipAround.psd1', 'KlipAround.psm1', 'LICENSE', 'THIRD-PARTY-NOTICES.md', 'THIRD-PARTY-NOTICES.System.Threading.Tasks.Extensions.txt')) {
    Copy-Item -LiteralPath (Join-Path $root $item) -Destination $project
}
foreach ($directory in @('Private', 'Public')) {
    $destination = Join-Path $project $directory
    [void](New-Item -ItemType Directory -Path $destination)
    Get-ChildItem -LiteralPath (Join-Path $root $directory) -Filter '*.ps1' -File |
        ForEach-Object { Copy-Item -LiteralPath $_.FullName -Destination $destination }
}
foreach ($item in @('Tests\KlipAround.Tests.ps1', 'en-US\about_KlipAround.help.txt')) {
    $destination = Join-Path $project $item
    [void](New-Item -ItemType Directory -Path (Split-Path $destination -Parent) -Force)
    Copy-Item -LiteralPath (Join-Path $root $item) -Destination $destination
}
$library = Join-Path $root 'lib'
Get-ChildItem -LiteralPath $library -Filter '*.dll' -File -Recurse | ForEach-Object {
    $destination = Join-Path (Join-Path $project 'lib') $_.FullName.Substring($library.Length + 1)
    [void](New-Item -ItemType Directory -Path (Split-Path $destination -Parent) -Force)
    Copy-Item -LiteralPath $_.FullName -Destination $destination
}
$legacyPackage = Join-Path $root 'artifacts\KlipAround.1.0.4.nupkg'
if (Test-Path -LiteralPath $legacyPackage -PathType Leaf) {
    $artifacts = Join-Path $project 'artifacts'
    [void](New-Item -ItemType Directory -Path $artifacts)
    Copy-Item -LiteralPath $legacyPackage -Destination $artifacts
}
Copy-Item -LiteralPath $PesterDirectory -Destination (Join-Path $inputPath 'Pester') -Recurse
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'WindowsSandboxSuite.ps1') -Destination $inputPath
if ($CodeCoverage) {
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'TestCoverage.ps1') -Destination $inputPath
}
if ($NativeClipboard -or $RdpClipboard) {
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'RdpClipboardEndpoint.ps1') -Destination $inputPath
}
if ($NativeClipboard) {
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'WindowsSandboxNative.ps1') -Destination $inputPath
}
if ($RdpClipboard) {
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'WindowsSandboxRdpGuest.ps1') -Destination $inputPath
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'WindowsSandboxRdpCommon.ps1') -Destination $inputPath
}
if ($RuntimeDirectory) {
    Copy-Item -LiteralPath $RuntimeDirectory -Destination (Join-Path $inputPath 'runtime') -Recurse
}
$files = @(Get-ChildItem -LiteralPath $project -File -Recurse | ForEach-Object {
        @{
            Path = $_.FullName.Substring($project.Length + 1)
            SHA256 = (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash
        }
    })
@{ ProjectFiles = $files; PesterOverrideReason = $PesterOverrideReason } | ConvertTo-Json -Depth 5 |
    Set-Content -LiteralPath (Join-Path $outputPath 'inputs.json') -Encoding UTF8
@{
    ExpectedVersion = $ExpectedVersion
    PesterVersion = $PesterVersion.ToString()
    Portable = [bool]$RuntimeDirectory
    NativeClipboard = [bool]$NativeClipboard
    CodeCoverage = [bool]$CodeCoverage
    MachineLock = -not [bool]$PrepareOnly
} | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $inputPath 'settings.json') -Encoding UTF8

$escape = { param($value) [Security.SecurityElement]::Escape([string]$value) }
$guestRoot = 'C:\Users\WDAGUtilityAccount\Desktop'
$guestInput = "$guestRoot\KlipAroundInput"
$guestOutput = "$guestRoot\KlipAroundOutput"
$vgpu = if ($DisableVGpu) { '<vGPU>Disable</vGPU>' } else { '' }
$clipboard = if ($RdpClipboard) { 'Enable' } else { 'Disable' }
$guestScript = if ($RdpClipboard) { 'WindowsSandboxRdpGuest.ps1' } else { 'WindowsSandboxSuite.ps1' }
$command = "powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File `"$guestInput\$guestScript`""
$xml = @"
<Configuration>
  $vgpu
  <Networking>Disable</Networking>
  <AudioInput>Disable</AudioInput>
  <VideoInput>Disable</VideoInput>
  <ClipboardRedirection>$clipboard</ClipboardRedirection>
  <MappedFolders>
    <MappedFolder><HostFolder>$(& $escape $inputPath)</HostFolder><SandboxFolder>$(& $escape $guestInput)</SandboxFolder><ReadOnly>true</ReadOnly></MappedFolder>
    <MappedFolder><HostFolder>$(& $escape $outputPath)</HostFolder><SandboxFolder>$(& $escape $guestOutput)</SandboxFolder><ReadOnly>false</ReadOnly></MappedFolder>
  </MappedFolders>
  <LogonCommand><Command>$(& $escape $command)</Command></LogonCommand>
</Configuration>
"@
$configuration = Join-Path $run 'sandbox.wsb'
[IO.File]::WriteAllText($configuration, $xml, [Text.UTF8Encoding]::new($false))
if ($PrepareOnly) {
    return [pscustomobject]@{ RunDirectory = $run; Configuration = $configuration }
}

$sandbox = Join-Path $env:SystemRoot 'System32\WindowsSandbox.exe'
if (-not (Test-Path -LiteralPath $sandbox -PathType Leaf)) {
    throw 'Windows Sandbox is unavailable.'
}
$lockInfo = @{
    RunDirectory = $run
    ExpectedVersion = $ExpectedVersion
    OwnerProcessId = $PID
    OwnerProcessStartedUtc = (Get-Process -Id $PID).StartTime.ToUniversalTime().ToString('o')
    Mode = if ($RdpClipboard) { 'RdpClipboard' } elseif ($NativeClipboard) { 'NativeClipboard' } else { 'Suite' }
    CreatedUtc = [DateTime]::UtcNow.ToString('o')
}
$lockCreated = $false
try {
    New-KlipSandboxRunLock -LockPath $lockPath -LockInfo $lockInfo
    $lockCreated = $true
}
finally {
    if (-not $lockCreated -and (Test-Path -LiteralPath $run -PathType Container)) {
        Remove-Item -LiteralPath $run -Recurse -Force -ErrorAction Stop
    }
}
if (@(Get-Process -Name WindowsSandbox, WindowsSandboxClient, WindowsSandboxRemoteSession, WindowsSandboxServer, vmmemWindowsSandbox -ErrorAction SilentlyContinue).Count -gt 0) {
    throw 'Windows Sandbox became active while staging. The lock and staged run were retained; inspect both before cleanup.'
}
if ($RdpClipboard) {
    Write-Host 'RDP tests overwrite the host clipboard and do not restore it.'
}
Write-Host 'Starting Windows Sandbox. Run the cleanup script after results are written.'
try {
    Start-Process -FilePath $sandbox -ArgumentList "`"$configuration`"" | Out-Null
}
catch {
    throw "Sandbox launch failed: $($_.Exception.Message) The lock and staged run were retained because launch state may be indeterminate. Inspect '$run' and the Sandbox processes before cleanup."
}
Write-Host "Sandbox run lock: $lockPath"
if ($RdpClipboard) {
    try {
        & (Join-Path $PSScriptRoot 'WindowsSandboxRdpHost.ps1') -InputPath $inputPath -OutputPath $outputPath -TimeoutSeconds $TimeoutSeconds
    }
    finally {
        Write-Host "Sandbox run directory: $run"
    }
    return
}
$resultPath = Join-Path $outputPath 'result.json'
$readyPath = Join-Path $outputPath 'ready.json'
$announcedReady = $false
$deadline = [DateTime]::UtcNow.AddSeconds($TimeoutSeconds)
while (-not (Test-Path -LiteralPath $resultPath -PathType Leaf)) {
    if (-not $announcedReady -and (Test-Path -LiteralPath $readyPath -PathType Leaf)) {
        Write-Host 'Sandbox guest reached the test startup script.'
        $announcedReady = $true
    }
    if ([DateTime]::UtcNow -ge $deadline) {
        throw 'Sandbox test timed out. Close the Sandbox before removing the run directory.'
    }
    Start-Sleep -Seconds 2
}
$result = Get-Content -LiteralPath $resultPath -Raw | ConvertFrom-Json
if ($result.Status -ne 'Passed') {
    throw "Sandbox test failed at phase '$($result.Phase)'. Inspect the result and guest before closing it."
}
Write-Host "Sandbox test results: $outputPath"
$result
