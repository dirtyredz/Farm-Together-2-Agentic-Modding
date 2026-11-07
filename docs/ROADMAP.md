# ROADMAP

Phase plan. Work items live in Docket (`dk list`).

1. **Install the game on build-host** (owner step) and first `run-test.ps1` against the real game.
2. **Pin the toolchain**: IL2CPP vs Mono, BepInEx 6 build, update `tools/Directory.Build.props`
   and guide 02, then `tools/sync-mod-files.ps1`.
3. **First mod**: sell-price multiplier (needs a decompile pass to find the sell code; add the
   guides 03-05 equivalents when they are real).
4. **Vortex extension** for FT2, from the Moonlight Peaks extension.
5. **Publishing**: Nexus page standard, remote repo `dirtyredz/Farm-Together-2-Agentic-Modding`
   (private) once the owner approves.
6. Move the build-host scheduled tasks into Command Deck when it can manage them.
