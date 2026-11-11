function Read-LogFrom([long]$Offset, [string]$VortexLog) {
  if (-not (Test-Path -LiteralPath $vortexLog)) { return '' }
  $fs = [IO.File]::Open($vortexLog, 'Open', 'Read', 'ReadWrite')
  try { if ($Offset -gt $fs.Length) { $Offset = 0 }; $null = $fs.Seek($Offset, 'Begin'); (New-Object IO.StreamReader($fs)).ReadToEnd() } finally { $fs.Dispose() }
}
function Get-LogLength([string]$VortexLog) { if (Test-Path -LiteralPath $vortexLog) { (Get-Item -LiteralPath $vortexLog).Length } else { 0 } }
function Wait-Until([scriptblock]$Condition, [int]$Seconds) {
  $end = (Get-Date).AddSeconds($Seconds)
  while ((Get-Date) -lt $end) { if (& $Condition) { return $true }; Start-Sleep -Seconds 2 }
  [bool](& $Condition)
}
function Test-Staged([string]$Pattern, [string]$StagingDir) {
  (Test-Path -LiteralPath $stagingDir) -and [bool](Get-ChildItem -LiteralPath $stagingDir -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -match $Pattern })
}
function Test-Deployed([string]$StagedName, [string]$GameDir) {
  $manifests = @(Get-ChildItem -LiteralPath $GameDir -Filter 'vortex.deployment*.json' -File -Recurse -Depth 3 -ErrorAction SilentlyContinue)
  foreach ($m in $manifests) { if ((Get-Content -LiteralPath $m.FullName -Raw) -like "*$StagedName*") { return $true } }
  $false
}
