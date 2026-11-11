# build-host side: dot-source (rig.ps1 does) to get the ONE ssh/scp pair every rig script uses.
# Windows' own OpenSSH (System32, 9.5) rejects "-o WarnWeakCrypto=no", and PATH order decides which
# ssh a bare "ssh" finds, so the pair is chosen here from Git for Windows (usr\bin), capability-checked
# with a local "ssh -G" (no connection), and cached for the run. scp always gets "-S <that ssh>" so its
# child ssh cannot come from PATH either. PATH and ~/.ssh/config are never changed.
# Callers: Use-AnuOpenSsh (owner-run scripts: logs the choice or ends the run with exit 1),
# Invoke-AnuSsh / Invoke-AnuScp (merged output lines; $LASTEXITCODE holds the native exit code).
$script:AnuOpenSsh = $null
$script:AnuSshOptions = @('-o', 'BatchMode=yes', '-o', 'WarnWeakCrypto=no')

# Candidate Git for Windows usr\bin folders, most specific first: the installed git.exe, then the standard installs.
function Get-AnuOpenSshCandidates {
  $dirs = New-Object System.Collections.Generic.List[string]
  foreach ($g in @(Get-Command git.exe -CommandType Application -ErrorAction SilentlyContinue)) {
    # <root>\cmd\git.exe, <root>\bin\git.exe, <root>\mingw64\bin\git.exe, <root>\ucrt64\bin\git.exe
    $d = Split-Path -Parent $g.Source
    for ($i = 0; $i -lt 3 -and $d; $i++) {
      if (Test-Path -LiteralPath (Join-Path $d 'usr\bin')) { $dirs.Add((Join-Path $d 'usr\bin')); break }
      $d = Split-Path -Parent $d
    }
  }
  foreach ($root in @($env:ProgramFiles, ${env:ProgramFiles(x86)}, $env:ProgramW6432)) {
    if ($root) { $dirs.Add((Join-Path $root 'Git\usr\bin')) }
  }
  if ($env:LOCALAPPDATA) { $dirs.Add((Join-Path $env:LOCALAPPDATA 'Programs\Git\usr\bin')) }
  $seen = @{}
  foreach ($d in $dirs) { $k = $d.TrimEnd('\').ToLowerInvariant(); if (-not $seen.ContainsKey($k)) { $seen[$k] = 1; $d.TrimEnd('\') } }
}

# Local-only probe: "ssh -G" prints the resolved config and connects nowhere. Returns '' when the
# option is accepted, else the reason. Native stderr is captured with 'Continue' (5.1 turns it into errors under 'Stop').
function Test-AnuSshOptionSupport([string]$SshPath) {
  $prev = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
  try {
    $out = @(& $SshPath -G -F none @script:AnuSshOptions probe.invalid 2>&1)
    if ($LASTEXITCODE -eq 0) { return '' }
    $err = @($out | Where-Object { $_ -is [System.Management.Automation.ErrorRecord] } | ForEach-Object { "$_" })
    return "rejects the rig's ssh options (exit $LASTEXITCODE): $($err -join ' ')"
  } catch { return "could not run: $($_.Exception.Message)" }
  finally { $ErrorActionPreference = $prev }
}

# Returns @{ SshPath; ScpPath } (absolute, same folder) or throws listing every candidate and why it failed.
function Resolve-AnuOpenSsh {
  if ($script:AnuOpenSsh) { return $script:AnuOpenSsh }
  $why = @()
  foreach ($dir in @(Get-AnuOpenSshCandidates)) {
    $ssh = Join-Path $dir 'ssh.exe'; $scp = Join-Path $dir 'scp.exe'
    if (-not (Test-Path -LiteralPath $ssh -PathType Leaf)) { $why += "$dir : no ssh.exe"; continue }
    if (-not (Test-Path -LiteralPath $scp -PathType Leaf)) { $why += "$dir : no scp.exe beside ssh.exe"; continue }
    $reason = Test-AnuSshOptionSupport $ssh
    if ($reason) { $why += "$dir : $reason"; continue }
    $script:AnuOpenSsh = [pscustomobject]@{ SshPath = $ssh; ScpPath = $scp }
    return $script:AnuOpenSsh
  }
  if (-not $why) { $why = @('(no Git for Windows install found)') }
  throw ("no compatible ssh/scp pair. The rig needs Git for Windows' OpenSSH (it accepts -o WarnWeakCrypto=no; " +
    "Windows' System32 OpenSSH does not). Install or update Git for Windows (https://git-scm.com/download/win). Examined: " + ($why -join '; '))
}

# For owner-run scripts: resolve once, log the pair, or end the run with exit 1 (prerequisite missing).
function Use-AnuOpenSsh {
  try { $t = Resolve-AnuOpenSsh } catch { Complete-OwnerRun 1 $_.Exception.Message }
  Write-Log "ssh: $($t.SshPath); scp: $($t.ScpPath)"
  $t
}

# ssh <host> <command> with the rig options. Emits output lines (stderr merged, as strings).
function Invoke-AnuSsh {
  param([Parameter(Mandatory)][string]$HostName, [Parameter(Mandatory)][string]$Command, [object]$InputText)
  $t = Resolve-AnuOpenSsh
  $prev = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
  try {
    if ($PSBoundParameters.ContainsKey('InputText')) { $InputText | & $t.SshPath @script:AnuSshOptions $HostName $Command 2>&1 | ForEach-Object { "$_" } }
    else { & $t.SshPath @script:AnuSshOptions $HostName $Command 2>&1 | ForEach-Object { "$_" } }
  } finally { $ErrorActionPreference = $prev }
}

# scp <args> with the rig options and -S <resolved ssh>. Emits output lines (stderr merged, as strings).
function Invoke-AnuScp {
  param([Parameter(Mandatory)][string[]]$Arguments)
  $t = Resolve-AnuOpenSsh
  $prev = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
  try { & $t.ScpPath -S $t.SshPath @script:AnuSshOptions @Arguments 2>&1 | ForEach-Object { "$_" } }
  finally { $ErrorActionPreference = $prev }
}

# A PowerShell single-quoted literal for the remote shell (build-host's ssh shell is PowerShell). Double quotes,
# line breaks and a trailing backslash cannot survive the second hop (powershell.exe -File) intact, so
# they are refused rather than mangled.
function ConvertTo-AnuPsLiteral([string]$Value) {
  if ($Value -match '["\r\n\0]' -or $Value.EndsWith('\')) { throw "value not allowed in a remote argument (no double quote, line break or trailing backslash): $Value" }
  "'" + [System.Management.Automation.Language.CodeGeneration]::EscapeSingleQuotedStringContent($Value) + "'"
}


function New-AnuExtensionDeployCommand([string]$ScriptPath, [string]$ArchivePath, [string]$ExpectedSha256, [string]$PluginName) {
  $cmd = "powershell -NoProfile -ExecutionPolicy Bypass -File $(ConvertTo-AnuPsLiteral $ScriptPath) -ArchivePath $(ConvertTo-AnuPsLiteral $ArchivePath) -ExpectedSha256 $(ConvertTo-AnuPsLiteral $ExpectedSha256) -PluginName $(ConvertTo-AnuPsLiteral $PluginName); exit `$LASTEXITCODE"
  if ($cmd.Length -gt 8000) { throw 'remote command exceeds 8000-char ssh limit' }
  $cmd
}
