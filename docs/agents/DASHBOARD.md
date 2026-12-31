# Pool! launch dashboard

Updated by the lead at each checkpoint. Tasks: `docs/agents/queue.json`. Each agent's own report:
`docs/agents/<NAME>-REPORT.md` (merged into dev-shubhan with its work).

**Last update:** 2026-12-30, late evening. **Release candidate:** dev-shubhan (see `git log -1`).

## How it runs

- Four sessions on this PC: the lead (`PoolHangout`, `dev-shubhan`) and three workers in their own worktrees, in the
  "pool-workers" Windows Terminal window. Claude Code's own cross-session messages carry the tasks and the completion
  reports; no custom orchestrator. Workers commit on their branches; the lead reviews each diff (`tools/ReviewBranch.sh`
  for ownership, then the code), merges in the order Production, Mobile, UI, and re-runs every check.
- Daniel's uncommitted Cue, Intro and ShotController stay uncommitted in the lead's tree. A merge that touches
  ShotController sets his edit aside and re-applies it on top (copies in PoolHangout-Validation).

## Agents

| Agent | Done and merged | Now |
|---|---|---|
| Lead | L1 awards rules, L2 Geometry.cached, L3 step-off in reach (flag off), L6 local test place, every request from the workers | reviews and merges |
| UI | U1 phone HUD, U2 big moments, U3 item effects and shake, U4 kit pieces, U5 end-screen score and ribbons, U6 floor arrows and hand cues, U7 Coach avatar, long names, tray | U8 phone sizes, U9 touch wording, U10, U11 |
| Mobile | M1-M9: Device, gestures, touch controls, spin, items, 150% pull, audit, tutorial by touch, safe areas | M10-M13 (in review) |
| Production | P1 release profile, P2 security (4 save fixes), P3 economy, P4 analytics (off), P5 RELEASE.md | P6-P9 |

## Checks on dev-shubhan

- Lune tests 680+ passed, 0 failed; selene 0; luau-lsp clean; NativeCheck's six fingerprints unchanged
  (829713278, 1768186774, 1656673147, 1356624346, 440575062, 592203427).
- Studio, the local test place (docs/COLLABORATION.md): the opening, the tutorial room and Skip, a game against Coach
  with the coin flip and a break by real input: 0 errors, 0 warnings on both sides.
- Not seen yet: the phone layout and touch input (needs the Device Simulator), 2 players, the art-director reviews of
  the workers' visual changes.

## Awaiting decisions (Daniel, unless noted)

- Looks: the phone layout (two-row lobby), big-moment cards, item effects, end-screen ribbons and award names, floor
  arrows, hand cues.
- Flags: Tutorial.TestersOnly off for launch, analytics on, PersistForfeits on, Stance.StepOffInReach on,
  Touch.CancelReach 24 px.
- Saved data (Shubhan can OK): games against Coach count in stats.games and stats.wins (Production's P4 finding).

## Blocked on people

- Shared Studio sync, a cold cloud open, both builds equal, the Rojo switch: Daniel's evidence (COLLABORATION.md).
- A real phone, and a 4-player session (about 10 GB free).
