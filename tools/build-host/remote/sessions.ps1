# ON build-host: dot-source to get Get-AnuSessions (the single parser of 'query session' output).
# Columns: SESSIONNAME USERNAME ID STATE TYPE DEVICE. Name or user can be blank (a disconnected
# session has no name; listeners and the services session have no user). States Windows prints:
# Active, Disc, Conn, ConnQuery, Shadow, Listen, Idle, Down, Init, Reset.
$script:AnuSessionStates = 'Active', 'Disc', 'ConnQuery', 'Conn', 'Shadow', 'Listen', 'Idle', 'Down', 'Init', 'Reset'
function Get-AnuSessions {
  $re = '^(?<cur>[> ])(?<name>\S*)\s+(?:(?<user>\S+)\s+)?(?<id>\d+)\s+(?<state>' + ($script:AnuSessionStates -join '|') + ')\b'
  foreach ($l in (& query.exe session 2>$null)) {
    if ($l -match $re) {
      [pscustomobject]@{
        User    = $Matches.user          # $null for listeners / blank rows
        Id      = [int]$Matches.id
        State   = $Matches.state
        Name    = $Matches.name
        Console = ($Matches.name -ieq 'console')
        Current = ($Matches.cur -eq '>')
        Line    = $l.Trim()
      }
    }
  }
}

# True when $User's session is Active on the physical console (the one definition of "has the console").
function Test-ConsoleOwner([string]$User) {
  [bool](@(Get-AnuSessions) | ? { $_.User -ieq $User -and $_.Console -and $_.State -eq 'Active' })
}
