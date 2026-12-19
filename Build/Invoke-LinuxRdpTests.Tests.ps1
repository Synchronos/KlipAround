Describe 'Linux RDP test harness safety' {
    BeforeAll {
        $runner = Join-Path $PSScriptRoot 'Invoke-LinuxRdpTests.ps1'
        function global:wslc {
            throw 'Unexpected real container operation.'
        }
    }

    AfterAll {
        Remove-Item Function:\global:wslc
        Remove-Variable -Name KlipAroundRdpNetwork -Scope Global -ErrorAction SilentlyContinue
    }

    BeforeEach {
        Mock wslc {
            $Arguments = @($args)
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
        Should -Invoke wslc -Times 0 -ParameterFilter { $args[0] -eq 'exec' }
        Should -Invoke wslc -Times 2 -ParameterFilter { $args[0] -eq 'remove' }
        Should -Invoke wslc -Times 1 -ParameterFilter {
            $args[0] -eq 'network' -and $args[1] -eq 'remove' -and
            $args[2] -match '^kliparound-rdp-[a-f0-9]{32}$'
        }
    }

    It 'discovers the Xorg display without depending on xrdp log wording' {
        Mock Start-Sleep {}
        Mock Start-Job { [pscustomobject]@{ State = 'Running' } }
        Mock Remove-Job {} -RemoveParameterType Job
        Mock wslc {
            $Arguments = @($args)
            $global:LASTEXITCODE = 0
            if ($Arguments[0] -eq 'network' -and $Arguments[1] -eq 'create') {
                $global:KlipAroundRdpNetwork = $Arguments[3]
            }
            elseif ($Arguments[0] -eq 'create') {
                if ($Arguments[2] -like 'kliparound-rdps-*') { 'a' * 64 }
                else { 'b' * 64 }
            }
            elseif ($Arguments[0] -eq 'network' -and $Arguments[1] -eq 'inspect') {
                @{ Internal = $true; Containers = @{ ('a' * 64) = @{}; ('b' * 64) = @{} } } |
                    ConvertTo-Json -Depth 5
            }
            elseif ($Arguments[0] -eq 'inspect') {
                $network = $global:KlipAroundRdpNetwork
                @{
                    Id = $Arguments[3]
                    HostConfig = @{ NetworkMode = $network }
                    Mounts = @()
                    Ports = @{}
                    Config = @{ Env = @() }
                    NetworkSettings = @{ Networks = @{ $network = @{ IPAddress = '192.0.2.1' } } }
                } | ConvertTo-Json -Depth 6
            }
            elseif ($Arguments -contains 'x509') { 'sha256 Fingerprint=AA:BB' }
            elseif ($Arguments -contains 'ps') {
                '/usr/lib/xorg/Xorg :10 -auth .Xauthority -config xrdp/xorg.conf -noreset -nolisten tcp'
            }
            elseif ($Arguments -contains '-o') { 'not-redirected' }
        }

        { & $runner -ApproveClipboardUse } | Should -Throw '*Client-to-server clipboard check failed*'
        Should -Invoke wslc -Times 1 -ParameterFilter {
            $args -contains 'DISPLAY=:10' -and $args -contains '-o'
        }
    }
}
