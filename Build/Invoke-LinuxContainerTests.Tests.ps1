Describe 'Linux container test harness safety' {
    BeforeAll {
        $runner = Join-Path $PSScriptRoot 'Invoke-LinuxContainerTests.ps1'
        function global:wslc {
            throw 'Unexpected real container operation.'
        }
    }

    AfterAll {
        Remove-Item Function:\global:wslc
        Remove-Variable -Name KlipAroundHarnessId, KlipAroundHarnessMounts, KlipAroundHarnessFailCopy, KlipAroundHarnessInvalidId, KlipAroundHarnessFailTests, KlipAroundHarnessFailReport, KlipAroundHarnessTestScript, KlipAroundHarnessReport, KlipAroundHarnessRuntime, KlipAroundHarnessCoverageExists, KlipAroundHarnessFailCoverageCopy -Scope Global -ErrorAction SilentlyContinue
    }

    BeforeEach {
        $global:KlipAroundHarnessId = 'a' * 64
        $global:KlipAroundHarnessMounts = @()
        $global:KlipAroundHarnessFailCopy = $false
        $global:KlipAroundHarnessInvalidId = $false
        $global:KlipAroundHarnessFailTests = $false
        $global:KlipAroundHarnessFailReport = $false
        $global:KlipAroundHarnessTestScript = $null
        $global:KlipAroundHarnessReport = '<test-run><test-case result="Passed" /><test-case result="Skipped" /></test-run>'
        $global:KlipAroundHarnessRuntime = '7.6.0'
        $global:KlipAroundHarnessCoverageExists = $true
        $global:KlipAroundHarnessFailCoverageCopy = $false
        Mock wslc {
            $Arguments = @($args)
            $global:LASTEXITCODE = 0
            switch ($Arguments[0]) {
                'create' {
                    if ($global:KlipAroundHarnessInvalidId) { 'invalid-id' }
                    else { $global:KlipAroundHarnessId }
                }
                'inspect' {
                    @{
                        Id = $global:KlipAroundHarnessId
                        HostConfig = @{ NetworkMode = 'none' }
                        Mounts = $global:KlipAroundHarnessMounts
                        Ports = @{}
                        Config = @{ Env = @('PATH=/usr/bin') }
                    } | ConvertTo-Json -Depth 5
                }
                'cp' {
                    if ($Arguments[1] -like '*:/work/test-results.xml') {
                        if ($global:KlipAroundHarnessFailReport) { $global:LASTEXITCODE = 1 }
                        else { Set-Content -LiteralPath $Arguments[2] -Value $global:KlipAroundHarnessReport }
                    }
                    elseif ($Arguments[1] -like '*:/work/coverage.xml') {
                        if ($global:KlipAroundHarnessFailCoverageCopy) { $global:LASTEXITCODE = 1 }
                        else { Set-Content -LiteralPath $Arguments[2] -Value '<report />' }
                    }
                    elseif ($Arguments[1] -like '*:/work/missed-commands.csv') {
                        Set-Content -LiteralPath $Arguments[2] -Value 'File,Line'
                    }
                    elseif ($global:KlipAroundHarnessFailCopy) { $global:LASTEXITCODE = 1 }
                }
                'exec' {
                    if ($Arguments[-1] -match "FromBase64String\('([A-Za-z0-9+/=]+)'\)") {
                        $global:KlipAroundHarnessTestScript = [Text.Encoding]::Unicode.GetString([Convert]::FromBase64String($Matches[1]))
                        if ($global:KlipAroundHarnessFailTests) { $global:LASTEXITCODE = 1 }
                    }
                    elseif ($Arguments -contains '-Command') {
                        $global:KlipAroundHarnessRuntime
                    }
                    elseif ($Arguments -contains 'for f in coverage.xml missed-commands.csv; do if [ -f "/work/$f" ]; then printf "%s\n" "$f"; fi; done') {
                        if ($global:KlipAroundHarnessCoverageExists) { 'coverage.xml'; 'missed-commands.csv' }
                    }
                }
            }
        }
    }

    It 'refuses native tests without approval before creating a container' {
        { & $runner -NativeClipboard } | Should -Throw '*explicit operator approval*'
        Should -Invoke wslc -Times 0
    }

    It 'refuses approval without a native test request' {
        { & $runner -ApproveClipboardUse } | Should -Throw '*requires -NativeClipboard*'
        Should -Invoke wslc -Times 0
    }

    It 'rejects mounted containers and removes the created container' {
        $global:KlipAroundHarnessMounts = @(@{ Type = 'bind' })
        { & $runner -NativeClipboard -ApproveClipboardUse } | Should -Throw '*isolation check failed*'
        Should -Invoke wslc -Times 0 -ParameterFilter { $args[0] -eq 'start' }
        Should -Invoke wslc -Times 1 -ParameterFilter {
            $args[0] -eq 'remove' -and $args[1] -eq '--force' -and $args[2] -eq $global:KlipAroundHarnessId
        }
    }

    It 'removes the named container when creation returns an invalid ID' {
        $global:KlipAroundHarnessInvalidId = $true
        { & $runner } | Should -Throw '*valid container ID*'
        Should -Invoke wslc -Times 1 -ParameterFilter {
            $args[0] -eq 'remove' -and $args[2] -match '^kliparound-linux-[a-f0-9]{32}$'
        }
    }

    It 'removes the container when copying test inputs fails' {
        $global:KlipAroundHarnessFailCopy = $true
        { & $runner } | Should -Throw '*wslc cp failed*'
        Should -Invoke wslc -Times 1 -ParameterFilter {
            $args[0] -eq 'remove' -and $args[2] -eq $global:KlipAroundHarnessId
        }
    }

    It 'passes mkdir flags through when copying the legacy package' {
        $package = Join-Path $TestDrive 'legacy.nupkg'
        Set-Content -LiteralPath $package -Value 'mock package'
        & $runner -LegacyPackagePath $package -OutputDirectory $TestDrive
        Should -Invoke wslc -Times 1 -ParameterFilter {
            $args[0] -eq 'exec' -and $args[2] -eq 'mkdir' -and $args[3] -eq '-p'
        }
        Should -Invoke wslc -Times 1 -ParameterFilter {
            $args[0] -eq 'cp' -and $args[2] -like '*:/work/artifacts/'
        }
        Should -Invoke wslc -Times 1 -ParameterFilter {
            $args[0] -eq 'exec' -and $args[4] -eq 'mv -- "$1" "$2"' -and
            $args[6] -eq '/work/artifacts/legacy.nupkg' -and $args[7] -eq '/work/artifacts/KlipAround.1.0.4.nupkg'
        }
    }

    It 'copies detailed results before removing the container after failed tests' {
        $global:KlipAroundHarnessFailTests = $true
        $output = Join-Path $TestDrive 'failed-tests'
        { & $runner -OutputDirectory $output } | Should -Throw '*wslc exec failed*'
        $global:KlipAroundHarnessTestScript | Should -Match '\$config\.TestResult\.OutputFormat = ''NUnit3'''
        $reports = @(Get-ChildItem -LiteralPath $output -Filter 'test-results.xml' -Recurse -File)
        $reports.Count | Should -Be 1
        Should -Invoke wslc -Times 1 -ParameterFilter {
            $args[0] -eq 'cp' -and $args[1] -like '*:/work/test-results.xml'
        }
        Should -Invoke wslc -Times 1 -ParameterFilter { $args[0] -eq 'remove' }
    }

    It 'preserves individual skipped cases when at least one test passes' {
        $output = Join-Path $TestDrive 'mixed-results'
        & $runner -OutputDirectory $output
        $reportPath = @(Get-ChildItem -LiteralPath $output -Filter 'test-results.xml' -Recurse -File)[0].FullName
        (Split-Path (Split-Path $reportPath -Parent) -Leaf) |
            Should -Match '^[0-9]{8}T[0-9]{6}Z-linux-container-suite-ps7\.6\.0-[0-9a-f]{32}$'
        [xml]$report = Get-Content -LiteralPath $reportPath -Raw
        @($report.SelectNodes('//test-case[@result="Passed"]')).Count | Should -Be 1
        @($report.SelectNodes('//test-case[@result="Skipped"]')).Count | Should -Be 1
        $global:KlipAroundHarnessTestScript | Should -Match 'if \(\$false\)'
        Should -Invoke wslc -Times 0 -ParameterFilter { $args[0] -eq 'cp' -and $args[1] -like '*:/work/coverage.xml' }
    }

    It 'preserves requested coverage reports even when tests fail' {
        $global:KlipAroundHarnessFailTests = $true
        $output = Join-Path $TestDrive 'failed-coverage'
        { & $runner -OutputDirectory $output -CodeCoverage } | Should -Throw '*wslc exec failed*'
        $null = [scriptblock]::Create($global:KlipAroundHarnessTestScript)
        $global:KlipAroundHarnessTestScript | Should -Match 'if \(\$true\)'
        $global:KlipAroundHarnessTestScript | Should -Match 'Set-KlipTestCoverageConfiguration'
        $global:KlipAroundHarnessTestScript | Should -Match 'Export-KlipTestMissedCommands'
        Should -Invoke wslc -Times 1 -ParameterFilter {
            $args[0] -eq 'exec' -and $args -contains '-Command' -and $args[-1] -match 'FromBase64String'
        }
        foreach ($name in @('test-results.xml', 'coverage.xml', 'missed-commands.csv')) {
            @(Get-ChildItem -LiteralPath $output -Filter $name -Recurse -File).Count | Should -Be 1
        }
        Should -Invoke wslc -Times 1 -ParameterFilter { $args[0] -eq 'remove' }
    }

    It 'does not fail when Pester did not generate a requested coverage report' {
        $global:KlipAroundHarnessCoverageExists = $false
        & $runner -OutputDirectory (Join-Path $TestDrive 'no-coverage') -CodeCoverage
        Should -Invoke wslc -Times 0 -ParameterFilter { $args[0] -eq 'cp' -and $args[1] -like '*:/work/coverage.xml' }
        Should -Invoke wslc -Times 1 -ParameterFilter { $args[0] -eq 'remove' }
    }

    It 'retains the container when a generated coverage report cannot be retrieved' {
        $global:KlipAroundHarnessFailCoverageCopy = $true
        { & $runner -OutputDirectory (Join-Path $TestDrive 'failed-coverage-copy') -CodeCoverage } | Should -Throw '*wslc cp failed*'
        Should -Invoke wslc -Times 0 -ParameterFilter { $args[0] -eq 'remove' }
    }

    It 'rejects unsafe runtime versions before creating a report directory' {
        $global:KlipAroundHarnessRuntime = '7.6.0/invalid'
        $output = Join-Path $TestDrive 'unsafe-runtime'
        { & $runner -OutputDirectory $output } | Should -Throw '*safe PowerShell version*'
        Test-Path -LiteralPath $output | Should -BeFalse
        Should -Invoke wslc -Times 1 -ParameterFilter { $args[0] -eq 'remove' }
    }

    It 'names native runs with their runtime and mode' {
        $output = Join-Path $TestDrive 'native-results'
        & $runner -OutputDirectory $output -NativeClipboard -ApproveClipboardUse
        $run = @(Get-ChildItem -LiteralPath $output -Directory)
        $run.Count | Should -Be 1
        $run[0].Name | Should -Match '^[0-9]{8}T[0-9]{6}Z-linux-container-native-ps7\.6\.0-[0-9a-f]{32}$'
    }

    It 'fails and preserves the report when every test is skipped' {
        $global:KlipAroundHarnessReport = '<test-run><test-case result="Skipped" /></test-run>'
        $output = Join-Path $TestDrive 'skipped-results'
        { & $runner -OutputDirectory $output } | Should -Throw '*No tests passed*'
        $reports = @(Get-ChildItem -LiteralPath $output -Filter 'test-results.xml' -Recurse -File)
        $reports.Count | Should -Be 1
        [xml]$report = Get-Content -LiteralPath $reports[0].FullName -Raw
        @($report.SelectNodes('//test-case[@result="Skipped"]')).Count | Should -Be 1
        Should -Invoke wslc -Times 1 -ParameterFilter { $args[0] -eq 'remove' }
    }

    It 'fails and preserves a report with no test cases' {
        $global:KlipAroundHarnessReport = '<test-run />'
        $output = Join-Path $TestDrive 'empty-results'
        { & $runner -OutputDirectory $output } | Should -Throw '*No tests passed*'
        @(Get-ChildItem -LiteralPath $output -Filter 'test-results.xml' -Recurse -File).Count | Should -Be 1
    }

    It 'fails and retains the container when the report is not an NUnit3 run' {
        $global:KlipAroundHarnessReport = '<not-a-test-run />'
        { & $runner -OutputDirectory (Join-Path $TestDrive 'invalid-report') } | Should -Throw '*not an NUnit3 test run*'
        Should -Invoke wslc -Times 0 -ParameterFilter { $args[0] -eq 'remove' }
    }

    It 'fails explicitly when the report cannot be retrieved' {
        $global:KlipAroundHarnessFailReport = $true
        { & $runner -OutputDirectory (Join-Path $TestDrive 'missing-report') } | Should -Throw '*wslc cp failed*'
        Should -Invoke wslc -Times 0 -ParameterFilter { $args[0] -eq 'remove' }
    }
}
