$script:KlipAroundZstandardApiTypes = $null

function Get-KlipAroundZstandardAssetFramework {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateSet('Desktop', 'Core')]
        [string]$Edition,

        [Parameter(Mandatory)]
        [version]$RuntimeVersion
    )

    if ($Edition -eq 'Desktop' -and $RuntimeVersion.Major -eq 4 -and
        $RuntimeVersion -ge [version]'4.6.2') {
        return 'net462'
    }

    if ($Edition -eq 'Core') {
        if ($RuntimeVersion.Major -ge 5 -and $RuntimeVersion.Major -le 11) {
            $assetMajor = [Math]::Min($RuntimeVersion.Major, 9)
            return "net$assetMajor.0"
        }
    }

    throw "Unsupported Zstandard runtime: $Edition $RuntimeVersion."
}

function Get-KlipAroundZstandardRuntimeVersion {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateSet('Desktop', 'Core')]
        [string]$Edition,

        [Parameter(Mandatory)]
        [string]$FrameworkDescription
    )

    $prefix = if ($Edition -eq 'Desktop') { '\.NET Framework' } else { '\.NET(?: Core)?' }
    $pattern = '^' + $prefix + '\s+(?<version>\d+\.\d+(?:\.\d+){0,2})(?:[-+\s].*)?$'
    $version = $null
    if ($FrameworkDescription -notmatch $pattern -or
        -not [version]::TryParse($Matches.version, [ref]$version)) {
        throw "Unsupported $Edition runtime description: '$FrameworkDescription'."
    }

    return $version
}

function Get-KlipAroundCurrentZstandardAssetFramework {
    [CmdletBinding()]
    param()

    $edition = [string]$PSVersionTable.PSEdition
    $description = [System.Runtime.InteropServices.RuntimeInformation]::FrameworkDescription
    $version = Get-KlipAroundZstandardRuntimeVersion -Edition $edition -FrameworkDescription $description
    return Get-KlipAroundZstandardAssetFramework -Edition $edition -RuntimeVersion $version
}

function Test-KlipAroundZstandardRawOnlyFallback {
    [CmdletBinding()]
    param(
        [Parameter()]
        [ValidateSet('Desktop', 'Core')]
        [string]$Edition,

        [Parameter()]
        [version]$RuntimeVersion
    )

    if (-not $PSBoundParameters.ContainsKey('Edition')) {
        $Edition = [string]$PSVersionTable.PSEdition
    }
    if (-not $PSBoundParameters.ContainsKey('RuntimeVersion')) {
        $description = [System.Runtime.InteropServices.RuntimeInformation]::FrameworkDescription
        $RuntimeVersion = Get-KlipAroundZstandardRuntimeVersion -Edition $Edition -FrameworkDescription $description
    }

    return $Edition -eq 'Core' -and $RuntimeVersion.Major -eq 3 -and $RuntimeVersion.Minor -eq 1
}

function Assert-KlipAroundZstandardDependencyPaths {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$AssetDirectory
    )

    foreach ($dependencyName in @(
            'System.Buffers.dll',
            'System.Numerics.Vectors.dll',
            'System.Runtime.CompilerServices.Unsafe.dll',
            'System.Memory.dll',
            'System.Threading.Tasks.Extensions.dll'
        )) {
        $dependencyPath = Join-Path $AssetDirectory $dependencyName
        if (Test-Path -LiteralPath $dependencyPath -PathType Leaf) {
            $resolvedDependencyPath = [IO.Path]::GetFullPath($dependencyPath)
            $dependencyAssemblyName = [IO.Path]::GetFileNameWithoutExtension($dependencyName)
            foreach ($loadedDependency in [AppDomain]::CurrentDomain.GetAssemblies() |
                    Where-Object { $_.GetName().Name -eq $dependencyAssemblyName }) {
                if ([IO.Path]::GetFullPath($loadedDependency.Location) -ne $resolvedDependencyPath) {
                    throw "A conflicting $dependencyAssemblyName assembly is already loaded from '$($loadedDependency.Location)'."
                }
            }
        }
    }
}

function Get-KlipAroundZstandardApiTypes {
    [CmdletBinding()]
    param()

    if ($null -ne $script:KlipAroundZstandardApiTypes) {
        return $script:KlipAroundZstandardApiTypes
    }

    $moduleRoot = Split-Path -Path $PSScriptRoot -Parent
    $assetFramework = Get-KlipAroundCurrentZstandardAssetFramework
    $assetDirectory = Join-Path (Join-Path $moduleRoot 'lib') $assetFramework
    $assemblyPath = Join-Path $assetDirectory 'ZstdSharp.dll'
    if (-not (Test-Path -LiteralPath $assemblyPath -PathType Leaf)) {
        throw "The Zstandard runtime asset '$assemblyPath' is missing."
    }

    $resolvedAssemblyPath = [IO.Path]::GetFullPath($assemblyPath)
    $loadedAssembly = @(
        [AppDomain]::CurrentDomain.GetAssemblies() |
            Where-Object { $_.GetName().Name -eq 'ZstdSharp' }
    )
    foreach ($assembly in $loadedAssembly) {
        if ($assembly.GetName().Version.ToString() -ne '0.9.1.0' -or
            [IO.Path]::GetFullPath($assembly.Location) -ne $resolvedAssemblyPath) {
            throw "A conflicting ZstdSharp assembly is already loaded from '$($assembly.Location)'."
        }
    }

    Assert-KlipAroundZstandardDependencyPaths -AssetDirectory $assetDirectory
    foreach ($dependencyName in @(
            'System.Buffers.dll',
            'System.Numerics.Vectors.dll',
            'System.Runtime.CompilerServices.Unsafe.dll',
            'System.Memory.dll',
            'System.Threading.Tasks.Extensions.dll'
        )) {
        $dependencyPath = Join-Path $assetDirectory $dependencyName
        if (Test-Path -LiteralPath $dependencyPath -PathType Leaf) {
            [void][Reflection.Assembly]::LoadFrom([IO.Path]::GetFullPath($dependencyPath))
        }
    }

    if ($loadedAssembly.Count -gt 0) {
        $assembly = $loadedAssembly[0]
    }
    else {
        $assembly = [Reflection.Assembly]::LoadFrom($resolvedAssemblyPath)
    }
    if ($assembly.GetName().Version.ToString() -ne '0.9.1.0' -or
        [IO.Path]::GetFullPath($assembly.Location) -ne $resolvedAssemblyPath) {
        throw "Zstandard loaded from an unexpected assembly: '$($assembly.Location)'."
    }

    Assert-KlipAroundZstandardDependencyPaths -AssetDirectory $assetDirectory

    $script:KlipAroundZstandardApiTypes = [pscustomobject]@{
        Compressor   = $assembly.GetType('ZstdSharp.Compressor', $true)
        Decompressor = $assembly.GetType('ZstdSharp.Decompressor', $true)
    }
    return $script:KlipAroundZstandardApiTypes
}

function Get-KlipAroundZstandardFrameHeader {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [byte[]]$CompressedBytes
    )

    if ($CompressedBytes.Length -lt 4 -or
        $CompressedBytes[0] -ne 0x28 -or $CompressedBytes[1] -ne 0xB5 -or
        $CompressedBytes[2] -ne 0x2F -or $CompressedBytes[3] -ne 0xFD) {
        throw 'Zstandard input does not start with a standard data-frame magic number.'
    }
    if ($CompressedBytes.Length -lt 5) {
        throw 'Zstandard frame header is truncated before its descriptor.'
    }

    $descriptor = [int]$CompressedBytes[4]
    if (($descriptor -band 0x14) -ne 0) {
        throw 'Zstandard frame header sets a reserved or unused bit.'
    }
    $contentSizeFlag = ($descriptor -shr 6) -band 3
    $singleSegment = ($descriptor -band 0x20) -ne 0
    $dictionaryIdFlag = $descriptor -band 3
    $offset = 5
    $windowSize = [uint64]0

    if (-not $singleSegment) {
        if ($offset -ge $CompressedBytes.Length) {
            throw 'Zstandard frame header is truncated before its window descriptor.'
        }
        $windowDescriptor = [int]$CompressedBytes[$offset]
        $offset++
        $windowLog = 10 + ($windowDescriptor -shr 3)
        if ($windowLog -gt 63) {
            throw 'Zstandard frame window size exceeds the supported integer range.'
        }
        $windowBase = [uint64]1 -shl $windowLog
        $windowAdd = ($windowBase -shr 3) * [uint64]($windowDescriptor -band 7)
        $windowSize = $windowBase + $windowAdd
    }

    $dictionaryLength = switch ($dictionaryIdFlag) {
        0 { 0 }
        1 { 1 }
        2 { 2 }
        3 { 4 }
    }
    if (($CompressedBytes.Length - $offset) -lt $dictionaryLength) {
        throw 'Zstandard frame header is truncated in its dictionary identifier.'
    }
    $dictionaryId = [uint64]0
    for ($index = 0; $index -lt $dictionaryLength; $index++) {
        $dictionaryId = $dictionaryId -bor ([uint64]$CompressedBytes[$offset + $index] -shl (8 * $index))
    }
    $offset += $dictionaryLength
    if ($dictionaryId -ne 0) {
        throw 'Zstandard dictionaries are not supported.'
    }

    $contentSizeLength = switch ($contentSizeFlag) {
        0 { if ($singleSegment) { 1 } else { 0 } }
        1 { 2 }
        2 { 4 }
        3 { 8 }
    }
    if (($CompressedBytes.Length - $offset) -lt $contentSizeLength) {
        throw 'Zstandard frame header is truncated in its content size.'
    }
    $contentSize = [uint64]::MaxValue
    if ($contentSizeLength -gt 0) {
        $contentSize = [uint64]0
        for ($index = 0; $index -lt $contentSizeLength; $index++) {
            $contentSize = $contentSize -bor ([uint64]$CompressedBytes[$offset + $index] -shl (8 * $index))
        }
        if ($contentSizeFlag -eq 1) {
            $contentSize += 256
        }
        if ($singleSegment) {
            $windowSize = $contentSize
        }
    }

    return [pscustomobject]@{
        WindowSize     = $windowSize
        ContentSize    = $contentSize
        DictionaryId   = $dictionaryId
        HeaderLength   = $offset + $contentSizeLength
        ChecksumFlag   = ($descriptor -band 0x08) -ne 0
        SingleSegment  = $singleSegment
    }
}

function Get-KlipAroundZstandardFrameCompressedSize {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [byte[]]$CompressedBytes,

        [Parameter(Mandatory)]
        [pscustomobject]$FrameHeader
    )

    $offset = $FrameHeader.HeaderLength
    if ($offset -gt $CompressedBytes.Length) {
        throw 'Zstandard frame header exceeds the compressed input.'
    }

    do {
        if (($CompressedBytes.Length - $offset) -lt 3) {
            throw 'Zstandard frame is truncated before its block header.'
        }

        $blockHeader = [int]$CompressedBytes[$offset] -bor
            ([int]$CompressedBytes[$offset + 1] -shl 8) -bor
            ([int]$CompressedBytes[$offset + 2] -shl 16)
        $offset += 3
        $lastBlock = ($blockHeader -band 1) -ne 0
        $blockType = ($blockHeader -shr 1) -band 3
        $blockSize = $blockHeader -shr 3
        if ($blockType -eq 3) {
            throw 'Zstandard frame contains a reserved block type.'
        }

        $payloadSize = if ($blockType -eq 1) { 1 } else { $blockSize }
        if ($payloadSize -gt ($CompressedBytes.Length - $offset)) {
            throw 'Zstandard frame is truncated in its block payload.'
        }
        $offset += $payloadSize
    } while (-not $lastBlock)

    if ($FrameHeader.ChecksumFlag) {
        if (($CompressedBytes.Length - $offset) -lt 4) {
            throw 'Zstandard frame is truncated in its checksum.'
        }
        $offset += 4
    }

    return $offset
}

function Compress-KlipAroundZstandardBytes {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [byte[]]$Bytes
    )

    if ($Bytes.Length -gt 1048576) {
        throw "Zstandard input exceeds the maximum block size of 1048576 bytes."
    }

    $apiTypes = Get-KlipAroundZstandardApiTypes
    $compressor = $null
    try {
        $compressor = [Activator]::CreateInstance($apiTypes.Compressor, [object[]]@(3))
        $destinationLength = $Bytes.Length + ($Bytes.Length -shr 8)
        if ($Bytes.Length -lt 131072) {
            $destinationLength += ((131072 - $Bytes.Length) -shr 11)
        }
        $destination = [byte[]]::new([Math]::Max(1, $destinationLength))
        $arguments = [object[]]::new(6)
        $arguments.SetValue($Bytes, 0)
        $arguments.SetValue(0, 1)
        $arguments.SetValue($Bytes.Length, 2)
        $arguments.SetValue($destination, 3)
        $arguments.SetValue(0, 4)
        $arguments.SetValue($destination.Length, 5)
        $wrapMethod = $apiTypes.Compressor.GetMethod(
            'Wrap', [type[]]@([byte[]], [int], [int], [byte[]], [int], [int]))
        $compressedLength = [int]$wrapMethod.Invoke($compressor, $arguments)
        if ($compressedLength -lt 1 -or $compressedLength -gt $destination.Length) {
            throw "Zstandard produced an unsupported frame length of $compressedLength bytes."
        }

        $compressedBytes = [byte[]]::new($compressedLength)
        [Array]::Copy($destination, $compressedBytes, $compressedLength)
        return ,$compressedBytes
    }
    finally {
        if ($null -ne $compressor) {
            $compressor.Dispose()
        }
    }
}

function Expand-KlipAroundZstandardBytes {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [byte[]]$CompressedBytes,

        [Parameter(Mandatory)]
        [ValidateRange(0, 1048576)]
        [int]$ExpectedLength
    )

    if ($CompressedBytes.Length -gt 1048576) {
        throw 'Zstandard input exceeds the maximum compressed block size.'
    }

    $frameHeader = Get-KlipAroundZstandardFrameHeader -CompressedBytes $CompressedBytes
    if ($frameHeader.WindowSize -gt 1048576) {
        throw "Zstandard frame window size $($frameHeader.WindowSize) exceeds the 1048576-byte limit."
    }
    if ($frameHeader.ContentSize -ne [uint64]::MaxValue -and
        $frameHeader.ContentSize -ne [uint64]$ExpectedLength) {
        throw 'Zstandard frame content size does not match the declared block length.'
    }
    if ($frameHeader.WindowSize -eq 0 -and $ExpectedLength -ne 0) {
        throw 'Zstandard frame has an invalid zero-byte window.'
    }
    $frameSize = Get-KlipAroundZstandardFrameCompressedSize -CompressedBytes $CompressedBytes -FrameHeader $frameHeader
    if ($frameSize -ne $CompressedBytes.Length) {
        throw 'Zstandard input must contain exactly one complete frame.'
    }

    $apiTypes = Get-KlipAroundZstandardApiTypes
    $decompressor = $null
    try {
        $decompressor = [Activator]::CreateInstance($apiTypes.Decompressor)
        $output = [byte[]]::new($ExpectedLength + 1)
        $arguments = [object[]]::new(6)
        $arguments.SetValue($CompressedBytes, 0)
        $arguments.SetValue(0, 1)
        $arguments.SetValue($CompressedBytes.Length, 2)
        $arguments.SetValue($output, 3)
        $arguments.SetValue(0, 4)
        $arguments.SetValue($output.Length, 5)
        $unwrapMethod = $apiTypes.Decompressor.GetMethod(
            'Unwrap', [type[]]@([byte[]], [int], [int], [byte[]], [int], [int]))
        $decodedLength = [int]$unwrapMethod.Invoke($decompressor, $arguments)
        if ($decodedLength -ne $ExpectedLength) {
            throw "Zstandard decoded $decodedLength bytes; expected $ExpectedLength."
        }

        $decodedBytes = [byte[]]::new($ExpectedLength)
        if ($ExpectedLength -gt 0) {
            [Array]::Copy($output, $decodedBytes, $ExpectedLength)
        }
        return ,$decodedBytes
    }
    finally {
        if ($null -ne $decompressor) {
            $decompressor.Dispose()
        }
    }
}

function Select-KlipAroundDataBlockRepresentation {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [System.Collections.IDictionary]$RawBlock,

        [Parameter(Mandatory)]
        [System.Collections.IDictionary]$CompressedBlock
    )

    $rawJson = $RawBlock | ConvertTo-Json -Depth 20 -Compress
    $compressedJson = $CompressedBlock | ConvertTo-Json -Depth 20 -Compress
    $rawSize = [Text.Encoding]::UTF8.GetByteCount($rawJson)
    $compressedSize = [Text.Encoding]::UTF8.GetByteCount($compressedJson)
    if ($compressedSize -lt $rawSize) {
        return $CompressedBlock
    }

    return $RawBlock
}

function Select-KlipAroundEncodedDataBlock {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [System.Collections.IDictionary]$RawBlock,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [byte[]]$CompressedBytes
    )

    $compressedBlock = @{}
    foreach ($key in $RawBlock.Keys) {
        $compressedBlock[$key] = $RawBlock[$key]
    }
    $compressedBlock.Data = [Convert]::ToBase64String($CompressedBytes)
    $compressedBlock.Encoding = 'zstd'
    $compressedBlock.CompressedLength = $CompressedBytes.Length
    return Select-KlipAroundDataBlockRepresentation -RawBlock $RawBlock -CompressedBlock $compressedBlock
}
