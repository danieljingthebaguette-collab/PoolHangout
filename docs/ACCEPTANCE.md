# Acceptance checklist and stale-script recovery

Written 2026-12-21 after the third time a stale copy of the scripts replaced the place's (Dec 12, Dec 13, Dec 21).
The specs and NativeCheck test the rules and the physics. They can't see a missing intro, a broken camera or a
hidden button, so this checklist is **mandatory before every cloud save and every push of a playable build**.

## What happened on 2026-12-21 (confirmed)

- 18:50: commit 3a105bc pushed and cloud version 586 saved, with all 111 scripts matching disk.
- About 19:20: Studio's Output shows "TheWinningDJ joined live editing session" (Team Create), twice.
- 19:22: the place's scripts were replaced by an old set: 72 scripts instead of 111. Every one matched a version from
  Dec 2 to Dec 13 already in git or in `PoolHangout-Validation/snapshots`. Nothing in it was new work. Script Sync on
  this PC then wrote that set over `src/`: 40 files deleted and about 30 rolled back. Git itself was untouched.
- Result in the game: no loading screen or opening flight; Dec 12 camera code throwing "cannot set
  DevEnableMouseLockOption" every time the top-down view opened or closed (fixed 236a905 on Dec 12, missing from the
  old copy); no Christmas, no shop tabs, inventory, progression, cosmetics or abilities.
- **Most likely mechanism (not confirmed, it happened on the other computer):** a Studio session joined the Team Create
  place with Script Sync on, pointed at a local `src/` folder that is still around Dec 12. Script Sync made the place
  match that folder, and Team Create carried it to every open session. Same symptoms as Dec 12 and 13.
- Recovery: snapshot of the damaged state (`snapshots/20261221-214032`); every damaged file checked against history
  (all old); `git checkout HEAD -- src`, then Daniel's `Cue.luau`, `Intro.luau` and his `ShotController.luau` lines
  put back from `snapshots/20261221-180231` (checksums match); Studio and disk compared for all 111 scripts; cloud
  version 588 saved.

## It happened again on 2026-12-22 (confirmed)

- 21:01:25: Output shows "TheWinningDJ joined live editing session". By 21:40 the place held 72 scripts again and
  Script Sync had written them over `src/` (74 files changed or deleted).
- The incoming set was byte-identical to the 2026-12-21 one (snapshots `20261221-214032` and `20261222-214052`), so
  it is the same old folder on that computer, with no new work in it.
- Recovered the same way, then Studio and disk compared by fingerprint (113 scripts, identical), and cloud version 596
  saved over the stale autosave (595).
- **Until that computer's folder is brought up to date, every time that account joins the session, this will happen
  again.** On that computer: close Studio, `git pull` the branch in the folder Script Sync points at (or point Script
  Sync at a fresh clone), and only then reopen the place.

## A third time, 2026-12-25 (the place only)

- Studio opened the cloud place with 72 scripts, no `Shared/BuildInfo` or `BuildCheck`: the same pre-12-21 set as the
  last two times, with the place's 12 tables kept. Cloud versions 611 to 614 were saved after Claude's 610 (117
  scripts, StudioCheck MATCH), so one of those saves carried the old scripts. Who saved them is in the Creator
  Dashboard's version history; the identical 72-script set points at the same old folder as before.
- This time Script Sync wasn't connected on this PC, so `src/` was never touched (checked against the snapshot).
- Recovered without Script Sync: `tools/ServeSrc.luau` served `src/` read-only on localhost and
  `tools/StudioDeploy.luau` wrote it into Studio through the MCP (48 scripts created, 38 rewritten, each checked after
  writing), then SyncCheck: disk 119, Studio 119, problems 0. A playtest showed `all 118 scripts present` on server
  and client with no errors, and cloud version 615 was saved.
- What stops it for good is in docs/SYNC_MIGRATION.md: scripts only ever flow from git into Studio.

## A sixth time, 2026-12-30 (Daniel couldn't see our changes)

- At 20:35 this PC's Studio joined the Team Create session. TheWinningDJ was already in it, and it held the same
  72 scripts, byte for byte the set in snapshots 20261216b, 20261221-214032 and 20261222-214052. The session still
  reported version 692, which Claude had saved with 128 scripts, and someone else had saved v693, so the swap
  happened inside the live session. src/ was untouched: Script Sync wasn't connected on this PC.
- Recovered with ServeSrc and StudioDeploy (58 created, 43 updated, 29 unchanged, problems 0). StudioPreflight
  passed (128 scripts, 753958263), and so did a Play check (`[Build]` all 128 present on the server and the
  client, the premium look on). Cloud v694 was saved. A reopen kept it, but Team Create rejoined the same live
  session (still "version 692") because TheWinningDJ never left, so a cold open of v694 isn't verified yet.
- The workflow that stops this, and the evidence still needed from Daniel's computer, are in docs/COLLABORATION.md.

## Before opening the place on another computer (Mac or PC)

1. In that computer's repo: `git fetch`, `git status`, then `git pull` on the branch you work on, **before** opening
   Studio. A folder behind the branch is exactly what overwrote the place.
2. If you're not sure the folder is current, open the place with Script Sync **off**, or sync to an empty new folder.
   Never "Sync to…" from an old folder.
3. In Studio, play once and look for the `build …` label bottom left, over the gear (testers only) and the `[Build]` line in Output.
   - It should show the same id as the other computer.
   - No label, or a red "scripts MISSING", means the place holds a stale copy: stop, don't save, and follow
     "Recovery" below.

## The consolidated acceptance session (P16, 2026-12-31)

One session for when Shubhan is back at the PC (VALORANT closed, about 5.4 GB free), in this order, about 4 h 30 min
in all. It runs the release-candidate run below and every worker's Studio checks once each; it doesn't copy them. Write
OK or what you saw beside each line in the part it points to. Keep Output open throughout: any new error fails that
step. Rows of RELEASE.md "The launch checklist" that pass move to "Implemented and verified".

| Step | What | Time | How, and where the detailed lines are |
|---|---|---|---|
| 1 | **A fresh local test build** | 10 min | COLLABORATION.md "A local test place": the Baseplate template, `game.PlaceId == 0` checked first, `lune run tools/ServeSrc` and tools/StudioDeploy, BuildTable and BuildRooftop by loadstring. Both `[Build]` lines say "all N scripts present". Never the shared place (RELEASE_BLOCKERS A4). Part A below |
| 2 | **Release config, as it stands** | 5 min | `lune run tests/run release RELEASE` (expected to fail only on the four names RELEASE.md lists) and `lune run tests/run release`; Config.Debug.TestStore on, Coach on |
| 3 | **Desktop: opening, lobby, panels, both tutorials** | 35 min | Part B (B1-B8), then the first tutorial, the ability course and Training → Advanced to the end; Skip in each once |
| 4 | **Desktop: 1v1 against Coach** | 30 min | Part C game 1 (C1-C14): the coin flip, fouls, ball in hand, the 8, rematch and Back to lobby. UI screenshots (**shot** lines) at 1920 x 1080 and UI scale 80/100/125% |
| 5 | **All nine storyboard abilities, then the five items** | 35 min | Part C game 2 (C15-C22), with the Test panel's Give buttons: Barriers, Spring Pad, 200% Shot, Vortex, Freeze Space, Parry (needs step 7's second player), Ratio, Bomb Ball, Infinite Spin; then Power Shot, Blast Ball, Freeze, Oil Slick, Pocket Block. ABILITIES.md "Development status" for what each should do. VFX: each effect's **shot** line |
| 6 | **Cosmetics, boxes, progression, economy** | 30 min | VISUAL_HANDOFF.md (cues, ball sets, shot effects, victories, emotes, the box and the opening): every tile previews, the animated looks move, trails follow the cue ball in a game, the victory plays on a win. Boxes: give boxes with the Dev tools and open them until each rarity's colour has shown (a box picks by its listed odds, so an Epic can take many; "reset" starts again); Skip and Reduced motion jump to the card. End-screen Coins and XP match the Profile; a level-up and an achievement show once. Production's lines in docs/agents/PRODUCTION-REPORT.md (P15, P16 below). Seen live 2027-01-01 (acceptance-20270101 y_01-y_11): one box at each tier with the fixture's nextBoxRarity (Common Maple Cue, Uncommon Gold Rim Set, Rare Neon Set, Epic Aurora Cue), each card matching its tier and the server log, the count up by one each time, and the equipped Aurora Cue and Neon Set in the next game |
| 7 | **Two players: 1v1, rematch, disconnect, takeover** | 45 min | Server & Clients, 2 players, `Config.Debug.LightClients` on: Part E (E1-E7), plus Parry against a real ability, a disconnect mid-shot (the shot counts, 15 s for a taker, then the win), a seat taken over by a third client if memory allows (Part F), and an early forfeit paying the stayer their share with no box counted |
| 8 | **Mobile in the Device Simulator, by touch** | 40 min | Part D (D1-D17), then MOBILE.md "Real-device acceptance" 1-10 in the simulator and docs/agents/MOBILE-REPORT.md's Studio checks (M1-M19) not already covered |
| 9 | **Environment screenshots and performance** | 20 min | The 12 views of `PoolHangout-Validation/env-20261227` (Premium and Standard), the opening's last frame, the Christmas look; then Settings → show stats and the MicroProfiler on a break with all 12 tables idle and one playing: note fps, render ms and memory. A real phone and PC measurement stays RELEASE_BLOCKERS C3 |
| 10 | **Persistence in Studio** | 10 min | With the test store: the Dev tools' "failSaves" 3 and "storeDown", then buy and open a box; leave and rejoin the same session: nothing lost or doubled. The published-build half is Part G |
| 11 | **Daniel's sync recovery** | 15 min, with Daniel | COLLABORATION.md "Check your build" on Daniel's computer, then "Recovery" below if his place holds the stale copy. Only after this is the shared place deployed to (RELEASE_BLOCKERS A4) |
| 12 | **Write it up** | 15 min | Each RELEASE.md checklist row's new status; the art director gets the **shot** screenshots (at most about 18 a review) |

Left for later on purpose: the 4-player 2v2 (RELEASE_BLOCKERS C1, needs about 10 GB free), a real phone (Part G2),
saves against a real DataStore (RELEASE_BLOCKERS C4) and everything on a published build (Part G).

## Checklist (run in Studio, real mouse and keyboard; record what you saw)

- [ ] `bash tools/Stamp.sh --verify` passes (or run `bash tools/Stamp.sh` first); Output shows
  `[Build] server … all N scripts present` and the same for the client.
- [ ] `tools/StudioCheck.luau` in Studio (command bar or MCP, edit mode) says **MATCH**: every script's source in
  Studio is the stamped build, nothing missing, old or disabled. On MISMATCH: `tools/SyncStudio.luau` in Studio, then
  `tools/SyncCheck.ps1` (or `lune run tools/SyncCheck`) for the file-by-file list, and see "Recovery". Run it right
  before every cloud save: a collaborator joining can change the place minutes after a good check.
- [ ] Fresh join: the loading screen ("Building the city"), the flight down the street, up the tower and over the deck,
  then POOL!, the season line and PLAY.
- [ ] Skip leaves out the flight. Play works with one click, and with Enter.
- [ ] After Play: the camera on your character, the mouse free, the 5 lobby buttons (Z B X C V) visible.
- [ ] Shop (C): all six tabs open; a buy asks to confirm first. Inventory (B): equip an owned item.
- [ ] Join a table (E): the countdown, the coin flip, RED and BLUE cards.
- [ ] Your turn opens the top-down view by itself: clock, both cards, power meter, spin ball, ability squares, tray,
  controls column; the cue in your equipped colours.
- [ ] Spin: the selector opens, the dot moves, the aim holds still while it's open, × closes it.
- [ ] A shot: the cinematic camera swings down and back up; the server log shows the shot (and the spin, if set).
- [ ] Ball in hand after a foul: the cue ball follows the mouse; a click puts it down.
- [ ] Use an ability (1 or 2): its big name, its effect on the table, the slot spent.
- [ ] The game ends: the end screen; Back to lobby or Rematch; the camera back on your character.
- [ ] Leave mid-game: "Leave and lose this game?"; the camera back on your character.
- [ ] No errors in Output during all of the above, apart from the known Studio DataStore message.
- [ ] Multiplayer changes: a 2-player Server & Clients run (CLAUDE.md "Testing").

## The release-candidate run

Written 2026-12-30 for the merged Production, UI and Mobile work, which has only been tested in Lune. One ordered run
that covers every Studio check the workers reported (docs/agents/*-REPORT.md; the task ids are in brackets). Do the parts in
order: part B and C, one PC session alone with Coach, cover the most. It adds to the checklist above, which still has to pass.

Write each result next to its line: OK, or what you saw. A failed line doesn't stop the run unless games can't finish.
New visuals also need an art-director review, so take a screenshot where a line says **shot**.

### A. Before Play

- [ ] A1. Nobody else is in the Team Create session, and both preflights pass with the same fingerprint (ARCHITECTURE
  "Deploy preflight").
- [ ] A2. Saves go to the test store: `Config.Debug.TestStore` is on. `Debug.Coach` is on. No flag needs changing.
- [ ] A3. Device Simulator off, window at 1920 x 1080, UI scale 100%. Keep Output open for the whole run: any new error is a
  failure, whatever part it's in.

### B. PC alone: the tutorial, lobby and panels

- [ ] B1. Skip the opening. In the tutorial room, press Skip the moment it appears: you're at the spawn, no Coach is left
  standing, no error [P7]. Do it in 3 sessions if you can, since it depends on timing.
- [ ] B2. Training → Pool and spin: the tips name PC keys (F, Space, click), and it can be finished. One ability lesson too
  [M8, P4].
- [ ] B3. Lobby row, level card and coins look as before at UI scale 80, 100 and 125% **shot** [U1].
- [ ] B4. Stand away from every table for 30 s: floor arrows point to the nearest open table, lie flat without flicker and
  march smoothly **shot**. They go when you reach the table, and when you join [U6].
- [ ] B5. Abilities (Z): the tooltip shows over a full and an empty loadout square and a mastery tag, points at it, stays on
  screen, and goes when you move off, scroll it away or close the panel **shot** [U4].
- [ ] B6. Filters in Abilities and Inventory (B) lighten on hover and mark the chosen one [U4].
- [ ] B7. Shop (C): "Nothing is for sale for Robux..." shows uncut on all 6 tabs at UI scale 80 and 125% [U4].
- [ ] B8. Settings (V): the UI scale slider and the toggles work. Set UI scale back to 100%.

### C. PC alone: games against Coach at Table1

Game 1, the table and the rules:

- [ ] C1. Join with E, press Leave, press E again at once: it's refused for about 1 s, then works [P2].
- [ ] C2. "Starting in 3" stays small. Coach shows as a drawn head on the coin flip and the top bar, not an empty square
  [U2, U7].
- [ ] C3. On your turn: aim, Space, pull, right-click cancel. No Lock, View, Cancel or Turn button on PC [M3, M5].
- [ ] C4. The spin card opens where it always did and the mouse drags the dot [M4].
- [ ] C5. The break shakes the picture for about 0.2 s and soft shots don't. The camera ends exactly where it was [U3].
- [ ] C6. First legal pot: "YOU'RE SOLIDS" or "YOU'RE STRIPES" **shot** [U2].
- [ ] C7. Scratch: "FOUL!" types on over the reason and fades at about 3 s **shot** [U2].
- [ ] C8. Let your clock run out: "TIME'S UP!" [U2]. Seen live 2027-01-01 at 812 x 623 (z_01). Where it sits is being
  reworked in M31.
- [ ] C9. Ball in hand comes when Coach fouls: the ball follows the mouse with its ticks round it, a click puts it down
  [M3, U3].
- [ ] C10. Press F while Coach plays: a cue is in your right hand, its butt just off the floor and not through your body as
  you walk **shot**. Coach has none while shooting. Reset your character: the cue comes back [U6].
- [ ] C11. On the 8: "CALL YOUR POCKET", and a click on a pocket moves the ring [U2, M3].
- [ ] C12. Finish the game. The result names who sank the 8 [U2]. Award ribbons sit two to a row, an odd one centred, and
  the whole card fits **shot** [U5].
- [ ] C13. Press Rematch (Coach always accepts) and finish again: the running score shows and the winner's number pops once
  **shot** [U5].
- [ ] C14. Back to lobby, then join Table1 again and finish a game: no running score [U5].

Game 2, abilities, with the Test panel's Give buttons:

- [ ] C15. Use any ability: a compact card (at most 420 x 72) under the top bar, clear of the felt, with your headshot; it
  goes as a pull starts, and sits under a banner if one is up **shot** [U2].
- [ ] C16. Freeze: ring and ice shards sit still round the ball, and go when it thaws **shot** [U3]. A target on the 8 is refused,
  and you can pick again.
- [ ] C17. Pocket Block, a corner and a side pocket: the lid covers the hole without flicker, and a ball resting against it stays
  visible **shot** [U3].
- [ ] C18. Oil Slick: reads as wet, with balls and shadows showing on it **shot** [U3]. Seen live 2027-01-01: placed, then
  a full-power shot across it, with 0 server errors.
- [ ] C19. Blast Ball: one burst, at the first hit only [U3].
- [ ] C20. Power Shot: flames on every shot of your turn, none on Coach's next [U3].
- [ ] C21. Keys 1 and 2, the preview under the mouse and right-click all work. For a Barrier (development), R and the wheel turn
  it [M5].
- [ ] C22. Settings: Screen shake off, then Reduced motion: neither shakes. With Reduced motion the big cards don't type
  on. Put both back [U2, U3].

Screens and sizes, during the same game:

- [ ] C23. Top bar, clock, meter, hints, tray and squares at UI scale 80, 100 and 125% **shot**. Known: at 125% the meter can cover
  the spin ball and its % [U1].
- [ ] C24. Shrink the window to 1100 x 580, late in a game with many balls down. At UI scale 80, 100 and 125% the tray stays
  clear of Leave and the hints **shot** [U7]. All 15 balls down is rare: note how many were.
- [ ] C25. Walk from one table to another: the tray follows the new table, and only one tray shows [U1].
- [ ] C26. In the Inventory, equip another cue between games. In the next game it's the one in your hand [U6].

### D. Phone, in the Device Simulator, landscape

Use an iPhone 8 first, then a 2400 x 1080 Android, then a phone with a notch. Coach plays again.

- [ ] D1. `Device.isTouch()` and `Device.isPhone()` are true; on a tablet `isPhone()` is false [M1].
- [ ] D2. Lobby buttons in two rows, clear of the thumbstick and jump button **shot** [U1]. Tap every one; open and close every
  panel; tap the Join prompt [M7].
- [ ] D3. The first tutorial by touch, the View step included, with tips that name touch controls. Then Training → Advanced
  [M8].
- [ ] D4. On your turn, View, Lock, the meter, the hints, the tray and the top bar don't overlap, the longest hint isn't cut
  off, and a refusal is readable **shot** [M3, U1].
- [ ] D5. Drag on empty felt aims. Drag back from the cue ball pulls, and letting go shoots [M3].
- [ ] D6. Lock, then pull from anywhere. Drag forward again and let go: no shot, still locked [M3].
- [ ] D7. Mid-pull: tap Lock with a second finger; open Roblox's menu; leave the view. None of them shoots [M3].
- [ ] D8. Pinch on the table: nothing jumps. A tap that wobbles still taps, and a touch a fingertip from the cue ball pulls
  [M3, M6].
- [ ] D9. Ball in hand: drag moves it, a tap puts it down, a tap picks it up, a drag from it shoots [M3].
- [ ] D10. On the 8, tap a pocket: the ring moves there and stays, and the aim doesn't move [M3].
- [ ] D11. Spin: the card fits beside Lock and the meter **shot**. The dot stops at the ring and snaps to the centre. A second finger
  does nothing. While it's open the felt neither aims nor pulls, and a tap off it closes it. The spin applies to the
  shot, then resets [M4].
- [ ] D12. Freeze: hold near a ball and slide to another; the ring follows, and lifting freezes that one. On the 8 it's refused.
  Pocket Block and Oil Slick the same way [M5].
- [ ] D13. Cancel, and tapping the square again, both back out without using the ability; then Lock is back. While choosing,
  no touch aims or shoots [M5].
- [ ] D14. Barrier (development): drag shows it, Turn turns it, lifting places it. Ratio: lifting near a ball marks it [M5].
- [ ] D15. The phone with a notch, then turned round: View, Lock, Cancel and Turn stay clear of the notch, the spin card, the
  thumbstick and the jump button. View works both ways, also when it isn't your turn **shot** [M9].
- [ ] D16. The UI scale slider at both ends: nothing leaves the screen or overlaps [U1].
- [ ] D17. Turn the simulator off: the PC layout is back, with no touch buttons [M1].

### E. Two players (Server & Clients, 2 players)

About 5.4 GB of memory has to be free first (RELEASE_BLOCKERS.md C1).

- [ ] E1. Each sees the other's hand cue between turns, in that player's equipped colours, and none on the shooter [U6].
- [ ] E2. Finish a game, both press Rematch, finish again: both screens show the same running score [U5].
- [ ] E3. One picks Back to lobby. Play each other again: no running score [U5].
- [ ] E4. The 8 in the wrong pocket: both screens name who sank it, and the right player wins [U2].
- [ ] E5. Both players' Coins and XP on the end screen match their Profile.
- [ ] E6. One leaves mid-game with the Leave button: the other wins, and there are no errors or leftover cues, arrows or trays.
- [ ] E7. One player clicks through a tutorial replay while the other watches from the lobby: nothing of the room shows on the
  other's screen, and both keep working after it closes.

### F. Three or four players

- [ ] F1. Three clients: two play and the third stands beside the table. The third's screen shows "... WINS!" with GAME OVER [U2].
- [ ] F2. A 2v2 with two long names on one side: both readable, clear of the ball icons and item strips **shot** [U7]. Studio's test
  names ("Player1") are short, so this needs real accounts on the private build.
- [ ] F3. The rest of the 4-player run is RELEASE_BLOCKERS.md C1.

### G. Only on a private published build

Studio can't test these: its test store forgets everything when the session ends.

- [ ] G1. Change the loadout, leave, and rejoin at once: the change is kept and Settings doesn't say "this session only" [P2].
- [ ] G2. A real phone: parts D4 to D13, and 30 fps or more.
- [ ] G3. The steps in RELEASE.md "The acceptance run", step 7.

## Recovery (a stale copy is in the place)

1. Don't save the place. `bash tools/Snapshot.sh` to keep the damaged `src/`.
2. Compare each changed file with history (see the 2026-12-21 recovery for the loop); anything not in git or a
   snapshot is someone's new work: ask before touching it.
3. `git checkout HEAD -- src`, then put back any uncommitted work from the newest good snapshot.
4. Check Studio against disk (Sync check above), run the checklist, then save the place to the cloud.
5. Tell whoever's computer pushed the old copy to update their folder (step 1 of "Before opening").
