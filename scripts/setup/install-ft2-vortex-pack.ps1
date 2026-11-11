<#
.SYNOPSIS
  Set up Farm Together 2 modding on THIS PC through Vortex: the FT2 Vortex extension, BepInEx 6 IL2CPP
  and our mods, all installed as Vortex mods (no manual copying into BepInEx\plugins).
.DESCRIPTION
  Run on the target PC, in the signed-in Windows user's own desktop session (Vortex is a GUI app).
  Needs Vortex and Farm Together 2 (Steam) already installed. It takes everything from a pack folder
  built by scripts/setup/build-ft2-pack.ps1 (this script sits at the pack root; ft2-pack.json lists the
  contents). Steps:
    1. Locate Vortex and the game; verify every pack file against its SHA-256.
    2. Close Vortex if it is running, then replace %APPDATA%\Vortex\plugins\farmtogether2.
    3. Move aside any real (non-symlink) file in the game folder that a pack archive would deliver, so
       Vortex does not stop and ask about it (kept under <game>\_ft2-pack-backup-<stamp>).
    4. Start Vortex with `--game farmtogether2` (discovers and manages the game, no "Manage" click).
    5. Feed each archive to the running Vortex with `--install-archive <path>` (BepInEx first), then the
       Nexus mods in ft2-pack.json as `--install nxm://farmtogether2/mods/<id>/files/<file>` links
       (Premium: Vortex downloads them through the Nexus API without opening a browser).
    6. Wait until every mod is installed and its files are deployed (symlinks + vortex.deployment json).
  Vortex is left running. Re-running is safe: mods already in Vortex's staging folder are skipped.
  Exit codes: 0 OK; 1 prerequisite missing or pack file missing/corrupt; 2 Vortex did not start or
  did not become ready; 3 a mod did not install or deploy in time; 4 could not close Vortex or write
  its plugins folder; 5 the Nexus mods were not installed: Vortex not logged in, or the account is not Premium (BepInEx and the local mods are still installed).
.PARAMETER DryRun        Check and print the plan; close, copy, launch and install nothing.
.PARAMETER PackDir       Pack folder (default: the folder holding this script, else <repo>\dist\ft2-pack).
.PARAMETER VortexExe     Path to Vortex.exe (default: found via the default install folders / registry).
.PARAMETER GameDir       Farm Together 2 folder (default: found via Steam's library list).
.PARAMETER UserDataDir   Vortex data folder (default: %APPDATA%\Vortex). Testing hook: passes --user-data.
.PARAMETER SkipNexus     Do not install the Nexus mods (and do not require a Nexus login).
.PARAMETER TimeoutSeconds Longest wait for any single step (default 240; downloads of the Nexus mods get 3x).
#>
[CmdletBinding()]
param([switch]$DryRun, [string]$PackDir, [string]$VortexExe, [string]$GameDir, [string]$UserDataDir,
  [switch]$SkipNexus, [int]$TimeoutSeconds = 240)
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem

# ---- logging (self-contained: the pack has no repo around it) -------------------------------------
$here = $PSScriptRoot
$helpers = @('run-log', 'pack-input', 'discovery', 'archive-routing', 'destination-plan', 'vortex-process', 'vortex-monitor', 'extension-deploy')
foreach ($helper in $helpers) {
  $path = Join-Path $here "installer/$helper.ps1"
  if (-not (Test-Path -LiteralPath $path)) { Write-Host "FAILED (exit 1): missing helper $path; rebuild the portable pack"; exit 1 }
  . $path
}
$root = Initialize-Ft2PackRun -ScriptDirectory $here -Name 'install-ft2-vortex-pack'

# ---- pack + manifest --------------------------------------------------------------------------------
if (-not $PackDir) {
  $PackDir = if (Test-Path -LiteralPath (Join-Path $here 'ft2-pack.json')) { $here } elseif ($root) { Join-Path $root 'dist\ft2-pack' } else { $here }
}
try {
  $pack = Read-Ft2Pack -PackDir $PackDir -SkipNexus:$SkipNexus
  $extZip = $pack.ExtensionZip; $archives = @($pack.Archives); $nexus = @($pack.Nexus)
  $contract = Read-Ft2RoutingContract -ExtensionZip $extZip.FullName
} catch { Complete-Run 1 $_.Exception.Message }
Write-Log "install-ft2-vortex-pack ($(if ($DryRun) {'dry run'} else {'execute'})) pack: $PackDir"
foreach ($a in $archives) { Write-Log "pack ok: $($a.Name) ($([IO.Path]::GetFileName($a.Path)))" }
Write-Log "pack ok: extension $($extZip.Name)"

# ---- locate Vortex and the game ---------------------------------------------------------------------

if (-not $VortexExe) { $VortexExe = Find-VortexExe }
if (-not $VortexExe -or -not (Test-Path -LiteralPath $VortexExe)) { Complete-Run 1 'Vortex.exe not found. Install Vortex first (or pass -VortexExe).' }
if (-not $GameDir) { $GameDir = Find-GameDir }
if (-not $GameDir -or -not (Test-Path -LiteralPath (Join-Path $GameDir 'FarmTogether2.exe'))) { Complete-Run 1 'Farm Together 2 not found in any Steam library. Install it from Steam first (or pass -GameDir).' }
$dataDir = if ($UserDataDir) { $UserDataDir } else { Join-Path $env:APPDATA 'Vortex' }
$vortexLog = Join-Path $dataDir 'vortex.log'
$pluginsDir = Join-Path $dataDir 'plugins'
$stagingDir = Join-Path $dataDir 'farmtogether2\mods'

Write-Log "Vortex: $VortexExe ; data: $dataDir"
Write-Log "Game:   $GameDir"
Write-Log ("Plan:   extension -> $pluginsDir\farmtogether2; install via Vortex: " + (($archives | ForEach-Object { $_.Name }) -join ', ') + $(if ($nexus.Count) { '; Nexus: ' + (($nexus | ForEach-Object { "#$($_.modId) $($_.name)" }) -join ', ') } else { '' }))

# ---- dry run ends here -------------------------------------------------------------------------------
try {
  $stagedNames = @(Get-ChildItem -LiteralPath $stagingDir -Directory -ErrorAction SilentlyContinue | ForEach-Object { $_.Name })
  $plan = Get-Ft2CollisionPlan -Archives $archives -Contract $contract -GameDir $GameDir -StagedNames $stagedNames
} catch { Complete-Run 1 $_.Exception.Message }
$running = @(Get-VortexProcs -VortexExe $VortexExe)
Write-Log "Vortex running now: $($running.Count -gt 0) (would be closed and restarted)"
foreach ($a in $plan.PendingArchives) { Write-Log "pending archive: $($a.Name)" }
foreach ($c in $plan.Collisions) { Write-Log "planned backup: $($c.Relative)" }
Write-Log "real files to move aside first: $($plan.Collisions.Count)"
if ($DryRun) {
  foreach ($n in $nexus) { Write-Log "would install via Vortex (nxm): #$($n.modId) $($n.name) $($n.version) file $($n.fileId)" }
  Write-Log 'dry run: nothing closed, copied, launched or installed'
  Complete-Run 0
}

# ---- 1. close Vortex ----------------------------------------------------------------------------------
try { Stop-Ft2Vortex -VortexExe $VortexExe -Log { param($m) Write-Log $m } }
catch { Complete-Run 4 $_.Exception.Message }
try { Install-Ft2VortexExtension -ExtensionZip $extZip.FullName -PluginsDir $pluginsDir -Log { param($m) Write-Log $m } }
catch { Complete-Run 4 "extension install failed: $($_.Exception.Message)" }
try { Move-Ft2Collisions -Plan $plan -BackupRoot (Join-Path $GameDir ("_ft2-pack-backup-" + (Get-Date -Format 'yyyyMMdd-HHmmss'))) -Log { param($m) Write-Log $m } }
catch { Complete-Run 1 "collision backup failed: $($_.Exception.Message)" }

# ---- 4. start Vortex with the game ---------------------------------------------------------------------
$off = Get-LogLength -VortexLog $vortexLog
Invoke-Vortex -VortexExe $VortexExe -UserDataDir $UserDataDir -Log { param($m) Write-Log $m } -VortexArgs @('--game', 'farmtogether2')
$ready = Wait-Until { (Read-LogFrom -Offset $off -VortexLog $vortexLog) -match 'auth state status' } $TimeoutSeconds
if (-not $ready) { Complete-Run 2 "Vortex did not report ready within ${TimeoutSeconds}s (see $vortexLog)" }
$loggedIn = [regex]::Match((Read-LogFrom -Offset $off -VortexLog $vortexLog), 'auth state status[^\r\n]*"loggedIn":(true|false)').Groups[1].Value -eq 'true'
Write-Log "Vortex ready; logged in to Nexus: $loggedIn"
Start-Sleep -Seconds 8   # let --game finish discovery/manage before the first install

# ---- 5. install through Vortex -------------------------------------------------------------------------
$failed = @()
function Install-Archive($a) {
  $leaf = [IO.Path]::GetFileNameWithoutExtension($a.Path)
  $pat = '^' + [regex]::Escape($leaf)
  if (Test-Staged -Pattern $pat -StagingDir $stagingDir) { Write-Log "already in Vortex, skipped: $($a.Name)"; return $true }
  Invoke-Vortex -VortexExe $VortexExe -UserDataDir $UserDataDir -Log { param($m) Write-Log $m } -VortexArgs @('--install-archive', $a.Path)
  if (-not (Wait-Until { Test-Staged -Pattern $pat -StagingDir $stagingDir } $TimeoutSeconds)) { Write-Log "NOT INSTALLED in time: $($a.Name)"; return $false }
  Write-Log "installed in Vortex: $($a.Name)"; $true
}
foreach ($a in $archives) { if (-not (Install-Archive $a)) { $failed += $a.Name } }

$nexusMissing = $false
if ($nexus.Count -gt 0) {
  if (-not $loggedIn) {
    $nexusMissing = $true
    Write-Log "Vortex is NOT logged in to Nexus Mods: skipping $($nexus.Count) Nexus mods. Log in (Premium) in Vortex, then re-run this script."
  } else {
    $first = $true
    foreach ($n in $nexus) {
      $pat = "-$($n.modId)-\d"
      if (Test-Staged -Pattern $pat -StagingDir $stagingDir) { Write-Log "already in Vortex, skipped: #$($n.modId) $($n.name)"; continue }
      Invoke-Vortex -VortexExe $VortexExe -UserDataDir $UserDataDir -Log { param($m) Write-Log $m } -VortexArgs @('--install', "nxm://farmtogether2/mods/$($n.modId)/files/$($n.fileId)")
      # Premium downloads in-app within seconds. A free account gets Vortex's "Download mod" dialog instead and
      # nothing happens until someone clicks, so the first mod gets a short wait and a stall stops the Nexus part.
      $wait = if ($first) { [Math]::Min($TimeoutSeconds, 120) } else { $TimeoutSeconds * 3 }
      if (Wait-Until { Test-Staged -Pattern $pat -StagingDir $stagingDir } $wait) { Write-Log "installed in Vortex: #$($n.modId) $($n.name)"; $first = $false }
      elseif ($first) {
        $nexusMissing = $true
        Write-Log "No download started for #$($n.modId) $($n.name). Vortex is probably showing its Nexus 'Download mod' dialog, which means this Nexus account is not Premium. Skipping the other Nexus mods."
        break
      }
      else { Write-Log "NOT INSTALLED in time: #$($n.modId) $($n.name)"; $failed += "#$($n.modId) $($n.name)" }
    }
  }
}

# ---- 6. wait for deployment ----------------------------------------------------------------------------
$names = @(Get-ChildItem -LiteralPath $stagingDir -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -ne '__vortex_staging_folder' } | ForEach-Object { $_.Name })
foreach ($nm in $names) {
  if (Wait-Until { Test-Deployed -StagedName $nm -GameDir $GameDir } $TimeoutSeconds) { Write-Log "deployed: $nm" }
  else { Write-Log "NOT DEPLOYED in time: $nm"; $failed += "deploy:$nm" }
}
$links = @(Get-ChildItem -LiteralPath (Join-Path $GameDir 'BepInEx\plugins') -Recurse -File -ErrorAction SilentlyContinue | Where-Object { Test-IsLink $_.FullName })
Write-Log "symlinked plugin files in BepInEx\plugins: $($links.Count)"

if ($failed.Count -gt 0) { Complete-Run 3 ("not completed: " + ($failed -join ', ') + ". Open Vortex (Mods tab) to see what it is waiting for.") }
if ($nexusMissing) { Complete-Run 5 'The Nexus mods were not installed (Vortex not logged in to Nexus, or the account is not Premium). BepInEx and the local mods are installed. Log in with a Premium account and re-run for the rest.' }
Complete-Run 0
