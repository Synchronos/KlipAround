Describe 'KlipAround coverage runner' {
    BeforeAll {
        $runner = Join-Path $PSScriptRoot 'Invoke-KlipAroundTests.ps1'
        $runnerVersionArgs = @{}
        if ((Get-Module Pester).Version -eq [version]'5.7.1') {
            $runnerVersionArgs.PesterVersion = '5.7.1'
        }
    }

    BeforeEach {
        $output = Join-Path $TestDrive ([guid]::NewGuid().ToString('N'))
        $runnerState = @{ Configuration = $null; ExitCode = 0; Result = [pscustomobject]@{
            Result = 'Passed'
            PassedCount = 1
            FailedCount = 0
            CodeCoverage = [pscustomobject]@{
                CommandsAnalyzedCount = 2
                CommandsMissed = @(
                    [pscustomobject]@{
                        File = 'source.ps1'; Function = 'Test-Example'
                        Line = 12; EndLine = 13; StartColumn = 1; EndColumn = 5
                        Command = 'throw "example"'
                    }
                )
            }
        } }
        $runnerState.SkipCoverageReport = $false
        Mock Invoke-Pester -MockWith ({
            param($Configuration)
            $runnerState.Configuration = $Configuration
            $runnerState.LegacyRequirement = [Environment]::GetEnvironmentVariable('KLIPAROUND_REQUIRE_LEGACY_PACKAGE', 'Process')
            $global:LASTEXITCODE = $runnerState.ExitCode
            if ($Configuration.CodeCoverage.Enabled.Value -and -not $runnerState.SkipCoverageReport) {
                '<report />' | Set-Content -LiteralPath $Configuration.CodeCoverage.OutputPath.Value
            }
            return $runnerState.Result
        }.GetNewClosure())
    }

    It 'forwards filters, measures module source, and exports missed command locations' {
        $result = & $runner @runnerVersionArgs -OutputDirectory $output -CodeCoverage -TagFilter 'Slow' -ExcludeTagFilter 'TransferMatrix' -FullNameFilter '*nonce*'

        $result.Result | Should -Be 'Passed'
        $config = $runnerState.Configuration
        $config.Filter.Tag.Value | Should -Be @('Slow')
        $config.Filter.ExcludeTag.Value | Should -Be @('TransferMatrix')
        $config.Filter.FullName.Value | Should -Be @('*nonce*')
        $config.CodeCoverage.Enabled.Value | Should -BeTrue
        $config.CodeCoverage.OutputPath.Value | Should -Be (Join-Path $output 'coverage.xml')
        $config.CodeCoverage.Path.Value.Count | Should -Be 3
        $config.Run.Path.Value | Should -Be @(Join-Path (Split-Path $PSScriptRoot -Parent) 'Tests\KlipAround.Tests.ps1')
        if ($runnerVersionArgs.Count -eq 0) {
            $config.Run.RepoRoot.Value | Should -Be (Split-Path $PSScriptRoot -Parent)
            $config.Run.Parallel.Value | Should -BeFalse
            $config.CodeCoverage.ReportRoot.Value | Should -Be (Split-Path $PSScriptRoot -Parent)
        }
        $missed = @(Import-Csv -LiteralPath (Join-Path $output 'missed-commands.csv'))
        $missed.Count | Should -Be 1
        $missed[0].Line | Should -Be '12'
        $missed[0].Command | Should -Be 'throw "example"'
    }

    It 'does not collect coverage unless requested' {
        $runnerState.Result.CodeCoverage = $null
        $null = & $runner @runnerVersionArgs -OutputDirectory $output
        $runnerState.Configuration.CodeCoverage.Enabled.Value | Should -BeFalse
        Test-Path -LiteralPath (Join-Path $output 'coverage.xml') | Should -BeFalse
        Test-Path -LiteralPath (Join-Path $output 'missed-commands.csv') | Should -BeFalse
    }

    It 'reports discovery failures even when no individual test failed' {
        $runnerState.Result.Result = 'Failed'
        { & $runner @runnerVersionArgs -OutputDirectory $output -CodeCoverage } | Should -Throw '*Pester failed*'
        Test-Path -LiteralPath (Join-Path $output 'missed-commands.csv') | Should -BeTrue
    }

    It 'rejects a selection with no runnable tests' {
        $runnerState.Result.PassedCount = 0
        { & $runner @runnerVersionArgs -OutputDirectory $output -FullNameFilter '*no-such-test*' } |
            Should -Throw '*No tests ran*'
    }

    It 'does not ignore a nonzero Pester exit code' {
        $runnerState.ExitCode = 1
        { & $runner @runnerVersionArgs -OutputDirectory $output } | Should -Throw '*Pester failed*'
    }

    It 'does not fail solely because coverage data is unavailable' {
        $runnerState.Result.CodeCoverage.CommandsAnalyzedCount = 0
        $runnerState.SkipCoverageReport = $true
        $result = & $runner @runnerVersionArgs -OutputDirectory $output -CodeCoverage
        $result.Result | Should -Be 'Passed'
        Test-Path -LiteralPath (Join-Path $output 'coverage.xml') | Should -BeFalse
    }

    It 'warns about existing coverage reports without deleting them' {
        [void](New-Item -ItemType Directory -Path $output)
        Set-Content -LiteralPath (Join-Path $output 'coverage.xml') -Value 'stale'
        $runnerState.SkipCoverageReport = $true
        $warnings = @()
        $null = & $runner @runnerVersionArgs -OutputDirectory $output -CodeCoverage -WarningVariable warnings
        @($warnings | Where-Object { $_ -match 'earlier run' }).Count | Should -Be 1
        Get-Content -LiteralPath (Join-Path $output 'coverage.xml') | Should -Be 'stale'
    }

    It 'rejects compatibility validation when required cases are filtered out' {
        $runnerState.Result | Add-Member -NotePropertyName Tests -NotePropertyValue @()
        { & $runner @runnerVersionArgs -OutputDirectory $output -RequireLegacyCompatibility } |
            Should -Throw "*Required legacy compatibility case 'LegacySender'*"
    }

    It 'requires all compatibility cases to pass and restores the environment' {
        $cases = @('LegacySender', 'LegacyReceiver', 'LegacySenderAuth', 'LegacyReceiverAuth') | ForEach-Object {
            [pscustomobject]@{
                ExpandedName = 'transfers boundary-sized files with {0}, SHA256 and PrecomputeHash=$false' -f $_
                Result = 'Passed'
            }
        }
        $runnerState.Result | Add-Member -NotePropertyName Tests -NotePropertyValue $cases
        $prior = [Environment]::GetEnvironmentVariable('KLIPAROUND_REQUIRE_LEGACY_PACKAGE', 'Process')
        try {
            [Environment]::SetEnvironmentVariable('KLIPAROUND_REQUIRE_LEGACY_PACKAGE', 'before', 'Process')
            $null = & $runner @runnerVersionArgs -OutputDirectory $output -RequireLegacyCompatibility
            $runnerState.LegacyRequirement | Should -Be '1'
            $env:KLIPAROUND_REQUIRE_LEGACY_PACKAGE | Should -Be 'before'
            $cases[3].Result = 'Skipped'
            { & $runner @runnerVersionArgs -OutputDirectory $output -RequireLegacyCompatibility } |
                Should -Throw "*Required legacy compatibility case 'LegacyReceiverAuth'*"
            $env:KLIPAROUND_REQUIRE_LEGACY_PACKAGE | Should -Be 'before'
            $cases[3].Result = 'Passed'
            $runnerState.Result.Tests = @($cases) + @($cases[0])
            { & $runner @runnerVersionArgs -OutputDirectory $output -RequireLegacyCompatibility } |
                Should -Throw "*Required legacy compatibility case 'LegacySender'*"
        }
        finally {
            [Environment]::SetEnvironmentVariable('KLIPAROUND_REQUIRE_LEGACY_PACKAGE', $prior, 'Process')
        }
    }

    It 'rejects unsupported Pester versions' {
        { & $runner -PesterVersion '5.6.1' -OutputDirectory $output } |
            Should -Throw '*PesterVersion*'
    }
}
