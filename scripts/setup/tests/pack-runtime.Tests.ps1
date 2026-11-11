$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$setup = Split-Path -Parent $here
$extension = $env:FT2_EXTENSION_ROOT
if (-not $extension) { $extension = Join-Path $here '../../../mods/FarmTogether2Vortex' }
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
function Write-FixtureZip([string]$Path, $Contents) {
  $z = [IO.Compression.ZipFile]::Open($Path, 'Create')
  try { foreach ($key in $Contents.Keys) { $w = New-Object IO.StreamWriter($z.CreateEntry($key).Open()); try { $w.Write($Contents[$key]) } finally { $w.Dispose() } } } finally { $z.Dispose() }
}
function Invoke-FixtureInstaller {
  Push-Location $TestDrive
  $oldPath = $env:PATH; $oldExtension = $env:FT2_EXTENSION_ROOT
  try {
    $env:PATH = "$env:SystemRoot\System32"; $env:FT2_EXTENSION_ROOT = 'no checkout'
    $output = & "$PSHOME/powershell.exe" -NoProfile -ExecutionPolicy Bypass -File (Join-Path $pack 'install-ft2-vortex-pack.ps1') -DryRun -SkipNexus -GameDir $game -VortexExe (Join-Path $game 'Vortex.exe') -UserDataDir $data
    @{Code=$LASTEXITCODE; Text=($output -join "`n")}
  } finally { $env:PATH = $oldPath; $env:FT2_EXTENSION_ROOT = $oldExtension; Pop-Location }
}
Describe 'Portable runtime and packaging' {
  BeforeEach {
    $base = Join-Path $TestDrive ([guid]::NewGuid().ToString('N'))
    $pack = Join-Path $base 'pack'; $game = Join-Path $base 'game'; $data = Join-Path $base 'data'
    foreach ($dir in @($pack,$game,$data,(Join-Path $pack 'loader'),(Join-Path $pack 'extension'))) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    Copy-Item (Join-Path $setup 'installer') $pack -Recurse
    Copy-Item (Join-Path $setup 'install-ft2-vortex-pack.ps1') $pack
    Set-Content (Join-Path $game 'FarmTogether2.exe') 'fixture'
    Set-Content (Join-Path $game 'Vortex.exe') 'not executable'
    Set-Content (Join-Path $game 'doorstop_config.ini') 'existing'
    Write-FixtureZip (Join-Path $pack 'loader/loader.zip') @{ 'doorstop_config.ini'='loader'; 'file.txt'='file' }
    $contract = Get-Content (Join-Path $extension 'src/archive-routing.json') -Raw
    $extensionZip = Join-Path $pack 'extension/FarmTogether2Vortex-fixture.zip'
    Write-FixtureZip $extensionZip @{ 'archive-routing.json'=$contract; 'index.js'='fixture' }
    $manifest = @{ loader=@{name='fixture loader';version='fixture';file='loader.zip';sha256=(Get-FileHash (Join-Path $pack 'loader/loader.zip')).Hash};localMods=@();nexusMods=@() }
    $manifest | ConvertTo-Json -Depth 8 | Set-Content (Join-Path $pack 'ft2-pack.json')
  }
  It 'runs outside the repository without Node or checkout and mutates only logs' {
    $r = Invoke-FixtureInstaller
    $r.Code | Should Be 0
    $r.Text | Should Match 'planned backup: doorstop_config.ini'
    $r.Text | Should Match 'real files to move aside first: 1'
    $r.Text | Should Match 'OK \(exit 0\) log:'
    (Get-Content (Join-Path $game 'doorstop_config.ini')) | Should Be 'existing'
    @(Get-ChildItem $data -Force).Count | Should Be 0
    @(Get-ChildItem $game -Directory).Count | Should Be 0
    @(Get-ChildItem (Join-Path $pack 'logs') -File).Count | Should Be 1
  }
  It 'reports the same staged skip in dry run' {
    New-Item -ItemType Directory -Path (Join-Path $data 'farmtogether2/mods/loader-installed') -Force | Out-Null
    $r = Invoke-FixtureInstaller
    $r.Code | Should Be 0
    $r.Text | Should Match 'real files to move aside first: 0'
    $r.Text | Should Not Match 'pending archive:'
  }
  It 'uses the selected ZIP policy instead of the live checkout' {
    Remove-Item -LiteralPath $extensionZip
    $c = $contract | ConvertFrom-Json; $c.modTypes.root.destination = 'different'
    Write-FixtureZip $extensionZip @{ 'archive-routing.json'=($c | ConvertTo-Json -Depth 8); 'index.js'='fixture' }
    $r = Invoke-FixtureInstaller
    $r.Code | Should Be 0
    $r.Text | Should Match 'real files to move aside first: 0'
  }
  It 'fails clearly on missing helpers, missing contracts and hash mismatches' {
    $helper = Join-Path $pack 'installer/discovery.ps1'
    Remove-Item -LiteralPath $helper
    $r = Invoke-FixtureInstaller; $r.Code | Should Be 1; $r.Text | Should Match 'missing helper'
    Copy-Item (Join-Path $setup 'installer/discovery.ps1') $helper
    Remove-Item -LiteralPath $extensionZip
    Write-FixtureZip $extensionZip @{ 'index.js'='old extension' }
    $r = Invoke-FixtureInstaller; $r.Code | Should Be 1; $r.Text | Should Match 'Rebuild the extension'
    Add-Content (Join-Path $pack 'loader/loader.zip') 'corrupt'
    $r = Invoke-FixtureInstaller; $r.Code | Should Be 1; $r.Text | Should Match 'SHA-256 mismatch'
  }
  It 'packages every runtime helper into both folder and zip using explicit extension input' {
    # Copy the builder's source tree into an isolated fixture and supply all inputs locally.
    $repo = Join-Path $base 'repo'
    New-Item -ItemType Directory -Path "$repo/scripts", "$repo/tools/lib", "$repo/.git", "$repo/mods" -Force | Out-Null
    Copy-Item $setup "$repo/scripts/setup" -Recurse
    Copy-Item (Join-Path $setup '../../tools/lib/owner-run.ps1') "$repo/tools/lib/owner-run.ps1"
    $manifest | ConvertTo-Json -Depth 8 | Set-Content "$repo/scripts/setup/ft2-pack.json"
    $out = & "$PSHOME/powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "$repo/scripts/setup/build-ft2-pack.ps1" -ExtensionZip $extensionZip -BepInExZip (Join-Path $pack 'loader/loader.zip') -ModsRoot "$repo/mods"
    $LASTEXITCODE | Should Be 0
    ($out -join "`n") | Should Match 'OK \(exit 0\)'
    $z = [IO.Compression.ZipFile]::OpenRead("$repo/dist/ft2-pack.zip")
    try {
      foreach ($helper in (Get-ChildItem (Join-Path $setup 'installer') -Filter *.ps1)) {
        (Test-Path "$repo/dist/ft2-pack/installer/$($helper.Name)") | Should Be $true
        @($z.Entries | Where-Object { $_.FullName.Replace('\','/') -eq "installer/$($helper.Name)" }).Count | Should Be 1
      }
    } finally { $z.Dispose() }
    $pack = "$repo/dist/ft2-pack"
    (Invoke-FixtureInstaller).Code | Should Be 0
  }
}
