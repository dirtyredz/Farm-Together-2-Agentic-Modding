# build-host side: dot-source to get Import-Rig, which loads rig.config.psd1 and adds derived paths.
. (Join-Path $PSScriptRoot 'remote\rig-config.ps1')
function Import-Rig {
  $rig = Import-RigConfig (Join-Path $PSScriptRoot 'rig.config.psd1')
  # scp wants /G:/dir/sub for a Windows path on the OpenSSH server
  $rig.RemoteRootScp = '/' + $rig.RemoteRoot.Replace([string][char]92, '/')
  $rig
}
