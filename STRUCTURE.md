# STRUCTURE - Farm Together 2 workspace

<!-- Last full review: never -->

Where things live in the **root repo** and how the workspace is shaped. The root is a
notes/knowledge base + cross-mod tooling + the build-host test rig; the mods are separate nested git repos
under `mods/` that it does not track. Pairs with [README.md](README.md) and the [docs/](docs/) set.

## Overview

Two layers of git:

- **Root repo** (this one): numbered guides (`01`, `02`, `07`, `09` so far), the doc set, `README` (mod
  index), `LICENSE`, and `tools/`. Renamed from `farm-together-2-mods` on 2026-11-06.
- **Nested mod repos** under `mods/<Name>/`: `ClickToChoose` (C# mod, local only, no remote) and
  `FarmTogether2Vortex` (the Vortex extension, JS, public repo `dirtyredz/FarmTogether2Vortex`;
  `tools/status-mods.ps1` and `tools/sync-mod-files.ps1` skip it). Each is standalone with its own
  release process; `git ls-files` here never descends into them.

Untracked siblings: `mods/`, `dist/`, `save-backup-*/` (never publish), `.tmp/` (build-host run logs).

## Layout

- `scripts/setup/` - owner-run setup for another PC: `install-ft2-vortex-pack.ps1` (runs on the target PC), `build-ft2-pack.ps1` (gathers `dist/ft2-pack/`), `ft2-pack.json` (manifest; its `loader` object is the single pinned BepInEx spec shared with the build-host installer; also local mod zips + SHA-256, Nexus mod/file ids), `pack-README.txt`, `Install-FT2-Mods.cmd`
- `tools/` - build-host-side and build-host tooling: the canonical shared mod files (`Directory.Build.props`, `pack.template.ps1`), `sync-mod-files.ps1`, `status-mods.ps1`, and `get-game-reference.ps1` (copies BepInEx interop + core DLLs from build-host to `.tmp/game-ref`, git-ignored, for local mod builds)
- `tools/build-host/` - build-host-side build-host entry points (`run-test` = game-test operation, `run-vortex-install` = Vortex-install operation, `deploy`, `setup-rdp`, `install-bepinex`, `deploy-vortex-extension`, `deploy-pack` = copy `dist/ft2-pack` to `<RemoteRoot>\pack` + SHA-256 verify, the required step before `run-vortex-install`), `rig.config.psd1` (the rig contract), `rig.ps1` (loader; `Export-LoaderSpec` writes the `ft2-pack.json` loader pin that `install-bepinex`/`deploy` ship as `<RemoteRoot>bepinex-loader.json`), `ssh-tools.ps1` (the one Git-for-Windows ssh/scp pair: `Use-AnuOpenSsh`, `Invoke-AnuSsh`, `Invoke-AnuScp`; dot-sourced by `rig.ps1`), `operation-run.ps1` (`Invoke-AnuOperation -GameTest | -VortexInstall`: fixed adapter per operation, literal argument serialization, evidence download, exit precedence), `build-host.rdp`
- `tools/build-host/remote/` - everything that RUNS ON build-host (deployed flat to `G:\farm-together-2-ci\`): console-switch, rdp-watcher, `console-session.ps1` (the shared console time-share: CI wait, maintainer checks, transient operation task, done.flag, verified hand-back), the operation adapters `ft2-test-remote` (game) and `ft2-vortex-remote` (Vortex install), their maintainer-session scripts `ft2-game-session` and `ft2-vortex-session` (pack installer, no game launch), install-tasks, setup-rdp-remote, install-bepinex-remote (reads the pinned `bepinex-loader.json`, verifies SHA-256), `rig-config.ps1`, `sessions.ps1`, build-host-README
- `tools/build-host/tests/` - offline Pester (3.4+) tests for the rig: ssh resolution, operation seam, console mechanism, session dry runs. Not deployed. Run: `Invoke-Pester -Path tools\build-host\tests -EnableExit` (`owner-run.ps1`: logging, OK/FAILED, repo-root discovery)
- `docs/` - the living-doc set (ARCHITECTURE, DECISIONS, FEATURES, ROADMAP, GOTCHAS)
- `docs/items/` - Docket work items (managed via `dk` only)

```
scripts/
  setup/          owner-run pack scripts: build-ft2-pack, install-ft2-vortex-pack, ft2-pack.json, Install-FT2-Mods.cmd
tools/
  get-game-reference.ps1, pack.template.ps1, sync-mod-files.ps1, status-mods.ps1, Directory.Build.props
  build-host/            build-host side: run-test, run-vortex-install, deploy, deploy-pack, deploy-vortex-extension, setup-rdp, install-bepinex,
                  operation-run, ssh-tools, rig.ps1, rig.config.psd1, build-host.rdp
    remote/       build-host side (deployed): sessions, console-session, console-switch, rdp-watcher, ft2-*-remote, ft2-*-session, install-bepinex-remote, rig-config, install-tasks, ...
    tests/        offline Pester tests (not deployed)
  lib/            owner-run.ps1
docs/
  items/          Docket items
```

Rule: `scripts/` = owner-run setup scripts that run on the owner's or another PC; `tools/` = build-host-side and build-host tooling.

The numbered `NN-*.md` guides sit flat at the root on purpose (root is for configuration and docs).

## Components (root repo)

| Component | Responsibility | Key files | Seam |
|---|---|---|---|
| Guides | Mod scene, install, our setup, exploring the IL2CPP assembly | `01`, `02`, `07`, `09` | add `NN-*.md` + a README Contents row |
| Cross-mod tooling | Canonical shared mod files, drift check, status | `tools/pack.template.ps1`, `tools/Directory.Build.props`, `tools/sync-mod-files.ps1`, `tools/status-mods.ps1` | edit canonical, re-run sync |
| build-host test rig | RDP access, console time-share with `cd-ci`, two named operations (game test, Vortex install), shared ssh/scp | `tools/build-host/*.ps1`, `tools/build-host/rig.config.psd1`, `tools/build-host/remote/`, `tools/build-host/tests/` | new operation = a remote adapter + session script on `console-session.ps1` + a parameter set in `operation-run.ps1`; `deploy.ps1` pushes `remote/` + the config |
| Vortex extension | Lists FT2 in Vortex, routes BepInEx/plugin zips to the right folder | nested repo `mods/FarmTogether2Vortex/`; root keeps `tools/build-host/deploy-vortex-extension.ps1` | edit in the child repo, `pack.ps1`, redeploy |
| Repo meta | How to work here | `CLAUDE.md`, `AGENTS.md`, `.gitignore`, `docket.json` | |

## Conventions

- Mod layout, versioning and commit identity: [CLAUDE.md](CLAUDE.md).
- Scripts resolve paths from their own location, log to `.tmp/`, and end with OK/FAILED.

## Structural debt

- `tools/Directory.Build.props` and `tools/pack.template.ps1` are Moonlight Peaks derivatives with
  now pinned to IL2CPP/net6.0 (2026-11-06); unverified until a first mod builds against
  `BepInEx\interop`.

_Living doc - refresh with /project-docs when it drifts._

## Pack installer layout

`scripts/setup/installer/` contains eight portable helpers: run-log, pack-input, discovery,
archive-routing, destination-plan, vortex-process, vortex-monitor and extension-deploy. They define
functions only; the entry script owns workflow, install loops and status codes. The builder copies
this explicit list to the folder and ZIP. Offline Pester 3.4 tests live in `scripts/setup/tests/`.
`tools/build-host/remote/deploy-vortex-extension-remote.ps1` owns build-host replacement; its parent packages,
copies and verifies. The shared argument serializer lives in `tools/build-host/ssh-tools.ps1`.
