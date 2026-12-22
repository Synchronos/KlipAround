function Write-KlipSandboxJson {
    param([string]$Path, [object]$Value)
    $Value | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath "$Path.tmp" -Encoding UTF8
    Move-Item -LiteralPath "$Path.tmp" -Destination $Path
}

function Wait-KlipSandboxFile {
    param([string]$Path, [string]$FailurePath, [datetime]$Deadline)
    while (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        if ($FailurePath -and (Test-Path -LiteralPath $FailurePath -PathType Leaf)) {
            throw 'Sandbox RDP guest reported a failure.'
        }
        if ([DateTime]::UtcNow -ge $Deadline) { throw 'Sandbox RDP operation timed out.' }
        Start-Sleep -Milliseconds 500
    }
}

function Start-KlipSandboxEndpoint {
    param(
        [string]$InputPath, [string]$Work, [string]$Role,
        [string]$Mode, [string]$SessionId, [string]$Path
    )
    $runtime = (Get-Process -Id $PID).Path
    $endpoint = Join-Path $InputPath 'RdpClipboardEndpoint.ps1'
    $manifest = Join-Path $InputPath 'project\KlipAround.psd1'
    $marker = Join-Path $Work 'marker.txt'
    $arguments = "-NoLogo -NoProfile -ExecutionPolicy Bypass -File `"$endpoint`" -Manifest `"$manifest`" -SessionId $SessionId -Marker `"$marker`" -Mode $Mode -Role $Role -Path `"$Path`""
    $process = Start-Process -FilePath $runtime -ArgumentList $arguments -PassThru `
        -RedirectStandardOutput (Join-Path $Work "$Role.out") `
        -RedirectStandardError (Join-Path $Work "$Role.err")
    $null = $process.Handle
    return $process
}

function Get-KlipSandboxBlockKinds {
    param([string]$Work, [string]$Mode)
    $blocks = @(Get-Content -LiteralPath (Join-Path $Work 'marker.txt') | ForEach-Object { $_.ToString() })
    if ($blocks.Count -eq 0 -or
        ($Mode -eq 'raw' -and @($blocks | Where-Object { $_ -ne 'raw' }).Count -gt 0) -or
        ($Mode -eq 'compressed' -and @($blocks | Where-Object { $_ -notin @('raw', 'zstd') }).Count -gt 0) -or
        ($Mode -eq 'compressed' -and @($blocks | Where-Object { $_ -eq 'zstd' }).Count -eq 0)) {
        throw "RDP $Mode transfer encoding mismatch."
    }
    return @($blocks | Select-Object -Unique)
}
