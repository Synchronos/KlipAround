param([switch]$RunGuest)

$ErrorActionPreference = 'Stop'
$inputPath = Join-Path $env:USERPROFILE 'Desktop\KlipAroundInput'
$outputPath = Join-Path $env:USERPROFILE 'Desktop\KlipAroundOutput'
. (Join-Path $inputPath 'WindowsSandboxRdpCommon.ps1')
$settings = Get-Content -LiteralPath (Join-Path $inputPath 'settings.json') -Raw | ConvertFrom-Json
$failurePath = Join-Path $outputPath 'rdp-failed.json'

if (-not $RunGuest) {
    try {
        $exe = if ($settings.Portable) { Join-Path $inputPath 'runtime\pwsh.exe' } else { Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe' }
        $process = Start-Process -FilePath $exe -ArgumentList @('-NoLogo', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"", '-RunGuest') -Wait -PassThru
        if ($process.ExitCode -ne 0 -and -not (Test-Path -LiteralPath $failurePath)) {
            throw 'RDP guest process exited without reporting a failure.'
        }
    }
    catch {
        if (-not (Test-Path -LiteralPath $failurePath)) {
            Write-KlipSandboxJson -Path $failurePath -Value @{ Status = 'Failed'; Phase = 'startup' }
        }
        throw
    }
    return
}

$phase = 'startup'
$endpointProcess = $null
try {
    if ($PSVersionTable.PSVersion.ToString() -ne $settings.ExpectedVersion) {
        throw 'Unexpected guest PowerShell version.'
    }
    Test-ModuleManifest -Path (Join-Path $inputPath 'project\KlipAround.psd1') | Out-Null
    $work = Join-Path $env:TEMP ('kliparound-rdp-' + [guid]::NewGuid().ToString('N'))
    [void](New-Item -ItemType Directory -Path $work)
    $source = Join-Path $work 'source.bin'
    [IO.File]::WriteAllBytes($source, [Text.Encoding]::ASCII.GetBytes(('synthetic-data-' * 1500)))
    $sourceHash = (Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash
    Write-KlipSandboxJson -Path (Join-Path $outputPath 'rdp-ready.json') -Value @{
        Status = 'Ready'
        PowerShellVersion = $PSVersionTable.PSVersion.ToString()
        RuntimeSHA256 = (Get-FileHash -LiteralPath (Get-Process -Id $PID).Path -Algorithm SHA256).Hash
    }
    for ($sequence = 1; ; $sequence++) {
        $commandPath = Join-Path $outputPath "command-$sequence.json"
        Wait-KlipSandboxFile -Path $commandPath -Deadline ([DateTime]::UtcNow.AddMinutes(10))
        $command = Get-Content -LiteralPath $commandPath -Raw | ConvertFrom-Json
        $donePath = Join-Path $outputPath "done-$sequence.json"
        $phase = [string]$command.Action
        switch ($command.Action) {
            'quit' {
                Write-KlipSandboxJson -Path $donePath -Value @{ Status = 'Passed' }
                return
            }
            'probe-receive' {
                $deadline = [DateTime]::UtcNow.AddSeconds(30)
                do {
                    $value = Get-Clipboard -Raw -ErrorAction Stop
                    if ($value -eq $command.Token) { break }
                    Start-Sleep -Milliseconds 500
                } while ([DateTime]::UtcNow -lt $deadline)
                if ($value -ne $command.Token) { throw 'Host-to-guest clipboard probe timed out.' }
                Write-KlipSandboxJson -Path $donePath -Value @{ Status = 'Passed' }
            }
            'probe-send' {
                Set-Clipboard -Value $command.Token -ErrorAction Stop
                Write-KlipSandboxJson -Path $donePath -Value @{ Status = 'Passed' }
            }
            'transfer' {
                if ($command.Mode -notin @('raw', 'compressed') -or $command.Role -notin @('sender', 'receiver') -or
                    $command.SessionId -notmatch '^[a-f0-9]{32}$') { throw 'Invalid transfer command.' }
                $case = Join-Path $work "case-$sequence"
                [void](New-Item -ItemType Directory -Path $case)
                $endpointPath = if ($command.Role -eq 'sender') { $source } else { $case }
                $endpointProcess = Start-KlipSandboxEndpoint -InputPath $inputPath -Work $case -Role $command.Role -Mode $command.Mode -SessionId $command.SessionId -Path $endpointPath
                if ($command.Role -eq 'receiver') {
                    Start-Sleep -Seconds 4
                    $endpointProcess.Refresh()
                    if ($endpointProcess.HasExited) { throw 'Guest receiver exited before sender startup.' }
                }
                Write-KlipSandboxJson -Path (Join-Path $outputPath "ready-$sequence.json") -Value @{ Status = 'Ready' }
                if (-not $endpointProcess.WaitForExit(180000)) { throw 'Guest endpoint timed out.' }
                if ($null -eq $endpointProcess.ExitCode) { throw 'Guest endpoint exit code is unavailable.' }
                if ($endpointProcess.ExitCode -ne 0) { throw 'Guest endpoint failed.' }
                $hash = if ($command.Role -eq 'sender') { $sourceHash } else { (Get-FileHash -LiteralPath (Join-Path $case 'source.bin') -Algorithm SHA256).Hash }
                $kinds = if ($command.Role -eq 'sender') { @(Get-KlipSandboxBlockKinds -Work $case -Mode $command.Mode) } else { @() }
                Write-KlipSandboxJson -Path $donePath -Value @{ Status = 'Passed'; SHA256 = $hash; BlockKinds = @($kinds) }
                $endpointProcess = $null
            }
            default { throw 'Unknown Sandbox RDP command.' }
        }
    }
}
catch {
    Write-Error -ErrorRecord $_ -ErrorAction Continue
    Write-KlipSandboxJson -Path $failurePath -Value @{ Status = 'Failed'; Phase = $phase }
    exit 1
}
finally {
    if ($null -ne $endpointProcess) {
        $endpointProcess.Refresh()
        if (-not $endpointProcess.HasExited) { Stop-Process -Id $endpointProcess.Id -ErrorAction Stop }
    }
}
