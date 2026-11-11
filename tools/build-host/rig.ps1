# build-host side: dot-source to get Import-Rig, which loads rig.config.psd1 and adds derived paths,
# plus the shared ssh/scp resolution (ssh-tools.ps1: Use-AnuOpenSsh, Invoke-AnuSsh, Invoke-AnuScp).
. (Join-Path $PSScriptRoot 'remote\rig-config.ps1')
. (Join-Path $PSScriptRoot 'ssh-tools.ps1')
function Import-Rig {
  $rig = Import-RigConfig (Join-Path $PSScriptRoot 'rig.config.psd1')
  # scp wants /G:/dir/sub for a Windows path on the OpenSSH server
  $rig.RemoteRootScp = '/' + $rig.RemoteRoot.Replace([string][char]92, '/')
  $rig
}

# The single BepInEx loader spec (version, file, url, sha256) is the "loader" object of scripts/setup/ft2-pack.json,
# the same manifest build-ft2-pack.ps1 uses. This writes just that object to a temp file for scp to
# <RemoteRoot>\bepinex-loader.json, which install-bepinex-remote.ps1 reads. Returns the temp file path.
function Export-LoaderSpec {
  $manifest = Join-Path $PSScriptRoot '..\..\scripts\setup\ft2-pack.json'
  $loader = (Get-Content -LiteralPath $manifest -Raw | ConvertFrom-Json).loader
  foreach ($k in 'version', 'file', 'url', 'sha256') { if (-not $loader.$k) { throw "loader.$k missing in $manifest" } }
  $out = Join-Path ([IO.Path]::GetTempPath()) 'bepinex-loader.json'
  $loader | ConvertTo-Json | Set-Content -LiteralPath $out -Encoding ASCII
  $out
}
