Describe 'Linux container test harness safety' {
    BeforeAll {
        $runner = Join-Path $PSScriptRoot 'Invoke-LinuxContainerTests.ps1'
        function global:wslc {
            param([Parameter(ValueFromRemainingArguments = $true)][string[]]$Arguments)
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
        Should -Invoke wslc -Times 0 -ParameterFilter { $Arguments[0] -eq 'start' }
        Should -Invoke wslc -Times 1 -ParameterFilter {
            $Arguments[0] -eq 'remove' -and $Arguments[1] -eq '--force' -and $Arguments[2] -eq $global:KlipAroundHarnessId
        }
    }

    It 'removes the named container when creation returns an invalid ID' {
        $global:KlipAroundHarnessInvalidId = $true
        { & $runner } | Should -Throw '*valid container ID*'
        Should -Invoke wslc -Times 1 -ParameterFilter {
            $Arguments[0] -eq 'remove' -and $Arguments[2] -match '^kliparound-linux-[a-f0-9]{32}$'
        }
    }

    It 'removes the container when copying test inputs fails' {
        $global:KlipAroundHarnessFailCopy = $true
        { & $runner } | Should -Throw '*wslc cp failed*'
        Should -Invoke wslc -Times 1 -ParameterFilter {
            $Arguments[0] -eq 'remove' -and $Arguments[2] -eq $global:KlipAroundHarnessId
        }
    }
}
