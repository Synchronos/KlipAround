Describe 'KlipAround release package' {
    BeforeAll {
        $script:projectRoot = Split-Path $PSScriptRoot -Parent
        $script:buildScript = Join-Path $PSScriptRoot 'New-KlipAroundPackage.ps1'
        $script:manifest = Test-ModuleManifest -Path (Join-Path $script:projectRoot 'KlipAround.psd1')
    }

    It 'packages the module, help, documentation, and tests without smoke artifacts' {
        $output = Join-Path $TestDrive 'package'
        $package = & $script:buildScript -OutputDirectory $output
        $package | Should -Not -BeNullOrEmpty
        $packageVersion = ([version]$script:manifest.Version).ToString()
        $prerelease = [string]$script:manifest.PrivateData.PSData.Prerelease
        $script:manifest.Version.ToString() | Should -Be '1.0.5'
        $prerelease | Should -BeExactly 'beta'
        if (-not [string]::IsNullOrWhiteSpace($prerelease)) {
            $packageVersion = "$packageVersion-$prerelease"
        }
        $package.Name | Should -Be "KlipAround.$packageVersion.nupkg"
        $archive = [IO.Compression.ZipFile]::OpenRead($package.FullName)
        try {
            $required = @('KlipAround.psd1', 'KlipAround.psm1', 'README.md', 'RELEASE-NOTES.md', 'LICENSE', 'THIRD-PARTY-NOTICES.md', 'THIRD-PARTY-NOTICES.System.Threading.Tasks.Extensions.txt', 'en-US/about_KlipAround.help.txt')
            foreach ($directory in @('Private', 'Public', 'Tests')) {
                $required += @(Get-ChildItem -LiteralPath (Join-Path $script:projectRoot $directory) -Filter '*.ps1' -File | ForEach-Object {
                    "$directory/$($_.Name)"
                })
            }
            $required += @(Get-ChildItem -LiteralPath (Join-Path $script:projectRoot 'lib') -Filter '*.dll' -File -Recurse | ForEach-Object {
                $_.FullName.Substring($script:projectRoot.Length).TrimStart([IO.Path]::DirectorySeparatorChar, [IO.Path]::AltDirectorySeparatorChar).Replace([IO.Path]::DirectorySeparatorChar, '/').Replace([IO.Path]::AltDirectorySeparatorChar, '/')
            })
            foreach ($name in $required) {
                $entry = $archive.GetEntry($name)
                $entry | Should -Not -BeNullOrEmpty
                $stream = $entry.Open()
                try {
                    $actual = (Get-FileHash -InputStream $stream -Algorithm SHA256).Hash
                }
                finally {
                    $stream.Dispose()
                }
                $actual | Should -Be (Get-FileHash -LiteralPath (Join-Path $script:projectRoot $name) -Algorithm SHA256).Hash
            }
            $notices = Get-Content -LiteralPath (Join-Path $script:projectRoot 'THIRD-PARTY-NOTICES.md') -Raw
            foreach ($dependency in @(
                    'System.Buffers',
                    'System.Memory',
                    'System.Numerics.Vectors',
                    'System.Runtime.CompilerServices.Unsafe',
                    'System.Threading.Tasks.Extensions'
                )) {
                $notices | Should -Match ([regex]::Escape($dependency))
            }
            $notices | Should -Match 'Copyright \(c\) Microsoft Corporation'
            $notices | Should -Match 'Copyright \(c\) \.NET Foundation and Contributors'
            @($archive.Entries | Where-Object FullName -Match '^smoke/').Count | Should -Be 0
            @($archive.Entries | Where-Object FullName -Match '^lib/netcoreapp3\.1/').Count | Should -Be 0

            $reader = [IO.StreamReader]::new($archive.GetEntry('KlipAround.nuspec').Open())
            try {
                [xml]$nuspec = $reader.ReadToEnd()
            }
            finally {
                $reader.Dispose()
            }
            $nuspec.package.metadata.projectUrl | Should -Be 'https://github.com/Synchronos/KlipAround'
            $nuspec.package.metadata.readme | Should -Be 'README.md'
            $nuspec.package.metadata.releaseNotes | Should -Be $script:manifest.ReleaseNotes
            $metadata = $nuspec.package.metadata
            $metadata.version | Should -Be $packageVersion
            $metadata.license.type | Should -Be 'expression'
            $metadata.license.InnerText | Should -Be 'MIT'
            $metadata.SelectSingleNode("*[local-name()='licenseUrl']") | Should -BeNullOrEmpty
            $metadata.SelectSingleNode("*[local-name()='owners']") | Should -BeNullOrEmpty
            $metadata.repository.type | Should -Be 'git'
            $metadata.repository.url | Should -Be 'https://github.com/Synchronos/KlipAround.git'
            $metadata.repository.branch | Should -Be "refs/tags/$($metadata.version)"
            $sourceCommit = & git -C $script:projectRoot rev-parse HEAD
            if ($LASTEXITCODE -ne 0) { throw 'Could not read the expected source commit.' }
            $metadata.repository.commit | Should -Be $sourceCommit
        }
        finally {
            $archive.Dispose()
        }
    }

    It 'does not overwrite an existing package' {
        $output = Join-Path $TestDrive 'existing'
        $package = & $script:buildScript -OutputDirectory $output
        $originalHash = (Get-FileHash -LiteralPath $package.FullName).Hash
        { & $script:buildScript -OutputDirectory $output } | Should -Throw '*already exists*'
        (Get-FileHash -LiteralPath $package.FullName).Hash | Should -Be $originalHash
    }
}
