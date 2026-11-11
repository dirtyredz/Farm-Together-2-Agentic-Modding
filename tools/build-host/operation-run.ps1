# build-host side: dot-source (after ..\lib\owner-run.ps1 and rig.ps1) to get Invoke-AnuOperation, the ONE
# way an owner command runs a console operation on build-host. Each named operation maps to a fixed remote
# adapter with its own typed parameters; no script filename, command text or parameter dictionary is
# accepted. It resolves the ssh/scp pair, makes a collision-resistant RunId, runs the deployed adapter over
# ssh (a short command line, no encoded script bodies), downloads runs\<RunId>\ (also after a failure),
# and returns the operation exit code. The caller ends the run with Complete-OwnerRun.
# Exit codes: 0 ok / dry-run checks passed; 1 prerequisite or invalid input; 2 ssh/scp failure (also a
# failed evidence download after an otherwise successful operation); 3 CI busy or another FT2 operation
# running; 4 no maintainer session; 5 maintainer session locked; 6 HAND-BACK FAILED; 7 acquisition / operation /
# cleanup / completion timeout.

$script:AnuOperations = @{
  GameTest      = @{ Adapter = 'ft2-test-remote.ps1'; Results = 'test-runs' }
  VortexInstall = @{ Adapter = 'ft2-vortex-remote.ps1'; Results = 'vortex-installs' }
}
$script:AnuKnownOperationCodes = 0, 1, 3, 4, 5, 6, 7
$script:AnuSshCommandLimit = 8000   # docs/GOTCHAS.md: ssh command lines cap at ~8 KB

function New-AnuRunId {
  '{0}-{1}' -f (Get-Date -Format 'yyyyMMdd-HHmmss'), ([guid]::NewGuid().ToString('N').Substring(0, 6))
}

# A PowerShell single-quoted literal for the remote shell (build-host's ssh shell is PowerShell). Double quotes,
# line breaks and a trailing backslash cannot survive the second hop (powershell.exe -File) intact, so
# they are refused rather than mangled.
function ConvertTo-AnuPsLiteral([string]$Value) {
  if ($Value -match '["\r\n\0]' -or $Value.EndsWith('\')) { throw "value not allowed in a remote argument (no double quote, line break or trailing backslash): $Value" }
  "'" + [System.Management.Automation.Language.CodeGeneration]::EscapeSingleQuotedStringContent($Value) + "'"
}

# The remote command line: refuse cleanly if the adapter is not deployed, else run it and pass its exit code back.
function New-AnuOperationCommand([string]$RemoteRoot, [string]$Adapter, [System.Collections.Specialized.OrderedDictionary]$Parameters) {
  $path = ConvertTo-AnuPsLiteral ($RemoteRoot.TrimEnd('\') + '\' + $Adapter)   # string join: build-host has no G: drive for Join-Path
  $parts = foreach ($k in $Parameters.Keys) {
    $v = $Parameters[$k]
    if ($v -is [switch] -or $v -is [bool]) { if ($v) { "-$k" } }
    elseif ($v -is [int]) { "-$k $v" }
    elseif ($null -ne $v -and "$v" -ne '') { "-$k $(ConvertTo-AnuPsLiteral ([string]$v))" }
  }
  $cmd = "`$s = $path; if (-not (Test-Path -LiteralPath `$s)) { Write-Output ('MISSING_REMOTE_SCRIPT ' + `$s + ' (run tools\build-host\deploy.ps1 first)'); exit 1 }; " +
    "powershell -NoProfile -ExecutionPolicy Bypass -File `$s $(@($parts) -join ' '); exit `$LASTEXITCODE"
  if ($cmd.Length -gt $script:AnuSshCommandLimit) { throw "remote command is $($cmd.Length) chars, over the $($script:AnuSshCommandLimit)-char ssh limit" }
  $cmd
}

# Exit precedence: a known remote 6 always wins; otherwise a known remote failure is kept (a copy failure is
# only logged); a remote success with a failed copy is 2; an unknown remote code (ssh 255, crash) is 2.
function Resolve-AnuOperationExit([int]$RemoteCode, [int]$CopyCode) {
  if ($RemoteCode -eq 6) { return 6 }
  if ($script:AnuKnownOperationCodes -notcontains $RemoteCode) { return 2 }
  if ($RemoteCode -ne 0) { return $RemoteCode }
  if ($CopyCode -ne 0) { return 2 }
  0
}

function Invoke-AnuOperation {
  [CmdletBinding(DefaultParameterSetName = 'GameTest')]
  param(
    [Parameter(Mandatory, ParameterSetName = 'GameTest')][switch]$GameTest,
    [Parameter(ParameterSetName = 'GameTest')][ValidateRange(1, 86400)][int]$Seconds = 90,
    [Parameter(Mandatory, ParameterSetName = 'VortexInstall')][switch]$VortexInstall,
    [Parameter(ParameterSetName = 'VortexInstall')][string]$PackDir,
    [Parameter(ParameterSetName = 'VortexInstall')][switch]$SkipNexus,
    [Parameter(ParameterSetName = 'VortexInstall')][ValidateRange(1, 86400)][int]$InstallTimeoutSeconds = 900,
    [string]$HostName, [string]$GameDir, [ValidateRange(0, 1440)][int]$WaitMinutes = 30, [switch]$DryRun)
  $op = $PSCmdlet.ParameterSetName
  $spec = $script:AnuOperations[$op]
  $rig = Import-Rig
  if (-not $HostName) { $HostName = $rig.HostName }
  $runId = New-AnuRunId
  $p = [ordered]@{ RunId = $runId }
  if ($op -eq 'GameTest') { $p.Seconds = $Seconds }
  $p.WaitMinutes = $WaitMinutes
  $p.GameDir = $GameDir
  if ($op -eq 'VortexInstall') { $p.PackDir = $PackDir; $p.SkipNexus = [bool]$SkipNexus; $p.InstallTimeoutSeconds = $InstallTimeoutSeconds }
  $p.DryRun = [bool]$DryRun
  try { $cmd = New-AnuOperationCommand $rig.RemoteRoot $spec.Adapter $p } catch { Write-Log "invalid operation input: $($_.Exception.Message)"; return 1 }
  $null = Use-AnuOpenSsh
  $resultsRoot = Join-Path $script:RepoRoot ".tmp\$($spec.Results)"
  Write-Log "$op $runId ($(if ($DryRun) { 'dry run' } else { 'execute' })) on $HostName via $($spec.Adapter)"
  $remote = 2; $copy = 2
  try {
    Invoke-AnuSsh -HostName $HostName -Command $cmd | ForEach-Object { Write-Log $_ }
    $remote = $LASTEXITCODE   # captured before scp changes it
    New-Item -ItemType Directory $resultsRoot -Force | Out-Null
    Invoke-AnuScp -Arguments @('-q', '-r', "${HostName}:$($rig.RemoteRootScp)/runs/$runId", $resultsRoot) | ForEach-Object { Write-Log "scp: $_" }
    $copy = $LASTEXITCODE
  } catch { Write-Log "transport: $($_.Exception.Message)" }
  $dest = Join-Path $resultsRoot $runId
  if ($copy -eq 0) { Write-Log "Results: $dest (remote exit $remote)" } else { Write-Log "WARN: evidence download failed (scp exit $copy); remote exit $remote" }
  $code = Resolve-AnuOperationExit $remote $copy
  if ($code -eq 6) { Write-Log "WARN: HAND-BACK FAILED. $($rig.CiUser) is not Active on the build-host console; CI jobs will be refused until fixed (see $($rig.RemoteRoot)\logs\console-switch.log and runs\$runId\run.log)." }
  $code
}
