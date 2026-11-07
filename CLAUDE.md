# farm-together-2-mods

Farm Together 2 (Steam 2418520, Unity, BepInEx 6) mods + the build-host test rig. Repo is local only (no remote yet).

## build-host rules (global CLAUDE.md "Machines" applies)
- Protected, never touch: `cd-ci` (account, Autologon, tasks, runner), Plex, `E:\`, `G:\Work`, `C:\ProgramData\CommandDeckCI\`.
- Console time-share: `cd-ci` owns the console by default (signed in, locked). `maintainer` takes it for owner RDP or a test run; it MUST go back to `cd-ci`. Only `tscon`/`tsdiscon` its session.
- Run tests with `scripts/build-host/run-test.ps1` (never by hand). It waits for CI idle (no `Runner.Worker`), takes the console, launches the game .exe (not via Steam library, so BepInEx loads) at BelowNormal, grabs screenshot + `BepInEx\LogOutput.log`, closes the game, hands back and verifies. Non-zero exit = see script help (6 = hand-back failed; read `G:\farm-together-2-ci\logs\console-switch.log`).
- Game expected at `G:\SteamLibrary\steamapps\common\Farm Together 2`.

## Gotchas
- Win10 Pro single session: an RDP login while another user is Active on the console is held behind a console-user prompt for ~30 s and then refused. The `FT2 RDP Watcher` SYSTEM task (rdp-watcher.ps1) disconnects cd-ci the instant a connection arrives; `FT2 Console Handback` (event 24, maintainer disconnect) returns it. cd-ci is only ever disconnected, never logged off.
- Windows locks a disconnected RDP session; maintainer's HKCU `DisableLockWorkstation=1` (set by setup-rdp) stops that for maintainer only. Never set it machine-wide (cd-ci relies on its lock task).
- Unattended runs need an existing maintainer session (sign in once over RDP, close the window). After an build-host reboot the session is gone: RDP in once.
- ssh command lines cap at ~8 KB: send scripts with scp, not `-EncodedCommand`.
- build-host scheduled tasks are registered directly with Register-ScheduledTask on build-host (they are remote infrastructure, not Command Deck schedules).

## Scheduled-task exception (2026-11-06)

The five `FT2 *` tasks on build-host (Console Handback, Console To maintainer, Console To CdCi, RDP Watcher,
Console Prep RDP) were registered directly with `Register-ScheduledTask`, not through Command
Deck's schedule tool, because Command Deck cannot manage Task Scheduler on build-host yet (its discovery
reports `build-host` as `SCHEDULE_UNAVAILABLE`). Owner wants them moved into Command Deck once it can;
until then, change them only via `scripts/build-host/` and keep this note current. Tracked in
command-deck as dk-e751d169 (build-host never provisioned; boot/session triggers + SYSTEM principal
not yet expressible). When it lands, migrate via Command Deck adoption (export by exact task path).
