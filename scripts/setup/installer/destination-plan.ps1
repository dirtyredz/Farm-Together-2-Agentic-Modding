function Test-IsLink([string]$Path) { ([IO.File]::GetAttributes($Path) -band [IO.FileAttributes]::ReparsePoint) -ne 0 }
# Refuse lexical escape and traversing existing directory links/junctions. Leaf links are skipped by callers.
function Resolve-Ft2Destination([string]$Root, [string]$Relative) {
  $rootPath = [IO.Path]::GetFullPath($Root).TrimEnd('\', '/')
  if (-not $Relative -or [IO.Path]::IsPathRooted($Relative) -or $Relative -match '[:\x00-\x1f]' -or @($Relative.Replace('\','/').Split('/') | Where-Object { $_ -eq '..' -or $_ -eq '.' -or $_ -eq '' -or $_ -match '[. ]$' }).Count) { throw "Unsafe destination: $Relative" }
  $path = [IO.Path]::GetFullPath((Join-Path $rootPath $Relative))
  if (-not $path.StartsWith($rootPath + '\', [StringComparison]::OrdinalIgnoreCase)) { throw "Destination escapes root: $Relative" }
  $parent = Split-Path -Parent $path
  while ($parent -and $parent.Length -ge $rootPath.Length) {
    if ((Test-Path -LiteralPath $parent) -and (Test-IsLink $parent)) { throw "Destination traverses a link: $parent" }
    $parent = Split-Path -Parent $parent
  }
  $path
}
function Get-Ft2CollisionPlan($Archives, $Contract, [string]$GameDir, [string[]]$StagedNames) {
  $pending = @(); $collisions = @(); $seen = @{}
  foreach ($a in $Archives) {
    $pattern = '^' + [regex]::Escape([IO.Path]::GetFileNameWithoutExtension($a.Path))
    if (@($StagedNames | Where-Object { $_ -match $pattern }).Count) { continue }
    $pending += $a
    foreach ($rel in (Get-Ft2ArchiveDestinations -Zip $a.Path -Contract $Contract)) {
      $source = Resolve-Ft2Destination -Root $GameDir -Relative $rel
      if (-not $seen.ContainsKey($source) -and (Test-Path -LiteralPath $source -PathType Leaf) -and -not (Test-IsLink $source)) {
        $collisions += [pscustomobject]@{ GameRoot = [IO.Path]::GetFullPath($GameDir); Relative = $rel; Source = $source }
      }
      $seen[$source] = $true
    }
  }
  [pscustomobject]@{ PendingArchives = $pending; Collisions = $collisions }
}
function Move-Ft2Collisions($Plan, [string]$BackupRoot, [scriptblock]$Log) {
  # Validate the entire move set before the first mutation, then recheck each source.
  $moves = @(foreach ($c in $Plan.Collisions) {
    $src = Resolve-Ft2Destination $c.GameRoot $c.Relative
    $dest = Resolve-Ft2Destination $BackupRoot $c.Relative
    if (Test-Path -LiteralPath $dest) { throw "Backup already exists: $dest" }
    [pscustomobject]@{ Source = $src; Destination = $dest; Relative = $c.Relative; GameRoot = $c.GameRoot }
  })
  foreach ($m in $moves) {
    $src = Resolve-Ft2Destination $m.GameRoot $m.Relative
    $dest = Resolve-Ft2Destination $BackupRoot $m.Relative
    if ((Test-Path -LiteralPath $src -PathType Leaf) -and -not (Test-IsLink $src)) {
      New-Item -ItemType Directory -Path (Split-Path -Parent $dest) -Force | Out-Null
      Move-Item -LiteralPath $src -Destination $dest
      if ($Log) { & $Log "moved aside: $($m.Relative)" }
    }
  }
}
