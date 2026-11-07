<#
.SYNOPSIS
  ON build-host (sent by ../setup-rdp.ps1 over ssh): enable RDP and set the owner account password.
.DESCRIPTION
  Idempotent. Reads the password from stdin (one line) unless -NoPassword; never prints it.
  Needs rig.config.psd1 beside it (setup-rdp.ps1 sends both). Exit: 0 OK, non-zero = failed step.
.PARAMETER DryRun     Describe only; change nothing.
.PARAMETER NoPassword Do not read or set a password.
#>
param([switch]$DryRun, [switch]$NoPassword)
$ErrorActionPreference = 'Stop'
$rig = Import-PowerShellDataFile (Join-Path $PSScriptRoot 'rig.config.psd1')
function Say($m) { Write-Output ("[build-host] " + $m) }
$ts = 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server'
$pw = $null
if (-not $NoPassword) { $pw = [Console]::In.ReadLine(); if (-not $pw -or $pw.Length -lt 16) { throw 'password not received on stdin' } }

Say "fDenyTSConnections: $((Get-ItemProperty $ts).fDenyTSConnections) -> 0"
Say "NLA UserAuthentication: $((Get-ItemProperty "$ts\WinStations\RDP-Tcp").UserAuthentication) -> 1"
Say "firewall group 'Remote Desktop' -> enabled, RemoteAddress LocalSubnet"
Say "policy bEnumerateHWBeforeSW -> 1 (hardware GPU for RDP sessions)"
Say "TermService -> Automatic + running"
if ($pw) { Say "maintainer password -> set (value not shown)" }
if ($DryRun) { Say 'dry run: nothing changed'; return }

Set-ItemProperty $ts fDenyTSConnections 0 -Type DWord
Set-ItemProperty "$ts\WinStations\RDP-Tcp" UserAuthentication 1 -Type DWord
Get-NetFirewallRule -DisplayGroup 'Remote Desktop' | Set-NetFirewallRule -Enabled True -RemoteAddress LocalSubnet
$pol = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\Terminal Services'
if (-not (Test-Path $pol)) { New-Item $pol -Force | Out-Null }
Set-ItemProperty $pol bEnumerateHWBeforeSW 1 -Type DWord
Set-Service TermService -StartupType Automatic
if ((Get-Service TermService).Status -ne 'Running') { Start-Service TermService }
if ($pw) { Set-LocalUser -Name $rig.DavidUser -Password (ConvertTo-SecureString $pw -AsPlainText -Force) }

Say "listening on 3389: $([bool](Get-NetTCPConnection -LocalPort 3389 -State Listen -EA SilentlyContinue))"
Get-NetFirewallRule -DisplayGroup 'Remote Desktop' | % { Say ("fw " + $_.DisplayName + " enabled=" + $_.Enabled) }
$wl = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon'
Say "Winlogon autologon user (read-only check): $($wl.DefaultUserName) AutoAdminLogon=$($wl.AutoAdminLogon)"

# maintainer's own session must not lock when the RDP window closes (Windows locks a disconnected RDP
# session by default; an unattended test cannot unlock it). Per-user policy only: cd-ci's lock
# behaviour (its 'Lock after automatic sign-in' task) is untouched.
$sid = (Get-LocalUser $rig.DavidUser).SID.Value
$hiveLoaded = Test-Path "Registry::HKEY_USERS\$sid"
$loadedHere = $false
if (-not $hiveLoaded) {
  $nt = "C:\Users\$($rig.DavidUser)\NTUSER.DAT"
  if (Test-Path $nt) { & reg.exe load HKU\FT2David $nt | Out-Null; $loadedHere = ($LASTEXITCODE -eq 0) }
}
$root = if ($hiveLoaded) { "Registry::HKEY_USERS\$sid" } elseif ($loadedHere) { 'Registry::HKEY_USERS\FT2David' } else { $null }
if ($root) {
  $k = "$root\Software\Microsoft\Windows\CurrentVersion\Policies\System"
  New-Item $k -Force | Out-Null; Set-ItemProperty $k DisableLockWorkstation 1 -Type DWord
  Say "$($rig.DavidUser) HKCU DisableLockWorkstation = $((Get-ItemProperty $k).DisableLockWorkstation)"
  if ($loadedHere) { [gc]::Collect(); Start-Sleep 1; & reg.exe unload HKU\FT2David | Out-Null }
} else { Say 'WARN: could not reach maintainer hive; DisableLockWorkstation not set' }
