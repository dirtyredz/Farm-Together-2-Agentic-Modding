# build-host side of deploy-pack.ps1. Touches only <RemoteRoot>\pack, \pack.new and reads \pack.manifest.
# Probe reports the target, Prepare clears pack.new, Swap verifies pack.new against the manifest
# (exact file set) and replaces pack. Exit codes: 0 OK, 2 error, 3 verification failed.
[CmdletBinding()]
param(
  [Parameter(Mandatory)][string]$RemoteRoot,
  [Parameter(Mandatory)][ValidateSet('Probe', 'Prepare', 'Swap')][string]$Action
)
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
try {
  $pack = "$RemoteRoot\pack"
  $new = "$RemoteRoot\pack.new"
  if ($Action -eq 'Probe') { Write-Output "WOULD_DEPLOY $pack (existing pack: $(Test-Path -LiteralPath $pack))"; exit 0 }
  if ($Action -eq 'Prepare') {
    if (Test-Path -LiteralPath $new) { Remove-Item -LiteralPath $new -Recurse -Force }
    exit 0
  }
  $new = (Get-Item -LiteralPath $new).FullName
  $want = @{}
  foreach ($l in Get-Content -LiteralPath "$RemoteRoot\pack.manifest") { $h, $r = $l -split '  ', 2; $want[$r] = $h }
  $seen = 0
  foreach ($f in Get-ChildItem -LiteralPath $new -File -Recurse) {
    $rel = $f.FullName.Substring($new.Length + 1)
    if (-not $want.ContainsKey($rel)) { Write-Output "EXTRA $rel"; exit 3 }
    if ((Get-FileHash -LiteralPath $f.FullName -Algorithm SHA256).Hash.ToLowerInvariant() -ne $want[$rel]) { Write-Output "MISMATCH $rel"; exit 3 }
    $seen++
  }
  if ($seen -ne $want.Count) { Write-Output "COUNT expected $($want.Count) saw $seen"; exit 3 }
  if (Test-Path -LiteralPath $pack) { Remove-Item -LiteralPath $pack -Recurse -Force }
  Rename-Item -LiteralPath $new -NewName 'pack'
  Write-Output "VERIFIED $seen"
  exit 0
} catch { Write-Output $_.Exception.Message; exit 2 }
