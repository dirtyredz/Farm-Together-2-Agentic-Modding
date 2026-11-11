<#
.SYNOPSIS
  ON build-host: the GAME TEST operation - one unattended Farm Together 2 launch, time-sharing the console with cd-ci.
.DESCRIPTION
  Called by tools/build-host/run-test.ps1 over ssh (via operation-run.ps1). Supplies the game checks and the fixed
  ft2-game-session.ps1 task action to Invoke-AnuConsoleSession (console-session.ps1), which owns the CI wait,
  the console switch and the verified hand-back. Output: runs\<RunId>\ (run.log, session.log, evidence, done.flag).
  Completion deadline: Seconds + 180.
  Exit codes: 0 ok; 1 invalid input / game missing; 3 CI busy past timeout or another FT2 operation running;
  4 no maintainer session; 5 maintainer session locked; 6 HAND-BACK FAILED (cd-ci not Active on console);
  7 acquisition / game session failed or timed out.
.PARAMETER RunId       Output folder name under <RemoteRoot>\runs (new, one safe folder name).
.PARAMETER Seconds     Seconds the game runs before capture (default 90).
.PARAMETER WaitMinutes Max minutes to wait for CI idle (default 30; 0 = check once).
.PARAMETER GameDir     Game folder (default: GameDir in rig.config.psd1).
.PARAMETER DryRun      Checks only; switch nothing, register nothing, launch nothing.
#>
param([Parameter(Mandatory)][string]$RunId, [ValidateRange(1, 86400)][int]$Seconds = 90,
  [ValidateRange(0, 1440)][int]$WaitMinutes = 30, [string]$GameDir, [switch]$DryRun)
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
. (Join-Path $root 'rig-config.ps1')
. (Join-Path $root 'sessions.ps1')
. (Join-Path $root 'console-session.ps1')
$rig = Import-RigConfig (Join-Path $root 'rig.config.psd1')
if (-not $GameDir) { $GameDir = $rig.GameDir }
$session = Join-Path $root 'ft2-game-session.ps1'

$check = {
  param($OutDir)
  # Steam started by an earlier modded run (cmdline steam://run/<appid>) can carry Doorstop's env into every game it launches.
  $badSteam = @(Get-CimInstance Win32_Process -Filter "Name='steam.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -match 'steam://run/2418520' })
  if ($badSteam) { Write-AnuRunLog "WARN: steam.exe PID $($badSteam.ProcessId -join ',') was started with steam://run/2418520; it may suppress BepInEx. Exit Steam from the tray and start it normally (docs/GOTCHAS.md)." }
  # The session's own checks (game exe, steam_appid.txt), run read-only here as the ssh user.
  & $session -OutDir $OutDir -GameDir $GameDir -Seconds $Seconds -DryRun | ForEach-Object { Write-AnuRunLog "check: $_" }
  if ($LASTEXITCODE -ne 0) { Write-AnuRunLog "FAILED: game checks (exit $LASTEXITCODE; see session.log)"; return 1 }
  0
}
$action = {
  param($OutDir)
  $a = "-NoProfile -ExecutionPolicy Bypass -File $(ConvertTo-AnuTaskArgument $session) -OutDir $(ConvertTo-AnuTaskArgument $OutDir) -GameDir $(ConvertTo-AnuTaskArgument $GameDir) -Seconds $Seconds"
  New-ScheduledTaskAction -Execute 'powershell.exe' -Argument $a
}
$code = Invoke-AnuConsoleSession -Rig $rig -RunId $RunId -WaitMinutes $WaitMinutes -TimeoutSeconds ($Seconds + 180) -DryRun:$DryRun -CheckOperation $check -CreateSessionAction $action -Root $root
Write-AnuRunLog $(if ($code -eq 0) { 'OK (exit 0)' } else { "FAILED (exit $code)" })
exit $code
