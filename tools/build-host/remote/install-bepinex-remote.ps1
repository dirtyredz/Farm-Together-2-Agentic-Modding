<#
.SYNOPSIS
  ON build-host: download the PINNED BepInEx 6 (Unity IL2CPP win-x64) build, verify its SHA-256 and extract it into the game folder.
.DESCRIPTION
  Called by tools/build-host/install-bepinex.ps1 over ssh. The pin is <RemoteRoot>\bepinex-loader.json (version,
  file, url, sha256): the "loader" object of scripts/setup/ft2-pack.json on build-host, the same spec
  build-ft2-pack.ps1 packs, copied here by install-bepinex.ps1 and tools/build-host/deploy.ps1. There is no
  "newest build" lookup; to change the loader, edit ft2-pack.json (version, file, url, sha256) and redeploy.
  The archive is cached under <RemoteRoot>\downloads\ (never the game folder) and re-verified on every run.
  Idempotent: re-extracting the same build over itself is harmless; existing BepInEx\config, plugins and
  interop are left alone (zip only overwrites its own files).
  Exit codes: 0 ok; 1 game folder/exe or loader spec missing; 2 download failed; 3 hash mismatch / bad archive / unpack check failed.
.PARAMETER GameDir  Game folder.
.PARAMETER DryRun   Read the spec and check the game folder; download/extract nothing.
#>
param([string]$GameDir, [switch]$DryRun)
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
. (Join-Path $root 'rig-config.ps1')
$rig = Import-RigConfig (Join-Path $root 'rig.config.psd1')
if (-not $GameDir) { $GameDir = $rig.GameDir }
function Log($m) { Write-Output ("{0} {1}" -f (Get-Date -Format 'HH:mm:ss'), $m) }
try {
  if (-not (Test-Path (Join-Path $GameDir 'GameAssembly.dll'))) { Log "FAILED: no GameAssembly.dll in $GameDir (not an IL2CPP install?)"; exit 1 }
  $specPath = Join-Path $root 'bepinex-loader.json'
  if (-not (Test-Path -LiteralPath $specPath)) { Log "FAILED: $specPath missing (run tools/build-host/deploy.ps1 or install-bepinex.ps1 from build-host)"; exit 1 }
  $spec = Get-Content -LiteralPath $specPath -Raw | ConvertFrom-Json
  foreach ($k in 'version', 'file', 'url', 'sha256') { if (-not $spec.$k) { Log "FAILED: loader spec lacks $k"; exit 1 } }
  Log "pinned loader $($spec.version): $($spec.file)"
  if ($DryRun) { Log "dry run: would verify sha256 $($spec.sha256) and extract into $GameDir"; exit 0 }
  [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
  $dl = Join-Path $rig.RemoteRoot 'downloads'; New-Item -ItemType Directory $dl -Force | Out-Null
  $zip = Join-Path $dl $spec.file
  if (-not (Test-Path $zip)) { Invoke-WebRequest -UseBasicParsing $spec.url -OutFile $zip }
  Log "archive $zip ($((Get-Item $zip).Length) bytes)"
  $actual = (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash.ToLowerInvariant()
  if ($actual -ne $spec.sha256.ToLowerInvariant()) { Log "FAILED: sha256 $actual does not match the pin $($spec.sha256); deleting $zip"; Remove-Item -LiteralPath $zip -Force; exit 3 }
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  $entries = [IO.Compression.ZipFile]::OpenRead($zip).Entries.FullName
  foreach ($need in 'winhttp.dll', 'doorstop_config.ini', 'BepInEx/core/BepInEx.Unity.IL2CPP.dll') {
    if ($entries -notcontains $need) { Log "FAILED: archive lacks $need"; exit 3 }
  }
  Expand-Archive -LiteralPath $zip -DestinationPath $GameDir -Force
  foreach ($must in 'winhttp.dll', 'doorstop_config.ini', 'BepInEx\core\BepInEx.Unity.IL2CPP.dll') {
    if (-not (Test-Path (Join-Path $GameDir $must))) { Log "FAILED: $must missing after extract"; exit 3 }
  }
  Log "extracted $($spec.version) into $GameDir"
} catch { Log "FAILED: $($_.Exception.Message)"; exit 2 }
