<#
.SYNOPSIS
  Copy the built FT2 Vortex pack (dist\ft2-pack) to <RemoteRoot>\pack on build-host and verify every file's SHA-256 there.
.DESCRIPTION
  Run from build-host, any directory, after scripts\setup\build-ft2-pack.ps1. This is the step that puts
  the pack where remote\ft2-vortex-session.ps1 looks for it, so the Vortex rig test needs no manual copy.
  Copies to <RemoteRoot>\pack.new, checks every file against a SHA-256 manifest made locally (missing,
  extra or differing files fail), then swaps it in for <RemoteRoot>\pack. On any failure the old pack is
  left in place. Touches only <RemoteRoot>\pack, <RemoteRoot>\pack.new, <RemoteRoot>\pack.manifest and
  <RemoteRoot>\deploy-pack-remote.ps1 (the build-host-side script, copied from remote\);
  never cd-ci, Plex, E:\ or G:\Work. Idempotent.
  Exit codes: 0 OK, 1 prerequisite missing (ssh/scp, pack folder), 2 ssh/copy failure,
  3 SHA-256 verification failed.
.PARAMETER DryRun   List the files and hashes that would be copied and probe build-host read-only; copy and write
                    nothing there. A missing <RemoteRoot> is reported (exit 2), not created.
.PARAMETER HostName ssh alias of build-host (default: HostName in rig.config.psd1).
.PARAMETER PackDir  Built pack folder (default: <repo>\dist\ft2-pack).
#>
[CmdletBinding()]
param([switch]$DryRun, [string]$HostName, [string]$PackDir)
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\lib\owner-run.ps1')
. (Join-Path $PSScriptRoot 'rig.ps1')
function New-AnuPackDeployCommand([string]$ScriptPath, [string]$RemoteRoot, [string]$Action) {
  $cmd = "powershell -NoProfile -ExecutionPolicy Bypass -File $(ConvertTo-AnuPsLiteral $ScriptPath) -RemoteRoot $(ConvertTo-AnuPsLiteral $RemoteRoot) -Action $(ConvertTo-AnuPsLiteral $Action); exit `$LASTEXITCODE"
  if ($cmd.Length -gt 8000) { throw 'remote command exceeds 8000-char ssh limit' }
  $cmd
}

Initialize-OwnerRun 'deploy-pack'
$rig = Import-Rig
if (-not $HostName) { $HostName = $rig.HostName }
if (-not $PackDir) { $PackDir = Join-Path $script:RepoRoot 'dist\ft2-pack' }
$null = Use-AnuOpenSsh
if (-not (Test-Path -LiteralPath $PackDir -PathType Container)) {
  Complete-OwnerRun 1 "no built pack at $PackDir. Run scripts\setup\build-ft2-pack.ps1 first"
}
$PackDir = (Resolve-Path -LiteralPath $PackDir).Path.TrimEnd('\')
$files = @(Get-ChildItem -LiteralPath $PackDir -File -Recurse)
if (-not $files) { Complete-OwnerRun 1 "pack folder $PackDir is empty" }

# Manifest: "<sha256>  <relative path>" per file (backslash relative paths).
$lines = @(foreach ($f in $files) {
  $rel = $f.FullName.Substring($PackDir.Length + 1)
  '{0}  {1}' -f (Get-FileHash -LiteralPath $f.FullName -Algorithm SHA256).Hash.ToLowerInvariant(), $rel
})
$root = $rig.RemoteRoot
Write-Log "Pack $PackDir -> ${HostName}:$root\pack, $($files.Count) files ($(if ($DryRun) {'dry run'} else {'execute'}))"
foreach ($l in $lines) { Write-Log "  $l" }

$remoteScript = Join-Path $PSScriptRoot 'remote/deploy-pack-remote.ps1'
try {
  $commands = @{}
  foreach ($action in 'Prepare', 'Swap') {
    $commands[$action] = New-AnuPackDeployCommand -ScriptPath "$root\deploy-pack-remote.ps1" -RemoteRoot $root -Action $action
  }
  # Read-only and inline, so a dry run copies nothing to build-host.
  $exists = ConvertTo-AnuPsLiteral "WOULD_DEPLOY $root\pack"
  $missing = ConvertTo-AnuPsLiteral "NO_REMOTE_ROOT $root (run tools\build-host\deploy.ps1 first)"
  $probeCommand = "if (Test-Path -LiteralPath $(ConvertTo-AnuPsLiteral $root)) { $exists + ' (existing pack: ' + (Test-Path -LiteralPath $(ConvertTo-AnuPsLiteral "$root\pack")) + ')' } else { $missing; exit 2 }"
  $mkdirCommand = "New-Item -ItemType Directory -Force $(ConvertTo-AnuPsLiteral $root) | Out-Null"
} catch { Complete-OwnerRun 1 $_.Exception.Message }

$code = 2
if ($DryRun) {
  try {
    $out = Invoke-AnuSsh -HostName $HostName -Command $probeCommand
    $code = $LASTEXITCODE
    $out | ForEach-Object { Write-Log "$_" }
    if ($code -ne 0) { $code = 2 }
  } catch { Complete-OwnerRun 2 $_.Exception.Message }
  Complete-OwnerRun $code
}

$manifest = Join-Path $script:RepoRoot '.tmp\deploy-pack.manifest'
New-Item -ItemType Directory -Force (Split-Path -Parent $manifest) | Out-Null
Set-Content -LiteralPath $manifest -Value $lines -Encoding ASCII
try {
  $out = Invoke-AnuSsh -HostName $HostName -Command $mkdirCommand
  if ($LASTEXITCODE -ne 0) { $out | ForEach-Object { Write-Log "$_" }; Complete-OwnerRun 2 "could not create $root on build-host" }
  Invoke-AnuScp -Arguments @('-q', $remoteScript, "${HostName}:$($rig.RemoteRootScp)/deploy-pack-remote.ps1") | ForEach-Object { Write-Log "scp: $_" }
  if ($LASTEXITCODE -ne 0) { Complete-OwnerRun 2 'scp of deploy-pack-remote.ps1 failed' }
  $out = Invoke-AnuSsh -HostName $HostName -Command $commands.Prepare
  if ($LASTEXITCODE -ne 0) { $out | ForEach-Object { Write-Log "$_" }; Complete-OwnerRun 2 'could not prepare pack.new on build-host' }
  Invoke-AnuScp -Arguments @('-q', '-r', $PackDir, "${HostName}:$($rig.RemoteRootScp)/pack.new") | ForEach-Object { Write-Log "scp: $_" }
  if ($LASTEXITCODE -ne 0) { Complete-OwnerRun 2 'scp of the pack folder failed' }
  Invoke-AnuScp -Arguments @('-q', $manifest, "${HostName}:$($rig.RemoteRootScp)/pack.manifest") | ForEach-Object { Write-Log "scp: $_" }
  if ($LASTEXITCODE -ne 0) { Complete-OwnerRun 2 'scp of the manifest failed' }
  $out = Invoke-AnuSsh -HostName $HostName -Command $commands.Swap
  $code = $LASTEXITCODE
  if ($code -notin @(0, 2, 3)) { $code = 2 }
  $out | ForEach-Object { Write-Log "$_" }
  if ($code -eq 0 -and -not (@($out) -match "^VERIFIED $($files.Count)$")) { Complete-OwnerRun 3 'build-host did not confirm the verified file count' }
  if ($code -eq 0) { Write-Log "Verified $($files.Count) files on build-host match dist" }
} catch { Complete-OwnerRun 2 $_.Exception.Message }
Complete-OwnerRun $code
