# FEATURES

Capability inventory. Status: done / partial / planned.

## Workspace

| Capability | Status | Where |
|---|---|---|
| build-host RDP access for the owner (maintainer, shared console with cd-ci) | done | `tools/build-host/setup-rdp.ps1`, `tools/build-host/build-host.rdp` |
| Unattended FT2 test run (screenshot + BepInEx log) | done, untested against the real game (not installed on build-host yet) | `tools/build-host/run-test.ps1` |
| Cross-mod shared files + drift check + status dashboard | adapted from Moonlight Peaks, unverified | `tools/*.ps1` |
| Mod index | empty | `README.md` |
| One-step PC setup through Vortex (extension + BepInEx + mods via `--install-archive`/`nxm://`) | local-zip path verified on build-host 2026-11-07; nxm path unverified | `scripts/setup/` |
| Vortex extension for FT2 | built, verified on build-host; packaged 0.1.0; Nexus publish pending | `mods/FarmTogether2Vortex` |

## Mods

None yet. First idea: sell-price multiplier (`dk list`).
