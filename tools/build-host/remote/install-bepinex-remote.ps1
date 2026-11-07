<#
.SYNOPSIS
  ON build-host: download BepInEx 6 (bleeding edge, Unity IL2CPP win-x64) and extract it into the game folder.
.DESCRIPTION
  Called by tools/build-host/install-bepinex.ps1 over ssh. The archive is cached under <RemoteRoot>\downloads\
  (never the game folder). Idempotent: re-extracting the same build over itself is harmless; existing
  BepInEx\config, plugins and interop are left alone (zip only overwrites its own files).
  Exit codes: 0 ok; 1 game folder/exe missing; 2 build lookup or download failed; 3 bad archive / unpack check failed.
.PARAMETER GameDir  Game folder.
.PARAMETER Build    Build number (e.g. 793). Default: newest on builds.bepinex.dev.
.PARAMETER DryRun   Resolve the build and check the game folder; download/extract nothing.
#>
param([string]$GameDir, [string]$Build, [switch]$DryRun)
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
. (Join-Path $root 'rig-config.ps1')
$rig = Import-RigConfig (Join-Path $root 'rig.config.psd1')
if (-not $GameDir) { $GameDir = $rig.GameDir }
function Log($m) { Write-Output ("{0} {1}" -f (Get-Date -Format 'HH:mm:ss'), $m) }
try {
  if (-not (Test-Path (Join-Path $GameDir 'GameAssembly.dll'))) { Log "FAILED: no GameAssembly.dll in $GameDir (not an IL2CPP install?)"; exit 1 }
  [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
  $base = 'https://builds.bepinex.dev'
  $page = (Invoke-WebRequest -UseBasicParsing "$base/projects/bepinex_be").Content
  $links = [regex]::Matches($page, '/projects/bepinex_be/(\d+)/(BepInEx-Unity\.IL2CPP-win-x64-[^"]+?\.zip)') |
    ForEach-Object { [pscustomobject]@{ Build = [int]$_.Groups[1].Value; Path = $_.Value } }
  if ($Build) { $pick = $links | ? { $_.Build -eq [int]$Build } | Select-Object -First 1 } else { $pick = $links | Sort-Object Build -Descending | Select-Object -First 1 }
  if (-not $pick) { Log 'FAILED: no IL2CPP win-x64 build found'; exit 2 }
  $name = [Uri]::UnescapeDataString(($pick.Path -split '/')[-1])
  Log "build $($pick.Build): $name"
  if ($DryRun) { Log "dry run: would extract into $GameDir"; exit 0 }
  $dl = Join-Path $rig.RemoteRoot 'downloads'; New-Item -ItemType Directory $dl -Force | Out-Null
  $zip = Join-Path $dl $name
  if (-not (Test-Path $zip)) { Invoke-WebRequest -UseBasicParsing "$base$($pick.Path)" -OutFile $zip }
  Log "archive $zip ($((Get-Item $zip).Length) bytes)"
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  $entries = [IO.Compression.ZipFile]::OpenRead($zip).Entries.FullName
  foreach ($need in 'winhttp.dll', 'doorstop_config.ini', 'BepInEx/core/BepInEx.Unity.IL2CPP.dll') {
    if ($entries -notcontains $need) { Log "FAILED: archive lacks $need"; exit 3 }
  }
  Expand-Archive -LiteralPath $zip -DestinationPath $GameDir -Force
  foreach ($must in 'winhttp.dll', 'doorstop_config.ini', 'BepInEx\core\BepInEx.Unity.IL2CPP.dll') {
    if (-not (Test-Path (Join-Path $GameDir $must))) { Log "FAILED: $must missing after extract"; exit 3 }
  }
  Log "extracted build $($pick.Build) into $GameDir"
} catch { Log "FAILED: $($_.Exception.Message)"; exit 2 }
