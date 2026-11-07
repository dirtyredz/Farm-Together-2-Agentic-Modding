# ARCHITECTURE - the modding system

How the system works end to end. For where files live see [../STRUCTURE.md](../STRUCTURE.md).

## System overview

Farm Together 2 is a Unity game (Steam app 2418520). There is **no official mod support**; the loader
is **BepInEx 6**, which must be started by launching the game's .exe directly. Whether the build is
IL2CPP or Mono is **unknown until the game is installed** (TODO): IL2CPP means references come from
`BepInEx\interop` and mods target net6.0; Mono means `Farm Together 2_Data\Managed` and
netstandard2.1. `tools/Directory.Build.props` carries both paths pending the answer.

Planned mod shape mirrors the Moonlight Peaks workspace: a class library with `src/Plugin.cs` plus
`src/game|ui|core`, version single-sourced from the csproj (`GenerateModBuildInfo` target), packed by
a generic `pack.ps1` into `dist/<Mod>-<ver>.zip` laid out as `BepInEx/plugins/<Mod>/<Mod>.dll`.
Shared files are canonical in `tools/` and distributed by `tools/sync-mod-files.ps1`.

## Test rig (build-host)

```
build-host: tools/build-host/run-test.ps1 --ssh--> build-host: G:\farm-together-2-ci\ft2-test-remote.ps1
   wait for CI idle -> take console from cd-ci -> ft2-game-session.ps1 launches the .exe
   -> screenshot + BepInEx\LogOutput.log -> close game -> console-switch.ps1 hands back to cd-ci
```

build-host is Win10 Pro with one console session shared with the CI account `cd-ci`. SYSTEM scheduled tasks
(`FT2 RDP Watcher`, `Console Handback`, `Console To maintainer`, `Console To CdCi`, `Console Prep RDP`)
move the console between `cd-ci` and `maintainer` using only `tscon`/`tsdiscon`; `cd-ci` is never logged off.
The build-host-side sources are `tools/build-host/remote/` (flattened into `G:/farm-together-2-ci` by `deploy.ps1`, with `rig.config.psd1`, the shared rig contract); the tasks run those copies, not this repo.

## External interfaces

- `ssh build-host` (key-based), `scp` for scripts (command lines cap at ~8 KB).
- Steam (game install), Nexus Mods (distribution, no Vortex extension yet).
