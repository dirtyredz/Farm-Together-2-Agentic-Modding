<#
.SYNOPSIS
  ON build-host, inside maintainer's interactive session (the transient operation task started by ft2-test-remote.ps1):
  launch Farm Together 2 from its .exe, wait, capture screenshot + BepInEx log, close the game.
.DESCRIPTION
  Writes steam_appid.txt when missing (only this game operation prepares Steam; without it a direct exe
  launch makes Steam relaunch the game and BepInEx is lost). Completion: done.flag in OutDir, written last,
  after evidence and cleanup, containing exactly 'ok' or 'error' (any evidence failure = 'error').
  Exit codes: 0 done.flag 'ok' (or dry-run checks passed); 1 dry-run checks failed; 7 done.flag 'error'.
.PARAMETER OutDir   Folder for screenshot.png, LogOutput.log, session.log, done.flag.
.PARAMETER GameDir  Game install folder (default: GameDir in rig.config.psd1).
.PARAMETER Seconds  How long to let the game run before capturing (default 90).
.PARAMETER DryRun   Checks only (game exe present, steam_appid.txt state); writes nothing but session.log, launches nothing.
#>
param([Parameter(Mandatory)][string]$OutDir, [string]$GameDir, [ValidateRange(1, 86400)][int]$Seconds = 90, [switch]$DryRun)
$ErrorActionPreference = 'Stop'
$rig = Import-PowerShellDataFile (Join-Path $PSScriptRoot 'rig.config.psd1')
if (-not $GameDir) { $GameDir = $rig.GameDir }
New-Item -ItemType Directory $OutDir -Force | Out-Null
$sl = Join-Path $OutDir 'session.log'
function Log($m) { $l = "{0} {1}" -f (Get-Date -Format 'HH:mm:ss'), $m; Add-Content $sl $l; if ($DryRun) { Write-Output $l } }
function Get-GameExe {
  Get-ChildItem -LiteralPath $GameDir -Filter *.exe -File -ErrorAction Stop | Where-Object { $_.Name -notmatch 'UnityCrashHandler|unins|BepInEx' } | Select-Object -First 1
}
$appId = Join-Path $GameDir 'steam_appid.txt'

if ($DryRun) {
  try {
    $exe = Get-GameExe
    if (-not $exe) { Log "FAILED: no game exe in $GameDir"; exit 1 }
    Log "game exe $($exe.FullName)"
    if (Test-Path -LiteralPath $appId) { Log 'steam_appid.txt present' } else { Log "the session would write $appId" }
    Log 'dry run: checks passed'; exit 0
  } catch { Log "FAILED: $($_.Exception.Message)"; exit 1 }
}

$game = $null; $ok = $false
# FarmTogether2.exe can relaunch itself, so match every live process by full path under GameDir.
function Get-GameProcs {
  $root = ([IO.Path]::GetFullPath($GameDir)).TrimEnd('\') + '\'
  @(Get-Process -ErrorAction SilentlyContinue | Where-Object { try { $_.Path -and $_.Path.StartsWith($root, 'OrdinalIgnoreCase') } catch { $false } })
}
try {
  $exe = Get-GameExe
  if (-not $exe) { throw "no game exe in $GameDir" }
  if (Test-Path -LiteralPath $appId) { Log 'steam_appid.txt present' }
  else { [IO.File]::WriteAllText($appId, '2418520', [Text.Encoding]::ASCII); Log "wrote $appId" }
  Log "launching $($exe.FullName)"
  $game = Start-Process $exe.FullName -WorkingDirectory $GameDir -PassThru
  try { $game.PriorityClass = 'BelowNormal' } catch { Log "priority: $_" }
  Start-Sleep -Seconds $Seconds
  if ($game.HasExited) {
    $code = $game.ExitCode; $re = $null
    for ($i = 0; $i -lt 10 -and -not $re; $i++) { $re = Get-GameProcs | Select-Object -First 1; if (-not $re) { Start-Sleep 1 } }
    if ($re) { Log "first process exited (code $code); following relaunched PID $($re.Id)"; $game = $re }
    else { Log "game exited early, code $code" }
  }
  Add-Type -AssemblyName System.Windows.Forms, System.Drawing
  $b = [Windows.Forms.SystemInformation]::VirtualScreen
  $bmp = New-Object Drawing.Bitmap $b.Width, $b.Height
  [Drawing.Graphics]::FromImage($bmp).CopyFromScreen($b.Location, [Drawing.Point]::Empty, $b.Size)
  $bmp.Save((Join-Path $OutDir 'screenshot.png'), [Drawing.Imaging.ImageFormat]::Png)
  Log 'screenshot saved'
  $ok = $true
} catch { Log "ERROR: $($_.Exception.Message)" }
finally {
  try {
    $bl = Join-Path $GameDir 'BepInEx\LogOutput.log'
    if (Test-Path $bl) { Copy-Item $bl $OutDir -Force; Log 'BepInEx log copied' } else { Log "WARN: no $bl" }
  } catch { Log "ERROR: evidence: $($_.Exception.Message)"; $ok = $false }
  try {
    if ($game -and -not $game.HasExited) { $null = $game.CloseMainWindow(); Start-Sleep 5; if (-not $game.HasExited) { $game.Kill() } }
    Log 'game closed'
    $left = Get-GameProcs
    if ($left) {
      foreach ($p in $left) { Log "sweep: stopping leftover $($p.ProcessName) PID $($p.Id)"; try { $p.Kill() } catch { Log "sweep: kill PID $($p.Id) failed: $_" } }
      for ($i = 0; $i -lt 15 -and (Get-GameProcs); $i++) { Start-Sleep 1 }
      $still = Get-GameProcs
      if ($still) { Log "sweep: STILL ALIVE PID $(($still | ForEach-Object Id) -join ',')" } else { Log "sweep: all gone ($(($left | ForEach-Object Id) -join ','))" }
    } else { Log 'sweep: no leftover game process' }
  } catch { Log "ERROR: cleanup: $($_.Exception.Message)"; $ok = $false }
  # Completion is signalled last, whatever happened above.
  Set-Content -LiteralPath (Join-Path $OutDir 'done.flag') -Value $(if ($ok) { 'ok' } else { 'error' })
}
exit $(if ($ok) { 0 } else { 7 })
