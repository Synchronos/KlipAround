param(
    [Parameter(Mandatory)]
    [ValidateSet('sender', 'receiver')]
    [string]$Role,

    [Parameter(Mandatory)]
    [string]$Manifest,

    [Parameter(Mandatory)]
    [string]$SessionId,

    [Parameter(Mandatory)]
    [string]$Path,

    [Parameter(Mandatory)]
    [string]$Marker,

    [Parameter(Mandatory)]
    [ValidateSet('compressed', 'raw')]
    [string]$Mode
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
Import-Module $Manifest -Force -ErrorAction Stop
if ($Role -eq 'sender') {
    & (Get-Module KlipAround) {
        param($MarkerPath)
        $script:rdpBlockMarker = $MarkerPath
        $script:rdpOriginalDataBlock = ${function:New-KlipAroundDataBlock}
        function script:New-KlipAroundDataBlock {
            [CmdletBinding()]
            param([int]$Sequence, [byte[]]$Bytes, [string]$ChecksumAlgorithm, [switch]$UseCompression)
            $block = & $script:rdpOriginalDataBlock @PSBoundParameters
            $kind = if ($block.ContainsKey('Encoding')) { [string]$block.Encoding } else { 'raw' }
            Add-Content -LiteralPath $script:rdpBlockMarker -Value $kind
            return $block
        }
    } $Marker
    Send-KlipAround -Path $Path -SessionId $SessionId -BlockSize 4096 -WindowSize 1 -TimeoutSeconds 30 -NoCompression:($Mode -eq 'raw') -PassThru | Out-Null
}
else {
    Receive-KlipAround -DestinationPath $Path -SessionId $SessionId -TimeoutSeconds 30 -NoCompression:($Mode -eq 'raw') -PassThru | Out-Null
}
