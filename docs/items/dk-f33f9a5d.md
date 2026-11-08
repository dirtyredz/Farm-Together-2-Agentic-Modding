---
id: dk-f33f9a5d
type: task
created: 2026-11-07
status: todo
since: 2026-11-07
area: setup
priority: P1
rank: y
parent:
fixes: []
blocked_by: []
relates: []
---
# Split install-ft2-vortex-pack.ps1 and stop mirroring the extension's archive routing

Source: structure review of the pre-reset push (7586f9b..afdc130, backed up as origin/backup/pre-reset-2026-11-07). main stays unpushed until the P1 items from that review are fixed and signed off.

Findings (componentization + abstraction lenses, P1): scripts/setup/install-ft2-vortex-pack.ps1 is a god-module (logging, pack validation, Vortex/Steam discovery, archive routing + collision planning, extension deploy, Vortex process control, local and Nexus install, verification). Around line 126 it reimplements the Vortex extension's three archive-routing rules, so a routing change in mods/FarmTogether2Vortex silently drifts from it.

Acceptance: the script stays the workflow entry point; discovery, Vortex control/monitoring and destination planning live in focused helpers; archive routing comes from one canonical contract shared with (or exposed by) the extension. Also (P2): move the build-host-side here-string in tools/build-host/deploy-vortex-extension.ps1 (~line 70) into its own tools/build-host/remote/ script.
