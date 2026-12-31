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
3. In Studio, play once and look for the `build …` label top left (testers only) and the `[Build]` line in Output.
   - It should show the same id as the other computer.
   - No label, or a red "scripts MISSING", means the place holds a stale copy: stop, don't save, and follow
     "Recovery" below.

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

## Recovery (a stale copy is in the place)

1. Don't save the place. `bash tools/Snapshot.sh` to keep the damaged `src/`.
2. Compare each changed file with history (see the 2026-12-21 recovery for the loop); anything not in git or a
   snapshot is someone's new work: ask before touching it.
3. `git checkout HEAD -- src`, then put back any uncommitted work from the newest good snapshot.
4. Check Studio against disk (Sync check above), run the checklist, then save the place to the cloud.
5. Tell whoever's computer pushed the old copy to update their folder (step 1 of "Before opening").
