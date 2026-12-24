# STRUCTURE - Farm Together 2 workspace

<!-- Last layout refresh: 2026-11-10 -->

The root repo holds guides, living docs, cross-mod tooling and the build-host test rig. Mod and
extension sources live in separate, gitignored repositories under `mods/`.

## Overview

- **Root repo:** guides `01`, `02`, `06`, `07`, `09`, this doc set, setup scripts and tools.
  Renamed from `farm-together-2-mods` on 2026-11-06.
- **Nested repos:** README indexes `ClickToChoose` at `dirtyredz/Click-To-Choose` and the
  `FarmTogether2Vortex` extension at `dirtyredz/FarmTogether2Vortex`. The pack manifest also
  names `Fieldwork` and `ModsMenu`. These are inputs, not files tracked by the root repo.
  `status-mods.ps1` and `sync-mod-files.ps1` skip the extension.
- **Ignored local data:** `mods/`, `dist/`, `save-backup-*/`, `.tmp/` and `.docket/`.
  A linked worktree need not contain the nested checkouts. Never publish save backups.

## Layout

Each bullet owns the immediate files in that directory; the tree below lists every file returned
by `git ls-files --cached --others --exclude-standard` at this refresh (ignored data is excluded).

- `./` - numbered guides (including `06-resources.md`), README mod index, STRUCTURE, agent instructions, license, editor/git configuration and `docket.json`.
- `docs/` - living architecture, decisions, features, gotchas and roadmap.
- `docs/items/` - Docket work items; change through `dk` only.
- `docs/plans/` - implementation plans; currently `vortex-extension-repo.md`.
- `scripts/setup/` - portable-pack builder, target-PC installer, manifest, README template and CMD launcher. `ft2-pack.json` owns the loader pin, local archive hashes and Nexus mod/file IDs.
- `scripts/setup/installer/` - eight portable function-only helpers: run-log, pack-input, discovery, archive-routing, destination-plan, vortex-process, vortex-monitor and extension-deploy. The entry script owns workflow and exit codes; the builder copies the explicit helper list.
- `scripts/setup/tests/` - offline Pester routing/parity, destination-plan and portable-runtime tests; parity requires Node and the child extension fixtures (see GOTCHAS).
- `tools/` - canonical `Directory.Build.props` and `pack.template.ps1`, `sync-mod-files.ps1`, `status-mods.ps1`, and `get-game-reference.ps1` (copies build-host interop/core DLLs into ignored `.tmp/game-ref`).
- `tools/lib/` - `owner-run.ps1`: repository discovery, logging and OK/FAILED completion for owner commands.
- `tools/build-host/` - build-host entry points: run-test, run-vortex-install, deploy, deploy-pack, deploy-vortex-extension, setup-rdp and install-bepinex. `rig.config.psd1` is the rig contract; `rig.ps1` loads it and exports the manifest loader pin. `ssh-tools.ps1` owns the Git-for-Windows ssh/scp pair and literal serializer; `operation-run.ps1` dispatches the two typed console operations and retrieves evidence. `build-host.rdp` is the owner connection file.
- `tools/build-host/remote/` - build-host-side files: `build-host-README.md`, `console-session.ps1`, `console-switch.ps1`, `deploy-pack-remote.ps1`, `deploy-vortex-extension-remote.ps1`, `ft2-game-session.ps1`, `ft2-test-remote.ps1`, `ft2-vortex-remote.ps1`, `ft2-vortex-session.ps1`, `install-bepinex-remote.ps1`, `install-tasks.ps1`, `rdp-watcher.ps1`, `rig-config.ps1`, `sessions.ps1`, `setup-rdp-remote.ps1`. Deploy is flat under the configured RemoteRoot; setup-rdp sends its own remote script.
- `tools/build-host/tests/` - offline Pester ssh resolution, operation dispatch/adapters, console session, pack-deployment and extension-deployment tests. Never deployed.

The remote adapters pass plain session script/typed-argument data to `console-session.ps1`, which
owns task-action construction and serialization. The extension deployment command builder stays
inside `deploy-vortex-extension.ps1`, beside its sole caller, rather than in the shared ssh transport.

<!-- layout-tree begin -->
```text
.editorconfig
.gitignore
01-mod-landscape.md
02-installing-mods.md
06-resources.md
07-our-setup.md
09-exploring-the-assembly.md
AGENTS.md
CLAUDE.md
docket.json
docs/
  ARCHITECTURE.md
  DECISIONS.md
  FEATURES.md
  GOTCHAS.md
  items/
    dk-27ab4495.md
    dk-336deaa0.md
    dk-4be2b1ac.md
    dk-4bfcd603.md
    dk-5d95c975.md
    dk-60e206be.md
    dk-7f09c61e.md
    dk-99c87670.md
    dk-a7f296e0.md
    dk-a8172029.md
    dk-abacc910.md
    dk-c495754a.md
    dk-c9d5568d.md
    dk-cc4a0f0b.md
    dk-d5ee05e5.md
    dk-d6d5c995.md
    dk-d902756f.md
    dk-e1dcb3b3.md
    dk-e4dcf08b.md
    dk-f33f9a5d.md
    dk-f3a27f0c.md
    dk-fc75a9ed.md
    dk-fde17683.md
  plans/
    vortex-extension-repo.md
  ROADMAP.md
LICENSE
README.md
scripts/
  setup/
    build-ft2-pack.ps1
    ft2-pack.json
    installer/
      archive-routing.ps1
      destination-plan.ps1
      discovery.ps1
      extension-deploy.ps1
      pack-input.ps1
      run-log.ps1
      vortex-monitor.ps1
      vortex-process.ps1
    Install-FT2-Mods.cmd
    install-ft2-vortex-pack.ps1
    pack-README.txt
    tests/
      archive-routing.Tests.ps1
      destination-plan.Tests.ps1
      pack-runtime.Tests.ps1
STRUCTURE.md
tools/
  build-host/
    build-host.rdp
    deploy.ps1
    deploy-pack.ps1
    deploy-vortex-extension.ps1
    install-bepinex.ps1
    operation-run.ps1
    remote/
      build-host-README.md
      console-session.ps1
      console-switch.ps1
      deploy-pack-remote.ps1
      deploy-vortex-extension-remote.ps1
      ft2-game-session.ps1
      ft2-test-remote.ps1
      ft2-vortex-remote.ps1
      ft2-vortex-session.ps1
      install-bepinex-remote.ps1
      install-tasks.ps1
      rdp-watcher.ps1
      rig-config.ps1
      sessions.ps1
      setup-rdp-remote.ps1
    rig.config.psd1
    rig.ps1
    run-test.ps1
    run-vortex-install.ps1
    setup-rdp.ps1
    ssh-tools.ps1
    tests/
      console-session.Tests.ps1
      deploy-pack.Tests.ps1
      deploy-vortex-extension.Tests.ps1
      operation-adapters.Tests.ps1
      operation-run.Tests.ps1
      ssh-tools.Tests.ps1
  Directory.Build.props
  get-game-reference.ps1
  lib/
    owner-run.ps1
  pack.template.ps1
  status-mods.ps1
  sync-mod-files.ps1
```
<!-- layout-tree end -->

`scripts/` contains portable owner setup; `tools/` contains workspace and build-host tooling.
Numbered guides intentionally remain at the root.

## Components and seams

| Component | Responsibility | Change seam |
|---|---|---|
| Guides | Mod scene, install, resources, our setup, IL2CPP exploration (`01`, `02`, `06`, `07`, `09`) | Add a numbered guide and a README Contents row |
| Cross-mod tooling | Shared build/pack files, drift check, status and game references | Edit canonical files in `tools/`, then sync |
| Portable pack | Build from the manifest and install via Vortex | `scripts/setup/installer/`; routing comes from the selected extension ZIP |
| build-host rig | RDP and two console operations over shared transport/session handling | Remote adapter + maintainer-session script, typed dispatch in `operation-run.ps1`; deploy remote changes |
| Vortex extension | Game registration and archive routing | Separate `mods/FarmTogether2Vortex` repo and release process |
| Work tracking | Authoritative task facts and discussion | `dk`; plans remain ordinary Markdown |

## Conventions and verification

Mod layout, versioning and commit identity: [CLAUDE.md](CLAUDE.md).
Owner commands resolve repository paths, log to `.tmp/`, and end with OK/FAILED.
Portable installer logging works without a repository.

Offline code gates are `Invoke-Pester -Path tools\build-host\tests -EnableExit` and
`Invoke-Pester -Path scripts\setup\tests -EnableExit`; the latter needs
`FT2_EXTENSION_ROOT` and Node for parity (see [docs/GOTCHAS.md](docs/GOTCHAS.md)).
For this documentation inventory, compare the declared tree and Layout directory coverage against
`git ls-files --cached --others --exclude-standard`, then run `dk check`.
