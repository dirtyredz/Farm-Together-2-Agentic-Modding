---
id: dk-d5ee05e5
type: task
created: 2026-11-07
status: todo
since: 2026-11-07
area: vortex
priority: P1
rank: w
parent:
fixes: []
blocked_by: []
relates: []
---
# Publish the Vortex extension 0.1.0 on Nexus and confirm Vortex discovery


Publish the Farm Together 2 Vortex extension 0.1.0 on Nexus (site domain, Modding Tools > Vortex Extensions) from mods/FarmTogether2Vortex, using its nexus-publish skill (mode create) in the owner's logged-in Chrome.

Ready: package dist/FarmTogether2Vortex-0.1.0.zip (sha256 6c3ccdcb2efe18ee0237a5ae623ffadb98a1cee34ff5f9eda757395d0b4f94a8, from child commit be9ee4b), page text NEXUS.md -> nexus-paste.md, skill .claude/skills/nexus-publish/SKILL.md.

Acceptance: page live with one Main file at 0.1.0; public page verified per the skill; v0.1.0 tag pushed at the release commit; nexus.json receipt committed; Vortex discovery (FT2 in a clean Vortex Games list) recorded separately once observed.

Published 2026-11-07: https://www.nexusmods.com/site/mods/2561 (main file 12774, 656381 bytes = packaged zip; tag v0.1.0 at be9ee4b pushed). Remaining: confirm Vortex lists FT2 as an installable game (expected within ~2 h of upload), then close.
