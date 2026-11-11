# DECISIONS

Choices worth not re-litigating, newest first.

## 2026-11-10 - build-host rig: two named, typed operations over one console mechanism; one capability-checked ssh/scp pair

**Decision:** The console time-share (CI wait, maintainer checks, transient task, done.flag, verified hand-back) is one function, `Invoke-AnuConsoleSession` in `tools/build-host/remote/console-session.ps1`. Operations are fixed and typed: the game test (`run-test.ps1` -> `ft2-test-remote.ps1` -> `ft2-game-session.ps1`) and the Vortex install (`run-vortex-install.ps1` -> `ft2-vortex-remote.ps1` -> `ft2-vortex-session.ps1`), joined on build-host by `Invoke-AnuOperation -GameTest | -VortexInstall` (parameter sets). `-SessionScript`/`-SessionArgs` were removed outright. All build-host ssh/scp goes through `tools/build-host/ssh-tools.ps1`, which picks Git for Windows' ssh.exe + scp.exe from one `usr\bin`, checks `-o WarnWeakCrypto=no` locally with `ssh -G -F none`, and passes scp `-S <that ssh>`. The legacy task key/name `Tasks.GameSession` / `FT2 Game Session` is kept and now means "the one transient FT2 operation task".
**Why:** a filename plus a raw argument string crossed ssh, the Vortex session had to accept an unused `-Seconds`, and the hand-back logic lived inside the game adapter. Windows' System32 OpenSSH rejects `WarnWeakCrypto`, so a bare `ssh` worked or failed depending on PATH order.
**Rejected:** a generic remote-execution abstraction (out of scope); keeping the raw session pass-through for compatibility (no callers outside this repo); editing PATH or `~/.ssh/config` to steer ssh selection; probing ssh with a real connection.
## 2026-11-07 - Setting up another PC: drive the real Vortex through its own CLI, nothing else

**Decision:** `scripts/setup/install-ft2-vortex-pack.ps1` closes Vortex, drops the extension in `%APPDATA%\Vortex\plugins\farmtogether2`, starts `Vortex.exe --game farmtogether2` (discovers + manages the game, no Manage click), then feeds each archive to the running instance with `--install-archive <abs path>` (BepInEx first) and Nexus mods with `--install nxm://farmtogether2/mods/<id>/files/<fileId>`. Vortex core installs, enables and deploys; the script only waits and verifies (staging folder, deployment json). Mod list and file ids live in `scripts/setup/ft2-pack.json`. Real files the archives would deliver are moved to `<game>\_ft2-pack-backup-<stamp>` first so Vortex does not prompt.
**Why:** the mods then appear in Vortex and are managed there; no Vortex state is touched by hand (LevelDB stays Vortex-owned). **Rejected:** copying into `BepInEx\plugins`; writing Vortex state; a drag-drop README.

## 2026-11-07 - Vortex extension: own public repo, info.json version, NEXUS.md page source, Chrome publishing

**Decision:** The extension moved out of `tools/vortex/farmtogether2/` into its own public repo `dirtyredz/FarmTogether2Vortex`, checked out at `mods/FarmTogether2Vortex/` (history kept via `git subtree split`). `info.json` is the sole version source and starts at 0.1.0 (an exception to the mods' 1.0.0 convention). `NEXUS.md` is the page source; `nexus-paste.md` (BBCode) is generated from it and committed, deliberately unlike Moonlight Peaks where the live page is authoritative. Publishing drives the owner's logged-in Chrome via the repo's `nexus-publish` skill: no Nexus credentials stored, no upload-API interception.
**Why:** a repo under `tools/` cannot be cloned or published standalone; the extension needs its own release cycle, tests and Nexus page.
**Rejected:** keeping it under `tools/`; a git submodule; Moonlight Peaks' live-page-as-source.

## 2026-11-06 - Vortex extension: hand-written plain JS under tools/vortex/ (Superseded 2026-11-07: moved to its own repo.)

**Decision:** The FT2 Vortex extension is source in `tools/vortex/farmtogether2/` (game id `farmtogether2`, Steam 2418520, `FarmTogether2.exe`), deployed to build-host's Vortex plugins folder by `tools/build-host/deploy-vortex-extension.ps1`. Three installer rules (BepInEx loader pack, zip with a `BepInEx/` tree, plain DLL zip -> `BepInEx/plugins`) and two mod types (`farmtogether2-root`, `farmtogether2-plugins`). The planning logic is pure (`installers.js`) with a node test.
**Why:** the Moonlight Peaks extension is the official Nexus build (mod 2027, v1.0.3), a GDL-generated webpack bundle whose source is not ours; it declares no BepInEx dependency and offers no IL2CPP/BepInEx 6 setting, just a `BepInEx/` rule and a root rule. Re-deriving a small readable extension beats patching a minified bundle, and adds the plain-DLL rule it lacks.
**Rejected:** patching the minified MP bundle; adopting GDL (external generator repo).

## 2026-11-06 - Toolchain: BepInEx 6 bleeding edge, Unity IL2CPP win-x64 (be.793)

**Decision:** The game is IL2CPP (GameAssembly.dll + il2cpp_data, Unity 2022.3.62), so the loader is
BepInEx 6 bleeding edge `Unity.IL2CPP-win-x64`, build 793 (`6.0.0-be.793+dbc82f0`) installed on build-host by
`tools/build-host/install-bepinex.ps1`. Mods target net6.0 and reference `BepInEx\interop` + `BepInEx\core`.
**One pin, two consumers:** the `loader` object of `scripts/setup/ft2-pack.json` (version, file, url, sha256) is the
only loader spec. `build-ft2-pack.ps1` packs it; the build-host installer receives it as `<RemoteRoot>\bepinex-loader.json`
(copied by `install-bepinex.ps1` and `deploy.ps1`), downloads that exact zip and verifies the SHA-256. The old
"newest build on builds.bepinex.dev" scrape and `-Build` are removed; upgrading = edit the manifest, redeploy.
**Why:** it is the only BepInEx 6 flavour that works on IL2CPP; no stable 6.x release exists, so
bleeding edge is the supported route. **Rejected:** BepInEx 5 / Mono builds (no Managed assemblies).

## 2026-11-06 - build-host rig: one config, one session parser, honest folder split

**Decision:** `tools/build-host/rig.config.psd1` is the single rig contract (host, accounts, game path, the five
task names); build-host scripts load it via `rig.ps1`, and `deploy.ps1` ships it beside the build-host scripts.
Everything that runs on build-host lives in `tools/build-host/remote/` (deployed flat to `G:/farm-together-2-ci`, so task
action paths are unchanged); `remote/sessions.ps1` is the only `query session` parser.
**Why:** literals and two diverging session regexes were repeated across eight scripts.
**Rejected:** a nested `remote/` layout on build-host (would re-point every task action for no gain).

## 2026-11-06 - Reshape to the Moonlight Peaks two-layer workspace

**Decision:** Repo renamed `farm-together-2-mods` -> `Farm Together 2` (history kept). Root holds
numbered guides, the doc set and `tools/`; each mod will be its own nested repo under gitignored
`mods/`. The build-host rig moved `scripts/build-host` -> `tools/build-host`, `scripts/lib` -> `tools/lib`;
`connect/build-host.rdp` -> `tools/build-host/build-host.rdp`. Shared mod files copied from Moonlight Peaks and adapted.
**Why:** the owner's established pattern; one place for cross-mod knowledge and tooling.
**Rejected:** a single mono-repo of mods (breaks per-mod release/Nexus flow). Proposed remote:
private `dirtyredz/Farm-Together-2-Agentic-Modding` (not created yet).

## 2026-11-06 - build-host scheduled tasks registered directly, pending Command Deck

**Decision:** The five `FT2 *` tasks use `Register-ScheduledTask` on build-host, an exception to "schedules
go through Command Deck". **Why:** Command Deck cannot manage build-host's Task Scheduler yet
(dk-e751d169). Migrate when it can; see the work item and CLAUDE.md.

## 2026-11-06 - Tests launch the game .exe, not Steam

**Decision:** `run-test.ps1` starts the .exe directly. **Why:** the Steam Library launch does not
load BepInEx.

## 2026-11-10 - Extension-owned declarative archive routing

**Decision:** Package the routing policy with the extension and consume it directly from the
selected ZIP. Keep small bounded JS and PowerShell interpreters, guarded by child-owned shared
expected fixtures plus actual cross-language parity tests. No generated root policy copy.
**Why:** Pack collision backups must predict the exact extension being deployed, including an
explicit `-ExtensionZip`; target PCs cannot be assumed to have Node or the checkout.
**Tradeoff:** Two interpreters remain, but marker names, priorities and deployment roots live in
one data file. Unsupported local archives fail before mutation instead of predicting Vortex's
default-installer fallback. An old extension ZIP requires rebuilding.
