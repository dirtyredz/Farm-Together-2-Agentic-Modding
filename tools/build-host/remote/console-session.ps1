# ON build-host: dot-source (after rig-config.ps1 and sessions.ps1) to get Invoke-AnuConsoleSession, the ONE
# console time-share mechanism every FT2 operation uses: CI-idle wait -> maintainer-session checks ->
# operation checks -> console to maintainer -> the transient operation task runs as maintainer -> wait for
# done.flag -> remove the task -> ALWAYS hand the console back to cd-ci and verify it.
# Operations (ft2-test-remote.ps1, ft2-vortex-remote.ps1) supply only their checks and their fixed
# session invocation; they never receive script names or argument strings from ssh.
# Statuses: 0 ok (or dry-run checks passed); 1 invalid input / prerequisite; 3 CI busy past the wait,
# or another FT2 operation task already running; 4 no maintainer session; 5 maintainer session locked;
# 6 HAND-BACK FAILED (cd-ci not Active on console); 7 acquisition, operation, cleanup or completion timeout.

$script:AnuRunLog = $null

function Write-AnuRunLog([string]$Message) {
  $l = '{0} {1}' -f (Get-Date -Format 'HH:mm:ss'), $Message
  if ($script:AnuRunLog) { try { Add-Content -LiteralPath $script:AnuRunLog -Value $l } catch { Write-Host "(run.log write failed: $($_.Exception.Message))" } }
  Write-Host $l
}

# runs\<RunId> under $Root. RunId must be one safe folder name and must not exist yet.
function New-AnuRunDir([string]$Root, [string]$RunId) {
  if ($RunId -notmatch '^[A-Za-z0-9][A-Za-z0-9._-]{0,79}$' -or $RunId -match '\.\.') { throw "invalid RunId '$RunId' (one folder name: letters, digits, . _ -)" }
  $dir = Join-Path (Join-Path $Root 'runs') $RunId
  if (Test-Path -LiteralPath $dir) { throw "RunId '$RunId' already used ($dir)" }
  New-Item -ItemType Directory -Path $dir -Force | Out-Null
  $dir
}

# One argument for a scheduled-task command line (parsed by powershell.exe as a Windows command line).
# Double quotes and a trailing backslash cannot be carried safely, so they are refused, never mangled.
function ConvertTo-AnuTaskArgument([string]$Value) {
  if ($Value -match '["\r\n\0]' -or $Value.EndsWith('\')) { throw "value not allowed in a task argument (no double quote, line break, NUL or trailing backslash): $Value" }
  '"' + $Value + '"'
}

# Task Scheduler objects and command-line serialization stay inside this mechanism.
function New-AnuSessionTaskAction([hashtable]$SessionInvocation, [string]$OutDir) {
  if ($SessionInvocation.ScriptPath -isnot [string] -or -not $SessionInvocation.ScriptPath -or
      $SessionInvocation.Arguments -isnot [hashtable]) { throw 'session invocation requires ScriptPath and an Arguments hashtable' }
  $parts = @('-NoProfile -ExecutionPolicy Bypass -File', (ConvertTo-AnuTaskArgument $SessionInvocation.ScriptPath),
    '-OutDir', (ConvertTo-AnuTaskArgument $OutDir))
  foreach ($name in @($SessionInvocation.Arguments.Keys | Sort-Object)) {
    if ($name -notmatch '^[A-Za-z][A-Za-z0-9]*$' -or $name -ieq 'OutDir') { throw "invalid session argument name: $name" }
    $value = $SessionInvocation.Arguments[$name]
    if ($value -is [bool]) { if ($value) { $parts += "-$name" }; continue }
    if ($value -isnot [string] -and $value -isnot [int]) { throw "unsupported session argument type: $name" }
    $parts += "-$name"
    $parts += ConvertTo-AnuTaskArgument ([string]$value)
  }
  New-ScheduledTaskAction -Execute 'powershell.exe' -Argument ($parts -join ' ')
}

function Wait-AnuConsoleOwner([string]$User, [int]$Seconds) {
  for ($i = 0; $i -lt $Seconds; $i += 2) { if (Test-ConsoleOwner $User) { return $true }; Start-Sleep -Seconds 2 }
  $false
}

# Start a SYSTEM console-switch task and wait (max 60 s) for it to finish.
function Invoke-AnuSwitchTask([string]$Name) {
  Start-ScheduledTask -TaskName $Name; Start-Sleep -Seconds 2
  for ($i = 0; $i -lt 60 -and (Get-ScheduledTask -TaskName $Name).State -eq 'Running'; $i++) { Start-Sleep -Seconds 1 }
}

# CI idle, maintainer signed in and unlocked, no other FT2 operation running. Returns 0, 3, 4 or 5.
function Test-AnuConsolePreconditions([hashtable]$Rig, [int]$WaitMinutes) {
  $deadline = (Get-Date).AddMinutes($WaitMinutes)
  while (Get-Process Runner.Worker -ErrorAction SilentlyContinue) {
    if ((Get-Date) -ge $deadline) { Write-AnuRunLog "CI busy (Runner.Worker running) for $WaitMinutes min: giving up"; return 3 }
    Write-AnuRunLog 'CI job active (Runner.Worker); waiting 30 s'; Start-Sleep -Seconds 30
  }
  Write-AnuRunLog 'CI idle (no Runner.Worker)'
  $task = Get-ScheduledTask -TaskName $Rig.Tasks.GameSession -ErrorAction SilentlyContinue
  if ($task -and $task.State -eq 'Running') { Write-AnuRunLog "another FT2 operation is running (task '$($Rig.Tasks.GameSession)'); not touching it"; return 3 }
  $d = @(Get-AnuSessions) | Where-Object { $_.User -ieq $Rig.DavidUser -and $_.Id -gt 0 } | Select-Object -First 1
  if (-not $d) { Write-AnuRunLog "No $($Rig.DavidUser) session. Sign in once over Remote Desktop (then just close the window, do not sign out)."; return 4 }
  $locked = Get-Process LogonUI, LockApp -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq $d.Id }
  if ($locked -and $d.State -ne 'Active') { Write-AnuRunLog "$($Rig.DavidUser) session $($d.Id) is locked (LockApp/LogonUI present): unlock it once over RDP"; return 5 }
  Write-AnuRunLog "$($Rig.DavidUser) session $($d.Id) state $($d.State); $($Rig.CiUser): $((@(Get-AnuSessions) | Where-Object { $_.User -ieq $Rig.CiUser } | ForEach-Object Line))"
  0
}

# Reads done.flag: 'ok', 'error', '' (not written yet) or the malformed content.
function Read-AnuDoneFlag([string]$Path) {
  if (-not (Test-Path -LiteralPath $Path)) { return '' }
  $raw = Get-Content -LiteralPath $Path -Raw -ErrorAction SilentlyContinue
  if ($null -eq $raw) { return '' }
  $raw.Trim()
}

# Console to maintainer, register + start the operation task, wait for done.flag. Returns 0 or 7.
function Invoke-AnuConsoleOperation([hashtable]$Rig, [string]$OutDir, [int]$TimeoutSeconds, [hashtable]$SessionInvocation) {
  Invoke-AnuSwitchTask $Rig.Tasks.ToDavid
  if (-not (Wait-AnuConsoleOwner $Rig.DavidUser 20)) { Write-AnuRunLog "FAILED: $($Rig.DavidUser) is not Active on console after switch"; return 7 }
  Write-AnuRunLog "$($Rig.DavidUser) on console"
  $act = New-AnuSessionTaskAction $SessionInvocation $OutDir
  $pr = New-ScheduledTaskPrincipal -UserId $Rig.DavidAccount -LogonType Interactive
  Register-ScheduledTask -TaskName $Rig.Tasks.GameSession -Action $act -Principal $pr -Force | Out-Null
  $script:AnuTaskRegistered = $true
  Start-ScheduledTask -TaskName $Rig.Tasks.GameSession
  $flag = Join-Path $OutDir 'done.flag'
  $state = ''
  for ($i = 0; $i -lt $TimeoutSeconds; $i += 2) { $state = Read-AnuDoneFlag $flag; if ($state) { break }; Start-Sleep -Seconds 2 }
  if (-not $state) { $state = Read-AnuDoneFlag $flag }
  if (-not $state) { Write-AnuRunLog "FAILED: operation did not finish in $TimeoutSeconds s"; return 7 }
  if ($state -eq 'ok') { Write-AnuRunLog 'operation ok'; return 0 }
  if ($state -eq 'error') { Write-AnuRunLog 'FAILED: operation reported error (see session.log)'; return 7 }
  Write-AnuRunLog "FAILED: done.flag malformed ('$state')"; 7
}

function Remove-AnuOperationTask([hashtable]$Rig) {
  try { Unregister-ScheduledTask -TaskName $Rig.Tasks.GameSession -Confirm:$false -ErrorAction Stop; $true }
  catch { Write-AnuRunLog "FAILED: could not remove task '$($Rig.Tasks.GameSession)': $($_.Exception.Message)"; $false }
}

function Invoke-AnuConsoleHandBack([hashtable]$Rig) {
  try {
    Invoke-AnuSwitchTask $Rig.Tasks.ToCdCi
    if (Wait-AnuConsoleOwner $Rig.CiUser 30) { Write-AnuRunLog "hand-back verified: $($Rig.CiUser) Active on console"; return $true }
    Write-AnuRunLog ("FAILED: HAND-BACK FAILED - $($Rig.CiUser) is not Active on console. query user: " + ((& query.exe user 2>&1) -join ' | '))
  } catch { Write-AnuRunLog "FAILED: HAND-BACK FAILED - $($_.Exception.Message)" }
  $false
}

# The mechanism. CheckOperation { param($OutDir) ... ; return 0|1 } runs read-only checks (also in a dry run).
# SessionInvocation contains ScriptPath and Arguments (strings, integers or boolean switches).
# Never exits; returns the status for the adapter to exit with.
function Invoke-AnuConsoleSession {
  param([Parameter(Mandatory)][hashtable]$Rig, [Parameter(Mandatory)][string]$RunId, [int]$WaitMinutes = 30,
    [Parameter(Mandatory)][int]$TimeoutSeconds, [switch]$DryRun,
    [Parameter(Mandatory)][scriptblock]$CheckOperation, [Parameter(Mandatory)][hashtable]$SessionInvocation,
    [string]$Root = $PSScriptRoot)
  $script:AnuRunLog = $null
  try { $out = New-AnuRunDir $Root $RunId } catch { Write-AnuRunLog "FAILED: $($_.Exception.Message)"; return 1 }
  $script:AnuRunLog = Join-Path $out 'run.log'
  $script:AnuTaskRegistered = $false
  Write-AnuRunLog "run $RunId ($(if ($DryRun) { 'dry run' } else { 'execute' })), timeout $TimeoutSeconds s"
  try {
    $code = Test-AnuConsolePreconditions $Rig $WaitMinutes
    if ($code -eq 0) { $code = [int](@(& $CheckOperation $out)[-1]) }
  } catch { Write-AnuRunLog "FAILED: checks: $($_.Exception.Message)"; $code = 1 }
  if ($code -ne 0) { Write-AnuRunLog 'console not switched; nothing to hand back'; return $code }
  if ($DryRun) { Write-AnuRunLog 'dry run: checks passed, nothing switched'; return 0 }

  $code = 7
  try { $code = Invoke-AnuConsoleOperation $Rig $out $TimeoutSeconds $SessionInvocation }
  catch { Write-AnuRunLog "FAILED: $($_.Exception.Message)"; $code = 7 }
  finally {
    # Independent: a cleanup failure must never skip the hand-back. Hand-back is required from the
    # moment the switch to maintainer was attempted.
    $cleaned = if ($script:AnuTaskRegistered) { Remove-AnuOperationTask $Rig } else { $true }
    $handedBack = Invoke-AnuConsoleHandBack $Rig
  }
  if (-not $handedBack) { return 6 }
  if (-not $cleaned -and $code -eq 0) { return 7 }
  $code
}
