---
id: dk-e1dcb3b3
type: task
created: 2026-11-06
status: done
since: 2026-11-06
area: build-host
priority: P1
rank: t
parent:
fixes: []
blocked_by: []
relates: []
---
# Install BepInEx 6 IL2CPP on build-host and pin the IL2CPP toolchain



Install BepInEx 6 (bleeding-edge IL2CPP build) into G:/SteamLibrary/steamapps/common/Farm Together 2 on build-host, run the game once through tools/build-host/run-test.ps1 so BepInEx generates BepInEx/interop, and pin the toolchain: tools/Directory.Build.props + pack.template.ps1 to the IL2CPP flavour (net6.0, references from BepInEx/interop and BepInEx/core), then sync-mod-files. Facts: game is IL2CPP, Unity 2022.3.62 (verified 2026-11-06). Update GOTCHAS, ARCHITECTURE, STRUCTURE, 01/02 guides and CLAUDE.md where they still say IL2CPP-vs-Mono is unknown.

Acceptance: BepInEx/LogOutput.log on build-host shows the chainloader started on the real game; BepInEx/interop exists; the props TODO is gone.
