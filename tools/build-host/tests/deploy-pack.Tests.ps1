$here = Split-Path -Parent $MyInvocation.MyCommand.Path
. (Join-Path $here '../ssh-tools.ps1')
# Load only the builder, without executing the deployment entry point.
$deployAst = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $here '../deploy-pack.ps1'), [ref]$null, [ref]$null)
$builder = $deployAst.Find({ param($node) $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'New-AnuPackDeployCommand' }, $true)
. ([scriptblock]::Create($builder.Extent.Text))
Describe 'Pack deployment command' {
  It 'preserves literal paths and rejects oversized commands' {
    $value = 'G:\owner''s $space'
    $cmd = New-AnuPackDeployCommand "$value\remote.ps1" $value 'Swap'
    $cmd | Should Match ([regex]::Escape("-RemoteRoot 'G:\owner''s `$space' -Action 'Swap'"))
    { New-AnuPackDeployCommand ('x' * 8000) $value 'Swap' } | Should Throw '8000'
    { New-AnuPackDeployCommand 'a.ps1' 'G:\bad"root' 'Swap' } | Should Throw 'not allowed'
  }
}
Describe 'Remote pack verify-and-swap (local temp folders, no build-host)' {
  BeforeEach {
    $root = Join-Path $TestDrive ([guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path "$root/pack", "$root/pack.new/sub" -Force | Out-Null
    Set-Content "$root/pack/old" 'old'
    Set-Content "$root/pack.new/a.txt" 'a'; Set-Content "$root/pack.new/sub/b.txt" 'b'
    $lines = foreach ($rel in 'a.txt', 'sub\b.txt') { '{0}  {1}' -f (Get-FileHash "$root\pack.new\$rel").Hash.ToLowerInvariant(), $rel }
    Set-Content "$root/pack.manifest" $lines
  }
  function Invoke-Remote([string]$Action) {
    $out = & "$PSHOME/powershell.exe" -NoProfile -ExecutionPolicy Bypass -File (Join-Path $here '../remote/deploy-pack-remote.ps1') -RemoteRoot $root -Action $Action
    @{ Code = $LASTEXITCODE; Text = ($out -join "`n") }
  }
  function Assert-OldPackKept([int]$Code, [string]$Text) {
    $r = Invoke-Remote 'Swap'
    $r.Code | Should Be $Code
    $r.Text | Should Match $Text
    (Test-Path "$root/pack/old") | Should Be $true
  }
  It 'swaps a matching pack.new in and reports the count' {
    $r = Invoke-Remote 'Swap'
    $r.Code | Should Be 0; $r.Text | Should Match '^VERIFIED 2$'
    (Test-Path "$root/pack/sub/b.txt") | Should Be $true
    (Test-Path "$root/pack/old") | Should Be $false
    (Test-Path "$root/pack.new") | Should Be $false
  }
  It 'keeps the old pack on an extra file' { Set-Content "$root/pack.new/x" 'x'; Assert-OldPackKept 3 'EXTRA x' }
  It 'keeps the old pack on a differing file' { Set-Content "$root/pack.new/a.txt" 'changed'; Assert-OldPackKept 3 'MISMATCH a.txt' }
  It 'keeps the old pack on a missing file' { Remove-Item "$root/pack.new/a.txt"; Assert-OldPackKept 3 'COUNT expected 2 saw 1' }
  It 'keeps the old pack when the manifest is absent' { Remove-Item "$root/pack.manifest"; Assert-OldPackKept 2 'pack.manifest' }
  It 'probes without changing anything, and Prepare clears only pack.new' {
    $r = Invoke-Remote 'Probe'
    $r.Code | Should Be 0; $r.Text | Should Match 'existing pack: True'
    (Test-Path "$root/pack.new/a.txt") | Should Be $true
    (Invoke-Remote 'Prepare').Code | Should Be 0
    (Test-Path "$root/pack.new") | Should Be $false
    (Test-Path "$root/pack/old") | Should Be $true
  }
}
