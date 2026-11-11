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

- **`Vortex.exe --install-archive <absolute path>` is the headless local-zip install.** -> Vortex core (cli.ts) has `--download/-d`, `--install/-i <url>` (nxm:/https only) and `--install-archive <path>`; the last imports into the active game's downloads and runs the install. The arguments are forwarded to the running instance (single instance), so start Vortex first. `--game farmtogether2` is honoured only at startup (it discovers and manages the game); it is ignored on a second instance. Verified on build-host: both mods auto-enabled and auto-deployed with the default settings.
- **Start-Process -Wait waits for the whole process tree.** -> A script that launches Vortex and is run with Start-Process -Wait never returns (it hung a console time-share on build-host). -> Use `$p.WaitForExit()`.
- **Real BepInEx files from an earlier manual install block Vortex.** -> The pack installer moves them to `_ft2-pack-backup-<stamp>` first. build-host's rig-installed BepInEx was moved that way on 2026-11-07 (229 files); `BepInEx\interop` and `cache` are not in the zip and stay.
- **`--install nxm://...` needs a Premium account to run unattended.** -> Vortex (nxmProtocol.ts) downloads in-app only for Premium; otherwise it shows its "Download mod" dialog ("Download manually" / "Auto-download all") and waits for a click. Seen on build-host 2026-11-07: build-host's Nexus login is not Premium, the link logged `resolving download via protocol handler`, then the dialog sat there (screenshot). -> The pack script gives the first Nexus mod 120 s, then stops with exit 5. The Premium path is unverified.
- **`Steam API asked the game to close, will launch from the Steam interface` in Player-prev.log means BepInEx was killed.** -> With no `steam_appid.txt` next to `FarmTogether2.exe`, a direct exe launch (run-test, the Vortex extension, a hand launch) makes Steam close that process and relaunch the game, and the relaunched process never loads BepInEx (no LogOutput.log update). -> Keep `steam_appid.txt` (content `2418520`, no newline) in the game folder: `ft2-game-session.ps1` (the game-test operation only; the Vortex install never prepares Steam) writes it when missing, Fieldwork's `hand-test.ps1 -Deploy` does too, and the Vortex extension's setup() does (0.1.1). Check Player-prev.log first when a modded run shows no BepInEx.
- **A Steam started by a modded run suppresses BepInEx in every game it launches.** -> If `steam.exe` was itself started by a modded test run (command line `steam://run/2418520`) it inherits Doorstop's environment, and each game it relaunches skips BepInEx. -> Exit Steam from the tray and start it normally; `ft2-test-remote.ps1` and `hand-test.ps1` warn when they see such a steam.exe. Unverified end to end as of 2026-11-10 (diagnosed from the command line).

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
- **OpenSSH 10.6 prints a post-quantum KEX warning on stderr** (`** WARNING: connection is not using a post-quantum key exchange algorithm`, 5 lines), which scripts treating stderr as fatal turn into exit 2 before the game starts. -> Every ssh/scp call in `tools/` and the mods' `tools/` passes `-o WarnWeakCrypto=no`; in the root repo that is `tools/build-host/ssh-tools.ps1` (`Invoke-AnuSsh`/`Invoke-AnuScp`), never a bare `ssh`/`scp` (`~/.ssh/config` edits are guard-blocked).
- **Windows' own OpenSSH (System32, 9.5) rejects `-o WarnWeakCrypto=no`** (`Bad configuration option: warnweakcrypto`, exit 255), and a bare `ssh`/`scp` resolves to whichever comes first on PATH. -> `tools/build-host/ssh-tools.ps1` picks the ssh.exe + scp.exe pair from Git for Windows' `usr\bin` (from `git.exe`, then the standard installs), checks the option locally with `ssh -G -F none` (no connection; `-F NUL` fails in Git's msys ssh), caches it, and fails with exit 1 naming each candidate if none fits: install or update Git for Windows. scp always gets `-S <that ssh>`, else its child ssh comes from PATH again.
- **`Join-Path G:\... x` throws on build-host** (no G: drive) -> Build build-host paths on build-host with string joins; `operation-run.ps1` does.

## Portable pack development

- **Old extension ZIP has no archive-routing.json.** -> The pack cannot safely predict its routing.
  -> Run the child `pack.ps1`, then `build-ft2-pack.ps1 -ExtensionZip <new zip>`.
- **Linked worktree has no child checkout.** -> Development parity tests need shared fixtures and
  Node. -> Set `$env:FT2_EXTENSION_ROOT` to the child checkout before
  `Invoke-Pester -Path scripts/setup/tests -EnableExit`. Missing inputs fail the gate clearly.
  Portable runtime reads only its selected extension ZIP and needs neither checkout nor Node.
- **Copying only the installer script.** -> Its helpers are required. -> Keep the complete extracted
  pack folder, including `installer/`, together.
