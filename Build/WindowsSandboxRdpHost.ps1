param(
    [Parameter(Mandatory)][string]$InputPath,
    [Parameter(Mandatory)][string]$OutputPath,
    [Parameter(Mandatory)][int]$TimeoutSeconds
)

$ErrorActionPreference = 'Stop'
. (Join-Path $InputPath 'WindowsSandboxRdpCommon.ps1')
$failurePath = Join-Path $OutputPath 'rdp-failed.json'
$overallDeadline = [DateTime]::UtcNow.AddSeconds($TimeoutSeconds)
$sequence = 1
$endpointProcess = $null
$work = Join-Path $env:TEMP ('kliparound-rdp-host-' + [guid]::NewGuid().ToString('N'))
[void](New-Item -ItemType Directory -Path $work)

function Get-RdpDeadline {
    param([int]$Seconds)
    $deadline = [DateTime]::UtcNow.AddSeconds($Seconds)
    if ($deadline -gt $overallDeadline) { return $overallDeadline }
    return $deadline
}

function Send-RdpCommand {
    param([hashtable]$Command)
    $number = $script:sequence
    Write-KlipSandboxJson -Path (Join-Path $OutputPath "command-$number.json") -Value $Command
    $script:sequence++
    return $number
}

function Receive-RdpResult {
    param([int]$Number, [string]$Name = 'done', [int]$Timeout = 180)
    $path = Join-Path $OutputPath "$Name-$Number.json"
    Wait-KlipSandboxFile -Path $path -FailurePath $failurePath -Deadline (Get-RdpDeadline $Timeout)
    $result = Get-Content -LiteralPath $path -Raw | ConvertFrom-Json
    if ($result.Status -notin @('Ready', 'Passed')) { throw 'Sandbox RDP operation failed.' }
    return $result
}

$phase = 'startup'
$quitSent = $false
try {
    $readyPath = Join-Path $OutputPath 'rdp-ready.json'
    Wait-KlipSandboxFile -Path $readyPath -FailurePath $failurePath -Deadline $overallDeadline
    $guest = Get-Content -LiteralPath $readyPath -Raw | ConvertFrom-Json
    if ($guest.Status -ne 'Ready') { throw 'Sandbox RDP guest did not become ready.' }

    $phase = 'clipboard-probes'
    $token = 'kliparound-probe-' + [guid]::NewGuid().ToString('N')
    Set-Clipboard -Value $token -ErrorAction Stop
    $number = Send-RdpCommand @{ Action = 'probe-receive'; Token = $token }
    $null = Receive-RdpResult -Number $number -Timeout 45
    $token = 'kliparound-probe-' + [guid]::NewGuid().ToString('N')
    $number = Send-RdpCommand @{ Action = 'probe-send'; Token = $token }
    $null = Receive-RdpResult -Number $number -Timeout 45
    $probeDeadline = Get-RdpDeadline 30
    do {
        $value = Get-Clipboard -Raw -ErrorAction Stop
        if ($value -eq $token) { break }
        Start-Sleep -Milliseconds 500
    } while ([DateTime]::UtcNow -lt $probeDeadline)
    if ($value -ne $token) { throw 'Guest-to-host clipboard probe timed out.' }

    $source = Join-Path $work 'source.bin'
    [IO.File]::WriteAllBytes($source, [Text.Encoding]::ASCII.GetBytes(('synthetic-data-' * 1500)))
    $sourceHash = (Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash
    $transfers = @()
    foreach ($direction in @('host-to-guest', 'guest-to-host')) {
        foreach ($mode in @('raw', 'compressed')) {
            $phase = "$direction-$mode"
            $case = Join-Path $work $phase
            [void](New-Item -ItemType Directory -Path $case)
            $session = [guid]::NewGuid().ToString('N')
            $hostRole = if ($direction -eq 'host-to-guest') { 'sender' } else { 'receiver' }
            $guestRole = if ($hostRole -eq 'sender') { 'receiver' } else { 'sender' }
            if ($hostRole -eq 'receiver') {
                $endpointProcess = Start-KlipSandboxEndpoint -InputPath $InputPath -Work $case -Role receiver -Mode $mode -SessionId $session -Path $case
                Start-Sleep -Seconds 4
                $endpointProcess.Refresh()
                if ($endpointProcess.HasExited) { throw 'Host receiver exited before sender startup.' }
            }
            $number = Send-RdpCommand @{ Action = 'transfer'; Role = $guestRole; Mode = $mode; SessionId = $session }
            $null = Receive-RdpResult -Number $number -Name 'ready'
            if ($hostRole -eq 'sender') {
                $endpointProcess = Start-KlipSandboxEndpoint -InputPath $InputPath -Work $case -Role sender -Mode $mode -SessionId $session -Path $source
            }
            $remaining = [int][Math]::Max(0, ((Get-RdpDeadline 180) - [DateTime]::UtcNow).TotalMilliseconds)
            if (-not $endpointProcess.WaitForExit($remaining)) { throw 'Host endpoint timed out.' }
            if ($null -eq $endpointProcess.ExitCode) { throw 'Host endpoint exit code is unavailable.' }
            if ($endpointProcess.ExitCode -ne 0) { throw 'Host endpoint failed.' }
            $endpointProcess = $null
            $peer = Receive-RdpResult -Number $number
            $hostHash = if ($hostRole -eq 'sender') { $sourceHash } else { (Get-FileHash -LiteralPath (Join-Path $case 'source.bin') -Algorithm SHA256).Hash }
            if ($hostHash -ne $peer.SHA256 -or $hostHash -ne $sourceHash) {
                throw 'RDP transfer hash mismatch.'
            }
            $kinds = if ($hostRole -eq 'sender') { @(Get-KlipSandboxBlockKinds -Work $case -Mode $mode) } else { @($peer.BlockKinds) }
            if ($kinds.Count -eq 0 -or ($mode -eq 'raw' -and @($kinds | Where-Object { $_ -ne 'raw' }).Count -gt 0) -or
                ($mode -eq 'compressed' -and @($kinds | Where-Object { $_ -eq 'zstd' }).Count -eq 0)) {
                throw 'RDP transfer encoding mismatch.'
            }
            $transfers += @{ Direction = $direction; Mode = $mode; SHA256 = $hostHash; BlockKinds = @($kinds); Status = 'Passed' }
            Write-Host "PASS $direction $mode"
        }
    }
    $phase = 'shutdown'
    $number = Send-RdpCommand @{ Action = 'quit' }
    $quitSent = $true
    $null = Receive-RdpResult -Number $number -Timeout 30
    $summary = @{
        Status = 'Passed'
        HostPowerShellVersion = $PSVersionTable.PSVersion.ToString()
        GuestPowerShellVersion = $guest.PowerShellVersion
        GuestRuntimeSHA256 = $guest.RuntimeSHA256
        ClipboardProbes = 'Passed in both directions'
        Transfers = @($transfers)
    }
    Write-KlipSandboxJson -Path (Join-Path $OutputPath 'rdp-result.json') -Value $summary
    $summary
}
catch {
    Write-KlipSandboxJson -Path (Join-Path $OutputPath 'rdp-result.json') -Value @{ Status = 'Failed'; Phase = $phase }
    throw
}
finally {
    if ($null -ne $endpointProcess) {
        $endpointProcess.Refresh()
        if (-not $endpointProcess.HasExited) {
            Stop-Process -Id $endpointProcess.Id -ErrorAction Stop
            $endpointProcess.WaitForExit()
        }
    }
    if (-not $quitSent) {
        $null = Send-RdpCommand @{ Action = 'quit' }
    }
    if (Test-Path -LiteralPath $work -PathType Container) {
        Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction Stop
    }
}
