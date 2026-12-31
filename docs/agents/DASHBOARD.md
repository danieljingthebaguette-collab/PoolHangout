# Pool! release-candidate dashboard

Updated 2026-12-31. Restarted after the PC shut down: dev-shubhan f0a086f, nothing lost. **Background mode** (Shubhan is playing Valorant): no Studio, no input or screen capture, light test runs only; every Studio check is queued for the acceptance session.

| Worker | Branch | Now | Last merged |
|---|---|---|---|
| UI | launch-ui | U19 VFX and game feel | U18 box opening (2dc2ec5) |
| Mobile | launch-mobile | M20 animated cosmetics | M19 effect levels (5239fc9) |
| Production | launch-production | P16 security audit, release checklist | P15 economy pass (7aaa27a) |

**Checks (cc3eb52):** 1057 tests pass, selene 0, luau-lsp 0, all six NativeCheck fingerprints unchanged; Daniel's three files intact and uncommitted.

**Seen in the local test place** (PlaceId 0, never saved): the opening, Play, tutorial Skip, the lobby, floor arrows, the coin flip, a shot with the cinematic camera, 0 errors; iPhone 7 in the Device Simulator until the first non-touch input (then the game rightly switches to PC).

**Blocked:**
- In-game phone layout by touch: needs Shubhan touching the Device Simulator (MCP input counts as mouse and keyboard).
- U11's BUILD_PLAN lines: wait for U15's Coach avatar.
- L5, and every look, flag and number decision: Daniel.

**Waiting on Daniel:** foot rings in the top-down view; the opening's Skip button on phones (Intro.luau, 51 × 16 px at 667 × 375); phones' unlocked pull against the near rail (41-43% power, full when locked; CancelReach costs 4-6 points); the tray hidden on phones; the end screen's buttons first on phones; the release flags in docs/RELEASE.md (8 rows; Season.Theme would still be Christmas on Jan 15).
