<#
.SYNOPSIS
  Package the Farm Together 2 Vortex extension and deploy it to Vortex's plugins folder on build-host.
.DESCRIPTION
  Run from build-host, any directory. The extension is its own repo (dirtyredz/FarmTogether2Vortex),
  checked out at mods\FarmTogether2Vortex. Its pack.ps1 runs the tests, validates and builds the
  release archive; this script consumes that exact archive (pack.ps1 -Json), copies it to
  RemoteRoot on build-host, verifies its hash there, and replaces ONLY
  <maintainer's %APPDATA%>\Vortex\plugins\<PluginName>, then checks every deployed file's SHA-256
  against the archive. Touches no other Vortex plugin and no Vortex state. Idempotent. Restart
  Vortex on build-host afterwards to load it.
  Exit codes: 0 OK, 1 prerequisite missing / packaging failed, 2 ssh/copy/extract failure,
  3 post-deploy verification failed, 4 Vortex plugins folder missing on build-host.
.PARAMETER DryRun        Package locally, then only probe build-host read-only; copy and change nothing there.
.PARAMETER HostName      ssh alias of build-host (default: HostName in rig.config.psd1).
.PARAMETER PluginName    Folder name under Vortex\plugins (default: farmtogether2).
.PARAMETER ExtensionRoot Extension checkout (default: <workspace>\mods\FarmTogether2Vortex). Pass it
                         from a linked worktree, whose mods\ folder is empty.
#>
[CmdletBinding()]
param([switch]$DryRun, [string]$HostName, [string]$PluginName = 'farmtogether2', [string]$ExtensionRoot)
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\lib\owner-run.ps1')
. (Join-Path $PSScriptRoot 'rig.ps1')
Initialize-OwnerRun 'deploy-vortex-extension'
$rig = Import-Rig
if (-not $HostName) { $HostName = $rig.HostName }
if ($PluginName -notmatch '^[A-Za-z0-9_-]+$') { Complete-OwnerRun 1 "bad PluginName '$PluginName'" }
$ssh = Find-Tool 'ssh'; $scp = Find-Tool 'scp'
if (-not $ssh -or -not $scp) { Complete-OwnerRun 1 'ssh/scp not found' }

# 1. Package with the extension's own packer and take its JSON result.
if (-not $ExtensionRoot) { $ExtensionRoot = Join-Path $script:RepoRoot 'mods\FarmTogether2Vortex' }
$pack = Join-Path $ExtensionRoot 'pack.ps1'
if (-not (Test-Path -LiteralPath $pack)) {
  Complete-OwnerRun 1 "no extension checkout at $ExtensionRoot. Clone it: git clone https://github.com/dirtyredz/FarmTogether2Vortex.git `"$(Join-Path $script:RepoRoot 'mods\FarmTogether2Vortex')`" (or pass -ExtensionRoot)"
}
$stageRoot = [IO.Path]::GetFullPath((Join-Path $script:RepoRoot '.tmp\vortex-ext-stage'))
$scratch = [IO.Path]::GetFullPath((Join-Path $script:RepoRoot '.tmp'))
if (-not $stageRoot.StartsWith($scratch + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) { Complete-OwnerRun 1 "stage $stageRoot escapes $scratch" }
if (Test-Path -LiteralPath $stageRoot) { Remove-Item -LiteralPath $stageRoot -Recurse -Force }
New-Item -ItemType Directory -Path $stageRoot -Force | Out-Null

$shell = (Get-Process -Id $PID).Path
Write-Log "> $pack -OutDir $stageRoot -Json"
$prev = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
try { $json = & $shell -NoProfile -ExecutionPolicy Bypass -File $pack -OutDir $stageRoot -Json; $packCode = $LASTEXITCODE }
finally { $ErrorActionPreference = $prev }
if ($packCode -ne 0) { Complete-OwnerRun 1 "pack.ps1 failed (exit $packCode); see its log line above" }
$result = ($json -join "`n") | ConvertFrom-Json
$zip = $result.archive
if ((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash.ToLowerInvariant() -ne $result.sha256) { Complete-OwnerRun 1 "archive hash differs from pack.ps1's result: $zip" }
Write-Log "Packaged $zip version $($result.version) sha256 $($result.sha256)"

# Expected per-file hashes, read from the archive itself.
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
$expected = @{}
$read = [IO.Compression.ZipFile]::OpenRead($zip)
try {
  foreach ($e in $read.Entries) {
    $s = $e.Open(); $h = [Security.Cryptography.SHA256]::Create()
    try { $expected[$e.FullName] = ([BitConverter]::ToString($h.ComputeHash($s)) -replace '-', '').ToLowerInvariant() } finally { $s.Dispose(); $h.Dispose() }
  }
} finally { $read.Dispose() }

$remoteZip = "$($rig.RemoteRoot)\$PluginName.zip"
# Remote script: check the copied zip, resolve maintainer's Vortex plugins dir, verify the target stays
# inside it, replace only <plugins>\<name>, and list each deployed file with its hash.
$remote = @"
`$ErrorActionPreference = 'Stop'
if ((Get-FileHash -LiteralPath '$remoteZip' -Algorithm SHA256).Hash.ToLowerInvariant() -ne '$($result.sha256)') { Write-Output 'ZIP_HASH_MISMATCH'; exit 3 }
`$plugins = [IO.Path]::GetFullPath((Join-Path `$env:APPDATA 'Vortex\plugins'))
if (-not (Test-Path -LiteralPath `$plugins)) { Write-Output "NO_VORTEX_PLUGINS_DIR `$plugins"; exit 4 }
`$target = [IO.Path]::GetFullPath((Join-Path `$plugins '$PluginName'))
if ((Split-Path -Parent `$target) -ne `$plugins) { Write-Output "TARGET_ESCAPES `$target"; exit 2 }
if (Test-Path -LiteralPath `$target) { Remove-Item -LiteralPath `$target -Recurse -Force }
Expand-Archive -LiteralPath '$remoteZip' -DestinationPath `$target -Force
Get-ChildItem -LiteralPath `$target -File | ForEach-Object { Write-Output ('DEPLOYED {0} {1}' -f `$_.Name, (Get-FileHash -LiteralPath `$_.FullName -Algorithm SHA256).Hash.ToLowerInvariant()) }
"@
$remoteScript = Join-Path $stageRoot 'deploy-remote.ps1'
Set-Content -LiteralPath $remoteScript -Value $remote -Encoding UTF8

Write-Log "Target: ${HostName}: Vortex\plugins\$PluginName ($(if ($DryRun) {'dry run'} else {'execute'}))"
if ($DryRun) {
  # Read-only probe: report where it would land and whether it exists. No scp, nothing written.
  $probe = '$p = Join-Path $env:APPDATA ''Vortex\plugins''; if (Test-Path -LiteralPath $p) { ''WOULD_DEPLOY '' + (Join-Path $p ''' + $PluginName + ''') + '' (already present: '' + (Test-Path -LiteralPath (Join-Path $p ''' + $PluginName + ''')) + '')''; exit 0 } else { ''NO_VORTEX_PLUGINS_DIR''; exit 4 }'
  $enc = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($probe))   # avoids ssh quote mangling
  & $ssh -o BatchMode=yes -o WarnWeakCrypto=no $HostName "powershell -NoProfile -EncodedCommand $enc; exit `$LASTEXITCODE" 2>&1 | ForEach-Object { Write-Log "$_" }
  Complete-OwnerRun $LASTEXITCODE
}
$code = 2
try {
  & $ssh -o BatchMode=yes -o WarnWeakCrypto=no $HostName "New-Item -ItemType Directory -Force '$($rig.RemoteRoot)' | Out-Null" 2>&1 | ForEach-Object { Write-Log "$_" }
  foreach ($pair in @(@($zip, "$PluginName.zip"), @($remoteScript, 'deploy-vortex-remote.ps1'))) {
    & $scp -q -o BatchMode=yes -o WarnWeakCrypto=no $pair[0] "${HostName}:$($rig.RemoteRootScp)/$($pair[1])"
    if ($LASTEXITCODE -ne 0) { Complete-OwnerRun 2 "scp $($pair[1]) failed" }
  }
  $out = & $ssh -o BatchMode=yes -o WarnWeakCrypto=no $HostName "powershell -NoProfile -ExecutionPolicy Bypass -File $($rig.RemoteRoot)\deploy-vortex-remote.ps1; exit `$LASTEXITCODE" 2>&1
  $code = $LASTEXITCODE
  $out | ForEach-Object { Write-Log "$_" }
  if ($code -eq 0) {
    $deployed = @{}
    foreach ($l in @($out | Where-Object { "$_" -like 'DEPLOYED *' })) { $p = "$l".Split(' '); $deployed[$p[1]] = $p[2] }
    if ($deployed.Count -ne $expected.Count) { Complete-OwnerRun 3 "expected $($expected.Count) files on build-host, saw $($deployed.Count)" }
    foreach ($k in $expected.Keys) {
      if ($deployed[$k] -ne $expected[$k]) { Complete-OwnerRun 3 "$k on build-host does not match the packaged bytes" }
    }
    Write-Log "Verified $($expected.Count) files on build-host match the archive"
  }
} catch { Complete-OwnerRun 2 $_.Exception.Message }
Complete-OwnerRun $code
