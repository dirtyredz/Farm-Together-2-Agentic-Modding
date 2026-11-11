$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$extension = $env:FT2_EXTENSION_ROOT
if (-not $extension) { $extension = Join-Path $here '../../../mods/FarmTogether2Vortex' }
. (Join-Path $here '../installer/archive-routing.ps1')
. (Join-Path $here '../installer/destination-plan.ps1')
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
function New-TestArchive([string]$Path, [string[]]$Files) {
  $z = [IO.Compression.ZipFile]::Open($Path, 'Create')
  try { foreach ($f in $Files) { $s = New-Object IO.StreamWriter($z.CreateEntry($f).Open()); try { $s.Write('archive bytes') } finally { $s.Dispose() } } } finally { $z.Dispose() }
  [pscustomobject]@{Name=[IO.Path]::GetFileNameWithoutExtension($Path); Path=$Path}
}
Describe 'Collision planning and backup' {
  BeforeEach {
    $game = Join-Path $TestDrive ([guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $game | Out-Null
    $contract = Get-Content (Join-Path $extension 'src/archive-routing.json') -Raw | ConvertFrom-Json
  }
  It 'skips staged archives, deduplicates collisions and preserves unrelated files and backup bytes' {
    $a = New-TestArchive (Join-Path $game 'first.zip') @('doorstop_config.ini','file.txt')
    $b = New-TestArchive (Join-Path $game 'second.zip') @('doorstop_config.ini','FILE.txt')
    Set-Content (Join-Path $game 'file.txt') 'original bytes'
    Set-Content (Join-Path $game 'unrelated') 'stay'
    $plan = Get-Ft2CollisionPlan @($a,$b) $contract $game @('second-installed')
    $plan.PendingArchives.Count | Should Be 1
    $plan.Collisions.Count | Should Be 1
    $plan = Get-Ft2CollisionPlan @($a,$b) $contract $game @()
    $plan.Collisions.Count | Should Be 1
    Move-Ft2Collisions $plan (Join-Path $game 'backup')
    (Get-Content (Join-Path $game 'backup/file.txt') -Raw).Trim() | Should Be 'original bytes'
    (Test-Path (Join-Path $game 'file.txt')) | Should Be $false
    (Get-Content (Join-Path $game 'unrelated')).Trim() | Should Be 'stay'
  }
  It 'rejects unsafe archive paths before any move' {
    $a = New-TestArchive (Join-Path $game 'unsafe.zip') @('doorstop_config.ini','../outside')
    Set-Content (Join-Path $game 'doorstop_config.ini') 'stay'
    { Get-Ft2CollisionPlan @($a) $contract $game @() } | Should Throw
    (Get-Content (Join-Path $game 'doorstop_config.ini')) | Should Be 'stay'
  }
  It 'excludes links' {
    $a = New-TestArchive (Join-Path $game 'links.zip') @('doorstop_config.ini','linked.txt')
    Set-Content (Join-Path $game 'linked.txt') 'link stand-in'
    Mock Test-IsLink { $Path -like '*linked.txt' }
    (Get-Ft2CollisionPlan @($a) $contract $game @()).Collisions.Count | Should Be 0
    Assert-MockCalled Test-IsLink
  }
  It 'rechecks source link status after planning' {
    $a = New-TestArchive (Join-Path $game 'changed.zip') @('doorstop_config.ini')
    Set-Content (Join-Path $game 'doorstop_config.ini') 'stay'
    $plan = Get-Ft2CollisionPlan @($a) $contract $game @()
    $plan.Collisions.Count | Should Be 1
    Mock Test-IsLink { $Path -like '*doorstop_config.ini' }
    Move-Ft2Collisions $plan (Join-Path $game 'backup')
    (Get-Content (Join-Path $game 'doorstop_config.ini')) | Should Be 'stay'
    (Test-Path (Join-Path $game 'backup')) | Should Be $false
  }
  It 'rejects traversal through directory junctions' {
    Mock Test-IsLink { ([IO.File]::GetAttributes($Path) -band [IO.FileAttributes]::ReparsePoint) -ne 0 }
    $outside = Join-Path $TestDrive ([guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $outside | Out-Null
    $junction = Join-Path $game 'linked'
    New-Item -ItemType Junction -Path $junction -Target $outside | Out-Null
    try { { Resolve-Ft2Destination $game 'linked/file.txt' } | Should Throw 'link' }
    finally { [IO.Directory]::Delete($junction) }
  }
  It 'rejects unsupported readme archives and unsafe backup paths' {
    $a = New-TestArchive (Join-Path $game 'readme.zip') @('readme.txt')
    { Get-Ft2CollisionPlan @($a) $contract $game @() } | Should Throw 'Unsupported'
    { Resolve-Ft2Destination $game '../outside' } | Should Throw
  }
}
