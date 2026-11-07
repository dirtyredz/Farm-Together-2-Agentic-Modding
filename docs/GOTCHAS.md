# GOTCHAS

Traps. Each: **trap -> why -> do instead.**

## build-host test rig

- **RDP login while another user is Active on the console.** -> Win10 Pro single session holds it behind
  a console-user prompt for ~30 s then refuses. -> The `FT2 RDP Watcher` SYSTEM task
  (`rdp-watcher.ps1`) disconnects cd-ci the instant a connection arrives; `FT2 Console Handback`
  (event 24, maintainer disconnect) returns it. cd-ci is only ever disconnected, never logged off.
- **Windows locks a disconnected RDP session.** -> maintainer's HKCU `DisableLockWorkstation=1` (set by
  `setup-rdp`) stops that for maintainer only. Never set it machine-wide: cd-ci relies on its lock task.
- **Unattended runs need an existing maintainer session.** -> Sign in once over RDP and close the window.
  After an build-host reboot the session is gone: RDP in once.
- **ssh command lines cap at ~8 KB.** -> Send scripts with scp, not `-EncodedCommand`.
- **build-host scheduled tasks are registered directly with Register-ScheduledTask on build-host.** -> They are remote
  infrastructure, not Command Deck schedules yet (exception noted in `CLAUDE.md`).
- **The build-host tasks run copies in `G:\farm-together-2-ci\`, not the repo.** -> Edits here do nothing on
  build-host until `tools/build-host/deploy.ps1` is run. (The `farm-together-2-ci` folder name is intentionally
  unchanged by the repo rename.)

## Game / modding

- **Launching from the Steam Library.** -> BepInEx does not load. -> Launch the .exe.
- **The game is IL2CPP (resolved 2026-11-06).** -> No `Managed\Assembly-CSharp.dll`; mods compile
  against `BepInEx\interop` (net6.0), which exists only after the first launch with BepInEx
  installed. Generation took under a minute on build-host (be.793, 113 DLLs), but give the first `run-test.ps1 -Seconds` 120+ so the
  game is not killed mid-generation. Note: FarmTogether2.exe can relaunch itself, so `game exited early` in session.log does not mean the game is gone; check for a leftover process on build-host.
- **Cheats on a hosted farm.** -> A host can enable experimental cheater-kick. -> Test on your own farm.

## Environment

- **Claude desktop is MSIX-packaged.** -> `%APPDATA%` can be virtualized for tools it spawns; check the
  real path before diagnosing installed-app data (e.g. Vortex plugins).
