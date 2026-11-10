---
id: dk-336deaa0
type: task
created: 2026-11-09
status: todo
since: 2026-11-09
area: build-host
priority: P2
rank: z
parent:
fixes: []
blocked_by: []
relates: []
---
# Session-script cleanups: shared harness, Import-RigConfig, neutral run-test help


Source: review-signoff (Opus) at the 2026-11-09 push gate. Small cleanups: (1) ft2-vortex-session.ps1:17 and ft2-game-session.ps1:11 should use Import-RigConfig (rig-config.ps1) not Import-PowerShellDataFile; both session scripts repeat screenshot/Log/done.flag code (shared session harness). (2) run-test.ps1 synopsis (lines 3-11) still describes only the game session; make it session-neutral. (3) Get-ArchiveDestinations in install-ft2-vortex-pack.ps1 mirrors the extension rules by hand: add a cross-reference comment in the extension and a shared-fixture check. Reviewer also rates dk-f33f9a5d as P2 (single-file pack ship is deliberate).

Acceptance: items done or split out.
