# ROADMAP

Phase plan. Work items live in Docket (`dk list`).

1. ~~**Install the game on build-host**~~ done 2026-11-06 (owner step).
2. ~~**Pin the toolchain**~~ resolved 2026-11-06: IL2CPP, BepInEx 6 be.793 (`tools/build-host/install-bepinex.ps1`),
   props and guides updated (dk-e1dcb3b3).
3. **First mod**: sell-price multiplier (needs a decompile pass to find the sell code; add the
   guides 03-05 equivalents when they are real).
4. **Vortex extension** for FT2: built and verified on build-host, moved to its own repo
   (`mods/FarmTogether2Vortex`). Remaining: publish 0.1.0 on Nexus and confirm Vortex discovery.
5. **Publishing**: Nexus page standard, remote repo `dirtyredz/Farm-Together-2-Agentic-Modding`
   (private) once the owner approves.
6. Move the build-host scheduled tasks into Command Deck when it can manage them.
