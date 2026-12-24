<#
.SYNOPSIS
Cleans up one completed Windows Sandbox test run.

.DESCRIPTION
Closes only a Sandbox started from the selected run configuration, removes its
staged input and configuration, and preserves the output reports. A run must
have a completed suite or RDP result before cleanup.

.PARAMETER RunDirectory
Path to a Sandbox run directory under TestResults, or its output subdirectory.
Both current and earlier sandbox-<guid> names are accepted.

.PARAMETER ResultsDirectory
Directory that contains the Sandbox run directory and lock file. Defaults to
this repository's TestResults directory.

.PARAMETER TimeoutSeconds
Maximum time to wait for Windows Sandbox processes to exit after closing the
selected Sandbox.

.PARAMETER AllowIncomplete
Allow cleanup without a completed result after confirming no unrelated
Sandbox is active. Use only after deciding that the run is abandoned.
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$RunDirectory,
    [string]$ResultsDirectory = (Join-Path $PSScriptRoot '..\TestResults'),
    [ValidateRange(1, 600)]
    [int]$TimeoutSeconds = 60,
    [switch]$AllowIncomplete
)

process {
    $ErrorActionPreference = 'Stop'
    . (Join-Path $PSScriptRoot 'WindowsSandboxLock.ps1')
    . (Join-Path $PSScriptRoot 'TestRunNaming.ps1')
    $resultsRoot = [IO.Path]::GetFullPath((Resolve-Path -LiteralPath $ResultsDirectory).Path).TrimEnd([char[]]@('\', '/'))
    $sandboxProcessNames = @(
        'WindowsSandbox',
        'WindowsSandboxClient',
        'WindowsSandboxRemoteSession',
        'WindowsSandboxServer',
        'vmmemWindowsSandbox'
    )

    $requestedItem = Get-Item -LiteralPath $RunDirectory -Force
    if (-not $requestedItem.PSIsContainer) {
        throw 'RunDirectory must identify a Sandbox run directory or its output directory.'
    }

    $runPath = $requestedItem.FullName
    if ($requestedItem.Name -ieq 'output') {
        $runPath = [IO.Path]::GetDirectoryName($runPath)
    }
    $runPath = [IO.Path]::GetFullPath($runPath).TrimEnd([char[]]@('\', '/'))
    $runItem = Get-Item -LiteralPath $runPath -Force
    $runName = [IO.Path]::GetFileName($runPath)
    if ([IO.Path]::GetDirectoryName($runPath) -ine $resultsRoot -or
        -not (Test-KlipSandboxRunName -Name $runName)) {
        throw 'RunDirectory must be a direct, recognized Sandbox run child of ResultsDirectory.'
    }
    if (($runItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
        throw 'RunDirectory cannot be a reparse point.'
    }

    $outputPath = Join-Path $runPath 'output'
    if (-not (Test-Path -LiteralPath $outputPath -PathType Container)) {
        throw 'The Sandbox run has no output directory.'
    }

    $resultFiles = @(
        (Join-Path $outputPath 'result.json'),
        (Join-Path $outputPath 'rdp-result.json')
    ) | Where-Object { Test-Path -LiteralPath $_ -PathType Leaf }
    if ($resultFiles.Count -eq 0 -and -not $AllowIncomplete) {
        throw 'No completed suite or RDP result was found; use -AllowIncomplete only for an abandoned run.'
    }
    foreach ($resultFile in $resultFiles) {
        $result = Get-Content -LiteralPath $resultFile -Raw | ConvertFrom-Json
        if ($result.Status -notin @('Passed', 'Failed')) {
            throw "The result at '$resultFile' is not in a completed state."
        }
    }

    $machineLockPath = Get-KlipSandboxMachineLockPath
    $legacyLockPath = Join-Path $resultsRoot '.windows-sandbox.lock'
    if (Test-Path -LiteralPath (Split-Path -Parent $machineLockPath)) {
        Assert-KlipSandboxLockDirectory -LockPath $machineLockPath
    }
    $lockPaths = @()
    foreach ($path in @($machineLockPath, $legacyLockPath)) {
        if (-not (Test-Path -LiteralPath $path)) {
            continue
        }
        $lockInfo = Get-KlipSandboxRunLock -LockPath $path
        if ([IO.Path]::GetFullPath($lockInfo.RunDirectory) -ine $runPath) {
            throw 'The Sandbox lock belongs to a different or invalid run; refusing to remove it.'
        }
        $lockPaths += $path
    }
    $inputPath = Join-Path $runPath 'input'
    if (Test-Path -LiteralPath $inputPath -PathType Container) {
        $inputItem = Get-Item -LiteralPath $inputPath -Force
        if (($inputItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
            throw 'The staged input directory cannot be a reparse point.'
        }
    }
    $settingsPath = Join-Path $inputPath 'settings.json'
    if ((Test-Path -LiteralPath $settingsPath -PathType Leaf) -and
        $machineLockPath -notin $lockPaths) {
        $settingsItem = Get-Item -LiteralPath $settingsPath -Force
        if (($settingsItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
            throw 'The Sandbox settings cannot be a reparse point.'
        }
        $settings = Get-Content -LiteralPath $settingsPath -Raw | ConvertFrom-Json
        if ($settings.MachineLock) {
            throw 'The machine-wide lock for this run is missing; inspect the run and Sandbox before cleanup.'
        }
    }

    $configuration = Join-Path $runPath 'sandbox.wsb'
    $processExecutableNames = @(
        'WindowsSandbox.exe',
        'WindowsSandboxClient.exe',
        'WindowsSandboxRemoteSession.exe',
        'WindowsSandboxServer.exe',
        'vmmemWindowsSandbox'
    )
    $activeProcesses = @(Get-CimInstance -ClassName Win32_Process | Where-Object {
            $_.Name -in $processExecutableNames
        })
    $matchingSessions = @($activeProcesses | Where-Object {
            $_.Name -eq 'WindowsSandboxRemoteSession.exe' -and
            $_.CommandLine -and
            $_.CommandLine.IndexOf($configuration, [StringComparison]::OrdinalIgnoreCase) -ge 0
        })
    $otherSessions = @($activeProcesses | Where-Object {
            $_.Name -eq 'WindowsSandboxRemoteSession.exe' -and
            $_.CommandLine -and
            $_.CommandLine.IndexOf($configuration, [StringComparison]::OrdinalIgnoreCase) -lt 0
        })
    if ($otherSessions.Count -gt 0) {
        throw 'A different Windows Sandbox is active; refusing to clean this run.'
    }
    if ($matchingSessions.Count -eq 0 -and $activeProcesses.Count -gt 0) {
        throw 'Windows Sandbox processes are active but are not associated with this run.'
    }

    $action = 'Close this run''s Windows Sandbox, remove staged inputs and configuration, and preserve output reports'
    if (-not $PSCmdlet.ShouldProcess($runPath, $action)) {
        [pscustomobject]@{
            RunDirectory = $runPath
            Status = 'NotPerformed'
            ReportsPath = $outputPath
        }
        return
    }

    foreach ($session in $matchingSessions) {
        $currentSession = Get-CimInstance -ClassName Win32_Process -Filter "ProcessId = $($session.ProcessId)"
        if (-not $currentSession -or $currentSession.Name -ne 'WindowsSandboxRemoteSession.exe' -or
            -not $currentSession.CommandLine -or
            $currentSession.CommandLine.IndexOf($configuration, [StringComparison]::OrdinalIgnoreCase) -lt 0) {
            throw 'The matching Sandbox process changed before it could be closed.'
        }
        Stop-Process -Id $session.ProcessId -Force -ErrorAction Stop
    }

    $deadline = [DateTime]::UtcNow.AddSeconds($TimeoutSeconds)
    do {
        $remainingProcesses = @(Get-Process -Name $sandboxProcessNames -ErrorAction SilentlyContinue)
        if ($remainingProcesses.Count -eq 0) {
            break
        }
        if ([DateTime]::UtcNow -ge $deadline) {
            throw 'Windows Sandbox did not shut down before the timeout; staged files and lock were preserved.'
        }
        Start-Sleep -Seconds 1
    } while ($true)

    $removedPaths = @()
    if (Test-Path -LiteralPath $inputPath -PathType Container) {
        $inputItem = Get-Item -LiteralPath $inputPath -Force
        if (($inputItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
            throw 'The staged input directory cannot be a reparse point.'
        }
        Remove-Item -LiteralPath $inputPath -Recurse -Force -ErrorAction Stop
        $removedPaths += $inputPath
    }
    if (Test-Path -LiteralPath $configuration -PathType Leaf) {
        $configurationItem = Get-Item -LiteralPath $configuration -Force
        if (($configurationItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
            throw 'The Sandbox configuration cannot be a reparse point.'
        }
        Remove-Item -LiteralPath $configuration -Force -ErrorAction Stop
        $removedPaths += $configuration
    }
    foreach ($path in $lockPaths) {
        Remove-KlipSandboxRunLock -LockPath $path -RunDirectory $runPath
    }

    [pscustomobject]@{
        RunDirectory = $runPath
        Status = 'Cleaned'
        RemovedPaths = $removedPaths
        LockReleased = ($lockPaths.Count -gt 0)
        ReportsPath = $outputPath
    }
}
