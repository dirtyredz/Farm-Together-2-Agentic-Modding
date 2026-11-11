function Get-VortexProcs([string]$VortexExe) { @(Get-Process -Name 'Vortex' -ErrorAction SilentlyContinue | Where-Object { try { $_.Path -ieq $VortexExe } catch { $false } }) }
function Invoke-Vortex([string]$VortexExe, [string]$UserDataDir, [string[]]$VortexArgs, [scriptblock]$Log) {
  $allArgs = @(); if ($UserDataDir) { $allArgs += @('--user-data', $UserDataDir) }; $allArgs += $VortexArgs
  $q = $allArgs | ForEach-Object { if ($_ -match '\s') { '"' + $_ + '"' } else { $_ } }
  if ($Log) { & $Log "> Vortex.exe $($q -join ' ')" }
  Start-Process -FilePath $VortexExe -ArgumentList ($q -join ' ') | Out-Null
}

function Stop-Ft2Vortex([string]$VortexExe, [scriptblock]$Log) {
  $running = @(Get-VortexProcs -VortexExe $VortexExe)
  if (-not $running.Count) { return }
  if ($Log) { & $Log "closing Vortex ($($running.Count) processes)" }
  foreach ($p in $running) { try { $null = $p.CloseMainWindow() } catch {} }
  if (-not (Wait-Until { @(Get-VortexProcs -VortexExe $VortexExe).Count -eq 0 } 20)) {
    foreach ($p in (Get-VortexProcs -VortexExe $VortexExe)) { try { $p.Kill() } catch {} }
    if (-not (Wait-Until { @(Get-VortexProcs -VortexExe $VortexExe).Count -eq 0 } 15)) { throw 'could not close Vortex; close it from the system tray and re-run' }
  }
}
