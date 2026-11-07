# build-host side: dot-source to get Import-Rig, which loads rig.config.psd1 and adds derived paths.
function Import-Rig {
  $rig = Import-PowerShellDataFile (Join-Path $PSScriptRoot 'rig.config.psd1')
  # scp wants /G:/dir/sub for a Windows path on the OpenSSH server
  $rig.RemoteRootScp = '/' + $rig.RemoteRoot.Replace([string][char]92, '/')
  $rig
}
