# Mod Landscape - Farm Together 2

Snapshot taken **2026-11-06**. Steam app ID **2418520**. Re-check before relying on any of it.

## Support and tooling

- **No official mod support.** There is no mod API, workshop integration or mod loader from the
  developers.
- **No Vortex extension** exists for FT2 (checked 2026-11-06). Mods are installed by hand. Building
  one is tracked in Docket (`dk list`); the Moonlight Peaks extension is the template.
- **Loader: BepInEx 6, IL2CPP.** The game is IL2CPP (Unity 2022.3.62, verified 2026-11-06); mods target net6.0 against `BepInEx/interop`. See `tools/Directory.Build.props`.
- The game **must be launched from its .exe**, not from the Steam Library, or BepInEx does not load.
  See [02-installing-mods.md](02-installing-mods.md).

## What exists on Nexus

A handful of QoL mods (spot-checked, no download numbers recorded yet):

- Fast travel
- Tractor automation
- Animal auto-harvest

Gap analysis comes later; fill this table the way Moonlight Peaks' guide 01 does once there is a
reason to.

## Saves, hosting and cheats

- Farms are **hosted by the owner** of the farm, and saved **locally** under the Steam ID (folders
  named `farm_0` and so on).
- **Cheats only affect your own farm.**
- A host can turn on an **experimental cheater-kick** setting, so a cheat-style mod may get you kicked
  from someone else's hosted farm. Treat multiplayer behaviour as unverified until tested.
