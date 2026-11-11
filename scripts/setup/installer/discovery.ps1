function Find-VortexExe {
  $c = @("$env:ProgramFiles\Black Tree Gaming Ltd\Vortex\Vortex.exe", "${env:ProgramFiles(x86)}\Black Tree Gaming Ltd\Vortex\Vortex.exe",
    "$env:LOCALAPPDATA\Programs\Black Tree Gaming Ltd\Vortex\Vortex.exe")
  foreach ($key in 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*') {
    Get-ItemProperty $key -ErrorAction SilentlyContinue | Where-Object { $_.PSObject.Properties['DisplayName'] -and $_.DisplayName -like 'Vortex*' -and $_.PSObject.Properties['InstallLocation'] } |
      ForEach-Object { $c += (Join-Path $_.InstallLocation 'Vortex.exe') }
  }
  $c | Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -First 1
}
function Find-GameDir {
  $steam = $null
  foreach ($k in 'HKCU:\Software\Valve\Steam', 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam') {
    $p = Get-ItemProperty $k -ErrorAction SilentlyContinue
    if ($p -and $p.PSObject.Properties['SteamPath']) { $steam = $p.SteamPath; break }
    if ($p -and $p.PSObject.Properties['InstallPath']) { $steam = $p.InstallPath; break }
  }
  if (-not $steam) { return $null }
  $libs = @($steam)
  $vdf = Join-Path $steam 'steamapps\libraryfolders.vdf'
  if (Test-Path -LiteralPath $vdf) {
    foreach ($m in [regex]::Matches((Get-Content -LiteralPath $vdf -Raw), '"path"\s+"([^"]+)"')) { $libs += $m.Groups[1].Value.Replace('\\', '\') }
  }
  foreach ($l in $libs) {
    $g = Join-Path $l 'steamapps\common\Farm Together 2'
    if (Test-Path -LiteralPath (Join-Path $g 'FarmTogether2.exe')) { return $g }
  }
  $null
}
