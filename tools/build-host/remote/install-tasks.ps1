# Runs ON build-host (sent by ../deploy.ps1). Registers the five FT2 SYSTEM tasks. Idempotent.
# Names, accounts and the deploy root come from rig.config.psd1 (deployed beside this script).
param([string]$Root = $PSScriptRoot)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'rig-config.ps1')
$rig = Import-RigConfig (Join-Path $PSScriptRoot 'rig.config.psd1')
$tk = $rig.Tasks; $maintainer = $rig.DavidUser; $ci = $rig.CiUser
$sw = "$Root\console-switch.ps1"
function Act($a) { New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -NonInteractive -ExecutionPolicy Bypass -File `"$sw`" $a" }
$sys = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
$set = New-ScheduledTaskSettingsSet -ExecutionTimeLimit (New-TimeSpan -Minutes 5) -MultipleInstances Parallel
# Event trigger: maintainer's session disconnected (TerminalServices-LocalSessionManager event 24).
$cls = Get-CimClass -ClassName MSFT_TaskEventTrigger -Namespace Root/Microsoft/Windows/TaskScheduler
$trg = New-CimInstance -CimClass $cls -ClientOnly
$trg.Enabled = $true
$trg.Subscription = "<QueryList><Query Id=`"0`" Path=`"Microsoft-Windows-TerminalServices-LocalSessionManager/Operational`"><Select Path=`"Microsoft-Windows-TerminalServices-LocalSessionManager/Operational`">*[System[(EventID=24)]] and *[UserData[EventXML[User=`"$($rig.DavidAccount)`"]]]</Select></Query></QueryList>"
Register-ScheduledTask -TaskPath '\' -TaskName $tk.Handback -Action (Act "-User $ci -SkipIfActive $maintainer") -Trigger $trg -Principal $sys -Settings $set -Force | Out-Null
Register-ScheduledTask -TaskPath '\' -TaskName $tk.ToDavid -Action (Act "-User $maintainer -DelaySeconds 0") -Principal $sys -Settings $set -Force | Out-Null
Register-ScheduledTask -TaskPath '\' -TaskName $tk.ToCdCi -Action (Act "-User $ci -DelaySeconds 0") -Principal $sys -Settings $set -Force | Out-Null
Get-ScheduledTask "FT2 *" | % { "{0} -> {1}" -f $_.TaskName, ($_.Actions[0].Arguments) }
# Event trigger: an RDP connection arrived (RemoteConnectionManager event 261). Win10 Pro holds an
# incoming login of another user for ~30 s behind a console-user prompt and then refuses it, so
# disconnect (not log off) cd-ci's console session at once. The disconnect-triggered handback above
# gives the console back afterwards.
$trg2 = New-CimInstance -CimClass $cls -ClientOnly
$trg2.Enabled = $true
$trg2.Subscription = '<QueryList><Query Id="0" Path="Microsoft-Windows-TerminalServices-RemoteConnectionManager/Operational"><Select Path="Microsoft-Windows-TerminalServices-RemoteConnectionManager/Operational">*[System[(EventID=261)]]</Select></Query></QueryList>'
Register-ScheduledTask -TaskPath '\' -TaskName $tk.PrepRdp -Action (Act "-DisconnectUser $ci -DelaySeconds 0") -Trigger $trg2 -Principal $sys -Settings $set -Force | Out-Null
Get-ScheduledTask $tk.PrepRdp | % { "{0} -> {1}" -f $_.TaskName, ($_.Actions[0].Arguments) }
# Fast path for the same problem: a boot-time SYSTEM loop (rdp-watcher.ps1) that reacts to the TCP
# connection itself instead of waiting for the event.
$wset = New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances IgnoreNew -RestartCount 99 -RestartInterval (New-TimeSpan -Minutes 1) -StartWhenAvailable
$wact = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -NonInteractive -ExecutionPolicy Bypass -File `"$Root\rdp-watcher.ps1`""
Register-ScheduledTask -TaskPath '\' -TaskName $tk.RdpWatcher -Action $wact -Trigger (New-ScheduledTaskTrigger -AtStartup) -Principal $sys -Settings $wset -Force | Out-Null
if ((Get-ScheduledTask $tk.RdpWatcher).State -ne 'Running') { Start-ScheduledTask $tk.RdpWatcher }
Get-ScheduledTask $tk.RdpWatcher | % { "{0} state {1}" -f $_.TaskName, $_.State }
