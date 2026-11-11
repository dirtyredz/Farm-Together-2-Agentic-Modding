# FEATURES

Capability inventory. Status: done / partial / planned.

## Workspace

| Capability | Status | Where |
|---|---|---|
| build-host RDP access for the owner (maintainer, shared console with cd-ci) | done | `tools/build-host/setup-rdp.ps1`, `tools/build-host/build-host.rdp` |
| Unattended FT2 game test on build-host (screenshot + BepInEx log) | implemented; real runs on build-host before the 2026-11-10 refactor, the refactored operation (2026-11-10) is only offline-tested (Pester) and not yet deployed or live-run | `tools/build-host/run-test.ps1` |
| Unattended Vortex pack install on build-host (never launches the game) | implemented; since the 2026-11-10 refactor only offline-tested (Pester), not yet deployed or live-run (the earlier local-zip install was verified on build-host 2026-11-07 via the old run-test `-SessionScript` path); needs build-ft2-pack + deploy-pack first | `tools/build-host/run-vortex-install.ps1`, `tools/build-host/deploy-pack.ps1` |
| Cross-mod shared files + drift check + status dashboard | adapted from Moonlight Peaks, unverified | `tools/*.ps1` |
| Mod index | empty | `README.md` |
| One-step PC setup through Vortex (extension + BepInEx + mods via `--install-archive`/`nxm://`) | local-zip path verified on build-host 2026-11-07; nxm path unverified | `scripts/setup/` |
| Vortex extension for FT2 | built, verified on build-host; packaged 0.1.0; Nexus publish pending | `mods/FarmTogether2Vortex` |

## Mods

None yet. First idea: sell-price multiplier (`dk list`).

## Pack installer refactoring (2026-11-10)

Portable helpers now separate inputs, discovery, routing, collision backups, Vortex control and
monitoring, extension replacement, and logging. The extension's packaged routing contract drives
collision planning. build-host replacement is a checked-in script with shared literal argument handling.
Offline verification: JS/PowerShell fixture parity, collision and portable subprocess tests, build-host
replacement and stub transport tests, and the extension's package byte/load tests. Live Vortex,
game and Nexus/Premium behavior was not revalidated by this change.
