# DECISIONS

Choices worth not re-litigating, newest first.

## 2026-11-06 - Toolchain: BepInEx 6 bleeding edge, Unity IL2CPP win-x64 (be.793)

**Decision:** The game is IL2CPP (GameAssembly.dll + il2cpp_data, Unity 2022.3.62), so the loader is
BepInEx 6 bleeding edge `Unity.IL2CPP-win-x64`, build 793 (`6.0.0-be.793+dbc82f0`) installed on build-host by
`tools/build-host/install-bepinex.ps1`. Mods target net6.0 and reference `BepInEx\interop` + `BepInEx\core`.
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
