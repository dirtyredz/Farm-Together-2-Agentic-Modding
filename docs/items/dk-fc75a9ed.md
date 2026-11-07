---
id: dk-fc75a9ed
type: bug
created: 2026-11-06
status: todo
since: 2026-11-06
area: build-host
priority: P2
rank: w
parent:
fixes: []
blocked_by: []
relates: []
---
# run-test leaves a relaunched FarmTogether2.exe running after the session



FarmTogether2.exe can relaunch itself: on the first BepInEx run (2026-11-06, run 20261106-230110) session.log reported "game exited early, code 0" while a FarmTogether2.exe (PID 18492) kept running after the session ended and had to be killed by hand. ft2-game-session.ps1 should find and stop any FarmTogether2.exe still alive at session end, and log it.
