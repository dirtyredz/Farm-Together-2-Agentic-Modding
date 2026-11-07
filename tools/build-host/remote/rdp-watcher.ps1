<#
.SYNOPSIS
  ON build-host (SYSTEM task 'FT2 RDP Watcher', started at boot): disconnect cd-ci's console session the
  moment an RDP connection arrives, before Windows 10 starts its ~30 s console-user prompt.
.DESCRIPTION
  Windows 10 Pro refuses another user's RDP login after 30 s unless the console user answers a
  prompt. The event-triggered task 'FT2 Console Prep RDP' is ~1 s too slow, so this loop polls the
  TCP table every 200 ms for an Established connection to port 3389 from another host and runs
  console-switch.ps1 -DisconnectUser cd-ci. cd-ci's session is only disconnected (stays alive); the
  disconnect-triggered 'FT2 Console Handback' task returns the console to it afterwards.
  Log: G:\farm-together-2-ci\logs\rdp-watcher.log. Runs until stopped.
#>
$ErrorActionPreference = 'Continue'
$rig = Import-PowerShellDataFile (Join-Path $PSScriptRoot 'rig.config.psd1')
$logDir = Join-Path $PSScriptRoot 'logs'; New-Item -ItemType Directory $logDir -Force | Out-Null
$log = Join-Path $logDir 'rdp-watcher.log'
function Log($m) { Add-Content $log ("{0} {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $m) }
Log 'watcher started'
$seen = @{}
while ($true) {
  try {
    $c = [Net.NetworkInformation.IPGlobalProperties]::GetIPGlobalProperties().GetActiveTcpConnections() |
      Where-Object { $_.LocalEndPoint.Port -eq 3389 -and $_.State -eq 'Established' }
    foreach ($x in $c) {
      $k = $x.RemoteEndPoint.ToString()
      if (-not $seen.ContainsKey($k)) {
        $seen[$k] = Get-Date
        Log "RDP connection from ${k}: disconnecting $($rig.CiUser) console session"
        & (Join-Path $PSScriptRoot 'console-switch.ps1') -DisconnectUser $($rig.CiUser) -DelaySeconds 0
      }
    }
    foreach ($k in @($seen.Keys)) { if (((Get-Date) - $seen[$k]).TotalMinutes -gt 10 -and -not ($c | ? { $_.RemoteEndPoint.ToString() -eq $k })) { $seen.Remove($k) } }
  } catch { Log "ERROR: $($_.Exception.Message)" }
  Start-Sleep -Milliseconds 200
}
