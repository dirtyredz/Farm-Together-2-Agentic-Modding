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
  game is not killed mid-generation. Note: FarmTogether2.exe can relaunch itself, so `game exited early` in session.log does not mean the game is gone; check for a leftover process on build-host. `ft2-game-session.ps1` now follows a relaunched process and sweeps any leftover FarmTogether2.exe (by full path) at session end, logging `sweep:` lines in session.log.
- **Vortex cannot install BepInEx 6 IL2CPP for us.** -> Vortex core has no BepInEx support, and the Moonlight Peaks extension (our template) declares no BepInEx dependency or IL2CPP setting; it only places zips. -> BepInEx is installed by `tools/build-host/install-bepinex.ps1`. The FT2 extension also accepts a BepInEx loader pack zip (doorstop_config.ini) and installs it to the game root, but that is a convenience, not a managed dependency.
- **Vortex extension on build-host loads only after a Vortex restart**, and build-host's Vortex runs as maintainer (`%APPDATA%` = `~\AppData\Roaming`). `deploy-vortex-extension.ps1` replaces only `plugins\farmtogether2`.
- **Vortex deploys FT2 mods as symlinks, not hardlinks.** -> Its staging folder is on C: (`%APPDATA%\Vortex\farmtogether2\mods`) and the game is on G:, so hardlinks are impossible; Vortex picked Symlink Deployment (verified 2026-11-07: both test DLLs appeared in `BepInEx\plugins` as symlinks). -> If a plugin ever fails to load only when installed via Vortex, suspect the symlink first.
- **deploy-vortex-extension.ps1 needs the child checkout.** -> It packs `mods/FarmTogether2Vortex` (or `-ExtensionRoot`), and in a linked worktree `mods/` is empty. -> Pass `-ExtensionRoot`, or clone the repo into `mods/`.
- **The Nexus category is on the `site` domain.** -> Modding Tools > Vortex Extensions is a different id space from the `info.json` `gameId` 7911 (FT2's game domain id). -> Do not mix them up when filling the upload form.
- **Keep exactly one Main file on the extension page.** -> An update replaces/archives the previous Main file. -> Upload each new version as the sole active Main file.
- **`run-test.ps1` screenshots are not usable as gameart.** -> They show the title screen and desktop UI, not a clean farm scene. -> The art came from Steam's library hero image (640x360 crop).
- **Cheats on a hosted farm.** -> A host can enable experimental cheater-kick. -> Test on your own farm.

## Environment

- **Claude desktop is MSIX-packaged.** -> `%APPDATA%` can be virtualized for tools it spawns; check the
  real path before diagnosing installed-app data (e.g. Vortex plugins).

## Game UI (found while building ClickToChoose)

- **Hovering selects.** -> `MilkInputModule.HandlePointerExitAndEnterSelect` makes every navigable Selectable the
  pointer enters the EventSystem selection, and option screens treat selection as "preview this item"
  (`ItemListBaseScreen.SelectItem`). -> Scope a patch to the screen you care about; see
  `09-exploring-the-assembly.md` and `mods/ClickToChoose/docs/ARCHITECTURE.md`.
- **Interop DLLs have no method bodies.** -> Use a Cpp2IL ISIL dump to read behaviour (guide 09).
- **`mods/<Name>` builds need reference DLLs on build-host.** -> `tools/get-game-reference.ps1`, then
  `-p:FarmTogether2GamePath=<repo>\.tmp\game-ref` (or set the env var `FarmTogether2GamePath`).
