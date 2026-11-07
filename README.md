# farm-together-2-mods

Mods for Farm Together 2 (Steam app 2418520, Unity, BepInEx 6) plus the build-host test rig that runs the
game unattended. Game and tests run on build-host (LAN PC, `ssh build-host`), time-sharing its single console with
the CI account `cd-ci`.

## Connect to build-host (owner)
Double-click `connect/build-host.rdp` (also on the desktop as "build-host (maintainer).rdp"), or in the Windows App add a
PC `localhost`, user `build-host\maintainer`. The password is saved in Windows Credential Manager
(`TERMSRV/localhost`) and in `%USERPROFILE%\.build-host-maintainer-rdp.xml` (DPAPI, this user/PC only).
Closing the RDP window gives the console back to `cd-ci` within seconds; do not sign out of maintainer.

## Scripts (`scripts/build-host/`, run from any directory; each logs to `.tmp/` and ends OK/FAILED)
- `setup-rdp.ps1`   enable RDP, set maintainer's password, save it here. `-DryRun`, `-RotatePassword`.
- `deploy.ps1`      copy build-host-side scripts to `G:\farm-together-2-ci\` and register the SYSTEM tasks.
- `run-test.ps1`    one unattended game run; results in `.tmp/test-runs/<timestamp>/`. `-DryRun` = checks only.

How it works and gotchas: `CLAUDE.md`, `scripts/build-host/build-host-README.md`.
