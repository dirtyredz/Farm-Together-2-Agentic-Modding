<#
.SYNOPSIS
  Run one unattended Farm Together 2 test on build-host and pull the results back to build-host.
.DESCRIPTION
  Run from build-host (any directory). Over ssh it runs ft2-test-remote.ps1 from RemoteRoot (rig.config.psd1):
  waits for CI idle, takes the console for maintainer, launches the game from its .exe at BelowNormal,
  waits, captures screenshot + BepInEx log, closes the game, and ALWAYS hands the console back to
  cd-ci and verifies it. Results are copied to <repo>\.tmp\test-runs\<timestamp>\.
  Exit codes: 0 OK; 1 prerequisite missing; 2 ssh/copy failure; 3 CI busy past timeout;
  4 no maintainer session; 5 maintainer session locked; 6 HAND-BACK FAILED (cd-ci not Active on console -
  also a FAILED line in the log); 7 game session failed or timed out.
.PARAMETER DryRun       Run only the checks on build-host (CI idle? maintainer session?). Switches nothing.
.PARAMETER Seconds      Seconds to let the game run before capturing (default 90).
.PARAMETER WaitMinutes  Max minutes to wait for a CI job to finish (default 30).
.PARAMETER GameDir      Game folder on build-host.
.PARAMETER HostName     ssh alias of build-host (default build-host).
.PARAMETER SessionScript Script in RemoteRoot to run as maintainer instead of ft2-game-session.ps1 (e.g. ft2-vortex-session.ps1).
.PARAMETER SessionArgs   Extra arguments for the session script (single-quoted values only).
#>
[CmdletBinding()]
param([switch]$DryRun, [int]$Seconds = 90, [int]$WaitMinutes = 30,
  [string]$GameDir, [string]$HostName,
  [string]$SessionScript, [string]$SessionArgs)
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\lib\owner-run.ps1')
. (Join-Path $PSScriptRoot 'rig.ps1')
Initialize-OwnerRun 'run-test'
$rig = Import-Rig
if (-not $HostName) { $HostName = $rig.HostName }
if (-not $GameDir) { $GameDir = $rig.GameDir }
$ssh = Find-Tool 'ssh'; $scp = Find-Tool 'scp'
if (-not $ssh -or -not $scp) { Complete-OwnerRun 1 'ssh/scp not found' }
$runId = Get-Date -Format 'yyyyMMdd-HHmmss'
$dest = Join-Path $script:RepoRoot ".tmp\test-runs\$runId"
Write-Log "run-test $runId ($(if ($DryRun) {'dry run'} else {'execute'})) on $HostName"
$cmd = "powershell -NoProfile -ExecutionPolicy Bypass -File $($rig.RemoteRoot)/ft2-test-remote.ps1 -RunId $runId -Seconds $Seconds -WaitMinutes $WaitMinutes -GameDir '$GameDir'" + $(if ($SessionScript) { " -SessionScript '$SessionScript'" } else { '' }) + $(if ($SessionArgs) { " -SessionArgs '$($SessionArgs.Replace("'","''"))'" } else { '' }) + $(if ($DryRun) { ' -DryRun' } else { '' }) + '; exit $LASTEXITCODE'
$code = 2
try {
  & $ssh -o BatchMode=yes -o WarnWeakCrypto=no $HostName $cmd 2>&1 | ForEach-Object { Write-Log "$_" }
  $code = $LASTEXITCODE
  New-Item -ItemType Directory $dest -Force | Out-Null
  & $scp -q -r -o BatchMode=yes -o WarnWeakCrypto=no "${HostName}:$($rig.RemoteRootScp)/runs/$runId/*" $dest 2>&1 | ForEach-Object { Write-Log "scp: $_" }
  Write-Log "Results: $dest (remote exit $code)"
} catch { Complete-OwnerRun 2 $_.Exception.Message }
if ($code -eq 6) { Write-Log "WARN: HAND-BACK FAILED. $($rig.CiUser) is not Active on the build-host console; CI jobs will be refused until fixed (see $($rig.RemoteRoot)/logs/console-switch.log)." }
Complete-OwnerRun $code
