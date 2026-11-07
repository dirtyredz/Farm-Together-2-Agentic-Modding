<#
.SYNOPSIS
  ON build-host: one unattended Farm Together 2 test run, time-sharing the console with cd-ci.
.DESCRIPTION
  Called by scripts\build-host\run-test.ps1 over ssh. Steps: wait for CI idle (no Runner.Worker) ->
  confirm maintainer has an unlocked session -> console to maintainer -> game-session task as maintainer ->
  ALWAYS hand the console back to cd-ci and verify (query session).
  Exit codes: 0 ok; 3 CI busy past timeout; 4 no maintainer session; 5 maintainer session locked;
  6 HAND-BACK FAILED (cd-ci not Active on console; logged as FAILED); 7 game session failed/timed out.
.PARAMETER RunId  Output folder name under G:\farm-together-2-ci\runs.
.PARAMETER DryRun Do the checks only; switch nothing, launch nothing.
#>
param([Parameter(Mandatory)][string]$RunId, [int]$Seconds = 90, [int]$WaitMinutes = 30, [string]$GameDir = 'G:\SteamLibrary\steamapps\common\Farm Together 2', [switch]$DryRun)
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$out = Join-Path $root "runs\$RunId"; New-Item -ItemType Directory $out -Force | Out-Null
$rl = Join-Path $out 'run.log'
function Log($m) { $l = "{0} {1}" -f (Get-Date -Format 'HH:mm:ss'), $m; Add-Content $rl $l; Write-Output $l }
function Sessions { foreach ($l in (& query.exe session 2>$null)) { if ($l -match '(\S+)\s+(\d+)\s+(Active|Disc|Conn\w*)\s*$') { [pscustomobject]@{ User = $Matches[1]; Id = [int]$Matches[2]; State = $Matches[3]; Console = ($l -match '\bconsole\b'); Line = $l.Trim() } } } }
function Wait-Console($user, $sec) { for ($i = 0; $i -lt $sec; $i += 2) { if (@(Sessions) | ? { $_.User -ieq $user -and $_.Console -and $_.State -eq 'Active' }) { return $true }; Start-Sleep 2 }; return $false }
function Run-Task($n) { Start-ScheduledTask -TaskName $n; Start-Sleep 2; for ($i = 0; $i -lt 60 -and (Get-ScheduledTask -TaskName $n).State -eq 'Running'; $i++) { Start-Sleep 1 } }

$code = 0; $switched = $false
try {
  $deadline = (Get-Date).AddMinutes($WaitMinutes)
  while (Get-Process Runner.Worker -EA SilentlyContinue) {
    if ((Get-Date) -gt $deadline) { Log "CI busy (Runner.Worker running) for $WaitMinutes min: giving up"; $code = 3; return }
    Log 'CI job active (Runner.Worker); waiting 30 s'; Start-Sleep 30
  }
  Log 'CI idle (no Runner.Worker)'
  $d = @(Sessions) | ? { $_.User -ieq 'maintainer' } | Select-Object -First 1
  if (-not $d) { Log 'No maintainer session. Sign in once over Remote Desktop (then just close the window, do not sign out).'; $code = 4; return }
  $locked = Get-Process LogonUI,LockApp -EA SilentlyContinue | ? { $_.SessionId -eq $d.Id }
  if ($locked -and $d.State -ne 'Active') { Log "maintainer session $($d.Id) is locked (LockApp/LogonUI present): unlock it once over RDP"; $code = 5; return }
  Log "maintainer session $($d.Id) state $($d.State); cd-ci: $((@(Sessions) | ? { $_.User -ieq 'cd-ci' } | % Line))"
  if ($DryRun) { Log 'dry run: checks passed, nothing switched'; return }
  $switched = $true
  Run-Task 'FT2 Console To maintainer'
  if (-not (Wait-Console 'maintainer' 20)) { Log 'FAILED: maintainer is not Active on console after switch'; $code = 7; return }
  Log 'maintainer on console'
  $gargs = "-NoProfile -ExecutionPolicy Bypass -File `"$root\ft2-game-session.ps1`" -OutDir `"$out`" -GameDir `"$GameDir`" -Seconds $Seconds"
  $act = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument $gargs
  $pr = New-ScheduledTaskPrincipal -UserId 'build-host\maintainer' -LogonType Interactive
  Register-ScheduledTask -TaskName 'FT2 Game Session' -Action $act -Principal $pr -Force | Out-Null
  Start-ScheduledTask -TaskName 'FT2 Game Session'
  $flag = Join-Path $out 'done.flag'
  for ($i = 0; $i -lt ($Seconds + 180) -and -not (Test-Path $flag); $i += 2) { Start-Sleep 2 }
  if (-not (Test-Path $flag)) { Log 'FAILED: game session did not finish in time'; $code = 7 }
  elseif ((Get-Content $flag) -ne 'ok') { Log 'FAILED: game session reported error (see session.log)'; $code = 7 }
  else { Log 'game session ok' }
} catch { Log "FAILED: $($_.Exception.Message)"; $code = 7 }
finally {
  Unregister-ScheduledTask -TaskName 'FT2 Game Session' -Confirm:$false -EA SilentlyContinue
  if ($switched) {
    Run-Task 'FT2 Console To CdCi'
    if (Wait-Console 'cd-ci' 30) { Log 'hand-back verified: cd-ci Active on console' }
    else { Log ('FAILED: HAND-BACK FAILED - cd-ci is not Active on console. query user: ' + ((& query.exe user 2>&1) -join ' | ')); $code = 6 }
  } else { Log 'console not switched; nothing to hand back' }
  exit $code
}
