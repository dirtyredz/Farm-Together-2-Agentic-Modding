function Initialize-Ft2PackRun([string]$ScriptDirectory, [string]$Name) {
  $here = $ScriptDirectory
  $root = $here
  while ($root -and -not (Test-Path -LiteralPath (Join-Path $root '.git'))) { $root = Split-Path -Parent $root }
  $logDir = if ($root) { Join-Path $root '.tmp\owner-runs' } else { Join-Path $here 'logs' }
  New-Item -ItemType Directory -Path $logDir -Force | Out-Null
  $script:LogFile = Join-Path $logDir ("$Name-{0}-{1}.log" -f (Get-Date -Format 'yyyyMMdd-HHmmss'), $PID)

  return $root
}
function Write-Log([string]$Message) {
  $line = '{0} {1}' -f (Get-Date -Format 'HH:mm:ss'), $Message
  Write-Host $line
  Add-Content -LiteralPath $script:LogFile -Value $line -Encoding UTF8
}
function Complete-Run([int]$Code, [string]$Reason) {
  if ($Reason) { Write-Log "STOPPED: $Reason" }
  $final = if ($Code -eq 0) { "OK (exit 0) log: $($script:LogFile)" } else { "FAILED (exit $Code) log: $($script:LogFile)" }
  Add-Content -LiteralPath $script:LogFile -Value $final -Encoding UTF8
  Write-Host $final
  exit $Code
}
