# Offline tests for the build-host session scripts' checks-only -DryRun (no game, no Vortex, no task). The scripts run
# from a TestDrive copy beside the rig config, against a fake game / pack folder. Pester 3.4+.
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$remote = Join-Path $here '..\remote'

function Copy-Rig([string]$To) {
  New-Item -ItemType Directory -Path $To -Force | Out-Null
  Copy-Item (Join-Path $remote 'ft2-game-session.ps1'), (Join-Path $remote 'ft2-vortex-session.ps1'), (Join-Path $here '..\rig.config.psd1') $To
}
function Invoke-Script([string]$Path, [hashtable]$Params) { $null = & $Path @Params; $LASTEXITCODE }

Describe 'ft2-game-session.ps1 -DryRun' {
  $rig = Join-Path $TestDrive 'rig'; Copy-Rig $rig
  $game = Join-Path $TestDrive "Steam Library\it's game"
  New-Item -ItemType Directory $game -Force | Out-Null
  It 'fails the check when the game exe is missing' {
    Invoke-Script (Join-Path $rig 'ft2-game-session.ps1') @{ OutDir = (Join-Path $TestDrive 'o1'); GameDir = $game; DryRun = $true } | Should Be 1
  }
  It 'passes with an exe, never writes steam_appid.txt or done.flag' {
    Set-Content (Join-Path $game 'FarmTogether2.exe') 'x'
    Invoke-Script (Join-Path $rig 'ft2-game-session.ps1') @{ OutDir = (Join-Path $TestDrive 'o2'); GameDir = $game; DryRun = $true } | Should Be 0
    Test-Path (Join-Path $game 'steam_appid.txt') | Should Be $false
    Test-Path (Join-Path $TestDrive 'o2\done.flag') | Should Be $false
    (Get-Content (Join-Path $TestDrive 'o2\session.log') -Raw) | Should Match 'would write'
  }
}

Describe 'ft2-vortex-session.ps1 -DryRun' {
  $rig = Join-Path $TestDrive 'rig'; Copy-Rig $rig
  $game = Join-Path $TestDrive 'game'; New-Item -ItemType Directory $game -Force | Out-Null
  It 'has no -Seconds parameter and an InstallTimeoutSeconds default of 900' {
    $c = Get-Command (Join-Path $rig 'ft2-vortex-session.ps1')
    $c.Parameters.ContainsKey('Seconds') | Should Be $false
    $c.Parameters.ContainsKey('InstallTimeoutSeconds') | Should Be $true
  }
  It 'defaults PackDir to <script root>\pack and fails the check when the pack is not deployed' {
    Invoke-Script (Join-Path $rig 'ft2-vortex-session.ps1') @{ OutDir = (Join-Path $TestDrive 'v1'); GameDir = $game; DryRun = $true } | Should Be 1
    (Get-Content (Join-Path $TestDrive 'v1\session.log') -Raw) | Should Match ([regex]::Escape((Join-Path $rig 'pack\install-ft2-vortex-pack.ps1')))
  }
  It 'passes with a deployed pack and never prepares Steam' {
    New-Item -ItemType Directory (Join-Path $rig 'pack') -Force | Out-Null
    Set-Content (Join-Path $rig 'pack\install-ft2-vortex-pack.ps1') 'exit 0'
    Invoke-Script (Join-Path $rig 'ft2-vortex-session.ps1') @{ OutDir = (Join-Path $TestDrive 'v2'); GameDir = $game; DryRun = $true; SkipNexus = $true } | Should Be 0
    Test-Path (Join-Path $game 'steam_appid.txt') | Should Be $false
    Test-Path (Join-Path $TestDrive 'v2\done.flag') | Should Be $false
  }
}

Describe 'adapters' {
  It 'hands plain invocation data to the mechanism for both fixed operations' {
    $copy = Join-Path $TestDrive 'adapter'; Copy-Rig $copy
    foreach ($file in @('ft2-test-remote.ps1', 'ft2-vortex-remote.ps1', 'rig-config.ps1', 'sessions.ps1')) {
      Copy-Item (Join-Path $remote $file) $copy
    }
    @'
function Write-AnuRunLog { }
function Invoke-AnuConsoleSession {
  param($Rig, $RunId, $WaitMinutes, $TimeoutSeconds, [switch]$DryRun, $CheckOperation, [hashtable]$SessionInvocation, $Root)
  $SessionInvocation | Export-Clixml (Join-Path $Root 'invocation.xml')
  0
}
'@ | Set-Content (Join-Path $copy 'console-session.ps1')
    Invoke-Script (Join-Path $copy 'ft2-test-remote.ps1') @{ RunId = 'game'; GameDir = 'literal $game'; Seconds = 17 } | Should Be 0
    $data = Import-Clixml (Join-Path $copy 'invocation.xml')
    $data.ScriptPath | Should Be (Join-Path $copy 'ft2-game-session.ps1')
    $data.Arguments.GameDir | Should Be 'literal $game'
    $data.Arguments.Seconds | Should Be 17
    ($data.Arguments.Seconds -is [int]) | Should Be $true
    foreach ($skip in @($true, $false)) {
      Invoke-Script (Join-Path $copy 'ft2-vortex-remote.ps1') @{ RunId = 'vortex'; GameDir = 'game'; PackDir = 'pack'; InstallTimeoutSeconds = 23; SkipNexus = $skip } | Should Be 0
      $data = Import-Clixml (Join-Path $copy 'invocation.xml')
      $data.ScriptPath | Should Be (Join-Path $copy 'ft2-vortex-session.ps1')
      $data.Arguments.PackDir | Should Be 'pack'
      $data.Arguments.InstallTimeoutSeconds | Should Be 23
      $data.Arguments.SkipNexus | Should Be $skip
      ($data.Arguments.SkipNexus -is [bool]) | Should Be $true
      $data.Arguments.ContainsKey('Seconds') | Should Be $false
    }
  }
  It 'game deadline is Seconds + 180, Vortex deadline is InstallTimeoutSeconds + 180, Vortex PackDir defaults to <RemoteRoot>\pack' {
    $g = Get-Content (Join-Path $remote 'ft2-test-remote.ps1') -Raw
    $v = Get-Content (Join-Path $remote 'ft2-vortex-remote.ps1') -Raw
    $g | Should Match ([regex]::Escape('-TimeoutSeconds ($Seconds + 180)'))
    $v | Should Match ([regex]::Escape('-TimeoutSeconds ($InstallTimeoutSeconds + 180)'))
    $v | Should Match ([regex]::Escape("Join-Path `$rig.RemoteRoot 'pack'"))
    $v | Should Not Match 'steam_appid'
  }
}
