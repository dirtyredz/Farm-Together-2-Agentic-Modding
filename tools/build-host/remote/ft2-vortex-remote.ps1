<#
.SYNOPSIS
  ON build-host: the VORTEX INSTALL operation - run the FT2 Vortex pack installer as maintainer, time-sharing the console with cd-ci.
.DESCRIPTION
  Called by tools/build-host/run-vortex-install.ps1 over ssh (via operation-run.ps1). Supplies the pack checks and the
  fixed ft2-vortex-session.ps1 task action to Invoke-AnuConsoleSession (console-session.ps1), which owns the CI
  wait, the console switch and the verified hand-back. Never prepares Steam and never launches the game.
  The pack must already be at PackDir: tools/build-host/deploy-pack.ps1 puts it there. Output: runs\<RunId>\.
  Deadlines: the installer subprocess gets InstallTimeoutSeconds; the console session InstallTimeoutSeconds + 180.
  Exit codes: 0 ok; 1 invalid input / pack or game missing; 3 CI busy past timeout or another FT2 operation
  running; 4 no maintainer session; 5 maintainer session locked; 6 HAND-BACK FAILED; 7 acquisition / install failed or timed out.
.PARAMETER RunId                 Output folder name under <RemoteRoot>\runs (new, one safe folder name).
.PARAMETER WaitMinutes           Max minutes to wait for CI idle (default 30; 0 = check once).
.PARAMETER GameDir               Game folder (default: GameDir in rig.config.psd1).
.PARAMETER PackDir               Deployed pack folder (default: <RemoteRoot>\pack).
.PARAMETER SkipNexus             Pass -SkipNexus to the pack installer (local zips only).
.PARAMETER InstallTimeoutSeconds Installer subprocess deadline (default 900).
.PARAMETER DryRun                Checks only; switch nothing, register nothing, launch nothing.
#>
param([Parameter(Mandatory)][string]$RunId, [ValidateRange(0, 1440)][int]$WaitMinutes = 30, [string]$GameDir,
  [string]$PackDir, [switch]$SkipNexus, [ValidateRange(1, 86400)][int]$InstallTimeoutSeconds = 900, [switch]$DryRun)
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
. (Join-Path $root 'rig-config.ps1')
. (Join-Path $root 'sessions.ps1')
. (Join-Path $root 'console-session.ps1')
$rig = Import-RigConfig (Join-Path $root 'rig.config.psd1')
if (-not $GameDir) { $GameDir = $rig.GameDir }
if (-not $PackDir) { $PackDir = Join-Path $rig.RemoteRoot 'pack' }
$session = Join-Path $root 'ft2-vortex-session.ps1'

function Get-VortexSessionArgs([string]$OutDir) {
  $a = "-NoProfile -ExecutionPolicy Bypass -File $(ConvertTo-AnuTaskArgument $session) -OutDir $(ConvertTo-AnuTaskArgument $OutDir) " +
    "-GameDir $(ConvertTo-AnuTaskArgument $GameDir) -PackDir $(ConvertTo-AnuTaskArgument $PackDir) -InstallTimeoutSeconds $InstallTimeoutSeconds"
  if ($SkipNexus) { $a += ' -SkipNexus' }
  $a
}
$check = {
  param($OutDir)
  & $session -OutDir $OutDir -GameDir $GameDir -PackDir $PackDir -InstallTimeoutSeconds $InstallTimeoutSeconds -SkipNexus:$SkipNexus -DryRun | ForEach-Object { Write-AnuRunLog "check: $_" }
  if ($LASTEXITCODE -ne 0) { Write-AnuRunLog "FAILED: pack checks (exit $LASTEXITCODE; run tools\build-host\deploy-pack.ps1 first if the pack is missing)"; return 1 }
  0
}
$action = { param($OutDir) New-ScheduledTaskAction -Execute 'powershell.exe' -Argument (Get-VortexSessionArgs $OutDir) }
$code = Invoke-AnuConsoleSession -Rig $rig -RunId $RunId -WaitMinutes $WaitMinutes -TimeoutSeconds ($InstallTimeoutSeconds + 180) -DryRun:$DryRun -CheckOperation $check -CreateSessionAction $action -Root $root
Write-AnuRunLog $(if ($code -eq 0) { 'OK (exit 0)' } else { "FAILED (exit $code)" })
exit $code
