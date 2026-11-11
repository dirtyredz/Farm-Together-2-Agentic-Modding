# Development-only override for a linked child worktree; runtime never consults it.
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
. (Join-Path $here '../installer/archive-routing.ps1')
$extension = $env:FT2_EXTENSION_ROOT
if (-not $extension) { $extension = Join-Path $here '../../../mods/FarmTogether2Vortex' }
Describe 'Archive routing contract and JS parity' {
  It 'requires the child checkout and Node for the development gate' {
    (Test-Path (Join-Path $extension 'tests/fixtures/archive-routing.json')) | Should Be $true
    [bool](Get-Command node -ErrorAction SilentlyContinue) | Should Be $true
  }
  $fixturePath = Join-Path $extension 'tests/fixtures/archive-routing.json'
  if (Test-Path $fixturePath) {
    $default = Get-Content (Join-Path $extension 'src/archive-routing.json') -Raw | ConvertFrom-Json
    $fixtures = Get-Content $fixturePath -Raw | ConvertFrom-Json
    foreach ($case in $fixtures) {
      It "matches shared expected output and actual JS: $($case.name)" {
        $contract = if ($case.PSObject.Properties['contract']) { $case.contract } else { $default }
        $actual = Get-Ft2ArchivePlan -Files $case.files -Contract $contract
        $module = Join-Path $extension 'src/installers.js'
        $js = & node -e 'const fs=require(''fs''), m=require(process.argv[1]), c=JSON.parse(fs.readFileSync(process.argv[2],''utf8''))[Number(process.argv[3])]; console.log(JSON.stringify(m.planArchive(c.files,c.contract)||null));' $module $fixturePath ([array]::IndexOf($fixtures,$case))
        $LASTEXITCODE | Should Be 0
        $jsPlan = $js | ConvertFrom-Json
        if ($null -eq $case.expected) { ($null -eq $actual) | Should Be $true; ($null -eq $jsPlan) | Should Be $true }
        else {
          foreach ($expected in @($case.expected, $jsPlan)) {
            $actual.RuleId | Should Be $expected.ruleId
            $actual.ModType | Should Be $expected.modType
            ($actual.GameRelativeDestinations -join '|') | Should Be ($expected.gameRelativeDestinations -join '|')
            ($actual.Entries.Source -join '|') | Should Be ($expected.entries.source -join '|')
            ($actual.Entries.Destination -join '|') | Should Be ($expected.entries.destination -join '|')
          }
        }
      }
    }
    It 'rejects unknown schema, operators, duplicates, references and unsafe bases' {
      foreach ($mutate in @({param($c) $c.schemaVersion=2}, {param($c) $c.rules[0].transform='eval'},
        {param($c) $c.rules[0].priority=$c.rules[1].priority}, {param($c) $c.rules[0].id=$c.rules[1].id},
        {param($c) $c.modTypes.root.destination='../outside'}, {param($c) $c.rules[0].modType='missing'},
        {param($c) $c.rules[0].select='matchingFiles'})) {
        $c = $default | ConvertTo-Json -Depth 10 | ConvertFrom-Json
        & $mutate $c
        { Assert-Ft2RoutingContract $c } | Should Throw
      }
    }
  }
}
