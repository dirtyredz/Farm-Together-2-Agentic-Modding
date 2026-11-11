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
- **`tools/build-host/run-test.ps1`**: one unattended run. Waits for CI idle (no `Runner.Worker`), takes the
  console, launches the game .exe at BelowNormal (not via the Steam Library, so BepInEx loads),
  grabs a screenshot and `BepInEx\LogOutput.log`, closes the game, hands the console back and
  verifies. Output: `.tmp/test-runs/<timestamp>/`. `-DryRun` = checks only. Exit 6 = hand-back
  failed; read `G:\farm-together-2-ci\logs\console-switch.log`.

Per-script detail: `tools/build-host/remote/build-host-README.md`; all host/account/task/path literals live in `tools/build-host/rig.config.psd1`. Traps: [docs/GOTCHAS.md](docs/GOTCHAS.md).
Scheduled-task exception (tasks registered outside Command Deck): [CLAUDE.md](CLAUDE.md).
