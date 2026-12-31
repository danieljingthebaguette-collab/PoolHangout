# Pool! release-candidate dashboard

Updated 2026-12-31. **Background mode** (Shubhan is playing Valorant): no Studio, no input or screen capture, light test runs only. Machine-readable queue: docs/agents/queue.json. Release checklist (six statuses): docs/RELEASE.md. The acceptance session for later: docs/ACCEPTANCE.md.

| Worker | Branch | Now | Merged today |
|---|---|---|---|
| UI | launch-ui | standing by | U17 motion, U18 box opening, U19 game feel, U20 Next up and panel states, U21-U24 review fixes and 568x320 sizes |
| Mobile | launch-mobile | standing by | M17 near-rail pull, M18 double-tap specs, M19 effect levels, M20 animated cosmetics, M21 review of U19, M22-M23 touch audit and card guard |
| Production | launch-production | standing by | P15 economy personas and fixes, P16 security and checklist, P17 goals data, P18 review of U17-U18, P19 collection count |

**Checks (a83e4af):** 1127 tests pass, selene 0, luau-lsp 0, all six NativeCheck fingerprints unchanged; Daniel's Cue, Intro and ShotController edits intact and uncommitted.

**Not verified yet (needs Studio):** every new look and animation (U17-U24, M20), the box reveal per tier, effects per ability, the Next up card. Each worker's STUDIO-CHECKS are in docs/VISUAL_HANDOFF.md, docs/MOBILE.md and docs/ACCEPTANCE.md.

**Blocked on people:** phone checks by touch (Device Simulator or a real phone); 2- and 4-player sessions; Daniel's sync recovery (L5); every look, flag and number in RELEASE.md's "Awaiting Daniel's approval" rows, including the aim-line phone pull, the five P15 economy proposals, Theme.Motion timings, and a saved "Reduce flashing" setting.
