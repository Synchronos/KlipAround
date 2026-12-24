Describe 'Windows Sandbox suite configuration' {
    BeforeAll {
        $runner = Join-Path $PSScriptRoot 'Invoke-WindowsSandboxTests.ps1'
        $pester = Join-Path $TestDrive 'pester'
        $fallbackPester = Join-Path $TestDrive 'fallback-pester'
        $runtime = Join-Path $TestDrive 'runtime'
        [void](New-Item -ItemType Directory -Path $pester, $fallbackPester, $runtime)
        New-ModuleManifest -Path (Join-Path $pester 'Pester.psd1') -ModuleVersion '6.2.0'
        New-ModuleManifest -Path (Join-Path $fallbackPester 'Pester.psd1') -ModuleVersion '5.7.1'
        Set-Content -LiteralPath (Join-Path $runtime 'pwsh.exe') -Value 'test'
    }

    Describe 'Windows Sandbox RDP block evidence' {
        BeforeAll {
            . (Join-Path $PSScriptRoot 'WindowsSandboxRdpCommon.ps1')
        }

        It 'rejects unknown encodings in a compressed transfer' {
            Set-Content -LiteralPath (Join-Path $TestDrive 'marker.txt') -Value @('zstd', 'unexpected')
            { Get-KlipSandboxBlockKinds -Work $TestDrive -Mode 'compressed' } | Should -Throw '*encoding mismatch*'
        }

        It 'accepts compressed transfers containing raw and zstd blocks' {
            Set-Content -LiteralPath (Join-Path $TestDrive 'marker.txt') -Value @('raw', 'zstd')
            @(Get-KlipSandboxBlockKinds -Work $TestDrive -Mode 'compressed') | Should -HaveCount 2
        }

        It 'serializes block kinds as plain strings for the host' {
            Set-Content -LiteralPath (Join-Path $TestDrive 'marker.txt') -Value 'raw'
            $report = @{ BlockKinds = @(Get-KlipSandboxBlockKinds -Work $TestDrive -Mode 'raw') } |
                ConvertTo-Json -Depth 6 | ConvertFrom-Json
            @($report.BlockKinds).Count | Should -Be 1
            $report.BlockKinds[0] | Should -BeOfType [string]
            $report.BlockKinds[0] | Should -BeExactly 'raw'
        }

        It 'retains a redirected endpoint exit code after the process exits' {
            $inputPath = Join-Path $TestDrive 'rdp-endpoint-input'
            $work = Join-Path $TestDrive 'rdp-endpoint-work'
            [void](New-Item -ItemType Directory -Path $inputPath, $work)
            "param(`$Role, `$Manifest, `$SessionId, `$Marker, `$Mode, `$Path)`nexit 7" |
                Set-Content -LiteralPath (Join-Path $inputPath 'RdpClipboardEndpoint.ps1')
            $process = Start-KlipSandboxEndpoint -InputPath $inputPath -Work $work -Role sender -Mode raw -SessionId 'test' -Path $work
            Start-Sleep -Seconds 3
            $process.WaitForExit(30000) | Should -BeTrue
            $process.ExitCode | Should -Be 7
        }

        It 'reports a guest failure while waiting for a result' {
            $failure = Join-Path $TestDrive 'guest-failed.json'
            Set-Content -LiteralPath $failure -Value '{}'
            { Wait-KlipSandboxFile -Path (Join-Path $TestDrive 'missing-result.json') -FailurePath $failure -Deadline ([DateTime]::UtcNow.AddSeconds(5)) } | Should -Throw '*guest reported a failure*'
        }

        It 'times out when the guest does not produce a result' {
            { Wait-KlipSandboxFile -Path (Join-Path $TestDrive 'missing-result.json') -Deadline ([DateTime]::UtcNow.AddSeconds(-1)) } | Should -Throw '*timed out*'
        }
    }

    It 'creates an isolated configuration without changing the default GPU' {
        $prepared = & $runner -ExpectedVersion '7.7.1' -PesterDirectory $pester -RuntimeDirectory $runtime -OutputDirectory $TestDrive -PrepareOnly
        (Split-Path $prepared.RunDirectory -Leaf) |
            Should -Match '^[0-9]{8}T[0-9]{6}Z-windows-sandbox-suite-ps7\.7\.1-[0-9a-f]{32}$'
        [xml]$config = Get-Content -LiteralPath $prepared.Configuration -Raw
        $config.Configuration.Networking | Should -BeExactly 'Disable'
        $config.Configuration.ClipboardRedirection | Should -BeExactly 'Disable'
        $config.Configuration.vGPU | Should -BeNullOrEmpty
        @($config.Configuration.MappedFolders.MappedFolder | Where-Object { $_.ReadOnly -eq 'false' }).Count | Should -Be 1
        @($config.Configuration.MappedFolders.MappedFolder | Where-Object { $_.ReadOnly -eq 'true' }).Count | Should -Be 1
        $settings = Get-Content -LiteralPath (Join-Path $prepared.RunDirectory 'input\settings.json') -Raw | ConvertFrom-Json
        $settings.PesterVersion | Should -BeExactly '6.2.0'
        $settings.CodeCoverage | Should -BeFalse
        Test-Path -LiteralPath (Join-Path $prepared.RunDirectory 'input\TestCoverage.ps1') | Should -BeFalse
    }

    It 'selects the approved Pester version at runtime matrix boundaries' {
        foreach ($case in @(
                @{ Runtime = '5.1.26100.1'; Pester = '6.2.0' },
                @{ Runtime = '7.0.13'; Pester = '5.7.1' },
                @{ Runtime = '7.3.12'; Pester = '5.7.1' },
                @{ Runtime = '7.4.22'; Pester = '6.2.0' }
            )) {
            $pesterDirectory = if ($case.Pester -eq '5.7.1') { $fallbackPester } else { $pester }
            $prepared = & $runner -ExpectedVersion $case.Runtime -PesterDirectory $pesterDirectory -RuntimeDirectory $runtime -OutputDirectory $TestDrive -PrepareOnly
            $settings = Get-Content -LiteralPath (Join-Path $prepared.RunDirectory 'input\settings.json') -Raw | ConvertFrom-Json
            $settings.PesterVersion | Should -BeExactly $case.Pester
        }
    }

    It 'rejects a Pester directory that does not match the selected version before staging' {
        $outputRoot = Join-Path $TestDrive 'mismatched-pester'
        [void](New-Item -ItemType Directory -Path $outputRoot)
        { & $runner -ExpectedVersion '7.3.12' -PesterDirectory $pester -RuntimeDirectory $runtime -OutputDirectory $outputRoot -PrepareOnly } |
            Should -Throw '*contains version 6.2.0, but version 5.7.1 was selected*'
        @(Get-ChildItem -LiteralPath $outputRoot -Force).Count | Should -Be 0
    }

    It 'requires and records a reason for a different Pester version' {
        { & $runner -ExpectedVersion '7.3.12' -PesterDirectory $pester -PesterVersion '6.2.0' -RuntimeDirectory $runtime -OutputDirectory $TestDrive -PrepareOnly } |
            Should -Throw '*requires -PesterOverrideReason*'
        $prepared = & $runner -ExpectedVersion '7.3.12' -PesterDirectory $pester -PesterVersion '6.2.0' -PesterOverrideReason 'compatibility investigation' -RuntimeDirectory $runtime -OutputDirectory $TestDrive -PrepareOnly
        $settings = Get-Content -LiteralPath (Join-Path $prepared.RunDirectory 'input\settings.json') -Raw | ConvertFrom-Json
        $manifest = Get-Content -LiteralPath (Join-Path $prepared.RunDirectory 'output\inputs.json') -Raw | ConvertFrom-Json
        $settings.PesterVersion | Should -BeExactly '6.2.0'
        $manifest.PesterOverrideReason | Should -BeExactly 'compatibility investigation'
    }

    It 'requires an explicit version and reason outside the runtime matrix' {
        { & $runner -ExpectedVersion '7.8.0' -PesterDirectory $pester -RuntimeDirectory $runtime -OutputDirectory $TestDrive -PrepareOnly } |
            Should -Throw '*outside the approved Pester matrix*'
        { & $runner -ExpectedVersion '7.8.0' -PesterDirectory $pester -PesterVersion '6.2.0' -RuntimeDirectory $runtime -OutputDirectory $TestDrive -PrepareOnly } |
            Should -Throw '*requires -PesterOverrideReason*'
        $prepared = & $runner -ExpectedVersion '7.8.0' -PesterDirectory $pester -PesterVersion '6.2.0' -PesterOverrideReason 'new runtime trial' -RuntimeDirectory $runtime -OutputDirectory $TestDrive -PrepareOnly
        $manifest = Get-Content -LiteralPath (Join-Path $prepared.RunDirectory 'output\inputs.json') -Raw | ConvertFrom-Json
        $manifest.PesterOverrideReason | Should -BeExactly 'new runtime trial'
    }

    It 'disables the GPU only when requested' {
        $prepared = & $runner -ExpectedVersion '7.7.1' -PesterDirectory $pester -RuntimeDirectory $runtime -OutputDirectory $TestDrive -PrepareOnly -DisableVGpu
        [xml]$config = Get-Content -LiteralPath $prepared.Configuration -Raw
        $config.Configuration.vGPU | Should -BeExactly 'Disable'
    }

    It 'rejects a missing portable runtime before staging' {
        { & $runner -ExpectedVersion '7.7.1' -PesterDirectory $pester -RuntimeDirectory (Join-Path $TestDrive 'missing') -OutputDirectory $TestDrive -PrepareOnly } | Should -Throw '*pwsh.exe*'
    }

    It 'rejects an unsafe version before staging' {
        $outputRoot = Join-Path $TestDrive 'unsafe-version'
        [void](New-Item -ItemType Directory -Path $outputRoot)
        { & $runner -ExpectedVersion '7.7.1/invalid' -PesterDirectory $pester -OutputDirectory $outputRoot -PrepareOnly } |
            Should -Throw '*not safe for a test run directory name*'
        @(Get-ChildItem -LiteralPath $outputRoot).Count | Should -Be 0
    }

    It 'refuses to start while another run owns the Sandbox lock' {
        $outputRoot = Join-Path $TestDrive 'locked-output'
        [void](New-Item -ItemType Directory -Path $outputRoot)
        $lockPath = Join-Path $outputRoot '.windows-sandbox.lock'
        Set-Content -LiteralPath $lockPath -Value (@{ RunDirectory = 'C:\TestResults\sandbox-00000000000000000000000000000000' } | ConvertTo-Json)
        { & $runner -ExpectedVersion '7.7.1' -PesterDirectory $pester -RuntimeDirectory $runtime -OutputDirectory $outputRoot } | Should -Throw '*run is locked*'
        Test-Path -LiteralPath $lockPath | Should -BeTrue
        @(Get-ChildItem -LiteralPath $outputRoot -Directory).Count | Should -Be 0
    }

    It 'refuses another output directory when the machine-wide lock is held' {
        $fixture = Join-Path $TestDrive 'machine-lock-runner'
        $build = Join-Path $fixture 'Build'
        $machineBase = Join-Path $fixture 'machine'
        $lockDirectory = Join-Path $machineBase 'KlipAround\WindowsSandbox'
        $outputRoot = Join-Path $fixture 'different-output'
        [void](New-Item -ItemType Directory -Path $build, $lockDirectory, $outputRoot -Force)
        Copy-Item -LiteralPath $runner -Destination (Join-Path $build 'Invoke-WindowsSandboxTests.ps1')
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'TestRunNaming.ps1') -Destination $build
        $helper = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'WindowsSandboxLock.ps1') -Raw
        $expression = '[Environment]::GetFolderPath([Environment+SpecialFolder]::CommonApplicationData)'
        if (-not $helper.Contains($expression)) { throw 'Lock helper fixture no longer matches the shared-path expression.' }
        $testBase = $machineBase.Replace("'", "''")
        $helper.Replace($expression, "'$testBase'") |
            Set-Content -LiteralPath (Join-Path $build 'WindowsSandboxLock.ps1')
        @{ RunDirectory = (Join-Path $fixture 'other-output\sandbox-11111111111111111111111111111111') } |
            ConvertTo-Json | Set-Content -LiteralPath (Join-Path $lockDirectory 'sandbox.lock')
        { & (Join-Path $build 'Invoke-WindowsSandboxTests.ps1') -ExpectedVersion '7.7.1' -PesterDirectory $pester -RuntimeDirectory $runtime -OutputDirectory $outputRoot } |
            Should -Throw '*owns the machine-wide lock*'
        @(Get-ChildItem -LiteralPath $outputRoot -Directory).Count | Should -Be 0
    }

    It 'requires explicit approval for native clipboard tests' {
        { & $runner -ExpectedVersion '7.7.1' -PesterDirectory $pester -RuntimeDirectory $runtime -OutputDirectory $TestDrive -NativeClipboard -PrepareOnly } | Should -Throw '*explicit operator approval*'
        { & $runner -ExpectedVersion '7.7.1' -PesterDirectory $pester -OutputDirectory $TestDrive -ApproveClipboardUse -PrepareOnly } | Should -Throw '*requires -NativeClipboard*'
    }

    It 'keeps host clipboard redirection disabled during approved native tests' {
        $prepared = & $runner -ExpectedVersion '7.7.1' -PesterDirectory $pester -RuntimeDirectory $runtime -OutputDirectory $TestDrive -PrepareOnly -NativeClipboard -ApproveClipboardUse
        (Split-Path $prepared.RunDirectory -Leaf) |
            Should -Match '^[0-9]{8}T[0-9]{6}Z-windows-sandbox-native-ps7\.7\.1-[0-9a-f]{32}$'
        [xml]$config = Get-Content -LiteralPath $prepared.Configuration -Raw
        $config.Configuration.ClipboardRedirection | Should -BeExactly 'Disable'
        $settings = Get-Content -LiteralPath (Join-Path $prepared.RunDirectory 'input\settings.json') -Raw | ConvertFrom-Json
        $settings.NativeClipboard | Should -BeTrue
    }

    It 'requires separate approval before enabling host clipboard redirection' {
        { & $runner -ExpectedVersion '7.7.1' -PesterDirectory $pester -OutputDirectory $TestDrive -RdpClipboard -PrepareOnly } | Should -Throw '*explicit operator approval*'
        { & $runner -ExpectedVersion '7.7.1' -PesterDirectory $pester -OutputDirectory $TestDrive -ApproveHostClipboardUse -PrepareOnly } | Should -Throw '*requires -RdpClipboard*'
    }

    It 'enables redirection only for the separately approved RDP run' {
        $prepared = & $runner -ExpectedVersion '7.7.1' -PesterDirectory $pester -RuntimeDirectory $runtime -OutputDirectory $TestDrive -PrepareOnly -RdpClipboard -ApproveHostClipboardUse
        (Split-Path $prepared.RunDirectory -Leaf) |
            Should -Match '^[0-9]{8}T[0-9]{6}Z-windows-sandbox-rdp-ps7\.7\.1-[0-9a-f]{32}$'
        [xml]$config = Get-Content -LiteralPath $prepared.Configuration -Raw
        $config.Configuration.ClipboardRedirection | Should -BeExactly 'Enable'
        $config.Configuration.Networking | Should -BeExactly 'Disable'
        $config.Configuration.LogonCommand.Command | Should -Match 'WindowsSandboxRdpGuest.ps1'
    }

    It 'stages coverage support only for suite runs when requested' {
        $prepared = & $runner -ExpectedVersion '7.7.1' -PesterDirectory $pester -RuntimeDirectory $runtime -OutputDirectory $TestDrive -PrepareOnly -CodeCoverage
        $inputPath = Join-Path $prepared.RunDirectory 'input'
        $settings = Get-Content -LiteralPath (Join-Path $inputPath 'settings.json') -Raw | ConvertFrom-Json
        $settings.CodeCoverage | Should -BeTrue
        Test-Path -LiteralPath (Join-Path $inputPath 'TestCoverage.ps1') | Should -BeTrue
        { & $runner -ExpectedVersion '7.7.1' -PesterDirectory $pester -OutputDirectory $TestDrive -PrepareOnly -CodeCoverage -RdpClipboard -ApproveHostClipboardUse } |
            Should -Throw '*Code coverage requires a suite run*'
    }

    It 'rejects combining native and redirected clipboard modes' {
        { & $runner -ExpectedVersion '7.7.1' -PesterDirectory $pester -OutputDirectory $TestDrive -NativeClipboard -RdpClipboard -PrepareOnly } | Should -Throw '*separate Sandbox runs*'
    }

    It 'stages only required project files rather than unrelated directory contents' {
        $root = Join-Path $TestDrive 'isolated-project'
        foreach ($directory in @('Build', 'Private', 'Public', 'Tests', 'en-US', 'lib\net9.0')) {
            [void](New-Item -ItemType Directory -Path (Join-Path $root $directory) -Force)
        }
        foreach ($file in @('KlipAround.psd1', 'KlipAround.psm1', 'LICENSE', 'THIRD-PARTY-NOTICES.md', 'THIRD-PARTY-NOTICES.System.Threading.Tasks.Extensions.txt', 'Tests\KlipAround.Tests.ps1', 'en-US\about_KlipAround.help.txt', 'lib\net9.0\codec.dll', 'lib\net9.0\unrelated.txt', 'Tests\unrelated.txt')) {
            Set-Content -LiteralPath (Join-Path $root $file) -Value 'test'
        }
        Copy-Item -LiteralPath $runner -Destination (Join-Path $root 'Build')
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'TestRunNaming.ps1') -Destination (Join-Path $root 'Build')
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'WindowsSandboxLock.ps1') -Destination (Join-Path $root 'Build')
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'WindowsSandboxSuite.ps1') -Destination (Join-Path $root 'Build')
        $prepared = & (Join-Path $root 'Build\Invoke-WindowsSandboxTests.ps1') -ExpectedVersion '7.7.1' -PesterDirectory $pester -OutputDirectory $TestDrive -PrepareOnly
        $project = Join-Path $prepared.RunDirectory 'input\project'
        Test-Path -LiteralPath (Join-Path $project 'lib\net9.0\codec.dll') | Should -BeTrue
        Test-Path -LiteralPath (Join-Path $project 'lib\net9.0\unrelated.txt') | Should -BeFalse
        Test-Path -LiteralPath (Join-Path $project 'Tests\unrelated.txt') | Should -BeFalse
        $defaultRun = & (Join-Path $root 'Build\Invoke-WindowsSandboxTests.ps1') -ExpectedVersion '7.7.1' -PesterDirectory $pester -PrepareOnly
        (Split-Path -Parent $defaultRun.RunDirectory) | Should -BeExactly (Join-Path $root 'TestResults')
        Test-Path -LiteralPath (Join-Path $defaultRun.RunDirectory 'output') -PathType Container | Should -BeTrue
    }
}

Describe 'Windows Sandbox machine-wide lock' {
    BeforeAll {
        $lockHelper = Join-Path $PSScriptRoot 'WindowsSandboxLock.ps1'
        . $lockHelper
    }

    BeforeEach {
        $lockDirectory = Join-Path $TestDrive ([guid]::NewGuid().ToString('N'))
        [void](New-Item -ItemType Directory -Path $lockDirectory)
        $lockPath = Join-Path $lockDirectory 'sandbox.lock'
        $firstRun = Join-Path $TestDrive 'first\sandbox-11111111111111111111111111111111'
        $secondRun = Join-Path $TestDrive 'second\sandbox-22222222222222222222222222222222'
    }

    It 'allows only one concurrent run across different output directories' {
        $jobs = @(
            Start-Job -ScriptBlock {
                param($helper, $path, $run)
                . $helper
                try {
                    New-KlipSandboxRunLock -LockPath $path -LockInfo @{ RunDirectory = $run }
                    'acquired'
                }
                catch {
                    if ($_.Exception.Message -notlike '*owns the machine-wide lock*') { throw }
                    'blocked'
                }
            } -ArgumentList $lockHelper, $lockPath, $firstRun
            Start-Job -ScriptBlock {
                param($helper, $path, $run)
                . $helper
                try {
                    New-KlipSandboxRunLock -LockPath $path -LockInfo @{ RunDirectory = $run }
                    'acquired'
                }
                catch {
                    if ($_.Exception.Message -notlike '*owns the machine-wide lock*') { throw }
                    'blocked'
                }
            } -ArgumentList $lockHelper, $lockPath, $secondRun
        )
        try {
            $results = @($jobs | Wait-Job | Receive-Job -ErrorAction Stop)
            @($results | Where-Object { $_ -eq 'acquired' }).Count | Should -Be 1
            @($results | Where-Object { $_ -eq 'blocked' }).Count | Should -Be 1
            @($firstRun, $secondRun) | Should -Contain (Get-KlipSandboxRunLock -LockPath $lockPath).RunDirectory
        }
        finally {
            $jobs | Remove-Job -Force
        }
    }

    It 'does not release another run lock and retains a stale lock until cleanup' {
        New-KlipSandboxRunLock -LockPath $lockPath -LockInfo @{ RunDirectory = $firstRun }
        { Remove-KlipSandboxRunLock -LockPath $lockPath -RunDirectory $secondRun } | Should -Throw '*different or invalid run*'
        { New-KlipSandboxRunLock -LockPath $lockPath -LockInfo @{ RunDirectory = $secondRun } } | Should -Throw '*owns the machine-wide lock*'
        Remove-KlipSandboxRunLock -LockPath $lockPath -RunDirectory $firstRun
        New-KlipSandboxRunLock -LockPath $lockPath -LockInfo @{ RunDirectory = $secondRun }
        (Get-KlipSandboxRunLock -LockPath $lockPath).RunDirectory | Should -BeExactly $secondRun
    }

    It 'fails closed when the shared lock directory is not provisioned' {
        { New-KlipSandboxRunLock -LockPath (Join-Path $lockDirectory 'missing\sandbox.lock') -LockInfo @{ RunDirectory = $firstRun } } |
            Should -Throw '*not provisioned*'
        Test-Path -LiteralPath (Join-Path $lockDirectory 'missing') | Should -BeFalse
    }
}

Describe 'Windows Sandbox suite result reporting' {
    BeforeAll {
        $suite = Join-Path $PSScriptRoot 'WindowsSandboxSuite.ps1'
        $shell = (Get-Process -Id $PID).Path
        $realPesterPath = (Get-Module Pester).ModuleBase
        $realPesterVersion = (Get-Module Pester).Version.ToString()
    }

    BeforeEach {
        $profilePath = Join-Path $TestDrive ([guid]::NewGuid().ToString('N'))
        $inputPath = Join-Path $profilePath 'Desktop\KlipAroundInput'
        $outputPath = Join-Path $profilePath 'Desktop\KlipAroundOutput'
        $pesterPath = Join-Path $inputPath 'Pester'
        $projectPath = Join-Path $inputPath 'project'
        [void](New-Item -ItemType Directory -Path $pesterPath, $projectPath, $outputPath -Force)
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'TestCoverage.ps1') -Destination $inputPath
        New-ModuleManifest -Path (Join-Path $pesterPath 'Pester.psd1') -RootModule 'Pester.psm1' -ModuleVersion '5.7.1'
        @'
function New-PesterConfiguration {
    @{ Run = @{ Path = ''; PassThru = $false; Exit = $false; Throw = $false }; TestResult = @{} }
}
function Invoke-Pester {
    param($Configuration)
    if (-not $Configuration.TestResult.Enabled -or $Configuration.TestResult.OutputFormat -ne 'NUnit3') {
        throw 'Test result reporting was not configured.'
    }
    if (-not $env:KLIP_TEST_OMIT_REPORT) {
        '<test-run />' | Set-Content -LiteralPath $Configuration.TestResult.OutputPath
    }
    @{ Result = 'Passed'; PassedCount = 2; FailedCount = 0; SkippedCount = 1 }
}
Export-ModuleMember -Function New-PesterConfiguration, Invoke-Pester
'@ | Set-Content -LiteralPath (Join-Path $pesterPath 'Pester.psm1')
        New-ModuleManifest -Path (Join-Path $projectPath 'KlipAround.psd1') -ModuleVersion '1.0.0'
        @{
            ExpectedVersion = $PSVersionTable.PSVersion.ToString()
            PesterVersion = '5.7.1'
            NativeClipboard = $true
        } | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $inputPath 'settings.json')
    }

    It 'preserves counts and reports a safe native failure' {
        "throw 'Native raw sender endpoint failed with exit code 1.'" |
            Set-Content -LiteralPath (Join-Path $inputPath 'WindowsSandboxNative.ps1')
        $originalProfile = $env:USERPROFILE
        try {
            $env:USERPROFILE = $profilePath
            $process = Start-Process -FilePath $shell -ArgumentList @('-NoProfile', '-File', "`"$suite`"", '-RunSuite') -Wait -PassThru `
                -RedirectStandardOutput (Join-Path $TestDrive 'suite.out') -RedirectStandardError (Join-Path $TestDrive 'suite.err')
        }
        finally {
            $env:USERPROFILE = $originalProfile
        }
        $process.ExitCode | Should -Be 1
        $result = Get-Content -LiteralPath (Join-Path $outputPath 'result.json') -Raw | ConvertFrom-Json
        $result.Status | Should -BeExactly 'Failed'
        $result.Phase | Should -BeExactly 'native'
        $result.Passed | Should -Be 2
        $result.Failed | Should -Be 0
        $result.Skipped | Should -Be 1
        $result.NativeError | Should -BeExactly 'Native raw sender endpoint failed with exit code 1.'
        Test-Path -LiteralPath (Join-Path $outputPath 'test-results.xml') | Should -BeTrue
    }

    It 'does not copy arbitrary exception messages into the result' {
        "throw 'sensitive diagnostic text'" |
            Set-Content -LiteralPath (Join-Path $inputPath 'WindowsSandboxNative.ps1')
        $originalProfile = $env:USERPROFILE
        try {
            $env:USERPROFILE = $profilePath
            $process = Start-Process -FilePath $shell -ArgumentList @('-NoProfile', '-File', "`"$suite`"", '-RunSuite') -Wait -PassThru `
                -RedirectStandardOutput (Join-Path $TestDrive 'suite.out') -RedirectStandardError (Join-Path $TestDrive 'suite.err')
        }
        finally {
            $env:USERPROFILE = $originalProfile
        }
        $process.ExitCode | Should -Be 1
        $content = Get-Content -LiteralPath (Join-Path $outputPath 'result.json') -Raw
        $result = $content | ConvertFrom-Json
        $result.Phase | Should -BeExactly 'native'
        $result.Passed | Should -Be 2
        $result.ErrorType | Should -Not -BeNullOrEmpty
        $content | Should -Not -Match 'sensitive diagnostic text'
    }

    It 'fails if Pester does not produce a report' {
        $originalProfile = $env:USERPROFILE
        $originalOmit = $env:KLIP_TEST_OMIT_REPORT
        try {
            $env:USERPROFILE = $profilePath
            $env:KLIP_TEST_OMIT_REPORT = '1'
            $process = Start-Process -FilePath $shell -ArgumentList @('-NoProfile', '-File', "`"$suite`"", '-RunSuite') -Wait -PassThru `
                -RedirectStandardOutput (Join-Path $TestDrive 'suite.out') -RedirectStandardError (Join-Path $TestDrive 'suite.err')
        }
        finally {
            $env:USERPROFILE = $originalProfile
            $env:KLIP_TEST_OMIT_REPORT = $originalOmit
        }
        $process.ExitCode | Should -Be 1
        $result = Get-Content -LiteralPath (Join-Path $outputPath 'result.json') -Raw | ConvertFrom-Json
        $result.Status | Should -BeExactly 'Failed'
        $result.Phase | Should -BeExactly 'report'
    }

    It 'writes individual passed, failed, and skipped results with real Pester' {
        Copy-Item -Path (Join-Path $realPesterPath '*') -Destination $pesterPath -Recurse -Force
        $settings = Get-Content -LiteralPath (Join-Path $inputPath 'settings.json') -Raw | ConvertFrom-Json
        $settings.PesterVersion = $realPesterVersion
        $settings.NativeClipboard = $false
        $settings | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $inputPath 'settings.json')
        $testsPath = Join-Path $projectPath 'Tests'
        [void](New-Item -ItemType Directory -Path $testsPath)
        @'
Describe 'Report fixture' {
    It 'passes' { 1 | Should -Be 1 }
    It 'fails' { 1 | Should -Be 2 }
    It 'is skipped' -Skip { throw 'not executed' }
}
'@ | Set-Content -LiteralPath (Join-Path $testsPath 'KlipAround.Tests.ps1')
        $originalProfile = $env:USERPROFILE
        try {
            $env:USERPROFILE = $profilePath
            $process = Start-Process -FilePath $shell -ArgumentList @('-NoProfile', '-File', "`"$suite`"", '-RunSuite') -Wait -PassThru `
                -RedirectStandardOutput (Join-Path $TestDrive 'suite.out') -RedirectStandardError (Join-Path $TestDrive 'suite.err')
        }
        finally {
            $env:USERPROFILE = $originalProfile
        }
        $process.ExitCode | Should -Be 1
        [xml]$report = Get-Content -LiteralPath (Join-Path $outputPath 'test-results.xml') -Raw
        @($report.SelectNodes('//test-case[@result="Passed"]')).Count | Should -Be 1
        @($report.SelectNodes('//test-case[@result="Failed"]')).Count | Should -Be 1
        @($report.SelectNodes('//test-case[@result="Skipped"]')).Count | Should -Be 1
    }

    It 'retains requested coverage reports when a real Pester test fails' {
        Copy-Item -Path (Join-Path $realPesterPath '*') -Destination $pesterPath -Recurse -Force
        $settings = Get-Content -LiteralPath (Join-Path $inputPath 'settings.json') -Raw | ConvertFrom-Json
        $settings.PesterVersion = $realPesterVersion
        $settings.NativeClipboard = $false
        $settings | Add-Member -NotePropertyName CodeCoverage -NotePropertyValue $true
        $settings | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $inputPath 'settings.json')
        New-ModuleManifest -Path (Join-Path $projectPath 'KlipAround.psd1') -RootModule 'KlipAround.psm1' -ModuleVersion '1.0.0'
        foreach ($directory in @('Private', 'Public')) {
            $source = Join-Path $projectPath $directory
            [void](New-Item -ItemType Directory -Path $source)
            'function Get-UnusedFixture { return 0 }' | Set-Content -LiteralPath (Join-Path $source 'Fixture.ps1')
        }
        @'
function Get-FixtureValue {
    if ($true) { return 1 }
    return 2
}
Export-ModuleMember -Function Get-FixtureValue
'@ | Set-Content -LiteralPath (Join-Path $projectPath 'KlipAround.psm1')
        $testsPath = Join-Path $projectPath 'Tests'
        [void](New-Item -ItemType Directory -Path $testsPath)
        @'
BeforeAll { Import-Module (Join-Path $PSScriptRoot '..\KlipAround.psd1') -Force }
Describe 'Coverage fixture' {
    It 'executes source' { Get-FixtureValue | Should -Be 1 }
    It 'fails' { 1 | Should -Be 2 }
}
'@ | Set-Content -LiteralPath (Join-Path $testsPath 'KlipAround.Tests.ps1')
        $originalProfile = $env:USERPROFILE
        try {
            $env:USERPROFILE = $profilePath
            $process = Start-Process -FilePath $shell -ArgumentList @('-NoProfile', '-File', "`"$suite`"", '-RunSuite') -Wait -PassThru `
                -RedirectStandardOutput (Join-Path $TestDrive 'suite.out') -RedirectStandardError (Join-Path $TestDrive 'suite.err')
        }
        finally {
            $env:USERPROFILE = $originalProfile
        }
        $process.ExitCode | Should -Be 1
        if (-not (Test-Path -LiteralPath (Join-Path $outputPath 'test-results.xml'))) {
            throw "Pester did not write the fixture report: $(Get-Content -LiteralPath (Join-Path $TestDrive 'suite.err') -Raw)"
        }
        $result = Get-Content -LiteralPath (Join-Path $outputPath 'result.json') -Raw | ConvertFrom-Json
        $result.Status | Should -BeExactly 'Failed'
        $result.Phase | Should -BeExactly 'tests'
        [xml]$coverage = Get-Content -LiteralPath (Join-Path $outputPath 'coverage.xml') -Raw
        $coverage.DocumentElement.LocalName | Should -BeExactly 'report'
        Test-Path -LiteralPath (Join-Path $outputPath 'missed-commands.csv') | Should -BeTrue
        @(Import-Csv -LiteralPath (Join-Path $outputPath 'missed-commands.csv')).Count | Should -BeGreaterThan 0
        Test-Path -LiteralPath (Join-Path $outputPath 'test-results.xml') | Should -BeTrue
    }

    It 'fails and retains individual results when all cases are skipped' {
        Copy-Item -Path (Join-Path $realPesterPath '*') -Destination $pesterPath -Recurse -Force
        $settings = Get-Content -LiteralPath (Join-Path $inputPath 'settings.json') -Raw | ConvertFrom-Json
        $settings.PesterVersion = $realPesterVersion
        $settings.NativeClipboard = $false
        $settings | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $inputPath 'settings.json')
        $testsPath = Join-Path $projectPath 'Tests'
        [void](New-Item -ItemType Directory -Path $testsPath)
        "Describe 'Skipped fixture' { It 'is skipped' -Skip { throw 'not executed' } }" |
            Set-Content -LiteralPath (Join-Path $testsPath 'KlipAround.Tests.ps1')
        $originalProfile = $env:USERPROFILE
        try {
            $env:USERPROFILE = $profilePath
            $process = Start-Process -FilePath $shell -ArgumentList @('-NoProfile', '-File', "`"$suite`"", '-RunSuite') -Wait -PassThru `
                -RedirectStandardOutput (Join-Path $TestDrive 'suite.out') -RedirectStandardError (Join-Path $TestDrive 'suite.err')
        }
        finally {
            $env:USERPROFILE = $originalProfile
        }
        $process.ExitCode | Should -Be 1
        $result = Get-Content -LiteralPath (Join-Path $outputPath 'result.json') -Raw | ConvertFrom-Json
        $result.Status | Should -BeExactly 'Failed'
        $result.Passed | Should -Be 0
        [xml]$report = Get-Content -LiteralPath (Join-Path $outputPath 'test-results.xml') -Raw
        @($report.SelectNodes('//test-case[@result="Skipped"]')).Count | Should -Be 1
    }
}

Describe 'Windows Sandbox native endpoint status' {
    It 'runs both raw and compressed endpoint phases' {
        $inputPath = Join-Path $TestDrive 'native-both'
        [void](New-Item -ItemType Directory -Path $inputPath)
        @'
param($Role, $Manifest, $SessionId, $Marker, $Mode, $Path)
if ($Role -eq 'sender') {
    $kind = if ($Mode -eq 'raw') { 'raw' } else { 'zstd' }
    Set-Content -LiteralPath $Marker -Value $kind
}
else {
    Start-Sleep -Seconds 5
    [IO.File]::WriteAllBytes((Join-Path $Path 'source.bin'), [Text.Encoding]::ASCII.GetBytes(('synthetic-data-' * 1500)))
}
'@ | Set-Content -LiteralPath (Join-Path $inputPath 'RdpClipboardEndpoint.ps1')
        $originalTemp = $env:TEMP
        try {
            $env:TEMP = $TestDrive
            $results = @(& (Join-Path $PSScriptRoot 'WindowsSandboxNative.ps1') -InputPath $inputPath)
        }
        finally {
            $env:TEMP = $originalTemp
        }
        $results.Count | Should -Be 2
        $results[0].Mode | Should -BeExactly 'raw'
        $results[1].Mode | Should -BeExactly 'compressed'
        @($results | Where-Object Status -ne 'Passed').Count | Should -Be 0
    }

    It 'reports the exit code when the receiver exits before the sender' {
        $inputPath = Join-Path $TestDrive 'native-input'
        [void](New-Item -ItemType Directory -Path $inputPath)
        @'
param($Role, $Manifest, $SessionId, $Marker, $Mode, $Path)
if ($Role -eq 'receiver') {
    Start-Sleep -Seconds 6
    exit 7
}
Start-Sleep -Seconds 5
exit 0
'@ | Set-Content -LiteralPath (Join-Path $inputPath 'RdpClipboardEndpoint.ps1')
        $originalTemp = $env:TEMP
        try {
            $env:TEMP = $TestDrive
            { & (Join-Path $PSScriptRoot 'WindowsSandboxNative.ps1') -InputPath $inputPath } |
                Should -Throw '*Native raw receiver endpoint failed with exit code 7.*'
        }
        finally {
            $env:TEMP = $originalTemp
        }
    }
}

Describe 'Windows Sandbox cleanup runner' {
    BeforeAll {
        $fixture = Join-Path $TestDrive 'cleanup-fixture'
        [void](New-Item -ItemType Directory -Path $fixture)
        $cleanupRunner = Join-Path $fixture 'Invoke-WindowsSandboxCleanup.ps1'
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'Invoke-WindowsSandboxCleanup.ps1') -Destination $cleanupRunner
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'TestRunNaming.ps1') -Destination $fixture
        $source = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'WindowsSandboxLock.ps1') -Raw
        $expression = '[Environment]::GetFolderPath([Environment+SpecialFolder]::CommonApplicationData)'
        if (-not $source.Contains($expression)) { throw 'Lock helper fixture no longer matches the shared-path expression.' }
        $testBase = $TestDrive.Replace("'", "''")
        $source.Replace($expression, "'$testBase'") |
            Set-Content -LiteralPath (Join-Path $fixture 'WindowsSandboxLock.ps1')
        $machineLockDirectory = Join-Path $TestDrive 'KlipAround\WindowsSandbox'
        [void](New-Item -ItemType Directory -Path $machineLockDirectory -Force)
        $machineLockPath = Join-Path $machineLockDirectory 'sandbox.lock'
    }

    BeforeEach {
        Mock Get-CimInstance {}
        Mock Get-Process {}
        if (Test-Path -LiteralPath $machineLockPath) {
            Remove-Item -LiteralPath $machineLockPath -Force
        }
        $resultsRoot = Join-Path $TestDrive ([guid]::NewGuid().ToString('N'))
        [void](New-Item -ItemType Directory -Path $resultsRoot)
        $runPath = Join-Path $resultsRoot ('sandbox-' + [guid]::NewGuid().ToString('N'))
        $outputPath = Join-Path $runPath 'output'
        [void](New-Item -ItemType Directory -Path (Join-Path $runPath 'input'), $outputPath -Force)
        Set-Content -LiteralPath (Join-Path $runPath 'input\staged.txt') -Value 'staged'
        Set-Content -LiteralPath (Join-Path $runPath 'sandbox.wsb') -Value 'configuration'
        Set-Content -LiteralPath (Join-Path $outputPath 'result.json') -Value '{"Status":"Passed"}'
    }

    It 'rejects cleanup without a completed test result' {
        Remove-Item -LiteralPath (Join-Path $outputPath 'result.json')
        { & $cleanupRunner -RunDirectory $runPath -ResultsDirectory $resultsRoot } | Should -Throw '*No completed suite or RDP result*'
        Test-Path -LiteralPath (Join-Path $runPath 'input\staged.txt') | Should -BeTrue
    }

    It 'preserves reports and releases the matching lock after cleanup' {
        $lockPath = Join-Path $resultsRoot '.windows-sandbox.lock'
        @{ RunDirectory = $runPath } | ConvertTo-Json | Set-Content -LiteralPath $lockPath

        $result = & $cleanupRunner -RunDirectory $outputPath -ResultsDirectory $resultsRoot

        $result.Status | Should -BeExactly 'Cleaned'
        $result.LockReleased | Should -BeTrue
        Test-Path -LiteralPath (Join-Path $runPath 'input') | Should -BeFalse
        Test-Path -LiteralPath (Join-Path $runPath 'sandbox.wsb') | Should -BeFalse
        Test-Path -LiteralPath (Join-Path $outputPath 'result.json') | Should -BeTrue
        Test-Path -LiteralPath $lockPath | Should -BeFalse
    }

    It 'releases the matching machine-wide lock and preserves reports' {
        @{ RunDirectory = $runPath } | ConvertTo-Json | Set-Content -LiteralPath $machineLockPath
        @{ MachineLock = $true } | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $runPath 'input\settings.json')
        $result = & $cleanupRunner -RunDirectory $runPath -ResultsDirectory $resultsRoot
        $result.LockReleased | Should -BeTrue
        Test-Path -LiteralPath $machineLockPath | Should -BeFalse
        Test-Path -LiteralPath (Join-Path $outputPath 'result.json') | Should -BeTrue
    }

    It 'cleans a current-format run while preserving its report' {
        $currentPath = Join-Path $resultsRoot '20261224T052109Z-windows-sandbox-suite-ps7.7.1-0123456789abcdef0123456789abcdef'
        Move-Item -LiteralPath $runPath -Destination $currentPath
        $result = & $cleanupRunner -RunDirectory $currentPath -ResultsDirectory $resultsRoot
        $result.Status | Should -BeExactly 'Cleaned'
        Test-Path -LiteralPath (Join-Path $currentPath 'output\result.json') | Should -BeTrue
    }

    It 'rejects a malformed current-format run directory' {
        $invalidPath = Join-Path $resultsRoot '20261224T052109Z-windows-sandbox-suite-psbad-0123456789abcdef0123456789abcdef'
        Move-Item -LiteralPath $runPath -Destination $invalidPath
        { & $cleanupRunner -RunDirectory $invalidPath -ResultsDirectory $resultsRoot } |
            Should -Throw '*recognized Sandbox run*'
        Test-Path -LiteralPath (Join-Path $invalidPath 'input\staged.txt') | Should -BeTrue
    }
    It 'refuses a missing machine-wide lock for a run that requires one' {
        @{ MachineLock = $true } | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $runPath 'input\settings.json')
        { & $cleanupRunner -RunDirectory $runPath -ResultsDirectory $resultsRoot } | Should -Throw '*machine-wide lock for this run is missing*'
        Test-Path -LiteralPath (Join-Path $runPath 'input\staged.txt') | Should -BeTrue
    }

    It 'does not clean a run while another output directory owns the machine lock' {
        @{ RunDirectory = (Join-Path $TestDrive 'other\sandbox-11111111111111111111111111111111') } |
            ConvertTo-Json | Set-Content -LiteralPath $machineLockPath
        { & $cleanupRunner -RunDirectory $runPath -ResultsDirectory $resultsRoot } | Should -Throw '*different or invalid run*'
        Test-Path -LiteralPath $machineLockPath | Should -BeTrue
        Test-Path -LiteralPath (Join-Path $runPath 'input\staged.txt') | Should -BeTrue
    }

    It 'does not clean a run when the machine-wide lock is invalid' {
        Set-Content -LiteralPath $machineLockPath -Value '{}'
        { & $cleanupRunner -RunDirectory $runPath -ResultsDirectory $resultsRoot } | Should -Throw '*no run directory*'
        Test-Path -LiteralPath $machineLockPath | Should -BeTrue
        Test-Path -LiteralPath (Join-Path $runPath 'input\staged.txt') | Should -BeTrue
    }

    It 'does not remove a lock owned by a different run' {
        $lockPath = Join-Path $resultsRoot '.windows-sandbox.lock'
        @{ RunDirectory = (Join-Path $resultsRoot 'sandbox-11111111111111111111111111111111') } |
            ConvertTo-Json | Set-Content -LiteralPath $lockPath

        { & $cleanupRunner -RunDirectory $runPath -ResultsDirectory $resultsRoot } | Should -Throw '*different or invalid run*'
        Test-Path -LiteralPath (Join-Path $runPath 'input\staged.txt') | Should -BeTrue
        Test-Path -LiteralPath $lockPath | Should -BeTrue
    }

    It 'leaves files and lock intact when cleanup is previewed' {
        $lockPath = Join-Path $resultsRoot '.windows-sandbox.lock'
        @{ RunDirectory = $runPath } | ConvertTo-Json | Set-Content -LiteralPath $lockPath

        $result = & $cleanupRunner -RunDirectory $runPath -ResultsDirectory $resultsRoot -WhatIf

        $result.Status | Should -BeExactly 'NotPerformed'
        Test-Path -LiteralPath (Join-Path $runPath 'input\staged.txt') | Should -BeTrue
        Test-Path -LiteralPath $lockPath | Should -BeTrue
    }

    It 'refuses cleanup when an unrelated Sandbox session is active' {
        Mock Get-CimInstance {
            [pscustomobject]@{ Name = 'WindowsSandboxRemoteSession.exe'; CommandLine = 'another-run.wsb'; ProcessId = 123 }
        }

        { & $cleanupRunner -RunDirectory $runPath -ResultsDirectory $resultsRoot } | Should -Throw '*different Windows Sandbox*'
        Test-Path -LiteralPath (Join-Path $runPath 'input\staged.txt') | Should -BeTrue
    }
}
