<#
.SYNOPSIS
  Copy the build-host-side scripts to G:\farm-together-2-ci\ on build-host and (re)register the three SYSTEM tasks.
.DESCRIPTION
  Run from build-host, any directory. Also installs the README there. Idempotent. Never touches cd-ci,
  its Autologon/tasks, the runner, Plex, E:\ or G:\Work.
  Exit codes: 0 OK, 1 prerequisite missing, 2 failed.
.PARAMETER DryRun   Show what would be copied/registered.
.PARAMETER HostName ssh alias of build-host (default build-host).
#>
[CmdletBinding()]
param([switch]$DryRun, [string]$HostName = 'build-host')
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\lib\owner-run.ps1')
Initialize-OwnerRun 'deploy-build-host'
$ssh = Find-Tool 'ssh'; $scp = Find-Tool 'scp'
if (-not $ssh -or -not $scp) { Complete-OwnerRun 1 'ssh/scp not found' }
$remoteRoot = 'G:\farm-together-2-ci'
$files = 'console-switch.ps1', 'rdp-watcher.ps1', 'ft2-game-session.ps1', 'ft2-test-remote.ps1', 'remote\install-tasks.ps1', 'build-host-README.md'
foreach ($f in $files) { if (-not (Test-Path (Join-Path $PSScriptRoot $f))) { Complete-OwnerRun 1 "missing $f" } }
Write-Log "Deploy to ${HostName}:$remoteRoot ($(if ($DryRun) {'dry run'} else {'execute'})): $($files -join ', ')"
if ($DryRun) { Complete-OwnerRun 0 }
try {
  & $ssh -o BatchMode=yes $HostName "New-Item -ItemType Directory -Force '$remoteRoot\logs','$remoteRoot\runs' | Out-Null" 2>&1 | ForEach-Object { Write-Log "$_" }
  foreach ($f in $files) {
    $dest = if ($f -eq 'build-host-README.md') { 'README.md' } else { Split-Path $f -Leaf }
    & $scp -q -o BatchMode=yes (Join-Path $PSScriptRoot $f) "${HostName}:/G:/farm-together-2-ci/$dest"
    if ($LASTEXITCODE -ne 0) { Complete-OwnerRun 2 "scp $f failed" }
  }
  & $ssh -o BatchMode=yes $HostName "powershell -NoProfile -ExecutionPolicy Bypass -File $remoteRoot\install-tasks.ps1" 2>&1 | ForEach-Object { Write-Log "$_" }
  if ($LASTEXITCODE -ne 0) { Complete-OwnerRun 2 'install-tasks failed' }
} catch { Complete-OwnerRun 2 $_.Exception.Message }
Complete-OwnerRun 0
