<#
.SYNOPSIS
Runs the module test suite in a disposable Windows Sandbox.

.DESCRIPTION
Stages only the test inputs, disables networking and clipboard redirection,
and writes a summary to a separate host directory. Optional native tests
overwrite the Sandbox clipboard and do not restore it. Close the Sandbox after
the run; it is not closed automatically. This runner does not test clipboard
redirection.

.PARAMETER RuntimeDirectory
Directory containing a portable PowerShell distribution and pwsh.exe. Omit
this parameter to use Windows PowerShell 5.1 inside the Sandbox.

.PARAMETER ExpectedVersion
Exact PowerShell version expected inside the Sandbox.

.PARAMETER PesterDirectory
Directory containing the Pester 6.2.0 module.

.PARAMETER OutputDirectory
Existing parent directory in which a unique run directory will be created.

.PARAMETER DisableVGpu
Disable the virtual GPU. By default the Sandbox setting is unchanged.

.PARAMETER NativeClipboard
Run synthetic native transfers between two Sandbox processes.

.PARAMETER ApproveClipboardUse
Confirm explicit operator approval for native clipboard use and transfers.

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
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$OutputDirectory,
    [ValidateRange(60, 7200)]
    [int]$TimeoutSeconds = 1800,
    [switch]$DisableVGpu,
    [switch]$NativeClipboard,
    [switch]$ApproveClipboardUse,
    [switch]$PrepareOnly
)

$ErrorActionPreference = 'Stop'
if ($NativeClipboard -and -not $ApproveClipboardUse) {
    throw 'Native transfers require explicit operator approval. Supply -ApproveClipboardUse after obtaining it.'
}
if ($ApproveClipboardUse -and -not $NativeClipboard) {
    throw '-ApproveClipboardUse requires -NativeClipboard.'
}
$root = Split-Path $PSScriptRoot -Parent
if (-not (Test-Path -LiteralPath $OutputDirectory -PathType Container)) {
    throw 'OutputDirectory must be an existing directory.'
}
if (-not (Test-Path -LiteralPath (Join-Path $PesterDirectory 'Pester.psd1') -PathType Leaf)) {
    throw 'PesterDirectory must contain Pester.psd1.'
}
if ($RuntimeDirectory -and -not (Test-Path -LiteralPath (Join-Path $RuntimeDirectory 'pwsh.exe') -PathType Leaf)) {
    throw 'RuntimeDirectory must contain pwsh.exe.'
}
if (-not $PrepareOnly -and @(Get-Process -Name WindowsSandbox, WindowsSandboxClient, WindowsSandboxRemoteSession, WindowsSandboxServer, vmmemWindowsSandbox -ErrorAction SilentlyContinue).Count -gt 0) {
    throw 'Close the existing Windows Sandbox before starting a new run.'
}

$run = Join-Path (Resolve-Path -LiteralPath $OutputDirectory).Path ('sandbox-' + [guid]::NewGuid().ToString('N'))
$inputPath = Join-Path $run 'input'
$outputPath = Join-Path $run 'output'
[void](New-Item -ItemType Directory -Path $inputPath, $outputPath)
$project = Join-Path $inputPath 'project'
[void](New-Item -ItemType Directory -Path $project)
foreach ($item in @('KlipAround.psd1', 'KlipAround.psm1', 'LICENSE', 'THIRD-PARTY-NOTICES.md', 'THIRD-PARTY-NOTICES.System.Threading.Tasks.Extensions.txt', 'Private', 'Public', 'Tests', 'lib', 'en-US')) {
    Copy-Item -LiteralPath (Join-Path $root $item) -Destination $project -Recurse
}
$legacyPackage = Join-Path $root 'artifacts\KlipAround.1.0.4.nupkg'
if (Test-Path -LiteralPath $legacyPackage -PathType Leaf) {
    $artifacts = Join-Path $project 'artifacts'
    [void](New-Item -ItemType Directory -Path $artifacts)
    Copy-Item -LiteralPath $legacyPackage -Destination $artifacts
}
Copy-Item -LiteralPath $PesterDirectory -Destination (Join-Path $inputPath 'Pester') -Recurse
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'WindowsSandboxSuite.ps1') -Destination $inputPath
if ($NativeClipboard) {
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'WindowsSandboxNative.ps1') -Destination $inputPath
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'RdpClipboardEndpoint.ps1') -Destination $inputPath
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
@{ ProjectFiles = $files } | ConvertTo-Json -Depth 5 |
    Set-Content -LiteralPath (Join-Path $outputPath 'inputs.json') -Encoding UTF8
@{
    ExpectedVersion = $ExpectedVersion
    Portable = [bool]$RuntimeDirectory
    NativeClipboard = [bool]$NativeClipboard
} | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $inputPath 'settings.json') -Encoding UTF8

$escape = { param($value) [Security.SecurityElement]::Escape([string]$value) }
$guestRoot = 'C:\Users\WDAGUtilityAccount\Desktop'
$guestInput = "$guestRoot\KlipAroundInput"
$guestOutput = "$guestRoot\KlipAroundOutput"
$vgpu = if ($DisableVGpu) { '<vGPU>Disable</vGPU>' } else { '' }
$command = "powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File `"$guestInput\WindowsSandboxSuite.ps1`""
$xml = @"
<Configuration>
  $vgpu
  <Networking>Disable</Networking>
  <AudioInput>Disable</AudioInput>
  <VideoInput>Disable</VideoInput>
  <ClipboardRedirection>Disable</ClipboardRedirection>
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
Write-Host 'Starting Windows Sandbox. Close it manually after the run.'
Start-Process -FilePath $sandbox -ArgumentList "`"$configuration`"" | Out-Null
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
