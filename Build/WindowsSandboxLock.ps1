function Get-KlipSandboxMachineLockPath {
    $base = [Environment]::GetFolderPath([Environment+SpecialFolder]::CommonApplicationData)
    if ([string]::IsNullOrWhiteSpace($base)) {
        throw 'The machine-wide application data directory is unavailable.'
    }
    return Join-Path (Join-Path $base 'KlipAround\WindowsSandbox') 'sandbox.lock'
}

function Assert-KlipSandboxLockDirectory {
    param([Parameter(Mandatory)][string]$LockPath)

    $directory = Split-Path -Parent $LockPath
    if (-not (Test-Path -LiteralPath $directory -PathType Container)) {
        throw 'The machine-wide Sandbox lock directory is not provisioned. Ask an administrator to provision it for the trusted test operators.'
    }
    $item = Get-Item -LiteralPath $directory -Force
    if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
        throw 'The machine-wide Sandbox lock directory cannot be a reparse point.'
    }
}

function Get-KlipSandboxRunLock {
    param([Parameter(Mandatory)][string]$LockPath)

    $item = Get-Item -LiteralPath $LockPath -Force -ErrorAction Stop
    if ($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
        throw 'The Sandbox lock must be a regular file, not a directory or reparse point.'
    }
    $info = Get-Content -LiteralPath $LockPath -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
    if (-not $info.RunDirectory) {
        throw 'The Sandbox lock has no run directory; inspect it manually.'
    }
    return $info
}

function New-KlipSandboxRunLock {
    param(
        [Parameter(Mandatory)][string]$LockPath,
        [Parameter(Mandatory)][hashtable]$LockInfo
    )

    Assert-KlipSandboxLockDirectory -LockPath $LockPath
    $temporaryPath = Join-Path (Split-Path -Parent $LockPath) ('.sandbox-lock-' + [guid]::NewGuid().ToString('N') + '.tmp')
    $temporaryCreated = $false
    try {
        $bytes = [Text.UTF8Encoding]::new($false).GetBytes(($LockInfo | ConvertTo-Json -Depth 3))
        $stream = [IO.File]::Open($temporaryPath, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::None)
        $temporaryCreated = $true
        try {
            $stream.Write($bytes, 0, $bytes.Length)
        }
        finally {
            $stream.Dispose()
        }
        try {
            [IO.File]::Move($temporaryPath, $LockPath)
        }
        catch [IO.IOException] {
            if (Test-Path -LiteralPath $LockPath) {
                throw 'Another Windows Sandbox test run owns the machine-wide lock.'
            }
            throw
        }
    }
    finally {
        if ($temporaryCreated -and (Test-Path -LiteralPath $temporaryPath -PathType Leaf)) {
            Remove-Item -LiteralPath $temporaryPath -Force -ErrorAction Stop
        }
    }
}

function Remove-KlipSandboxRunLock {
    param(
        [Parameter(Mandatory)][string]$LockPath,
        [Parameter(Mandatory)][string]$RunDirectory
    )

    $info = Get-KlipSandboxRunLock -LockPath $LockPath
    if ([IO.Path]::GetFullPath($info.RunDirectory) -ine [IO.Path]::GetFullPath($RunDirectory)) {
        throw 'The Sandbox lock belongs to a different or invalid run; refusing to remove it.'
    }
    Remove-Item -LiteralPath $LockPath -Force -ErrorAction Stop
}
