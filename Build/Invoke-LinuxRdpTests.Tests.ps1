Describe 'Linux RDP test harness safety' {
    BeforeAll {
        $runner = Join-Path $PSScriptRoot 'Invoke-LinuxRdpTests.ps1'
        function global:wslc {
            param([Parameter(ValueFromRemainingArguments = $true)][string[]]$Arguments)
            throw 'Unexpected real container operation.'
        }
    }

    AfterAll {
        Remove-Item Function:\global:wslc
    }

    BeforeEach {
        Mock wslc {
            $global:LASTEXITCODE = 0
            if ($Arguments[0] -eq 'create') {
                if ($Arguments[2] -like 'kliparound-rdps-*') { 'a' * 64 }
                else { 'b' * 64 }
            }
            elseif ($Arguments[0] -eq 'network' -and $Arguments[1] -eq 'inspect') {
                @{
                    Internal = $true
                    Containers = @{
                        ('a' * 64) = @{ Name = 'server' }
                        ('b' * 64) = @{ Name = 'client' }
                        ('c' * 64) = @{ Name = 'unexpected' }
                    }
                } | ConvertTo-Json -Depth 5
            }
        }
    }

    It 'requires approval before creating any resources' {
        { & $runner } | Should -Throw '*explicit operator approval*'
        Should -Invoke wslc -Times 0
    }

    It 'rejects unexpected peers and cleans up its own resources' {
        { & $runner -ApproveClipboardUse } | Should -Throw '*unexpected peers*'
        Should -Invoke wslc -Times 0 -ParameterFilter { $Arguments[0] -eq 'exec' }
        Should -Invoke wslc -Times 2 -ParameterFilter { $Arguments[0] -eq 'remove' }
        Should -Invoke wslc -Times 1 -ParameterFilter {
            $Arguments[0] -eq 'network' -and $Arguments[1] -eq 'remove' -and
            $Arguments[2] -match '^kliparound-rdp-[a-f0-9]{32}$'
        }
    }
}
