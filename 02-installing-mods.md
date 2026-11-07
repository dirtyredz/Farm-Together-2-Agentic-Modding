# Installing Mods (and Step 1 of Dev Setup)

Even if the goal is writing mods, you need BepInEx installed the way a player does. There is no
Vortex extension for FT2, so this is manual.

## 1. Install BepInEx 6

1. Find the game folder: Steam -> Farm Together 2 -> Manage -> Browse local files. On build-host this is
   `G:\SteamLibrary\steamapps\common\Farm Together 2`.
2. Download BepInEx 6 (Windows x64) matching the game's runtime. **Which build to pick depends on
   whether the game is IL2CPP or Mono - not yet verified** (needs the install; check for
   `GameAssembly.dll` + `il2cpp_data` = IL2CPP, or `Farm Together 2_Data\Managed\Assembly-CSharp.dll`
   = Mono). TODO: record the answer here and in `tools/Directory.Build.props`.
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
