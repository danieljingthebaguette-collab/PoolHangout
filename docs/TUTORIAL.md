# Tutorials: plan and status

Written 2026-12-21 (Claude, Shubhan's extended brief), updated 2026-12-22. GAME_SPEC "First join: the tutorial" owns
the design; this file tracks how it's built and the open questions.

## Built

- `src/Shared/Rules/Tutorial.luau`: the normal tutorial's steps as a pure state machine, with `tests/tutorial.spec.luau`.
  - Steps, in the storyboard's (page 2) order: join Coach's table (E) → the break (power on the left) → spin → groups
    → keep shooting after a pot → ball in hand (GAME_SPEC's step) → F switches the view → call a pocket and sink the 8.
  - An action done early (F before the F step) counts when its step comes.
  - The 8: reaching the step asks the server to set the table up (`Tutorial.eightTable`: the player's group down, the
    8 and the cue ball lined up on a foot corner pocket, any ball in the way moved to a clear spot on the head half;
    tested on a full rack, and a straight soft shot through it sinks the 8 there in the real physics). An 8 that
    would lose ("eightIllegal") puts that table back and explains, as the storyboard asks, rather than ending.
  - Skip finishes from any step. Unknown event names are ignored.
  - `Tutorial.reward`: `Config.Progress.Coins.Tutorial` (50, placeholder) the first time it's finished, nothing for
    skipping, once per player, using SaveData's existing `tutorial = {done, paid}` (no save migration was needed).
- `src/Server/TutorialService.luau` (2026-12-22, development: testers only while `Config.Tutorial.TestersOnly`):
  - After the opening's Play the client sends "ready"; a player whose loaded record hasn't done the tutorial gets a
    private room: a plank floor with unseen walls, 300 studs above the deck and 2,400 east of it over the city
    (`Config.Tutorial`), round a copy of Table1, in `workspace.TutorialRooms`. Several rooms can run at once, one slot
    each. The player's `InTutorial` attribute keeps RooftopGuard off them and marks them busy (no Quick Play, no
    loadout change); `JoinedTable` names the room's table so their screen follows it.
  - E at the table: Coach takes seat B, the player breaks (no coin flip; `hooks.breakSide`).
  - Match reports each human shot to it (`hooks.event`: placedCue, shotTaken, groupSet, keptTurn, eightLegal,
    eightIllegal); the client reports F and spin, display progress only. An illegal 8 puts the set-up table back and
    the same player shoots again.
  - Coach never shoots in the tutorial (`hooks.coachPlan`): after `CoachSeconds` it passes, or on the ball-in-hand
    step "scratches on purpose" and gives ball in hand. So Coach can't win it.
  - Finishing or Skip (or Leave → Yes) marks it done and pays once (`Progression.tutorialDone`: the ledger's
    `tutorial:<userId>` transaction can't be paid twice), then the player goes to the rooftop spawn and the room
    goes, with everything kept for its table (`Balls.remove`, Match.destroy, Coach). Leaving the server mid-tutorial
    marks nothing, so it comes back next time. Timing out twice ends it as skipped, unpaid.
  - The tutorial's game counts nobody's Coins (it has a bot) and isn't a farming route: one payment per player.
- `src/Client/Tutorial.luau`: the tip card, Skip, "ready" after Play, and the F and spin reports (see BUILD_PLAN).
- Walked through with real mouse and keyboard input on 2026-12-25 (Studio, against Coach, every step to a legal 8,
  50 Coins once, back at the spawn). What it changed:
  - The shot clock in the tutorial is `Config.Tutorial.ShotSeconds` (120 s), not 45: a beginner reading the tips ran
    out of time, and two timeouts end the tutorial unpaid.
  - After `EasyAfterMisses` (2) passed turns in a row on a step that needs a pot, Coach's next turn lines one of the
    player's balls up straight on a corner pocket, the cue ball behind it (`Tutorial.easyPot`, `EasyFromPocket`,
    `EasyCueBehind`), with `EasyText` on the banner. It never completes the step: the player still has to pot it.
  - The 8's set-up moved closer (`EightFromPocket` 2.2 → 0.7, `CueBehindEight` 3 → 1.5): it only dropped within
    0.05° of dead straight, so a beginner could miss for ever; now about ±1.6°, the easy pot about ±3.7° (tested).
  - The 8's set-up arrives mid-turn after F, so the server now resends the turn (`Match.refreshTurn`): before, the
    shooter's screen didn't know it was on the 8, had no pocket to call, and every shot was dropped as uncalled
    until the clock ran out.
  - The spin and ball-in-hand tips say what to do on your own turn, and that the turn has to end first.
  - The ability squares, the bar and every charge are off in the pool course (2026-12-25), so abilities are first
    met in their own course. The groups and keep-shooting steps can pass on the same shot (seen live: the card goes
    from step 4 to 6 and the turn stays yours); left as is, since the next tip says what happened.
  - Missing the 8 `EasyAfterMisses` times puts its straight set-up back (2026-12-25): before, a beginner was left
    with wherever the balls stopped, which can be a cut nobody could make.

## Still to build

1. Coach taking real, easy shots between steps (today it passes or fouls on purpose).
2. The "after Play" hand-off for players with no saved record (today they skip the tutorial).
3. Replay from Settings (GAME_SPEC doesn't ask for it yet).

## The ability tutorial (built 2026-12-25, testers only; the flow waits on Daniel's OK)

- **When:** straight after the pool tutorial is finished (`Config.Tutorial.AbilityCourse`), in the same room with the
  same Coach, or on its own for a player who finished the pool course before it existed (`Progression.tutorialCourse`).
  Skip on either course ends both. It is saved as `tutorial.abilities` (an added field, migrated to false; Daniel or
  Shubhan to confirm, since CLAUDE.md asks before changing saved data). It pays nothing: no Coins, XP, mastery or
  stats, since its match never counts (`noBar`, and the room's game is never a paid one).
- **Charges are lent, never owned:** the server puts a charge into a slot for the lesson (`Match.lend`); nothing is
  written to the collection, and the course's game ends with the room. Its abilities are the development prototypes
  (Spring Pad, 200% Shot, Bomb Ball), shown nowhere else to ordinary players.
- **The steps** (`Rules/AbilityTutorial`, 15, each moved on only by its own event, tested):
  1. owned and 2. charges (Next; the second lends a Spring Pad), 3. select (press 1), 4. deselect (1 again),
  5. activate (1, click: the clock pauses, placing starts), 6. cancel (right-click, the charge comes back), 7. place
  (the pad snaps to a cushion, pale where allowed and red where not), 8. padHit (the cue ball is lined up on the pad:
  shoot it in; a pad breaks after 2 hits), 9. enhancer (200% Shot, a pull past 100%; spin still works), 10.
  counterWait (end your turn: Coach raises a Parry, with a banner), 11. counter (Bomb Ball is parried), 12.
  afterParry (take the shot as it is), 13. comboPad (a second pad, with 200% Shot lent too), 14. comboPot (sink the
  lined-up ball to keep the turn), 15. comboShot (200% Shot into the pad). Then the room closes and the player is at
  the spawn.
- **Misses:** a turn lost on a lesson that needs a shot goes back to its checkpoint (`back`), clears that player's pads,
  lends the charges again and sets the shot up again, `PadShotCloser` (0.6) nearer each time down to `PadShotNearest`.
- **The table:** a spread layout (the 8, two solids, two stripes), with the rest set aside; the tray hides on this
  course. In the pool course the ability squares, the bar and every charge are off (`noBar`).
- **Tested:** 7 specs (the order, own-event-only, lends, checkpoints, Skip, the layout, a real-physics pad shot on all
  6 rails); live in Studio with real input, every step from 1 to 15 to the spawn, and Skip mid-course (room gone,
  no Coins added).
- **For Daniel:** the step list and wording, whether Parry belongs in a first lesson, and whether it should use the
  player's own loadout once the storyboard abilities are approved.

## The economy tutorial

- Economy: after the first real game, a short pointer to Coins, the Abilities tab and the loadout; no forced purchase.

### The economy pointer (built 2026-12-25; the look waits on Daniel's OK)

- After a player's first paid game (`stats.paidGames` 1 or more), the progress state carries `economyTip = true`
  until they close it; closing sends `Tutorial("economySeen")`, saved as `tutorial.economy`, so it shows once per
  player. It pays nothing and asks for no purchase. `Config.Tutorial.EconomyTip` switches it off.
- The card (`Client/EconomyTip`, docs/STYLE.md "Progression"): once the end screen closes and the lobby row shows with no panel open, a small card above the row: "You
  earned Coins! Spend them in the Shop (C) on new abilities, then pick your 3 in Abilities (Z)", with the two buttons
  pulsing once and a Got it button. Got it, or opening the Shop or the Abilities panel, sends `economySeen`.

## Decisions for Daniel

1. GAME_SPEC puts items as step 6 of the first tutorial; the storyboard gives abilities their own tutorial with a
   second Coach. The machine follows the storyboard. Which one?
2. The storyboard says spin is "top right"; the control is above the power meter on the left. The tip names where it is.
3. Should the spin step need the player to set spin, or only show it? (Today it waits for `spinSet`; Skip always works.)
4. The 8 retry: unlimited tries (today), or finish anyway after N?
5. Coach passing instead of shooting (today) versus real easy shots: passing is simple and can't go wrong; shots look
   more like a game. Recommendation: passing for the first friends test.
6. Turning it on for everyone (`Config.Tutorial.TestersOnly` false) once the flow is approved.
