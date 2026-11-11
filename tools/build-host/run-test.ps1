<#
.SYNOPSIS
  Run one unattended Farm Together 2 GAME TEST on build-host and pull the results back to build-host.
.DESCRIPTION
  Run from build-host (any directory). Runs the game-test operation (operation-run.ps1 -> build-host
  ft2-test-remote.ps1): waits for CI idle, takes the console for maintainer, launches the game from its .exe at
  BelowNormal, waits, captures screenshot + BepInEx log, closes the game, and ALWAYS hands the console back
  to cd-ci and verifies it. Results are copied to <repo>\.tmp\test-runs\<RunId>\ (also after a failure).
  Needs the remote scripts deployed (tools\build-host\deploy.ps1). For a Vortex pack install use run-vortex-install.ps1.
  Exit codes: 0 OK; 1 prerequisite missing / invalid input; 2 ssh/copy failure; 3 CI busy past timeout or
  another FT2 operation running; 4 no maintainer session; 5 maintainer session locked; 6 HAND-BACK FAILED (cd-ci not
  Active on console - also a FAILED line in the log); 7 game session failed or timed out.
.PARAMETER DryRun       Run only the checks on build-host (CI idle? maintainer session? game exe?). Switches nothing.
.PARAMETER Seconds      Seconds to let the game run before capturing (default 90).
.PARAMETER WaitMinutes  Max minutes to wait for a CI job to finish (default 30; 0 = check once).
.PARAMETER GameDir      Game folder on build-host (default: GameDir in rig.config.psd1).
.PARAMETER HostName     ssh alias of build-host (default: HostName in rig.config.psd1).
#>
[CmdletBinding()]
param([switch]$DryRun, [ValidateRange(1, 86400)][int]$Seconds = 90, [ValidateRange(0, 1440)][int]$WaitMinutes = 30,
  [string]$GameDir, [string]$HostName)
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\lib\owner-run.ps1')
. (Join-Path $PSScriptRoot 'rig.ps1')
. (Join-Path $PSScriptRoot 'operation-run.ps1')
Initialize-OwnerRun 'run-test'
$code = Invoke-AnuOperation -GameTest -Seconds $Seconds -WaitMinutes $WaitMinutes -GameDir $GameDir -HostName $HostName -DryRun:$DryRun
Complete-OwnerRun $code
