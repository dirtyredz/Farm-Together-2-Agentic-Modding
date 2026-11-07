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
$root = $here
while ($root -and -not (Test-Path -LiteralPath (Join-Path $root '.git'))) { $root = Split-Path -Parent $root }
$logDir = if ($root) { Join-Path $root '.tmp\owner-runs' } else { Join-Path $here 'logs' }
New-Item -ItemType Directory -Path $logDir -Force | Out-Null
$script:LogFile = Join-Path $logDir ("install-ft2-vortex-pack-{0}-{1}.log" -f (Get-Date -Format 'yyyyMMdd-HHmmss'), $PID)
function Write-Log([string]$Message) {
  $line = '{0} {1}' -f (Get-Date -Format 'HH:mm:ss'), $Message
  Write-Host $line
  Add-Content -LiteralPath $script:LogFile -Value $line -Encoding UTF8
}
function Complete-Run([int]$Code, [string]$Reason) {
  if ($Reason) { Write-Log "STOPPED: $Reason" }
  $final = if ($Code -eq 0) { "OK (exit 0) log: $($script:LogFile)" } else { "FAILED (exit $Code) log: $($script:LogFile)" }
  Add-Content -LiteralPath $script:LogFile -Value $final -Encoding UTF8
  Write-Host $final
  exit $Code
}

# ---- pack + manifest --------------------------------------------------------------------------------
if (-not $PackDir) {
  $PackDir = if (Test-Path -LiteralPath (Join-Path $here 'ft2-pack.json')) { $here } elseif ($root) { Join-Path $root 'dist\ft2-pack' } else { $here }
}
$manifestPath = Join-Path $PackDir 'ft2-pack.json'
if (-not (Test-Path -LiteralPath $manifestPath)) { Complete-Run 1 "no ft2-pack.json in $PackDir (build the pack with build-ft2-pack.ps1, or pass -PackDir)" }
$manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
Write-Log "install-ft2-vortex-pack ($(if ($DryRun) {'dry run'} else {'execute'})) pack: $PackDir"

function Get-Sha256([string]$Path) { (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant() }

$extZip = Get-ChildItem -LiteralPath (Join-Path $PackDir 'extension') -Filter 'FarmTogether2Vortex-*.zip' -File -ErrorAction SilentlyContinue | Sort-Object Name | Select-Object -Last 1
if (-not $extZip) { Complete-Run 1 "no extension\FarmTogether2Vortex-*.zip in $PackDir" }
# Archives to feed Vortex, in install order: BepInEx first, then the local mods.
$archives = @()
$archives += [pscustomobject]@{ Name = $manifest.loader.name; Path = Join-Path $PackDir "loader\$($manifest.loader.file)"; Sha = $manifest.loader.sha256 }
foreach ($m in @($manifest.localMods)) { $archives += [pscustomobject]@{ Name = "$($m.name) $($m.version)"; Path = Join-Path $PackDir "mods\$($m.file)"; Sha = $m.sha256 } }
foreach ($a in $archives) {
  if (-not (Test-Path -LiteralPath $a.Path)) { Complete-Run 1 "missing $($a.Path)" }
  if ((Get-Sha256 $a.Path) -ne $a.Sha.ToLowerInvariant()) { Complete-Run 1 "SHA-256 mismatch for $($a.Path); rebuild the pack" }
  Write-Log "pack ok: $($a.Name) ($([IO.Path]::GetFileName($a.Path)))"
}
Write-Log "pack ok: extension $($extZip.Name)"
$nexus = @(if (-not $SkipNexus) { $manifest.nexusMods })

# ---- locate Vortex and the game ---------------------------------------------------------------------
function Find-VortexExe {
  $c = @("$env:ProgramFiles\Black Tree Gaming Ltd\Vortex\Vortex.exe", "${env:ProgramFiles(x86)}\Black Tree Gaming Ltd\Vortex\Vortex.exe",
    "$env:LOCALAPPDATA\Programs\Black Tree Gaming Ltd\Vortex\Vortex.exe")
  foreach ($key in 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*') {
    Get-ItemProperty $key -ErrorAction SilentlyContinue | Where-Object { $_.PSObject.Properties['DisplayName'] -and $_.DisplayName -like 'Vortex*' -and $_.PSObject.Properties['InstallLocation'] } |
      ForEach-Object { $c += (Join-Path $_.InstallLocation 'Vortex.exe') }
  }
  $c | Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -First 1
}
function Find-GameDir {
  $steam = $null
  foreach ($k in 'HKCU:\Software\Valve\Steam', 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam') {
    $p = Get-ItemProperty $k -ErrorAction SilentlyContinue
    if ($p -and $p.PSObject.Properties['SteamPath']) { $steam = $p.SteamPath; break }
    if ($p -and $p.PSObject.Properties['InstallPath']) { $steam = $p.InstallPath; break }
  }
  if (-not $steam) { return $null }
  $libs = @($steam)
  $vdf = Join-Path $steam 'steamapps\libraryfolders.vdf'
  if (Test-Path -LiteralPath $vdf) {
    foreach ($m in [regex]::Matches((Get-Content -LiteralPath $vdf -Raw), '"path"\s+"([^"]+)"')) { $libs += $m.Groups[1].Value.Replace('\\', '\') }
  }
  foreach ($l in $libs) {
    $g = Join-Path $l 'steamapps\common\Farm Together 2'
    if (Test-Path -LiteralPath (Join-Path $g 'FarmTogether2.exe')) { return $g }
  }
  $null
}
if (-not $VortexExe) { $VortexExe = Find-VortexExe }
if (-not $VortexExe -or -not (Test-Path -LiteralPath $VortexExe)) { Complete-Run 1 'Vortex.exe not found. Install Vortex first (or pass -VortexExe).' }
if (-not $GameDir) { $GameDir = Find-GameDir }
if (-not $GameDir -or -not (Test-Path -LiteralPath (Join-Path $GameDir 'FarmTogether2.exe'))) { Complete-Run 1 'Farm Together 2 not found in any Steam library. Install it from Steam first (or pass -GameDir).' }
$dataDir = if ($UserDataDir) { $UserDataDir } else { Join-Path $env:APPDATA 'Vortex' }
$vortexLog = Join-Path $dataDir 'vortex.log'
$pluginsDir = Join-Path $dataDir 'plugins'
$stagingDir = Join-Path $dataDir 'farmtogether2\mods'
$userDataArgs = @(); if ($UserDataDir) { $userDataArgs = @('--user-data', $UserDataDir) }
Write-Log "Vortex: $VortexExe ; data: $dataDir"
Write-Log "Game:   $GameDir"
Write-Log ("Plan:   extension -> $pluginsDir\farmtogether2; install via Vortex: " + (($archives | ForEach-Object { $_.Name }) -join ', ') + $(if ($nexus.Count) { '; Nexus: ' + (($nexus | ForEach-Object { "#$($_.modId) $($_.name)" }) -join ', ') } else { '' }))

# ---- helpers ------------------------------------------------------------------------------------------
function Get-ArchiveDestinations([string]$Zip) {
  # Mirrors the extension's installer rules: loader zip -> game root, BepInEx tree -> from BepInEx down, plain -> BepInEx\plugins.
  $z = [IO.Compression.ZipFile]::OpenRead($Zip)
  try { $files = @($z.Entries | Where-Object { $_.FullName -notmatch '[\/]$' } | ForEach-Object { $_.FullName }) } finally { $z.Dispose() }
  $out = @()
  $parts = @{}; foreach ($f in $files) { $parts[$f] = @($f.Replace('\', '/').Split('/') | Where-Object { $_ }) }
  $loader = $files | Where-Object { $parts[$_][-1] -ieq 'doorstop_config.ini' } | Select-Object -First 1
  $hasTree = [bool]($files | Where-Object { $parts[$_] -contains 'BepInEx' })
  foreach ($f in $files) {
    $s = $parts[$f]
    if ($loader) { $skip = $parts[$loader].Count - 1; $out += ($s[$skip..($s.Count - 1)] -join '\') }
    elseif ($hasTree) {
      $i = 0; while ($i -lt $s.Count - 1 -and $s[$i] -ine 'BepInEx') { $i++ }
      if ($s[$i] -ieq 'BepInEx') { $out += ($s[$i..($s.Count - 1)] -join '\') }
    }
    else { $out += 'BepInEx\plugins\' + ($s -join '\') }
  }
  $out
}
function Test-IsLink([string]$Path) { ([IO.File]::GetAttributes($Path) -band [IO.FileAttributes]::ReparsePoint) -ne 0 }
function Get-VortexProcs { @(Get-Process -Name 'Vortex' -ErrorAction SilentlyContinue | Where-Object { try { $_.Path -ieq $VortexExe } catch { $false } }) }
function Read-LogFrom([long]$Offset) {
  if (-not (Test-Path -LiteralPath $vortexLog)) { return '' }
  $fs = [IO.File]::Open($vortexLog, 'Open', 'Read', 'ReadWrite')
  try { if ($Offset -gt $fs.Length) { $Offset = 0 }; $null = $fs.Seek($Offset, 'Begin'); (New-Object IO.StreamReader($fs)).ReadToEnd() } finally { $fs.Dispose() }
}
function Get-LogLength { if (Test-Path -LiteralPath $vortexLog) { (Get-Item -LiteralPath $vortexLog).Length } else { 0 } }
function Wait-Until([scriptblock]$Condition, [int]$Seconds) {
  $end = (Get-Date).AddSeconds($Seconds)
  while ((Get-Date) -lt $end) { if (& $Condition) { return $true }; Start-Sleep -Seconds 2 }
  [bool](& $Condition)
}
function Invoke-Vortex([string[]]$VortexArgs) {
  $q = $VortexArgs | ForEach-Object { if ($_ -match '\s') { '"' + $_ + '"' } else { $_ } }
  Write-Log "> Vortex.exe $($q -join ' ')"
  Start-Process -FilePath $VortexExe -ArgumentList ($userDataArgs + $q) | Out-Null
}
function Test-Staged([string]$Pattern) {
  (Test-Path -LiteralPath $stagingDir) -and [bool](Get-ChildItem -LiteralPath $stagingDir -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -match $Pattern })
}
function Test-Deployed([string]$StagedName) {
  $manifests = @(Get-ChildItem -LiteralPath $GameDir -Filter 'vortex.deployment*.json' -File -Recurse -Depth 3 -ErrorAction SilentlyContinue)
  foreach ($m in $manifests) { if ((Get-Content -LiteralPath $m.FullName -Raw) -like "*$StagedName*") { return $true } }
  $false
}

# ---- dry run ends here -------------------------------------------------------------------------------
$running = @(Get-VortexProcs)
Write-Log "Vortex running now: $($running.Count -gt 0) (would be closed and restarted)"
if ($DryRun) {
  foreach ($a in $archives) {
    $clash = @(Get-ArchiveDestinations $a.Path | Where-Object { $p = Join-Path $GameDir $_; (Test-Path -LiteralPath $p -PathType Leaf) -and -not (Test-IsLink $p) })
    Write-Log "would install via Vortex: $($a.Name); real files to move aside first: $($clash.Count)"
  }
  foreach ($n in $nexus) { Write-Log "would install via Vortex (nxm): #$($n.modId) $($n.name) $($n.version) file $($n.fileId)" }
  Write-Log 'dry run: nothing closed, copied, launched or installed'
  Complete-Run 0
}

# ---- 1. close Vortex ----------------------------------------------------------------------------------
if ($running.Count -gt 0) {
  Write-Log "closing Vortex ($($running.Count) processes)"
  foreach ($p in $running) { try { $null = $p.CloseMainWindow() } catch {} }
  if (-not (Wait-Until { @(Get-VortexProcs).Count -eq 0 } 20)) {
    foreach ($p in (Get-VortexProcs)) { try { $p.Kill() } catch {} }
    if (-not (Wait-Until { @(Get-VortexProcs).Count -eq 0 } 15)) { Complete-Run 4 'could not close Vortex; close it from the system tray and re-run' }
  }
}

# ---- 2. extension -------------------------------------------------------------------------------------
try {
  New-Item -ItemType Directory -Path $pluginsDir -Force | Out-Null
  $target = Join-Path $pluginsDir 'farmtogether2'
  if (Test-Path -LiteralPath $target) { Remove-Item -LiteralPath $target -Recurse -Force }
  Expand-Archive -LiteralPath $extZip.FullName -DestinationPath $target -Force
  if (-not (Test-Path -LiteralPath (Join-Path $target 'index.js'))) { Complete-Run 4 "extension did not extract to $target" }
  Write-Log "extension installed: $target"
} catch { Complete-Run 4 "extension install failed: $($_.Exception.Message)" }

# ---- 3. clear real files Vortex would trip over --------------------------------------------------------
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$pending = @($archives | Where-Object { $leaf = [IO.Path]::GetFileNameWithoutExtension($_.Path); -not (Test-Staged ('^' + [regex]::Escape($leaf))) })
foreach ($a in $pending) {
  foreach ($rel in (Get-ArchiveDestinations $a.Path)) {
    $p = Join-Path $GameDir $rel
    if ((Test-Path -LiteralPath $p -PathType Leaf) -and -not (Test-IsLink $p)) {
      $dest = Join-Path $GameDir "_ft2-pack-backup-$stamp\$rel"
      New-Item -ItemType Directory -Path (Split-Path -Parent $dest) -Force | Out-Null
      Move-Item -LiteralPath $p -Destination $dest
      Write-Log "moved aside: $rel"
    }
  }
}

# ---- 4. start Vortex with the game ---------------------------------------------------------------------
$off = Get-LogLength
Invoke-Vortex @('--game', 'farmtogether2')
$ready = Wait-Until { (Read-LogFrom $off) -match 'auth state status' } $TimeoutSeconds
if (-not $ready) { Complete-Run 2 "Vortex did not report ready within ${TimeoutSeconds}s (see $vortexLog)" }
$loggedIn = [regex]::Match((Read-LogFrom $off), 'auth state status[^\r\n]*"loggedIn":(true|false)').Groups[1].Value -eq 'true'
Write-Log "Vortex ready; logged in to Nexus: $loggedIn"
Start-Sleep -Seconds 8   # let --game finish discovery/manage before the first install

# ---- 5. install through Vortex -------------------------------------------------------------------------
$failed = @()
function Install-Archive($a) {
  $leaf = [IO.Path]::GetFileNameWithoutExtension($a.Path)
  $pat = '^' + [regex]::Escape($leaf)
  if (Test-Staged $pat) { Write-Log "already in Vortex, skipped: $($a.Name)"; return $true }
  Invoke-Vortex @('--install-archive', $a.Path)
  if (-not (Wait-Until { Test-Staged $pat } $TimeoutSeconds)) { Write-Log "NOT INSTALLED in time: $($a.Name)"; return $false }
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
      if (Test-Staged $pat) { Write-Log "already in Vortex, skipped: #$($n.modId) $($n.name)"; continue }
      Invoke-Vortex @('--install', "nxm://farmtogether2/mods/$($n.modId)/files/$($n.fileId)")
      # Premium downloads in-app within seconds. A free account gets Vortex's "Download mod" dialog instead and
      # nothing happens until someone clicks, so the first mod gets a short wait and a stall stops the Nexus part.
      $wait = if ($first) { [Math]::Min($TimeoutSeconds, 120) } else { $TimeoutSeconds * 3 }
      if (Wait-Until { Test-Staged $pat } $wait) { Write-Log "installed in Vortex: #$($n.modId) $($n.name)"; $first = $false }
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
  if (Wait-Until { Test-Deployed $nm } $TimeoutSeconds) { Write-Log "deployed: $nm" }
  else { Write-Log "NOT DEPLOYED in time: $nm"; $failed += "deploy:$nm" }
}
$links = @(Get-ChildItem -LiteralPath (Join-Path $GameDir 'BepInEx\plugins') -Recurse -File -ErrorAction SilentlyContinue | Where-Object { Test-IsLink $_.FullName })
Write-Log "symlinked plugin files in BepInEx\plugins: $($links.Count)"

if ($failed.Count -gt 0) { Complete-Run 3 ("not completed: " + ($failed -join ', ') + ". Open Vortex (Mods tab) to see what it is waiting for.") }
if ($nexusMissing) { Complete-Run 5 'The Nexus mods were not installed (Vortex not logged in to Nexus, or the account is not Premium). BepInEx and the local mods are installed. Log in with a Premium account and re-run for the rest.' }
Complete-Run 0
