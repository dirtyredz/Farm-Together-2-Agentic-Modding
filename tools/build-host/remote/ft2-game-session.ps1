<#
.SYNOPSIS
  ON build-host, inside maintainer's interactive session (started by a scheduled task as maintainer): launch Farm
  Together 2 from its .exe, wait, capture screenshot + BepInEx log, close the game.
.PARAMETER OutDir   Folder for screenshot.png, LogOutput.log, session.log, done.flag.
.PARAMETER GameDir  Game install folder (default: GameDir in rig.config.psd1).
.PARAMETER Seconds  How long to let the game run before capturing (default 90).
#>
param([Parameter(Mandatory)][string]$OutDir, [string]$GameDir, [int]$Seconds = 90)
$ErrorActionPreference = 'Stop'
$rig = Import-PowerShellDataFile (Join-Path $PSScriptRoot 'rig.config.psd1')
if (-not $GameDir) { $GameDir = $rig.GameDir }
New-Item -ItemType Directory $OutDir -Force | Out-Null
$sl = Join-Path $OutDir 'session.log'
function Log($m) { Add-Content $sl ("{0} {1}" -f (Get-Date -Format 'HH:mm:ss'), $m) }
$game = $null; $ok = $false
# FarmTogether2.exe can relaunch itself, so match every live process by full path under GameDir.
function Get-GameProcs {
  $root = ([IO.Path]::GetFullPath($GameDir)).TrimEnd('\') + '\'
  @(Get-Process -EA SilentlyContinue | ? { try { $_.Path -and $_.Path.StartsWith($root, 'OrdinalIgnoreCase') } catch { $false } })
}
try {
  $exe = Get-ChildItem $GameDir -Filter *.exe -File -EA Stop | ? { $_.Name -notmatch 'UnityCrashHandler|unins|BepInEx' } | Select-Object -First 1
  if (-not $exe) { throw "no game exe in $GameDir" }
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
  $bl = Join-Path $GameDir 'BepInEx\LogOutput.log'
  if (Test-Path $bl) { Copy-Item $bl $OutDir -Force; Log 'BepInEx log copied' } else { Log "WARN: no $bl" }
  if ($game -and -not $game.HasExited) { $null = $game.CloseMainWindow(); Start-Sleep 5; if (-not $game.HasExited) { $game.Kill() } }
  Log 'game closed'
  $left = Get-GameProcs
  if ($left) {
    foreach ($p in $left) { Log "sweep: stopping leftover $($p.ProcessName) PID $($p.Id)"; try { $p.Kill() } catch { Log "sweep: kill PID $($p.Id) failed: $_" } }
    for ($i = 0; $i -lt 15 -and (Get-GameProcs); $i++) { Start-Sleep 1 }
    $still = Get-GameProcs
    if ($still) { Log "sweep: STILL ALIVE PID $(($still | % Id) -join ',')" } else { Log "sweep: all gone ($(($left | % Id) -join ','))" }
  } else { Log 'sweep: no leftover game process' }
  Set-Content (Join-Path $OutDir 'done.flag') $(if ($ok) { 'ok' } else { 'error' })
}
