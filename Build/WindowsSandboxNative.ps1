param([Parameter(Mandatory)][string]$InputPath)

$ErrorActionPreference = 'Stop'
$runtime = (Get-Process -Id $PID).Path
$manifest = Join-Path $InputPath 'project\KlipAround.psd1'
$endpoint = Join-Path $InputPath 'RdpClipboardEndpoint.ps1'
$work = Join-Path $env:TEMP ('kliparound-native-' + [guid]::NewGuid().ToString('N'))
[void](New-Item -ItemType Directory -Path $work)
$source = Join-Path $work 'source.bin'
[IO.File]::WriteAllBytes($source, [Text.Encoding]::ASCII.GetBytes(('synthetic-data-' * 1500)))
$sourceHash = (Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash

foreach ($mode in @('raw', 'compressed')) {
    $target = Join-Path $work $mode
    [void](New-Item -ItemType Directory -Path $target)
    $marker = Join-Path $work "$mode-marker.txt"
    $session = [guid]::NewGuid().ToString('N')
    $receiver = $null
    $sender = $null
    try {
        $common = "-NoLogo -NoProfile -ExecutionPolicy Bypass -File `"$endpoint`" -Manifest `"$manifest`" -SessionId $session -Marker `"$marker`" -Mode $mode"
        $receiver = Start-Process -FilePath $runtime -ArgumentList "$common -Role receiver -Path `"$target`"" -PassThru -RedirectStandardOutput (Join-Path $work "$mode-receiver.out") -RedirectStandardError (Join-Path $work "$mode-receiver.err")
        # Retain handles so older PowerShell can read exit codes after a process exits.
        $null = $receiver.Handle
        Start-Sleep -Seconds 4
        $receiver.Refresh()
        if ($receiver.HasExited) { throw "Native $mode receiver exited before sender startup." }
        $sender = Start-Process -FilePath $runtime -ArgumentList "$common -Role sender -Path `"$source`"" -PassThru -RedirectStandardOutput (Join-Path $work "$mode-sender.out") -RedirectStandardError (Join-Path $work "$mode-sender.err")
        $null = $sender.Handle
        $deadline = [DateTime]::UtcNow.AddSeconds(180)
        foreach ($endpointInfo in @(@{ Role = 'sender'; Process = $sender }, @{ Role = 'receiver'; Process = $receiver })) {
            $process = $endpointInfo.Process
            $remaining = [int][Math]::Max(0, ($deadline - [DateTime]::UtcNow).TotalMilliseconds)
            if (-not $process.WaitForExit($remaining)) { throw "Native $mode transfer timed out." }
            if ($null -eq $process.ExitCode) { throw "Native $mode $($endpointInfo.Role) endpoint exit code is unavailable." }
            if ($process.ExitCode -ne 0) { throw "Native $mode $($endpointInfo.Role) endpoint failed with exit code $($process.ExitCode)." }
        }
        $destinationHash = (Get-FileHash -LiteralPath (Join-Path $target 'source.bin') -Algorithm SHA256).Hash
        if ($sourceHash -ne $destinationHash) { throw "Native $mode transfer hash mismatch." }
        $blocks = @(Get-Content -LiteralPath $marker)
        if ($blocks.Count -eq 0 -or
            ($mode -eq 'raw' -and @($blocks | Where-Object { $_ -ne 'raw' }).Count -gt 0) -or
            ($mode -eq 'compressed' -and @($blocks | Where-Object { $_ -eq 'zstd' }).Count -eq 0)) {
            throw "Native $mode transfer encoding mismatch."
        }
        [pscustomobject]@{ Mode = $mode; SHA256 = $sourceHash; Blocks = $blocks.Count; Status = 'Passed' }
    }
    finally {
        foreach ($process in @($sender, $receiver)) {
            if ($null -ne $process) {
                $process.Refresh()
                if (-not $process.HasExited) {
                    Stop-Process -Id $process.Id -ErrorAction Stop
                }
            }
        }
    }
}
