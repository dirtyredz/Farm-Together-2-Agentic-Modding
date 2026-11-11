# Our Setup - Machines and the build-host Test Rig

Updated 2026-11-06.

## Machines

| Machine | Role |
|---|---|
| **build-host** (this PC) | Edits, notes, builds. FT2 is **not installed here** (as of this snapshot). |
| **build-host** (`ssh build-host`, localhost) | Spare LAN PC. Runs FT2 unattended for tests; also hosts the `cd-ci` CI runner. |

The game is expected on build-host at `G:\SteamLibrary\steamapps\common\Farm Together 2` (owner step, see
`dk list`). BepInEx 6 IL2CPP (be.793) is installed there by `tools/build-host/install-bepinex.ps1` from the pin in `scripts/setup/ft2-pack.json` (SHA-256 verified; re-runnable;
the zip is cached in `G:\farm-together-2-ci\downloads`).

## How the rig works

build-host is Windows 10 Pro with a single console session shared with CI account `cd-ci`. `cd-ci` owns the
console by default; `maintainer` takes it for owner RDP or a test run and it **must** go back.

- **Connect (owner):** `tools/build-host/build-host.rdp` (desktop copy "build-host (maintainer).rdp"). Closing the window
  returns the console to `cd-ci` within seconds. Don't sign out of maintainer.
- **`tools/build-host/setup-rdp.ps1`**: enable RDP, set maintainer's password, save it locally. `-DryRun`, `-RotatePassword`.
- **`tools/build-host/deploy.ps1`**: copies `tools/build-host/remote/*` + `rig.config.psd1` (flattened) to `G:\farm-together-2-ci\` and registers
  the SYSTEM tasks (`FT2 Console Handback`, `Console To maintainer`, `Console To CdCi`, `RDP Watcher`,
  `Console Prep RDP`). The build-host tasks call the copies there, not this repo.
- **`tools/build-host/run-test.ps1`**: the game test. Waits for CI idle (no `Runner.Worker`), takes the
  console, launches the game .exe at BelowNormal (not via the Steam Library, so BepInEx loads),
  grabs a screenshot and `BepInEx\LogOutput.log`, closes the game, hands the console back and
  verifies. Params: `-DryRun`, `-Seconds` (90), `-WaitMinutes` (30; 0 = check once), `-GameDir`,
  `-HostName`. Output: `.tmp/test-runs/<RunId>/` (RunId = `yyyyMMdd-HHmmss-<6 hex>`).
- **`tools/build-host/run-vortex-install.ps1`**: the Vortex pack install; never launches the game. It does
  not build or deploy the pack, so run in order: `scripts\setup\build-ft2-pack.ps1` ->
  `tools\build-host\deploy-pack.ps1` (copies `dist/ft2-pack` to `<RemoteRoot>\pack`, SHA-256 verified) ->
  `run-vortex-install.ps1`. Params: `-DryRun`, `-PackDir`, `-SkipNexus`, `-InstallTimeoutSeconds`
  (900), `-WaitMinutes`, `-GameDir`, `-HostName`. Output: `.tmp/vortex-installs/<RunId>/`
  (session.log, run.log, install.log/.err, screenshot.png, evidence.txt with the installer exit
  code, vortex-tail.log, done.flag).
- Both go through `operation-run.ps1` and the shared remote `console-session.ps1` (CI-idle wait,
  maintainer-session checks, the transient `FT2 Game Session` task, wait for `done.flag`, then ALWAYS
  hand the console back to `cd-ci` and verify). `-DryRun` on either = checks only on build-host (CI idle,
  maintainer session, game exe / deployed pack); no switch, no task, no launch.
- **Exit codes (both):** 0 OK; 1 prerequisite/invalid input (remote scripts not deployed -> run
  `deploy.ps1`; pack not deployed); 2 ssh/scp failure; 3 CI busy past the wait, or another FT2
  operation running; 4 no maintainer session; 5 maintainer session locked; 6 HAND-BACK FAILED (cd-ci not
  Active on the console; read `G:\farm-together-2-ci\logs\console-switch.log` and
  `runs\<RunId>\run.log`; always wins); 7 timeout (Vortex: installer nonzero exit or timeout).
- Prerequisite on build-host: Git for Windows. All rig scripts use its OpenSSH (`ssh.exe`/`scp.exe`
  from `usr\bin`, resolved by `tools/build-host/ssh-tools.ps1`); Windows' System32 OpenSSH is rejected
  (no `-o WarnWeakCrypto=no`). After pulling new remote scripts, run `tools\build-host\deploy.ps1`.

Per-script detail: `tools/build-host/remote/build-host-README.md`; all host/account/task/path literals live in `tools/build-host/rig.config.psd1`. Traps: [docs/GOTCHAS.md](docs/GOTCHAS.md).
Scheduled-task exception (tasks registered outside Command Deck): [CLAUDE.md](CLAUDE.md).
