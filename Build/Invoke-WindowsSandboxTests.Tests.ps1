Describe 'Windows Sandbox suite configuration' {
    BeforeAll {
        $runner = Join-Path $PSScriptRoot 'Invoke-WindowsSandboxTests.ps1'
        $pester = Join-Path $TestDrive 'pester'
        $runtime = Join-Path $TestDrive 'runtime'
        [void](New-Item -ItemType Directory -Path $pester, $runtime)
        Set-Content -LiteralPath (Join-Path $pester 'Pester.psd1') -Value 'test'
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
        [xml]$config = Get-Content -LiteralPath $prepared.Configuration -Raw
        $config.Configuration.Networking | Should -BeExactly 'Disable'
        $config.Configuration.ClipboardRedirection | Should -BeExactly 'Disable'
        $config.Configuration.vGPU | Should -BeNullOrEmpty
        @($config.Configuration.MappedFolders.MappedFolder | Where-Object { $_.ReadOnly -eq 'false' }).Count | Should -Be 1
        @($config.Configuration.MappedFolders.MappedFolder | Where-Object { $_.ReadOnly -eq 'true' }).Count | Should -Be 1
    }

    It 'disables the GPU only when requested' {
        $prepared = & $runner -ExpectedVersion '7.7.1' -PesterDirectory $pester -RuntimeDirectory $runtime -OutputDirectory $TestDrive -PrepareOnly -DisableVGpu
        [xml]$config = Get-Content -LiteralPath $prepared.Configuration -Raw
        $config.Configuration.vGPU | Should -BeExactly 'Disable'
    }

    It 'rejects a missing portable runtime before staging' {
        { & $runner -ExpectedVersion '7.7.1' -PesterDirectory $pester -RuntimeDirectory (Join-Path $TestDrive 'missing') -OutputDirectory $TestDrive -PrepareOnly } | Should -Throw '*pwsh.exe*'
    }

    It 'requires explicit approval for native clipboard tests' {
        { & $runner -ExpectedVersion '7.7.1' -PesterDirectory $pester -RuntimeDirectory $runtime -OutputDirectory $TestDrive -NativeClipboard -PrepareOnly } | Should -Throw '*explicit operator approval*'
        { & $runner -ExpectedVersion '7.7.1' -PesterDirectory $pester -OutputDirectory $TestDrive -ApproveClipboardUse -PrepareOnly } | Should -Throw '*requires -NativeClipboard*'
    }

    It 'keeps host clipboard redirection disabled during approved native tests' {
        $prepared = & $runner -ExpectedVersion '7.7.1' -PesterDirectory $pester -RuntimeDirectory $runtime -OutputDirectory $TestDrive -PrepareOnly -NativeClipboard -ApproveClipboardUse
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
        [xml]$config = Get-Content -LiteralPath $prepared.Configuration -Raw
        $config.Configuration.ClipboardRedirection | Should -BeExactly 'Enable'
        $config.Configuration.Networking | Should -BeExactly 'Disable'
        $config.Configuration.LogonCommand.Command | Should -Match 'WindowsSandboxRdpGuest.ps1'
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
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'WindowsSandboxSuite.ps1') -Destination (Join-Path $root 'Build')
        $prepared = & (Join-Path $root 'Build\Invoke-WindowsSandboxTests.ps1') -ExpectedVersion '7.7.1' -PesterDirectory $pester -OutputDirectory $TestDrive -PrepareOnly
        $project = Join-Path $prepared.RunDirectory 'input\project'
        Test-Path -LiteralPath (Join-Path $project 'lib\net9.0\codec.dll') | Should -BeTrue
        Test-Path -LiteralPath (Join-Path $project 'lib\net9.0\unrelated.txt') | Should -BeFalse
        Test-Path -LiteralPath (Join-Path $project 'Tests\unrelated.txt') | Should -BeFalse
    }
}
