<#
.SYNOPSIS
  Package the Farm Together 2 Vortex extension and deploy it to Vortex's plugins folder on build-host.
.DESCRIPTION
  Run from build-host, any directory. Zips tools\vortex\farmtogether2\ (index.js, installers.js,
  info.json; tests excluded), copies the zip to RemoteRoot on build-host and replaces ONLY
  <maintainer's %APPDATA%>\Vortex\plugins\farmtogether2 there. Touches no other Vortex plugin and no
  Vortex state. Idempotent. Restart Vortex on build-host afterwards to load it.
  Runs node --check on the JS first. Exit codes: 0 OK, 1 prerequisite missing / syntax error,
  2 ssh/copy/extract failure, 3 post-deploy verification failed.
.PARAMETER DryRun    Package locally, then only probe build-host read-only; copy and change nothing there.
.PARAMETER HostName  ssh alias of build-host (default: HostName in rig.config.psd1).
.PARAMETER PluginName Folder name under Vortex\plugins (default: farmtogether2).
#>
[CmdletBinding()]
param([switch]$DryRun, [string]$HostName, [string]$PluginName = 'farmtogether2')
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\lib\owner-run.ps1')
. (Join-Path $PSScriptRoot 'rig.ps1')
Initialize-OwnerRun 'deploy-vortex-extension'
$rig = Import-Rig
if (-not $HostName) { $HostName = $rig.HostName }
if ($PluginName -notmatch '^[A-Za-z0-9_-]+$') { Complete-OwnerRun 1 "bad PluginName '$PluginName'" }
$ssh = Find-Tool 'ssh'; $scp = Find-Tool 'scp'; $node = Find-Tool 'node'
if (-not $ssh -or -not $scp) { Complete-OwnerRun 1 'ssh/scp not found' }

$src = Join-Path $PSScriptRoot '..\vortex\farmtogether2' | Resolve-Path | Select-Object -ExpandProperty Path
$names = @('index.js', 'installers.js', 'info.json')
foreach ($n in $names) { if (-not (Test-Path -LiteralPath (Join-Path $src $n))) { Complete-OwnerRun 1 "missing $n in $src" } }

if ($node) {
  foreach ($n in $names | Where-Object { $_ -like '*.js' }) {
    if ((Invoke-Native $node @('--check', (Join-Path $src $n))) -ne 0) { Complete-OwnerRun 1 "node --check failed: $n" }
  }
  if ((Invoke-Native $node @((Join-Path $src 'installers.test.js'))) -ne 0) { Complete-OwnerRun 1 'installers.test.js failed' }
} else { Write-Log 'node not found; skipping syntax check and tests' }

$stage = Join-Path $script:RepoRoot ".tmp/vortex-ext-stage/$PluginName"
$zip = Join-Path $script:RepoRoot ".tmp/vortex-ext-stage/$PluginName.zip"
if (Test-Path -LiteralPath (Split-Path $stage)) { Remove-Item -LiteralPath (Split-Path $stage) -Recurse -Force }
New-Item -ItemType Directory -Path $stage -Force | Out-Null
foreach ($n in $names) { Copy-Item -LiteralPath (Join-Path $src $n) -Destination $stage }
Compress-Archive -Path (Join-Path $stage '*') -DestinationPath $zip -Force
Write-Log "Packaged $zip ($((Get-Item $zip).Length) bytes): $($names -join ', ')"

$remoteZip = "$($rig.RemoteRoot)\$PluginName.zip"
# Remote script: resolve maintainer's Vortex plugins dir, replace only <plugins>\<name>, list the result.
$remote = @"
`$ErrorActionPreference = 'Stop'
`$plugins = Join-Path `$env:APPDATA 'Vortex\plugins'
if (-not (Test-Path -LiteralPath `$plugins)) { Write-Output "NO_VORTEX_PLUGINS_DIR `$plugins"; exit 4 }
`$target = Join-Path `$plugins '$PluginName'
if (Test-Path -LiteralPath `$target) { Remove-Item -LiteralPath `$target -Recurse -Force }
Expand-Archive -LiteralPath '$remoteZip' -DestinationPath `$target -Force
Get-ChildItem -LiteralPath `$target | ForEach-Object { Write-Output ('DEPLOYED {0} {1}' -f `$_.FullName, `$_.Length) }
"@
$remoteScript = Join-Path $script:RepoRoot '.tmp/vortex-ext-stage/deploy-remote.ps1'
Set-Content -LiteralPath $remoteScript -Value $remote -Encoding UTF8

Write-Log "Target: ${HostName}: Vortex\plugins\$PluginName ($(if ($DryRun) {'dry run'} else {'execute'}))"
if ($DryRun) {
  # Read-only probe: report where it would land and whether it exists. No scp, nothing written.
  $probe = '$p = Join-Path $env:APPDATA ''Vortex\plugins''; if (Test-Path -LiteralPath $p) { ''WOULD_DEPLOY '' + (Join-Path $p ''' + $PluginName + ''') + '' (already present: '' + (Test-Path -LiteralPath (Join-Path $p ''' + $PluginName + ''')) + '')''; exit 0 } else { ''NO_VORTEX_PLUGINS_DIR''; exit 4 }'
  $enc = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($probe))   # avoids ssh quote mangling
  & $ssh -o BatchMode=yes $HostName "powershell -NoProfile -EncodedCommand $enc; exit `$LASTEXITCODE" 2>&1 | ForEach-Object { Write-Log "$_" }
  Complete-OwnerRun $LASTEXITCODE
}
$code = 2
try {
  & $ssh -o BatchMode=yes $HostName "New-Item -ItemType Directory -Force '$($rig.RemoteRoot)' | Out-Null" 2>&1 | ForEach-Object { Write-Log "$_" }
  foreach ($pair in @(@($zip, "$PluginName.zip"), @($remoteScript, 'deploy-vortex-remote.ps1'))) {
    & $scp -q -o BatchMode=yes $pair[0] "${HostName}:$($rig.RemoteRootScp)/$($pair[1])"
    if ($LASTEXITCODE -ne 0) { Complete-OwnerRun 2 "scp $($pair[1]) failed" }
  }
  $out = & $ssh -o BatchMode=yes $HostName "powershell -NoProfile -ExecutionPolicy Bypass -File $($rig.RemoteRoot)\deploy-vortex-remote.ps1; exit `$LASTEXITCODE" 2>&1
  $code = $LASTEXITCODE
  $out | ForEach-Object { Write-Log "$_" }
  if ($code -eq 0) {
    $deployed = @($out | Where-Object { "$_" -like 'DEPLOYED *' })
    if ($deployed.Count -ne $names.Count) { Complete-OwnerRun 3 "expected $($names.Count) files on build-host, saw $($deployed.Count)" }
  }
} catch { Complete-OwnerRun 2 $_.Exception.Message }
Complete-OwnerRun $code
