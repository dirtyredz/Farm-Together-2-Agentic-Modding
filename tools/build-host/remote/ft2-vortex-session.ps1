<#
.SYNOPSIS
  ON build-host, inside maintainer's interactive session (started by ft2-test-remote.ps1 as a scheduled task as
  maintainer): run the FT2 Vortex pack installer from <RemoteRoot>\pack, then capture evidence.
.DESCRIPTION
  Does NOT launch the game. Leaves Vortex running (it is maintainer's app). Writes into OutDir:
  session.log, install.log (the pack script's output), screenshot.png, vortex-tail.log,
  evidence.txt (deployment json + plugins folder listing with link flags), done.flag (ok|error).
.PARAMETER OutDir   Evidence folder.
.PARAMETER GameDir  Game folder (passed to the pack script).
.PARAMETER Seconds  Unused; accepted because the session contract passes it.
.PARAMETER PackDir  Pack folder on build-host (default <RemoteRoot>\pack).
.PARAMETER SkipNexus Pass -SkipNexus to the pack script.
#>
param([Parameter(Mandatory)][string]$OutDir, [string]$GameDir, [int]$Seconds = 0, [string]$PackDir, [switch]$SkipNexus)
$ErrorActionPreference = 'Stop'
$rig = Import-PowerShellDataFile (Join-Path $PSScriptRoot 'rig.config.psd1')
if (-not $GameDir) { $GameDir = $rig.GameDir }
if (-not $PackDir) { $PackDir = Join-Path $PSScriptRoot 'pack' }
New-Item -ItemType Directory $OutDir -Force | Out-Null
$sl = Join-Path $OutDir 'session.log'
function Log($m) { Add-Content $sl ("{0} {1}" -f (Get-Date -Format 'HH:mm:ss'), $m) }
$ok = $false
try {
  $a = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $PackDir 'install-ft2-vortex-pack.ps1'), '-PackDir', $PackDir, '-GameDir', $GameDir)
  if ($SkipNexus) { $a += '-SkipNexus' }
  Log "running pack script as $env:USERNAME"
  $p = Start-Process powershell.exe -ArgumentList ($a | % { if ($_ -match '\s') { '"' + $_ + '"' } else { $_ } }) -PassThru -WindowStyle Hidden -RedirectStandardOutput (Join-Path $OutDir 'install.log') -RedirectStandardError (Join-Path $OutDir 'install.err')
  # Not Start-Process -Wait: that also waits for Vortex, which the pack script leaves running.
  $null = $p.Handle; if (-not $p.WaitForExit(900000)) { $p.Kill(); throw 'pack script timed out' }
  Log "pack script exit $($p.ExitCode)"
  Start-Sleep 5
  Add-Type -AssemblyName System.Windows.Forms, System.Drawing
  $b = [Windows.Forms.SystemInformation]::VirtualScreen
  $bmp = New-Object Drawing.Bitmap $b.Width, $b.Height
  [Drawing.Graphics]::FromImage($bmp).CopyFromScreen($b.Location, [Drawing.Point]::Empty, $b.Size)
  $bmp.Save((Join-Path $OutDir 'screenshot.png'), [Drawing.Imaging.ImageFormat]::Png)
  Log 'screenshot saved'
  $ok = ($p.ExitCode -eq 0)
} catch { Log "ERROR: $($_.Exception.Message)" }
finally {
  $ev = Join-Path $OutDir 'evidence.txt'
  $pl = Join-Path $GameDir 'BepInEx\plugins'
  Get-ChildItem $pl -Recurse -File -Force -EA SilentlyContinue | % { "{0}  link={1}  target={2}" -f $_.FullName.Substring($GameDir.Length), [bool]($_.Attributes -band 'ReparsePoint'), $_.Target } | Set-Content $ev
  Add-Content $ev '--- deployment manifests'
  Get-ChildItem $GameDir -Filter 'vortex.deployment*.json' -File -Recurse -Depth 3 -EA SilentlyContinue | % { Add-Content $ev $_.FullName; Add-Content $ev (Get-Content $_.FullName -Raw) }
  $vl = Join-Path $env:APPDATA 'Vortex\vortex.log'
  if (Test-Path $vl) { Get-Content $vl -Tail 400 | Set-Content (Join-Path $OutDir 'vortex-tail.log') }
  Set-Content (Join-Path $OutDir 'done.flag') $(if ($ok) { 'ok' } else { 'error' })
}
