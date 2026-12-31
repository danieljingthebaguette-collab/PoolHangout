# Pool! release-candidate dashboard

Updated 2026-12-30. Lead: dev-shubhan at 75ba549 (pushed). Machine-readable queue: docs/agents/queue.json (45 completed, 4 running, 3 blocked).

| Worker | Branch | Now | Last merged |
|---|---|---|---|
| UI | launch-ui | U15: art-director fixes (Emote colour, red coin-flip header, Coach avatar, level card text) | U14 (12d9345) |
| Mobile | launch-mobile | M15: View, Lock, Turn as dark kit buttons | M14 (f832111) |
| Production | launch-production | P13: client review of today's merges; RELEASE_BLOCKERS refresh | P12 (156a6cf) |

**Checks at 75ba549:** 764 tests pass, selene 0, luau-lsp 0, all six NativeCheck fingerprints unchanged; Daniel's Cue, Intro and ShotController edits kept uncommitted and intact.

**Seen in the local test place** (PlaceId 0, never saved): the opening, Play, tutorial Skip, the lobby, floor arrows, the coin flip, a shot with the cinematic camera, 0 errors; iPhone 7 in the Device Simulator until the first non-touch input (then the game rightly switches to PC).

**Blocked:**
- In-game phone layout by touch: needs Shubhan touching the Device Simulator (MCP input counts as mouse and keyboard).
- U11's BUILD_PLAN lines: wait for U15's Coach avatar.
- L5, and every look, flag and number decision: Daniel.

**Waiting on Daniel:** foot rings in the top-down view; the opening's Skip button on phones (Intro.luau, 51 × 16 px at 667 × 375); phones' unlocked pull against the near rail (41-43% power, full when locked; CancelReach costs 4-6 points); the tray hidden on phones; the end screen's buttons first on phones; the release flags in docs/RELEASE.md (8 rows; Season.Theme would still be Christmas on Jan 15).
