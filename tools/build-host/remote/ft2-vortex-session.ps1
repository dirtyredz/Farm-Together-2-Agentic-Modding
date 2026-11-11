<#
.SYNOPSIS
  ON build-host, inside maintainer's interactive session (the transient operation task started by ft2-vortex-remote.ps1):
  run the FT2 Vortex pack installer from PackDir, then capture evidence.
.DESCRIPTION
  Does NOT launch the game and does not prepare Steam. Leaves Vortex running (it is maintainer's app).
  Writes into OutDir: session.log, install.log / install.err (the pack script's output), screenshot.png,
  vortex-tail.log, evidence.txt (the pack installer's own exit code, plugins folder listing with link flags,
  deployment json). Completion: done.flag, written last, exactly 'ok' or 'error'. A nonzero installer exit,
  an installer timeout or an evidence failure is 'error' (the console session maps it to operation exit 7).
  Exit codes: 0 done.flag 'ok' (or dry-run checks passed); 1 dry-run checks failed; 7 done.flag 'error'.
.PARAMETER OutDir                Evidence folder.
.PARAMETER GameDir               Game folder (passed to the pack script; default: GameDir in rig.config.psd1).
.PARAMETER PackDir               Pack folder on build-host (default <RemoteRoot>\pack, put there by tools/build-host/deploy-pack.ps1).
.PARAMETER SkipNexus             Pass -SkipNexus to the pack script.
.PARAMETER InstallTimeoutSeconds Deadline for the pack script process (default 900); it is killed past it.
.PARAMETER DryRun                Checks only (pack installer, game folder); writes nothing but session.log, runs nothing.
#>
param([Parameter(Mandatory)][string]$OutDir, [string]$GameDir, [string]$PackDir, [switch]$SkipNexus,
  [ValidateRange(1, 86400)][int]$InstallTimeoutSeconds = 900, [switch]$DryRun)
$ErrorActionPreference = 'Stop'
$rig = Import-PowerShellDataFile (Join-Path $PSScriptRoot 'rig.config.psd1')
if (-not $GameDir) { $GameDir = $rig.GameDir }
if (-not $PackDir) { $PackDir = Join-Path $PSScriptRoot 'pack' }
New-Item -ItemType Directory $OutDir -Force | Out-Null
$sl = Join-Path $OutDir 'session.log'
function Log($m) { $l = "{0} {1}" -f (Get-Date -Format 'HH:mm:ss'), $m; Add-Content $sl $l; if ($DryRun) { Write-Output $l } }
$installer = Join-Path $PackDir 'install-ft2-vortex-pack.ps1'

if ($DryRun) {
  if (-not (Test-Path -LiteralPath $installer -PathType Leaf)) { Log "FAILED: no pack installer at $installer (build the pack, then run tools\build-host\deploy-pack.ps1)"; exit 1 }
  if (-not (Test-Path -LiteralPath $GameDir -PathType Container)) { Log "FAILED: no game folder $GameDir"; exit 1 }
  Log "pack installer $installer; game $GameDir; SkipNexus $([bool]$SkipNexus); timeout $InstallTimeoutSeconds s"
  Log 'dry run: checks passed'; exit 0
}

$ok = $false; $exitText = 'not run'
try {
  $a = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $installer, '-PackDir', $PackDir, '-GameDir', $GameDir)
  if ($SkipNexus) { $a += '-SkipNexus' }
  Log "running pack script as $env:USERNAME (timeout $InstallTimeoutSeconds s)"
  $p = Start-Process powershell.exe -ArgumentList ($a | ForEach-Object { if ($_ -match '\s') { '"' + $_ + '"' } else { $_ } }) -PassThru -WindowStyle Hidden -RedirectStandardOutput (Join-Path $OutDir 'install.log') -RedirectStandardError (Join-Path $OutDir 'install.err')
  # Not Start-Process -Wait: that also waits for Vortex, which the pack script leaves running.
  $null = $p.Handle
  if (-not $p.WaitForExit($InstallTimeoutSeconds * 1000)) { $p.Kill(); $exitText = "timed out after $InstallTimeoutSeconds s (killed)"; throw 'pack script timed out' }
  $exitText = "$($p.ExitCode)"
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
  try {
    $ev = Join-Path $OutDir 'evidence.txt'
    Set-Content -LiteralPath $ev -Value "pack installer exit: $exitText"
    $pl = Join-Path $GameDir 'BepInEx\plugins'
    Get-ChildItem $pl -Recurse -File -Force -ErrorAction SilentlyContinue | ForEach-Object { "{0}  link={1}  target={2}" -f $_.FullName.Substring($GameDir.Length), [bool]($_.Attributes -band 'ReparsePoint'), $_.Target } | Add-Content -LiteralPath $ev
    Add-Content -LiteralPath $ev '--- deployment manifests'
    Get-ChildItem $GameDir -Filter 'vortex.deployment*.json' -File -Recurse -Depth 3 -ErrorAction SilentlyContinue | ForEach-Object { Add-Content $ev $_.FullName; Add-Content $ev (Get-Content $_.FullName -Raw) }
    $vl = Join-Path $env:APPDATA 'Vortex\vortex.log'
    if (Test-Path $vl) { Get-Content $vl -Tail 400 | Set-Content (Join-Path $OutDir 'vortex-tail.log') }
  } catch { Log "ERROR: evidence: $($_.Exception.Message)"; $ok = $false }
  # Completion is signalled last, whatever happened above.
  Set-Content -LiteralPath (Join-Path $OutDir 'done.flag') -Value $(if ($ok) { 'ok' } else { 'error' })
}
exit $(if ($ok) { 0 } else { 7 })
