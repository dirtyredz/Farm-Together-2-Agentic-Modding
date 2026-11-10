<#
.SYNOPSIS
  Install BepInEx 6 (bleeding edge, Unity IL2CPP win-x64) into the Farm Together 2 folder on build-host.
.DESCRIPTION
  Run from build-host (any directory). Copies remote/install-bepinex-remote.ps1 (+ rig config) to
  RemoteRoot on build-host and runs it over ssh: resolves the newest build on builds.bepinex.dev, caches the
  zip under <RemoteRoot>\downloads, checks it, and extracts it into the game folder. Re-runnable.
  Does not launch the game; use tools/build-host/run-test.ps1 for the first launch (it generates
  BepInEx\interop, which takes minutes - pass -Seconds 420 or more).
  Exit codes: 0 OK; 1 prerequisite missing; 2 ssh/copy/download failure; 3 archive check failed.
.PARAMETER DryRun    Resolve the build and check the game folder on build-host; change nothing.
.PARAMETER Build     Pin a build number (default: newest).
.PARAMETER GameDir   Game folder on build-host.
.PARAMETER HostName  ssh alias of build-host.
#>
[CmdletBinding()]
param([switch]$DryRun, [string]$Build, [string]$GameDir, [string]$HostName)
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\lib\owner-run.ps1')
. (Join-Path $PSScriptRoot 'rig.ps1')
Initialize-OwnerRun 'install-bepinex'
$rig = Import-Rig
if (-not $HostName) { $HostName = $rig.HostName }
if (-not $GameDir) { $GameDir = $rig.GameDir }
$ssh = Find-Tool 'ssh'; $scp = Find-Tool 'scp'
if (-not $ssh -or -not $scp) { Complete-OwnerRun 1 'ssh/scp not found' }
Write-Log "install-bepinex on $HostName ($(if ($DryRun) {'dry run'} else {'execute'}))"
$code = 2
try {
  & $ssh -o BatchMode=yes -o WarnWeakCrypto=no $HostName "New-Item -ItemType Directory -Force '$($rig.RemoteRoot)' | Out-Null"
  foreach ($f in @('remote\install-bepinex-remote.ps1', 'remote\rig-config.ps1', 'rig.config.psd1')) {
    & $scp -q -o BatchMode=yes -o WarnWeakCrypto=no (Join-Path $PSScriptRoot $f) "${HostName}:$($rig.RemoteRootScp)/$(Split-Path -Leaf $f)"
    if ($LASTEXITCODE -ne 0) { Complete-OwnerRun 2 "scp $f failed" }
  }
  $cmd = "powershell -NoProfile -ExecutionPolicy Bypass -File $($rig.RemoteRoot)/install-bepinex-remote.ps1 -GameDir '$GameDir'" +
    $(if ($Build) { " -Build $([int]$Build)" } else { '' }) + $(if ($DryRun) { ' -DryRun' } else { '' }) + '; exit $LASTEXITCODE'
  & $ssh -o BatchMode=yes -o WarnWeakCrypto=no $HostName $cmd 2>&1 | ForEach-Object { Write-Log "$_" }
  $code = $LASTEXITCODE
} catch { Complete-OwnerRun 2 $_.Exception.Message }
Complete-OwnerRun $code
