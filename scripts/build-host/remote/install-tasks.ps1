# Runs ON build-host (sent by ..\deploy.ps1). Registers the three FT2 SYSTEM tasks. Idempotent.
param([string]$Root = 'G:\farm-together-2-ci')
$ErrorActionPreference = 'Stop'
$sw = "$Root\console-switch.ps1"
function Act($a) { New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -NonInteractive -ExecutionPolicy Bypass -File `"$sw`" $a" }
$sys = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
$set = New-ScheduledTaskSettingsSet -ExecutionTimeLimit (New-TimeSpan -Minutes 5) -MultipleInstances Parallel
# Event trigger: maintainer's session disconnected (TerminalServices-LocalSessionManager event 24).
$cls = Get-CimClass -ClassName MSFT_TaskEventTrigger -Namespace Root/Microsoft/Windows/TaskScheduler
$trg = New-CimInstance -CimClass $cls -ClientOnly
$trg.Enabled = $true
$trg.Subscription = '<QueryList><Query Id="0" Path="Microsoft-Windows-TerminalServices-LocalSessionManager/Operational"><Select Path="Microsoft-Windows-TerminalServices-LocalSessionManager/Operational">*[System[(EventID=24)]] and *[UserData[EventXML[User="build-host\maintainer"]]]</Select></Query></QueryList>'
Register-ScheduledTask -TaskPath '\' -TaskName 'FT2 Console Handback' -Action (Act '-User cd-ci -SkipIfActive maintainer') -Trigger $trg -Principal $sys -Settings $set -Force | Out-Null
Register-ScheduledTask -TaskPath '\' -TaskName 'FT2 Console To maintainer' -Action (Act '-User maintainer -DelaySeconds 0') -Principal $sys -Settings $set -Force | Out-Null
Register-ScheduledTask -TaskPath '\' -TaskName 'FT2 Console To CdCi' -Action (Act '-User cd-ci -DelaySeconds 0') -Principal $sys -Settings $set -Force | Out-Null
Get-ScheduledTask 'FT2 *' | % { "{0} -> {1}" -f $_.TaskName, ($_.Actions[0].Arguments) }
# Event trigger: an RDP connection arrived (RemoteConnectionManager event 261). Win10 Pro holds an
# incoming login of another user for ~30 s behind a console-user prompt and then refuses it, so
# disconnect (not log off) cd-ci's console session at once. The disconnect-triggered handback above
# gives the console back afterwards.
$trg2 = New-CimInstance -CimClass $cls -ClientOnly
$trg2.Enabled = $true
$trg2.Subscription = '<QueryList><Query Id="0" Path="Microsoft-Windows-TerminalServices-RemoteConnectionManager/Operational"><Select Path="Microsoft-Windows-TerminalServices-RemoteConnectionManager/Operational">*[System[(EventID=261)]]</Select></Query></QueryList>'
Register-ScheduledTask -TaskPath '\' -TaskName 'FT2 Console Prep RDP' -Action (Act '-DisconnectUser cd-ci -DelaySeconds 0') -Trigger $trg2 -Principal $sys -Settings $set -Force | Out-Null
Get-ScheduledTask 'FT2 Console Prep RDP' | % { "{0} -> {1}" -f $_.TaskName, ($_.Actions[0].Arguments) }
# Fast path for the same problem: a boot-time SYSTEM loop (rdp-watcher.ps1) that reacts to the TCP
# connection itself instead of waiting for the event.
$wset = New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances IgnoreNew -RestartCount 99 -RestartInterval (New-TimeSpan -Minutes 1) -StartWhenAvailable
$wact = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -NonInteractive -ExecutionPolicy Bypass -File `"$Root\rdp-watcher.ps1`""
Register-ScheduledTask -TaskPath '\' -TaskName 'FT2 RDP Watcher' -Action $wact -Trigger (New-ScheduledTaskTrigger -AtStartup) -Principal $sys -Settings $wset -Force | Out-Null
if ((Get-ScheduledTask 'FT2 RDP Watcher').State -ne 'Running') { Start-ScheduledTask 'FT2 RDP Watcher' }
Get-ScheduledTask 'FT2 RDP Watcher' | % { "{0} state {1}" -f $_.TaskName, $_.State }
