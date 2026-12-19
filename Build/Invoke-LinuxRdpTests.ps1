<#
.SYNOPSIS
Runs synthetic transfers between two disposable Linux RDP containers.

.DESCRIPTION
Requires explicit approval for real clipboard use and file transfers. Creates
an internal network, generates disposable credentials and server keys, and
checks raw and compressed transfers in both directions. The private
clipboards are overwritten and are not restored.

.PARAMETER Image
Locally built Linux test image containing the current module and fixture.

.PARAMETER ApproveClipboardUse
Confirm explicit operator approval for private clipboard use and real
synthetic file transfers.

.EXAMPLE
.\Build\Invoke-LinuxRdpTests.ps1 -Image kliparound-linux-pwsh76:local -ApproveClipboardUse
#>
[CmdletBinding()]
param(
    [ValidateNotNullOrEmpty()]
    [string]$Image = 'kliparound-linux-pwsh76:local',

    [switch]$ApproveClipboardUse
)

$ErrorActionPreference = 'Stop'
if (-not $ApproveClipboardUse) {
    throw 'RDP tests require explicit operator approval for clipboard use and real synthetic transfers. Supply -ApproveClipboardUse only after obtaining it.'
}

function Invoke-Wslc {
    $arguments = @($args)
    & wslc @arguments
    if ($LASTEXITCODE -ne 0) {
        throw "wslc $($Arguments[0]) failed with exit code $LASTEXITCODE."
    }
}

function Assert-RdpIsolation {
    param([string]$Network, [string[]]$ContainerIds)

    $inspection = @(Invoke-Wslc network inspect $Network | ConvertFrom-Json)
    if ($inspection.Count -ne 1 -or -not $inspection[0].Internal) {
        throw 'RDP network is not internal.'
    }
    $peers = @($inspection[0].Containers.PSObject.Properties)
    if ($peers.Count -ne 2 -or @($peers | Where-Object { $_.Name -notin $ContainerIds }).Count -ne 0) {
        throw 'RDP network has unexpected peers.'
    }
    foreach ($id in $ContainerIds) {
        $results = @(Invoke-Wslc inspect --type container $id | ConvertFrom-Json)
        if ($results.Count -ne 1) { throw 'Unexpected RDP container inspection result.' }
        $container = $results[0]
        if ($container.Id -ne $id -or $container.HostConfig.NetworkMode -ne $Network -or
            @($container.Mounts).Count -ne 0 -or @($container.Ports.PSObject.Properties).Count -ne 0 -or
            @($container.NetworkSettings.Networks.PSObject.Properties).Count -ne 1 -or
            @($container.Config.Env | Where-Object { $_ -match '^(DISPLAY|WAYLAND_DISPLAY|WSL_DISTRO_NAME)=' }).Count -ne 0) {
            throw 'RDP container isolation check failed.'
        }
    }
}

$suffix = [guid]::NewGuid().ToString('N')
$network = "kliparound-rdp-$suffix"
$serverName = "kliparound-rdps-$suffix"
$clientName = "kliparound-rdpc-$suffix"
$networkCreated = $false
$server = $null
$client = $null
$clientJob = $null
$endpointJobs = @()
try {
    Invoke-Wslc network create --internal $network | Out-Null
    $networkCreated = $true
    foreach ($name in @($serverName, $clientName)) {
        $created = @(Invoke-Wslc create --name $name --network $network --pull never --entrypoint sleep $Image 3600)
        if ($name -eq $serverName) { $server = $name } else { $client = $name }
        if ($created.Count -ne 1 -or $created[0] -notmatch '^[a-f0-9]{64}$') {
            throw 'RDP container creation did not return a valid ID.'
        }
        if ($name -eq $serverName) { $server = $created[0] } else { $client = $created[0] }
        Invoke-Wslc start $created[0] | Out-Null
    }
    Assert-RdpIsolation -Network $network -ContainerIds @($server, $client)
    foreach ($id in @($server, $client)) {
        Invoke-Wslc exec $id sh -c 'set -e; test -z "$DISPLAY$WAYLAND_DISPLAY$WSL_DISTRO_NAME"; test ! -e /mnt/wslg; test ! -e /tmp/.X11-unix; mkdir -p /work/out; chown -R kliptest:kliptest /work' | Out-Null
    }

    Invoke-Wslc exec $server sh -c 'set -e; openssl req -x509 -newkey rsa:2048 -nodes -keyout /etc/xrdp/key.pem -out /etc/xrdp/cert.pem -days 1 -subj /CN=kliparound-test >/dev/null 2>&1; chown root:ssl-cert /etc/xrdp/key.pem; chmod 640 /etc/xrdp/key.pem; xrdp-keygen xrdp auto >/dev/null; mkdir -p /run/xrdp; /usr/sbin/xrdp-sesman; /usr/sbin/xrdp' | Out-Null
    $certificate = @(Invoke-Wslc exec $server openssl x509 -in /etc/xrdp/cert.pem -noout -fingerprint -sha256)
    if ($certificate.Count -ne 1 -or $certificate[0] -notmatch 'Fingerprint=([0-9A-F:]+)$') {
        throw 'Could not read the ephemeral RDP certificate fingerprint.'
    }
    $fingerprint = $Matches[1]
    $serverInfo = @(Invoke-Wslc inspect --type container $server | ConvertFrom-Json)[0]
    $address = [string]$serverInfo.NetworkSettings.Networks.$network.IPAddress
    if ($address -notmatch '^\d{1,3}(\.\d{1,3}){3}$') { throw 'Invalid private RDP server address.' }

    $password = [guid]::NewGuid().ToString('N')
    "kliptest:$password" | & wslc exec -i $server sh -c 'tr -d "\r" | chpasswd'
    if ($LASTEXITCODE -ne 0) { throw 'Could not set the disposable account password.' }
    Invoke-Wslc exec $client sh -c 'Xvfb :99 -screen 0 1280x720x24 -nolisten tcp >/tmp/xvfb.log 2>&1 &' | Out-Null
    Start-Sleep -Seconds 2
    Invoke-Wslc exec $client sh -c 'set -e; test -S /tmp/.X11-unix/X99; pgrep -f "[X]vfb :99 .* -nolisten tcp" >/dev/null' | Out-Null
    $clientCommand = "tr -d '\r' | xfreerdp /v:$address /u:kliptest /from-stdin:force /cert:fingerprint:sha256:$fingerprint +clipboard /size:1024x768 >/tmp/rdp-client.log 2>&1"
    $clientJob = Start-Job -ScriptBlock {
        param($Container, $Command, $Password)
        $Password | & wslc exec -i --env DISPLAY=:99 $Container sh -c $Command
        if ($LASTEXITCODE -ne 0) { throw 'FreeRDP exited unsuccessfully.' }
    } -ArgumentList $client, $clientCommand, $password
    $password = $null

    $display = $null
    $deadline = (Get-Date).AddSeconds(60)
    do {
        Start-Sleep -Seconds 2
        if ($clientJob.State -ne 'Running') {
            Receive-Job $clientJob -ErrorAction Stop
            throw 'FreeRDP exited before the session was ready.'
        }
        $lines = @(& wslc exec $server sh -c 'grep "Session started successfully for user kliptest on display" /var/log/xrdp-sesman.log | tail -n 1')
        if ($LASTEXITCODE -eq 0 -and $lines.Count -eq 1 -and $lines[0] -match 'display (\d+)$') {
            $display = ':' + $Matches[1]
        }
    } while (-not $display -and (Get-Date) -lt $deadline)
    if (-not $display) { throw 'RDP session did not become ready.' }
    Invoke-Wslc exec --user kliptest $server sh -c 'test -r /home/kliptest/.Xauthority && pgrep -x xrdp-chansrv >/dev/null' | Out-Null
    Assert-RdpIsolation -Network $network -ContainerIds @($server, $client)

    Invoke-Wslc exec --env DISPLAY=:99 $client sh -c 'printf %s kliparound-client-check | xclip -selection clipboard' | Out-Null
    Start-Sleep -Seconds 2
    $value = @(Invoke-Wslc exec --user kliptest --env "DISPLAY=$display" --env XAUTHORITY=/home/kliptest/.Xauthority $server xclip -selection clipboard -o)
    if ($value.Count -ne 1 -or $value[0] -ne 'kliparound-client-check') { throw 'Client-to-server clipboard check failed.' }
    Invoke-Wslc exec --user kliptest --env "DISPLAY=$display" --env XAUTHORITY=/home/kliptest/.Xauthority $server sh -c 'printf %s kliparound-server-check | xclip -selection clipboard' | Out-Null
    Start-Sleep -Seconds 2
    $value = @(Invoke-Wslc exec --env DISPLAY=:99 $client xclip -selection clipboard -o)
    if ($value.Count -ne 1 -or $value[0] -ne 'kliparound-server-check') { throw 'Server-to-client clipboard check failed.' }

    foreach ($id in @($server, $client)) {
        Invoke-Wslc exec $id sh -c 'yes synthetic-data | head -c 21000 > /work/source.bin; test -s /work/source.bin; chown kliptest:kliptest /work/source.bin' | Out-Null
    }
    foreach ($direction in @('client-to-server', 'server-to-client')) {
        foreach ($mode in @('raw', 'compressed')) {
            Assert-RdpIsolation -Network $network -ContainerIds @($server, $client)
            $sender = if ($direction -eq 'client-to-server') { $client } else { $server }
            $receiver = if ($sender -eq $client) { $server } else { $client }
            $senderDisplay = if ($sender -eq $server) { $display } else { ':99' }
            $receiverDisplay = if ($receiver -eq $server) { $display } else { ':99' }
            $senderUser = if ($sender -eq $server) { 'kliptest' } else { 'root' }
            $receiverUser = if ($receiver -eq $server) { 'kliptest' } else { 'root' }
            foreach ($id in @($sender, $receiver)) {
                Invoke-Wslc exec $id sh -c 'rm -f /work/out/source.bin /work/marker /work/endpoint.log' | Out-Null
            }
            $session = [guid]::NewGuid().ToString('N')
            $endpoint = '/opt/kliparound/Build/RdpClipboardEndpoint.ps1'
            $manifest = '/opt/kliparound/KlipAround.psd1'
            $receiverCommand = "pwsh -NoLogo -NoProfile -File $endpoint -Role receiver -Manifest $manifest -SessionId $session -Path /work/out -Marker /work/marker -Mode $mode >/work/endpoint.log 2>&1"
            $senderCommand = "pwsh -NoLogo -NoProfile -File $endpoint -Role sender -Manifest $manifest -SessionId $session -Path /work/source.bin -Marker /work/marker -Mode $mode >/work/endpoint.log 2>&1"
            $runEndpoint = {
                param($Container, $User, $Display, $Command)
                & wslc exec --user $User --env "DISPLAY=$Display" --env XAUTHORITY=/home/kliptest/.Xauthority $Container sh -c $Command
                if ($LASTEXITCODE -ne 0) { throw "RDP endpoint failed with exit code $LASTEXITCODE." }
            }
            $receiverJob = Start-Job -ScriptBlock $runEndpoint -ArgumentList $receiver, $receiverUser, $receiverDisplay, $receiverCommand
            $endpointJobs += $receiverJob
            Start-Sleep -Seconds 4
            if ($receiverJob.State -ne 'Running') {
                Receive-Job $receiverJob -ErrorAction Stop
                throw 'Receiver exited before sender startup.'
            }
            $senderJob = Start-Job -ScriptBlock $runEndpoint -ArgumentList $sender, $senderUser, $senderDisplay, $senderCommand
            $endpointJobs += $senderJob
            $completed = @(Wait-Job -Job @($receiverJob, $senderJob) -Timeout 180)
            if ($completed.Count -ne 2) { throw "RDP transfer timed out: $direction $mode." }
            Receive-Job -Job @($receiverJob, $senderJob) -ErrorAction Stop | Out-Null
            if ($receiverJob.State -ne 'Completed' -or $senderJob.State -ne 'Completed') {
                throw "RDP transfer failed: $direction $mode."
            }
            $source = (@(Invoke-Wslc exec $sender sha256sum /work/source.bin)[0] -split '\s+')[0]
            $target = (@(Invoke-Wslc exec $receiver sha256sum /work/out/source.bin)[0] -split '\s+')[0]
            if ($source -ne $target) { throw "RDP transfer hash mismatch: $direction $mode." }
            $markers = @(Invoke-Wslc exec $sender cat /work/marker)
            if ($markers.Count -eq 0 -or
                ($mode -eq 'raw' -and @($markers | Where-Object { $_ -ne 'raw' }).Count -ne 0) -or
                ($mode -eq 'compressed' -and @($markers | Where-Object { $_ -eq 'zstd' }).Count -eq 0)) {
                throw "RDP transfer encoding check failed: $direction $mode."
            }
            Write-Host "PASS $direction $mode; both endpoints exited 0; hashes match; $($markers.Count) blocks."
        }
    }
    Assert-RdpIsolation -Network $network -ContainerIds @($server, $client)
}
finally {
    $cleanupFailures = @()
    foreach ($id in @($client, $server)) {
        if ($id) {
            & wslc remove --force $id | Out-Null
            if ($LASTEXITCODE -ne 0) { $cleanupFailures += $id }
        }
    }
    foreach ($job in @($endpointJobs) + @($clientJob)) {
        if ($job) { Remove-Job -Job $job -Force -ErrorAction Continue }
    }
    if ($networkCreated) {
        & wslc network remove $network | Out-Null
        if ($LASTEXITCODE -ne 0) { $cleanupFailures += $network }
    }
    if ($cleanupFailures.Count -gt 0) {
        throw "Could not remove disposable test resources: $($cleanupFailures -join ', ')."
    }
}
