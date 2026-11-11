<#
.SYNOPSIS
  Build the FT2 Vortex pack: one folder (and zip) to carry to another PC and run there.
.DESCRIPTION
  Gathers into dist/ft2-pack/: install-ft2-vortex-pack.ps1, Install-FT2-Mods.cmd (double-click launcher),
  README.txt, ft2-pack.json (the manifest: edit scripts/setup/ft2-pack.json to change contents),
  extension/ (FT2 Vortex extension zip), loader/ (BepInEx 6 IL2CPP zip, downloaded and cached under
  .tmp/downloads when missing) and mods/ (our mod zips). Every zip is checked against the manifest's
  SHA-256 (the extension is whichever newest FarmTogether2Vortex-*.zip pack.ps1 built). Also writes
  dist/ft2-pack.zip. Run from any directory. Mods that live in nested repos are read from <workspace>\mods
  (found from the git common dir, so it also works from a linked worktree).
  Exit codes: 0 OK; 1 a source file is missing or fails its SHA-256; 2 download failed.
.PARAMETER DryRun       Resolve and verify every source; write nothing.
.PARAMETER OutDir       Output folder (default: <repo>\dist\ft2-pack).
.PARAMETER ModsRoot     Folder holding the nested mod repos (default: <repo>\mods, else the main checkout's mods).
.PARAMETER ExtensionZip Use this extension zip instead of the newest in mods\FarmTogether2Vortex\dist.
.PARAMETER BepInExZip   Use this BepInEx zip instead of the cached/downloaded one.
#>
[CmdletBinding()]
param([switch]$DryRun, [string]$OutDir, [string]$ModsRoot, [string]$ExtensionZip, [string]$BepInExZip)
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'   # PowerShell 5.1 downloads crawl with the progress bar on
. (Join-Path $PSScriptRoot '..\..\tools\lib\owner-run.ps1')
Initialize-OwnerRun 'build-ft2-pack'
$repo = $script:RepoRoot
if (-not $OutDir) { $OutDir = Join-Path $repo 'dist\ft2-pack' }
if (-not $ModsRoot) {
  $ModsRoot = Join-Path $repo 'mods'
  if (-not (Test-Path -LiteralPath (Join-Path $ModsRoot 'ClickToChoose'))) {
    $common = (& git -C $repo rev-parse --git-common-dir 2>$null)
    if ($common) {
      $gd = if ([IO.Path]::IsPathRooted($common)) { $common } else { Join-Path $repo $common }
      $ModsRoot = Join-Path (Split-Path -Parent ([IO.Path]::GetFullPath($gd))) 'mods'
    }
  }
}
$manifestSrc = Join-Path $PSScriptRoot 'ft2-pack.json'
$m = Get-Content -LiteralPath $manifestSrc -Raw | ConvertFrom-Json
Write-Log "build-ft2-pack ($(if ($DryRun) {'dry run'} else {'execute'})) -> $OutDir ; mods from $ModsRoot"
function Sha([string]$p) { (Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash.ToLowerInvariant() }

# Sources.
if (-not $ExtensionZip) {
  $ExtensionZip = (Get-ChildItem -LiteralPath (Join-Path $ModsRoot 'FarmTogether2Vortex\dist') -Filter 'FarmTogether2Vortex-*.zip' -File -ErrorAction SilentlyContinue | Sort-Object Name | Select-Object -Last 1).FullName
}
if (-not $ExtensionZip -or -not (Test-Path -LiteralPath $ExtensionZip)) { Complete-OwnerRun 1 'no FarmTogether2Vortex-*.zip (run mods\FarmTogether2Vortex\pack.ps1, or pass -ExtensionZip)' }
. (Join-Path $PSScriptRoot 'installer/archive-routing.ps1')
try { $null = Read-Ft2RoutingContract -ExtensionZip $ExtensionZip } catch { Complete-OwnerRun 1 $_.Exception.Message }
if (-not $BepInExZip) {
  $cache = Join-Path $repo '.tmp\downloads'; $BepInExZip = Join-Path $cache $m.loader.file
  if (-not (Test-Path -LiteralPath $BepInExZip)) {
    if ($DryRun) { Write-Log "would download $($m.loader.url)" }
    else {
      New-Item -ItemType Directory -Path $cache -Force | Out-Null
      try { Invoke-WebRequest -Uri $m.loader.url -OutFile $BepInExZip -UseBasicParsing } catch { Complete-OwnerRun 2 "download failed: $($_.Exception.Message)" }
    }
  }
}
if (Test-Path -LiteralPath $BepInExZip) {
  if ((Sha $BepInExZip) -ne $m.loader.sha256) { Complete-OwnerRun 1 "BepInEx zip hash differs from the manifest: $BepInExZip" }
}
$copies = @(@{ From = $ExtensionZip; To = 'extension' }, @{ From = $BepInExZip; To = 'loader'; Name = $m.loader.file })
foreach ($l in @($m.localMods)) {
  $src = Join-Path $ModsRoot ($l.buildFrom -replace '^mods/', '')
  if (-not (Test-Path -LiteralPath $src)) { Complete-OwnerRun 1 "missing $src (build the mod first)" }
  if ((Sha $src) -ne $l.sha256) { Complete-OwnerRun 1 "$($l.name): $src does not match the manifest SHA-256; update scripts/setup/ft2-pack.json" }
  $copies += @{ From = $src; To = 'mods'; Name = $l.file }
}
foreach ($c in $copies) { if ($c.From -and -not (Test-Path -LiteralPath $c.From) -and -not $DryRun) { Complete-OwnerRun 1 "missing $($c.From)" }; Write-Log "source ok: $($c.To) <- $($c.From)" }
if ($DryRun) { Complete-OwnerRun 0 }

# Assemble.
$helperNames = @('run-log', 'pack-input', 'discovery', 'archive-routing', 'destination-plan', 'vortex-process', 'vortex-monitor', 'extension-deploy')
foreach ($name in $helperNames) { if (-not (Test-Path -LiteralPath (Join-Path $PSScriptRoot "installer/$name.ps1"))) { Complete-OwnerRun 1 "missing installer helper $name; restore the source checkout" } }
$OutDir = [IO.Path]::GetFullPath($OutDir)
if ($OutDir -eq [IO.Path]::GetPathRoot($OutDir) -or $repo.StartsWith($OutDir.TrimEnd('\') + '\', [StringComparison]::OrdinalIgnoreCase) -or $OutDir -eq $repo) { Complete-OwnerRun 1 'unsafe output directory' }
if (Test-Path -LiteralPath $OutDir) { Remove-Item -LiteralPath $OutDir -Recurse -Force }
New-Item -ItemType Directory -Path $OutDir -Force | Out-Null
foreach ($c in $copies) {
  $d = Join-Path $OutDir $c.To; New-Item -ItemType Directory -Path $d -Force | Out-Null
  $n = if ($c.ContainsKey('Name')) { $c.Name } else { Split-Path -Leaf $c.From }
  Copy-Item -LiteralPath $c.From -Destination (Join-Path $d $n)
}
New-Item -ItemType Directory -Path (Join-Path $OutDir 'installer') -Force | Out-Null
foreach ($name in $helperNames) { Copy-Item -LiteralPath (Join-Path $PSScriptRoot "installer/$name.ps1") -Destination (Join-Path $OutDir 'installer') }
Copy-Item -LiteralPath $manifestSrc -Destination $OutDir
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'install-ft2-vortex-pack.ps1') -Destination $OutDir
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'Install-FT2-Mods.cmd') -Destination $OutDir
$readme = (Get-Content -LiteralPath (Join-Path $PSScriptRoot 'pack-README.txt') -Raw)
$list = ($m.nexusMods | ForEach-Object { "  - $($_.name) $($_.version)  (Nexus mod $($_.modId))" }) -join "`r`n"
$local = ($m.localMods | ForEach-Object { "  - $($_.name) $($_.version)" }) -join "`r`n"
$readme = $readme.Replace('{{LOCAL_MODS}}', $local).Replace('{{NEXUS_MODS}}', $list).Replace('{{BEPINEX}}', $m.loader.version)
Set-Content -LiteralPath (Join-Path $OutDir 'README.txt') -Value $readme -Encoding UTF8
$zip = Join-Path (Split-Path -Parent $OutDir) 'ft2-pack.zip'
if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip -Force }
Compress-Archive -Path (Join-Path $OutDir '*') -DestinationPath $zip
Write-Log "pack: $OutDir"
Write-Log "zip:  $zip ($([math]::Round((Get-Item $zip).Length / 1MB, 1)) MB, sha256 $(Sha $zip))"
Complete-OwnerRun 0
