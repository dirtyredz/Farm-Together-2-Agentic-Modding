# Installing Mods (and Step 1 of Dev Setup)

Even if the goal is writing mods, you need BepInEx installed the way a player does. There is no
Vortex extension for FT2, so this is manual.

## 1. Install BepInEx 6

1. Find the game folder: Steam -> Farm Together 2 -> Manage -> Browse local files. On build-host this is
   `G:\SteamLibrary\steamapps\common\Farm Together 2`.
2. Download BepInEx 6 **bleeding edge, Unity IL2CPP, win-x64** from builds.bepinex.dev (the game is IL2CPP,
   verified 2026-11-06: `GameAssembly.dll` + `il2cpp_data`, no `Managed`). Installed on build-host: build 793
   (`6.0.0-be.793+dbc82f0`). On build-host,
   `tools/build-host/install-bepinex.ps1` does the download and extract.
3. Extract the zip into the game folder so `BepInEx\` and the loader files sit beside the .exe.

## 2. Launch from the .exe

**Start the game by running its .exe directly, not from the Steam Library.** Launching through the
Library skips the loader and BepInEx does not load. (`tools/build-host/run-test.ps1` does the same.) Make a
shortcut to the .exe if needed.

## 3. Check it worked

After one launch, `BepInEx\LogOutput.log` exists and lists loaded plugins. First IL2CPP run takes
longer while interop assemblies are generated.

## 4. Install a mod

Extract the mod zip over the game folder so the DLL lands in `BepInEx\plugins\<ModName>\`.
Our own dev builds deploy to `BepInEx\plugins\FarmTogether2Mods\<ModName>\` (see
`tools/Directory.Build.props`).
