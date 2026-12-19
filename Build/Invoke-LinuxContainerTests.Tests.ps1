Describe 'Linux container test harness safety' {
    BeforeAll {
        $runner = Join-Path $PSScriptRoot 'Invoke-LinuxContainerTests.ps1'
        function global:wslc {
            throw 'Unexpected real container operation.'
        }
    }

    AfterAll {
        Remove-Item Function:\global:wslc
        Remove-Variable -Name KlipAroundHarnessId, KlipAroundHarnessMounts, KlipAroundHarnessFailCopy, KlipAroundHarnessInvalidId -Scope Global -ErrorAction SilentlyContinue
    }

    BeforeEach {
        $global:KlipAroundHarnessId = 'a' * 64
        $global:KlipAroundHarnessMounts = @()
        $global:KlipAroundHarnessFailCopy = $false
        $global:KlipAroundHarnessInvalidId = $false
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
                    if ($global:KlipAroundHarnessFailCopy) { $global:LASTEXITCODE = 1 }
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
        & $runner -LegacyPackagePath $package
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
}
