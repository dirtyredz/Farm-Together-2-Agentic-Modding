---
id: dk-e4dcf08b
type: task
created: 2026-11-09
status: todo
since: 2026-11-09
area: build-host
priority: P3
rank: zt
parent:
fixes: []
blocked_by: []
relates: []
---
# tools/build-host/remote/ is past the one-screen breadth cap


Source: topology-lens at the 2026-11-09 push gate.

tools/build-host/remote/ has 11 children (10 ps1 + build-host-README.md), over the one-screen cap. It deploys flat to G:arm-together-2-ci, so splitting costs. If it grows again, group ft2-* scripts in a subfolder and have deploy.ps1 flatten on copy.

Acceptance: decision recorded, or ft2-* grouped with deploy.ps1 flattening.
