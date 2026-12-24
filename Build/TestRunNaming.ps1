function Test-KlipTestRunVersion {
    param([Parameter(Mandatory)][string]$Version)

    return $Version -match '^[0-9]+(?:\.[0-9]+){1,3}(?:-[0-9A-Za-z]+(?:[.-][0-9A-Za-z]+)*)?(?:\+[0-9A-Za-z]+(?:[.-][0-9A-Za-z]+)*)?$'
}

function New-KlipTestRunName {
    param(
        [Parameter(Mandatory)][ValidateSet('windows-sandbox', 'linux-container')][string]$Platform,
        [Parameter(Mandatory)][ValidateSet('suite', 'native', 'rdp')][string]$Mode,
        [Parameter(Mandatory)][string]$Version
    )

    if (-not (Test-KlipTestRunVersion -Version $Version)) {
        throw 'PowerShell version is not safe for a test run directory name.'
    }
    $timestamp = [DateTime]::UtcNow.ToString("yyyyMMdd'T'HHmmss'Z'", [Globalization.CultureInfo]::InvariantCulture)
    return '{0}-{1}-{2}-ps{3}-{4}' -f $timestamp, $Platform, $Mode, $Version, [guid]::NewGuid().ToString('N')
}

function Test-KlipSandboxRunName {
    param([Parameter(Mandatory)][string]$Name)

    if ($Name -match '^sandbox-[0-9a-f]{32}$') {
        return $true
    }
    if ($Name -notmatch '^[0-9]{8}T[0-9]{6}Z-windows-sandbox-(?:suite|native|rdp)-ps(?<version>.+)-[0-9a-f]{32}$') {
        return $false
    }
    return Test-KlipTestRunVersion -Version $Matches.version
}
