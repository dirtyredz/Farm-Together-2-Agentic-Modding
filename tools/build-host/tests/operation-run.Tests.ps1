# Offline tests for operation-run.ps1 (the named-operation seam) and the two owner entry points. ssh/scp,
# the rig loader and the owner-run log are mocked; nothing reaches build-host. Pester 3.4+.
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
. (Join-Path $here '..\ssh-tools.ps1')
. (Join-Path $here '..\operation-run.ps1')
function Import-Rig { }
function Write-Log([string]$Message) { }

# Values the remote PowerShell would bind: parse the command line and read the literal after each -Param.
function Get-RemoteArgs([string]$Command) {
  $ast = [System.Management.Automation.Language.Parser]::ParseInput($Command, [ref]$null, [ref]$null)
  $cmd = $ast.FindAll({ param($a) $a -is [System.Management.Automation.Language.CommandAst] -and $a.GetCommandName() -eq 'powershell' }, $true) | Select-Object -First 1
  $els = @($cmd.CommandElements); $h = @{}
  for ($i = 0; $i -lt $els.Count; $i++) {
    if ($els[$i] -is [System.Management.Automation.Language.CommandParameterAst]) {
      $n = $els[$i].ParameterName
      if ($i + 1 -lt $els.Count -and $els[$i + 1] -isnot [System.Management.Automation.Language.CommandParameterAst]) { $e = $els[$i + 1]; $h[$n] = if ($e -is [System.Management.Automation.Language.VariableExpressionAst]) { $e.Extent.Text } else { $e.SafeGetValue() }; $i++ } else { $h[$n] = $true }
    }
  }
  $h
}

Describe 'New-AnuOperationCommand' {
  It 'round-trips literal paths with spaces, apostrophes, dollar signs and semicolons' {
    $weird = "G:\Steam Library\it's `$HOME; exit 9"
    $p = [ordered]@{ RunId = 'r1'; WaitMinutes = 0; GameDir = $weird; PackDir = 'G:\p q'; SkipNexus = $true; DryRun = $false }
    $a = Get-RemoteArgs (New-AnuOperationCommand 'G:\farm-together-2-ci' 'ft2-vortex-remote.ps1' $p)
    $a.GameDir | Should Be $weird
    $a.PackDir | Should Be 'G:\p q'
    $a.RunId | Should Be 'r1'
    $a.WaitMinutes | Should Be 0
    $a.SkipNexus | Should Be $true
    $a.ContainsKey('DryRun') | Should Be $false
  }
  It 'runs the fixed adapter and refuses cleanly when it is not deployed' {
    $c = New-AnuOperationCommand 'G:\root' 'ft2-test-remote.ps1' ([ordered]@{ RunId = 'r' })
    $c | Should Match ([regex]::Escape("`$s = 'G:\root\ft2-test-remote.ps1'"))
    $c | Should Match 'MISSING_REMOTE_SCRIPT'
    $c | Should Match 'exit \$LASTEXITCODE$'
  }
  It 'refuses double quotes, line breaks and a trailing backslash' {
    { New-AnuOperationCommand 'G:\r' 'a.ps1' ([ordered]@{ GameDir = 'a"b' }) } | Should Throw
    { New-AnuOperationCommand 'G:\r' 'a.ps1' ([ordered]@{ GameDir = "a`nb" }) } | Should Throw
    { New-AnuOperationCommand 'G:\r' 'a.ps1' ([ordered]@{ GameDir = 'G:\x\' }) } | Should Throw
  }
  It 'fails clearly over the ssh command-line limit instead of truncating' {
    { New-AnuOperationCommand 'G:\r' 'a.ps1' ([ordered]@{ GameDir = ('x' * 9000) }) } | Should Throw 'ssh limit'
  }
}

Describe 'Resolve-AnuOperationExit' {
  It 'remote 6 always wins, even when the evidence copy fails' { Resolve-AnuOperationExit 6 1 | Should Be 6 }
  It 'success followed by a failed copy is 2' { Resolve-AnuOperationExit 0 1 | Should Be 2 }
  It 'success with evidence is 0' { Resolve-AnuOperationExit 0 0 | Should Be 0 }
  It 'keeps other known remote failures over a copy failure' { 1, 3, 4, 5, 7 | ForEach-Object { Resolve-AnuOperationExit $_ 1 | Should Be $_ } }
  It 'an unknown remote code (ssh 255) is 2' { Resolve-AnuOperationExit 255 0 | Should Be 2 }
}

Describe 'Invoke-AnuOperation' {
  $script:RepoRoot = $TestDrive
  Mock Import-Rig { @{ HostName = 'build-host'; RemoteRoot = 'G:\farm-together-2-ci'; RemoteRootScp = '/G:/farm-together-2-ci'; CiUser = 'cd-ci' } }
  Mock Use-AnuOpenSsh { }
  Mock Invoke-AnuSsh { $global:LASTEXITCODE = 0 }
  Mock Invoke-AnuScp { $global:LASTEXITCODE = 0 }

  It 'GameTest maps to ft2-test-remote.ps1 with only game parameters' {
    Invoke-AnuOperation -GameTest -Seconds 120 -WaitMinutes 0 -DryRun | Should Be 0
    Assert-MockCalled Invoke-AnuSsh -Scope It -Times 1 -Exactly -ParameterFilter {
      $a = Get-RemoteArgs $Command
      $Command -match 'ft2-test-remote\.ps1' -and $a.Seconds -eq 120 -and $a.DryRun -and -not $a.ContainsKey('PackDir') -and -not $a.ContainsKey('InstallTimeoutSeconds') }
    Assert-MockCalled Invoke-AnuScp -Scope It -ParameterFilter { $Arguments -contains (Join-Path $TestDrive '.tmp\test-runs') }
  }
  It 'VortexInstall maps to ft2-vortex-remote.ps1 with only Vortex parameters' {
    Invoke-AnuOperation -VortexInstall -SkipNexus -InstallTimeoutSeconds 600 | Should Be 0
    Assert-MockCalled Invoke-AnuSsh -Scope It -Times 1 -Exactly -ParameterFilter {
      $a = Get-RemoteArgs $Command
      $Command -match 'ft2-vortex-remote\.ps1' -and $a.SkipNexus -and $a.InstallTimeoutSeconds -eq 600 -and -not $a.ContainsKey('Seconds') }
    Assert-MockCalled Invoke-AnuScp -Scope It -ParameterFilter { $Arguments -contains (Join-Path $TestDrive '.tmp\vortex-installs') }
  }
  It 'rejects cross-operation parameters and both selectors' {
    { Invoke-AnuOperation -GameTest -PackDir 'x' } | Should Throw
    { Invoke-AnuOperation -VortexInstall -Seconds 5 } | Should Throw
    { Invoke-AnuOperation -GameTest -VortexInstall } | Should Throw
  }
  It 'remote exit 6 then a failed evidence copy is 6' {
    Mock Invoke-AnuSsh { $global:LASTEXITCODE = 6 }
    Mock Invoke-AnuScp { $global:LASTEXITCODE = 1 }
    Invoke-AnuOperation -GameTest | Should Be 6
  }
  It 'remote success then a failed evidence copy is 2' {
    Mock Invoke-AnuSsh { $global:LASTEXITCODE = 0 }
    Mock Invoke-AnuScp { $global:LASTEXITCODE = 1 }
    Invoke-AnuOperation -VortexInstall | Should Be 2
  }
  It 'downloads evidence after a remote failure and keeps the remote code' {
    Mock Invoke-AnuSsh { $global:LASTEXITCODE = 7 }
    Mock Invoke-AnuScp { $global:LASTEXITCODE = 0 }
    Invoke-AnuOperation -GameTest | Should Be 7
    Assert-MockCalled Invoke-AnuScp -Scope It -Times 1 -Exactly
  }
  It 'invalid operation input is 1 and reaches no transport' {
    Invoke-AnuOperation -GameTest -GameDir 'G:\bad"dir' | Should Be 1
    Assert-MockCalled Invoke-AnuSsh -Scope It -Times 0 -Exactly
  }
}

Describe 'owner entry points' {
  It 'run-test.ps1 no longer takes -SessionScript / -SessionArgs' {
    $k = (Get-Command (Join-Path $here '..\run-test.ps1')).Parameters.Keys
    $k -contains 'SessionScript' | Should Be $false
    $k -contains 'SessionArgs' | Should Be $false
    $k -contains 'PackDir' | Should Be $false
  }
  It 'run-vortex-install.ps1 takes Vortex parameters and no Seconds' {
    $k = (Get-Command (Join-Path $here '..\run-vortex-install.ps1')).Parameters.Keys
    foreach ($n in 'PackDir', 'SkipNexus', 'InstallTimeoutSeconds', 'WaitMinutes', 'GameDir', 'HostName', 'DryRun') { $k -contains $n | Should Be $true }
    $k -contains 'Seconds' | Should Be $false
  }
}
