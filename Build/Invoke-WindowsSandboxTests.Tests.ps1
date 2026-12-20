Describe 'Windows Sandbox suite configuration' {
    BeforeAll {
        $runner = Join-Path $PSScriptRoot 'Invoke-WindowsSandboxTests.ps1'
        $pester = Join-Path $TestDrive 'pester'
        $runtime = Join-Path $TestDrive 'runtime'
        [void](New-Item -ItemType Directory -Path $pester, $runtime)
        Set-Content -LiteralPath (Join-Path $pester 'Pester.psd1') -Value 'test'
        Set-Content -LiteralPath (Join-Path $runtime 'pwsh.exe') -Value 'test'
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
}
