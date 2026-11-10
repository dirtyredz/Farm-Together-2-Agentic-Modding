---
id: dk-cc4a0f0b
type: task
created: 2026-11-09
status: todo
since: 2026-11-09
area: build-host
priority: P2
rank: y
parent:
fixes: []
blocked_by: []
relates: []
---
# Share build-host ssh/scp transport helpers beside rig.ps1


Source: abstraction-lens (Sol, Lorelei) at the 2026-11-09 push gate.

run-test.ps1, install-bepinex.ps1, get-game-reference.ps1 and deploy-vortex-extension.ps1 each re-implement build-host transport (Find-Tool, BatchMode ssh, scp destination, remote powershell invocation, exit propagation). Extract shared remote-exec and file-copy operations next to rig.ps1; keep workflow policy in each command.

Acceptance: one place builds ssh/scp invocations; the four scripts call it.
