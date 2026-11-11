function Read-Ft2Pack([string]$PackDir, [switch]$SkipNexus) {
  $manifestPath = Join-Path $PackDir 'ft2-pack.json'
  if (-not (Test-Path -LiteralPath $manifestPath)) { throw "no ft2-pack.json in $PackDir (build the pack with build-ft2-pack.ps1, or pass -PackDir)" }
  $manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json

  function Get-Sha256([string]$Path) { (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant() }

  $extZip = Get-ChildItem -LiteralPath (Join-Path $PackDir 'extension') -Filter 'FarmTogether2Vortex-*.zip' -File -ErrorAction SilentlyContinue | Sort-Object Name | Select-Object -Last 1
  if (-not $extZip) { throw "no extension\FarmTogether2Vortex-*.zip in $PackDir" }
  # Archives to feed Vortex, in install order: BepInEx first, then the local mods.
  $archives = @()
  $archives += [pscustomobject]@{ Name = $manifest.loader.name; Path = Join-Path $PackDir "loader\$($manifest.loader.file)"; Sha = $manifest.loader.sha256 }
  foreach ($m in @($manifest.localMods)) { $archives += [pscustomobject]@{ Name = "$($m.name) $($m.version)"; Path = Join-Path $PackDir "mods\$($m.file)"; Sha = $m.sha256 } }
  foreach ($a in $archives) {
    if (-not (Test-Path -LiteralPath $a.Path)) { throw "missing $($a.Path)" }
    if ((Get-Sha256 $a.Path) -ne $a.Sha.ToLowerInvariant()) { throw "SHA-256 mismatch for $($a.Path); rebuild the pack" }
  }
  $nexus = @(if (-not $SkipNexus) { $manifest.nexusMods })

  [pscustomobject]@{ Manifest = $manifest; ExtensionZip = $extZip; Archives = $archives; Nexus = $nexus }
}
