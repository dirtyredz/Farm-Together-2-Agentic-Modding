<#
.SYNOPSIS
  Enable Remote Desktop on build-host, give maintainer a strong password, and save the credential on build-host.
.DESCRIPTION
  Run from build-host (any directory). Sends remote\setup-rdp-remote.ps1 to build-host over ssh (key auth):
  fDenyTSConnections=0, NLA on, 'Remote Desktop' firewall group enabled for LocalSubnet only,
  hardware-GPU-for-RDP policy, TermService automatic+running, maintainer's password set.
  On first run (or -RotatePassword) a random 24-char password is generated, stored with
  cmdkey (TERMSRV/<HostAddress>) and a DPAPI-protected file ~\.build-host-maintainer-rdp.xml (only this Windows
  user on this PC can decrypt it). The password is never printed or logged.
  Idempotent: later runs re-apply the settings and keep the existing password.
  Exit codes: 0 OK, 1 prerequisite missing, 2 step failed.
.PARAMETER DryRun
  Change nothing on build-host or build-host; describe what would happen.
.PARAMETER RotatePassword
  Generate and set a new maintainer password even if one is already saved.
.PARAMETER HostName
  ssh alias or address of build-host (default: build-host).
#>
[CmdletBinding()]
param([switch]$DryRun, [switch]$RotatePassword, [string]$HostName)
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\lib\owner-run.ps1')
. (Join-Path $PSScriptRoot 'rig.ps1')
Initialize-OwnerRun 'setup-rdp'
$rig = Import-Rig
if (-not $HostName) { $HostName = $rig.HostName }
Write-Log "setup-rdp ($(if ($DryRun) {'dry run'} else {'execute'})). Repo: $script:RepoRoot"
$ssh = Find-Tool 'ssh'; if (-not $ssh) { Complete-OwnerRun 1 'ssh not found' }
$store = Join-Path $env:USERPROFILE '.build-host-maintainer-rdp.xml'
$have = Test-Path $store
$newPw = (-not $have) -or $RotatePassword
$pwPlain = $null
if ($newPw) {
  $chars = [char[]]'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789'
  $bytes = New-Object byte[] 24; [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
  $pwPlain = -join ($bytes | % { $chars[$_ % $chars.Length] })
  Add-LogSecret $pwPlain
  Write-Log 'A new maintainer password will be generated.'
} else { Write-Log "Keeping the saved maintainer password ($store)." }
$scp = Find-Tool 'scp'; if (-not $scp) { Complete-OwnerRun 1 'scp not found' }
$flags = @(); if ($DryRun) { $flags += '-DryRun' }; if ((-not $newPw) -or $DryRun) { $flags += '-NoPassword' }
# The script goes over as a file (an -EncodedCommand line would exceed the 8191-char command-line limit).
$rdir = $rig.RemoteRoot
& $ssh -o BatchMode=yes $HostName "New-Item -ItemType Directory -Force '$rdir' | Out-Null" | Out-Null
& $scp -q -o BatchMode=yes (Join-Path $PSScriptRoot 'remote\setup-rdp-remote.ps1') "${HostName}:$($rig.RemoteRootScp)/setup-rdp-remote.ps1"
& $scp -q -o BatchMode=yes (Join-Path $PSScriptRoot 'rig.config.psd1') "${HostName}:$($rig.RemoteRootScp)/rig.config.psd1"
if ($LASTEXITCODE -ne 0) { Complete-OwnerRun 2 'scp of setup-rdp-remote.ps1 failed' }
$stdin = if ($newPw -and -not $DryRun) { $pwPlain } else { '' }
try {
  $out = $stdin | & $ssh -o BatchMode=yes $HostName "powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $rdir\setup-rdp-remote.ps1 $($flags -join ' ')" 2>&1
  $code = $LASTEXITCODE
  $out | % { Write-Log ([string]$_) }
} catch { Complete-OwnerRun 2 $_.Exception.Message }
if ($code -ne 0) { Complete-OwnerRun 2 "remote step failed (ssh exit $code)" }
if ($newPw -and -not $DryRun) {
  $sec = ConvertTo-SecureString $pwPlain -AsPlainText -Force
  $sec | Export-Clixml -Path $store
  & cmdkey /generic:TERMSRV/$($rig.HostAddress) /user:$($rig.ComputerName)\$($rig.DavidUser) /pass:$pwPlain | Out-Null
  Write-Log "Saved: cmdkey TERMSRV/$($rig.HostAddress) ($($rig.ComputerName)$($rig.DavidUser)) and DPAPI file $store"
}
Complete-OwnerRun 0

