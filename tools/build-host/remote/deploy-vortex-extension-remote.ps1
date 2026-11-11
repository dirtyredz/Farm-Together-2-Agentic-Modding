[CmdletBinding()]
param([string]$ArchivePath, [string]$ExpectedSha256, [string]$PluginName = 'farmtogether2', [switch]$DryRun)
$ErrorActionPreference = 'Stop'
try {
  if ($PluginName -notmatch '^[A-Za-z0-9_-]+$') { throw 'Invalid PluginName' }
  if ((Get-FileHash -LiteralPath $ArchivePath -Algorithm SHA256).Hash -ine $ExpectedSha256) { Write-Output 'ZIP_HASH_MISMATCH'; exit 3 }
  $plugins = [IO.Path]::GetFullPath((Join-Path $env:APPDATA 'Vortex\plugins'))
  if (-not (Test-Path -LiteralPath $plugins)) { Write-Output "NO_VORTEX_PLUGINS_DIR $plugins"; exit 4 }
  $target = [IO.Path]::GetFullPath((Join-Path $plugins $PluginName))
  if ((Split-Path -Parent $target) -ne $plugins) { throw "TARGET_ESCAPES $target" }
  if ((Test-Path -LiteralPath $target) -and ((Get-Item -LiteralPath $target).Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw 'Plugin target is a link' }
  if ($DryRun) { Write-Output "WOULD_DEPLOY $target"; exit 0 }
  if (Test-Path -LiteralPath $target) { Remove-Item -LiteralPath $target -Recurse -Force }
  Expand-Archive -LiteralPath $ArchivePath -DestinationPath $target -Force
  Get-ChildItem -LiteralPath $target -File -Recurse | ForEach-Object {
    $name = $_.FullName.Substring($target.Length + 1).Replace('\', '/')
    Write-Output ('DEPLOYED {0} {1}' -f $name, (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant())
  }
  exit 0
} catch { Write-Output $_.Exception.Message; exit 2 }
