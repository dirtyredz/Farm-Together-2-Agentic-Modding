$here = Split-Path -Parent $MyInvocation.MyCommand.Path
. (Join-Path $here '../ssh-tools.ps1')
# Load only the builder, without executing the deployment entry point.
$deployAst = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $here '../deploy-vortex-extension.ps1'), [ref]$null, [ref]$null)
$builder = $deployAst.Find({ param($node) $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'New-AnuExtensionDeployCommand' }, $true)
. ([scriptblock]::Create($builder.Extent.Text))
Describe 'Extension deployment command' {
  It 'preserves literal paths and rejects oversized commands' {
    $value = 'G:\owner''s $space\extension.zip'
    (New-AnuExtensionDeployCommand $value $value 'hash' 'name') | Should Match "owner''s"
    { New-AnuExtensionDeployCommand ('x' * 8000) 'zip' 'hash' 'name' } | Should Throw '8000'
  }
}
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
Describe 'Remote extension replacement (isolated APPDATA)' {
  BeforeEach {
    $base = Join-Path $TestDrive ([guid]::NewGuid().ToString('N'))
    $app = Join-Path $base 'app'; $source = Join-Path $base 'source'; $zip = Join-Path $base 'extension.zip'
    New-Item -ItemType Directory -Path $source,"$app/Vortex/plugins/farmtogether2","$app/Vortex/plugins/sibling" -Force | Out-Null
    Set-Content "$source/index.js" 'new bytes'; Set-Content "$app/Vortex/plugins/farmtogether2/old" 'old bytes'; Set-Content "$app/Vortex/plugins/sibling/keep" 'keep'
    Compress-Archive -Path "$source/*" -DestinationPath $zip
    $sha = (Get-FileHash $zip).Hash
  }
  function Invoke-RemoteFixture([string]$Hash, [string]$Plugin = 'farmtogether2', [switch]$DryRun) {
    $previous = $env:APPDATA
    try {
      $env:APPDATA = $app
      $args = @('-NoProfile','-ExecutionPolicy','Bypass','-File',(Join-Path $here '../remote/deploy-vortex-extension-remote.ps1'),'-ArchivePath',$zip,'-ExpectedSha256',$Hash,'-PluginName',$Plugin)
      if ($DryRun) { $args += '-DryRun' }
      $out = & "$PSHOME/powershell.exe" @args
      @{Code=$LASTEXITCODE;Text=($out -join "`n")}
    } finally { $env:APPDATA = $previous }
  }
  It 'rejects a wrong hash before deletion' {
    $r=Invoke-RemoteFixture 'bad'; $r.Code | Should Be 3; $r.Text | Should Match 'ZIP_HASH_MISMATCH'
    (Test-Path "$app/Vortex/plugins/farmtogether2/old") | Should Be $true
  }
  It 'rejects plugin traversal and preserves siblings' {
    (Invoke-RemoteFixture $sha '../sibling').Code | Should Be 2
    (Get-Content "$app/Vortex/plugins/sibling/keep") | Should Be 'keep'
  }
  It 'reports missing plugins as exit 4' {
    $app=Join-Path $base 'missing'
    (Invoke-RemoteFixture $sha).Code | Should Be 4
  }
  It 'dry runs without replacing and then deploys with matching hash evidence' {
    (Invoke-RemoteFixture $sha -DryRun).Code | Should Be 0
    (Test-Path "$app/Vortex/plugins/farmtogether2/old") | Should Be $true
    $r=Invoke-RemoteFixture $sha; $r.Code | Should Be 0
    $r.Text | Should Match ('DEPLOYED index.js ' + (Get-FileHash "$source/index.js").Hash.ToLowerInvariant())
    (Test-Path "$app/Vortex/plugins/farmtogether2/old") | Should Be $false
    (Get-Content "$app/Vortex/plugins/sibling/keep") | Should Be 'keep'
  }
}
Describe 'Parent deployment transport (local stub transport, no build-host)' {
  BeforeEach {
    $base=Join-Path $TestDrive ([guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path "$base/tools/build-host/remote","$base/tools/lib","$base/extension","$base/.git","$base/source" -Force | Out-Null
    Copy-Item (Join-Path $here '../deploy-vortex-extension.ps1') "$base/tools/build-host/"
    Copy-Item (Join-Path $here '../remote/deploy-vortex-extension-remote.ps1') "$base/tools/build-host/remote/"
    Copy-Item (Join-Path $here '../ssh-tools.ps1') "$base/tools/build-host/"
    Copy-Item (Join-Path $here '../../lib/owner-run.ps1') "$base/tools/lib/"
    Set-Content "$base/source/index.js" 'fixture'
    Compress-Archive -Path "$base/source/*" -DestinationPath "$base/extension.zip"
    $env:FT2_TRANSPORT_FIXTURE=$base
    @'
param([string]$OutDir,[switch]$Json)
if ($env:FT2_TRANSPORT_CASE -eq 'pack') { exit 8 }
[pscustomobject]@{archive="$env:FT2_TRANSPORT_FIXTURE/extension.zip";version='fixture';sha256=(Get-FileHash "$env:FT2_TRANSPORT_FIXTURE/extension.zip").Hash.ToLowerInvariant()} | ConvertTo-Json -Compress
'@ | Set-Content "$base/extension/pack.ps1"
    @'
. (Join-Path $PSScriptRoot 'ssh-tools.ps1')
function Import-Rig { @{ HostName='fixture'; RemoteRoot='G:\space owner''s $folder'; RemoteRootScp='/G:/space' } }
function Use-AnuOpenSsh { }
function Invoke-AnuScp($Arguments) {
  Add-Content "$env:FT2_TRANSPORT_FIXTURE/calls" ('SCP ' + ($Arguments -join '|'))
  $global:LASTEXITCODE = if ($env:FT2_TRANSPORT_CASE -eq 'scp') { 9 } else { 0 }
}
function Invoke-AnuSsh($HostName,$Command) {
  Add-Content "$env:FT2_TRANSPORT_FIXTURE/calls" ('SSH ' + $Command)
  $global:LASTEXITCODE=0
  if ($Command -like '*New-Item*') { if ($env:FT2_TRANSPORT_CASE -eq 'mkdir') { $global:LASTEXITCODE=255 }; return }
  if ($Command -like '*EncodedCommand*') { 'WOULD_DEPLOY fixture'; return }
  if ($env:FT2_TRANSPORT_CASE -eq 'missing') { $global:LASTEXITCODE=4; return }
  if ($env:FT2_TRANSPORT_CASE -eq 'hash') { $global:LASTEXITCODE=3; return }
  if ($env:FT2_TRANSPORT_CASE -eq 'transport') { $global:LASTEXITCODE=255; return }
  if ($env:FT2_TRANSPORT_CASE -eq 'evidence') { 'DEPLOYED index.js wrong'; return }
  'DEPLOYED index.js ' + (Get-FileHash "$env:FT2_TRANSPORT_FIXTURE/source/index.js").Hash.ToLowerInvariant()
}
'@ | Set-Content "$base/tools/build-host/rig.ps1"
  }
  AfterEach { Remove-Item Env:FT2_TRANSPORT_FIXTURE -ErrorAction SilentlyContinue; Remove-Item Env:FT2_TRANSPORT_CASE -ErrorAction SilentlyContinue }
  function Invoke-ParentFixture([string]$Case, [switch]$DryRun) {
    $env:FT2_TRANSPORT_CASE=$Case
    $args=@('-NoProfile','-ExecutionPolicy','Bypass','-File',"$base/tools/build-host/deploy-vortex-extension.ps1",'-ExtensionRoot',"$base/extension")
    if ($DryRun) { $args+='-DryRun' }
    $out=& "$PSHOME/powershell.exe" @args
    @{Code=$LASTEXITCODE;Text=($out -join "`n")}
  }
  It 'copies the checked-in script and verifies deployed bytes' {
    (Invoke-ParentFixture 'ok').Code | Should Be 0
    $calls=Get-Content "$base/calls" -Raw
    $calls | Should Match 'SCP .*remote[\\/]deploy-vortex-extension-remote.ps1'
    $calls | Should Match "owner''s"
    $calls | Should Match '\$folder'
  }
  It 'preserves the first-use read-only probe without any SCP' {
    (Invoke-ParentFixture 'ok' -DryRun).Code | Should Be 0
    (Get-Content "$base/calls" -Raw) | Should Not Match 'SCP'
  }
  It 'maps packaging, mkdir, copy, transport and evidence failures' {
    foreach ($case in @(@('pack',1),@('mkdir',2),@('scp',2),@('transport',2),@('evidence',3),@('hash',3),@('missing',4))) {
      (Invoke-ParentFixture $case[0]).Code | Should Be $case[1]
    }
  }
}
