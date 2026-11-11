# The selected extension ZIP is the only runtime policy source.
function Assert-Ft2RoutingContract($Contract) {
  $c = $Contract
  $bad = 'Invalid or unsupported archive-routing contract'
  try {
    if (($c.schemaVersion -isnot [int] -and $c.schemaVersion -isnot [double] -and $c.schemaVersion -isnot [decimal] -and $c.schemaVersion -isnot [long]) -or $c.schemaVersion -ne 1 -or -not $c.modTypes.root -or -not $c.modTypes.plugins -or $c.rules -isnot [array] -or -not $c.rules.Count) { throw $bad }
    $types = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::Ordinal)
    foreach ($p in $c.modTypes.PSObject.Properties) {
      $t = $p.Value
      if ($t.id -isnot [string] -or -not $t.id.Trim() -or -not $types.Add($t.id) -or $t.destination -isnot [string]) { throw $bad }
      $d = $t.destination.Replace('\', '/')
      if ($d -and ($d -match '^/|[:\x00-\x1f]' -or @($d.Split('/') | Where-Object { $_ -eq '' -or $_ -eq '.' -or $_ -eq '..' }).Count)) { throw $bad }
    }
    $ids = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::Ordinal)
    $priorities = @{}
    $combinations = @('basename/allFiles/stripFirstMatchParentDepth', 'segment/matchingFiles/fromFirstMatchingSegment', 'suffix/allFiles/identity')
    foreach ($r in $c.rules) {
      if ($r.id -isnot [string] -or -not $r.id.Trim() -or -not $ids.Add($r.id) -or
          ($r.priority -isnot [int] -and $r.priority -isnot [long] -and $r.priority -isnot [double] -and $r.priority -isnot [decimal]) -or
          $priorities.ContainsKey([string]$r.priority) -or -not @($c.modTypes.PSObject.Properties.Name | Where-Object { $_ -ceq $r.modType }).Count -or
          $r.match.value -isnot [string] -or -not $r.match.value.Trim() -or $r.match.value -match '[\\/\x00-\x1f]' -or
          $combinations -cnotcontains "$($r.match.kind)/$($r.select)/$($r.transform)") { throw $bad }
      $priorities[[string]$r.priority] = $true
    }
  } catch { throw $bad }
}
function Read-Ft2RoutingContract([string]$ExtensionZip) {
  Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
  try {
    $z = [IO.Compression.ZipFile]::OpenRead($ExtensionZip)
    try {
      $entries = @($z.Entries | Where-Object { $_.FullName -ceq 'archive-routing.json' })
      if ($entries.Count -ne 1) { throw 'missing or duplicate archive-routing.json' }
      $reader = New-Object IO.StreamReader($entries[0].Open())
      try { $c = $reader.ReadToEnd() | ConvertFrom-Json } finally { $reader.Dispose() }
      Assert-Ft2RoutingContract $c
      return $c
    } finally { $z.Dispose() }
  } catch { throw "Cannot read extension routing contract: $($_.Exception.Message). Rebuild the extension with pack.ps1 and rebuild the portable pack with build-ft2-pack.ps1 -ExtensionZip." }
}
function Get-Ft2ArchivePlan([string[]]$Files, $Contract) {
  Assert-Ft2RoutingContract $Contract
  $items = @(foreach ($f in $Files) {
    $normal = $f.Replace('\', '/')
    if (-not $normal.EndsWith('/')) { [pscustomobject]@{ Source = $f; Normal = $normal; Parts = @($normal.Split('/') | Where-Object { $_ }) } }
  })
  foreach ($r in ($Contract.rules | Sort-Object priority)) {
    $hits = @(foreach ($e in $items) {
      $match = switch -CaseSensitive ($r.match.kind) {
        'basename' { $e.Parts.Count -gt 0 -and $e.Parts[-1] -ieq $r.match.value }
        'segment' { $e.Parts -icontains $r.match.value }
        'suffix' { $e.Normal.EndsWith($r.match.value, [StringComparison]::OrdinalIgnoreCase) }
      }
      if ($match) { $e }
    })
    if (-not $hits.Count) { continue }
    $selected = if ($r.select -ceq 'allFiles') { $items } else { $hits }
    $entries = @(foreach ($e in $selected) {
      $start = 0
      if ($r.transform -ceq 'stripFirstMatchParentDepth') { $start = $hits[0].Parts.Count - 1 }
      elseif ($r.transform -ceq 'fromFirstMatchingSegment') { while ($e.Parts[$start] -ine $r.match.value) { $start++ } }
      if ($start -lt $e.Parts.Count) {
        [pscustomobject]@{ Source = $e.Source; Destination = ($e.Parts[$start..($e.Parts.Count - 1)] -join '/') }
      }
    })
    $t = $Contract.modTypes.($r.modType)
    $base = $t.destination.Replace('\', '/')
    return [pscustomobject]@{ RuleId = $r.id; ModType = $t.id; Entries = $entries
      GameRelativeDestinations = @(foreach ($e in $entries) { if ($base) { "$base/$($e.Destination)" } else { $e.Destination } }) }
  }
  return $null
}
function Get-Ft2ArchiveDestinations([string]$Zip, $Contract) {
  Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
  $z = [IO.Compression.ZipFile]::OpenRead($Zip)
  try { $files = @($z.Entries | ForEach-Object { $_.FullName }) } finally { $z.Dispose() }
  $plan = Get-Ft2ArchivePlan -Files $files -Contract $Contract
  if ($null -eq $plan) { throw "Unsupported local archive: $Zip (no extension routing rule matches)" }
  $plan.GameRelativeDestinations
}
