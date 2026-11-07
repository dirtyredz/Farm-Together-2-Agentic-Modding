<#
.SYNOPSIS
  ON build-host: move the physical console to another user's session with tscon (needs SYSTEM).
.DESCRIPTION
  Deployed to G:\farm-together-2-ci\ and run by the SYSTEM scheduled tasks
  'FT2 Console Handback' (fires when maintainer's session disconnects), 'FT2 Console To maintainer'
  and 'FT2 Console To CdCi' (started by run-test). Only ever tscon's sessions; it never touches
  cd-ci's account, Autologon, tasks or the runner.
  After switching it verifies with 'query user' that the target user is Active on the console and
  writes the result to G:\farm-together-2-ci\logs\console-switch.log (line contains FAILED if not).
  Exit codes: 0 target Active on console (or skipped by guard), 1 no such session, 2 switch failed.
.PARAMETER User
  User whose session becomes the console (cd-ci or maintainer).
.PARAMETER SkipIfActive
  Guard: do nothing if this user has an Active session (used by the disconnect trigger so a
  reconnecting maintainer is never kicked off).
.PARAMETER DelaySeconds
  Wait before acting so the disconnect settles (default 3).
#>
param([string]$User, [string]$SkipIfActive, [string]$DisconnectUser, [int]$DelaySeconds = 3)
$ErrorActionPreference = 'Stop'
$logDir = Join-Path $PSScriptRoot 'logs'; New-Item -ItemType Directory $logDir -Force | Out-Null
$log = Join-Path $logDir 'console-switch.log'
function Log($m) { Add-Content $log ("{0} {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $m) }
function Get-Sessions {
  foreach ($l in (& query.exe session 2>$null)) {
    if ($l -match '(\S+)\s+(\d+)\s+(Active|Disc|Conn\w*|Idle)\s*$') {
      $name = ($l -replace '^[>\s]+', '') -split '\s+' | Select-Object -First 1
      [pscustomobject]@{ User = $Matches[1]; Id = [int]$Matches[2]; State = $Matches[3]; Name = $name; Console = ($l -match '\bconsole\b') }
    }
  }
}
try {
  Start-Sleep -Seconds $DelaySeconds
  $s = @(Get-Sessions)
  if ($SkipIfActive -and ($s | ? { $_.User -ieq $SkipIfActive -and $_.State -eq 'Active' })) { Log "skip: $SkipIfActive is Active"; exit 0 }
  if ($DisconnectUser) {
    $x = $s | ? { $_.User -ieq $DisconnectUser -and $_.State -eq "Active" } | Select-Object -First 1
    if ($x) { Log "tsdiscon $($x.Id) ($DisconnectUser) so an incoming RDP login is not held by the Win10 console-user prompt"; & tsdiscon.exe $x.Id 2>&1 | ForEach-Object { Log "tsdiscon: $_" } } else { Log "disconnect: $DisconnectUser has no Active session" }
    exit 0
  }
  $t = $s | ? { $_.User -ieq $User } | Select-Object -First 1
  if (-not $t) { Log "FAILED: no session for $User"; exit 1 }
  if ($t.Console -and $t.State -eq 'Active') { Log "ok: $User already Active on console"; exit 0 }
  Log "tscon $($t.Id) ($User, $($t.State)) -> console"
  & tscon.exe $t.Id /dest:console 2>&1 | ForEach-Object { Log "tscon: $_" }
  Start-Sleep -Seconds 3
  $v = @(Get-Sessions) | ? { $_.User -ieq $User -and $_.Console -and $_.State -eq 'Active' }
  if ($v) { Log "ok: $User is Active on console"; exit 0 }
  Log ("FAILED: $User is NOT Active on console after tscon. query session: " + ((& query.exe session 2>&1) -join " | "))
  exit 2
} catch { Log "FAILED: $($_.Exception.Message)"; exit 2 }
