$moduleManifest = Join-Path -Path $PSScriptRoot -ChildPath '..\KlipAround.psd1'
Import-Module $moduleManifest -Force

Describe 'GZipStream feasibility characterization' {
    BeforeAll {
        function New-GZipFeasibilityBytes {
            param([byte[]]$Bytes)

            $output = [IO.MemoryStream]::new()
            try {
                $compressor = [IO.Compression.GZipStream]::new(
                    $output, [IO.Compression.CompressionMode]::Compress, $true)
                try {
                    $compressor.Write($Bytes, 0, $Bytes.Length)
                }
                finally {
                    $compressor.Dispose()
                }
                return ,$output.ToArray()
            }
            finally {
                $output.Dispose()
            }
        }

        function Expand-GZipFeasibilityBytes {
            param([byte[]]$Bytes)

            $inputStream = [IO.MemoryStream]::new($Bytes)
            $output = [IO.MemoryStream]::new()
            try {
                $decompressor = [IO.Compression.GZipStream]::new(
                    $inputStream, [IO.Compression.CompressionMode]::Decompress, $true)
                try {
                    $decompressor.CopyTo($output)
                    return ,$output.ToArray()
                }
                finally {
                    $decompressor.Dispose()
                }
            }
            finally {
                $inputStream.Dispose()
                $output.Dispose()
            }
        }

        $plain = [Text.Encoding]::UTF8.GetBytes('repeatable data repeatable data repeatable data')
        $compressed = New-GZipFeasibilityBytes -Bytes $plain
    }

    It 'round-trips a complete member' {
        [Convert]::ToBase64String((Expand-GZipFeasibilityBytes -Bytes $compressed)) |
            Should -BeExactly ([Convert]::ToBase64String($plain))
    }

    It 'demonstrates that truncated and trailing data are not rejected by GZipStream alone' {
        $truncated = [byte[]]::new($compressed.Length - 1)
        [Array]::Copy($compressed, $truncated, $truncated.Length)
        $trailing = [byte[]]::new($compressed.Length + 1)
        [Array]::Copy($compressed, $trailing, $compressed.Length)
        $trailing[$compressed.Length] = 123

        foreach ($inputBytes in @($truncated, $trailing)) {
            [Convert]::ToBase64String((Expand-GZipFeasibilityBytes -Bytes $inputBytes)) |
                Should -BeExactly ([Convert]::ToBase64String($plain))
        }
    }

    It 'demonstrates that concatenated members are not rejected by GZipStream alone' {
        $concatenated = [byte[]]::new($compressed.Length * 2)
        [Array]::Copy($compressed, 0, $concatenated, 0, $compressed.Length)
        [Array]::Copy($compressed, 0, $concatenated, $compressed.Length, $compressed.Length)
        $expanded = Expand-GZipFeasibilityBytes -Bytes $concatenated

        ($expanded.Length -eq $plain.Length -or $expanded.Length -eq (2 * $plain.Length)) |
            Should -BeTrue
        [Convert]::ToBase64String($expanded[0..($plain.Length - 1)]) |
            Should -BeExactly ([Convert]::ToBase64String($plain))
    }

    It 'rejects a corrupt GZip trailer' {
        $corrupt = [byte[]]$compressed.Clone()
        $corrupt[$corrupt.Length - 8] = $corrupt[$corrupt.Length - 8] -bxor 1
        { Expand-GZipFeasibilityBytes -Bytes $corrupt } | Should -Throw
    }

    It 'detects output exceeding a limit using bounded reads' {
        $inputStream = [IO.MemoryStream]::new($compressed)
        try {
            $decompressor = [IO.Compression.GZipStream]::new(
                $inputStream, [IO.Compression.CompressionMode]::Decompress, $true)
            try {
                $limit = 8
                $buffer = [byte[]]::new($limit)
                $read = 0
                while ($read -lt $limit) {
                    $count = $decompressor.Read($buffer, $read, $limit - $read)
                    if ($count -eq 0) { break }
                    $read += $count
                }
                $read | Should -Be $limit
                $decompressor.ReadByte() | Should -Not -Be -1
            }
            finally {
                $decompressor.Dispose()
            }
        }
        finally {
            $inputStream.Dispose()
        }
    }
}

Describe 'KlipAround Zstandard asset selection' {
    InModuleScope KlipAround {
        It 'selects the compatible asset for <Edition> <Runtime>' -TestCases @(
            @{ Edition = 'Desktop'; Runtime = '4.6.2'; Expected = 'net462' }
            @{ Edition = 'Desktop'; Runtime = '4.8'; Expected = 'net462' }
            @{ Edition = 'Core'; Runtime = '5.0'; Expected = 'net5.0' }
            @{ Edition = 'Core'; Runtime = '6.0'; Expected = 'net6.0' }
            @{ Edition = 'Core'; Runtime = '7.0'; Expected = 'net7.0' }
            @{ Edition = 'Core'; Runtime = '8.0'; Expected = 'net8.0' }
            @{ Edition = 'Core'; Runtime = '9.0'; Expected = 'net9.0' }
            @{ Edition = 'Core'; Runtime = '10.0'; Expected = 'net9.0' }
            @{ Edition = 'Core'; Runtime = '11.0'; Expected = 'net9.0' }
        ) {
            param($Edition, $Runtime, $Expected)
            Get-KlipAroundZstandardAssetFramework -Edition $Edition -RuntimeVersion ([version]$Runtime) |
                Should -BeExactly $Expected
        }

        It 'rejects unsupported runtime <Edition> <Runtime>' -TestCases @(
            @{ Edition = 'Desktop'; Runtime = '4.6.1' }
            @{ Edition = 'Core'; Runtime = '3.0' }
            @{ Edition = 'Core'; Runtime = '3.1' }
            @{ Edition = 'Core'; Runtime = '3.1.2' }
            @{ Edition = 'Core'; Runtime = '4.0' }
            @{ Edition = 'Core'; Runtime = '12.0' }
        ) {
            param($Edition, $Runtime)
            { Get-KlipAroundZstandardAssetFramework -Edition $Edition -RuntimeVersion ([version]$Runtime) } |
                Should -Throw '*unsupported*'
        }

        It 'uses raw-only fallback for Core 3.1' {
            Test-KlipAroundZstandardRawOnlyFallback -Edition Core -RuntimeVersion ([version]'3.1.2') |
                Should -BeTrue
            Test-KlipAroundZstandardRawOnlyFallback -Edition Core -RuntimeVersion ([version]'5.0') |
                Should -BeFalse
            Test-KlipAroundZstandardRawOnlyFallback -Edition Desktop -RuntimeVersion ([version]'4.8') |
                Should -BeFalse
        }

        It 'reads the product version from <Edition> runtime descriptions' -TestCases @(
            @{ Edition = 'Desktop'; Description = '.NET Framework 4.8.10011.0'; Expected = '4.8.10011.0' }
            @{ Edition = 'Core'; Description = '.NET Core 3.1.32'; Expected = '3.1.32' }
            @{ Edition = 'Core'; Description = '.NET 11.0.1'; Expected = '11.0.1' }
            @{ Edition = 'Core'; Description = '.NET 10.0.0-preview.1'; Expected = '10.0.0' }
        ) {
            param($Edition, $Description, $Expected)
            (Get-KlipAroundZstandardRuntimeVersion -Edition $Edition -FrameworkDescription $Description).ToString() |
                Should -BeExactly $Expected
        }

        It 'rejects malformed or mismatched runtime descriptions' -TestCases @(
            @{ Edition = 'Desktop'; Description = '.NET 4.8' }
            @{ Edition = 'Core'; Description = '.NET Framework 4.8' }
            @{ Edition = 'Core'; Description = '.NET unknown' }
            @{ Edition = 'Core'; Description = '.NET 9.0.0.0.1' }
        ) {
            param($Edition, $Description)
            { Get-KlipAroundZstandardRuntimeVersion -Edition $Edition -FrameworkDescription $Description } |
                Should -Throw '*runtime description*'
        }

        It 'selects the installed host asset without relying on the desktop CLR version' {
            if (Test-KlipAroundZstandardRawOnlyFallback) {
                { Get-KlipAroundCurrentZstandardAssetFramework } | Should -Throw '*unsupported*'
            }
            elseif ($PSVersionTable.PSEdition -eq 'Desktop') {
                $asset = Get-KlipAroundCurrentZstandardAssetFramework
                $asset | Should -BeExactly 'net462'
            }
            else {
                $asset = Get-KlipAroundCurrentZstandardAssetFramework
                $asset | Should -BeExactly (Get-KlipAroundZstandardAssetFramework -Edition Core -RuntimeVersion ([Environment]::Version))
            }
        }

        It 'reports a missing selected runtime asset explicitly' {
            $cachedApiTypes = $script:KlipAroundZstandardApiTypes
            $script:KlipAroundZstandardApiTypes = $null
            try {
                Mock Get-KlipAroundCurrentZstandardAssetFramework { 'net5.0' }
                Mock Test-Path { return $false } -ParameterFilter {
                    $LiteralPath -like '*ZstdSharp.dll'
                }

                { Get-KlipAroundZstandardApiTypes } | Should -Throw '*Zstandard runtime asset*is missing*'
            }
            finally {
                $script:KlipAroundZstandardApiTypes = $cachedApiTypes
            }
        }

        It 'rejects a conflicting preloaded assembly in a fresh PowerShell process' {
            if (Test-KlipAroundZstandardRawOnlyFallback) {
                Set-ItResult -Skipped -Because 'PowerShell 7.0 has no Zstandard runtime asset.'
                return
            }
            $moduleRoot = (Get-Module KlipAround).ModuleBase
            $assetFramework = Get-KlipAroundCurrentZstandardAssetFramework
            $sourceAssembly = Join-Path (Join-Path (Join-Path $moduleRoot 'lib') $assetFramework) 'ZstdSharp.dll'
            $conflictDirectory = Join-Path $TestDrive 'conflicting-zstd'
            [void](New-Item -ItemType Directory -Path $conflictDirectory)
            $conflictAssembly = Join-Path $conflictDirectory 'ZstdSharp.dll'
            Copy-Item -LiteralPath $sourceAssembly -Destination $conflictAssembly
            $manifest = Join-Path $moduleRoot 'KlipAround.psd1'
            $conflictLiteral = "'" + $conflictAssembly.Replace("'", "''") + "'"
            $manifestLiteral = "'" + $manifest.Replace("'", "''") + "'"
            $childScript = @"
`$ErrorActionPreference = 'Stop'
[void][Reflection.Assembly]::LoadFrom($conflictLiteral)
Import-Module -Name $manifestLiteral -Force -ErrorAction Stop
`$module = Get-Module KlipAround
try {
    & `$module { Get-KlipAroundZstandardApiTypes }
    throw 'Expected a conflicting assembly to be rejected.'
}
catch {
    if (`$_.Exception.Message -like '*conflicting ZstdSharp assembly*') {
        'EXPECTED_CONFLICT'
        exit 0
    }
    throw
}
"@
            $encodedScript = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($childScript))
            $childPowerShell = if ($PSVersionTable.PSEdition -eq 'Desktop') {
                (Get-Command powershell.exe -ErrorAction Stop).Source
            }
            elseif ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) {
                Join-Path $PSHOME 'pwsh.exe'
            }
            else {
                Join-Path $PSHOME 'pwsh'
            }
            $childResult = @(& $childPowerShell -NoProfile -EncodedCommand $encodedScript 2>&1)
            $childExitCode = $LASTEXITCODE

            $childExitCode | Should -Be 0
            $childResult | Should -Contain 'EXPECTED_CONFLICT'
        }

        It 'rejects a conflicting preloaded dependency when Zstandard is already loaded' {
            if (Test-KlipAroundZstandardRawOnlyFallback) {
                Set-ItResult -Skipped -Because 'PowerShell 7.0 has no Zstandard runtime asset.'
                return
            }
            $moduleRoot = (Get-Module KlipAround).ModuleBase
            $assetFramework = Get-KlipAroundCurrentZstandardAssetFramework
            $assetDirectory = Join-Path (Join-Path $moduleRoot 'lib') $assetFramework
            $sourceDependency = Join-Path $assetDirectory 'System.Memory.dll'
            if (-not (Test-Path -LiteralPath $sourceDependency -PathType Leaf)) {
                Set-ItResult -Skipped -Because 'The selected runtime asset has no packaged System.Memory dependency.'
                return
            }

            $conflictDirectory = Join-Path $TestDrive 'conflicting-system-memory'
            [void](New-Item -ItemType Directory -Path $conflictDirectory)
            $conflictDependency = Join-Path $conflictDirectory 'System.Memory.dll'
            Copy-Item -LiteralPath $sourceDependency -Destination $conflictDependency
            $zstandardAssembly = Join-Path $assetDirectory 'ZstdSharp.dll'
            $manifest = Join-Path $moduleRoot 'KlipAround.psd1'
            $dependencyLiteral = "'" + $conflictDependency.Replace("'", "''") + "'"
            $assemblyLiteral = "'" + $zstandardAssembly.Replace("'", "''") + "'"
            $manifestLiteral = "'" + $manifest.Replace("'", "''") + "'"
            $childScript = @"
`$ErrorActionPreference = 'Stop'
[void][Reflection.Assembly]::LoadFrom($dependencyLiteral)
[void][Reflection.Assembly]::LoadFrom($assemblyLiteral)
Import-Module -Name $manifestLiteral -Force -ErrorAction Stop
`$module = Get-Module KlipAround
try {
    & `$module { Get-KlipAroundZstandardApiTypes }
    throw 'Expected a conflicting dependency to be rejected.'
}
catch {
    if (`$_.Exception.Message -like '*conflicting System.Memory assembly*') {
        'EXPECTED_DEPENDENCY_CONFLICT'
        exit 0
    }
    throw
}
"@
            $encodedScript = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($childScript))
            $childPowerShell = if ($PSVersionTable.PSEdition -eq 'Desktop') {
                (Get-Command powershell.exe -ErrorAction Stop).Source
            }
            elseif ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) {
                Join-Path $PSHOME 'pwsh.exe'
            }
            else {
                Join-Path $PSHOME 'pwsh'
            }
            $childResult = @(& $childPowerShell -NoProfile -EncodedCommand $encodedScript 2>&1)
            $childExitCode = $LASTEXITCODE

            $childExitCode | Should -Be 0
            $childResult | Should -Contain 'EXPECTED_DEPENDENCY_CONFLICT'
        }

        It 'rejects a dependency conflict introduced during Zstandard loading' {
            if (Test-KlipAroundZstandardRawOnlyFallback) {
                Set-ItResult -Skipped -Because 'PowerShell 7.0 has no Zstandard runtime asset.'
                return
            }
            $moduleRoot = (Get-Module KlipAround).ModuleBase
            $assetFramework = Get-KlipAroundCurrentZstandardAssetFramework
            $assetDirectory = Join-Path (Join-Path $moduleRoot 'lib') $assetFramework
            $sourceDependency = Join-Path $assetDirectory 'System.Memory.dll'
            if (-not (Test-Path -LiteralPath $sourceDependency -PathType Leaf)) {
                Set-ItResult -Skipped -Because 'The selected runtime asset has no packaged System.Memory dependency.'
                return
            }

            $conflictDirectory = Join-Path $TestDrive 'interleaved-system-memory'
            [void](New-Item -ItemType Directory -Path $conflictDirectory)
            $conflictDependency = Join-Path $conflictDirectory 'System.Memory.dll'
            Copy-Item -LiteralPath $sourceDependency -Destination $conflictDependency
            $manifest = Join-Path $moduleRoot 'KlipAround.psd1'
            $dependencyLiteral = "'" + $conflictDependency.Replace("'", "''") + "'"
            $manifestLiteral = "'" + $manifest.Replace("'", "''") + "'"
            $childScript = @"
`$ErrorActionPreference = 'Stop'
Import-Module -Name $manifestLiteral -Force -ErrorAction Stop
`$module = Get-Module KlipAround
`$global:klipAroundDependencyInjected = `$false
`$global:klipAroundConflictingDependencyPath = $dependencyLiteral
`$handler = [System.AssemblyLoadEventHandler]{
    param(`$sender, `$eventArgs)
    if (-not `$global:klipAroundDependencyInjected -and
        `$eventArgs.LoadedAssembly.GetName().Name -eq 'ZstdSharp') {
        `$global:klipAroundDependencyInjected = `$true
        [void][Reflection.Assembly]::LoadFile(`$global:klipAroundConflictingDependencyPath)
    }
}
[AppDomain]::CurrentDomain.add_AssemblyLoad(`$handler)
try {
    try {
        & `$module { Get-KlipAroundZstandardApiTypes }
        throw 'Expected an interleaved dependency conflict to be rejected.'
    }
    catch {
        if (`$global:klipAroundDependencyInjected -and
            `$_.Exception.Message -like '*conflicting System.Memory assembly*') {
            'EXPECTED_INTERLEAVED_DEPENDENCY_CONFLICT'
            exit 0
        }
        throw
    }
}
finally {
    [AppDomain]::CurrentDomain.remove_AssemblyLoad(`$handler)
}
"@
            $encodedScript = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($childScript))
            $childPowerShell = if ($PSVersionTable.PSEdition -eq 'Desktop') {
                (Get-Command powershell.exe -ErrorAction Stop).Source
            }
            elseif ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) {
                Join-Path $PSHOME 'pwsh.exe'
            }
            else {
                Join-Path $PSHOME 'pwsh'
            }
            $childResult = @(& $childPowerShell -NoProfile -EncodedCommand $encodedScript 2>&1)
            $childExitCode = $LASTEXITCODE

            $childExitCode | Should -Be 0
            $childResult | Should -Contain 'EXPECTED_INTERLEAVED_DEPENDENCY_CONFLICT'
        }
    }
}

Describe 'KlipAround compression block size selection' {
    InModuleScope KlipAround {
        It 'selects a compressed block only when its complete serialized size is smaller' {
            $raw = @{ Seq = 0; Length = 96; Data = ('A' * 128) }
            $compressed = @{ Seq = 0; Length = 96; Data = 'AAAA'; Encoding = 'zstd'; CompressedLength = 3 }

            [Text.Encoding]::UTF8.GetByteCount(($compressed | ConvertTo-Json -Depth 20 -Compress)) |
                Should -BeLessThan ([Text.Encoding]::UTF8.GetByteCount(($raw | ConvertTo-Json -Depth 20 -Compress)))
            $selected = Select-KlipAroundDataBlockRepresentation -RawBlock $raw -CompressedBlock $compressed
            [object]::ReferenceEquals($selected, $compressed) | Should -BeTrue
        }

        It 'keeps the raw block when compressed data is smaller but metadata makes the block larger' {
            $raw = @{ Seq = 0; Length = 6; Data = 'AAAAAAAA' }
            $compressed = @{ Seq = 0; Length = 6; Data = 'AAAA'; Encoding = 'zstd'; CompressedLength = 3 }

            $compressed.Data.Length | Should -BeLessThan $raw.Data.Length
            [Text.Encoding]::UTF8.GetByteCount(($compressed | ConvertTo-Json -Depth 20 -Compress)) |
                Should -BeGreaterThan ([Text.Encoding]::UTF8.GetByteCount(($raw | ConvertTo-Json -Depth 20 -Compress)))
            $selected = Select-KlipAroundDataBlockRepresentation -RawBlock $raw -CompressedBlock $compressed
            [object]::ReferenceEquals($selected, $raw) | Should -BeTrue
        }

        It 'keeps the raw block when serialized sizes are equal' {
            $raw = @{ Seq = 0; Data = 'AAAA' }
            $compressed = @{ Seq = 0; Data = 'BBBB' }

            [Text.Encoding]::UTF8.GetByteCount(($compressed | ConvertTo-Json -Depth 20 -Compress)) |
                Should -Be ([Text.Encoding]::UTF8.GetByteCount(($raw | ConvertTo-Json -Depth 20 -Compress)))
            $selected = Select-KlipAroundDataBlockRepresentation -RawBlock $raw -CompressedBlock $compressed
            [object]::ReferenceEquals($selected, $raw) | Should -BeTrue
        }

        It 'matches the size difference in an otherwise unchanged envelope' {
            $raw = @{ Seq = 0; Length = 96; Data = ('A' * 128) }
            $compressed = @{ Seq = 0; Length = 96; Data = 'AAAA'; Encoding = 'zstd'; CompressedLength = 3 }
            $message = New-KlipAroundMessage -SessionId 'size-check' -Role Sender -MessageType DATA_BURST -Payload @{ Blocks = @($raw) }
            $rawSize = [Text.Encoding]::UTF8.GetByteCount((ConvertTo-KlipAroundEnvelope -Message $message))
            $message.Payload.Blocks = @($compressed)
            $compressedSize = [Text.Encoding]::UTF8.GetByteCount((ConvertTo-KlipAroundEnvelope -Message $message))
            $blockDifference = [Text.Encoding]::UTF8.GetByteCount(($raw | ConvertTo-Json -Depth 20 -Compress)) -
                [Text.Encoding]::UTF8.GetByteCount(($compressed | ConvertTo-Json -Depth 20 -Compress))

            ($rawSize - $compressedSize) | Should -Be $blockDifference
            $compressedSize | Should -BeLessThan $rawSize
        }

        It 'selects a synthetic encoded representation for <Size> bytes with <Algorithm>' -TestCases @(
            @{ Size = 0; Algorithm = 'CRC32C'; Encoded = $false }
            @{ Size = 1; Algorithm = 'SHA256'; Encoded = $false }
            @{ Size = 4096; Algorithm = 'CRC32C'; Encoded = $true }
            @{ Size = 4096; Algorithm = 'SHA256'; Encoded = $true }
            @{ Size = 1048576; Algorithm = 'CRC32C'; Encoded = $true }
            @{ Size = 1048576; Algorithm = 'SHA256'; Encoded = $true }
        ) {
            param($Size, $Algorithm, $Encoded)
            $bytes = [byte[]]::new($Size)
            $candidate = [byte[]]@(1, 2, 3, 4)
            $raw = New-KlipAroundDataBlock -Sequence 5 -Bytes $bytes -ChecksumAlgorithm $Algorithm
            $rawData = $raw.Data
            $selected = Select-KlipAroundEncodedDataBlock -RawBlock $raw -CompressedBytes $candidate

            $selected.Seq | Should -Be 5
            $selected.Length | Should -Be $Size
            $selected.ChecksumAlgorithm | Should -BeExactly $Algorithm
            $selected.Checksum | Should -BeExactly $raw.Checksum
            $raw.Data | Should -BeExactly $rawData
            $raw.ContainsKey('Encoding') | Should -BeFalse
            if ($Encoded) {
                $selected.Encoding | Should -BeExactly 'zstd'
                $selected.CompressedLength | Should -Be $candidate.Length
                $selected.Data | Should -BeExactly ([Convert]::ToBase64String($candidate))
            }
            else {
                [object]::ReferenceEquals($selected, $raw) | Should -BeTrue
            }
        }

        It 'rejects an empty compressed candidate instead of silently falling back' {
            $raw = New-KlipAroundDataBlock -Sequence 0 -Bytes ([byte[]]@(1, 2, 3))
            { Select-KlipAroundEncodedDataBlock -RawBlock $raw -CompressedBytes ([byte[]]@()) } |
                Should -Throw
        }
    }
}

Describe 'KlipAround Zstandard frame header validation' {
    InModuleScope KlipAround {
        It 'reads single-segment content size and window fields' {
            $frame = [byte[]]@(0x28, 0xB5, 0x2F, 0xFD, 0x20, 16)
            $header = Get-KlipAroundZstandardFrameHeader -CompressedBytes $frame

            $header.SingleSegment | Should -BeTrue
            $header.WindowSize | Should -Be 16
            $header.ContentSize | Should -Be 16
            $header.HeaderLength | Should -Be 6
        }

        It 'applies the 256-byte offset to two-byte content sizes' {
            $frame = [byte[]]@(0x28, 0xB5, 0x2F, 0xFD, 0x60, 44, 0)
            $header = Get-KlipAroundZstandardFrameHeader -CompressedBytes $frame

            $header.ContentSize | Should -Be 300
            $header.WindowSize | Should -Be 300
            $header.HeaderLength | Should -Be 7
        }

        It 'calculates window descriptor size before any decompression' {
            $frame = [byte[]]@(0x28, 0xB5, 0x2F, 0xFD, 0, 0x58)
            $header = Get-KlipAroundZstandardFrameHeader -CompressedBytes $frame

            $header.WindowSize | Should -Be 2097152
            { Expand-KlipAroundZstandardBytes -CompressedBytes $frame -ExpectedLength 0 } |
                Should -Throw '*window size*exceeds*'
        }

        It 'rejects skippable frames, dictionaries, and reserved descriptor bits' -TestCases @(
            @{ Frame = [byte[]]@(0x50, 0x2A, 0x4D, 0x18, 0, 0, 0, 0); ExpectedError = '*standard data-frame magic*' }
            @{ Frame = [byte[]]@(0x28, 0xB5, 0x2F, 0xFD, 1, 0, 1); ExpectedError = '*dictionaries*' }
            @{ Frame = [byte[]]@(0x28, 0xB5, 0x2F, 0xFD, 4); ExpectedError = '*reserved or unused*' }
            @{ Frame = [byte[]]@(0x28, 0xB5, 0x2F, 0xFD, 16); ExpectedError = '*reserved or unused*' }
        ) {
            param($Frame, $ExpectedError)
            { Get-KlipAroundZstandardFrameHeader -CompressedBytes $Frame } | Should -Throw $ExpectedError
        }

        It 'rejects truncated headers before reading absent descriptors' -TestCases @(
            @{ Frame = [byte[]]@(0x28, 0xB5, 0x2F, 0xFD) }
            @{ Frame = [byte[]]@(0x28, 0xB5, 0x2F, 0xFD, 0) }
            @{ Frame = [byte[]]@(0x28, 0xB5, 0x2F, 0xFD, 1, 0) }
            @{ Frame = [byte[]]@(0x28, 0xB5, 0x2F, 0xFD, 0x60, 0) }
        ) {
            param($Frame)
            { Get-KlipAroundZstandardFrameHeader -CompressedBytes $Frame } | Should -Throw '*truncated*'
        }

        It 'rejects reserved block types and truncated block payloads' {
            $bytes = [byte[]]@(0x41)
            $frame = [byte[]]@(0x28, 0xB5, 0x2F, 0xFD, 0x20, 1, 0x09, 0, 0, 0x41)
            $header = Get-KlipAroundZstandardFrameHeader -CompressedBytes $frame
            $reservedBlock = [byte[]]$frame.Clone()
            $reservedBlock[$header.HeaderLength] = $reservedBlock[$header.HeaderLength] -bor 6
            $reservedHeader = Get-KlipAroundZstandardFrameHeader -CompressedBytes $reservedBlock

            {
                Get-KlipAroundZstandardFrameCompressedSize -CompressedBytes $reservedBlock -FrameHeader $reservedHeader
            } | Should -Throw '*reserved block type*'

            $truncatedFrame = [byte[]]::new($frame.Length - 1)
            [Array]::Copy($frame, $truncatedFrame, $truncatedFrame.Length)
            {
                Expand-KlipAroundZstandardBytes -CompressedBytes $truncatedFrame -ExpectedLength $bytes.Length
            } | Should -Throw '*truncated*'
        }
    }
}

Describe 'KlipAround Zstandard block codec' -Skip:(& (Get-Module KlipAround) { Test-KlipAroundZstandardRawOnlyFallback }) {
    InModuleScope KlipAround {
        It 'round-trips an empty compressed frame' {
            $frame = Compress-KlipAroundZstandardBytes -Bytes ([byte[]]@())
            $decoded = Expand-KlipAroundZstandardBytes -CompressedBytes $frame -ExpectedLength 0

            $frame.Length | Should -BeGreaterThan 0
            $decoded.Length | Should -Be 0
        }

        It 'round-trips maximum-size blocks with both checksum algorithms' -TestCases @(
            @{ Algorithm = 'CRC32C' }
            @{ Algorithm = 'SHA256' }
        ) {
            param($Algorithm)
            $bytes = [byte[]]::new(1048576)
            $block = New-KlipAroundDataBlock -Sequence 10 -Bytes $bytes -ChecksumAlgorithm $Algorithm -UseCompression

            $block.Encoding | Should -BeExactly 'zstd'
            $decoded = Expand-KlipAroundDataBlock -Block $block -ExpectedChecksumAlgorithm $Algorithm -MaximumLength 1048576 -NegotiatedEncoding zstd
            [Convert]::ToBase64String($decoded) | Should -BeExactly ([Convert]::ToBase64String($bytes))
        }

        It 'round-trips a single byte and decodes mixed raw and compressed blocks' {
            $singleByte = [byte[]]@(255)
            $singleByteFrame = Compress-KlipAroundZstandardBytes -Bytes $singleByte
            $singleByteDecoded = Expand-KlipAroundZstandardBytes -CompressedBytes $singleByteFrame -ExpectedLength 1
            $singleByteDecoded | Should -BeExactly $singleByte

            $compressedBytes = [Text.Encoding]::UTF8.GetBytes(('compressed block ' * 128))
            $incompressibleBytes = [byte[]]::new(4096)
            $rng = [Security.Cryptography.RandomNumberGenerator]::Create()
            try {
                $rng.GetBytes($incompressibleBytes)
            }
            finally {
                $rng.Dispose()
            }
            $compressedBlock = New-KlipAroundDataBlock -Sequence 0 -Bytes $compressedBytes -UseCompression
            $rawBlock = New-KlipAroundDataBlock -Sequence 1 -Bytes $incompressibleBytes

            $compressedBlock.Encoding | Should -BeExactly 'zstd'
            $rawBlock.ContainsKey('Encoding') | Should -BeFalse
            [Convert]::ToBase64String((Expand-KlipAroundDataBlock -Block $compressedBlock -ExpectedChecksumAlgorithm CRC32C -MaximumLength 1048576 -NegotiatedEncoding zstd)) |
                Should -BeExactly ([Convert]::ToBase64String($compressedBytes))
            [Convert]::ToBase64String((Expand-KlipAroundDataBlock -Block $rawBlock -ExpectedChecksumAlgorithm CRC32C -MaximumLength 1048576 -NegotiatedEncoding zstd)) |
                Should -BeExactly ([Convert]::ToBase64String($incompressibleBytes))
        }

        It 'keeps incompressible bytes in the original raw block' {
            $bytes = [byte[]]::new(4096)
            $rng = [Security.Cryptography.RandomNumberGenerator]::Create()
            try {
                $rng.GetBytes($bytes)
            }
            finally {
                $rng.Dispose()
            }
            $block = New-KlipAroundDataBlock -Sequence 11 -Bytes $bytes -UseCompression

            $block.ContainsKey('Encoding') | Should -BeFalse
            [Convert]::ToBase64String((Expand-KlipAroundDataBlock -Block $block)) |
                Should -BeExactly ([Convert]::ToBase64String($bytes))
        }

        It 'keeps an incompressible maximum-size block raw' {
            $bytes = [byte[]]::new(1048576)
            [Random]::new(12345).NextBytes($bytes)

            $block = New-KlipAroundDataBlock -Sequence 0 -Bytes $bytes -UseCompression

            $block.ContainsKey('Encoding') | Should -BeFalse
            [Convert]::ToBase64String((Expand-KlipAroundDataBlock -Block $block)) |
                Should -BeExactly ([Convert]::ToBase64String($bytes))
        }

        It 'rejects malformed, truncated, corrupt, trailing, and concatenated frames' {
            $plain = [Text.Encoding]::UTF8.GetBytes(('frame validation ' * 128))
            $frame = Compress-KlipAroundZstandardBytes -Bytes $plain
            $trailing = [byte[]]::new($frame.Length + 1)
            [Array]::Copy($frame, $trailing, $frame.Length)
            $concatenated = [byte[]]::new($frame.Length * 2)
            [Array]::Copy($frame, 0, $concatenated, 0, $frame.Length)
            [Array]::Copy($frame, 0, $concatenated, $frame.Length, $frame.Length)
            $truncated = [byte[]]::new($frame.Length - 1)
            [Array]::Copy($frame, $truncated, $truncated.Length)
            $corrupt = [byte[]]$frame.Clone()
            $corrupt[$corrupt.Length - 1] = $corrupt[$corrupt.Length - 1] -bxor 1
            $malformed = [byte[]]@(1, 2, 3, 4, 5)

            foreach ($invalidFrame in @($malformed, $truncated, $corrupt, $trailing, $concatenated)) {
                { Expand-KlipAroundZstandardBytes -CompressedBytes $invalidFrame -ExpectedLength $plain.Length } |
                    Should -Throw
            }
        }

        It 'rejects compressed input and declared output beyond the block limit' {
            $oversizedInput = [byte[]]::new(1048577)
            { Expand-KlipAroundZstandardBytes -CompressedBytes $oversizedInput -ExpectedLength 0 } |
                Should -Throw '*maximum compressed block size*'

            $frame = Compress-KlipAroundZstandardBytes -Bytes ([byte[]]@(1))
            { Expand-KlipAroundZstandardBytes -CompressedBytes $frame -ExpectedLength 1048577 } |
                Should -Throw
        }

        It 'rejects a valid frame whose content size differs from the declared length' {
            $bytes = [Text.Encoding]::UTF8.GetBytes(('declared length ' * 128))
            $frame = Compress-KlipAroundZstandardBytes -Bytes $bytes

            foreach ($length in @(($bytes.Length - 1), ($bytes.Length + 1))) {
                { Expand-KlipAroundZstandardBytes -CompressedBytes $frame -ExpectedLength $length } |
                    Should -Throw '*content size does not match*'
            }
        }
    }
}

Describe 'KlipAround compression failure handling' {
    InModuleScope KlipAround {
        It 'does not convert compressor errors into raw fallback' {
            $bytes = [Text.Encoding]::UTF8.GetBytes(('compression failure ' * 20))
            Mock Compress-KlipAroundZstandardBytes { throw 'Synthetic compressor failure.' }

            { New-KlipAroundDataBlock -Sequence 12 -Bytes $bytes -UseCompression } |
                Should -Throw '*Synthetic compressor failure*'
        }
    }
}

Describe 'KlipAround compressed simulated transfer' {
    It 'transfers mixed blocks with <Scenario>' -TestCases @(
        @{ Scenario = 'ordinary negotiation' }
        @{ Scenario = 'authenticated ACK loss' }
        @{ Scenario = 'a corrupt block and SREJ' }
        @{ Scenario = 'authenticated tampering' }
        @{ Scenario = 'sender compression disabled' }
        @{ Scenario = 'receiver compression disabled' }
        @{ Scenario = 'legacy sender' }
        @{ Scenario = 'legacy receiver' }
        @{ Scenario = 'legacy sender authenticated' }
        @{ Scenario = 'legacy receiver authenticated' }
        @{ Scenario = 'boundary files and overwrite' }
    ) {
        param($Scenario)

        if ($Scenario -notlike '*compression disabled' -and $Scenario -notlike 'legacy *' -and
            (& (Get-Module KlipAround) { Test-KlipAroundZstandardRawOnlyFallback })) {
            Set-ItResult -Skipped -Because 'This scenario requires Zstandard compression, which PowerShell 7.0 does not support.'
            return
        }

        $testDirectory = Join-Path $TestDrive ([guid]::NewGuid().ToString('N'))
        [void](New-Item -ItemType Directory -Path $testDirectory)
        $source = Join-Path $testDirectory 'source'
        $destination = Join-Path $testDirectory 'destination'
        [void](New-Item -ItemType Directory -Path $source, $destination)
        $paths = @(
            if ($Scenario -eq 'boundary files and overwrite') {
                foreach ($size in @(0, 1, 4095, 4096, 4097)) {
                    $path = Join-Path $source "boundary-$size.bin"
                    [IO.File]::WriteAllBytes($path, [byte[]]::new($size))
                    [IO.File]::WriteAllText((Join-Path $destination "boundary-$size.bin"), 'existing destination')
                    $path
                }
            }
            else {
                $path = Join-Path $source 'mixed.bin'
                $bytes = [byte[]]::new(8192)
                $random = [byte[]]::new(4096)
                [Random]::new(12345).NextBytes($random)
                [Array]::Copy($random, 0, $bytes, 4096, $random.Length)
                [IO.File]::WriteAllBytes($path, $bytes)
                $path
            }
        )

        $clipboard = [hashtable]::Synchronized(@{
            Text = ''
            DroppedAcks = 0
            CorruptedBlocks = 0
            TamperRejected = $false
            Selection = $null
            Bursts = [System.Collections.ArrayList]::Synchronized([System.Collections.ArrayList]::new())
            MissingReports = [System.Collections.ArrayList]::Synchronized([System.Collections.ArrayList]::new())
        })
        $sessionId = [guid]::NewGuid().ToString()
        $manifest = (Resolve-Path (Join-Path $PSScriptRoot '..\KlipAround.psd1')).Path
        $senderManifest = $manifest
        $receiverManifest = $manifest
        if ($Scenario -like 'legacy *') {
            $package = Join-Path $PSScriptRoot '..\artifacts\KlipAround.1.0.4.nupkg'
            if (-not (Test-Path -LiteralPath $package -PathType Leaf)) {
                if ($env:KLIPAROUND_REQUIRE_LEGACY_PACKAGE -eq '1') {
                    throw 'The verified 1.0.4 package is required for compatibility validation.'
                }
                Set-ItResult -Skipped -Because 'The verified 1.0.4 package is not available locally.'
                return
            }
            (Get-FileHash -LiteralPath $package -Algorithm SHA256).Hash |
                Should -BeExactly 'B5480D65C6FD5AC700CF1661D502C5C2AC2FDE0DA9ADE1E3365D28E231A24063'
            $legacyDirectory = Join-Path $testDirectory 'legacy'
            Add-Type -AssemblyName System.IO.Compression.FileSystem
            [IO.Compression.ZipFile]::ExtractToDirectory((Resolve-Path -LiteralPath $package).Path, $legacyDirectory)
            $legacyManifest = (Resolve-Path (Join-Path $legacyDirectory 'KlipAround.psd1')).Path
            if ($Scenario -like 'legacy sender*') { $senderManifest = $legacyManifest }
            else { $receiverManifest = $legacyManifest }
        }
        $ready = [System.Threading.ManualResetEventSlim]::new($false)
        $senderReady = [System.Threading.ManualResetEventSlim]::new($false)
        $runEndpoint = {
            param($Manifest, $Clipboard, $Ready, $SenderReady, $SessionId, $Paths, $Destination, $IsSender, $Scenario)

            $ErrorActionPreference = 'Stop'
            $ProgressPreference = 'SilentlyContinue'
            Import-Module $Manifest -Force
            $expectedModulePath = Join-Path (Split-Path -Parent $Manifest) 'KlipAround.psm1'
            if ((Get-Module KlipAround).Path -ne $expectedModulePath) {
                throw 'The endpoint did not load the expected module.'
            }
            & (Get-Module KlipAround) {
                param($SharedClipboard, $ReceiverReady, $IsSenderRunspace, $TestScenario)
                $script:testClipboard = $SharedClipboard
                $script:testReceiverReady = $ReceiverReady
                $script:testIsSender = $IsSenderRunspace
                $script:testScenario = $TestScenario
                function script:Get-KlipAroundClipboardText {
                    if ([string]::IsNullOrWhiteSpace($script:testClipboard.Text)) {
                        throw 'Clipboard is empty.'
                    }
                    return $script:testClipboard.Text
                }
                function script:Set-KlipAroundClipboardText {
                    param([string]$Text)
                    $message = ConvertFrom-KlipAroundEnvelope -Text $Text
                    if ($message.MessageType -eq 'HELLO_ACK' -and
                        $message.Payload.PSObject.Properties.Name -contains 'Compression') {
                        $script:testClipboard.Selection = $message.Payload.Compression
                    }
                    if ($message.MessageType -eq 'DATA_BURST') {
                        $snapshot = @($message.Payload.Blocks | ForEach-Object {
                            [pscustomobject]@{
                                Seq = $_.Seq
                                Encoding = if ($_.PSObject.Properties.Name -contains 'Encoding') { $_.Encoding } else { $null }
                                Data = $_.Data
                                Checksum = $_.Checksum
                            }
                        })
                        [void]$script:testClipboard.Bursts.Add($snapshot)
                        if ($script:testScenario -in @('a corrupt block and SREJ', 'authenticated tampering') -and
                            $script:testClipboard.CorruptedBlocks -eq 0) {
                            if ($script:testScenario -eq 'authenticated tampering') {
                                $message.Payload.Blocks[0].Checksum = 'invalid'
                                $script:testClipboard.TamperRejected = -not (Test-KlipAroundMessageAuthSignature -Message $message -AuthKey 'simulated-transfer-key')
                            }
                            else {
                                $invalidFrame = [Convert]::FromBase64String($message.Payload.Blocks[0].Data)
                                $invalidFrame[0] = $invalidFrame[0] -bxor 0xff
                                $message.Payload.Blocks[0].Data = [Convert]::ToBase64String($invalidFrame)
                            }
                            $Text = @(
                                $script:KlipAroundMarkers.Begin
                                ($message | ConvertTo-Json -Depth 20 -Compress)
                                $script:KlipAroundMarkers.End
                            ) -join [Environment]::NewLine
                            $script:testClipboard.CorruptedBlocks++
                        }
                    }
                    if ($message.MessageType -eq 'ACK_REPORT') {
                        [void]$script:testClipboard.MissingReports.Add(@($message.Payload.MissingSeqs))
                        if ($script:testScenario -eq 'authenticated ACK loss' -and
                            $script:testClipboard.DroppedAcks -eq 0) {
                            $script:testClipboard.DroppedAcks++
                            return
                        }
                    }
                    $script:testClipboard.Text = $Text
                }
                function script:New-KlipAroundClipboardListener {
                    if (-not $script:testIsSender) { $script:testReceiverReady.Set() }
                    return $null
                }
            } $Clipboard $Ready $IsSender $Scenario

            $parameters = @{ SessionId = $SessionId; TimeoutSeconds = 6; PassThru = $true }
            if ($Scenario -in @('authenticated ACK loss', 'authenticated tampering') -or
                $Scenario -like 'legacy * authenticated') {
                $parameters.AuthKey = 'simulated-transfer-key'
            }
            if ($IsSender) {
                $SenderReady.Set()
                if (-not $Ready.Wait(10000)) { throw 'Receiver did not become ready.' }
                if ($Scenario -eq 'sender compression disabled') { $parameters.NoCompression = $true }
                Send-KlipAround -Path $Paths -BlockSize 4096 -WindowSize 2 @parameters
            }
            else {
                if (-not $SenderReady.Wait(10000)) { throw 'Sender did not initialize.' }
                if ($Scenario -eq 'receiver compression disabled') { $parameters.NoCompression = $true }
                if ($Scenario -eq 'boundary files and overwrite') { $parameters.Force = $true }
                Receive-KlipAround -DestinationPath $Destination @parameters
            }
        }

        $receiver = [powershell]::Create()
        $sender = [powershell]::Create()
        try {
            [void]$receiver.AddScript($runEndpoint.ToString()).AddArgument($receiverManifest).AddArgument($clipboard).AddArgument($ready).AddArgument($senderReady).AddArgument($sessionId).AddArgument($paths).AddArgument($destination).AddArgument($false).AddArgument($Scenario)
            $receiveAsync = $receiver.BeginInvoke()
            [void]$sender.AddScript($runEndpoint.ToString()).AddArgument($senderManifest).AddArgument($clipboard).AddArgument($ready).AddArgument($senderReady).AddArgument($sessionId).AddArgument($paths).AddArgument($destination).AddArgument($true).AddArgument($Scenario)
            $sendAsync = $sender.BeginInvoke()
            if (-not $sendAsync.AsyncWaitHandle.WaitOne(60000)) { throw 'Sender did not complete.' }
            $sendResult = @($sender.EndInvoke($sendAsync))
            if (-not $receiveAsync.AsyncWaitHandle.WaitOne(30000)) { throw 'Receiver did not complete.' }
            $receiveResult = @($receiver.EndInvoke($receiveAsync))

            $sendResult.Count | Should -Be 1
            $receiveResult.Count | Should -Be $paths.Count
            $clipboard.Bursts.Count | Should -BeGreaterThan 0
            $first = $clipboard.Bursts[0]
            if ($Scenario -like '*compression disabled' -or $Scenario -like 'legacy *') {
                $clipboard.Selection | Should -BeNullOrEmpty
                $first[0].Encoding | Should -BeNullOrEmpty
            }
            else {
                $clipboard.Selection | Should -BeExactly 'zstd'
                if ($Scenario -ne 'boundary files and overwrite') {
                    $first[0].Encoding | Should -BeExactly 'zstd'
                }
            }
            if ($Scenario -ne 'boundary files and overwrite') {
                $first.Count | Should -Be 2
                $first[1].Encoding | Should -BeNullOrEmpty
            }
            else {
                $observedBlocks = @($clipboard.Bursts | ForEach-Object { $_ })
                @($observedBlocks | Where-Object Encoding -eq 'zstd').Count | Should -BeGreaterThan 0
                @($observedBlocks | Where-Object { $null -eq $_.Encoding }).Count | Should -BeGreaterThan 0
            }
            for ($index = 0; $index -lt $paths.Count; $index++) {
                $hash = (Get-FileHash -LiteralPath $paths[$index] -Algorithm SHA256).Hash
                (Get-FileHash -LiteralPath $receiveResult[$index].FullName -Algorithm SHA256).Hash |
                    Should -BeExactly $hash
                $sendResult[0].Files[$index].Sha256 | Should -BeExactly $hash
            }
            @(Get-ChildItem -LiteralPath $destination -Filter '*.kliparound.part').Count | Should -Be 0

            if ($Scenario -in @('authenticated ACK loss', 'a corrupt block and SREJ', 'authenticated tampering')) {
                $clipboard.Bursts.Count | Should -BeGreaterThan 1
                $resent = @($clipboard.Bursts[1] | Where-Object Seq -eq 0)[0]
                $resent.Data | Should -BeExactly $first[0].Data
                $resent.Checksum | Should -BeExactly $first[0].Checksum
                $resent.Encoding | Should -BeExactly 'zstd'
            }
            if ($Scenario -eq 'authenticated ACK loss') {
                $clipboard.DroppedAcks | Should -Be 1
            }
            if ($Scenario -eq 'a corrupt block and SREJ') {
                $clipboard.CorruptedBlocks | Should -Be 1
                @($clipboard.MissingReports | Where-Object { $_ -contains 0 }).Count | Should -BeGreaterThan 0
            }
            if ($Scenario -eq 'authenticated tampering') {
                $clipboard.CorruptedBlocks | Should -Be 1
                $clipboard.TamperRejected | Should -BeTrue
            }
        }
        finally {
            if ($sender.InvocationStateInfo.State -eq 'Running') { $sender.Stop() }
            if ($receiver.InvocationStateInfo.State -eq 'Running') { $receiver.Stop() }
            $sender.Dispose()
            $receiver.Dispose()
            $ready.Dispose()
            $senderReady.Dispose()
        }
    }
}

Describe 'KlipAround automatic raw-only simulated transfer' {
    It 'transfers raw blocks and warns when compression is unavailable' {
        $source = Join-Path $TestDrive 'automatic-raw.bin'
        $destination = Join-Path $TestDrive 'automatic-raw-destination'
        [void](New-Item -ItemType Directory -Path $destination)
        $bytes = [byte[]]::new(8192)
        [Random]::new(12345).NextBytes($bytes)
        [IO.File]::WriteAllBytes($source, $bytes)
        $manifest = (Resolve-Path (Join-Path $PSScriptRoot '..\KlipAround.psd1')).Path
        $forceFallback = -not ($PSVersionTable.PSEdition -eq 'Core' -and
            [System.Runtime.InteropServices.RuntimeInformation]::FrameworkDescription -match '^\.NET Core 3\.1(?:\.|$)')
        $clipboard = [hashtable]::Synchronized(@{
            Text = ''
            OfferObserved = $false
            SelectionObserved = $false
            OfferPresent = $false
            SelectionPresent = $false
            BlockCount = 0
            EncodedBlockCount = 0
        })
        $ready = [System.Threading.ManualResetEventSlim]::new($false)
        $sessionId = [guid]::NewGuid().ToString()
        $runEndpoint = {
            param($Manifest, $Clipboard, $Ready, $SessionId, $Source, $Destination, $IsSender, $ForceFallback)

            $ErrorActionPreference = 'Stop'
            $ProgressPreference = 'SilentlyContinue'
            Import-Module $Manifest -Force
            & (Get-Module KlipAround) {
                param($SharedClipboard, $ReceiverReady, $IsSenderRunspace, $ForceRaw)
                $script:testClipboard = $SharedClipboard
                $script:testReceiverReady = $ReceiverReady
                $script:testIsSender = $IsSenderRunspace
                if ($ForceRaw) {
                    function script:Test-KlipAroundZstandardRawOnlyFallback { return $true }
                }
                function script:Get-KlipAroundClipboardText {
                    if ([string]::IsNullOrWhiteSpace($script:testClipboard.Text)) {
                        throw 'Clipboard is empty.'
                    }
                    return $script:testClipboard.Text
                }
                function script:Set-KlipAroundClipboardText {
                    param([string]$Text)
                    $message = ConvertFrom-KlipAroundEnvelope -Text $Text
                    if ($message.MessageType -eq 'HELLO') {
                        $script:testClipboard.OfferObserved = $true
                        $script:testClipboard.OfferPresent = $message.Payload.PSObject.Properties.Name -contains 'CompressionOffers'
                    }
                    if ($message.MessageType -eq 'HELLO_ACK') {
                        $script:testClipboard.SelectionObserved = $true
                        $script:testClipboard.SelectionPresent = $message.Payload.PSObject.Properties.Name -contains 'Compression'
                    }
                    if ($message.MessageType -eq 'DATA_BURST') {
                        foreach ($block in $message.Payload.Blocks) {
                            $script:testClipboard.BlockCount++
                            if ($block.PSObject.Properties.Name -contains 'Encoding') {
                                $script:testClipboard.EncodedBlockCount++
                            }
                        }
                    }
                    $script:testClipboard.Text = $Text
                }
                function script:New-KlipAroundClipboardListener {
                    if (-not $script:testIsSender) { $script:testReceiverReady.Set() }
                    return $null
                }
            } $Clipboard $Ready $IsSender $ForceFallback

            if ($IsSender) {
                if (-not $Ready.Wait(10000)) { throw 'Receiver did not become ready.' }
                Send-KlipAround -Path $Source -SessionId $SessionId -BlockSize 4096 -WindowSize 2 -TimeoutSeconds 10 -PassThru
            }
            else {
                Receive-KlipAround -DestinationPath $Destination -SessionId $SessionId -TimeoutSeconds 10 -PassThru
            }
        }

        $receiver = [powershell]::Create()
        $sender = [powershell]::Create()
        try {
            [void]$receiver.AddScript($runEndpoint.ToString()).AddArgument($manifest).AddArgument($clipboard).AddArgument($ready).AddArgument($sessionId).AddArgument($source).AddArgument($destination).AddArgument($false).AddArgument($forceFallback)
            $receiveAsync = $receiver.BeginInvoke()
            [void]$sender.AddScript($runEndpoint.ToString()).AddArgument($manifest).AddArgument($clipboard).AddArgument($ready).AddArgument($sessionId).AddArgument($source).AddArgument($destination).AddArgument($true).AddArgument($forceFallback)
            $sendAsync = $sender.BeginInvoke()
            if (-not $sendAsync.AsyncWaitHandle.WaitOne(60000)) { throw 'Sender did not complete.' }
            $sendResult = @($sender.EndInvoke($sendAsync))
            if (-not $receiveAsync.AsyncWaitHandle.WaitOne(30000)) { throw 'Receiver did not complete.' }
            $receiveResult = @($receiver.EndInvoke($receiveAsync))

            $sendResult.Count | Should -Be 1
            $receiveResult.Count | Should -Be 1
            $clipboard.OfferObserved | Should -BeTrue
            $clipboard.SelectionObserved | Should -BeTrue
            $clipboard.OfferPresent | Should -BeFalse
            $clipboard.SelectionPresent | Should -BeFalse
            $clipboard.BlockCount | Should -BeGreaterThan 1
            $clipboard.EncodedBlockCount | Should -Be 0
            @($sender.Streams.Warning).Count | Should -Be 1
            @($receiver.Streams.Warning).Count | Should -Be 1
            $sender.Streams.Warning[0].Message | Should -BeLike '*raw blocks*'
            $receiver.Streams.Warning[0].Message | Should -BeLike '*raw blocks*'
            (Get-FileHash -LiteralPath $receiveResult[0].FullName -Algorithm SHA256).Hash |
                Should -BeExactly (Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash
        }
        finally {
            if ($sender.InvocationStateInfo.State -eq 'Running') { $sender.Stop() }
            if ($receiver.InvocationStateInfo.State -eq 'Running') { $receiver.Stop() }
            $sender.Dispose()
            $receiver.Dispose()
            $ready.Dispose()
        }
    }
}

Describe 'KlipAround compression negotiation helpers' {
    InModuleScope KlipAround {
        It 'selects a supported offer but keeps legacy and locally disabled sessions raw' {
            $legacyPayload = [pscustomobject]@{ FileCount = 0 }
            $legacyOffer = Resolve-KlipAroundCompressionOffers -Payload $legacyPayload
            $legacyOffer | Should -BeNullOrEmpty

            $offeredPayload = [pscustomobject]@{ CompressionOffers = @('future-codec', 'zstd') }
            Resolve-KlipAroundCompressionOffers -Payload $offeredPayload |
                Should -BeExactly 'zstd'
            Resolve-KlipAroundCompressionOffers -Payload $offeredPayload -NoCompression |
                Should -BeNullOrEmpty
        }

        It 'rejects malformed or duplicate offers' -TestCases @(
            @{ Payload = [pscustomobject]@{ CompressionOffers = 'zstd' } }
            @{ Payload = [pscustomobject]@{ CompressionOffers = @('zstd', '') } }
            @{ Payload = [pscustomobject]@{ CompressionOffers = @('zstd', 'zstd') } }
        ) {
            param($Payload)
            { Resolve-KlipAroundCompressionOffers -Payload $Payload } | Should -Throw
        }

        It 'accepts only a well-formed selection included in the sender offer' {
            $selected = [pscustomobject]@{ Compression = 'zstd' }
            Resolve-KlipAroundCompressionSelection -Payload $selected -OfferedFormats @('zstd') |
                Should -BeExactly 'zstd'

            $raw = [pscustomobject]@{ Accepted = $true }
            Resolve-KlipAroundCompressionSelection -Payload $raw -OfferedFormats @() |
                Should -BeNullOrEmpty
        }

        It 'rejects malformed or unoffered selections' -TestCases @(
            @{ Payload = [pscustomobject]@{ Compression = '' }; Offers = @('zstd') }
            @{ Payload = [pscustomobject]@{ Compression = 'gzip' }; Offers = @('zstd') }
            @{ Payload = [pscustomobject]@{ Compression = 'zstd' }; Offers = @() }
            @{ Payload = [pscustomobject]@{ Compression = @('zstd') }; Offers = @('zstd') }
        ) {
            param($Payload, $Offers)
            { Resolve-KlipAroundCompressionSelection -Payload $Payload -OfferedFormats $Offers } |
                Should -Throw
        }

        It 'covers the selected format with the authenticated message signature' {
            $message = New-KlipAroundMessage -SessionId 'compression-auth' -Role Receiver -MessageType HELLO_ACK -Payload @{
                Accepted = $true
                Compression = 'zstd'
                AuthSenderNonce = 'sender-nonce'
                AuthReceiverNonce = 'receiver-nonce'
            }
            Set-KlipAroundMessageAuthSignature -Message $message -AuthKey 'shared-secret'

            Test-KlipAroundMessageAuthSignature -Message $message -AuthKey 'shared-secret' |
                Should -BeTrue
            $message.Payload.Compression = $null
            Test-KlipAroundMessageAuthSignature -Message $message -AuthKey 'shared-secret' |
                Should -BeFalse
        }
    }
}

Describe 'KlipAround compression negotiation endpoints' {
    InModuleScope KlipAround {
        It 'offers Zstandard by default and omits the offer when disabled' -TestCases @(
            @{ NoCompression = $false; RawOnlyFallback = $false; ExpectedOffer = $true }
            @{ NoCompression = $true; RawOnlyFallback = $false; ExpectedOffer = $false }
            @{ NoCompression = $false; RawOnlyFallback = $true; ExpectedOffer = $false }
        ) {
            param($NoCompression, $RawOnlyFallback, $ExpectedOffer)
            $path = Join-Path $TestDrive 'compression-offer.bin'
            [IO.File]::WriteAllBytes($path, [byte[]]@(1, 2, 3))
            $script:compressionOfferMessages = [System.Collections.Generic.List[hashtable]]::new()
            $script:compressionAckValue = if ($ExpectedOffer) { 'zstd' } else { $null }
            $script:compressionRawOnlyFallback = $RawOnlyFallback
            $script:compressionRawOnlyWarning = $null

            Mock Test-KlipAroundZstandardRawOnlyFallback { $script:compressionRawOnlyFallback }
            Mock Write-Warning {
                param($Message)
                $script:compressionRawOnlyWarning = $Message
            }
            Mock Publish-KlipAroundMessage {
                param($Message)
                [void]$script:compressionOfferMessages.Add($Message)
                return $Message
            }
            Mock Wait-KlipAroundMessage {
                if ($ExpectedMessageType -eq 'HELLO_ACK') {
                    $payload = @{ Accepted = $true }
                    if ($null -ne $script:compressionAckValue) {
                        $payload.Compression = $script:compressionAckValue
                    }
                    return [pscustomobject]@{ MessageType = 'HELLO_ACK'; Payload = [pscustomobject]$payload }
                }
                throw 'Stop after compression handshake.'
            }

            if ($NoCompression) {
                { Send-KlipAround -Path $path -SessionId 'compression-offer' -TimeoutSeconds 1 -NoCompression } |
                    Should -Throw '*Stop after compression handshake*'
            }
            else {
                { Send-KlipAround -Path $path -SessionId 'compression-offer' -TimeoutSeconds 1 } |
                    Should -Throw '*Stop after compression handshake*'
            }

            if ($RawOnlyFallback -and -not $NoCompression) {
                $script:compressionRawOnlyWarning | Should -BeLike '*raw blocks*'
                Should -Invoke Write-Warning -Times 1 -Exactly
            }
            else {
                Should -Invoke Write-Warning -Times 0 -Exactly
            }

            $hello = @($script:compressionOfferMessages | Where-Object MessageType -eq 'HELLO')[0]
            if ($ExpectedOffer) {
                $hello.Payload.CompressionOffers | Should -BeExactly @('zstd')
            }
            else {
                $hello.Payload.ContainsKey('CompressionOffers') | Should -BeFalse
            }
            Should -Invoke Publish-KlipAroundMessage -Times 1 -Exactly -ParameterFilter { $Message.MessageType -eq 'HELLO' }
            Should -Invoke Publish-KlipAroundMessage -Times 1 -Exactly -ParameterFilter { $Message.MessageType -eq 'FILE_META' }
        }

        It 'rejects a selected format that was not offered' {
            $path = Join-Path $TestDrive 'compression-unoffered.bin'
            [IO.File]::WriteAllBytes($path, [byte[]]@(1))
            $script:compressionSelectionMessages = [System.Collections.Generic.List[hashtable]]::new()
            Mock Publish-KlipAroundMessage {
                param($Message)
                [void]$script:compressionSelectionMessages.Add($Message)
                return $Message
            }
            Mock Wait-KlipAroundMessage {
                return [pscustomobject]@{
                    MessageType = 'HELLO_ACK'
                    Payload = [pscustomobject]@{ Accepted = $true; Compression = 'zstd' }
                }
            }

            { Send-KlipAround -Path $path -SessionId 'compression-unoffered' -TimeoutSeconds 1 -NoCompression } |
                Should -Throw '*not offered*'
            Should -Invoke Publish-KlipAroundMessage -Times 0 -Exactly -ParameterFilter { $Message.MessageType -eq 'FILE_META' }
        }

        It 'signs the sender offer and accepts an authenticated selection' {
            $path = Join-Path $TestDrive 'compression-auth-sender.bin'
            [IO.File]::WriteAllBytes($path, [byte[]]@(1))
            $script:compressionAuthSenderMessages = [System.Collections.Generic.List[hashtable]]::new()
            $script:compressionAuthSenderAck = $null
            Mock Test-KlipAroundZstandardRawOnlyFallback { $false }
            Mock Publish-KlipAroundMessage {
                param($Message, $AuthKey)
                Set-KlipAroundMessageAuthSignature -Message $Message -AuthKey $AuthKey
                [void]$script:compressionAuthSenderMessages.Add($Message)
                return $Message
            }
            Mock Wait-KlipAroundMessage {
                if ($ExpectedMessageType -eq 'HELLO_ACK') {
                    $hello = @($script:compressionAuthSenderMessages | Where-Object MessageType -eq 'HELLO')[0]
                    $ack = New-KlipAroundMessage -SessionId 'compression-auth-sender' -Role Receiver -MessageType HELLO_ACK -Payload @{
                        Accepted = $true
                        Compression = 'zstd'
                        AuthSenderNonce = $hello.Payload.AuthSenderNonce
                        AuthReceiverNonce = 'receiver-nonce'
                    }
                    Set-KlipAroundMessageAuthSignature -Message $ack -AuthKey 'shared-secret'
                    $script:compressionAuthSenderAck = $ack
                    return ConvertFrom-KlipAroundEnvelope -Text (ConvertTo-KlipAroundEnvelope -Message $ack)
                }
                throw 'Stop after authenticated compression handshake.'
            }

            { Send-KlipAround -Path $path -SessionId 'compression-auth-sender' -TimeoutSeconds 1 -AuthKey 'shared-secret' } |
                Should -Throw '*Stop after authenticated compression handshake*'
            $hello = @($script:compressionAuthSenderMessages | Where-Object MessageType -eq 'HELLO')[0]
            $hello.Payload.CompressionOffers | Should -BeExactly @('zstd')
            Test-KlipAroundMessageAuthSignature -Message $hello -AuthKey 'shared-secret' |
                Should -BeTrue
            Test-KlipAroundMessageAuthSignature -Message $script:compressionAuthSenderAck -AuthKey 'shared-secret' |
                Should -BeTrue
        }

        It 'selects only the offered format and repeats it in HELLO acknowledgments' {
            $script:compressionReceiverWait = 0
            $script:compressionReceiverMessages = [System.Collections.Generic.List[hashtable]]::new()
            Mock Test-KlipAroundZstandardRawOnlyFallback { $false }
            Mock Publish-KlipAroundMessage {
                param($Message)
                [void]$script:compressionReceiverMessages.Add($Message)
                return $Message
            }
            Mock Wait-KlipAroundMessage {
                $script:compressionReceiverWait++
                switch ($script:compressionReceiverWait) {
                    1 { return [pscustomobject]@{ MessageType = 'HELLO'; Payload = [pscustomobject]@{ FileCount = 0; CompressionOffers = @('zstd') } } }
                    2 { return [pscustomobject]@{ MessageType = 'FIN'; Payload = [pscustomobject]@{ AckGraceSeconds = 3 } } }
                    3 { return [pscustomobject]@{ MessageType = 'HELLO'; Payload = [pscustomobject]@{ FileCount = 0; CompressionOffers = @('zstd') } } }
                    4 { return [pscustomobject]@{ MessageType = 'FIN'; Payload = [pscustomobject]@{ AckGraceSeconds = 3 } } }
                    default {
                        [Threading.Thread]::Sleep(300)
                        throw "Timed out waiting for message types 'FIN', 'HELLO'."
                    }
                }
            }

            Receive-KlipAround -DestinationPath $TestDrive -SessionId 'compression-repeat' -TimeoutSeconds 1

            $acks = @($script:compressionReceiverMessages | Where-Object MessageType -eq 'HELLO_ACK')
            $acks.Count | Should -Be 2
            foreach ($ack in $acks) {
                $ack.Payload.Compression | Should -BeExactly 'zstd'
            }
        }

        It 'rejects a repeated HELLO that changes the compression offer' {
            $script:compressionChangedOfferWait = 0
            $script:compressionChangedOfferMessages = [System.Collections.Generic.List[hashtable]]::new()
            Mock Test-KlipAroundZstandardRawOnlyFallback { $false }
            Mock Publish-KlipAroundMessage {
                param($Message)
                [void]$script:compressionChangedOfferMessages.Add($Message)
                return $Message
            }
            Mock Wait-KlipAroundMessage {
                $script:compressionChangedOfferWait++
                switch ($script:compressionChangedOfferWait) {
                    1 { return [pscustomobject]@{ MessageType = 'HELLO'; Payload = [pscustomobject]@{ FileCount = 0; CompressionOffers = @('zstd') } } }
                    2 { return [pscustomobject]@{ MessageType = 'FIN'; Payload = [pscustomobject]@{ AckGraceSeconds = 3 } } }
                    3 { return [pscustomobject]@{ MessageType = 'HELLO'; Payload = [pscustomobject]@{ FileCount = 0 } } }
                }
                throw "Timed out waiting for message types 'FIN', 'HELLO'."
            }

            { Receive-KlipAround -DestinationPath $TestDrive -SessionId 'compression-changed-offer' -TimeoutSeconds 1 } |
                Should -Throw '*changed the session compression offers*'
            Should -Invoke Publish-KlipAroundMessage -Times 1 -Exactly -ParameterFilter { $Message.MessageType -eq 'HELLO_ACK' }
        }

        It 'does not select compression when the receiver disables it' {
            $script:compressionReceiverMessages = [System.Collections.Generic.List[hashtable]]::new()
            $script:compressionReceiverRawWait = 0
            Mock Publish-KlipAroundMessage {
                param($Message)
                [void]$script:compressionReceiverMessages.Add($Message)
                return $Message
            }
            Mock Wait-KlipAroundMessage {
                $script:compressionReceiverRawWait++
                if ($script:compressionReceiverRawWait -eq 1) {
                    return [pscustomobject]@{ MessageType = 'HELLO'; Payload = [pscustomobject]@{ FileCount = 0; CompressionOffers = @('zstd') } }
                }
                throw 'Stop after raw-mode acknowledgment.'
            }

            { Receive-KlipAround -DestinationPath $TestDrive -SessionId 'compression-receiver-raw' -TimeoutSeconds 1 -NoCompression } |
                Should -Throw '*Stop after raw-mode acknowledgment*'
            $ack = @($script:compressionReceiverMessages | Where-Object MessageType -eq 'HELLO_ACK')[0]
            $ack.Payload.ContainsKey('Compression') | Should -BeFalse
        }

        It 'automatically uses raw-only negotiation and warns on Core 3.1' {
            $script:compressionReceiverMessages = [System.Collections.Generic.List[hashtable]]::new()
            $script:compressionReceiverRawWait = 0
            $script:compressionRawOnlyWarning = $null
            Mock Test-KlipAroundZstandardRawOnlyFallback { $true }
            Mock Write-Warning {
                param($Message)
                $script:compressionRawOnlyWarning = $Message
            }
            Mock Publish-KlipAroundMessage {
                param($Message)
                [void]$script:compressionReceiverMessages.Add($Message)
                return $Message
            }
            Mock Wait-KlipAroundMessage {
                $script:compressionReceiverRawWait++
                if ($script:compressionReceiverRawWait -eq 1) {
                    return [pscustomobject]@{ MessageType = 'HELLO'; Payload = [pscustomobject]@{ FileCount = 0; CompressionOffers = @('zstd') } }
                }
                throw 'Stop after raw-mode acknowledgment.'
            }

            { Receive-KlipAround -DestinationPath $TestDrive -SessionId 'compression-core31-raw' -TimeoutSeconds 1 } |
                Should -Throw '*Stop after raw-mode acknowledgment*'
            $ack = @($script:compressionReceiverMessages | Where-Object MessageType -eq 'HELLO_ACK')[0]
            $ack.Payload.ContainsKey('Compression') | Should -BeFalse
            $script:compressionRawOnlyWarning | Should -BeLike '*raw blocks*'
            Should -Invoke Write-Warning -Times 1 -Exactly
        }

        It 'signs the receiver selection in an authenticated HELLO acknowledgment' {
            $script:compressionAuthReceiverMessages = [System.Collections.Generic.List[hashtable]]::new()
            $script:compressionAuthReceiverWait = 0
            Mock Test-KlipAroundZstandardRawOnlyFallback { $false }
            $helloMessage = New-KlipAroundMessage -SessionId 'compression-auth-receiver' -Role Sender -MessageType HELLO -Payload @{
                FileCount = 0
                CompressionOffers = @('zstd')
                AuthRequired = $true
                AuthSenderNonce = 'sender-nonce'
            }
            Set-KlipAroundMessageAuthSignature -Message $helloMessage -AuthKey 'shared-secret'
            $hello = ConvertFrom-KlipAroundEnvelope -Text (ConvertTo-KlipAroundEnvelope -Message $helloMessage)
            Mock Publish-KlipAroundMessage {
                param($Message, $AuthKey)
                Set-KlipAroundMessageAuthSignature -Message $Message -AuthKey $AuthKey
                [void]$script:compressionAuthReceiverMessages.Add($Message)
                return $Message
            }
            Mock Wait-KlipAroundMessage {
                $script:compressionAuthReceiverWait++
                if ($script:compressionAuthReceiverWait -eq 1) {
                    return $hello
                }
                throw 'Stop after authenticated receiver selection.'
            }

            { Receive-KlipAround -DestinationPath $TestDrive -SessionId 'compression-auth-receiver' -TimeoutSeconds 1 -AuthKey 'shared-secret' } |
                Should -Throw '*Stop after authenticated receiver selection*'
            $ack = @($script:compressionAuthReceiverMessages | Where-Object MessageType -eq 'HELLO_ACK')[0]
            $ack.Payload.Compression | Should -BeExactly 'zstd'
            Test-KlipAroundMessageAuthSignature -Message $ack -AuthKey 'shared-secret' |
                Should -BeTrue
        }

        It 'rejects a malformed offer before acknowledging HELLO' {
            $script:compressionReceiverMessages = [System.Collections.Generic.List[hashtable]]::new()
            Mock Publish-KlipAroundMessage {
                param($Message)
                [void]$script:compressionReceiverMessages.Add($Message)
                return $Message
            }
            Mock Wait-KlipAroundMessage {
                return [pscustomobject]@{ MessageType = 'HELLO'; Payload = [pscustomobject]@{ FileCount = 0; CompressionOffers = 'zstd' } }
            }

            { Receive-KlipAround -DestinationPath $TestDrive -SessionId 'compression-malformed-offer' -TimeoutSeconds 1 } |
                Should -Throw '*malformed CompressionOffers*'
            Should -Invoke Publish-KlipAroundMessage -Times 0 -Exactly -ParameterFilter { $Message.MessageType -eq 'HELLO_ACK' }
        }
    }
}

Describe 'KlipAround envelope and block helpers' {
    InModuleScope KlipAround {
        It 'round-trips protocol envelope text' {
            $message = New-KlipAroundMessage -SessionId 'session-1' -Role Sender -MessageType HELLO -Payload @{ Value = 'X' }
            $text = ConvertTo-KlipAroundEnvelope -Message $message
            $parsed = ConvertFrom-KlipAroundEnvelope -Text $text

            $parsed.Protocol | Should -Be 'KlipAround/2'
            $parsed.SessionId | Should -Be 'session-1'
            $parsed.Role | Should -Be 'Sender'
            $parsed.MessageType | Should -Be 'HELLO'
            $parsed.Payload.Value | Should -Be 'X'
        }

        It 'generates UUIDv7 monotonic message identifiers' {
            $ids = for ($i = 0; $i -lt 64; $i++) {
                (New-KlipAroundMessage -SessionId 'uuidv7' -Role Sender -MessageType HELLO).MessageId
            }

            foreach ($id in $ids) {
                $id | Should -Match '^[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$'
            }

            for ($i = 1; $i -lt $ids.Count; $i++) {
                ([string]::CompareOrdinal($ids[$i - 1], $ids[$i]) -lt 0) | Should -BeTrue
            }
        }

        It 'rolls UUIDv7 monotonic counters and advances timestamp on overflow' {
            $originalLastTimestampMs = [int64]$script:KlipAroundUuid7LastTimestampMs
            $originalRandA = [int]$script:KlipAroundUuid7RandA
            $originalRandB = [int64]$script:KlipAroundUuid7RandB
            try {
                $baseTimestamp = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds() + 1000

                $script:KlipAroundUuid7LastTimestampMs = $baseTimestamp
                $script:KlipAroundUuid7RandA = 9
                $script:KlipAroundUuid7RandB = $script:KlipAroundUuid7MaxRandB - 1

                [void](New-KlipAroundUuidV7)
                $script:KlipAroundUuid7LastTimestampMs | Should -Be $baseTimestamp
                $script:KlipAroundUuid7RandA | Should -Be 9
                $script:KlipAroundUuid7RandB | Should -Be $script:KlipAroundUuid7MaxRandB

                [void](New-KlipAroundUuidV7)
                $script:KlipAroundUuid7LastTimestampMs | Should -Be $baseTimestamp
                $script:KlipAroundUuid7RandA | Should -Be 10
                $script:KlipAroundUuid7RandB | Should -Be 0

                $script:KlipAroundUuid7RandA = $script:KlipAroundUuid7MaxRandA
                $script:KlipAroundUuid7RandB = $script:KlipAroundUuid7MaxRandB

                $overflowId = New-KlipAroundUuidV7
                $script:KlipAroundUuid7LastTimestampMs | Should -Be ($baseTimestamp + 1)
                $script:KlipAroundUuid7RandA | Should -Be 0
                $script:KlipAroundUuid7RandB | Should -Be 0
                $overflowId | Should -Match '^[0-9a-f]{8}-[0-9a-f]{4}-7000-8000-000000000000$'
            }
            finally {
                $script:KlipAroundUuid7LastTimestampMs = $originalLastTimestampMs
                $script:KlipAroundUuid7RandA = $originalRandA
                $script:KlipAroundUuid7RandB = $originalRandB
            }
        }

        It 'keeps payload expansion near one Base64 layer' {
            $bytes = New-Object byte[] 262144
            $block = New-KlipAroundDataBlock -Sequence 0 -Bytes $bytes -ChecksumAlgorithm SHA256
            $message = New-KlipAroundMessage -SessionId 'size-test' -Role Sender -MessageType DATA_BURST -Payload @{ Blocks = @($block) }
            $text = ConvertTo-KlipAroundEnvelope -Message $message
            [Text.Encoding]::UTF8.GetByteCount($text) | Should -BeLessThan ([int][Math]::Ceiling($bytes.Length * 4.0 / 3.0) + 1024)
            $parsed = ConvertFrom-KlipAroundEnvelope -Text $text
            $decoded = Expand-KlipAroundDataBlock -Block $parsed.Payload.Blocks[0] -ExpectedChecksumAlgorithm SHA256
            $decoded.Length | Should -Be $bytes.Length
        }

        It 'preserves marker text and non-ASCII characters inside JSON strings' {
            $value = "name-----END KLIPAROUND/2-----`n$([char]0x03BB)"
            $message = New-KlipAroundMessage -SessionId 'markers' -Role Sender -MessageType HELLO -Payload @{ Value = $value }
            $parsed = ConvertFrom-KlipAroundEnvelope -Text (ConvertTo-KlipAroundEnvelope -Message $message)
            $parsed.Payload.Value | Should -BeExactly $value
        }

        It 'rejects legacy version 1 envelopes' {
            $oldJson = '{"Protocol":"KlipAround/1"}'
            $oldBody = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($oldJson))
            $oldEnvelope = "-----BEGIN KLIPAROUND-----`n$oldBody`n-----END KLIPAROUND-----"
            { ConvertFrom-KlipAroundEnvelope -Text $oldEnvelope } | Should -Throw '*not a KlipAround envelope*'
        }

        It 'rejects envelopes that exceed the configured size limit' {
            $originalLimit = $script:KlipAroundEnvelopeMaxUtf8Bytes
            try {
                $script:KlipAroundEnvelopeMaxUtf8Bytes = 64
                $payload = @{ Value = ('A' * 128) }
                $message = New-KlipAroundMessage -SessionId 'limit-test' -Role Sender -MessageType HELLO -Payload $payload
                $text = ConvertTo-KlipAroundEnvelope -Message $message
                { ConvertFrom-KlipAroundEnvelope -Text $text } | Should -Throw '*exceeds maximum allowed size*'
            }
            finally {
                $script:KlipAroundEnvelopeMaxUtf8Bytes = $originalLimit
            }
        }

        It 'signs and validates protocol messages in authenticated mode' {
            $message = New-KlipAroundMessage -SessionId 'auth-1' -Role Sender -MessageType HELLO -Payload @{ AuthRequired = $true; AuthSenderNonce = 'sender-nonce' }
            Set-KlipAroundMessageAuthSignature -Message $message -AuthKey 'shared-secret'

            (Test-KlipAroundMessageAuthSignature -Message $message -AuthKey 'shared-secret') | Should -BeTrue
            (Test-KlipAroundMessageAuthSignature -Message $message -AuthKey 'wrong-secret') | Should -BeFalse
        }

        It 'generates a Base64 nonce containing the requested non-default byte length' {
            $nonce = New-KlipAroundAuthNonce -ByteLength 32

            [Convert]::FromBase64String($nonce).Length | Should -Be 32
        }

        It 'publishes a parseable envelope with authentication <Authenticated>' -TestCases @(
            @{ Authenticated = $false }
            @{ Authenticated = $true }
        ) {
            param($Authenticated)
            $message = New-KlipAroundMessage -SessionId 'publish' -Role Sender -MessageType HELLO -Payload @{
                FileCount = 0; AuthSenderNonce = 'sender-nonce'
            }
            $script:publishedEnvelope = $null
            Mock Set-KlipAroundClipboardText {
                param($Text)
                $script:publishedEnvelope = $Text
            }
            $publishParameters = @{ Message = $message; TimeoutSeconds = 3 }
            if ($Authenticated) { $publishParameters.AuthKey = 'shared-secret' }

            $published = Publish-KlipAroundMessage @publishParameters
            $parsed = ConvertFrom-KlipAroundEnvelope -Text $script:publishedEnvelope

            $published.MessageId | Should -Be $message.MessageId
            $parsed.MessageId | Should -Be $message.MessageId
            $parsed.SessionId | Should -Be 'publish'
            $parsed.MessageType | Should -Be 'HELLO'
            if ($Authenticated) {
                (Test-KlipAroundMessageAuthSignature -Message $parsed -AuthKey 'shared-secret') | Should -BeTrue
                (Test-KlipAroundMessageAuthSignature -Message $parsed -AuthKey 'wrong-secret') | Should -BeFalse
            }
            else {
                $parsed.Payload.PSObject.Properties.Name | Should -Not -Contain 'Auth'
            }
            Should -Invoke Set-KlipAroundClipboardText -Times 1 -Exactly -ParameterFilter { $TimeoutMilliseconds -eq 3000 }
        }

        It 'supports authenticated payload canonicalization when payload fields contain null values' {
            $message = New-KlipAroundMessage -SessionId 'auth-null' -Role Sender -MessageType FILE_META -Payload @{
                FileIndex       = 0
                Name            = 'null-field.bin'
                Length          = 16
                TotalBlocks     = 1
                BlockSize       = 16
                OptionalField   = $null
                AuthSenderNonce = 'sender-nonce'
            }

            { Set-KlipAroundMessageAuthSignature -Message $message -AuthKey 'shared-secret' } | Should -Not -Throw
            (Test-KlipAroundMessageAuthSignature -Message $message -AuthKey 'shared-secret') | Should -BeTrue

            $parsed = ConvertFrom-KlipAroundEnvelope -Text (ConvertTo-KlipAroundEnvelope -Message $message)
            $parsed.Payload.PSObject.Properties.Name | Should -Contain 'OptionalField'
            $parsed.Payload.OptionalField | Should -BeNullOrEmpty
            (Test-KlipAroundMessageAuthSignature -Message $parsed -AuthKey 'shared-secret') | Should -BeTrue
        }

        It 'round-trips authenticated generic enumerable payloads with <BlockCount> blocks' -TestCases @(
            @{ BlockCount = 0 }
            @{ BlockCount = 1 }
            @{ BlockCount = 2 }
        ) {
            param($BlockCount)
            $blocks = [System.Collections.Generic.List[hashtable]]::new()
            for ($i = 0; $i -lt $BlockCount; $i++) {
                [void]$blocks.Add((New-KlipAroundDataBlock -Sequence $i -Bytes ([byte[]]@(1, 2, 3)) -ChecksumAlgorithm SHA256))
            }
            $message = New-KlipAroundMessage -SessionId 'auth-enum' -Role Sender -MessageType DATA_BURST -Payload @{
                FileIndex       = 0
                StartSeq        = 0
                Blocks          = $blocks
                AuthSenderNonce = 'sender-nonce'
            }

            { Set-KlipAroundMessageAuthSignature -Message $message -AuthKey 'shared-secret' } | Should -Not -Throw
            (Test-KlipAroundMessageAuthSignature -Message $message -AuthKey 'shared-secret') | Should -BeTrue

            $parsed = ConvertFrom-KlipAroundEnvelope -Text (ConvertTo-KlipAroundEnvelope -Message $message)
            ($parsed.Payload.Blocks -is [array]) | Should -BeTrue
            $parsed.Payload.Blocks.Count | Should -Be $BlockCount
            for ($i = 0; $i -lt $BlockCount; $i++) {
                $parsed.Payload.Blocks[$i].Seq | Should -Be $i
            }
            (Test-KlipAroundMessageAuthSignature -Message $parsed -AuthKey 'shared-secret') | Should -BeTrue
        }

        It 'keeps auth signatures valid when timestamps have trailing-zero ticks after round-trip parsing' {
            $message = New-KlipAroundMessage -SessionId 'auth-ts' -Role Sender -MessageType HELLO -Payload @{
                AuthRequired    = $true
                AuthSenderNonce = 'sender-nonce'
                StartedUtc      = '2026-01-01T00:00:00.1200000Z'
            }
            $message.TimestampUtc = '2026-01-01T00:00:00.4500000Z'
            Set-KlipAroundMessageAuthSignature -Message $message -AuthKey 'shared-secret'

            $parsed = ConvertFrom-KlipAroundEnvelope -Text (ConvertTo-KlipAroundEnvelope -Message $message)
            (Test-KlipAroundMessageAuthSignature -Message $parsed -AuthKey 'shared-secret') | Should -BeTrue
        }

        It 'detects tampered authenticated messages' {
            $message = New-KlipAroundMessage -SessionId 'auth-2' -Role Sender -MessageType FILE_META -Payload @{
                FileIndex       = 0
                Name            = 'sample.bin'
                Length          = 16
                TotalBlocks     = 1
                BlockSize       = 16
                AuthSenderNonce = 'sender-nonce'
            }
            Set-KlipAroundMessageAuthSignature -Message $message -AuthKey 'shared-secret'
            $message.Payload.Name = 'tampered.bin'

            (Test-KlipAroundMessageAuthSignature -Message $message -AuthKey 'shared-secret') | Should -BeFalse
        }

        It 'rejects unsigned messages when authentication is required' {
            $unsigned = New-KlipAroundMessage -SessionId 'auth-required' -Role Sender -MessageType HELLO -Payload @{
                AuthRequired    = $true
                AuthSenderNonce = 'nonce-a'
            }
            $signed = New-KlipAroundMessage -SessionId 'auth-required' -Role Sender -MessageType HELLO -Payload @{
                AuthRequired    = $true
                AuthSenderNonce = 'nonce-a'
            }
            Set-KlipAroundMessageAuthSignature -Message $signed -AuthKey 'shared-secret'

            $script:authRequiredMessages = @($unsigned, $signed)
            $script:authRequiredIndex = 0
            Mock New-KlipAroundClipboardListener { $null }
            Mock Start-Sleep { }
            Mock Get-KlipAroundClipboardText {
                $message = $script:authRequiredMessages[$script:authRequiredIndex]
                $script:authRequiredIndex++
                return ConvertTo-KlipAroundEnvelope -Message $message
            }

            $received = Wait-KlipAroundMessage -SessionId 'auth-required' -ExpectedRole Sender -ExpectedMessageType HELLO -TimeoutSeconds 1 -AuthKey 'shared-secret' -RequireAuthentication
            $received.MessageId | Should -Be $signed.MessageId
        }

        It 'throttles <InvalidPayload> warnings, resets after valid traffic, and accepts a signed message' -TestCases @(
            @{ InvalidPayload = 'malformed' }
            @{ InvalidPayload = 'invalidly signed' }
        ) {
            param($InvalidPayload)
            $sessionId = 'warning-throttle'
            $script:warningFrames = [System.Collections.Generic.Queue[string]]::new()
            $script:capturedWarnings = [System.Collections.Generic.List[string]]::new()
            for ($i = 1; $i -le 11; $i++) {
                if ($InvalidPayload -eq 'malformed') {
                    $text = "malformed-envelope-$i"
                }
                else {
                    $message = New-KlipAroundMessage -SessionId $sessionId -Role Sender -MessageType HELLO -Payload @{
                        AuthRequired = $true; AuthSenderNonce = 'sender-nonce'
                    }
                    Set-KlipAroundMessageAuthSignature -Message $message -AuthKey 'wrong-secret'
                    $text = ConvertTo-KlipAroundEnvelope -Message $message
                }
                $script:warningFrames.Enqueue($text)
            }
            $rejectedText = $text
            $otherSession = New-KlipAroundMessage -SessionId 'other-session' -Role Sender -MessageType HELLO -Payload @{
                AuthRequired = $true; AuthSenderNonce = 'sender-nonce'
            }
            Set-KlipAroundMessageAuthSignature -Message $otherSession -AuthKey 'shared-secret'
            $script:warningFrames.Enqueue((ConvertTo-KlipAroundEnvelope -Message $otherSession))
            $script:warningFrames.Enqueue($rejectedText)
            $accepted = New-KlipAroundMessage -SessionId $sessionId -Role Sender -MessageType HELLO -Payload @{
                AuthRequired = $true; AuthSenderNonce = 'sender-nonce'
            }
            Set-KlipAroundMessageAuthSignature -Message $accepted -AuthKey 'shared-secret'
            $script:warningFrames.Enqueue((ConvertTo-KlipAroundEnvelope -Message $accepted))

            Mock New-KlipAroundClipboardListener { $null }
            Mock Start-Sleep { }
            Mock Get-KlipAroundPollJitterMilliseconds { 0 }
            Mock Get-KlipAroundClipboardText { $script:warningFrames.Dequeue() }
            Mock Write-Warning {
                param($Message)
                [void]$script:capturedWarnings.Add([string]$Message)
            }

            $received = Wait-KlipAroundMessage -SessionId $sessionId -ExpectedRole Sender -ExpectedMessageType HELLO -TimeoutSeconds 10 -AuthKey 'shared-secret' -RequireAuthentication

            $received.MessageId | Should -Be $accepted.MessageId
            $kind = if ($InvalidPayload -eq 'malformed') { 'malformed' } else { 'unauthenticated or invalidly signed' }
            @($script:capturedWarnings.ToArray()) | Should -Be @(
                "Ignored 1 $kind clipboard payload(s) while waiting for session '$sessionId'."
                "Ignored 10 $kind clipboard payload(s) while waiting for session '$sessionId'."
                "Ignored 1 $kind clipboard payload(s) while waiting for session '$sessionId'."
            )
            $script:warningFrames.Count | Should -Be 0
            Should -Invoke Get-KlipAroundClipboardText -Times 14 -Exactly
        }

        It 'rejects replayed authentication digests when replay tracking is configured' {
            $replayed = New-KlipAroundMessage -SessionId 'auth-replay' -Role Sender -MessageType HELLO -Payload @{
                AuthRequired    = $true
                AuthSenderNonce = 'nonce-a'
            }
            $accepted = New-KlipAroundMessage -SessionId 'auth-replay' -Role Sender -MessageType HELLO -Payload @{
                AuthRequired    = $true
                AuthSenderNonce = 'nonce-a'
            }
            Set-KlipAroundMessageAuthSignature -Message $replayed -AuthKey 'shared-secret'
            Set-KlipAroundMessageAuthSignature -Message $accepted -AuthKey 'shared-secret'

            $seenAuthDigests = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
            $seenAuthDigestOrder = New-Object 'System.Collections.Generic.Queue[string]'
            [void]$seenAuthDigests.Add((Get-KlipAroundAuthSignature -Message $replayed))

            $script:authReplayMessages = @($replayed, $accepted)
            $script:authReplayIndex = 0
            Mock New-KlipAroundClipboardListener { $null }
            Mock Start-Sleep { }
            Mock Get-KlipAroundClipboardText {
                $message = $script:authReplayMessages[$script:authReplayIndex]
                $script:authReplayIndex++
                return ConvertTo-KlipAroundEnvelope -Message $message
            }

            $received = Wait-KlipAroundMessage -SessionId 'auth-replay' -ExpectedRole Sender -ExpectedMessageType HELLO -TimeoutSeconds 1 -AuthKey 'shared-secret' -RequireAuthentication -SeenAuthDigests $seenAuthDigests -SeenAuthDigestOrder $seenAuthDigestOrder
            $received.MessageId | Should -Be $accepted.MessageId
        }

        It 'evicts old authentication digests while rejecting retained replays without a message watermark' {
            $messages = @(for ($i = 0; $i -lt 4; $i++) {
                $message = New-KlipAroundMessage -SessionId 'bounded-auth' -Role Sender -MessageType HELLO -Payload @{
                    AuthRequired = $true; AuthSenderNonce = 'sender-nonce'
                }
                Set-KlipAroundMessageAuthSignature -Message $message -AuthKey 'shared-secret'
                $message
            })
            $digests = @($messages | ForEach-Object { Get-KlipAroundAuthSignature -Message $_ })
            $seen = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
            $order = [System.Collections.Generic.Queue[string]]::new()
            $script:boundedAuthFrames = [System.Collections.Generic.Queue[string]]::new()
            Mock New-KlipAroundClipboardListener { $null }
            Mock Start-Sleep { }
            Mock Get-KlipAroundClipboardText { $script:boundedAuthFrames.Dequeue() }
            Mock Write-Debug { }
            $waitParameters = @{
                SessionId = 'bounded-auth'; ExpectedRole = 'Sender'; ExpectedMessageType = 'HELLO'
                TimeoutSeconds = 5; AuthKey = 'shared-secret'; RequireAuthentication = $true
                SeenAuthDigests = $seen; SeenAuthDigestOrder = $order; SeenAuthDigestsMaxCount = 2
            }

            for ($i = 0; $i -lt 3; $i++) {
                $script:boundedAuthFrames.Enqueue((ConvertTo-KlipAroundEnvelope -Message $messages[$i]))
                $received = Wait-KlipAroundMessage @waitParameters
                $received.MessageId | Should -Be $messages[$i].MessageId
                $seen.Count | Should -BeLessOrEqual 2
                $order.Count | Should -BeLessOrEqual 2
            }
            $seen.Count | Should -Be 2
            $seen.Contains($digests[0]) | Should -BeFalse
            $seen.Contains($digests[1]) | Should -BeTrue
            $seen.Contains($digests[2]) | Should -BeTrue
            @($order.ToArray()) | Should -Be @($digests[1], $digests[2])

            $script:boundedAuthFrames.Enqueue((ConvertTo-KlipAroundEnvelope -Message $messages[2]))
            $script:boundedAuthFrames.Enqueue((ConvertTo-KlipAroundEnvelope -Message $messages[3]))
            $received = Wait-KlipAroundMessage @waitParameters -Debug

            $received.MessageId | Should -Be $messages[3].MessageId
            $seen.Count | Should -Be 2
            $seen.Contains($digests[1]) | Should -BeFalse
            $seen.Contains($digests[2]) | Should -BeTrue
            $seen.Contains($digests[3]) | Should -BeTrue
            @($order.ToArray()) | Should -Be @($digests[2], $digests[3])
            Should -Invoke Get-KlipAroundClipboardText -Times 5 -Exactly
            Should -Invoke Write-Debug -Times 1 -Exactly -ParameterFilter { $Message -like '*replayed authentication digest*' }
        }

        It 'ignores sent and previously seen message IDs' {
            $ignoredMessage = New-KlipAroundMessage -SessionId 'dedup' -Role Sender -MessageType HELLO
            $seenMessage = New-KlipAroundMessage -SessionId 'dedup' -Role Sender -MessageType HELLO
            $newMessage = New-KlipAroundMessage -SessionId 'dedup' -Role Sender -MessageType HELLO
            $ignored = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
            $seen = [System.Collections.Generic.HashSet[string]]::new()
            [void]$ignored.Add($ignoredMessage.MessageId.ToUpperInvariant())
            [void]$seen.Add($seenMessage.MessageId)
            $script:dedupMessages = @($ignoredMessage, $seenMessage, $newMessage)
            $script:dedupIndex = 0
            Mock New-KlipAroundClipboardListener { $null }
            Mock Start-Sleep { }
            Mock Write-Debug { }
            Mock Get-KlipAroundClipboardText {
                $message = $script:dedupMessages[$script:dedupIndex]
                $script:dedupIndex++
                return ConvertTo-KlipAroundEnvelope -Message $message
            }

            $received = Wait-KlipAroundMessage -SessionId 'dedup' -ExpectedRole Sender -ExpectedMessageType HELLO -TimeoutSeconds 1 -IgnoreMessageIds $ignored -SeenMessageIds $seen -Debug
            $received.MessageId | Should -Be $newMessage.MessageId
            $seen.Contains($newMessage.MessageId) | Should -BeTrue
            $ignored.Count | Should -Be 1
            Should -Invoke Write-Debug -Times 1 -Exactly -ParameterFilter { $Message -like '*probably self-published*' }
            Should -Invoke Write-Debug -Times 1 -Exactly -ParameterFilter { $Message -like '*duplicate message already processed*' }
        }

        It 'ignores stale monotonic message IDs before dedupe checks' {
            $olderMessage = New-KlipAroundMessage -SessionId 'monotonic' -Role Sender -MessageType HELLO
            $newerMessage = New-KlipAroundMessage -SessionId 'monotonic' -Role Sender -MessageType HELLO
            $acceptedMessage = New-KlipAroundMessage -SessionId 'monotonic' -Role Sender -MessageType HELLO
            $lastAcceptedMessageId = $newerMessage.MessageId
            $seen = [System.Collections.Generic.HashSet[string]]::new()
            $seenOrder = New-Object 'System.Collections.Generic.Queue[string]'
            $script:monotonicMessages = @($olderMessage, $acceptedMessage)
            $script:monotonicIndex = 0
            Mock New-KlipAroundClipboardListener { $null }
            Mock Start-Sleep { }
            Mock Write-Debug { }
            Mock Get-KlipAroundClipboardText {
                $message = $script:monotonicMessages[$script:monotonicIndex]
                $script:monotonicIndex++
                return ConvertTo-KlipAroundEnvelope -Message $message
            }

            $received = Wait-KlipAroundMessage -SessionId 'monotonic' -ExpectedRole Sender -ExpectedMessageType HELLO -TimeoutSeconds 1 -SeenMessageIds $seen -SeenMessageIdOrder $seenOrder -LastAcceptedMessageId ([ref]$lastAcceptedMessageId) -Debug
            $received.MessageId | Should -Be $acceptedMessage.MessageId
            $lastAcceptedMessageId | Should -Be $acceptedMessage.MessageId
            $seen.Contains($olderMessage.MessageId) | Should -BeFalse
            $seen.Contains($acceptedMessage.MessageId) | Should -BeTrue
            Should -Invoke Write-Debug -Times 1 -Exactly -ParameterFilter { $Message -like '*monotonic watermark*' }
        }

        It 'bounds seen message ID history with configured max count' {
            $messages = @(
                (New-KlipAroundMessage -SessionId 'seen-window' -Role Sender -MessageType HELLO),
                (New-KlipAroundMessage -SessionId 'seen-window' -Role Sender -MessageType HELLO),
                (New-KlipAroundMessage -SessionId 'seen-window' -Role Sender -MessageType HELLO)
            )
            $seen = [System.Collections.Generic.HashSet[string]]::new()
            $seenOrder = New-Object 'System.Collections.Generic.Queue[string]'
            $lastAcceptedMessageId = $null
            Mock New-KlipAroundClipboardListener { $null }
            Mock Start-Sleep { }
            Mock Get-KlipAroundClipboardText {
                return ConvertTo-KlipAroundEnvelope -Message $messages[$script:seenWindowIndex]
            }

            for ($script:seenWindowIndex = 0; $script:seenWindowIndex -lt $messages.Count; $script:seenWindowIndex++) {
                $received = Wait-KlipAroundMessage -SessionId 'seen-window' -ExpectedRole Sender -ExpectedMessageType HELLO -TimeoutSeconds 1 -SeenMessageIds $seen -SeenMessageIdOrder $seenOrder -SeenMessageIdsMaxCount 2 -LastAcceptedMessageId ([ref]$lastAcceptedMessageId)
                $received.MessageId | Should -Be $messages[$script:seenWindowIndex].MessageId
            }

            $seen.Count | Should -Be 2
            $seen.Contains($messages[0].MessageId) | Should -BeFalse
            $seen.Contains($messages[1].MessageId) | Should -BeTrue
            $seen.Contains($messages[2].MessageId) | Should -BeTrue
            $seenOrder.Count | Should -Be 2
            $lastAcceptedMessageId | Should -Be $messages[2].MessageId
        }

        It 'round-trips data block with checksum verification' {
            $bytes = [byte[]](1..50)
            $block = New-KlipAroundDataBlock -Sequence 2 -Bytes $bytes
            $decoded = Expand-KlipAroundDataBlock -Block ([pscustomobject]$block)
            [Convert]::ToBase64String($decoded) | Should -Be ([Convert]::ToBase64String($bytes))
        }

        It 'supports SHA256 block checksum mode' {
            $bytes = [byte[]](50..99)
            $block = New-KlipAroundDataBlock -Sequence 4 -Bytes $bytes -ChecksumAlgorithm SHA256
            $decoded = Expand-KlipAroundDataBlock -Block ([pscustomobject]$block) -ExpectedChecksumAlgorithm SHA256
            [Convert]::ToBase64String($decoded) | Should -Be ([Convert]::ToBase64String($bytes))
        }

        It 'rejects unnegotiated block encoding <Encoding> even when data and checksum are valid' -TestCases @(
            @{ Encoding = 'zstd' }
            @{ Encoding = 'unknown' }
            @{ Encoding = '' }
        ) {
            param($Encoding)
            $block = New-KlipAroundDataBlock -Sequence 0 -Bytes ([byte[]]@(1, 2, 3))
            $block.Encoding = $Encoding
            $caseSensitiveBlock = [System.Collections.Generic.Dictionary[string, object]]::new([StringComparer]::Ordinal)
            foreach ($key in $block.Keys) {
                if ($key -ne 'Encoding') { $caseSensitiveBlock.Add($key, $block[$key]) }
            }
            $caseSensitiveBlock.Add('ENCODING', $Encoding)

            foreach ($value in @($block, [pscustomobject]$block)) {
                { Expand-KlipAroundDataBlock -Block $value } |
                    Should -Throw '*unnegotiated*encoding*'
            }
            { Expand-KlipAroundDataBlock -Block $caseSensitiveBlock } |
                Should -Throw '*malformed encoding property*'
        }

        It 'creates a compressed block only when compression is negotiated and beneficial' {
            $bytes = [Text.Encoding]::UTF8.GetBytes(('original payload ' * 20))
            $compressedBytes = [byte[]]@(1, 2, 3)
            Mock Compress-KlipAroundZstandardBytes { return ,$compressedBytes }

            $rawBlock = New-KlipAroundDataBlock -Sequence 1 -Bytes $bytes
            $compressedBlock = New-KlipAroundDataBlock -Sequence 1 -Bytes $bytes -UseCompression

            $rawBlock.ContainsKey('Encoding') | Should -BeFalse
            $compressedBlock.Encoding | Should -BeExactly 'zstd'
            $compressedBlock.CompressedLength | Should -Be 3
            $compressedBlock.Length | Should -Be $bytes.Length
            $compressedBlock.Checksum | Should -BeExactly $rawBlock.Checksum
            Should -Invoke Compress-KlipAroundZstandardBytes -Times 1 -Exactly
        }

        It 'decodes only negotiated compressed blocks and verifies original bytes' {
            $originalBytes = [Text.Encoding]::UTF8.GetBytes('original payload')
            $compressedBytes = [byte[]]@(1, 2, 3)
            $block = New-KlipAroundDataBlock -Sequence 2 -Bytes $originalBytes
            $block.Data = [Convert]::ToBase64String($compressedBytes)
            $block.Encoding = 'zstd'
            $block.CompressedLength = $compressedBytes.Length
            Mock Expand-KlipAroundZstandardBytes { return ,$originalBytes }

            { Expand-KlipAroundDataBlock -Block $block } | Should -Throw '*unnegotiated*encoding*'
            $decoded = Expand-KlipAroundDataBlock -Block $block -NegotiatedEncoding zstd

            [Convert]::ToBase64String($decoded) |
                Should -BeExactly ([Convert]::ToBase64String($originalBytes))
            Should -Invoke Expand-KlipAroundZstandardBytes -Times 1 -Exactly -ParameterFilter {
                $ExpectedLength -eq $originalBytes.Length -and
                [Convert]::ToBase64String($CompressedBytes) -eq [Convert]::ToBase64String([byte[]]@(1, 2, 3))
            }
        }

        It 'rejects malformed compressed length before invoking the decoder' {
            $bytes = [Text.Encoding]::UTF8.GetBytes('original payload')
            $block = New-KlipAroundDataBlock -Sequence 3 -Bytes $bytes
            $block.Data = [Convert]::ToBase64String([byte[]]@(1, 2, 3))
            $block.Encoding = 'zstd'
            $block.CompressedLength = 4
            Mock Expand-KlipAroundZstandardBytes { throw 'Decoder must not be called.' }

            { Expand-KlipAroundDataBlock -Block $block -NegotiatedEncoding zstd } |
                Should -Throw '*invalid compressed byte length*'
            Should -Invoke Expand-KlipAroundZstandardBytes -Times 0 -Exactly
        }

        It 'rejects checksum mismatch after negotiated decompression' {
            $originalBytes = [Text.Encoding]::UTF8.GetBytes('original payload')
            $block = New-KlipAroundDataBlock -Sequence 4 -Bytes $originalBytes
            $block.Data = [Convert]::ToBase64String([byte[]]@(1, 2, 3))
            $block.Encoding = 'zstd'
            $block.CompressedLength = 3
            Mock Expand-KlipAroundZstandardBytes { return ,([Text.Encoding]::UTF8.GetBytes('different payload')) }

            { Expand-KlipAroundDataBlock -Block $block -NegotiatedEncoding zstd } |
                Should -Throw '*checksum mismatch*'
        }

        It 'rejects blocks whose declared size exceeds allowed maximum' {
            $block = [pscustomobject]@{
                Seq               = 0
                Length            = 4097
                ChecksumAlgorithm = 'SHA256'
                Checksum          = (Get-KlipAroundBlockChecksumHexForByteArray -Bytes ([byte[]](1..4)) -Algorithm SHA256)
                Data              = [Convert]::ToBase64String([byte[]](1..4))
            }
            { Expand-KlipAroundDataBlock -Block $block -ExpectedChecksumAlgorithm SHA256 -MaximumLength 4096 } |
                Should -Throw '*exceeds allowed maximum*'
        }

        It 'rejects malformed data blocks (<Case>)' -TestCases @(
            @{ Case = 'checksum mismatch' }
            @{ Case = 'byte length mismatch' }
            @{ Case = 'invalid declared length' }
            @{ Case = 'checksum algorithm mismatch' }
            @{ Case = 'missing checksum value' }
            @{ Case = 'oversized encoded payload' }
        ) {
            param($Case)
            $block = [pscustomobject](New-KlipAroundDataBlock -Sequence 0 -Bytes ([byte[]]@(1, 2, 3)) -ChecksumAlgorithm CRC32C)
            $expand = { Expand-KlipAroundDataBlock -Block $block -ExpectedChecksumAlgorithm CRC32C }
            switch ($Case) {
                'checksum mismatch' { $block.Checksum = 'deadbeef'; $expected = '*checksum mismatch*' }
                'byte length mismatch' { $block.Length = 5; $expected = '*byte length mismatch*' }
                'invalid declared length' { $block.Length = 'abc'; $expected = '*invalid declared byte length*' }
                'checksum algorithm mismatch' { $expand = { Expand-KlipAroundDataBlock -Block $block -ExpectedChecksumAlgorithm SHA256 }; $expected = '*checksum algorithm mismatch*' }
                'missing checksum value' { $block.Checksum = ''; $expected = '*missing checksum value*' }
                'oversized encoded payload' { $block.Data = 'A' * 64; $block.Length = 10; $expand = { Expand-KlipAroundDataBlock -Block $block -MaximumLength 16 }; $expected = '*encoded payload exceeds allowed maximum size*' }
            }
            $expand | Should -Throw $expected
        }

        It 'matches CRC32C check values on cold and cached tables' {
            $script:KlipAroundCrc32cTable = $null
            $vectors = @(
                @{ Bytes = [byte[]]@(); Expected = '00000000' }
                @{ Bytes = [byte[]]@(0); Expected = '527D5351' }
                @{ Bytes = [byte[]](,255 * 32); Expected = '62A8AB43' }
                @{ Bytes = [byte[]](0..31); Expected = '46DD794E' }
                @{ Bytes = [Text.Encoding]::ASCII.GetBytes('123456789'); Expected = 'E3069283' }
            )
            foreach ($vector in $vectors) {
                Get-KlipAroundCrc32CHexForByteArray -Bytes $vector.Bytes | Should -BeExactly $vector.Expected
            }
        }

        It 'preserves empty and single-byte blocks with <Algorithm> checksums' -TestCases @(
            @{ Algorithm = 'SHA256' }
            @{ Algorithm = 'CRC32C' }
        ) {
            param($Algorithm)

            foreach ($bytes in @([byte[]]@(), [byte[]]@(42))) {
                $block = New-KlipAroundDataBlock -Sequence 0 -Bytes $bytes -ChecksumAlgorithm $Algorithm
                $decoded = Expand-KlipAroundDataBlock -Block ([pscustomobject]$block) -ExpectedChecksumAlgorithm $Algorithm
                ($decoded -is [byte[]]) | Should -BeTrue
                [Convert]::ToBase64String($decoded) | Should -Be ([Convert]::ToBase64String($bytes))
            }
        }
    }
}

Describe 'Module import paths' {
    It 'exports commands when the module path contains wildcard characters' {
        $sourceRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
        $moduleCopy = Join-Path (Get-Item -LiteralPath $TestDrive).FullName 'module-[literal]'
        [void][IO.Directory]::CreateDirectory($moduleCopy)
        foreach ($item in @('KlipAround.psd1', 'KlipAround.psm1', 'Private', 'Public')) {
            Copy-Item -LiteralPath (Join-Path $sourceRoot $item) -Destination $moduleCopy -Recurse
        }
        $runspace = [powershell]::Create()
        try {
            $null = $runspace.AddCommand('Import-Module').AddParameter('Name', (Join-Path $moduleCopy 'KlipAround.psd1')).AddParameter('PassThru', $true)
            $module = @($runspace.Invoke())
            if ($runspace.HadErrors) { throw ($runspace.Streams.Error | Out-String) }
            $module.Count | Should -Be 1
            foreach ($name in @('Send-KlipAround', 'Receive-KlipAround', 'New-KlipAroundBootstrap', 'Test-KlipAroundTransport', 'Test-KlipAroundPerformance')) {
                $module[0].ExportedFunctions.ContainsKey($name) | Should -BeTrue
            }
        }
        finally {
            $runspace.Dispose()
        }
    }
}

Describe 'File hashing' {
    InModuleScope KlipAround {
        It 'hashes an existing file and reports a missing file path' {
            $path = Join-Path $TestDrive 'payload.bin'
            [IO.File]::WriteAllBytes($path, [byte[]]@(1, 2, 3))

            Get-KlipAroundSha256HexForFile -Path $path |
                Should -Be (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash
            { Get-KlipAroundSha256HexForFile -Path (Join-Path $TestDrive 'missing.bin') } |
                Should -Throw '*Cannot find path*'
        }
    }
}

Describe 'Offline bootstrap installer' {
    BeforeEach {
        $script:bootstrapTestRoot = Join-Path (Get-Item -LiteralPath $TestDrive).FullName ([guid]::NewGuid().ToString('N'))
        [void](New-Item -ItemType Directory -Path $script:bootstrapTestRoot)
        $script:bootstrapPath = Join-Path $script:bootstrapTestRoot 'install-kliparound.ps1'
        $script:originalProgramFiles = $env:ProgramFiles
        $script:originalHome = $HOME
        if ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) {
            $env:ProgramFiles = Join-Path $script:bootstrapTestRoot 'program-files'
            $editionFolder = if ($PSVersionTable.PSEdition -eq 'Core') { 'PowerShell' } else { 'WindowsPowerShell' }
            $script:bootstrapScope = 'AllUsers'
            $script:moduleBase = Join-Path (Join-Path $env:ProgramFiles $editionFolder) 'Modules'
        }
        else {
            Set-Variable -Name HOME -Scope Global -Value $script:bootstrapTestRoot -Force
            $script:bootstrapScope = 'CurrentUser'
            $script:moduleBase = Join-Path $script:bootstrapTestRoot '.local/share/powershell/Modules'
        }
    }

    AfterEach {
        $env:ProgramFiles = $script:originalProgramFiles
        if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT) {
            Set-Variable -Name HOME -Scope Global -Value $script:originalHome -Force
        }
    }

    It 'installs the module and bundled codec assets for offline use' {
        $created = New-KlipAroundBootstrap -Path $script:bootstrapPath
        $created.FullName | Should -Be $script:bootstrapPath
        $installed = & $script:bootstrapPath -Scope $script:bootstrapScope
        $installed.Scope | Should -Be $script:bootstrapScope
        $sourceRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
        $sourceManifest = Import-PowerShellDataFile -LiteralPath (Join-Path $sourceRoot 'KlipAround.psd1')
        $expectedVersion = ([version]$sourceManifest.ModuleVersion).ToString()
        $prerelease = [string]$sourceManifest.PrivateData.PSData.Prerelease
        if (-not [string]::IsNullOrWhiteSpace($prerelease)) {
            $expectedVersion = "$expectedVersion-$prerelease"
        }
        $installed.Version | Should -Be $expectedVersion
        $moduleDirectoryVersion = ([version]$sourceManifest.ModuleVersion).ToString()
        $expectedModulePath = Join-Path (Join-Path $script:moduleBase 'KlipAround') $moduleDirectoryVersion
        $installed.Path | Should -Be $expectedModulePath
        $previousModulePath = $env:PSModulePath
        try {
            $env:PSModulePath = $script:moduleBase + [IO.Path]::PathSeparator + $previousModulePath
            $discoveredModule = Get-Module -ListAvailable -Name KlipAround |
                Where-Object { $_.Path -eq (Join-Path $expectedModulePath 'KlipAround.psd1') } |
                Select-Object -First 1
            $discoveredModule | Should -Not -BeNullOrEmpty
        }
        finally {
            $env:PSModulePath = $previousModulePath
        }

        $relativeFiles = @('KlipAround.psd1', 'KlipAround.psm1', 'LICENSE', 'THIRD-PARTY-NOTICES.md', 'THIRD-PARTY-NOTICES.System.Threading.Tasks.Extensions.txt', 'en-US/about_KlipAround.help.txt')
        foreach ($directory in @('Private', 'Public')) {
            $relativeFiles += @(Get-ChildItem -LiteralPath (Join-Path $sourceRoot $directory) -Filter '*.ps1' -File | ForEach-Object { "$directory/$($_.Name)" })
        }
        $relativeFiles += @(Get-ChildItem -LiteralPath (Join-Path $sourceRoot 'lib') -Filter '*.dll' -File -Recurse | ForEach-Object {
            $_.FullName.Substring($sourceRoot.Length).TrimStart([IO.Path]::DirectorySeparatorChar, [IO.Path]::AltDirectorySeparatorChar).Replace([IO.Path]::DirectorySeparatorChar, '/').Replace([IO.Path]::AltDirectorySeparatorChar, '/')
        })
        foreach ($relativeFile in $relativeFiles) {
            $source = Join-Path $sourceRoot $relativeFile
            $destination = Join-Path $installed.Path $relativeFile
            (Get-FileHash -LiteralPath $destination -Algorithm SHA256).Hash |
                Should -Be (Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash
        }
        Test-Path -LiteralPath (Join-Path $installed.Path 'Tests') | Should -BeFalse
        $runspace = [powershell]::Create()
        try {
            $null = $runspace.AddCommand('Import-Module').AddParameter('Name', (Join-Path $installed.Path 'KlipAround.psd1')).AddParameter('PassThru', $true)
            $module = @($runspace.Invoke())
            if ($runspace.HadErrors) { throw ($runspace.Streams.Error | Out-String) }
            $module.Count | Should -Be 1
            $module[0].ExportedFunctions.ContainsKey('New-KlipAroundBootstrap') | Should -BeTrue
            $module[0].ExportedFunctions.ContainsKey('Send-KlipAround') | Should -BeTrue
            $module[0].ExportedFunctions.ContainsKey('Receive-KlipAround') | Should -BeTrue
            $runspace.Commands.Clear()
            $installedManifest = Join-Path $installed.Path 'KlipAround.psd1'
            $manifestLiteral = "'" + $installedManifest.Replace("'", "''") + "'"
            if (& (Get-Module KlipAround) { Test-KlipAroundZstandardRawOnlyFallback }) {
                $expectedCodecResult = 'PASS: offline installed raw-only fallback'
                $codecScript = "Import-Module -Name $manifestLiteral -Force -ErrorAction Stop; `$installedModule = Get-Module KlipAround; & `$installedModule { if (-not (Test-KlipAroundZstandardRawOnlyFallback)) { throw 'Installed module did not select raw-only fallback.' }; 'PASS: offline installed raw-only fallback' }"
            }
            else {
                $expectedCodecResult = 'PASS: offline installed codec round-trip'
                $codecScript = "Import-Module -Name $manifestLiteral -Force -ErrorAction Stop; `$installedModule = Get-Module KlipAround; & `$installedModule { `$payload = [Text.Encoding]::UTF8.GetBytes(('offline codec ' * 128)); `$compressed = Compress-KlipAroundZstandardBytes -Bytes `$payload; `$decoded = Expand-KlipAroundZstandardBytes -CompressedBytes `$compressed -ExpectedLength `$payload.Length; if ([Convert]::ToBase64String(`$decoded) -cne [Convert]::ToBase64String(`$payload)) { throw 'Installed offline codec round-trip did not preserve the payload.' }; 'PASS: offline installed codec round-trip' }"
            }
            $encodedCodecScript = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($codecScript))
            $childPowerShell = if ($PSVersionTable.PSEdition -eq 'Desktop') {
                (Get-Command powershell.exe -ErrorAction Stop).Source
            }
            elseif ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) {
                Join-Path $PSHOME 'pwsh.exe'
            }
            else {
                Join-Path $PSHOME 'pwsh'
            }
            $codecResult = @(& $childPowerShell -NoProfile -EncodedCommand $encodedCodecScript 2>&1)
            $codecExitCode = $LASTEXITCODE
            $codecExitCode | Should -Be 0
            $codecResult | Should -Contain $expectedCodecResult
            $runspace.Commands.Clear()
            $runspace.Commands.Clear()
            $nextBootstrap = Join-Path $script:bootstrapTestRoot 'next-installer.ps1'
            $null = $runspace.AddCommand('New-KlipAroundBootstrap').AddParameter('Path', $nextBootstrap)
            [void]$runspace.Invoke()
            if ($runspace.HadErrors) { throw ($runspace.Streams.Error | Out-String) }
            Test-Path -LiteralPath $nextBootstrap | Should -BeTrue
        }
        finally {
            $runspace.Dispose()
        }
    }

    It 'requires Force to replace the same installed version and preserves other versions' {
        New-KlipAroundBootstrap -Path $script:bootstrapPath | Out-Null
        $installed = & $script:bootstrapPath -Scope $script:bootstrapScope
        $oldFile = Join-Path $installed.Path 'old-file.txt'
        [IO.File]::WriteAllText($oldFile, 'old')
        $otherVersion = Join-Path (Split-Path $installed.Path -Parent) '2.0.0'
        [void](New-Item -ItemType Directory -Path $otherVersion)
        $otherFile = Join-Path $otherVersion 'keep.txt'
        [IO.File]::WriteAllText($otherFile, 'keep')

        { & $script:bootstrapPath -Scope $script:bootstrapScope } | Should -Throw '*already exists*'
        [IO.File]::ReadAllText($oldFile) | Should -Be 'old'
        $replacement = & $script:bootstrapPath -Scope $script:bootstrapScope -Force
        $replacement.Path | Should -Be $installed.Path
        Test-Path -LiteralPath $oldFile | Should -BeFalse
        [IO.File]::ReadAllText($otherFile) | Should -Be 'keep'
    }

    It 'rejects a corrupt payload before creating an installation' {
        New-KlipAroundBootstrap -Path $script:bootstrapPath | Out-Null
        $text = [IO.File]::ReadAllText($script:bootstrapPath)
        $text = $text.Replace('$expectedHash = ''', '$expectedHash = ''0')
        [IO.File]::WriteAllText($script:bootstrapPath, $text, [Text.Encoding]::ASCII)
        { & $script:bootstrapPath -Scope $script:bootstrapScope } | Should -Throw '*integrity check*'
        Test-Path -LiteralPath (Join-Path $script:moduleBase 'KlipAround') | Should -BeFalse
    }

    It 'refuses an unversioned installation even with Force' {
        New-KlipAroundBootstrap -Path $script:bootstrapPath | Out-Null
        $folder = Join-Path $script:moduleBase 'KlipAround'
        [void](New-Item -ItemType Directory -Path $folder -Force)
        $existing = Join-Path $folder 'KlipAround.psd1'
        [IO.File]::WriteAllText($existing, 'keep')
        { & $script:bootstrapPath -Scope $script:bootstrapScope -Force } | Should -Throw '*unversioned KlipAround installation*'
        [IO.File]::ReadAllText($existing) | Should -Be 'keep'
    }

    It 'does not overwrite a bootstrap file without Force' {
        [IO.File]::WriteAllText($script:bootstrapPath, 'existing')
        { New-KlipAroundBootstrap -Path $script:bootstrapPath } | Should -Throw '*already exists*'
        [IO.File]::ReadAllText($script:bootstrapPath) | Should -Be 'existing'
        New-KlipAroundBootstrap -Path $script:bootstrapPath -Force | Out-Null
        [IO.File]::ReadAllText($script:bootstrapPath) | Should -Match '\$expectedHash'
    }

    It 'rejects a bootstrap output path without a .ps1 extension' {
        $invalidPath = Join-Path $script:bootstrapTestRoot 'install.txt'
        { New-KlipAroundBootstrap -Path $invalidPath } | Should -Throw '*must have a .ps1 extension*'
        Test-Path -LiteralPath $invalidPath | Should -BeFalse
    }

    It 'does not write into module script directories or when using WhatIf' {
        $sourceRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
        $unsafe = Join-Path (Join-Path $sourceRoot 'Public') ('install-' + [guid]::NewGuid().ToString('N') + '.ps1')
        { New-KlipAroundBootstrap -Path $unsafe } | Should -Throw "*cannot be written inside*"
        Test-Path -LiteralPath $unsafe | Should -BeFalse
        New-KlipAroundBootstrap -Path $script:bootstrapPath -WhatIf
        Test-Path -LiteralPath $script:bootstrapPath | Should -BeFalse
    }
}

Describe 'Received file names' {
    InModuleScope KlipAround {
        It 'rejects directory components in <FileName> before acknowledging metadata' -TestCases @(
            @{ FileName = '..\outside.bin' }
            @{ FileName = '../outside.bin' }
            @{ FileName = 'C:\outside.bin' }
            @{ FileName = '/outside.bin' }
            @{ FileName = '..' }
        ) {
            param($FileName)
            $script:receiveTestFileName = $FileName
            $script:receiveTestWaitCount = 0
            Mock Wait-KlipAroundMessage {
                $script:receiveTestWaitCount++
                if ($script:receiveTestWaitCount -eq 1) {
                    return [pscustomobject]@{ MessageType = 'HELLO'; Payload = [pscustomobject]@{ FileCount = 1; BlockSize = 4096; WindowSize = 16 } }
                }
                return [pscustomobject]@{
                    MessageType = 'FILE_META'
                    Payload = [pscustomobject]@{
                        FileIndex = 0; Name = $script:receiveTestFileName; Length = 1
                        Sha256 = ''; BlockSize = 4096; TotalBlocks = 1; BlockChecksumAlgorithm = 'SHA256'
                    }
                }
            }
            Mock Publish-KlipAroundMessage { param($Message) return $Message }

            { Receive-KlipAround -DestinationPath $TestDrive -SessionId 'test' -Force -TimeoutSeconds 1 } |
                Should -Throw '*Invalid received file name*'
            Should -Invoke Publish-KlipAroundMessage -Times 1 -Exactly
        }

        It 'rejects an auth-required HELLO when the receiver has no AuthKey' {
            Mock Wait-KlipAroundMessage {
                return [pscustomobject]@{
                    MessageType = 'HELLO'
                    Payload = [pscustomobject]@{ FileCount = 1; BlockSize = 4096; WindowSize = 16; AuthRequired = $true }
                }
            }
            Mock Publish-KlipAroundMessage { param($Message) return $Message }

            { Receive-KlipAround -DestinationPath $TestDrive -SessionId 'mixed-mode' -Force -TimeoutSeconds 1 } |
                Should -Throw '*requires authentication*not configured with -AuthKey*'
            Should -Invoke Publish-KlipAroundMessage -Times 0 -Exactly
        }

        It 'rejects an authenticated HELLO with AuthRequired explicitly false' {
            Mock Wait-KlipAroundMessage {
                return [pscustomobject]@{
                    MessageType = 'HELLO'
                    Payload = [pscustomobject]@{ FileCount = 1; BlockSize = 4096; WindowSize = 16; AuthRequired = $false; AuthSenderNonce = 'nonce-one' }
                }
            }
            Mock Publish-KlipAroundMessage { param($Message) return $Message }

            { Receive-KlipAround -DestinationPath $TestDrive -SessionId 'auth-recv-flag' -Force -TimeoutSeconds 1 -AuthKey 'secret' } |
                Should -Throw '*AuthRequired=true*'
        }

        It 'rejects an authenticated HELLO that is missing the sender nonce' {
            Mock Wait-KlipAroundMessage {
                return [pscustomobject]@{
                    MessageType = 'HELLO'
                    Payload = [pscustomobject]@{ FileCount = 1; BlockSize = 4096; WindowSize = 16; AuthRequired = $true }
                }
            }
            Mock Publish-KlipAroundMessage { param($Message) return $Message }

            { Receive-KlipAround -DestinationPath $TestDrive -SessionId 'auth-recv-nonce' -Force -TimeoutSeconds 1 -AuthKey 'secret' } |
                Should -Throw '*missing sender nonce context*'
        }

        It 'rejects a sender nonce rebinding attempt after session binding' {
            $script:rebindWaitCount = 0
            Mock Wait-KlipAroundMessage {
                $script:rebindWaitCount++
                if ($script:rebindWaitCount -eq 1) {
                    return [pscustomobject]@{
                        MessageType = 'HELLO'
                        Payload = [pscustomobject]@{ FileCount = 1; BlockSize = 4096; WindowSize = 16; AuthRequired = $true; AuthSenderNonce = 'nonce-one' }
                    }
                }
                return [pscustomobject]@{
                    MessageType = 'FILE_META'
                    Payload = [pscustomobject]@{
                        FileIndex = 0; Name = 'rebind.bin'; Length = 1; Sha256 = ''
                        BlockSize = 4096; TotalBlocks = 1; BlockChecksumAlgorithm = 'SHA256'
                        AuthSenderNonce = 'nonce-two'; AuthReceiverNonce = 'receiver-1'
                    }
                }
            }
            Mock Publish-KlipAroundMessage { param($Message) return $Message }

            { Receive-KlipAround -DestinationPath $TestDrive -SessionId 'auth-recv-rebind' -Force -TimeoutSeconds 1 -AuthKey 'secret' } |
                Should -Throw '*rebinding attempt detected*'
        }

        It 'rejects a <ReceiverNonce> receiver nonce after an authenticated HELLO' -TestCases @(
            @{ ReceiverNonce = 'missing' }
            @{ ReceiverNonce = 'changed' }
        ) {
            param($ReceiverNonce)
            $script:receiverNonceCase = $ReceiverNonce
            $script:boundReceiverNonce = $null
            $script:receiverNonceWaitCount = 0
            Mock Publish-KlipAroundMessage {
                param($Message)
                if ($Message.MessageType -eq 'HELLO_ACK') {
                    $script:boundReceiverNonce = [string]$Message.Payload.AuthReceiverNonce
                }
                return $Message
            }
            Mock Wait-KlipAroundMessage {
                $script:receiverNonceWaitCount++
                if ($script:receiverNonceWaitCount -eq 1) {
                    return [pscustomobject]@{
                        MessageType = 'HELLO'
                        Payload = [pscustomobject]@{
                            FileCount = 0; BlockSize = 4096; WindowSize = 16
                            AuthRequired = $true; AuthSenderNonce = 'sender-nonce'
                        }
                    }
                }
                $payload = @{ FileCount = 0; AuthSenderNonce = 'sender-nonce' }
                if ($script:receiverNonceCase -eq 'changed') {
                    $payload.AuthReceiverNonce = $script:boundReceiverNonce + '-changed'
                }
                return [pscustomobject]@{ MessageType = 'FIN'; Payload = [pscustomobject]$payload }
            }

            { Receive-KlipAround -DestinationPath $TestDrive -SessionId 'receiver-nonce' -Force -TimeoutSeconds 1 -AuthKey 'secret' } |
                Should -Throw '*failed receiver nonce validation*'

            $script:boundReceiverNonce | Should -Not -BeNullOrEmpty
            Should -Invoke Publish-KlipAroundMessage -Times 1 -Exactly -ParameterFilter { $Message.MessageType -eq 'HELLO_ACK' }
            Should -Invoke Publish-KlipAroundMessage -Times 0 -Exactly -ParameterFilter { $Message.MessageType -eq 'FIN_ACK' }
        }

        It 'binds authenticated session-less discovery after <InvalidHello> HELLO with AuthRequired <AuthRequiredField>' -TestCases @(
            @{ InvalidHello = 'unsigned'; AuthRequiredField = 'present' }
            @{ InvalidHello = 'invalidly signed'; AuthRequiredField = 'present' }
            @{ InvalidHello = 'unsigned'; AuthRequiredField = 'omitted' }
        ) {
            param($InvalidHello, $AuthRequiredField)
            $rejected = New-KlipAroundMessage -SessionId 'rejected-session' -Role Sender -MessageType HELLO -Payload @{
                FileCount = 0; BlockSize = 4096; WindowSize = 16
                AuthRequired = $true; AuthSenderNonce = 'rejected-nonce'
            }
            if ($InvalidHello -eq 'invalidly signed') {
                Set-KlipAroundMessageAuthSignature -Message $rejected -AuthKey 'wrong-secret'
            }
            $payload = @{
                FileCount = 0; BlockSize = 4096; WindowSize = 16
                AuthSenderNonce = 'accepted-nonce'
            }
            if ($AuthRequiredField -eq 'present') { $payload.AuthRequired = $true }
            $accepted = New-KlipAroundMessage -SessionId 'authenticated-discovery' -Role Sender -MessageType HELLO -Payload $payload
            Set-KlipAroundMessageAuthSignature -Message $accepted -AuthKey 'shared-secret'
            $script:discoveryFrames = [System.Collections.Generic.Queue[string]]::new()
            $script:discoveryFrames.Enqueue((ConvertTo-KlipAroundEnvelope -Message $rejected))
            $script:discoveryFrames.Enqueue((ConvertTo-KlipAroundEnvelope -Message $accepted))
            Mock Get-KlipAroundClipboardText { $script:discoveryFrames.Dequeue() }
            Mock Start-Sleep { }
            Mock Publish-KlipAroundMessage { param($Message) return $Message }
            Mock Wait-KlipAroundMessage { throw 'End of authenticated discovery fixture.' }

            { Receive-KlipAround -DestinationPath $TestDrive -Force -TimeoutSeconds 5 -AuthKey 'shared-secret' } |
                Should -Throw 'End of authenticated discovery fixture.'

            $script:discoveryFrames.Count | Should -Be 0
            Should -Invoke Publish-KlipAroundMessage -Times 1 -Exactly
            Should -Invoke Publish-KlipAroundMessage -Times 1 -Exactly -ParameterFilter {
                $Message.MessageType -eq 'HELLO_ACK' -and
                $Message.SessionId -eq 'authenticated-discovery' -and
                $Message.Payload.AuthSenderNonce -eq 'accepted-nonce' -and
                -not [string]::IsNullOrWhiteSpace($Message.Payload.AuthReceiverNonce) -and
                $AuthKey -eq 'shared-secret'
            }
            Should -Invoke Wait-KlipAroundMessage -Times 1 -Exactly -ParameterFilter {
                $SessionId -eq 'authenticated-discovery' -and $RequireAuthentication -and $AuthKey -eq 'shared-secret'
            }
        }

        It 'discovers the session from an initial HELLO when no SessionId is provided' {
            $helloMessage = New-KlipAroundMessage -SessionId 'discovered-session' -Role Sender -MessageType HELLO -Payload @{ FileCount = 0; BlockSize = 4096; WindowSize = 16 }
            $helloEnvelope = ConvertTo-KlipAroundEnvelope -Message $helloMessage
            $script:sessionlessReads = 0
            $script:sessionlessWaits = 0
            Mock Get-KlipAroundClipboardText {
                $script:sessionlessReads++
                if ($script:sessionlessReads -eq 1) { return 'not-a-kliparound-envelope' }
                return $helloEnvelope
            }
            Mock Start-Sleep { }
            Mock Publish-KlipAroundMessage { param($Message) return $Message }
            Mock Wait-KlipAroundMessage {
                $script:sessionlessWaits++
                if ($script:sessionlessWaits -eq 1) {
                    return [pscustomobject]@{
                        MessageType = 'FIN'
                        Payload = [pscustomobject]@{ FileCount = 0; AckGraceSeconds = 3 }
                    }
                }
                throw "Timed out waiting for message types 'FIN', 'HELLO' from role 'Sender' in session 'discovered-session'."
            }

            Mock Write-Warning { }

            Receive-KlipAround -DestinationPath $TestDrive -Force -TimeoutSeconds 2

            Should -Invoke Publish-KlipAroundMessage -Times 1 -Exactly -ParameterFilter { $Message.MessageType -eq 'HELLO_ACK' -and $Message.SessionId -eq 'discovered-session' }
            Should -Invoke Publish-KlipAroundMessage -Times 1 -Exactly -ParameterFilter { $Message.MessageType -eq 'FIN_ACK' }
            $expectedWarningCount = if (Test-KlipAroundZstandardRawOnlyFallback) { 2 } else { 1 }
            Should -Invoke Write-Warning -Times $expectedWarningCount -Exactly
            Should -Invoke Write-Warning -Times 1 -Exactly -ParameterFilter {
                $Message -eq 'Ignored 1 malformed clipboard payload(s) while waiting for initial HELLO.'
            }
            if ($expectedWarningCount -eq 2) {
                Should -Invoke Write-Warning -Times 1 -Exactly -ParameterFilter { $Message -like '*raw blocks*' }
            }
        }

        It 'preserves an existing file when a forced transfer fails verification' {
            $target = Join-Path $TestDrive 'existing.bin'
            [IO.File]::WriteAllText($target, 'original')
            $otherPartial = Join-Path $TestDrive 'existing.bin.preserved.kliparound.part'
            [IO.File]::WriteAllText($otherPartial, 'keep')
            $script:receiveTestWaitCount = 0
            Mock Wait-KlipAroundMessage {
                $script:receiveTestWaitCount++
                switch ($script:receiveTestWaitCount) {
                    1 { return [pscustomobject]@{ MessageType = 'HELLO'; Payload = [pscustomobject]@{ FileCount = 1; BlockSize = 4096; WindowSize = 16 } } }
                    2 { return [pscustomobject]@{ MessageType = 'FILE_META'; Payload = [pscustomobject]@{ FileIndex = 0; Name = 'existing.bin'; Length = 1; Sha256 = ''; BlockSize = 4096; TotalBlocks = 1; BlockChecksumAlgorithm = 'SHA256' } } }
                    3 {
                        $block = New-KlipAroundDataBlock -Sequence 0 -Bytes ([byte[]]@(42)) -ChecksumAlgorithm SHA256
                        return [pscustomobject]@{ MessageType = 'DATA_BURST'; Payload = [pscustomobject]@{ FileIndex = 0; Blocks = @([pscustomobject]$block) } }
                    }
                    4 { return [pscustomobject]@{ MessageType = 'FILE_EOF'; Payload = [pscustomobject]@{ FileIndex = 0; Sha256 = 'incorrect' } } }
                }
            }
            Mock Publish-KlipAroundMessage { param($Message) return $Message }

            { Receive-KlipAround -DestinationPath $TestDrive -SessionId 'test' -Force -TimeoutSeconds 1 } |
                Should -Throw '*hash mismatch*'
            [IO.File]::ReadAllText($target) | Should -Be 'original'
            [IO.File]::ReadAllText($otherPartial) | Should -Be 'keep'
            @(Get-ChildItem -LiteralPath $TestDrive -Filter 'existing.bin.*.kliparound.part').Count | Should -Be 1
        }

        It 'removes its partial file when a transfer times out' {
            $script:receiveTestWaitCount = 0
            Mock Wait-KlipAroundMessage {
                $script:receiveTestWaitCount++
                switch ($script:receiveTestWaitCount) {
                    1 { return [pscustomobject]@{ MessageType = 'HELLO'; Payload = [pscustomobject]@{ FileCount = 1; BlockSize = 4096; WindowSize = 16 } } }
                    2 { return [pscustomobject]@{ MessageType = 'FILE_META'; Payload = [pscustomobject]@{ FileIndex = 0; Name = 'timeout.bin'; Length = 1; Sha256 = ''; BlockSize = 4096; TotalBlocks = 1; BlockChecksumAlgorithm = 'SHA256' } } }
                    default { throw 'Simulated timeout' }
                }
            }
            Mock Publish-KlipAroundMessage { param($Message) return $Message }
            { Receive-KlipAround -DestinationPath $TestDrive -SessionId 'test' -TimeoutSeconds 1 } |
                Should -Throw '*Simulated timeout*'
            @(Get-ChildItem -LiteralPath $TestDrive -Filter 'timeout.bin.*.kliparound.part').Count | Should -Be 0
        }

        It 'atomically replaces an existing file after successful verification' {
            $target = Join-Path $TestDrive 'replace.bin'
            [IO.File]::WriteAllText($target, 'original')
            $script:receiveTestWaitCount = 0
            $script:replacementHash = Get-KlipAroundBlockChecksumHexForByteArray -Bytes ([byte[]]@(42)) -Algorithm SHA256
            Mock Wait-KlipAroundMessage {
                $script:receiveTestWaitCount++
                switch ($script:receiveTestWaitCount) {
                    1 { return [pscustomobject]@{ MessageType = 'HELLO'; Payload = [pscustomobject]@{ FileCount = 1; BlockSize = 4096; WindowSize = 16 } } }
                    2 { return [pscustomobject]@{ MessageType = 'FILE_META'; Payload = [pscustomobject]@{ FileIndex = 0; Name = 'replace.bin'; Length = 1; Sha256 = ''; BlockSize = 4096; TotalBlocks = 1; BlockChecksumAlgorithm = 'SHA256' } } }
                    3 {
                        $block = New-KlipAroundDataBlock -Sequence 0 -Bytes ([byte[]]@(42)) -ChecksumAlgorithm SHA256
                        return [pscustomobject]@{ MessageType = 'DATA_BURST'; Payload = [pscustomobject]@{ FileIndex = 0; Blocks = @([pscustomobject]$block) } }
                    }
                    4 { return [pscustomobject]@{ MessageType = 'FILE_EOF'; Payload = [pscustomobject]@{ FileIndex = 0; Sha256 = $script:replacementHash } } }
                    5 { return [pscustomobject]@{ MessageType = 'FIN'; Payload = [pscustomobject]@{ AckGraceSeconds = 3 } } }
                    default {
                        Start-Sleep -Seconds 4
                        throw 'Timed out waiting for message types'
                    }
                }
            }
            Mock Publish-KlipAroundMessage { param($Message) return $Message }

            Receive-KlipAround -DestinationPath $TestDrive -SessionId 'test' -Force -TimeoutSeconds 1
            [Convert]::ToBase64String([IO.File]::ReadAllBytes($target)) | Should -Be ([Convert]::ToBase64String([byte[]]@(42)))
        }
    }
}

Describe 'Receiver recovery and metadata' {
    InModuleScope KlipAround {
        BeforeEach {
            $script:receiverDestination = Join-Path $TestDrive ([guid]::NewGuid().ToString('N'))
            [void](New-Item -ItemType Directory -Path $script:receiverDestination)
            $script:receiverFrames = [System.Collections.Generic.Queue[hashtable]]::new()
            $script:receiverPublished = [System.Collections.Generic.List[hashtable]]::new()
            $script:receiverPartialObserved = $false
            Mock Wait-KlipAroundMessage {
                if ($script:receiverFrames.Count -gt 0) {
                    $message = $script:receiverFrames.Dequeue()
                    if ($ExpectedMessageType -notcontains $message.MessageType) {
                        throw "Unexpected fixture message '$($message.MessageType)' while waiting for '$ExpectedMessageType'."
                    }
                    return ConvertFrom-KlipAroundEnvelope -Text (ConvertTo-KlipAroundEnvelope -Message $message)
                }
                if ($DisableClipboardListener) {
                    Start-Sleep -Seconds 3
                    throw 'Timed out waiting for message types during FIN grace.'
                }
                throw 'Receiver fixture exhausted before transfer completion.'
            }
            Mock Publish-KlipAroundMessage {
                param($Message)
                if ($Message.MessageType -eq 'ACK_REPORT') {
                    $script:receiverPartialObserved = @(Get-ChildItem -LiteralPath $script:receiverDestination -Filter '*.kliparound.part').Count -gt 0
                }
                [void]$script:receiverPublished.Add($Message)
                return $Message
            }
        }

        It 'reassembles and verifies a complete transfer with <Scenario>' -TestCases @(
            @{ Scenario = 'reverse-ordered blocks' }
            @{ Scenario = 'a gap and duplicate blocks' }
            @{ Scenario = 'checksum corruption and retransmission' }
        ) {
            param($Scenario)
            $bytes = New-Object byte[] 8292
            for ($i = 0; $i -lt $bytes.Length; $i++) { $bytes[$i] = $i % 251 }
            $source = Join-Path $script:receiverDestination 'source.bin'
            [IO.File]::WriteAllBytes($source, $bytes)
            $hash = (Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash
            $blocks = @(
                (New-KlipAroundDataBlock -Sequence 0 -Bytes ([byte[]]$bytes[0..4095]) -ChecksumAlgorithm CRC32C)
                (New-KlipAroundDataBlock -Sequence 1 -Bytes ([byte[]]$bytes[4096..8191]) -ChecksumAlgorithm CRC32C)
                (New-KlipAroundDataBlock -Sequence 2 -Bytes ([byte[]]$bytes[8192..8291]) -ChecksumAlgorithm CRC32C)
            )
            $script:receiverFrames.Enqueue((New-KlipAroundMessage -SessionId 'receiver-recovery' -Role Sender -MessageType HELLO -Payload @{
                FileCount = 1; BlockSize = 4096; WindowSize = 3
            }))
            $script:receiverFrames.Enqueue((New-KlipAroundMessage -SessionId 'receiver-recovery' -Role Sender -MessageType FILE_META -Payload @{
                FileIndex = 0; Name = 'recovered.bin'; Length = $bytes.Length
                Sha256 = $hash; BlockSize = 4096; TotalBlocks = 3; BlockChecksumAlgorithm = 'CRC32C'
            }))
            $bursts = [System.Collections.Generic.List[object[]]]::new()
            $expectedAcks = @(@{ Next = 3; Missing = @() })
            switch ($Scenario) {
                'reverse-ordered blocks' { $bursts.Add(@($blocks[2], $blocks[1], $blocks[0])) }
                'a gap and duplicate blocks' {
                    $bursts.Add(@($blocks[2]))
                    $bursts.Add(@($blocks[0], $blocks[2]))
                    $bursts.Add(@($blocks[0], $blocks[1]))
                    $expectedAcks = @(
                        @{ Next = 0; Missing = @(0, 1) }
                        @{ Next = 1; Missing = @(1) }
                        @{ Next = 3; Missing = @() }
                    )
                }
                'checksum corruption and retransmission' {
                    $corruptBlock = $blocks[1].Clone()
                    $corruptBlock.Checksum = 'invalid'
                    $bursts.Add(@($blocks[0], $corruptBlock, $blocks[2]))
                    $bursts.Add(@($blocks[1]))
                    $expectedAcks = @(
                        @{ Next = 1; Missing = @(1) }
                        @{ Next = 3; Missing = @() }
                    )
                }
            }
            foreach ($burstBlocks in $bursts) {
                $script:receiverFrames.Enqueue((New-KlipAroundMessage -SessionId 'receiver-recovery' -Role Sender -MessageType DATA_BURST -Payload @{
                    FileIndex = 0; Blocks = $burstBlocks
                }))
            }
            $script:receiverFrames.Enqueue((New-KlipAroundMessage -SessionId 'receiver-recovery' -Role Sender -MessageType FILE_EOF -Payload @{ FileIndex = 0; Sha256 = $hash }))
            $script:receiverFrames.Enqueue((New-KlipAroundMessage -SessionId 'receiver-recovery' -Role Sender -MessageType FIN -Payload @{ FileCount = 1; AckGraceSeconds = 3 }))

            $received = @(Receive-KlipAround -DestinationPath $script:receiverDestination -SessionId 'receiver-recovery' -TimeoutSeconds 1 -PassThru)

            $received.Count | Should -Be 1
            $received[0].Length | Should -Be $bytes.Length
            [Convert]::ToBase64String([IO.File]::ReadAllBytes($received[0].FullName)) | Should -Be ([Convert]::ToBase64String($bytes))
            (Get-FileHash -LiteralPath $received[0].FullName -Algorithm SHA256).Hash | Should -Be $hash
            $script:receiverFrames.Count | Should -Be 0
            $acks = @($script:receiverPublished | Where-Object MessageType -eq 'ACK_REPORT')
            $acks.Count | Should -Be $expectedAcks.Count
            for ($i = 0; $i -lt $acks.Count; $i++) {
                $acks[$i].Payload.FileIndex | Should -Be 0
                $acks[$i].Payload.TotalBlocks | Should -Be 3
                $acks[$i].Payload.AckNextSeq | Should -Be $expectedAcks[$i].Next
                @($acks[$i].Payload.MissingSeqs) | Should -Be @($expectedAcks[$i].Missing)
            }
            @($script:receiverPublished | ForEach-Object { $_.MessageType }) | Should -Be (
                @('HELLO_ACK', 'FILE_META_ACK') + (@('ACK_REPORT') * $expectedAcks.Count) + @('FILE_EOF_ACK', 'FIN_ACK')
            )
            $script:receiverPublished[-1].Payload.ReceivedFiles | Should -Be 1
            @(Get-ChildItem -LiteralPath $script:receiverDestination -Filter '*.kliparound.part').Count | Should -Be 0
        }

        It 'preserves an existing destination after <Scenario>' -TestCases @(
            @{ Scenario = 'a corrupt compressed block'; Expected = '*fixture exhausted*' }
            @{ Scenario = 'a malformed compressed frame'; Expected = '*fixture exhausted*' }
            @{ Scenario = 'a malformed compressed frame without an existing destination'; Expected = '*fixture exhausted*' }
            @{ Scenario = 'a corrupt compressed frame'; Expected = '*fixture exhausted*' }
            @{ Scenario = 'a truncated compressed frame'; Expected = '*fixture exhausted*' }
            @{ Scenario = 'a compressed frame with trailing bytes'; Expected = '*fixture exhausted*' }
            @{ Scenario = 'concatenated compressed frames'; Expected = '*fixture exhausted*' }
            @{ Scenario = 'an oversized frame window'; Expected = '*fixture exhausted*' }
            @{ Scenario = 'a mismatched compressed length'; Expected = '*fixture exhausted*' }
            @{ Scenario = 'a mismatched declared length'; Expected = '*fixture exhausted*' }
            @{ Scenario = 'an oversized compressed input'; Expected = '*fixture exhausted*' }
            @{ Scenario = 'an oversized declared output'; Expected = '*fixture exhausted*' }
            @{ Scenario = 'an unnegotiated compressed block'; Expected = '*fixture exhausted*' }
            @{ Scenario = 'a mismatched whole-file hash'; Expected = '*SHA-256 mismatch*' }
        ) {
            param($Scenario, $Expected)
            if (Test-KlipAroundZstandardRawOnlyFallback) {
                Set-ItResult -Skipped -Because 'This compressed-block scenario requires Zstandard compression.'
                return
            }
            $bytes = [byte[]]::new(8192)
            $source = Join-Path $script:receiverDestination 'source.bin'
            $target = Join-Path $script:receiverDestination 'protected.bin'
            [IO.File]::WriteAllBytes($source, $bytes)
            $existingDestination = $Scenario -ne 'a malformed compressed frame without an existing destination'
            if ($existingDestination) { [IO.File]::WriteAllText($target, 'existing destination') }
            $hash = (Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash
            $blocks = @(
                (New-KlipAroundDataBlock -Sequence 0 -Bytes ([byte[]]$bytes[0..4095]) -UseCompression)
                (New-KlipAroundDataBlock -Sequence 1 -Bytes ([byte[]]$bytes[4096..8191]) -UseCompression)
            )
            $blocks[0].Encoding | Should -BeExactly 'zstd'
            switch -Wildcard ($Scenario) {
                'a corrupt compressed block' { $blocks[1].Checksum = 'invalid' }
                'a malformed compressed frame*' {
                    $frame = [Convert]::FromBase64String($blocks[1].Data)
                    $frame[0] = $frame[0] -bxor 0xff
                    $blocks[1].Data = [Convert]::ToBase64String($frame)
                }
                'a corrupt compressed frame' {
                    $frame = [Convert]::FromBase64String($blocks[1].Data)
                    $frame[$frame.Length - 1] = $frame[$frame.Length - 1] -bxor 1
                    $blocks[1].Data = [Convert]::ToBase64String($frame)
                }
                'a truncated compressed frame' {
                    $frame = [Convert]::FromBase64String($blocks[1].Data)
                    $truncated = [byte[]]::new($frame.Length - 1)
                    [Array]::Copy($frame, $truncated, $truncated.Length)
                    $blocks[1].Data = [Convert]::ToBase64String($truncated)
                    $blocks[1].CompressedLength = $truncated.Length
                }
                'a compressed frame with trailing bytes' {
                    $frame = [Convert]::FromBase64String($blocks[1].Data)
                    $trailing = [byte[]]::new($frame.Length + 1)
                    [Array]::Copy($frame, $trailing, $frame.Length)
                    $blocks[1].Data = [Convert]::ToBase64String($trailing)
                    $blocks[1].CompressedLength = $trailing.Length
                }
                'concatenated compressed frames' {
                    $frame = [Convert]::FromBase64String($blocks[1].Data)
                    $concatenated = [byte[]]::new($frame.Length * 2)
                    [Array]::Copy($frame, 0, $concatenated, 0, $frame.Length)
                    [Array]::Copy($frame, 0, $concatenated, $frame.Length, $frame.Length)
                    $blocks[1].Data = [Convert]::ToBase64String($concatenated)
                    $blocks[1].CompressedLength = $concatenated.Length
                }
                'an oversized frame window' {
                    $frame = [byte[]]@(0x28, 0xB5, 0x2F, 0xFD, 0, 0x58)
                    $blocks[1].Data = [Convert]::ToBase64String($frame)
                    $blocks[1].CompressedLength = $frame.Length
                }
                'a mismatched compressed length' { $blocks[1].CompressedLength++ }
                'a mismatched declared length' { $blocks[1].Length-- }
                'an oversized compressed input' {
                    $oversized = [byte[]]::new(4097)
                    $blocks[1].Data = [Convert]::ToBase64String($oversized)
                    $blocks[1].CompressedLength = $oversized.Length
                }
                'an oversized declared output' { $blocks[1].Length = 4097 }
            }
            if ($Scenario -eq 'a corrupt compressed frame') {
                { Expand-KlipAroundDataBlock -Block $blocks[1] -MaximumLength 4096 -NegotiatedEncoding zstd } |
                    Should -Throw
            }
            if ($Scenario -eq 'an oversized frame window') {
                { Expand-KlipAroundDataBlock -Block $blocks[1] -MaximumLength 4096 -NegotiatedEncoding zstd } |
                    Should -Throw '*window size*exceeds*'
            }
            $hello = @{ FileCount = 1; BlockSize = 4096; WindowSize = 2 }
            if ($Scenario -ne 'an unnegotiated compressed block') {
                $hello.CompressionOffers = @('zstd')
            }
            $script:receiverFrames.Enqueue((New-KlipAroundMessage -SessionId 'compressed-safety' -Role Sender -MessageType HELLO -Payload $hello))
            $script:receiverFrames.Enqueue((New-KlipAroundMessage -SessionId 'compressed-safety' -Role Sender -MessageType FILE_META -Payload @{
                FileIndex = 0; Name = 'protected.bin'; Length = $bytes.Length
                Sha256 = $hash; BlockSize = 4096; TotalBlocks = 2; BlockChecksumAlgorithm = 'CRC32C'
            }))
            $script:receiverFrames.Enqueue((New-KlipAroundMessage -SessionId 'compressed-safety' -Role Sender -MessageType DATA_BURST -Payload @{
                FileIndex = 0; Blocks = $blocks
            }))
            if ($Scenario -eq 'a mismatched whole-file hash') {
                $script:receiverFrames.Enqueue((New-KlipAroundMessage -SessionId 'compressed-safety' -Role Sender -MessageType FILE_EOF -Payload @{
                    FileIndex = 0; Sha256 = ('0' * 64)
                }))
            }

            { Receive-KlipAround -DestinationPath $script:receiverDestination -SessionId 'compressed-safety' -Force -TimeoutSeconds 1 } |
                Should -Throw $Expected

            if ($existingDestination) {
                [IO.File]::ReadAllText($target) | Should -BeExactly 'existing destination'
            }
            else {
                Test-Path -LiteralPath $target | Should -BeFalse
            }
            $script:receiverPartialObserved | Should -BeTrue
            @(Get-ChildItem -LiteralPath $script:receiverDestination -Filter '*.kliparound.part').Count | Should -Be 0
            Should -Invoke Publish-KlipAroundMessage -Times 0 -Exactly -ParameterFilter { $Message.MessageType -eq 'FILE_EOF_ACK' }
            if ($Scenario -ne 'a mismatched whole-file hash') {
                $ack = @($script:receiverPublished | Where-Object MessageType -eq 'ACK_REPORT')[0]
                $ack.Payload.AckNextSeq | Should -Be $(if ($Scenario -eq 'an unnegotiated compressed block') { 0 } else { 1 })
                @($ack.Payload.MissingSeqs) | Should -Contain 1
            }
        }

        It 'refuses an existing destination without Force after compression negotiation' {
            $target = Join-Path $script:receiverDestination 'protected.bin'
            [IO.File]::WriteAllText($target, 'existing destination')
            $script:receiverFrames.Enqueue((New-KlipAroundMessage -SessionId 'compressed-no-overwrite' -Role Sender -MessageType HELLO -Payload @{
                FileCount = 1; BlockSize = 4096; WindowSize = 2; CompressionOffers = @('zstd')
            }))
            $script:receiverFrames.Enqueue((New-KlipAroundMessage -SessionId 'compressed-no-overwrite' -Role Sender -MessageType FILE_META -Payload @{
                FileIndex = 0; Name = 'protected.bin'; Length = 1
                Sha256 = ''; BlockSize = 4096; TotalBlocks = 1; BlockChecksumAlgorithm = 'CRC32C'
            }))

            { Receive-KlipAround -DestinationPath $script:receiverDestination -SessionId 'compressed-no-overwrite' -TimeoutSeconds 1 } |
                Should -Throw '*already exists*'
            [IO.File]::ReadAllText($target) | Should -BeExactly 'existing destination'
            @(Get-ChildItem -LiteralPath $script:receiverDestination -Filter '*.kliparound.part').Count | Should -Be 0
            Should -Invoke Publish-KlipAroundMessage -Times 0 -Exactly -ParameterFilter { $Message.MessageType -eq 'FILE_META_ACK' }
        }

        It 'rejects FILE_META with <Case> without acknowledging or replacing the destination' -TestCases @(
            @{ Case = 'an invalid file index'; Property = 'FileIndex'; Value = 1; Expected = '*Invalid FILE_META file index*' }
            @{ Case = 'a negative length'; Property = 'Length'; Value = -1; Expected = '*Invalid FILE_META length*' }
            @{ Case = 'an undersized block'; Property = 'BlockSize'; Value = 1024; Expected = '*Invalid FILE_META block size*' }
            @{ Case = 'a HELLO block-size mismatch'; Property = 'BlockSize'; Value = 8192; Expected = '*does not match HELLO block size*' }
            @{ Case = 'zero total blocks'; Property = 'TotalBlocks'; Value = 0; Expected = '*Invalid FILE_META total block count*' }
            @{ Case = 'an inconsistent block count'; Property = 'TotalBlocks'; Value = 2; Expected = '*does not match expected*' }
        ) {
            param($Property, $Value, $Expected)
            $target = Join-Path $script:receiverDestination 'metadata.bin'
            [IO.File]::WriteAllText($target, 'original')
            $metadata = @{
                FileIndex = 0; Name = 'metadata.bin'; Length = 1; Sha256 = ''
                BlockSize = 4096; TotalBlocks = 1; BlockChecksumAlgorithm = 'CRC32C'
            }
            $metadata[$Property] = $Value
            $script:receiverFrames.Enqueue((New-KlipAroundMessage -SessionId 'invalid-metadata' -Role Sender -MessageType HELLO -Payload @{
                FileCount = 1; BlockSize = 4096; WindowSize = 3
            }))
            $script:receiverFrames.Enqueue((New-KlipAroundMessage -SessionId 'invalid-metadata' -Role Sender -MessageType FILE_META -Payload $metadata))

            { Receive-KlipAround -DestinationPath $script:receiverDestination -SessionId 'invalid-metadata' -Force -TimeoutSeconds 1 } |
                Should -Throw $Expected

            [IO.File]::ReadAllText($target) | Should -Be 'original'
            Should -Invoke Publish-KlipAroundMessage -Times 1 -Exactly -ParameterFilter { $Message.MessageType -eq 'HELLO_ACK' }
            Should -Invoke Publish-KlipAroundMessage -Times 0 -Exactly -ParameterFilter { $Message.MessageType -eq 'FILE_META_ACK' }
            @(Get-ChildItem -LiteralPath $script:receiverDestination -Filter '*.kliparound.part').Count | Should -Be 0
        }
    }
}

Describe 'Benchmark safety and statistics' {
    InModuleScope KlipAround {
        It 'calculates odd and even medians' {
            Get-KlipAroundMedian -SortedValues @(1, 2, 3) | Should -Be 2
            Get-KlipAroundMedian -SortedValues @(1, 2, 3, 4) | Should -Be 2.5
            Get-KlipAroundMedian -SortedValues @(1, 2, 3, 4, 5, 6, 7) | Should -Be 4
        }

        It 'rejects unsupported block and window values before starting a benchmark' -TestCases @(
            @{ Parameter = 'BlockSizesKB'; Value = 3; Expected = '*BlockSizesKB value*outside supported*' }
            @{ Parameter = 'WindowSizes'; Value = 65; Expected = '*WindowSizes value*outside supported*' }
        ) {
            param($Parameter, $Value, $Expected)
            $parameters = @{
                DestinationPath = $TestDrive
                BlockSizesKB = @(4)
                WindowSizes = @(1)
                Iterations = 1
                TestFileSizeMB = 1
                TimeoutSeconds = 10
            }
            $parameters[$Parameter] = @($Value)

            { Test-KlipAroundPerformance @parameters } | Should -Throw $Expected
        }

        It 'propagates <Mode> and labels successful metrics and CSV' -TestCases @(
            @{ Disabled = $false; Mode = 'Opportunistic' }
            @{ Disabled = $true; Mode = 'RawOnly' }
        ) {
            param($Disabled, $Mode)
            $script:benchmarkReceiverFolder = $null
            $csvDirectory = Join-Path $TestDrive 'benchmark-output'
            $csvPath = Join-Path $csvDirectory 'metrics.csv'
            Mock Start-Job {
                param($ArgumentList, $ScriptBlock)
                $script:benchmarkReceiverFolder = $ArgumentList[2]
                $script:benchmarkJobArguments = $ArgumentList
                $script:benchmarkJobScript = $ScriptBlock
                [pscustomobject]@{ Id = 123 }
            }
            Mock Start-Sleep { }
            Mock Send-KlipAround {
                param([string]$Path)
                $targetPath = Join-Path $script:benchmarkReceiverFolder (Split-Path -Path $Path -Leaf)
                Copy-Item -LiteralPath $Path -Destination $targetPath
            }
            Mock Wait-Job { [pscustomobject]@{ Id = $Id } }
            Mock Get-Job { [pscustomobject]@{ State = 'Completed' } }
            Mock Receive-Job { }
            Mock Remove-Job { }

            $parameters = @{
                DestinationPath = $TestDrive; BlockSizesKB = 4; WindowSizes = 1
                Iterations = 1; TestFileSizeMB = 1; TimeoutSeconds = 10; OutputCsvPath = $csvPath
            }
            if ($Disabled) { $parameters.NoCompression = $true }
            $result = Test-KlipAroundPerformance @parameters

            $result.RequestedCompression | Should -BeExactly $Mode
            $result.Results.Count | Should -Be 1
            $result.Results[0].RequestedCompression | Should -BeExactly $Mode
            $result.Results[0].Succeeded | Should -BeTrue
            $result.Results[0].HashMatch | Should -BeTrue
            $result.Results[0].Error | Should -BeNullOrEmpty
            $result.Summary[0].Successes | Should -Be 1
            $result.Summary[0].SuccessRate | Should -Be 100
            $result.Summary[0].RequestedCompression | Should -BeExactly $Mode
            $result.Recommendation.RequestedCompression | Should -BeExactly $Mode
            $result.Recommendation.BlockSizeKB | Should -Be 4
            $csvRows = @(Import-Csv -LiteralPath $csvPath)
            $csvRows.Count | Should -Be 1
            $csvRows[0].RequestedCompression | Should -BeExactly $Mode
            Test-Path -LiteralPath $csvDirectory | Should -BeTrue
            Test-Path -LiteralPath $result.Results[0].ReceiveFolderPath | Should -BeFalse
            Should -Invoke Send-KlipAround -Times 1 -Exactly -ParameterFilter { $NoCompression.IsPresent -eq $Disabled }
            Should -Invoke Remove-Job -Times 1 -Exactly

            Mock Import-Module { }
            Mock Receive-KlipAround { }
            $jobArguments = $script:benchmarkJobArguments
            & $script:benchmarkJobScript @jobArguments
            Should -Invoke Receive-KlipAround -Times 1 -Exactly -ParameterFilter { $NoCompression.IsPresent -eq $Disabled }
        }

        It 'does not overwrite pre-existing files in the destination' {
            $oldRun = Join-Path $TestDrive 'B4-W1-CCRC32C-I1'
            $null = New-Item -Path $oldRun -ItemType Directory
            $existing = Join-Path $oldRun 'benchmark-1MB.bin'
            [IO.File]::WriteAllText($existing, 'keep')
            Mock Start-Job { [pscustomobject]@{ Id = 123 } }
            Mock Send-KlipAround { throw 'Simulated transfer failure' }
            Mock Get-Job { [pscustomobject]@{ State = 'Completed' } }
            Mock Remove-Job { }

            $result = Test-KlipAroundPerformance -DestinationPath $TestDrive -BlockSizesKB 4 -WindowSizes 1 -Iterations 1 -TestFileSizeMB 1 -TimeoutSeconds 10
            [IO.File]::ReadAllText($existing) | Should -Be 'keep'
            $result.Results[0].ReceiveFolderPath | Should -Not -Be $oldRun
            Test-Path -LiteralPath $result.Results[0].ReceiveFolderPath | Should -BeFalse
            $result.Results[0].Succeeded | Should -BeFalse
        }

        It 'reports a receiver job failure with the requested mode' {
            Mock Start-Job { [pscustomobject]@{ Id = 123 } }
            Mock Start-Sleep { }
            Mock Send-KlipAround { }
            Mock Wait-Job { [pscustomobject]@{ Id = $Id } }
            Mock Get-Job { [pscustomobject]@{ State = 'Failed' } }
            Mock Receive-Job { 'Simulated receiver failure' }
            Mock Remove-Job { }

            $result = Test-KlipAroundPerformance -DestinationPath $TestDrive -BlockSizesKB 4 -WindowSizes 1 -Iterations 1 -TestFileSizeMB 1 -TimeoutSeconds 10
            $result.Results[0].Succeeded | Should -BeFalse
            $result.Results[0].Error | Should -Match 'Simulated receiver failure'
            $result.Results[0].RequestedCompression | Should -BeExactly 'Opportunistic'
            $result.Summary[0].Successes | Should -Be 0
        }

        It 'reports job cleanup failures without losing the transfer failure' {
            Mock Start-Job { [pscustomobject]@{ Id = 123 } }
            Mock Send-KlipAround { throw 'Simulated transfer failure' }
            Mock Get-Job { [pscustomobject]@{ State = 'Running' } }
            Mock Stop-Job { throw 'Simulated stop failure' }
            Mock Remove-Job { throw 'Simulated remove failure' }

            $warnings = @()
            $result = Test-KlipAroundPerformance -DestinationPath $TestDrive -BlockSizesKB 4 -WindowSizes 1 -Iterations 1 -TestFileSizeMB 1 -TimeoutSeconds 10 -NoCompression -WarningAction SilentlyContinue -WarningVariable warnings
            $result.Results[0].Succeeded | Should -BeFalse
            $result.Results[0].RequestedCompression | Should -BeExactly 'RawOnly'
            $result.Results[0].Error | Should -Match 'Simulated transfer failure'
            ($warnings | Out-String) | Should -Match 'Simulated stop failure'
            ($warnings | Out-String) | Should -Match 'Simulated remove failure'
            Should -Invoke Remove-Job -Times 1 -Exactly
        }
    }
}

Describe 'Test-KlipAroundTransport' {
    InModuleScope KlipAround {
        BeforeEach {
            $script:kliparoundTestClipboardText = 'ORIGINAL'
            Mock Set-KlipAroundClipboardText {
                param([string]$Text)
                $script:kliparoundTestClipboardText = $Text
            }
            Mock Get-KlipAroundClipboardText {
                return $script:kliparoundTestClipboardText
            }
        }

        It 'does not access the clipboard without explicit permission' {
            $result = Test-KlipAroundTransport -ProbeClipboardBytes 4096
            $result.Succeeded | Should -BeFalse
            $result.Message | Should -Match '-NoRestoreClipboard'
            $result.ProbeBytesWritten | Should -Be 0
            Should -Invoke Set-KlipAroundClipboardText -Times 0 -Exactly
            Should -Invoke Get-KlipAroundClipboardText -Times 0 -Exactly
            $script:kliparoundTestClipboardText | Should -Be 'ORIGINAL'
        }

        It 'runs and leaves the probe on the clipboard with explicit permission' {
            $result = Test-KlipAroundTransport -ProbeClipboardBytes 4096 -NoRestoreClipboard
            $result.Succeeded | Should -Be $true
            $result.RoundTripMatch | Should -Be $true
            $script:kliparoundTestClipboardText | Should -Match '^\[KLIPAROUND-PROBE\]'
        }

        It 'reports clipboard errors after an authorized probe' {
            Mock Set-KlipAroundClipboardText { throw 'Clipboard unavailable' }
            $result = Test-KlipAroundTransport -ProbeClipboardBytes 4096 -NoRestoreClipboard
            $result.Succeeded | Should -BeFalse
            $result.Message | Should -Match 'Clipboard unavailable'
        }
    }
}

Describe 'Clipboard command wrappers' {
    InModuleScope KlipAround {
        It 'routes writes through xclip on PowerShell Core Linux' {
            if ($PSVersionTable.PSEdition -ne 'Core' -or -not $IsLinux) {
                Set-ItResult -Skipped -Because 'The xclip wrapper is used only on PowerShell Core Linux.'
                return
            }

            Mock Invoke-KlipAroundXclip { }
            Set-KlipAroundClipboardText -Text 'clipboard payload' -TimeoutMilliseconds 1234

            Should -Invoke Invoke-KlipAroundXclip -Times 1 -Exactly -ParameterFilter {
                $Operation -eq 'Write' -and $Text -eq 'clipboard payload' -and $TimeoutMilliseconds -eq 1234
            }
        }

        It 'reads non-empty text through xclip on PowerShell Core Linux' {
            if ($PSVersionTable.PSEdition -ne 'Core' -or -not $IsLinux) {
                Set-ItResult -Skipped -Because 'The xclip wrapper is used only on PowerShell Core Linux.'
                return
            }

            Mock Invoke-KlipAroundXclip { return 'clipboard payload' }
            Get-KlipAroundClipboardText -TimeoutMilliseconds 2345 | Should -Be 'clipboard payload'
            Should -Invoke Invoke-KlipAroundXclip -Times 1 -Exactly -ParameterFilter {
                $Operation -eq 'Read' -and $TimeoutMilliseconds -eq 2345
            }
        }

        It 'rejects empty text returned by xclip on PowerShell Core Linux' {
            if ($PSVersionTable.PSEdition -ne 'Core' -or -not $IsLinux) {
                Set-ItResult -Skipped -Because 'The xclip wrapper is used only on PowerShell Core Linux.'
                return
            }

            Mock Invoke-KlipAroundXclip { return '  ' }
            { Get-KlipAroundClipboardText } | Should -Throw '*Clipboard is empty or does not contain text*'
        }

        It 'propagates <Operation> errors from xclip on PowerShell Core Linux' -TestCases @(
            @{ Operation = 'Read' }
            @{ Operation = 'Write' }
        ) {
            param($Operation)
            if ($PSVersionTable.PSEdition -ne 'Core' -or -not $IsLinux) {
                Set-ItResult -Skipped -Because 'The xclip wrapper is used only on PowerShell Core Linux.'
                return
            }

            Mock Invoke-KlipAroundXclip { throw 'Simulated xclip failure.' }
            if ($Operation -eq 'Read') {
                { Get-KlipAroundClipboardText } | Should -Throw '*Simulated xclip failure*'
            }
            else {
                { Set-KlipAroundClipboardText -Text 'clipboard payload' } | Should -Throw '*Simulated xclip failure*'
            }
        }

        It 'writes through Set-Clipboard outside PowerShell Core Linux' {
            if ($PSVersionTable.PSEdition -eq 'Core' -and $IsLinux) {
                Set-ItResult -Skipped -Because 'Set-Clipboard is not the Linux clipboard backend.'
                return
            }

            Mock Get-Command { return 'available' } -ParameterFilter { $Name -eq 'Set-Clipboard' }
            Mock Set-Clipboard { }
            Set-KlipAroundClipboardText -Text 'clipboard payload'

            Should -Invoke Set-Clipboard -Times 1 -Exactly -ParameterFilter {
                $Value -eq 'clipboard payload' -and $ErrorAction -eq 'Stop'
            }
        }

        It 'fails explicitly when Set-Clipboard is unavailable' {
            if ($PSVersionTable.PSEdition -eq 'Core' -and $IsLinux) {
                Set-ItResult -Skipped -Because 'Set-Clipboard is not the Linux clipboard backend.'
                return
            }

            Mock Get-Command { return $null } -ParameterFilter { $Name -eq 'Set-Clipboard' }
            { Set-KlipAroundClipboardText -Text 'clipboard payload' } |
                Should -Throw '*Set-Clipboard is not available*'
        }

        It 'propagates Set-Clipboard write failures' {
            if ($PSVersionTable.PSEdition -eq 'Core' -and $IsLinux) {
                Set-ItResult -Skipped -Because 'Set-Clipboard is not the Linux clipboard backend.'
                return
            }

            Mock Get-Command { return 'available' } -ParameterFilter { $Name -eq 'Set-Clipboard' }
            Mock Set-Clipboard { throw 'Simulated clipboard write failure.' }
            { Set-KlipAroundClipboardText -Text 'clipboard payload' } |
                Should -Throw '*Simulated clipboard write failure*'
        }

        It 'reads raw text through Get-Clipboard outside PowerShell Core Linux' {
            if ($PSVersionTable.PSEdition -eq 'Core' -and $IsLinux) {
                Set-ItResult -Skipped -Because 'Get-Clipboard is not the Linux clipboard backend.'
                return
            }

            Mock Get-Command { return 'available' } -ParameterFilter { $Name -eq 'Get-Clipboard' }
            Mock Get-Clipboard { return 'clipboard payload' }
            Get-KlipAroundClipboardText | Should -Be 'clipboard payload'

            Should -Invoke Get-Clipboard -Times 1 -Exactly -ParameterFilter {
                $Raw -and $ErrorAction -eq 'Stop'
            }
        }

        It 'fails explicitly when Get-Clipboard is unavailable' {
            if ($PSVersionTable.PSEdition -eq 'Core' -and $IsLinux) {
                Set-ItResult -Skipped -Because 'Get-Clipboard is not the Linux clipboard backend.'
                return
            }

            Mock Get-Command { return $null } -ParameterFilter { $Name -eq 'Get-Clipboard' }
            { Get-KlipAroundClipboardText } | Should -Throw '*Get-Clipboard is not available*'
        }

        It 'rejects empty text returned by Get-Clipboard' {
            if ($PSVersionTable.PSEdition -eq 'Core' -and $IsLinux) {
                Set-ItResult -Skipped -Because 'Get-Clipboard is not the Linux clipboard backend.'
                return
            }

            Mock Get-Command { return 'available' } -ParameterFilter { $Name -eq 'Get-Clipboard' }
            Mock Get-Clipboard { return '  ' }
            { Get-KlipAroundClipboardText } | Should -Throw '*Clipboard is empty or does not contain text*'
        }

        It 'propagates Get-Clipboard read failures' {
            if ($PSVersionTable.PSEdition -eq 'Core' -and $IsLinux) {
                Set-ItResult -Skipped -Because 'Get-Clipboard is not the Linux clipboard backend.'
                return
            }

            Mock Get-Command { return 'available' } -ParameterFilter { $Name -eq 'Get-Clipboard' }
            Mock Get-Clipboard { throw 'Simulated clipboard read failure.' }
            { Get-KlipAroundClipboardText } | Should -Throw '*Simulated clipboard read failure*'
        }
    }
}

Describe 'Linux clipboard errors' {
    InModuleScope KlipAround {
        BeforeAll {
            if (-not ('KlipAroundBlockingCloseWriter' -as [type])) {
                Add-Type -TypeDefinition @'
using System;
using System.IO;
using System.Text;
using System.Threading;

public sealed class KlipAroundBlockingCloseWriter : StreamWriter {
    public readonly ManualResetEventSlim Started = new ManualResetEventSlim();
    public readonly ManualResetEventSlim Release = new ManualResetEventSlim();

    public KlipAroundBlockingCloseWriter(Stream stream)
        : base(stream, new UTF8Encoding(false), 1024, true) { }

    public override void Close() {
        Started.Set();
        if (!Release.Wait(TimeSpan.FromSeconds(10))) {
            throw new TimeoutException("Test close was not released.");
        }
        base.Close();
    }
}
'@
            }
        }

        It 'reports when xclip is unavailable' {
            if ($PSVersionTable.PSEdition -eq 'Desktop') {
                Set-ItResult -Skipped -Because 'The xclip subprocess requires PowerShell Core on Linux.'
                return
            }
            $originalPath = $env:PATH
            $originalDisplay = $env:DISPLAY
            try {
                $env:PATH = $TestDrive
                $env:DISPLAY = ':test'
                { Invoke-KlipAroundXclip -Operation Read } | Should -Throw '*requires xclip on PATH*'
            }
            finally {
                $env:PATH = $originalPath
                $env:DISPLAY = $originalDisplay
            }
        }

        It 'reports when the X11 display is unavailable' {
            $originalDisplay = $env:DISPLAY
            try {
                $env:DISPLAY = ''
                { Invoke-KlipAroundXclip -Operation Read } | Should -Throw '*DISPLAY is not set*'
            }
            finally {
                $env:DISPLAY = $originalDisplay
            }
        }

        It 'flushes buffered input while closing it off the calling thread' {
            $stream = [IO.MemoryStream]::new()
            $writer = [KlipAroundBlockingCloseWriter]::new($stream)
            try {
                $writer.Write('buffered input')
                $close = Start-KlipAroundXclipInputClose -Writer $writer
                $writer.Started.Wait(5000) | Should -BeTrue
                $close.IsCompleted | Should -BeFalse
                $writer.Release.Set()
                $close.Wait(5000) | Should -BeTrue
                [Text.Encoding]::UTF8.GetString($stream.ToArray()) | Should -Be 'buffered input'
            }
            finally {
                $writer.Release.Set()
                $stream.Dispose()
            }
        }

        It 'unblocks a real pipe close after its stalled child is stopped' {
            if ($PSVersionTable.PSEdition -ne 'Core' -or -not $IsLinux) {
                Set-ItResult -Skipped -Because 'The xclip subprocess runs on Linux.'
                return
            }

            $process = [Diagnostics.Process]::new()
            $process.StartInfo.FileName = '/bin/sh'
            $process.StartInfo.Arguments = '-c "exec sleep 30"'
            $process.StartInfo.UseShellExecute = $false
            $process.StartInfo.RedirectStandardInput = $true
            $started = $false
            $write = $null
            $close = $null
            try {
                [void]$process.Start()
                $started = $true
                $writer = $process.StandardInput
                $writer.AutoFlush = $false
                $bytes = [byte[]]::new(4194304)
                $write = $writer.BaseStream.WriteAsync($bytes, 0, $bytes.Length)
                $writer.Write('buffered input')
                $close = Start-KlipAroundXclipInputClose -Writer $writer
                $close.Wait(500) | Should -BeFalse

                Stop-Process -Id $process.Id -ErrorAction Stop
                $process.WaitForExit(5000) | Should -BeTrue
                try {
                    [void]$close.Wait(5000)
                }
                catch {
                    if (-not $close.IsFaulted) { throw }
                }
                $close.IsCompleted | Should -BeTrue
            }
            finally {
                if ($started -and -not $process.HasExited) {
                    Stop-Process -Id $process.Id -ErrorAction Stop
                    [void]$process.WaitForExit(5000)
                }
                if ($null -ne $write -and $write.IsFaulted) { $null = $write.Exception }
                if ($null -ne $close -and $close.IsFaulted) { $null = $close.Exception }
                $process.Dispose()
            }
        }

        It 'reports a close-only <ErrorKind> error with child exit <ExitCode>' -TestCases @(
            @{ ExitCode = 0; ErrorKind = 'io'; Expected = '*synthetic close failure*' }
            @{ ExitCode = 42; ErrorKind = 'io'; Expected = '*xclip failed (exit 42): synthetic child failure*' }
            @{ ExitCode = 42; ErrorKind = 'unexpected'; Expected = '*synthetic unexpected close failure*' }
        ) {
            param($ExitCode, $ErrorKind, $Expected)
            if ($PSVersionTable.PSEdition -ne 'Core' -or -not $IsLinux) {
                Set-ItResult -Skipped -Because 'The xclip subprocess runs on Linux.'
                return
            }

            $fakeDirectory = Join-Path $TestDrive "fake-xclip-close-$ExitCode-$ErrorKind"
            [void](New-Item -ItemType Directory -Path $fakeDirectory -ErrorAction Stop)
            $fakeXclip = Join-Path $fakeDirectory 'xclip'
            [IO.File]::WriteAllText($fakeXclip, "#!/bin/sh`nIFS= read -r line`nprintf '%s\n' 'synthetic child failure' >&2`nexit $ExitCode`n")
            & chmod +x $fakeXclip
            if ($LASTEXITCODE -ne 0) { throw 'Could not make the xclip test executable.' }
            $script:closeError = if ($ErrorKind -eq 'io') {
                [IO.IOException]::new('synthetic close failure')
            }
            else {
                [InvalidOperationException]::new('synthetic unexpected close failure')
            }
            Mock Start-KlipAroundXclipInputClose {
                [Threading.Tasks.Task]::FromException($script:closeError)
            }
            $originalPath = $env:PATH
            $originalDisplay = $env:DISPLAY
            try {
                $env:PATH = "${fakeDirectory}:$originalPath"
                $env:DISPLAY = ':test'
                { Invoke-KlipAroundXclip -Operation Write -Text "input`n" -TimeoutMilliseconds 5000 } |
                    Should -Throw $Expected
                Should -Invoke Start-KlipAroundXclipInputClose -Times 1 -Exactly
            }
            finally {
                $env:PATH = $originalPath
                $env:DISPLAY = $originalDisplay
            }
        }

        It 'times out a stalled input close and stops its child' {
            if ($PSVersionTable.PSEdition -ne 'Core' -or -not $IsLinux) {
                Set-ItResult -Skipped -Because 'The xclip subprocess runs on Linux.'
                return
            }

            $fakeDirectory = Join-Path $TestDrive 'fake-xclip-stalled-close'
            [void](New-Item -ItemType Directory -Path $fakeDirectory)
            $fakeXclip = Join-Path $fakeDirectory 'xclip'
            [IO.File]::WriteAllText($fakeXclip, "#!/bin/sh`necho `$`$ > `"`$KLIPAROUND_TEST_XCLIP_PID`"`nexec sleep 30`n")
            & chmod +x $fakeXclip
            if ($LASTEXITCODE -ne 0) { throw 'Could not make the xclip test executable.' }
            $script:closeCompletion = [Threading.Tasks.TaskCompletionSource[bool]]::new()
            Mock Start-KlipAroundXclipInputClose { $script:closeCompletion.Task }
            $originalPath = $env:PATH
            $originalDisplay = $env:DISPLAY
            $originalPidFile = $env:KLIPAROUND_TEST_XCLIP_PID
            try {
                $env:PATH = "${fakeDirectory}:$originalPath"
                $env:DISPLAY = ':test'
                $env:KLIPAROUND_TEST_XCLIP_PID = Join-Path $fakeDirectory 'pid'
                $timer = [Diagnostics.Stopwatch]::StartNew()
                { Invoke-KlipAroundXclip -Operation Write -Text 'input' -TimeoutMilliseconds 500 } |
                    Should -Throw '*xclip Write timed out*'
                $timer.Elapsed.TotalSeconds | Should -BeLessThan 5
                $childId = [int][IO.File]::ReadAllText($env:KLIPAROUND_TEST_XCLIP_PID)
                Get-Process -Id $childId -ErrorAction SilentlyContinue | Should -BeNullOrEmpty
                Should -Invoke Start-KlipAroundXclipInputClose -Times 1 -Exactly
            }
            finally {
                [void]$script:closeCompletion.TrySetResult($true)
                $env:PATH = $originalPath
                $env:DISPLAY = $originalDisplay
                $env:KLIPAROUND_TEST_XCLIP_PID = $originalPidFile
            }
        }

        It 'reports the child failure before a broken input pipe' {
            if ($PSVersionTable.PSEdition -ne 'Core' -or -not $IsLinux) {
                Set-ItResult -Skipped -Because 'The xclip subprocess runs on Linux.'
                return
            }

            $fakeDirectory = Join-Path $TestDrive 'fake-xclip-failure'
            [void](New-Item -ItemType Directory -Path $fakeDirectory)
            $fakeXclip = Join-Path $fakeDirectory 'xclip'
            [IO.File]::WriteAllText($fakeXclip, "#!/bin/sh`nprintf '%s\n' 'synthetic xclip failure' >&2`nexit 42`n")
            & chmod +x $fakeXclip
            if ($LASTEXITCODE -ne 0) { throw 'Could not make the xclip test executable.' }
            $originalPath = $env:PATH
            $originalDisplay = $env:DISPLAY
            try {
                $env:PATH = "${fakeDirectory}:$originalPath"
                $env:DISPLAY = ':test'
                { Invoke-KlipAroundXclip -Operation Write -Text ('x' * 4194304) -TimeoutMilliseconds 5000 } |
                    Should -Throw '*xclip failed (exit 42): synthetic xclip failure*'
            }
            finally {
                $env:PATH = $originalPath
                $env:DISPLAY = $originalDisplay
            }
        }

        It 'surfaces an input pipe failure even when the child succeeds' {
            if ($PSVersionTable.PSEdition -ne 'Core' -or -not $IsLinux) {
                Set-ItResult -Skipped -Because 'The xclip subprocess runs on Linux.'
                return
            }

            $fakeDirectory = Join-Path $TestDrive 'fake-xclip-early-success'
            [void](New-Item -ItemType Directory -Path $fakeDirectory)
            $fakeXclip = Join-Path $fakeDirectory 'xclip'
            [IO.File]::WriteAllText($fakeXclip, "#!/bin/sh`nexit 0`n")
            & chmod +x $fakeXclip
            if ($LASTEXITCODE -ne 0) { throw 'Could not make the xclip test executable.' }
            $originalPath = $env:PATH
            $originalDisplay = $env:DISPLAY
            try {
                $env:PATH = "${fakeDirectory}:$originalPath"
                $env:DISPLAY = ':test'
                { Invoke-KlipAroundXclip -Operation Write -Text ('x' * 4194304) -TimeoutMilliseconds 5000 } |
                    Should -Throw '*Broken pipe*'
            }
            finally {
                $env:PATH = $originalPath
                $env:DISPLAY = $originalDisplay
            }
        }

        It 'times out and stops stalled xclip <Operation> operations with CloseInput=<CloseInput>' -TestCases @(
            @{ Operation = 'Read'; CloseInput = $false }
            @{ Operation = 'Write'; CloseInput = $false }
            @{ Operation = 'Write'; CloseInput = $true }
        ) {
            param($Operation, $CloseInput)
            if ($PSVersionTable.PSEdition -ne 'Core' -or -not $IsLinux) {
                Set-ItResult -Skipped -Because 'The xclip subprocess runs on Linux.'
                return
            }

            $fakeDirectory = Join-Path $TestDrive "fake-xclip-$Operation-$CloseInput"
            [void](New-Item -ItemType Directory -Path $fakeDirectory)
            $fakeXclip = Join-Path $fakeDirectory 'xclip'
            $closeInputCommand = if ($CloseInput) { "exec 0<&-`n" } else { '' }
            [IO.File]::WriteAllText($fakeXclip, "#!/bin/sh`n${closeInputCommand}echo `$`$ > `"`$KLIPAROUND_TEST_XCLIP_PID`"`nexec sleep 30`n")
            & chmod +x $fakeXclip
            if ($LASTEXITCODE -ne 0) { throw 'Could not make the xclip test executable.' }
            $originalPath = $env:PATH
            $originalDisplay = $env:DISPLAY
            $originalPidFile = $env:KLIPAROUND_TEST_XCLIP_PID
            try {
                $env:PATH = "${fakeDirectory}:$originalPath"
                $env:DISPLAY = ':test'
                $env:KLIPAROUND_TEST_XCLIP_PID = Join-Path $fakeDirectory 'pid'
                $timer = [Diagnostics.Stopwatch]::StartNew()
                { Invoke-KlipAroundXclip -Operation $Operation -Text ('x' * 4194304) -TimeoutMilliseconds 500 } |
                    Should -Throw "*xclip $Operation timed out*"
                $timer.Elapsed.TotalSeconds | Should -BeLessThan 5
                $childId = [int][IO.File]::ReadAllText($env:KLIPAROUND_TEST_XCLIP_PID)
                Get-Process -Id $childId -ErrorAction SilentlyContinue | Should -BeNullOrEmpty
            }
            finally {
                $env:PATH = $originalPath
                $env:DISPLAY = $originalDisplay
                $env:KLIPAROUND_TEST_XCLIP_PID = $originalPidFile
            }
        }

        It 'surfaces clipboard failures while waiting for a message' {
            Mock New-KlipAroundClipboardListener { $null }
            Mock Get-KlipAroundClipboardText { throw [System.InvalidOperationException]::new('Clipboard unavailable') }
            { Wait-KlipAroundMessage -SessionId 'test' -ExpectedRole Sender -ExpectedMessageType HELLO -TimeoutSeconds 1 } |
                Should -Throw '*Clipboard unavailable*'
        }

        It 'skips listener initialization when disabled for low-noise waits' {
            Mock New-KlipAroundClipboardListener { throw 'listener should not be called' }
            Mock Start-Sleep { }
            Mock Get-KlipAroundClipboardText { throw 'Clipboard is empty.' }

            { Wait-KlipAroundMessage -SessionId 'test' -ExpectedRole Sender -ExpectedMessageType HELLO -TimeoutSeconds 1 -DisableClipboardListener } |
                Should -Throw '*Timed out waiting for message types*'
            Should -Invoke New-KlipAroundClipboardListener -Times 0 -Exactly
        }

        It 'reports listener disposal failures while preserving the received message' {
            $script:disposalTestListener = [pscustomobject]@{}
            $script:disposalTestListener | Add-Member -MemberType ScriptMethod -Name Dispose -Value { throw 'Simulated disposal failure' }
            $script:disposalTestMessage = New-KlipAroundMessage -SessionId 'test' -Role Sender -MessageType HELLO
            Mock New-KlipAroundClipboardListener { $script:disposalTestListener }
            Mock Get-KlipAroundClipboardText { ConvertTo-KlipAroundEnvelope -Message $script:disposalTestMessage }

            $warnings = @()
            $received = Wait-KlipAroundMessage -SessionId 'test' -ExpectedRole Sender -ExpectedMessageType HELLO -TimeoutSeconds 1 -WarningAction SilentlyContinue -WarningVariable warnings
            $received.MessageId | Should -Be $script:disposalTestMessage.MessageId
            ($warnings | Out-String) | Should -Match 'Simulated disposal failure'
        }

        It 'preserves a clipboard failure when listener disposal also fails' {
            $script:disposalTestListener = [pscustomobject]@{}
            $script:disposalTestListener | Add-Member -MemberType ScriptMethod -Name Dispose -Value { throw 'Simulated disposal failure' }
            Mock New-KlipAroundClipboardListener { $script:disposalTestListener }
            Mock Get-KlipAroundClipboardText { throw [System.InvalidOperationException]::new('Clipboard unavailable') }

            $warnings = @()
            $failure = $null
            try {
                Wait-KlipAroundMessage -SessionId 'test' -ExpectedRole Sender -ExpectedMessageType HELLO -TimeoutSeconds 1 -WarningAction SilentlyContinue -WarningVariable warnings
            }
            catch {
                $failure = $_
            }
            $failure.Exception.Message | Should -Be 'Clipboard unavailable'
            ($warnings | Out-String) | Should -Match 'Simulated disposal failure'
        }

        It 'allows a polling interval for a clipboard read near the message deadline' {
            $script:timeoutBudgets = @()
            Mock New-KlipAroundClipboardListener { $null }
            Mock Start-Sleep { }
            Mock Get-KlipAroundClipboardText {
                $script:timeoutBudgets += $TimeoutMilliseconds
                if ($TimeoutMilliseconds -lt 250) {
                    throw [System.InvalidOperationException]::new('Clipboard read budget is too short')
                }
                throw 'Clipboard is empty.'
            }

            { Wait-KlipAroundMessage -SessionId 'test' -ExpectedRole Sender -ExpectedMessageType HELLO -TimeoutSeconds 1 } |
                Should -Throw '*Timed out waiting for message types*'
            $script:timeoutBudgets.Count | Should -BeGreaterThan 0
            ($script:timeoutBudgets | Measure-Object -Minimum).Minimum | Should -BeGreaterOrEqual 250
        }

        It 'surfaces clipboard failures when receiving an initial HELLO' {
            Mock Get-KlipAroundClipboardText { throw [System.InvalidOperationException]::new('Clipboard unavailable') }
            { Receive-KlipAround -DestinationPath $TestDrive -TimeoutSeconds 1 } |
                Should -Throw '*Clipboard unavailable*'
        }

        It 'reports an inaccessible X11 display without falling back to an internal clipboard' {
            if ($PSVersionTable.PSEdition -ne 'Core' -or -not $IsLinux -or $env:KLIPAROUND_TEST_REAL_CLIPBOARD -ne '1') {
                Set-ItResult -Skipped -Because 'A dedicated Linux X11 clipboard must be explicitly enabled.'
                return
            }

            $originalDisplay = $env:DISPLAY
            try {
                $env:DISPLAY = ':65530'
                $result = Test-KlipAroundTransport -ProbeClipboardBytes 256 -NoRestoreClipboard
                $result.Succeeded | Should -BeFalse
                $result.Message | Should -Match 'xclip failed'
                { Receive-KlipAround -DestinationPath $TestDrive -TimeoutSeconds 1 } |
                    Should -Throw '*xclip failed*'
            }
            finally {
                $env:DISPLAY = $originalDisplay
            }
        }

        It 'round-trips the native Linux clipboard' {
            if ($PSVersionTable.PSEdition -ne 'Core' -or -not $IsLinux -or $env:KLIPAROUND_TEST_REAL_CLIPBOARD -ne '1') {
                Set-ItResult -Skipped -Because 'A dedicated Linux X11 clipboard must be explicitly enabled.'
                return
            }

            $result = Test-KlipAroundTransport -ProbeClipboardBytes 4096 -NoRestoreClipboard
            $result.Succeeded | Should -BeTrue
            $result.RoundTripMatch | Should -BeTrue
        }
    }
}

Describe 'KlipAround clipboard listener' {
    InModuleScope KlipAround {
        It 'starts an operational listener on Windows' {
            if ([System.Environment]::OSVersion.Platform -ne [System.PlatformID]::Win32NT) {
                Set-ItResult -Skipped -Because 'The clipboard listener is Windows-only.'
                return
            }

            $listener = New-KlipAroundClipboardListener
            $listener | Should -Not -BeNull
            try {
                $listener.IsOperational | Should -BeTrue
            }
            finally {
                $listener.Dispose()
            }
        }

        Describe 'Multi-file transfer' -Tag @('Slow', 'TransferMatrix') {
            BeforeAll {
                function Test-LegacyPackageAvailable {
                    param([string]$Path, [bool]$Required)

                    if (Test-Path -LiteralPath $Path -PathType Leaf) {
                        return $true
                    }
                    if ($Required) {
                        throw 'The verified 1.0.4 package is required for compatibility validation.'
                    }
                    return $false
                }
            }

            It 'reports an unavailable legacy package as optional in an ordinary run' {
                Test-LegacyPackageAvailable -Path (Join-Path $TestDrive 'missing.nupkg') -Required $false |
                    Should -BeFalse
            }

            It 'fails when compatibility validation requires an unavailable legacy package' {
                { Test-LegacyPackageAvailable -Path (Join-Path $TestDrive 'missing.nupkg') -Required $true } |
                    Should -Throw '*package is required*'
            }

            It 'transfers boundary-sized files with <InputMode>, <Algorithm> and PrecomputeHash=<PrecomputeHash>' -TestCases @(
                @{ InputMode = 'NativeLinuxClipboard'; Algorithm = 'SHA256'; PrecomputeHash = $false }
                @{ InputMode = 'Parameter'; Algorithm = 'SHA256'; PrecomputeHash = $false }
                @{ InputMode = 'Parameter'; Algorithm = 'SHA256'; PrecomputeHash = $true }
                @{ InputMode = 'Parameter'; Algorithm = 'CRC32C'; PrecomputeHash = $false }
                @{ InputMode = 'Parameter'; Algorithm = 'CRC32C'; PrecomputeHash = $true }
                @{ InputMode = 'PipelineStrings'; Algorithm = 'SHA256'; PrecomputeHash = $false }
                @{ InputMode = 'PipelinePathProperty'; Algorithm = 'SHA256'; PrecomputeHash = $false }
                @{ InputMode = 'PipelineFullNameProperty'; Algorithm = 'SHA256'; PrecomputeHash = $false }
                @{ InputMode = 'PipelineFiles'; Algorithm = 'SHA256'; PrecomputeHash = $false }
                @{ InputMode = 'PipelineLiteralName'; Algorithm = 'SHA256'; PrecomputeHash = $true }
                @{ InputMode = 'ParameterLiteralName'; Algorithm = 'SHA256'; PrecomputeHash = $false }
                @{ InputMode = 'WildcardPath'; Algorithm = 'SHA256'; PrecomputeHash = $false }
                @{ InputMode = 'ForceReplace'; Algorithm = 'SHA256'; PrecomputeHash = $false }
                @{ InputMode = 'DropFirstAck'; Algorithm = 'SHA256'; PrecomputeHash = $false }
                @{ InputMode = 'DropFinalAck'; Algorithm = 'SHA256'; PrecomputeHash = $false }
                @{ InputMode = 'DropFirstAckShort'; Algorithm = 'SHA256'; PrecomputeHash = $false }
                @{ InputMode = 'DropFinalAckShort'; Algorithm = 'SHA256'; PrecomputeHash = $false }
                @{ InputMode = 'DropFinAck'; Algorithm = 'SHA256'; PrecomputeHash = $false }
                @{ InputMode = 'Authenticated'; Algorithm = 'SHA256'; PrecomputeHash = $false }
                @{ InputMode = 'DropFinalAckAuth'; Algorithm = 'SHA256'; PrecomputeHash = $false }
                @{ InputMode = 'LegacySender'; Algorithm = 'SHA256'; PrecomputeHash = $false }
                @{ InputMode = 'LegacyReceiver'; Algorithm = 'SHA256'; PrecomputeHash = $false }
                @{ InputMode = 'LegacySenderAuth'; Algorithm = 'SHA256'; PrecomputeHash = $false }
                @{ InputMode = 'LegacyReceiverAuth'; Algorithm = 'SHA256'; PrecomputeHash = $false }
            ) {
                param($InputMode, $Algorithm, $PrecomputeHash)

                if ($InputMode -eq 'NativeLinuxClipboard' -and
                    ($PSVersionTable.PSEdition -ne 'Core' -or -not $IsLinux -or $env:KLIPAROUND_TEST_REAL_CLIPBOARD -ne '1')) {
                    Set-ItResult -Skipped -Because 'A dedicated Linux X11 clipboard must be explicitly enabled.'
                    return
                }

                $source = Join-Path $TestDrive "source-$InputMode-$Algorithm-$PrecomputeHash"
                $destination = Join-Path $TestDrive "destination-$InputMode-$Algorithm-$PrecomputeHash"
                $null = New-Item -ItemType Directory -Path $source, $destination
                $sizes = if ($InputMode -like 'Drop*' -or $InputMode -like 'Legacy*') { @(8193) } elseif ($InputMode -eq 'NativeLinuxClipboard') { @(0, 1, 4097) } else { @(0, 1, 4095, 4096, 4097, 8193) }
                $paths = @(
                    foreach ($size in $sizes) {
                        $name = if ($InputMode -like '*LiteralName' -and $size -eq 4095) { 'size-[4095].bin' } else { "size-$size.bin" }
                        $path = Join-Path $source $name
                        $bytes = New-Object byte[] $size
                        for ($i = 0; $i -lt $size; $i++) {
                            $bytes[$i] = $i % 251
                        }
                        [IO.File]::WriteAllBytes($path, $bytes)
                        if ($InputMode -eq 'ForceReplace') {
                            [IO.File]::WriteAllText((Join-Path $destination $name), 'previous contents')
                        }
                        $path
                    }
                )

                $clipboard = [hashtable]::Synchronized(@{ Text = ''; DropCount = 0 })
                $ready = [System.Threading.ManualResetEventSlim]::new($false)
                $senderReady = [System.Threading.ManualResetEventSlim]::new($false)
                $sessionId = [guid]::NewGuid().ToString()
                $manifest = (Resolve-Path (Join-Path $PSScriptRoot '..\KlipAround.psd1')).Path
                $senderManifest = $manifest
                $receiverManifest = $manifest
                if ($InputMode -like 'Legacy*') {
                    $package = Join-Path $PSScriptRoot '..\artifacts\KlipAround.1.0.4.nupkg'
                    $requireLegacyPackage = $env:KLIPAROUND_REQUIRE_LEGACY_PACKAGE -eq '1'
                    if (-not (Test-LegacyPackageAvailable -Path $package -Required $requireLegacyPackage)) {
                        Set-ItResult -Skipped -Because 'The verified 1.0.4 package is not available locally.'
                        return
                    }
                    $expectedHash = 'B5480D65C6FD5AC700CF1661D502C5C2AC2FDE0DA9ADE1E3365D28E231A24063'
                    (Get-FileHash -LiteralPath $package -Algorithm SHA256).Hash | Should -BeExactly $expectedHash
                    $legacyDirectory = Join-Path $TestDrive "legacy-$InputMode"
                    Add-Type -AssemblyName System.IO.Compression.FileSystem
                    [IO.Compression.ZipFile]::ExtractToDirectory((Resolve-Path -LiteralPath $package).Path, $legacyDirectory)
                    $legacyManifest = (Resolve-Path (Join-Path $legacyDirectory 'KlipAround.psd1')).Path
                    if ($InputMode -like 'LegacySender*') { $senderManifest = $legacyManifest }
                    else { $receiverManifest = $legacyManifest }
                }
                $runTransfer = {
                    param($Manifest, $Clipboard, $Ready, $SenderReady, $SessionId, $Paths, $Destination, $IsSender, $Algorithm, $PrecomputeHash, $InputMode)

                    $ErrorActionPreference = 'Stop'
                    $ProgressPreference = 'SilentlyContinue'
                    Import-Module $Manifest -Force
                    $expectedModulePath = Join-Path (Split-Path -Parent $Manifest) 'KlipAround.psm1'
                    if ((Get-Module KlipAround).Path -ne $expectedModulePath) {
                        throw 'The endpoint did not load the expected module.'
                    }
                    if ($InputMode -ne 'NativeLinuxClipboard') {
                        & (Get-Module KlipAround) {
                            param($SharedClipboard, $Mode, $ReceiverReady, $IsSenderRunspace)
                            $script:testClipboard = $SharedClipboard
                            $script:testInputMode = $Mode
                            $script:testReceiverReady = $ReceiverReady
                            $script:testIsSender = $IsSenderRunspace
                            function script:Get-KlipAroundClipboardText {
                                if ([string]::IsNullOrWhiteSpace($script:testClipboard.Text)) {
                                    throw 'Clipboard is empty.'
                                }
                                return $script:testClipboard.Text
                            }
                            function script:Set-KlipAroundClipboardText {
                                param([string]$Text)
                                if ($script:testInputMode -like 'Drop*') {
                                    $message = ConvertFrom-KlipAroundEnvelope -Text $Text
                                    $drop = switch ($script:testInputMode) {
                                        { $_ -like 'DropFirstAck*' } { $message.MessageType -eq 'ACK_REPORT' -and $message.Payload.AckNextSeq -eq 2 -and $script:testClipboard.DropCount -eq 0 }
                                        { $_ -like 'DropFinalAck*' } { $message.MessageType -eq 'ACK_REPORT' -and $message.Payload.AckNextSeq -eq 3 -and $script:testClipboard.DropCount -eq 0 }
                                        'DropFinAck' { $message.MessageType -eq 'FIN_ACK' -and $script:testClipboard.DropCount -lt 2 }
                                    }
                                    if ($drop) {
                                        $script:testClipboard.DropCount++
                                        return
                                    }
                                }
                                $script:testClipboard.Text = $Text
                            }
                            function script:New-KlipAroundClipboardListener {
                                if (-not $script:testIsSender) { $script:testReceiverReady.Set() }
                                return $null
                            }
                        } $Clipboard $InputMode $Ready $IsSender
                    }

                    $timeout = if ($InputMode -like '*Short') { 1 } elseif ($InputMode -like 'Drop*Auth') { 15 } elseif ($InputMode -like 'Drop*') { 8 } else { 15 }
                    $authKey = if ($InputMode -eq 'Authenticated' -or $InputMode -like '*Auth') { 'matrix-shared-auth-key' } else { $null }
                    if ($IsSender) {
                        $SenderReady.Set()
                        if (-not $Ready.Wait(10000)) { throw 'Receiver did not become ready.' }
                        $sendParameters = @{
                            SessionId = $SessionId
                            BlockSize = 4096
                            WindowSize = 2
                            TimeoutSeconds = $timeout
                            BlockChecksumAlgorithm = $Algorithm
                            PrecomputeHash = $PrecomputeHash
                            PassThru = $true
                        }
                        if ($authKey) {
                            $sendParameters.AuthKey = $authKey
                        }
                        switch ($InputMode) {
                            'Parameter' {
                                Send-KlipAround -Path $Paths @sendParameters
                            }
                            { $_ -like 'Legacy*' } {
                                Send-KlipAround -Path $Paths @sendParameters
                            }
                            'PipelineStrings' {
                                ($Paths + $Paths[0]) | Send-KlipAround @sendParameters
                            }
                            'PipelinePathProperty' {
                                ($Paths + $Paths[0]) | ForEach-Object { [pscustomobject]@{ Path = $_ } } |
                                    Send-KlipAround @sendParameters
                            }
                            'PipelineFullNameProperty' {
                                ($Paths + $Paths[0]) | ForEach-Object { [pscustomobject]@{ FullName = $_ } } |
                                    Send-KlipAround @sendParameters
                            }
                            'PipelineFiles' {
                                Get-Item -LiteralPath ($Paths + $Paths[0]) | Send-KlipAround @sendParameters
                            }
                            'PipelineLiteralName' {
                                Get-Item -LiteralPath ($Paths + $Paths[0]) | Send-KlipAround @sendParameters
                            }
                            'ParameterLiteralName' {
                                Send-KlipAround -Path $Paths @sendParameters
                            }
                            'WildcardPath' {
                                Send-KlipAround -Path (Join-Path (Split-Path $Paths[0]) '*.bin') @sendParameters
                            }
                            'ForceReplace' {
                                Send-KlipAround -Path $Paths @sendParameters
                            }
                            'NativeLinuxClipboard' {
                                ($Paths + $Paths[0]) | Send-KlipAround @sendParameters
                            }
                            'Authenticated' {
                                Send-KlipAround -Path $Paths @sendParameters
                            }
                            { $_ -like 'Drop*' } {
                                Send-KlipAround -Path $Paths @sendParameters
                            }
                            default { throw "Unknown input mode: $InputMode" }
                        }
                    }
                    else {
                        if (-not $SenderReady.Wait(10000)) { throw 'Sender did not initialize.' }
                        if ($InputMode -eq 'NativeLinuxClipboard') { $Ready.Set() }
                        $receiveParameters = @{
                            DestinationPath = $Destination
                            SessionId = $SessionId
                            TimeoutSeconds = $timeout
                            Force = ($InputMode -eq 'ForceReplace')
                            PassThru = $true
                        }
                        if ($authKey) {
                            $receiveParameters.AuthKey = $authKey
                        }
                        Receive-KlipAround @receiveParameters
                    }
                }

                $receiver = [powershell]::Create()
                $senderPowerShell = [powershell]::Create()
                try {
                    $null = $receiver.AddScript($runTransfer.ToString()).AddArgument($receiverManifest).AddArgument($clipboard).AddArgument($ready).AddArgument($senderReady).AddArgument($sessionId).AddArgument($paths).AddArgument($destination).AddArgument($false).AddArgument($Algorithm).AddArgument($PrecomputeHash).AddArgument($InputMode)
                    $receiveAsync = $receiver.BeginInvoke()
                    $null = $senderPowerShell.AddScript($runTransfer.ToString()).AddArgument($senderManifest).AddArgument($clipboard).AddArgument($ready).AddArgument($senderReady).AddArgument($sessionId).AddArgument($paths).AddArgument($destination).AddArgument($true).AddArgument($Algorithm).AddArgument($PrecomputeHash).AddArgument($InputMode)
                    $sendAsync = $senderPowerShell.BeginInvoke()
                    if (-not $ready.Wait(10000)) {
                        throw 'Receiver did not initialize within 10 seconds.'
                    }

                    $sendWaitMilliseconds = if ($InputMode -eq 'NativeLinuxClipboard') { 180000 } else { 60000 }
                    if (-not $sendAsync.AsyncWaitHandle.WaitOne($sendWaitMilliseconds)) {
                        throw "Sender did not complete within $($sendWaitMilliseconds / 1000) seconds."
                    }
                    try {
                        $sendResult = @($senderPowerShell.EndInvoke($sendAsync))
                    }
                    catch {
                        throw "Sender failed: $($_.Exception.Message)`n$($senderPowerShell.Streams.Error | Out-String)"
                    }
                    if (-not $receiveAsync.AsyncWaitHandle.WaitOne(30000)) {
                        throw 'Receiver did not complete within 30 seconds.'
                    }
                    try {
                        $receiveResult = @($receiver.EndInvoke($receiveAsync))
                    }
                    catch {
                        throw "Receiver failed: $($_.Exception.Message)`n$($receiver.Streams.Error | Out-String)"
                    }

                    $sendResult.Count | Should -Be 1
                    $sendResult[0].FileCount | Should -Be $paths.Count
                    $sendResult[0].Files.Count | Should -Be $paths.Count
                    $receiveResult.Count | Should -Be $paths.Count
                    if ($InputMode -like 'Drop*') {
                        $clipboard.DropCount | Should -Be $(if ($InputMode -eq 'DropFinAck') { 2 } else { 1 })
                    }
                    for ($index = 0; $index -lt $paths.Count; $index++) {
                        $path = $paths[$index]
                        if ($InputMode -eq 'WildcardPath') {
                            @($sendResult[0].Files | Where-Object Path -eq $path).Count | Should -Be 1
                        }
                        else {
                            $sendResult[0].Files[$index].Path | Should -Be $path
                        }
                        $receivedPath = Join-Path $destination (Split-Path $path -Leaf)
                        Test-Path -LiteralPath $receivedPath -PathType Leaf | Should -BeTrue
                        (Get-FileHash -LiteralPath $receivedPath -Algorithm SHA256).Hash |
                            Should -Be (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash
                    }
                }
                finally {
                    if ($senderPowerShell.InvocationStateInfo.State -eq 'Running') { $senderPowerShell.Stop() }
                    if ($receiver.InvocationStateInfo.State -eq 'Running') { $receiver.Stop() }
                    $senderPowerShell.Dispose()
                    $receiver.Dispose()
                    $ready.Dispose()
                    $senderReady.Dispose()
                }
            }
        }

        Describe 'Mocked sender protocol' {
            It 'rejects an empty pipeline without publishing a message' {
                Mock Publish-KlipAroundMessage { throw 'Unexpected publication.' }

                { @() | Send-KlipAround -TimeoutSeconds 1 } |
                    Should -Throw '*No files resolved for transfer*'
                Should -Invoke Publish-KlipAroundMessage -Times 0 -Exactly
            }

            It 'rejects a missing piped path before starting a transfer' {
                Mock Publish-KlipAroundMessage { throw 'Unexpected publication.' }
                $validPath = Join-Path $TestDrive 'valid-pipeline-file.bin'
                $missingPath = Join-Path $TestDrive 'missing-pipeline-file.bin'
                [IO.File]::WriteAllBytes($validPath, [byte[]]@(1, 2))

                { @($validPath, $missingPath) | Send-KlipAround -TimeoutSeconds 1 } |
                    Should -Throw '*missing-pipeline-file.bin*'
                Should -Invoke Publish-KlipAroundMessage -Times 0 -Exactly
            }

            It 'stops after the configured number of unacknowledged burst retries' {
                $path = Join-Path $TestDrive 'unacknowledged.bin'
                [IO.File]::WriteAllBytes($path, [byte[]]@(1, 2))
                Mock Publish-KlipAroundMessage { param($Message) return $Message }
                Mock Wait-KlipAroundMessage {
                    if ($ExpectedMessageType -eq 'HELLO_ACK') {
                        return [pscustomobject]@{ Payload = [pscustomobject]@{ Accepted = $true } }
                    }
                    if ($ExpectedMessageType -eq 'FILE_META_ACK') {
                        return [pscustomobject]@{ Payload = [pscustomobject]@{ FileIndex = 0 } }
                    }
                    throw "Timed out waiting for message types 'ACK_REPORT'."
                }

                { Send-KlipAround -Path $path -TimeoutSeconds 1 -MaxRetries 2 } |
                    Should -Throw '*Timed out waiting for message types*'
                Should -Invoke Publish-KlipAroundMessage -Times 3 -Exactly -ParameterFilter { $Message.MessageType -eq 'DATA_BURST' }
            }

            It 'rejects ACK_REPORT values that are outside sender bounds' {
                $path = Join-Path $TestDrive 'invalid-ack.bin'
                [IO.File]::WriteAllBytes($path, [byte[]]@(1, 2))
                Mock Publish-KlipAroundMessage { param($Message) return $Message }
                Mock Wait-KlipAroundMessage {
                    if ($ExpectedMessageType -eq 'HELLO_ACK') {
                        return [pscustomobject]@{ Payload = [pscustomobject]@{ Accepted = $true } }
                    }
                    if ($ExpectedMessageType -eq 'FILE_META_ACK') {
                        return [pscustomobject]@{ Payload = [pscustomobject]@{ FileIndex = 0 } }
                    }
                    if ($ExpectedMessageType -eq 'ACK_REPORT') {
                        return [pscustomobject]@{
                            Payload = [pscustomobject]@{
                                FileIndex = 0
                                AckNextSeq = 9
                                TotalBlocks = 1
                                MissingSeqs = @()
                            }
                        }
                    }
                    throw "Unexpected wait for message type '$ExpectedMessageType'."
                }

                { Send-KlipAround -Path $path -TimeoutSeconds 1 -MaxRetries 1 } |
                    Should -Throw '*out of bounds*'
            }

            It 'rejects an ACK_REPORT with <Case> before publishing EOF or FIN' -TestCases @(
                @{ Case = 'a wrong file index'; Expected = '*Unexpected ACK_REPORT for file index*' }
                @{ Case = 'a wrong total block count'; Expected = '*total block count*does not match expected*' }
                @{ Case = 'regressing progress'; Expected = '*regressed from*' }
                @{ Case = 'a missing sequence below the watermark'; Expected = '*out-of-range missing sequences*' }
                @{ Case = 'a missing sequence beyond the file'; Expected = '*out-of-range missing sequences*' }
            ) {
                param($Case, $Expected)
                $path = Join-Path $TestDrive 'ack-invariants.bin'
                [IO.File]::WriteAllBytes($path, (New-Object byte[] 4097))
                $script:ackInvariantCase = $Case
                $script:ackInvariantCount = 0
                Mock Publish-KlipAroundMessage { param($Message) return $Message }
                Mock Wait-KlipAroundMessage {
                    if ($ExpectedMessageType -eq 'HELLO_ACK') {
                        return [pscustomobject]@{ MessageType = 'HELLO_ACK'; Payload = [pscustomobject]@{ Accepted = $true } }
                    }
                    if ($ExpectedMessageType -eq 'FILE_META_ACK') {
                        return [pscustomobject]@{ MessageType = 'FILE_META_ACK'; Payload = [pscustomobject]@{ FileIndex = 0 } }
                    }
                    if ($ExpectedMessageType -ne 'ACK_REPORT') { throw "Unexpected wait for '$ExpectedMessageType'." }
                    $script:ackInvariantCount++
                    $payload = @{ FileIndex = 0; TotalBlocks = 2; AckNextSeq = 1; MissingSeqs = @() }
                    switch ($script:ackInvariantCase) {
                        'a wrong file index' { $payload.FileIndex = 1 }
                        'a wrong total block count' { $payload.TotalBlocks = 3 }
                        'regressing progress' { if ($script:ackInvariantCount -gt 1) { $payload.AckNextSeq = 0 } }
                        'a missing sequence below the watermark' { $payload.MissingSeqs = @(0) }
                        'a missing sequence beyond the file' { $payload.MissingSeqs = @(2) }
                    }
                    return [pscustomobject]@{ MessageType = 'ACK_REPORT'; Payload = [pscustomobject]$payload }
                }

                { Send-KlipAround -Path $path -SessionId 'ack-invariants' -BlockSize 4096 -WindowSize 1 -TimeoutSeconds 1 } |
                    Should -Throw $Expected

                Should -Invoke Publish-KlipAroundMessage -Times 0 -Exactly -ParameterFilter {
                    $Message.MessageType -in @('FILE_EOF', 'FIN')
                }
            }

            It 'completes a mocked transfer with SREJ resend and reports results' {
                $path = Join-Path $TestDrive 'sender-state-machine.bin'
                $bytes = New-Object byte[] 8292
                for ($i = 0; $i -lt $bytes.Length; $i++) { $bytes[$i] = $i % 251 }
                [IO.File]::WriteAllBytes($path, $bytes)

                $script:senderPublished = [System.Collections.Generic.List[hashtable]]::new()
                $script:senderAckCount = 0
                Mock Publish-KlipAroundMessage {
                    param($Message)
                    [void]$script:senderPublished.Add($Message)
                    return $Message
                }
                Mock Wait-KlipAroundMessage {
                    if ($ExpectedMessageType -eq 'HELLO_ACK') {
                        return [pscustomobject]@{ Payload = [pscustomobject]@{ Accepted = $true } }
                    }
                    if ($ExpectedMessageType -eq 'FILE_META_ACK') {
                        return [pscustomobject]@{ Payload = [pscustomobject]@{ FileIndex = 0 } }
                    }
                    if ($ExpectedMessageType -eq 'ACK_REPORT') {
                        $script:senderAckCount++
                        switch ($script:senderAckCount) {
                            1 { return [pscustomobject]@{ Payload = [pscustomobject]@{ FileIndex = 0; AckNextSeq = 1; TotalBlocks = 3; MissingSeqs = @(1) } } }
                            2 { return [pscustomobject]@{ Payload = [pscustomobject]@{ FileIndex = 0; AckNextSeq = 2; TotalBlocks = 3; MissingSeqs = @() } } }
                            default { return [pscustomobject]@{ Payload = [pscustomobject]@{ FileIndex = 0; AckNextSeq = 3; TotalBlocks = 3; MissingSeqs = @() } } }
                        }
                    }
                    if ($ExpectedMessageType -eq 'FILE_EOF_ACK') {
                        return [pscustomobject]@{ Payload = [pscustomobject]@{ FileIndex = 0; Accepted = $true } }
                    }
                    if ($ExpectedMessageType -eq 'FIN_ACK') {
                        return [pscustomobject]@{ Payload = [pscustomobject]@{ ReceivedFiles = 1 } }
                    }
                    throw "Unexpected wait for message type '$ExpectedMessageType'."
                }

                $result = Send-KlipAround -Path $path -SessionId 'sender-sm' -BlockSize 4096 -WindowSize 2 -TimeoutSeconds 5 -PassThru

                $types = @($script:senderPublished | ForEach-Object { $_.MessageType })
                $types | Should -Be @('HELLO', 'FILE_META', 'DATA_BURST', 'DATA_BURST', 'DATA_BURST', 'FILE_EOF', 'FIN')

                $bursts = @($script:senderPublished | Where-Object { $_.MessageType -eq 'DATA_BURST' })
                $bursts[0].Payload.StartSeq | Should -Be 0
                @($bursts[0].Payload.Blocks).Count | Should -Be 2
                $bursts[1].Payload.StartSeq | Should -Be 1
                @($bursts[1].Payload.Blocks).Count | Should -Be 1
                @($bursts[1].Payload.Blocks)[0].Seq | Should -Be 1
                $bursts[2].Payload.StartSeq | Should -Be 2
                @($bursts[2].Payload.Blocks)[0].Seq | Should -Be 2

                $result.FileCount | Should -Be 1
                $result.Files[0].Blocks | Should -Be 3
                $result.Files[0].Sha256 | Should -Be (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash
            }

            It 'resends a DATA_BURST after an ACK_REPORT wait timeout and completes' {
                $path = Join-Path $TestDrive 'sender-retry.bin'
                [IO.File]::WriteAllBytes($path, [byte[]](1..100))
                $script:retryAckCalls = 0
                Mock Publish-KlipAroundMessage { param($Message) return $Message }
                Mock Wait-KlipAroundMessage {
                    if ($ExpectedMessageType -eq 'HELLO_ACK') { return [pscustomobject]@{ Payload = [pscustomobject]@{ Accepted = $true } } }
                    if ($ExpectedMessageType -eq 'FILE_META_ACK') { return [pscustomobject]@{ Payload = [pscustomobject]@{ FileIndex = 0 } } }
                    if ($ExpectedMessageType -eq 'ACK_REPORT') {
                        $script:retryAckCalls++
                        if ($script:retryAckCalls -eq 1) { throw "Timed out waiting for message types 'ACK_REPORT'." }
                        return [pscustomobject]@{ Payload = [pscustomobject]@{ FileIndex = 0; AckNextSeq = 1; TotalBlocks = 1; MissingSeqs = @() } }
                    }
                    if ($ExpectedMessageType -eq 'FILE_EOF_ACK') { return [pscustomobject]@{ Payload = [pscustomobject]@{ FileIndex = 0 } } }
                    if ($ExpectedMessageType -eq 'FIN_ACK') { return [pscustomobject]@{ Payload = [pscustomobject]@{ ReceivedFiles = 1 } } }
                    throw "Unexpected wait for message type '$ExpectedMessageType'."
                }

                { Send-KlipAround -Path $path -SessionId 'sender-retry' -TimeoutSeconds 4 -MaxRetries 2 } | Should -Not -Throw
                Should -Invoke Publish-KlipAroundMessage -Times 2 -Exactly -ParameterFilter { $Message.MessageType -eq 'DATA_BURST' }
            }

            It 'rejects a HELLO_ACK with a <SenderNonce> sender nonce in authenticated mode' -TestCases @(
                @{ SenderNonce = 'wrong' }
                @{ SenderNonce = 'missing' }
            ) {
                param($SenderNonce)
                $path = Join-Path $TestDrive 'auth-send-nonce.bin'
                [IO.File]::WriteAllBytes($path, [byte[]]@(1, 2))
                $script:senderNonceCase = $SenderNonce
                Mock Publish-KlipAroundMessage { param($Message) return $Message }
                Mock Wait-KlipAroundMessage {
                    $payload = @{ Accepted = $true; AuthReceiverNonce = 'receiver-1' }
                    if ($script:senderNonceCase -eq 'wrong') { $payload.AuthSenderNonce = 'wrong-nonce' }
                    return [pscustomobject]@{ MessageType = 'HELLO_ACK'; Payload = [pscustomobject]$payload }
                }

                { Send-KlipAround -Path $path -SessionId 'auth-send-nonce' -TimeoutSeconds 1 -AuthKey 'secret' } |
                    Should -Throw '*failed sender nonce validation*'
                Should -Invoke Publish-KlipAroundMessage -Times 0 -Exactly -ParameterFilter { $Message.MessageType -eq 'FILE_META' }
            }

            It 'rejects a HELLO_ACK that omits the receiver nonce in authenticated mode' {
                $path = Join-Path $TestDrive 'auth-send-recv-missing.bin'
                [IO.File]::WriteAllBytes($path, [byte[]]@(1, 2))
                $script:senderHelloNonce = $null
                Mock Publish-KlipAroundMessage {
                    param($Message)
                    if ($Message.MessageType -eq 'HELLO') { $script:senderHelloNonce = [string]$Message.Payload.AuthSenderNonce }
                    return $Message
                }
                Mock Wait-KlipAroundMessage {
                    return [pscustomobject]@{ MessageType = 'HELLO_ACK'; Payload = [pscustomobject]@{ Accepted = $true; AuthSenderNonce = $script:senderHelloNonce } }
                }

                { Send-KlipAround -Path $path -SessionId 'auth-send-recv-missing' -TimeoutSeconds 1 -AuthKey 'secret' } |
                    Should -Throw '*missing receiver nonce context*'
            }

            It 'rejects a receiver nonce change after session binding in authenticated mode' {
                $path = Join-Path $TestDrive 'auth-send-recv-change.bin'
                [IO.File]::WriteAllBytes($path, [byte[]]@(1, 2))
                $script:senderHelloNonce2 = $null
                Mock Publish-KlipAroundMessage {
                    param($Message)
                    if ($Message.MessageType -eq 'HELLO') { $script:senderHelloNonce2 = [string]$Message.Payload.AuthSenderNonce }
                    return $Message
                }
                Mock Wait-KlipAroundMessage {
                    if ($ExpectedMessageType -eq 'HELLO_ACK') {
                        return [pscustomobject]@{ MessageType = 'HELLO_ACK'; Payload = [pscustomobject]@{ Accepted = $true; AuthSenderNonce = $script:senderHelloNonce2; AuthReceiverNonce = 'receiver-1' } }
                    }
                    return [pscustomobject]@{ MessageType = 'FILE_META_ACK'; Payload = [pscustomobject]@{ FileIndex = 0; AuthSenderNonce = $script:senderHelloNonce2; AuthReceiverNonce = 'receiver-2' } }
                }

                { Send-KlipAround -Path $path -SessionId 'auth-send-recv-change' -TimeoutSeconds 1 -AuthKey 'secret' } |
                    Should -Throw '*failed receiver nonce validation*'
            }
        }
    }
}
