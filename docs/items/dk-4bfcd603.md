---
id: dk-4bfcd603
type: task
created: 2026-11-10
status: todo
since: 2026-11-10
area:
priority: P3
rank: zw
parent:
fixes: []
blocked_by: []
relates: []
---
# Group tools/build-host library scripts into a subfolder (directory breadth)


`tools/build-host/` now has 12 loose code files plus `remote/` and `tests/` (placement hook cap is ~10 entries).
The dot-sourced libraries (`rig.ps1`, `ssh-tools.ps1`, `operation-run.ps1`) could move under one
responsibility folder (e.g. `tools/build-host/rig/`), leaving only owner entry points at `tools/build-host/`.
Every entry script's dot-source path, `tools/get-game-reference.ps1`, the tests and STRUCTURE.md change with it.
Left as-is in dk-d6d5c995 because the plan placed them at `tools/build-host/`.
