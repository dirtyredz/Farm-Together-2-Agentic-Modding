# G:\farm-together-2-ci (build-host)

Farm Together 2 unattended-test support. Deployed (flattened) by `tools\build-host\deploy.ps1` from the
Farm Together 2 workspace repo on build-host; sources are `tools\build-host\remote\` + `tools\build-host\rig.config.psd1`
(do not edit here; redeploy).

build-host has one console. `cd-ci` (GitHub runner CI account, protected, Autologon) owns it by default.
`maintainer` takes it only for RDP or a test run; the console is always handed back to `cd-ci`.

- `rig.config.psd1`     - the rig contract (host, accounts, game path, the five task names). Every script reads it.
- `sessions.ps1`        - the one `query session` parser (`Get-AnuSessions`), dot-sourced by the scripts below.
- `console-switch.ps1`  - tscon helper, run only by the SYSTEM tasks below. Log: `logs\console-switch.log`
  (a line with FAILED means the hand-back did not leave cd-ci Active on the console).
- `console-session.ps1` - the shared console mechanism for every FT2 operation: CI-idle wait, maintainer
  session checks, the transient `FT2 Game Session` task (the one FT2 operation task, used by both
  operations), wait for `done.flag`, then ALWAYS hand the console back to cd-ci and verify.
- `ft2-test-remote.ps1` - the game operation (called by run-test.ps1). Output: `runs\<RunId>\`.
- `ft2-vortex-remote.ps1` - the Vortex install operation (called by run-vortex-install.ps1). Output: `runs\<RunId>\`.
- `ft2-vortex-session.ps1` - runs inside maintainer's session: runs the pack installer from `pack\`
  (deployed by `deploy-pack.ps1`) with `-InstallTimeoutSeconds`; never launches the game.
- Completion files in `runs\<RunId>\`: `run.log` (orchestration), `session.log` (maintainer's session),
  and `done.flag`, written last, exactly `ok` or `error`. Both session scripts have a checks-only `-DryRun`.
- `ft2-game-session.ps1` - runs inside maintainer's session: launches the game .exe (not via the Steam
  library, so BepInEx loads) at BelowNormal, screenshot, copies BepInEx\LogOutput.log, closes it.
- `rdp-watcher.ps1`     - boot-time SYSTEM loop: disconnects cd-ci the instant an RDP connection arrives
  (Win10 otherwise holds the login for 30 s behind a console-user prompt and refuses it). Log: `logs\rdp-watcher.log`.
- `install-tasks.ps1`   - registers the five SYSTEM tasks: `FT2 Console Handback` (maintainer's session
  disconnects, event 24), `FT2 Console To maintainer`, `FT2 Console To CdCi`, `FT2 Console Prep RDP`
  (RDP connection event 261 -> disconnect cd-ci) and `FT2 RDP Watcher` (runs `rdp-watcher.ps1` at boot).
- `setup-rdp-remote.ps1` - sent (with the config) by `setup-rdp.ps1`, not by deploy.

Game: expected at `G:\SteamLibrary\steamapps\common\Farm Together 2`. maintainer needs a signed-in,
unlocked session (sign in once over RDP, then close the window; do not sign out).
Never touched: cd-ci account/Autologon/tasks, the runner, Plex, E:\, G:\Work, C:\ProgramData\CommandDeckCI\.

## Extension replacement

`deploy-vortex-extension-remote.ps1 -ArchivePath <zip> -ExpectedSha256 <hash> [-PluginName farmtogether2] [-DryRun]`
checks the archive hash and plugin target before replacing only that plugin. It emits
`DEPLOYED <relative-name> <sha256>` records. Exit 2 means extraction/invalid target, 3 hash mismatch,
4 missing plugins directory. The parent `tools/build-host/deploy-vortex-extension.ps1` owns logging,
packaging, transport and per-file verification; its dry-run uses a read-only probe without SCP.
