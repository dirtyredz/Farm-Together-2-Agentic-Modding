---
id: dk-f3a27f0c
type: task
created: 2026-11-06
status: todo
since: 2026-11-06
area: tools
priority: P3
rank: zn
parent:
fixes: []
blocked_by: []
relates: []
---
# build-host rig sign-off leftovers: Test-ConsoleOwner early exit, STRUCTURE bullet, psd1 comment

Sign-off round 2 (2026-11-06, PASS) P2s: (1) console-switch.ps1:37 early exit still hand-codes Console+Active; use Test-ConsoleOwner. (2) STRUCTURE.md:24 tools/build-host/remote/ bullet omits rig-config.ps1 (shared loader also dot-sourced by rig.ps1). (3) rig.config.psd1:3 header comment says remote scripts use Import-PowerShellDataFile; they now use Import-RigConfig.
