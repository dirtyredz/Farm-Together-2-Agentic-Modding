<#
.SYNOPSIS
  Copy the IL2CPP reference DLLs (BepInEx\interop + BepInEx\core) from build-host to a local, git-ignored folder so mods can build on build-host.
.DESCRIPTION
  Farm Together 2 is not installed on build-host and BepInEx\interop only exists after a launch with BepInEx on build-host.
  This pulls <GameDir>\BepInEx\interop and \core over scp into <Destination>\BepInEx\... (same layout as the game
  folder), so `dotnet build /p:FarmTogether2GamePath=<Destination>` works (tools/Directory.Build.props derives the
  interop/core paths from FarmTogether2GamePath). Only a plugin DLL ever ships from a build; never publish these.
  Runs from any directory; logs to <repo>\.tmp\owner-runs\. Ends with OK/FAILED.
  Exit codes: 0 OK; 1 prerequisite missing (ssh/scp); 2 copy failed or result incomplete.
.PARAMETER Destination  Local folder (default <repo>\.tmp\game-ref, git-ignored).
.PARAMETER DryRun       Show what would be copied; change nothing.
.PARAMETER GameDir      Game folder on build-host (default from tools/build-host/rig.config.psd1).
.PARAMETER HostName     ssh alias of build-host (default from the rig config).
#>
[CmdletBinding()]
param([string]$Destination, [switch]$DryRun, [string]$GameDir, [string]$HostName)
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'lib\owner-run.ps1')
. (Join-Path $PSScriptRoot 'build-host\rig.ps1')
Initialize-OwnerRun 'get-game-reference'
$rig = Import-Rig
if (-not $HostName) { $HostName = $rig.HostName }
if (-not $GameDir) { $GameDir = $rig.GameDir }
if (-not $Destination) { $Destination = Join-Path $script:RepoRoot '.tmp\game-ref' }
$scp = Find-Tool 'scp'
if (-not $scp) { Complete-OwnerRun 1 'scp not found' }
$remoteBase = '/' + $GameDir.Replace([string][char]92, '/') + '/BepInEx'
Write-Log "source ${HostName}:$remoteBase/{interop,core} -> $Destination ($(if ($DryRun) {'dry run'} else {'execute'}))"
if ($DryRun) { Complete-OwnerRun 0 }
$bep = Join-Path $Destination 'BepInEx'
New-Item -ItemType Directory -Path $bep -Force | Out-Null
try {
  foreach ($sub in 'interop', 'core') {
    $target = Join-Path $bep $sub
    if (Test-Path -LiteralPath $target) { Remove-Item -LiteralPath $target -Recurse -Force }
    & $scp -q -r -o BatchMode=yes -o WarnWeakCrypto=no "${HostName}:`"$remoteBase/$sub`"" $bep 2>&1 | ForEach-Object { Write-Log "scp: $_" }
    if ($LASTEXITCODE -ne 0) { Complete-OwnerRun 2 "scp of $sub failed ($LASTEXITCODE)" }
  }
} catch { Complete-OwnerRun 2 $_.Exception.Message }
$n = @(Get-ChildItem (Join-Path $bep 'interop') -Filter *.dll).Count
Write-Log "interop DLLs: $n; core present: $(Test-Path (Join-Path $bep 'core\BepInEx.Core.dll'))"
if ($n -lt 50 -or -not (Test-Path (Join-Path $bep 'core\0Harmony.dll'))) { Complete-OwnerRun 2 'result incomplete' }
Write-Log "Build with: dotnet build /p:FarmTogether2GamePath=`"$Destination`""
Complete-OwnerRun 0
