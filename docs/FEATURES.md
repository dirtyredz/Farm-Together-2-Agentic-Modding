# FEATURES

Capability inventory refreshed against repository sources on 2026-11-10. Historical live evidence
is dated below; inclusion in a manifest does not establish installation or in-game verification.

## Workspace

| Capability | Status / evidence | Where |
|---|---|---|
| build-host RDP access (maintainer, console shared with cd-ci) | Implemented; existing owner workflow | `tools/build-host/setup-rdp.ps1`, `tools/build-host/build-host.rdp`, `07-our-setup.md` |
| Unattended FT2 game test (screenshot + BepInEx log) | Game/loader ran on build-host before the 2026-11-10 refactor. Refactored operation has recorded offline Pester coverage; deployment and live run remain unverified | `tools/build-host/run-test.ps1` |
| Unattended Vortex pack install (no game launch) | Implemented; refactored operation only offline-tested, not yet deployed/live-run. Earlier local-zip path verified on build-host 2026-11-07 | `tools/build-host/run-vortex-install.ps1`; build pack, then `tools/build-host/deploy-pack.ps1` first |
| Shared mod build/pack files, drift check, status | Implemented. ClickToChoose build/package success recorded in dk-27ab4495; this does not verify every cross-mod tool | `tools/Directory.Build.props`, `tools/pack.template.ps1`, `tools/sync-mod-files.ps1`, `tools/status-mods.ps1` |
| Local game references | Script copies build-host interop/core DLLs for local builds | `tools/get-game-reference.ps1` -> `.tmp/game-ref` |
| Mod index | README lists ClickToChoose 1.0.0 and the separate Vortex extension; manifest additionally includes Fieldwork and ModsMenu | `README.md`, `scripts/setup/ft2-pack.json` |
| Portable PC setup through Vortex | Earlier local-zip install verified on build-host 2026-11-07; current helper refactor and current complete pack not live-revalidated. Unattended Nexus/Premium path unverified; free-account prompt observed | `scripts/setup/`; details in `docs/GOTCHAS.md` |
| FT2 Vortex extension | Publication of 0.1.0 recorded on 2026-11-07 at Nexus site mod 2561 in dk-d5ee05e5. That item's body still leaves clean Vortex discovery unconfirmed despite its done status; current release version not asserted here | `mods/FarmTogether2Vortex` (separate repo), `tools/build-host/deploy-vortex-extension.ps1` |

## Mods and pack contents

ClickToChoose prevents customization tiles applying on hover: click applies, and rotating the
character preserves the selection. dk-27ab4495 records a successful build/load and the owner's
in-game verification on 2026-11-07. README lists version 1.0.0 as ready to publish; this refresh
does not establish its current Nexus publication status.

The source of truth for the portable pack is `scripts/setup/ft2-pack.json`:

| Input | Manifest version | Delivery / pin |
|---|---|---|
| FarmTogether2Vortex | Selected child archive; no manifest version pin | `extension/`; routing contract included in the ZIP |
| BepInEx 6 IL2CPP win-x64 | 6.0.0-be.793 (+dbc82f0 in filename) | `loader/`; SHA-256 pinned, shared with the build-host loader installer |
| ClickToChoose | 1.0.0 | Local ZIP, SHA-256 pinned |
| Fieldwork | 1.0.0 | Local ZIP, SHA-256 pinned; manifest inclusion only, no live verification claimed here |
| ModsMenu | 1.0.0 | Local ZIP, SHA-256 pinned; manifest inclusion only, no live verification claimed here |
| Custom Sign Limit Extension | 1 | Nexus mod 19 / file 37 |
| Farmhand Speed Controller | 1.0.0 | Nexus mod 17 / file 33 |
| PlayerMovementSpeedController | 1.1.1 | Nexus mod 13 / file 32 |
| TractorSpeedController | 1.5.0 | Nexus mod 12 / file 31 |
| Increase Max FarmHands Mod | 2 | Nexus mod 7 / file 21 |

Nexus entries are manifest selections checked on 2026-11-07, not claims of current remote
availability or successful installation. `-SkipNexus` installs only the bundled loader/local ZIPs.

## Pack installer refactoring (2026-11-10)

Eight portable helpers separate inputs, discovery, routing, collision backups, Vortex control and
monitoring, extension replacement, and logging. The selected extension ZIP's routing contract drives
collision planning. build-host replacement uses a checked-in remote script and shared literal serialization.

Recorded offline coverage includes routing fixture parity, collision/portable subprocess tests and
build-host replacement/transport tests. Tests live in `scripts/setup/tests/` and `tools/build-host/tests/`;
extension package tests belong to its child repo. This documentation refresh runs only the path
inventory and Docket gates; it does not revalidate live Vortex, game or Nexus/Premium behavior.
