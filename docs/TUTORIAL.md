# Tutorials: plan and status

Written 2026-12-21 (Claude, Shubhan's extended brief). GAME_SPEC "First join: the tutorial" owns the design; this file
tracks how it's built and the open questions.

## Built

- `src/Shared/Rules/Tutorial.luau`: the normal tutorial's steps as a pure state machine, with `tests/tutorial.spec.luau`
  (7 tests). Nothing runs it in the game yet.
  - Steps, in the storyboard's (page 2) order: join Coach's table (E) → the break (power on the left) → spin → groups
    → keep shooting after a pot → ball in hand (GAME_SPEC's step) → F switches the view → call a pocket and sink the 8.
  - An action done early (F before the F step) counts when its step comes.
  - The 8: reaching the step asks the server to snapshot the table; an 8 that would lose ("eightIllegal") asks it to
    put the table back and explains, as the storyboard asks, rather than ending. A legal 8 finishes.
  - Skip finishes from any step. Unknown event names are ignored.
  - `Tutorial.reward`: `Config.Progress` 50 Coins the first time it's finished, nothing for skipping, once per player,
    using SaveData's existing `tutorial = {done, paid}`.

## Still to build (in this order)

1. **The room:** a private table and Coach per new player, out of sight (BUILD_PLAN's "Tutorial rooms": every per-table
   cache cleared when a room's table goes).
2. **Server glue:** Match reports the events (`shotTaken`, `groupSet`, `keptTurn`, `placedCue`, `eightLegal` /
   `eightIllegal`); the client reports `viewToggled` and `spinSet` (display progress only: they can't win anything).
   Snapshot and restore use `Balls` and the turn state.
3. **Scripted Coach:** fouls on purpose for the ball-in-hand step, misses easy shots, and a set-up table for the 8.
4. **Tip cards and Skip** (visual: Astra/Daniel), and the "after Play" hand-off from the opening.
5. **Saving:** `tutorial.done` and the reward through Progression (GAME_SPEC: "saving needs my OK when it's built").

## The ability and economy tutorials (not started)

- The storyboard's page 3 (abilities) has a title only. Proposal: a second Coach with a different look gives one
  ability from the player's loadout, then shows activating (1/2, click), a placement, and the item bar filling.
- Economy: after the first real game, a short pointer to Coins, the Abilities tab and the loadout; no forced purchase.

## Decisions for Daniel

1. GAME_SPEC puts items as step 6 of the first tutorial; the storyboard gives abilities their own tutorial with a
   second Coach. The machine follows the storyboard. Which one?
2. The storyboard says spin is "top right"; the control is above the power meter on the left. The tip names where it is.
3. Should the spin step need the player to set spin, or only show it? (Today it waits for `spinSet`; Skip always works.)
4. The 8 retry: unlimited tries (today), or finish anyway after N?
