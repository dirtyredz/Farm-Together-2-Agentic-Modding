<#
.SYNOPSIS
  Run the FT2 Vortex pack installer on build-host as maintainer (unattended) and pull the evidence back to build-host.
.DESCRIPTION
  Run from build-host (any directory). Runs the Vortex-install operation (operation-run.ps1 -> build-host
  ft2-vortex-remote.ps1): waits for CI idle, takes the console for maintainer, runs
  <PackDir>\install-ft2-vortex-pack.ps1 as maintainer, captures a screenshot, evidence.txt (installer exit code,
  BepInEx\plugins listing with link flags, Vortex deployment json) and a Vortex log tail, and ALWAYS hands the
  console back to cd-ci and verifies it. Never launches the game. Results: <repo>\.tmp\vortex-installs\<RunId>\.
  Prerequisite, never done silently here: build the pack (scripts\setup\build-ft2-pack.ps1), then
  tools\build-host\deploy-pack.ps1 copies it to <RemoteRoot>\pack. The remote scripts must be deployed (tools\build-host\deploy.ps1).
  Exit codes: 0 OK; 1 prerequisite missing (pack not deployed, scripts not deployed) / invalid input; 2 ssh/copy
  failure; 3 CI busy past timeout or another FT2 operation running; 4 no maintainer session; 5 maintainer session locked;
  6 HAND-BACK FAILED (cd-ci not Active on console); 7 install failed (installer nonzero exit) or timed out.
.PARAMETER DryRun                Run only the checks on build-host (CI idle? maintainer session? pack deployed?). Switches nothing.
.PARAMETER PackDir               Pack folder on build-host (default: <RemoteRoot>\pack).
.PARAMETER SkipNexus             Install the local zips only (no nxm:// downloads).
.PARAMETER InstallTimeoutSeconds Deadline for the pack installer on build-host (default 900).
.PARAMETER WaitMinutes           Max minutes to wait for a CI job to finish (default 30; 0 = check once).
.PARAMETER GameDir               Game folder on build-host (default: GameDir in rig.config.psd1).
.PARAMETER HostName              ssh alias of build-host (default: HostName in rig.config.psd1).
#>
[CmdletBinding()]
param([switch]$DryRun, [string]$PackDir, [switch]$SkipNexus, [ValidateRange(1, 86400)][int]$InstallTimeoutSeconds = 900,
  [ValidateRange(0, 1440)][int]$WaitMinutes = 30, [string]$GameDir, [string]$HostName)
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\lib\owner-run.ps1')
. (Join-Path $PSScriptRoot 'rig.ps1')
. (Join-Path $PSScriptRoot 'operation-run.ps1')
Initialize-OwnerRun 'run-vortex-install'
$code = Invoke-AnuOperation -VortexInstall -PackDir $PackDir -SkipNexus:$SkipNexus -InstallTimeoutSeconds $InstallTimeoutSeconds -WaitMinutes $WaitMinutes -GameDir $GameDir -HostName $HostName -DryRun:$DryRun
Complete-OwnerRun $code
