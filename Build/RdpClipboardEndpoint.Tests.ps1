Describe 'RDP clipboard endpoint fixture' {
    BeforeAll {
        $endpoint = Join-Path $PSScriptRoot 'RdpClipboardEndpoint.ps1'
    }

    BeforeEach {
        $caseDirectory = Join-Path $TestDrive ([guid]::NewGuid().ToString())
        New-Item -ItemType Directory -Path $caseDirectory | Out-Null
        $module = Join-Path $caseDirectory 'KlipAround.psm1'
        $marker = Join-Path $caseDirectory 'blocks.txt'
        $receiverResult = Join-Path $caseDirectory 'receiver.txt'
        Remove-Module KlipAround -Force -ErrorAction SilentlyContinue
        @'
function New-KlipAroundDataBlock {
    param([int]$Sequence, [byte[]]$Bytes, [string]$ChecksumAlgorithm, [switch]$UseCompression)
    if ($UseCompression) { return @{ Encoding = 'zstd' } }
    return @{}
}
function Send-KlipAround {
    param($Path, $SessionId, $BlockSize, $WindowSize, $TimeoutSeconds, [switch]$NoCompression, [switch]$PassThru)
    New-KlipAroundDataBlock -Sequence 1 -Bytes ([byte[]]@(1)) -ChecksumAlgorithm SHA256 -UseCompression:(-not $NoCompression)
}
function Receive-KlipAround {
    param($DestinationPath, $SessionId, $TimeoutSeconds, [switch]$NoCompression, [switch]$PassThru)
    $value = if ($NoCompression) { 'raw' } else { 'compressed' }
    [IO.File]::WriteAllText($DestinationPath, $value)
}
Export-ModuleMember -Function Send-KlipAround, Receive-KlipAround
'@ | Set-Content -LiteralPath $module -Encoding UTF8
    }

    AfterEach {
        Remove-Module KlipAround -Force -ErrorAction SilentlyContinue
    }

    It 'records actual sender block encoding for <Mode>' -TestCases @(
        @{ Mode = 'compressed'; Expected = 'zstd' }
        @{ Mode = 'raw'; Expected = 'raw' }
    ) {
        param($Mode, $Expected)
        & $endpoint -Role sender -Manifest $module -SessionId test -Path ignored -Marker $marker -Mode $Mode
        @(Get-Content -LiteralPath $marker) | Should -Be @($Expected)
    }

    It 'passes the requested mode to the receiver for <Mode>' -TestCases @(
        @{ Mode = 'compressed' }
        @{ Mode = 'raw' }
    ) {
        param($Mode)
        & $endpoint -Role receiver -Manifest $module -SessionId test -Path $receiverResult -Marker $marker -Mode $Mode
        [IO.File]::ReadAllText($receiverResult) | Should -Be $Mode
    }

    It 'rejects invalid roles and modes before importing a module' {
        { & $endpoint -Role invalid -Manifest missing -SessionId test -Path ignored -Marker $marker -Mode raw } | Should -Throw
        { & $endpoint -Role sender -Manifest missing -SessionId test -Path ignored -Marker $marker -Mode invalid } | Should -Throw
        Test-Path -LiteralPath $marker | Should -BeFalse
    }
}
