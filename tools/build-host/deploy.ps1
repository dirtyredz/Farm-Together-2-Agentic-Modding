<#
.SYNOPSIS
  Copy remote\*, rig.config.psd1 and bepinex-loader.json (the "loader" spec of scripts/setup/ft2-pack.json) to the build-host deploy root and (re)register the five FT2 tasks.
.DESCRIPTION
  Run from build-host, any directory. Flattens tools\build-host\remote\* plus rig.config.psd1 into RemoteRoot
  (rig.config.psd1) on build-host, installs build-host-README.md there as README.md, then runs install-tasks.ps1.
  Idempotent. Never touches cd-ci, its Autologon/tasks, the runner, Plex, E:\ or G:\Work.
  Exit codes: 0 OK, 1 prerequisite missing, 2 failed.
.PARAMETER DryRun   Show what would be copied/registered.
.PARAMETER HostName ssh alias of build-host (default: HostName in rig.config.psd1).
#>
[CmdletBinding()]
param([switch]$DryRun, [string]$HostName)
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\lib\owner-run.ps1')
. (Join-Path $PSScriptRoot 'rig.ps1')
Initialize-OwnerRun 'deploy-build-host'
$rig = Import-Rig
if (-not $HostName) { $HostName = $rig.HostName }
$ssh = Find-Tool 'ssh'; $scp = Find-Tool 'scp'
if (-not $ssh -or -not $scp) { Complete-OwnerRun 1 'ssh/scp not found' }
$remoteRoot = $rig.RemoteRoot
$files = @(Get-ChildItem (Join-Path $PSScriptRoot 'remote') -File | Where-Object { $_.Name -ne 'setup-rdp-remote.ps1' }) +
  @(Get-Item (Join-Path $PSScriptRoot 'rig.config.psd1'))
if (-not $files) { Complete-OwnerRun 1 'nothing to deploy' }
Write-Log "Deploy to ${HostName}:$remoteRoot ($(if ($DryRun) {'dry run'} else {'execute'})): $($files.Name -join ', '), bepinex-loader.json (from scripts/setup/ft2-pack.json)"
$null = Export-LoaderSpec   # fail early if the manifest loader spec is incomplete
if ($DryRun) { Complete-OwnerRun 0 }
try {
  & $ssh -o BatchMode=yes -o WarnWeakCrypto=no $HostName "New-Item -ItemType Directory -Force '$remoteRoot\logs','$remoteRoot\runs' | Out-Null" 2>&1 | ForEach-Object { Write-Log "$_" }
  foreach ($f in $files) {
    $dest = if ($f.Name -eq 'build-host-README.md') { 'README.md' } else { $f.Name }
    & $scp -q -o BatchMode=yes -o WarnWeakCrypto=no $f.FullName "${HostName}:$($rig.RemoteRootScp)/$dest"
    if ($LASTEXITCODE -ne 0) { Complete-OwnerRun 2 "scp $($f.Name) failed" }
  }
  & $scp -q -o BatchMode=yes -o WarnWeakCrypto=no (Export-LoaderSpec) "${HostName}:$($rig.RemoteRootScp)/bepinex-loader.json"
  if ($LASTEXITCODE -ne 0) { Complete-OwnerRun 2 'scp bepinex-loader.json failed' }
  & $ssh -o BatchMode=yes -o WarnWeakCrypto=no $HostName "powershell -NoProfile -ExecutionPolicy Bypass -File $remoteRoot\install-tasks.ps1" 2>&1 | ForEach-Object { Write-Log "$_" }
  if ($LASTEXITCODE -ne 0) { Complete-OwnerRun 2 'install-tasks failed' }
} catch { Complete-OwnerRun 2 $_.Exception.Message }
Complete-OwnerRun 0
