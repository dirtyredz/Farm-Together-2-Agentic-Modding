---
id: dk-dff3efe1
type: task
created: 2026-11-10
status: todo
since: 2026-11-10
area: setup
priority: P3
rank: zy
parent:
fixes: []
blocked_by: []
relates: []
---
# Stop listing the installer helpers twice (install-ft2-vortex-pack.ps1:40 and build-ft2-pack.ps1:74)

Source: review-signoff (Opus) at the 2026-11-10 push gate.

The eight installer helper names are written out in both files; pack-runtime.Tests.ps1:85 guards the builder side only.

Acceptance: when the list next changes, the installer loads every installer/*.ps1 (or a list the builder writes into the pack), so one place names the helpers.
