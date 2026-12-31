# Pool! launch dashboard

Updated by the lead at each checkpoint. Source of truth for tasks: `docs/agents/queue.json`. Read this without
interrupting anyone; the agents' own reports are `docs/agents/<NAME>-REPORT.md` on their branches.

**Last update:** 2026-12-30, evening.

## How it runs

- Four sessions on this PC: the lead (`PoolHangout`, `dev-shubhan`) and three workers in their own worktrees,
  started in the "pool-workers" Windows Terminal window. Native Claude Code cross-session messaging (SendMessage) carries
  assignments and completion reports; the lead subscribes to each worker's idle notice. No custom orchestrator.
- The lead's messages run in auto mode, the workers' in default mode, so a message to a worker may wait for
  Shubhan's approval in its tab before it's read. Workers' permission prompts also appear in their tabs.
- A task is completed only after the lead reads its diff and re-runs the checks, never on a worker's word.

## Agents

| Agent | Branch | Current task | Latest commit |
|---|---|---|---|
| Lead | dev-shubhan | L6 local test place, then reviews and merges | bf405fb |
| UI | launch-ui | U1 phone HUD layout (assigned) | f28fca9 (no work yet) |
| Mobile | launch-mobile | M1 Device, M2 TouchGesture (assigned) | f28fca9 (no work yet) |
| Production | launch-production | P1 release profile (assigned) | f28fca9 (no work yet) |

## Checks on dev-shubhan (bf405fb)

Lune tests 524 passed, 0 failed; selene 0 errors; luau-lsp clean; NativeCheck's six fingerprints unchanged
(829713278, 1768186774, 1656673147, 1356624346, 440575062, 592203427). Studio: not run (shared place unsafe).

## Awaiting review

None yet.

## Completed (lead verified)

- L1 award rules (de645e4), L2 Geometry.cached (bf405fb).

## Blocked on people

- Shared Studio sync, a cold cloud open, both builds equal, the Rojo switch: Daniel's evidence (COLLABORATION.md).
- 4-player session: a PC with about 10 GB free (Shubhan).
- Every Daniel decision in RELEASE_BLOCKERS: looks, economy numbers, flags, music, publishing, phone testing.
