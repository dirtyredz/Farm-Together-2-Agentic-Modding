# Farm Together 2 Modding Notes

Working notes, shared tooling and the mod index for modding Farm Together 2 (Steam app 2418520,
Unity, BepInEx 6), plus the build-host test rig that runs the game unattended. Two layers of git: this root
repo, and one standalone repo per mod under `mods/` (gitignored here).

**Snapshot date:** 2026-11-07. One mod, ClickToChoose 1.0.0, ready to publish.

## Contents

| File | What's in it |
|---|---|
| [01-mod-landscape.md](01-mod-landscape.md) | The FT2 mod scene: no official support, no Vortex extension, what exists on Nexus |
| [02-installing-mods.md](02-installing-mods.md) | Manual BepInEx 6 install; launch from the .exe |
| [06-resources.md](06-resources.md) | Catalogue of every FT2 mod (Nexus, GitHub), gaps, and how to publish a Vortex extension |
| [07-our-setup.md](07-our-setup.md) | **Start here** - the build-host test rig, RDP, `run-test.ps1` |
| [09-exploring-the-assembly.md](09-exploring-the-assembly.md) | Finding what to patch in the IL2CPP game: interop signatures + Cpp2IL ISIL; FT2 UI findings |

**Vortex extension (not a C# mod):** [FarmTogether2Vortex](https://github.com/dirtyredz/FarmTogether2Vortex) (public repo), checked out at `mods/FarmTogether2Vortex/`. Not yet published on Nexus.

```
git clone https://github.com/dirtyredz/FarmTogether2Vortex.git mods/FarmTogether2Vortex
powershell -NoProfile -ExecutionPolicy Bypass -File mods\FarmTogether2Vortex\pack.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tools\build-host\deploy-vortex-extension.ps1
```

Guides 03-05, 08 and 10+ are not written yet (numbering mirrors the Moonlight Peaks workspace; add them as
the content becomes real). Orientation: [STRUCTURE.md](STRUCTURE.md), [docs/](docs/), `dk list`.

## Mod index

| Mod | Version | What it does | Repo |
|---|---|---|---|
| ClickToChoose | 1.0.0 (ready to publish on Nexus) | Customization options apply on click only, not on hover | [dirtyredz/Click-To-Choose](https://github.com/dirtyredz/Click-To-Choose) (`mods/ClickToChoose`) |

First idea: a sell-price multiplier (see `dk list`).

## Connect to build-host (owner)

Double-click `tools/build-host/build-host.rdp` (also on the desktop as "build-host (maintainer).rdp"), or in the Windows App add
a PC `localhost`, user `build-host\maintainer`. The password is saved in Windows Credential Manager
(`TERMSRV/localhost`) and in `%USERPROFILE%\.build-host-maintainer-rdp.xml` (DPAPI, this user/PC only).
Closing the RDP window gives the console back to `cd-ci` within seconds; do not sign out of maintainer.

## Tools (`tools/`, run from any directory; build-host scripts log to `.tmp/` and end OK/FAILED)

- `build-host/setup-rdp.ps1`  enable RDP, set maintainer's password, save it here. `-DryRun`, `-RotatePassword`.
- `build-host/deploy.ps1`     copy build-host-side scripts to `G:\farm-together-2-ci\` and register the SYSTEM tasks.
- `build-host/run-test.ps1`   one unattended game run; results in `.tmp/test-runs/<RunId>/`. `-DryRun` = checks only.
- `build-host/deploy-pack.ps1`  copy `dist/ft2-pack` (from `scripts/setup/build-ft2-pack.ps1`) to build-host, SHA-256 verified. Required before the next.
- `build-host/run-vortex-install.ps1`  install the deployed pack through Vortex on build-host (no game launch); results in `.tmp/vortex-installs/<RunId>/`. `-DryRun` = checks only.
- `get-game-reference.ps1`  copy BepInEx interop+core DLLs from build-host to `.tmp/game-ref` so mods build on build-host (`-p:FarmTogether2GamePath=...`).
- `sync-mod-files.ps1`, `status-mods.ps1`, `pack.template.ps1`, `Directory.Build.props`: cross-mod tooling.
