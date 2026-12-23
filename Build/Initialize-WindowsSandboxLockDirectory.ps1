<#
.SYNOPSIS
Creates the shared Windows Sandbox lock directory with restricted permissions.

.DESCRIPTION
Run as an administrator. Creates the KlipAround application-data directory
and its WindowsSandbox child without modifying an existing directory or ACL.
Administrators and SYSTEM receive full control; the specified trusted
agent account receives read access to the parent and modify access to the
lock directory. By default this is the account running the elevated process.
If creation is interrupted, inspect the directories before retrying.

.PARAMETER AgentAccount
Optional Windows account name or security identifier for the Sandbox runner.
Specify it when the administrator used to run this script is a different
account from the one running the agent.
#>
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param(
    [string]$AgentAccount
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'WindowsSandboxLock.ps1')

$administratorSid = [Security.Principal.SecurityIdentifier]::new('S-1-5-32-544')
$systemSid = [Security.Principal.SecurityIdentifier]::new('S-1-5-18')
$broadSids = @('S-1-1-0', 'S-1-5-11', 'S-1-5-32-545', 'S-1-5-32-544', 'S-1-5-4', 'S-1-5-2', 'S-1-5-7')
$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
if ($PSBoundParameters.ContainsKey('AgentAccount') -and [string]::IsNullOrWhiteSpace($AgentAccount)) {
    throw 'AgentAccount cannot be empty.'
}
$agentSid = if (-not $PSBoundParameters.ContainsKey('AgentAccount')) {
    $identity.User
}
elseif ($AgentAccount -match '^S-\d-') {
    [Security.Principal.SecurityIdentifier]::new($AgentAccount)
}
else {
    [Security.Principal.NTAccount]::new($AgentAccount).Translate([Security.Principal.SecurityIdentifier])
}
if ($agentSid.Value -in $broadSids) {
    throw 'Specify a trusted agent account, not a broad built-in group.'
}
$agentName = $agentSid.Translate([Security.Principal.NTAccount]).Value

function Test-AdminPermission {
    $currentIdentity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = [Security.Principal.WindowsPrincipal]::new($currentIdentity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function New-KlipSandboxDirectorySecurity {
    param([Security.AccessControl.FileSystemRights]$AgentRights, [bool]$InheritAgentRights)

    $security = [Security.AccessControl.DirectorySecurity]::new()
    $security.SetAccessRuleProtection($true, $false)
    $security.SetOwner($administratorSid)
    $inherit = [Security.AccessControl.InheritanceFlags]'ContainerInherit, ObjectInherit'
    $none = [Security.AccessControl.PropagationFlags]::None
    $allow = [Security.AccessControl.AccessControlType]::Allow
    foreach ($sid in @($administratorSid, $systemSid)) {
        $security.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new(
                $sid, [Security.AccessControl.FileSystemRights]::FullControl, $inherit, $none, $allow))
    }
    $agentInheritance = if ($InheritAgentRights) { $inherit } else { [Security.AccessControl.InheritanceFlags]::None }
    $security.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new(
            $agentSid, $AgentRights, $agentInheritance, $none, $allow))
    return $security
}

function New-KlipSandboxRestrictedDirectory {
    param([string]$Path, [Security.AccessControl.DirectorySecurity]$Security)

    if ($PSVersionTable.PSEdition -eq 'Desktop') {
        [void][IO.Directory]::CreateDirectory($Path, $Security)
    }
    else {
        [void][IO.FileSystemAclExtensions]::CreateDirectory($Security, $Path)
    }
    $item = Get-Item -LiteralPath $Path -Force
    if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
        throw 'A provisioned directory is a reparse point; inspect it before proceeding.'
    }
    $actual = Get-Acl -LiteralPath $Path
    $sections = [Security.AccessControl.AccessControlSections]::Access
    if ($actual.GetSecurityDescriptorSddlForm($sections) -ne $Security.GetSecurityDescriptorSddlForm($sections)) {
        throw 'The provisioned directory ACL does not match the requested ACL; inspect it before proceeding.'
    }
    $owner = $actual.GetOwner([Security.Principal.SecurityIdentifier]).Value
    if ($owner -ne $administratorSid.Value) {
        throw 'The provisioned directory has an unexpected owner; inspect it before proceeding.'
    }
}

$lockPath = Get-KlipSandboxMachineLockPath
$lockDirectory = Split-Path -Parent $lockPath
$parentDirectory = Split-Path -Parent $lockDirectory
if (Test-Path -LiteralPath $parentDirectory) {
    throw 'The KlipAround application-data directory already exists. Inspect it and provision the lock directory manually; no changes were made.'
}
if (-not $PSCmdlet.ShouldProcess($lockDirectory, "Create restricted Sandbox lock directories for $agentName")) {
    return
}
if (-not (Test-AdminPermission)) {
    throw 'Run this script from an elevated administrator PowerShell process.'
}

$parentSecurity = New-KlipSandboxDirectorySecurity -AgentRights ReadAndExecute -InheritAgentRights $false
$lockSecurity = New-KlipSandboxDirectorySecurity -AgentRights Modify -InheritAgentRights $true
New-KlipSandboxRestrictedDirectory -Path $parentDirectory -Security $parentSecurity
New-KlipSandboxRestrictedDirectory -Path $lockDirectory -Security $lockSecurity
[pscustomobject]@{ Status = 'Created'; LockDirectory = $lockDirectory; AgentAccount = $agentName }
