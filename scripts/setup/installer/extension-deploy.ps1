function Install-Ft2VortexExtension([string]$ExtensionZip, [string]$PluginsDir, [scriptblock]$Log) {
  New-Item -ItemType Directory -Path $PluginsDir -Force | Out-Null
  $plugins = [IO.Path]::GetFullPath($PluginsDir).TrimEnd('\')
  $target = [IO.Path]::GetFullPath((Join-Path $plugins 'farmtogether2'))
  if ((Split-Path -Parent $target) -ne $plugins) { throw 'Extension target escapes plugins directory' }
  if (Test-Path -LiteralPath $target) { Remove-Item -LiteralPath $target -Recurse -Force }
  Expand-Archive -LiteralPath $ExtensionZip -DestinationPath $target -Force
  if (-not (Test-Path -LiteralPath (Join-Path $target 'index.js'))) { throw "extension did not extract to $target" }
  if ($Log) { & $Log "extension installed: $target" }
}
