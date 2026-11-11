# Offline tests for ssh-tools.ps1 (the shared ssh/scp resolution). Pester 3.4 (Windows PowerShell 5.1 inbox) or later.
# Run: powershell -NoProfile -Command "Invoke-Pester -Path <repo>\tools\build-host\tests -EnableExit"
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
. (Join-Path $here '..\ssh-tools.ps1')

function New-FakePair([string]$Dir, [switch]$NoScp) {
  New-Item -ItemType Directory -Path $Dir -Force | Out-Null
  Set-Content -LiteralPath (Join-Path $Dir 'ssh.exe') -Value 'fake'
  if (-not $NoScp) { Set-Content -LiteralPath (Join-Path $Dir 'scp.exe') -Value 'fake' }
  $Dir
}

Describe 'Resolve-AnuOpenSsh' {
  BeforeEach { $script:AnuOpenSsh = $null }

  It 'skips an incompatible ssh found first (System32 OpenSSH) and picks the compatible Git pair' {
    $win = New-FakePair (Join-Path $TestDrive 'Windows\System32\OpenSSH')
    $git = New-FakePair (Join-Path $TestDrive 'Program Files\Git\usr\bin')
    Mock Get-AnuOpenSshCandidates { $win; $git }
    Mock Test-AnuSshOptionSupport { if ($SshPath -like '*System32*') { 'rejects the rig''s ssh options' } else { '' } }
    $t = Resolve-AnuOpenSsh
    $t.SshPath | Should Be (Join-Path $git 'ssh.exe')
    $t.ScpPath | Should Be (Join-Path $git 'scp.exe')
  }

  It 'requires scp.exe from the same folder as ssh.exe' {
    $half = New-FakePair (Join-Path $TestDrive 'half\usr\bin') -NoScp
    $full = New-FakePair (Join-Path $TestDrive 'full git\usr\bin')
    Mock Get-AnuOpenSshCandidates { $half; $full }
    Mock Test-AnuSshOptionSupport { '' }
    (Resolve-AnuOpenSsh).ScpPath | Should Be (Join-Path $full 'scp.exe')
  }

  It 'fails with every examined candidate and an install hint when nothing is compatible' {
    $win = New-FakePair (Join-Path $TestDrive 'only\System32')
    Mock Get-AnuOpenSshCandidates { $win; (Join-Path $TestDrive 'missing') }
    Mock Test-AnuSshOptionSupport { 'rejects the rig''s ssh options' }
    { Resolve-AnuOpenSsh } | Should Throw 'Git for Windows'
    try { Resolve-AnuOpenSsh } catch { $msg = $_.Exception.Message }
    $msg | Should Match 'only\\System32 : rejects'
    $msg | Should Match 'missing : no ssh.exe'
  }

  It 'caches the result for the run' {
    $git = New-FakePair (Join-Path $TestDrive 'cache\usr\bin')
    Mock Get-AnuOpenSshCandidates { $git }
    Mock Test-AnuSshOptionSupport { '' }
    $null = Resolve-AnuOpenSsh; $null = Resolve-AnuOpenSsh
    Assert-MockCalled Test-AnuSshOptionSupport -Times 1 -Exactly -Scope It
  }
}

Describe 'Invoke-AnuScp / Invoke-AnuSsh' {
  It 'always passes -S <resolved ssh> (path with spaces) and the rig options before the caller''s arguments' {
    $dir = Join-Path $TestDrive 'Program Files\Git\usr\bin'
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
    $echo = Join-Path $dir 'scp-echo.ps1'
    Set-Content -LiteralPath $echo -Value '$args -join "|"'
    $script:AnuOpenSsh = [pscustomobject]@{ SshPath = (Join-Path $dir 'ssh.exe'); ScpPath = $echo }
    $line = Invoke-AnuScp -Arguments @('-q', 'C:\local file.txt', 'build-host:/G:/x/y')
    $line | Should Be ("-S|$(Join-Path $dir 'ssh.exe')|-o|BatchMode=yes|-o|WarnWeakCrypto=no|-q|C:\local file.txt|build-host:/G:/x/y")
  }

  It 'passes the rig options and the command to ssh, with stdin when given' {
    $echo = Join-Path $TestDrive 'ssh-echo.ps1'
    Set-Content -LiteralPath $echo -Value '"in=" + (@($input) -join ","); $args -join "|"'
    $script:AnuOpenSsh = [pscustomobject]@{ SshPath = $echo; ScpPath = $echo }
    $out = @(Invoke-AnuSsh -HostName build-host -Command 'echo hi' -InputText 'pw')
    $out[0] | Should Be 'in=pw'
    $out[1] | Should Be '-o|BatchMode=yes|-o|WarnWeakCrypto=no|build-host|echo hi'
  }
}

Describe 'Test-AnuSshOptionSupport (real local probe, no connection)' {
  $sys = Join-Path $env:SystemRoot 'System32\OpenSSH\ssh.exe'
  $git = Join-Path $env:ProgramFiles 'Git\usr\bin\ssh.exe'
  It 'rejects Windows System32 OpenSSH when it lacks WarnWeakCrypto' {
    if (-not (Test-Path -LiteralPath $sys)) { Set-TestInconclusive 'no System32 OpenSSH here'; return }
    $v = & $sys -V 2>&1 | Out-String
    if ($v -notmatch 'for_Windows_9') { Set-TestInconclusive "System32 OpenSSH is $v"; return }
    Test-AnuSshOptionSupport $sys | Should Match 'warnweakcrypto'
  }
  It 'accepts Git for Windows OpenSSH' {
    if (-not (Test-Path -LiteralPath $git)) { Set-TestInconclusive 'no Git for Windows here'; return }
    Test-AnuSshOptionSupport $git | Should Be ''
  }
}

Describe 'shared remote literal serialization' {
  It 'preserves spaces, apostrophes and dollar signs as literal data' {
    $value = 'G:\owner''s $space\extension.zip'
    $literal = ConvertTo-AnuPsLiteral $value
    $ast = [System.Management.Automation.Language.Parser]::ParseInput($literal, [ref]$null, [ref]$null)
    $ast.EndBlock.Statements[0].PipelineElements[0].Expression.SafeGetValue() | Should Be $value
    (New-AnuExtensionDeployCommand $value $value 'hash' 'name') | Should Match "owner''s"
  }
  It 'rejects unsupported characters and commands over 8000 characters' {
    foreach ($value in @('bad"quote',"bad`nline",'trailing\')) { { ConvertTo-AnuPsLiteral $value } | Should Throw }
    { New-AnuExtensionDeployCommand ('x' * 8000) 'zip' 'hash' 'name' } | Should Throw '8000'
  }
}
