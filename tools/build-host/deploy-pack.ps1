<#
.SYNOPSIS
  Copy the built FT2 Vortex pack (dist\ft2-pack) to <RemoteRoot>\pack on build-host and verify every file's SHA-256 there.
.DESCRIPTION
  Run from build-host, any directory, after scripts\setup\build-ft2-pack.ps1. This is the step that puts
  the pack where remote\ft2-vortex-session.ps1 looks for it, so the Vortex rig test needs no manual copy.
  Copies to <RemoteRoot>\pack.new, checks every file against a SHA-256 manifest made locally (missing,
  extra or differing files fail), then swaps it in for <RemoteRoot>\pack. On any failure the old pack is
  left in place. Touches only <RemoteRoot>\pack, <RemoteRoot>\pack.new and <RemoteRoot>\pack.manifest;
  never cd-ci, Plex, E:\ or G:\Work. Idempotent.
  Exit codes: 0 OK, 1 prerequisite missing (ssh/scp, pack folder), 2 ssh/copy failure,
  3 SHA-256 verification failed.
.PARAMETER DryRun   List the files and hashes that would be copied and probe build-host read-only; copy nothing.
.PARAMETER HostName ssh alias of build-host (default: HostName in rig.config.psd1).
.PARAMETER PackDir  Built pack folder (default: <repo>\dist\ft2-pack).
#>
[CmdletBinding()]
param([switch]$DryRun, [string]$HostName, [string]$PackDir)
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\lib\owner-run.ps1')
. (Join-Path $PSScriptRoot 'rig.ps1')
Initialize-OwnerRun 'deploy-pack'
$rig = Import-Rig
if (-not $HostName) { $HostName = $rig.HostName }
if (-not $PackDir) { $PackDir = Join-Path $script:RepoRoot 'dist\ft2-pack' }
$ssh = Find-Tool 'ssh'; $scp = Find-Tool 'scp'
if (-not $ssh -or -not $scp) { Complete-OwnerRun 1 'ssh/scp not found' }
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

# Remote commands go as -EncodedCommand to avoid ssh quote mangling.
function Invoke-build-host([string]$Script) {
  $enc = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($Script))
  & $ssh -o BatchMode=yes -o WarnWeakCrypto=no $HostName "powershell -NoProfile -EncodedCommand $enc; exit `$LASTEXITCODE" 2>&1
}

if ($DryRun) {
  # Read-only probe: does the remote root exist, and is a pack already there? Nothing written.
  $out = Invoke-build-host "if (Test-Path -LiteralPath '$root') { 'WOULD_DEPLOY $root\pack (existing pack: ' + (Test-Path -LiteralPath '$root\pack') + ')' } else { 'NO_REMOTE_ROOT $root (run tools\build-host\deploy.ps1 first)'; exit 2 }"
  $code = $LASTEXITCODE
  $out | ForEach-Object { Write-Log "$_" }
  Complete-OwnerRun $code
}

$manifest = Join-Path $script:RepoRoot '.tmp\deploy-pack.manifest'
New-Item -ItemType Directory -Force (Split-Path -Parent $manifest) | Out-Null
Set-Content -LiteralPath $manifest -Value $lines -Encoding ASCII
# Remote: verify pack.new against the manifest (exact file set), then swap it in for pack.
$verify = @"
`$ErrorActionPreference = 'Stop'
`$new = '$root\pack.new'
`$want = @{}
foreach (`$l in Get-Content -LiteralPath '$root\pack.manifest') { `$h, `$r = `$l -split '  ', 2; `$want[`$r] = `$h }
`$seen = 0
foreach (`$f in Get-ChildItem -LiteralPath `$new -File -Recurse) {
  `$rel = `$f.FullName.Substring(`$new.Length + 1)
  if (-not `$want.ContainsKey(`$rel)) { Write-Output "EXTRA `$rel"; exit 3 }
  if ((Get-FileHash -LiteralPath `$f.FullName -Algorithm SHA256).Hash.ToLowerInvariant() -ne `$want[`$rel]) { Write-Output "MISMATCH `$rel"; exit 3 }
  `$seen++
}
if (`$seen -ne `$want.Count) { Write-Output "COUNT expected `$(`$want.Count) saw `$seen"; exit 3 }
if (Test-Path -LiteralPath '$root\pack') { Remove-Item -LiteralPath '$root\pack' -Recurse -Force }
Rename-Item -LiteralPath `$new -NewName 'pack'
Write-Output "VERIFIED `$seen"
"@
$code = 2
try {
  $out = Invoke-build-host "New-Item -ItemType Directory -Force '$root' | Out-Null; if (Test-Path -LiteralPath '$root\pack.new') { Remove-Item -LiteralPath '$root\pack.new' -Recurse -Force }"
  if ($LASTEXITCODE -ne 0) { $out | ForEach-Object { Write-Log "$_" }; Complete-OwnerRun 2 'could not prepare pack.new on build-host' }
  & $scp -q -r -o BatchMode=yes -o WarnWeakCrypto=no $PackDir "${HostName}:$($rig.RemoteRootScp)/pack.new"
  if ($LASTEXITCODE -ne 0) { Complete-OwnerRun 2 'scp of the pack folder failed' }
  & $scp -q -o BatchMode=yes -o WarnWeakCrypto=no $manifest "${HostName}:$($rig.RemoteRootScp)/pack.manifest"
  if ($LASTEXITCODE -ne 0) { Complete-OwnerRun 2 'scp of the manifest failed' }
  $out = Invoke-build-host $verify
  $code = $LASTEXITCODE
  $out | ForEach-Object { Write-Log "$_" }
  if ($code -eq 0 -and -not (@($out) -match "^VERIFIED $($files.Count)$")) { Complete-OwnerRun 3 'build-host did not confirm the verified file count' }
  if ($code -eq 0) { Write-Log "Verified $($files.Count) files on build-host match dist" }
} catch { Complete-OwnerRun 2 $_.Exception.Message }
Complete-OwnerRun $code
