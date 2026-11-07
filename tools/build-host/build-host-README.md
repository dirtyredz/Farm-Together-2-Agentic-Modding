# G:\farm-together-2-ci (build-host)

Farm Together 2 unattended-test support. Deployed by `scripts\build-host\deploy.ps1` from the
Farm Together 2 workspace repo on build-host (do not edit here; redeploy).

build-host has one console. `cd-ci` (GitHub runner CI account, protected, Autologon) owns it by default.
`maintainer` takes it only for RDP or a test run; the console is always handed back to `cd-ci`.

- `console-switch.ps1`  - tscon helper, run only by the SYSTEM tasks below. Log: `logs\console-switch.log`
  (a line with FAILED means the hand-back did not leave cd-ci Active on the console).
- `ft2-test-remote.ps1` - one test run (called by run-test.ps1). Output: `runs\<RunId>\`.
- `ft2-game-session.ps1` - runs inside maintainer's session: launches the game .exe (not via the Steam
  library, so BepInEx loads) at BelowNormal, screenshot, copies BepInEx\LogOutput.log, closes it.
- `rdp-watcher.ps1`     - boot-time SYSTEM loop (task `FT2 RDP Watcher`): disconnects cd-ci the instant an RDP connection arrives (Win10 otherwise holds the login for 30 s behind a console-user prompt and refuses it). Log: `logsdp-watcher.log`.
- `install-tasks.ps1`   - registers SYSTEM tasks `FT2 Console Handback` (fires when maintainer's session
  disconnects, event 24), `FT2 Console To maintainer`, `FT2 Console To CdCi`.

Game: expected at `G:\SteamLibrary\steamapps\common\Farm Together 2`. maintainer needs a signed-in,
unlocked session (sign in once over RDP, then close the window; do not sign out).
Never touched: cd-ci account/Autologon/tasks, the runner, Plex, E:\, G:\Work, C:\ProgramData\CommandDeckCI\.
