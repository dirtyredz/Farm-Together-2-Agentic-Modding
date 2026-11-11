# Offline tests for remote/console-session.ps1 (the shared console time-share mechanism). Scheduled tasks,
# sessions, processes and sleeps are mocked; nothing switches, registers or launches. Pester 3.4+.
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
. (Join-Path $here '..\remote\sessions.ps1')
. (Join-Path $here '..\remote\console-session.ps1')

$rig = @{ DavidUser = 'maintainer'; CiUser = 'cd-ci'; DavidAccount = 'build-host\maintainer'
  Tasks = @{ GameSession = 'FT2 Game Session'; ToDavid = 'FT2 Console To maintainer'; ToCdCi = 'FT2 Console To CdCi' } }

function Invoke-Session([string]$Flag = 'ok', [switch]$DryRun, [int]$Timeout = 10) {
  $act = { param($OutDir) if ($Flag) { Set-Content -LiteralPath (Join-Path $OutDir 'done.flag') -Value $Flag }; New-ScheduledTaskAction -Execute 'ACTION.exe' }.GetNewClosure()
  $script:runN++
  Invoke-AnuConsoleSession -Rig $rig -RunId "t$($script:runN)" -WaitMinutes 0 -TimeoutSeconds $Timeout -DryRun:$DryRun `
    -CheckOperation { param($OutDir) 0 } -CreateSessionAction $act -Root $TestDrive
}
$script:runN = 0

Describe 'Invoke-AnuConsoleSession' {
  Mock Write-Host {}
  Mock Start-Sleep {}
  Mock Get-Process {}
  Mock Get-ScheduledTask { [pscustomobject]@{ State = 'Ready' } }
  Mock Start-ScheduledTask {}
  Mock Register-ScheduledTask {}
  Mock Unregister-ScheduledTask {}
  Mock Get-AnuSessions { [pscustomobject]@{ User = 'maintainer'; Id = 2; State = 'Disc'; Line = 'maintainer line' }; [pscustomobject]@{ User = 'cd-ci'; Id = 1; State = 'Active'; Line = 'ci line' } }
  Mock Test-ConsoleOwner { $true }

  Context 'dry run: checks only, never registers, unregisters or switches' { It 'behaves' {
    Invoke-Session -DryRun | Should Be 0
    Assert-MockCalled Register-ScheduledTask -Times 0 -Exactly -Scope It
    Assert-MockCalled Unregister-ScheduledTask -Times 0 -Exactly -Scope It
    Assert-MockCalled Start-ScheduledTask -Times 0 -Exactly -Scope It
  } }

  Context 'success: switches to maintainer, runs the task, removes it, hands back to cd-ci' { It 'behaves' {
    Invoke-Session 'ok' | Should Be 0
    Assert-MockCalled Start-ScheduledTask -ParameterFilter { $TaskName -eq 'FT2 Console To maintainer' } -Times 1 -Exactly -Scope It
    Assert-MockCalled Register-ScheduledTask -ParameterFilter { $TaskName -eq 'FT2 Game Session' -and $Action.Execute -eq 'ACTION.exe' } -Times 1 -Exactly -Scope It
    Assert-MockCalled Unregister-ScheduledTask -Times 1 -Exactly -Scope It
    Assert-MockCalled Start-ScheduledTask -ParameterFilter { $TaskName -eq 'FT2 Console To CdCi' } -Times 1 -Exactly -Scope It
  } }

  Context 'error, malformed and missing done.flag are 7, and still hand back' { It 'behaves' {
    Invoke-Session 'error' | Should Be 7
    Invoke-Session 'garbage' | Should Be 7
    Invoke-Session '' -Timeout 4 | Should Be 7
    Assert-MockCalled Start-ScheduledTask -ParameterFilter { $TaskName -eq 'FT2 Console To CdCi' } -Times 3 -Exactly -Scope It
  } }

  Context 'CI busy past the wait is 3 and switches nothing' { It 'behaves' {
    Mock Get-Process { [pscustomobject]@{ Name = 'Runner.Worker' } } -ParameterFilter { $Name -contains 'Runner.Worker' }
    Invoke-Session | Should Be 3
    Assert-MockCalled Start-ScheduledTask -Times 0 -Exactly -Scope It
  } }

  Context 'another FT2 operation task running is 3 and is left alone' { It 'behaves' {
    Mock Get-ScheduledTask { [pscustomobject]@{ State = 'Running' } }
    Invoke-Session | Should Be 3
    Assert-MockCalled Unregister-ScheduledTask -Times 0 -Exactly -Scope It
    Assert-MockCalled Start-ScheduledTask -Times 0 -Exactly -Scope It
  } }

  Context 'no maintainer session is 4; locked maintainer session is 5' { It 'behaves' {
    Mock Get-AnuSessions { [pscustomobject]@{ User = 'cd-ci'; Id = 1; State = 'Active'; Line = 'ci' } }
    Invoke-Session | Should Be 4
    Mock Get-AnuSessions { [pscustomobject]@{ User = 'maintainer'; Id = 2; State = 'Disc'; Line = 'd' } }
    Mock Get-Process { [pscustomobject]@{ SessionId = 2 } } -ParameterFilter { $Name -contains 'LogonUI' }
    Invoke-Session | Should Be 5
    Assert-MockCalled Start-ScheduledTask -Times 0 -Exactly -Scope It
  } }

  Context 'acquisition failure (maintainer never on console) is 7 and still hands back' { It 'behaves' {
    Mock Test-ConsoleOwner { $User -ne 'maintainer' }
    Invoke-Session | Should Be 7
    Assert-MockCalled Register-ScheduledTask -Times 0 -Exactly -Scope It
    Assert-MockCalled Start-ScheduledTask -ParameterFilter { $TaskName -eq 'FT2 Console To CdCi' } -Times 1 -Exactly -Scope It
  } }

  Context 'a task-cleanup exception cannot skip the hand-back; ok + failed cleanup is 7' { It 'behaves' {
    Mock Unregister-ScheduledTask { throw 'access denied' }
    Invoke-Session 'ok' | Should Be 7
    Assert-MockCalled Start-ScheduledTask -ParameterFilter { $TaskName -eq 'FT2 Console To CdCi' } -Times 1 -Exactly -Scope It
  } }

  Context 'hand-back failure is 6 and wins over an operation failure' { It 'behaves' {
    Mock Test-ConsoleOwner { $User -ne 'cd-ci' }
    Mock Invoke-Expression {}
    Invoke-Session 'error' | Should Be 6
  } }

  Context 'an invalid or reused RunId is 1' { It 'behaves' {
    Invoke-AnuConsoleSession -Rig $rig -RunId '..\x' -TimeoutSeconds 5 -CheckOperation { 0 } -CreateSessionAction { } -Root $TestDrive | Should Be 1
    $null = New-Item -ItemType Directory (Join-Path $TestDrive 'runs\dup') -Force
    Invoke-AnuConsoleSession -Rig $rig -RunId 'dup' -TimeoutSeconds 5 -CheckOperation { 0 } -CreateSessionAction { } -Root $TestDrive | Should Be 1
  } }

  Context 'a failing operation check is returned before anything switches' { It 'behaves' {
    Invoke-AnuConsoleSession -Rig $rig -RunId 'chk' -WaitMinutes 0 -TimeoutSeconds 5 -CheckOperation { param($o) 1 } -CreateSessionAction { } -Root $TestDrive | Should Be 1
    Assert-MockCalled Start-ScheduledTask -Times 0 -Exactly -Scope It
  } }
}

Describe 'ConvertTo-AnuTaskArgument' {
  Context 'quotes paths with spaces and apostrophes literally' { It 'behaves' {
    ConvertTo-AnuTaskArgument "G:\Steam Library\Farm Together 2\it's" | Should Be "`"G:\Steam Library\Farm Together 2\it's`""
  } }
  It 'refuses double quotes and a trailing backslash' {
    { ConvertTo-AnuTaskArgument 'a"b' } | Should Throw
    { ConvertTo-AnuTaskArgument 'G:\dir\' } | Should Throw
  }
}
