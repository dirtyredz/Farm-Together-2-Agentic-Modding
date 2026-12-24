---
id: dk-36dcb1d5
type: task
created: 2026-11-10
status: done
since: 2026-12-23
area: build-host
priority: P1
rank: zz
parent:
fixes: []
blocked_by: []
relates: []
---
# Move deploy-pack's build-host verify-and-swap into tools/build-host/remote/deploy-pack-remote.ps1

Source: review-signoff (Opus) at the 2026-11-10 push gate.

tools/build-host/deploy-pack.ps1:45-78 sends the build-host-side verify-and-swap as a here-string through a local Invoke-build-host -EncodedCommand helper. That puts remote code outside tools/build-host/remote/, contradicts docs/GOTCHAS.md:15 (scp scripts, not -EncodedCommand) and ARCHITECTURE.md:88, and pastes $root raw into single-quoted remote literals with no length check, unlike its sibling deploy-vortex-extension.ps1.

Acceptance: the body lives in tools/build-host/remote/deploy-pack-remote.ps1, is copied by scp like deploy-vortex-extension-remote.ps1, takes arguments serialized by ConvertTo-AnuPsLiteral, and the local Invoke-build-host helper is gone; Pester coverage for the argument construction.
