# Dot-source (build-host via rig.ps1, build-host via the remote scripts): Import-RigConfig loads
# rig.config.psd1 and adds the derived values every script shares, so each is built exactly once.
function Import-RigConfig([string]$Path) {
  $rig = Import-PowerShellDataFile $Path
  $rig.DavidAccount = "$($rig.ComputerName)\$($rig.DavidUser)"   # e.g. build-host\maintainer (event filters, task principals, cmdkey)
  $rig
}