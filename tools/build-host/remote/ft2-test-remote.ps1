<#
.SYNOPSIS
  ON build-host: one unattended Farm Together 2 test run, time-sharing the console with cd-ci.
.DESCRIPTION
  Called by tools/build-host/run-test.ps1 over ssh. Steps: wait for CI idle (no Runner.Worker) ->
  confirm maintainer has an unlocked session -> console to maintainer -> game-session task as maintainer ->
  ALWAYS hand the console back to cd-ci and verify (query session).
  Exit codes: 0 ok; 3 CI busy past timeout; 4 no maintainer session; 5 maintainer session locked;
  6 HAND-BACK FAILED (cd-ci not Active on console; logged as FAILED); 7 game session failed/timed out.
.PARAMETER RunId  Output folder name under <RemoteRoot>/runs.
.PARAMETER DryRun Do the checks only; switch nothing, launch nothing.
.PARAMETER SessionScript File in this folder that runs as maintainer on the console (default ft2-game-session.ps1; it must take -OutDir -GameDir -Seconds and write done.flag).
.PARAMETER SessionArgs   Extra arguments appended to the session script command line.
#>
param([Parameter(Mandatory)][string]$RunId, [int]$Seconds = 90, [int]$WaitMinutes = 30, [string]$GameDir, [switch]$DryRun,
  [string]$SessionScript = 'ft2-game-session.ps1', [string]$SessionArgs = '')
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
. (Join-Path $root 'rig-config.ps1')
$rig = Import-RigConfig (Join-Path $root 'rig.config.psd1')
. (Join-Path $root 'sessions.ps1')
if (-not $GameDir) { $GameDir = $rig.GameDir }
$maintainer = $rig.DavidUser; $ci = $rig.CiUser; $tk = $rig.Tasks
$out = Join-Path $root "runs\$RunId"; New-Item -ItemType Directory $out -Force | Out-Null
$rl = Join-Path $out 'run.log'
function Log($m) { $l = "{0} {1}" -f (Get-Date -Format 'HH:mm:ss'), $m; Add-Content $rl $l; Write-Output $l }
function Wait-Console($user, $sec) { for ($i = 0; $i -lt $sec; $i += 2) { if (Test-ConsoleOwner $user) { return $true }; Start-Sleep 2 }; return $false }
function Run-Task($n) { Start-ScheduledTask -TaskName $n; Start-Sleep 2; for ($i = 0; $i -lt 60 -and (Get-ScheduledTask -TaskName $n).State -eq 'Running'; $i++) { Start-Sleep 1 } }

$code = 0; $switched = $false
try {
  $deadline = (Get-Date).AddMinutes($WaitMinutes)
  while (Get-Process Runner.Worker -EA SilentlyContinue) {
    if ((Get-Date) -gt $deadline) { Log "CI busy (Runner.Worker running) for $WaitMinutes min: giving up"; $code = 3; return }
    Log 'CI job active (Runner.Worker); waiting 30 s'; Start-Sleep 30
  }
  Log 'CI idle (no Runner.Worker)'
  $d = @(Get-AnuSessions) | ? { $_.User -ieq $maintainer -and $_.Id -gt 0 } | Select-Object -First 1
  if (-not $d) { Log "No $maintainer session. Sign in once over Remote Desktop (then just close the window, do not sign out)."; $code = 4; return }
  $locked = Get-Process LogonUI,LockApp -EA SilentlyContinue | ? { $_.SessionId -eq $d.Id }
  if ($locked -and $d.State -ne 'Active') { Log "$maintainer session $($d.Id) is locked (LockApp/LogonUI present): unlock it once over RDP"; $code = 5; return }
  Log "$maintainer session $($d.Id) state $($d.State); ${ci}: $((@(Get-AnuSessions) | ? { $_.User -ieq $ci } | % Line))"
  # Steam started by an earlier modded run (cmdline steam://run/<appid>) can carry Doorstop's env into every game it launches.
  $badSteam = @(Get-CimInstance Win32_Process -Filter "Name='steam.exe'" -EA SilentlyContinue | ? { $_.CommandLine -match 'steam://run/2418520' })
  if ($badSteam) { Log "WARN: steam.exe PID $($badSteam.ProcessId -join ',') was started with steam://run/2418520; it may suppress BepInEx. Exit Steam from the tray and start it normally (docs/GOTCHAS.md)." }
  # Without steam_appid.txt a direct exe launch makes Steam close and relaunch the game, and BepInEx is lost.
  $appId = Join-Path $GameDir 'steam_appid.txt'
  if (Test-Path -LiteralPath $appId) { Log 'steam_appid.txt present' }
  elseif ($DryRun) { Log "dry run: would write $appId" }
  else { [IO.File]::WriteAllText($appId, '2418520', [Text.Encoding]::ASCII); Log "wrote $appId" }
  if ($DryRun) { Log 'dry run: checks passed, nothing switched'; return }
  $switched = $true
  Run-Task $tk.ToDavid
  if (-not (Wait-Console $maintainer 20)) { Log "FAILED: $maintainer is not Active on console after switch"; $code = 7; return }
  Log "$maintainer on console"
  $gargs = "-NoProfile -ExecutionPolicy Bypass -File `"$root\$SessionScript`" -OutDir `"$out`" -GameDir `"$GameDir`" -Seconds $Seconds $SessionArgs"
  $act = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument $gargs
  $pr = New-ScheduledTaskPrincipal -UserId $rig.DavidAccount -LogonType Interactive
  Register-ScheduledTask -TaskName $tk.GameSession -Action $act -Principal $pr -Force | Out-Null
  Start-ScheduledTask -TaskName $tk.GameSession
  $flag = Join-Path $out 'done.flag'
  for ($i = 0; $i -lt ($Seconds + 180) -and -not (Test-Path $flag); $i += 2) { Start-Sleep 2 }
  if (-not (Test-Path $flag)) { Log 'FAILED: game session did not finish in time'; $code = 7 }
  elseif ((Get-Content $flag) -ne 'ok') { Log 'FAILED: game session reported error (see session.log)'; $code = 7 }
  else { Log 'game session ok' }
} catch { Log "FAILED: $($_.Exception.Message)"; $code = 7 }
finally {
  Unregister-ScheduledTask -TaskName $tk.GameSession -Confirm:$false -EA SilentlyContinue
  if ($switched) {
    Run-Task $tk.ToCdCi
    if (Wait-Console $ci 30) { Log "hand-back verified: $ci Active on console" }
    else { Log ("FAILED: HAND-BACK FAILED - $ci is not Active on console. query user: " + ((& query.exe user 2>&1) -join ' | ')); $code = 6 }
  } else { Log 'console not switched; nothing to hand back' }
  exit $code
}
