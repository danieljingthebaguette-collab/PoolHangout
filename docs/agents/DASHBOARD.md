# Pool! release-candidate dashboard

Updated 2026-12-31. Restarted after the PC shut down: dev-shubhan f0a086f, nothing lost. **Background mode** (Shubhan is playing Valorant): no Studio, no input or screen capture, light test runs only; every Studio check is queued for the acceptance session.

| Worker | Branch | Now | Last merged |
|---|---|---|---|
| UI | launch-ui | U17 animation pass | U16 (f65ea16) |
| Mobile | launch-mobile | M17 phone power near the rail, tablets, accidental input | M16 (453adb6) |
| Production | launch-production | P15 economy personas and fixes | P14 (24893a6) |

**Checks:** 765 tests pass (`lune run tests/runall` 23 s, `tests/run` 69 s), selene 0, luau-lsp 0, all six NativeCheck fingerprints unchanged; Daniel's Cue, Intro and ShotController edits kept uncommitted and intact.

**Seen in the local test place** (PlaceId 0, never saved): the opening, Play, tutorial Skip, the lobby, floor arrows, the coin flip, a shot with the cinematic camera, 0 errors; iPhone 7 in the Device Simulator until the first non-touch input (then the game rightly switches to PC).

**Blocked:**
- In-game phone layout by touch: needs Shubhan touching the Device Simulator (MCP input counts as mouse and keyboard).
- U11's BUILD_PLAN lines: wait for U15's Coach avatar.
- L5, and every look, flag and number decision: Daniel.

**Waiting on Daniel:** foot rings in the top-down view; the opening's Skip button on phones (Intro.luau, 51 × 16 px at 667 × 375); phones' unlocked pull against the near rail (41-43% power, full when locked; CancelReach costs 4-6 points); the tray hidden on phones; the end screen's buttons first on phones; the release flags in docs/RELEASE.md (8 rows; Season.Theme would still be Christmas on Jan 15).
