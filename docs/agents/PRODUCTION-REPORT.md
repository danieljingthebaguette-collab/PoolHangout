# Production report (Claude 4, branch launch-production)

Newest last. The lead reads this before merging (docs/PARALLEL_DEVELOPMENT.md "Reporting").

## P1 (#20) Release profile check: 8015857

- **Changed:** tests/release.spec.luau (new), docs/RELEASE.md (new). No Config value changed.
- **What it does:** `lune run tests/run release` passes in development; `lune run tests/run release RELEASE` fails
  today naming `Debug.PhysicsTestLive`, `Debug.Coach`, `Debug.TestCoins` and `Abilities.Dev`, all closed by the one
  flag `PhysicsTestLive`. It also scans `src/`: every Studio-only flag must be read behind `IsStudio()` (checked by
  removing one gate: it failed as it should), and any new `Config.Debug` key must be classified.
- **Checks:** 529 passed, 0 failed; selene 0; luau-lsp 0.
- **Studio check:** none. **Requests:** none.
- **Daniel:** `Tutorial.TestersOnly` has to go off for launch too, or no new player gets the tutorial.

## P2 (#21) Security pass since bf3063f: 218aef4

- **Changed:** Server/PlayerData, Server/Progression, docs/PROGRESSION.md; new tests/serverharness.luau (runs the real
  server modules in Lune on fakes and the test store) and tests/serverremotes.spec.luau (10 tests).
- **Fixed, each with a test that failed before the fix:**
  1. Rejoining the same server while the leaving save was still under way loaded the older copy (75 Coins lost in the test).
  2. A server closing while a player was loading left their record locked, so their next session couldn't save for up to 15 min.
  3. Every loadout change was its own DataStore write: 20 equips made 20 writes, enough for a few players to use up a
     server's requests. Now it's saved with the autosave and on leaving, like cosmetics.
  4. A returning player whose record couldn't load was treated as new and sent into the tutorial.
- **Checks:** 539 passed, 0 failed; selene 0; luau-lsp 0. No physics file touched.
- **Studio check:** join, change the loadout, leave, rejoin at once: the loadout is kept and saving is on.
- **Daniel:** none.
- **Requests (lead's files, both low priority):**
  1. `Server/TableService`, joining and leaving has no limit: pressing E then Leave over and over calls off a table's
     start and banners everyone each time. Beside `lastPlay`, add `local lastLeft: { [Player]: number } = {}` (cleared on
     PlayerRemoving); in the `LeaveTable` handler set `lastLeft[player] = os.clock()` after `unjoin(player)`; in the
     prompt's `Triggered` handler and `PlayRequest`, return while
     `os.clock() - (lastLeft[player] or -math.huge) < Config.Join.PlayCooldown`.
  2. `Server/PhysicsTest`: `ClientReady` → `announce` has no limit, while TableService's handler for the same remote
     does. Add the same `Config.Join.ReadyCooldown` check per player. It only runs with the test mode on.

### Every remote a client can send

Read in full on 2026-12-30. "Harness" means tests/serverremotes.spec sends it nonsense and too-fast requests.

| Remote | Who may, and when | Arguments | Rate | Verdict |
|---|---|---|---|---|
| RequestShot | this turn's shooter, balls at rest, no ability pending | direction and power finite and in range, called pocket exists and is open, spin within MaxOffset, cue spot legal | RequestCooldown | OK |
| AimUpdate | the shooter, balls at rest | readAim: types, finite, in range | RelayMinGap | OK, display only |
| UseItem | the shooter with the clock running | slot whole 1-2, target checked with the lock-outs | UseCooldown | OK |
| ActivateAbility, PlaceAbility | as UseItem, and a tester or the ability course while DevOnly is on | slot; point finite, snapped by the server | ActivateCooldown | OK |
| CancelAbility | the shooter with one pending, same gate | none | ActivateCooldown | OK |
| GiveItem | a tester; outside Studio only when every other seat is Coach | a known item name | none | OK, closed by the release flag |
| Rematch | a player still in a decided game | boolean | one vote a game | OK |
| PlayRequest | not at a table or in the tutorial | string up to 16 long, a mode or a real table | PlayCooldown | OK |
| LeaveTable | anyone | none | none | Low: request 1 |
| ClientReady | anyone | none | ReadyCooldown in TableService, none in PhysicsTest | Low: request 2 |
| Tutorial | anyone; each event checked against their room and course | string from a fixed list | EventCooldown, ReplayCooldown | OK |
| SaveSettings | record loaded | rebuilt field by field, clamped | SaveCooldown | OK, harness |
| EquipLoadout | record loaded, not at a table | list of owned live ids, no repeats, 1 to Slots | RequestCooldown | Fixed (3), harness |
| UnlockAbility | record loaded, enough Coins | known id, not owned | RequestCooldown | OK, harness. No request id: a second one is refused as already owned |
| RollAbility | record loaded, enough Coins, policy allows | none | RequestCooldown | OK. No request id, so two sends past the cooldown are two rolls, each paid for |
| EquipCosmetic | record loaded | known kind, owned live id of that kind | RequestCooldown | OK, harness |
| BuyCosmetic, BuyBox, OpenBox | record loaded; Coins, offer or box held | ids checked, request id 8-64 plain characters | RequestCooldown | OK, harness: a repeat does nothing |
| SeenCosmetics | record loaded | first 64 entries only | none | OK: no save, only clears marks |
| PlayEmote | an owned emote equipped | none | EmoteCooldown | OK |
| TestCoins | a tester, and only a record that can't reach real saves | none | RequestCooldown | OK, harness |
| DevCosmetics | Studio only, test store only | each action checked | none | OK, harness |
| TestRack, TestShoot, TestTune, TestPrint | a tester | numbers finite, in the slider's range | none | OK. In a published server the owner's sliders change every table's physics, real games included, until the release flag is off |

Boxes don't check PolicyService as rolls do. Neither is paid for with Robux, so nothing is wrong today; if a paid path
is ever added, boxes need the same check first.

## P3: save and economy correctness (1a1a836)

- **Files:** tests/economy.spec.luau (new, 13 tests), docs/PROGRESSION.md.
- **Covered now:** boxes never give an owned item at any roll; the daily shop changes exactly at midnight UTC and refuses
  yesterday's offer; a game pays once and is saved; a failed payment save is written by the next autosave; a second live
  server never overwrites; the half share for early forfeits, 3 a day, the leaver nothing; `PersistForfeits` off and on
  across servers; the repeat rule either side of `QualitySeconds`; the daily cap across servers; the free box; Coach pays
  nothing. No bug found. Session lock and rollback were already covered by savestore.spec.
- **EconomySim** rerun on today's rules, all 12 profiles and 13 presets (PROGRESSION.md "Every profile, rerun
  2026-12-30"). The full run is too slow for one go, so it ran one profile at a time in a scratch copy of the tool that
  takes a profile number; the rules and numbers were the repo's.
- **Finding:** arranged forfeits while hopping servers earn 450 Coins an hour and every cosmetic in 5.4 h, about three
  times faster than real play. `PersistForfeits` cuts that to 36 and changes no honest profile.
- **Corrected in the doc:** the ability-unlock times were from before the 26 extra cosmetics (casual's first unlock is
  4.8 h, not 3.1 h).
- **Checks:** 560 passed, 0 failed with P4 in the tree; selene 0; luau-lsp 0.
- **Studio check:** none. **Requests:** none.
- **Daniel:** turn on `PersistForfeits` before launch? It saves one optional field. Recommended.

## P4: analytics funnel, off (8c5e17f)

- **Files:** src/Server/Analytics.luau (new), Config.Data.Analytics = false, tests/analytics.spec.luau (new, 8 tests),
  tests/serverharness.luau, tests/release.spec.luau (prints the flag as an open choice). What it counts: RELEASE.md
  "Analytics".
- **Nothing calls it yet.** Until request 1 below, it does nothing even with the flag on.
- **Checks:** 560 passed, 0 failed; selene 0; luau-lsp 0. Tested with a fake AnalyticsService: Roblox takes events only
  from published games, so the real service is untested.
- **Studio check:** after the requests, a normal join, tutorial and game show no new errors (nothing is sent from Studio).
- **Requests (lead's files).** All are server-side; no client hook is needed. In TableService and TutorialService add
  `local Analytics = require(script.Parent.Analytics)`.
  1. `Main.server.luau`, after `require(script.Parent.Cosmetics).start()`: `require(script.Parent.Analytics).start()`
  2. `TableService.startMatch`, after `matches[tableModel] = match` (rematches come through here too):
     ```lua
     local people: { Player } = {}
     for _, seat in players do
     	if seat:IsA("Player") then
     		table.insert(people, seat)
     	end
     end
     Analytics.gameStarted(people)
     ```
  3. `TutorialService.feed`, right after `Tutorial.advance`:
     `if not room.replay then Analytics.tutorialStep(room.player, "pool", room.state.index - 1) end`
  4. `TutorialService.feed`, in the "finish" action beside `Progression.tutorialDone(room.player, true)` (`close` isn't
     called there): `Analytics.tutorialEnded(room.player, "pool", true)`
  5. `TutorialService.feedAbility`, right after `AbilityTutorial.advance`:
     `if not room.replay then Analytics.tutorialStep(room.player, "abilities", room.ability.index - 1) end`
  6. `TutorialService.close`, first line inside `if finished ~= nil and not room.replay then`:
     `Analytics.tutorialEnded(player, room.course, finished)`
  7. `Shared/BuildInfo`: restamp (one new script). ARCHITECTURE "Saving and analytics" and BUILD_PLAN's Analytics task
     can point to RELEASE.md "Analytics".
- **Bug found, not fixed (needs a decision):** games against Coach count in the saved `stats.games` and `stats.wins`
  (`Server/Progression`, `paid`). A new player who wins the first tutorial would open their Profile to "1 game finished",
  1 win, 100%. Coins, XP and achievements aren't affected. The fix is `if not finished.bot then` around those two
  counts. I left it because it changes what's saved. The funnel avoids it by using `stats.realGames`.
- **Daniel:** turn analytics on for launch? And should a tutorial win count as a win on the Profile (recommended: no)?

## P5: release runbook

- **Files:** docs/RELEASE.md: every CLAUDE.md "Before launch" and BUILD_PLAN Phase 6 item with who and when it's done, the
  acceptance run, launch day, rollback, analytics. Roblox's release, restart and analytics rules were read from its docs
  on 2026-12-30. None of the steps has been rehearsed.
- **Checks:** docs only since P4's run. **Studio check:** none.
- **Proposed RELEASE_BLOCKERS.md changes (the lead merges):**
  - #3: add "Reaching under-16s also needs a 48-hour Roblox review, so apply well before opening to all ages".
  - #8: "four so far" is now six (COLLABORATION.md); the Rojo tools are built, the switch isn't made.
  - #10: add "`lune run tests/run release RELEASE` must pass; one flag does it (RELEASE.md)".
  - New row under "Must fix or decide": "`Tutorial.TestersOnly` is on: with `PhysicsTestLive` off, no new player gets the
    tutorial | GAME_SPEC gives it to every new player | Daniel OKs the flow | RELEASE.md".
  - `PersistForfeits` row: add "rerun 2026-12-30: 450 → 36, no honest profile changes".
  - New rows under "Should settle": "Analytics funnel: built and off, waits on Daniel and the hooks (P4 above)"; "Tutorial
    win counts on the Profile (P4 above)"; "A rehearsed rollback on the private build (RELEASE.md)".
- **Daniel:** the choices in RELEASE.md; publishing stays Daniel's.

## P6: RELEASE_BLOCKERS.md updated

- **Files:** docs/RELEASE_BLOCKERS.md. Every P5 proposal is in: #3, #8, #10, a new #13 (`Tutorial.TestersOnly`), the
  `PersistForfeits` rerun, and rows for analytics, Coach games in the saved stats, and a rehearsed rollback. Also #9: the touch and
  phone code is merged, but nobody has seen it in Studio or on a phone. Each row keeps who unblocks it.
- **Checks:** docs only. **Studio check:** none. **Requests:** none. **Daniel:** the rows naming Daniel.

## P7: server leak and cleanup audit

- **Read:** all of src/Server, for every per-player and per-table table, connection and timer.
- **Fixed, in Server/Progression,** with tests/servercleanup.spec.luau (3 tests; with the fixes switched off, two fail):
  1. The repeat list and daily counters kept an entry for every player the server ever paid. They're now dropped once the
     player has gone, their games are out of the 30-minute window and the day is over. Not sooner, so rejoining still can't
     reset the repeat rule (the third test).
  2. A player who left while Roblox was answering the policy question was kept for the server's life.
- **Requests for the lead's files,** worst first. All found by reading; none reproduced:
  1. `TutorialService.luau:566` and `:646`: `spawnCoach` calls `CreateHumanoidModelFromDescription`, which can yield. If
     the player leaves or skips meanwhile, `tidy` has already run with no Coach to remove, so Coach is left standing and
     a game starts on a removed table. After line 566: `if room.ending then coach:Destroy() return end`, before
     `room.coach = coach`. The same after line 646. (`TableService:399` already guards its own call.)
  2. `Balls.luau`, `Balls.rack`: no guard for a removed table, so it writes `resting` for it, then errors on
     `parts[tableModel]`. Add the first lines of `Balls.place`: `if not parts[tableModel] then return end`.
  3. `Match.luau`, `Match.destroy`: `match.clock` isn't cleared, so Coach's aim loop (the `while match.clock == clock` in
     `botTurn`) keeps sending aim for up to a few seconds after the game is gone. Add `match.clock = nil` after
     `match.closed = true`. The clock's own timer is harmless: `timeOut` returns once a game has ended.
  4. `Main.server.luau:28`: the CharacterRemoving clean-up is connected only through PlayerAdded, so it misses anyone
     already in when Main starts. Loop over `Players:GetPlayers()` as well.
  5. `TableService.luau:298`: `unjoin`'s comment now sits above `lastLeft`. Wording only.
- **Clean:** PlayerData, Cosmetics, Analytics, TestStore, PhysicsTest, RooftopGuard, TableBuilder's cut cache (at most 64),
  Match's connections, TableService's per-player tables, and the tutorial room's `tidy` apart from request 1.
- **Checks:** 683 passed, 0 failed; selene 0; luau-lsp 0. **Studio check:** join, skip the tutorial the instant the room
  appears, several times: no Coach is left standing and Output shows no error. **Daniel:** nothing.
- **Lead:** `Shared/BuildInfo` needs a restamp, since a script's source changed (no new script).

## P8: read-only review of the merged UI and Mobile client code

- **Read:** PhoneHud, Shake, FloorArrows, HandCues, TouchControls, Device, BigMoment, Panel's tooltip, ItemEffects, Tray, Hints,
  Headshot and UiScale in the parts that connect or run each frame; the frame loops of AbilityInput, ShotController and
  TopDownView. By reading only: nothing was profiled, so the costs below are counts, not milliseconds.
- **No high-severity finding, and no connection that stacks up in normal play.**

| Severity | Where | What | Suggested fix |
|---|---|---|---|
| Medium | FloorArrows:119-139 | While arrows show, every frame does up to 6 raycasts, builds up to 7 tables and writes 12 parts' CFrame, Color, Transparency and Parent. It runs for anyone idle in the lobby, phones included | Raycast on the 0.5 s pick and keep the floor height; set Color and Parent only when they change |
| Medium | Tray:69-71 | `build` connects its three followers and shows its box, then waits for the balls with no limit. If that table goes first (a tutorial room closing), it never returns, so Hud never gets the function that removes it: an empty tray and 3 followers stay | Find the balls before making the box, with a timeout, and return an empty function if they never come |
| Low | ItemEffects:656-657 | `drawn[tableModel]` gets a table even when clearing, and is never removed, so each tutorial room that closes leaves one entry on every screen | At the end of `show`: `if next(now) == nil then drawn[tableModel] = nil end` |
| Low, older than the merge | TableView:59, 63 | `applied` (one per table) and `spins` (16 ball parts per table) aren't cleared when a tutorial room goes | Clear both on the model's `Destroying` |
| Low | HandCues:129-131 | A turn message whose table is nil on this screen is dropped. If the message ending a game arrives that way, its players keep their cues here | In `refresh`, drop games whose model has no Parent |
| Low | ShotController:614 | Picking a pocket builds the whole table layout every frame | `Geometry.cached`, as AimIndicator does; also lines 334 and 347 |
| Low | TopDownView:271-287 | `framing` now works out the reserves every frame while the view is on, with two GetInsetArea calls (it was once per table) | Fine unless a phone profile shows it; then recompute on Device.changed, UiScale and viewport changes |
| Low | AbilityInput:317-347 | Writes the use bar's text, size, scale and position every frame, even hidden | Return early when nothing shows and nothing did last frame |
| Low | UiScale:15 | `scales` drops a destroyed item only when the scale changes, so each table switch leaves one dead UIScale (the tray's) | Remove it in `setFactor(item, nil)`, which Tray already calls |

- **Clean:** Shake (bound only during a shake, and unbinds itself), TouchControls (`destroy` disconnects everything and removes its
  placer; per-frame calls only write changes, apart from Lock's text), Device and PhoneHud (the one camera connection is
  replaced; every follower but Tray's lives as long as the HUD, and Tray unfollows), BigMoment and the tooltip (their frame
  loop ends with the card), the flames (stop on settle, turn change or when the ball goes), HandCues' loop (work every 0.5 s).
- **Checks:** none needed, no code changed. **Studio check:** a MicroProfiler look at the lobby with arrows showing, on a phone.
- **Requests:** the table above, for the owners. **Daniel:** nothing.

## P9: the release-candidate run

- **Files:** docs/ACCEPTANCE.md, "The release-candidate run": A before Play, B and C one PC session with Coach, D the Device
  Simulator, E two players, F three or four, G a private published build. Each line names the task it came from.
- **Changed from the reports:** U1's DeviceStub step is gone, since the real Device is wired in (55b7690). Long 2v2 names need real accounts.
  Leaving and rejoining needs a published build, since Studio's test store lasts one session.
- **Checks:** docs only. **Studio check:** the run itself; none of it has been done. **Requests:** none. **Daniel:** nothing.

## P10: review of the lead's server and shared changes since bf405fb

- **Read** at dev-shubhan 524ba32: Match, TableService, TutorialService, PhysicsTest, Balls, Main.server, Rules/Tutorial,
  Rules/AbilityTutorial, ShotStance and Remotes, with the code they call. Line numbers are from that branch.
- **No high-severity finding.** Nothing trusts a client more than before, and I found no way for these changes to pay twice.

| # | Severity | Where | What | Fix |
|---|---|---|---|---|
| 1 | Low (first filed as Medium; harm overstated, see P12) | TutorialService:417-428, Match:875 | Winning the pool course's 8 leaves the match running for 4 s, so `shoot` goes on to `finish` and the player gets the normal end screen. Coach always votes for a rematch, so pressing either Rematch or Back to lobby closes the match, whose `onEnd` closes the room: back to the spawn, and no ability course until they next join. Found by reading, not run | In `feed`, before the delay: `if room.match then Match.destroy(room.match) room.match = nil end`. `startAbilities` already handles a missing match, and `shoot` returns once a match has ended. Check live that the closing tip still shows |
| 2 | Medium | TableService:298-303, 580 | The Leave cooldown (1 s) is shorter than the countdown (3 s), so one player can still press E, wait, and Leave for ever, and the other never gets a game. My P2 proposal was too weak | Have `unjoin` return `calledOff`, and only then make that player wait longer, about 10 s, in its own Config number. An ordinary Leave keeps 1 s |
| 3 | Low | Match:875 | The result can name the wrong player. In 2v2, if the shooter presses Leave while the 8 rolls, `seatName(match, shotSeat)` gives their teammate (checked: `Leaving.shooterSeat(1, {left, in, in, in}, 4)` is 3). If someone takes a leaver's seat mid-shot, it gives the taker | `{Seat.name(player)}`: `player` is who shot |
| 4 | Low, flag off | ShotStance:52, 56 | `math.clamp` errors if `reach` is under `halfX + clear`. Today that's 11.119 against 11.1, so 0.02 studs to spare: a `PromptDistance` of 11.9 or a `ReachMargin` of 0.6 breaks it when a shooter steps off past an end rail. Checked: it throws with 0.5 less reach | Clamp to `math.max(reach, halfX + clear)`, and the same for `halfY`. Do it before `StepOffInReach` goes on |
| 5 | Low, testers only | PhysicsTest:66-73 | A ClientReady inside the cooldown is dropped. The client sends another each time it follows a new table, so a tester who changes tables quickly can miss the test mode's ball-in-hand state. TableService answers late instead of dropping | Copy TableService's `lateReady` |
| 6 | Low, analytics off | TableService:255-262 | `gameStarted` is told about the owner's Coach games, though it expects none with Coach. The owner would count as a new player starting a game | Call it only if `#people == #players` |
| 7 | Low | TableService:513-521 | Play pressed within 1 s of Leave does nothing and says nothing | For `justLeft`, answer `Remotes.PlayRequest:FireClient(player, "One moment, then try again.")` |
| 8 | Nit | Match:1553 | The comment says it stops the shot clock's loop. The clock is one delayed call, and it already checked `ended` | "Stops Coach's aim loop" |

- **Checked and fine:** both Coach guards; clearing `match.clock` in `destroy` (every timer compares it with its own token);
  `Balls.rack`'s guard; the character clean-up loop; `lastLeft` and `lastReady` are cleared when a player leaves; every tip
  message sends `touchTip` in the 6th place, and steps without one fall back to the PC tip; replays send no analytics; Find
  a match uses Rematch, not Leave, so the new cooldown doesn't block it.
- **Checks:** read-only; the parts of #3 and #4 marked "checked" ran on a copy of dev-shubhan. **Studio check:** win the first
  tutorial's 8 and press Back to lobby on the end screen (#1).
- **Requests:** the table. **Daniel:** nothing.

## P11: RELEASE.md, "Release candidate"

- **Files:** docs/RELEASE.md: the decisions to get, what flips and in which order, what stays, and who does each last step. No
  Config change.
- **Found while listing them:** `Season.Theme` never changes by date, so a Jan 15 launch would still be Christmas.
- **Checks:** docs only. **Studio check:** none. **Requests:** none.
- **Daniel:** the eight rows in step 1. Only `PhysicsTestLive` always flips.

## P12: specs for the P10 fixes, on the real table modules

- **Files:** tests/servertables.spec.luau (new, 4 specs), tests/serverworld.luau (new: fake instances, characters and tables),
  tests/serverharness.luau (`tables` option: runs the real Match, Balls, TableService and TutorialService; its `task.wait` now
  returns the time waited, like Roblox's; `Disconnect` now disconnects).
- **(a)** A Leave that calls a start off keeps that player off tables at 9.9 s and lets them on at 10.1 s, and the other
  player stays joined. A plain Leave: off at 0.9 s, on at 1.1 s.
- **(b)** The harness can drive the tutorial. The spec plays the whole pool course through the shot remote, with the balls
  lined up by hand for each pot. After the legal 8: no `GameOver`, no game listening for shots, then the ability course starts
  in the same room.
- **(c)** Five Play presses in half a second just after a Leave get one refusal and no seat.
- **Against 6f8f1a8:** (a), (b) and (c) fail. The plain-Leave spec passes there too, since that rule didn't change.
- **Correction to P10 #1: I overstated it.** I said either end-screen button would close the room and lose the ability course.
  Run on 6f8f1a8, that doesn't happen: TableService passes votes only to the lodge's own tables, so the buttons did nothing
  and the ability course started as normal. The real fault was only a stray end screen over the tutorial. The fix is still right.
- **Not covered:** what the screens draw, real character movement, and Roblox's own prompt range.
- **Checks:** 758 passed, 0 failed; selene and luau-lsp clean. **Studio check:** the closing tip still shows after the
  tutorial's 8. **Requests:** none. **Daniel:** nothing.

## P13: review of the client code merged 2026-12-30, and RELEASE_BLOCKERS refreshed

- **Read** at dev-shubhan 75ba549: Swap, Hud, Tray, FloorArrows, PhoneHud, TouchControls, TouchLayout, AbilityInput,
  TopDownView's reserves, ShotController's touch branches, and what they call (TouchGesture, OpenTable, UiScale, Device,
  PhoneLayout, ActiveTable, Main.local). Everything below was found by reading; none of it was run or seen.
- **No high-severity finding, no leak and no stacked connection.**

| # | Severity | Where | What | Fix | Owner |
|---|---|---|---|---|---|
| 1 | Medium: unlikely, but it breaks the controls. Older, and U12's wait widens it | Main.local:70-84 | `ActiveTable.get()` is read, then `ShotController.start` and `Hud.start` can wait (PlayerModule, PlayerGui, and by touch PhoneHud's wait of up to 5 s), and only then is `ActiveTable.onChanged` connected. If the followed table changes in between, nobody hears it. The controls stay on the old table, and joining the new one changes nothing, since ActiveTable already follows it | Name the handler, connect it, then call it once if `ActiveTable.get() ~= tableModel` | Lead |
| 2 | Low | TopDownView:286-290 | Away from phones, the notch is added at the sides but not at the bottom. On a tablet with a home bar the hints sit above the bar, so the table can come closer to them than intended | Add `math.max(viewport.Y - safe.Max.Y, 0)` to the last value. It's 0 on a PC. A phone's band already has it | Lead |
| 3 | Low | PhoneHud:91-100 | If the screen's size takes over 5 s, the HUD corrects itself later, but panels built once keep PC-sized buttons | Accept it: a rare case with a mild result | UI |
| 4 | Low, development only | AbilityInput:391 | Ratio's marker runs on the player's screen and the client sends where it stopped, so an altered client always hits the sweet spot. It's the one thing here a client decides | Before Ratio leaves `DevOnly`, have the server time the marker, with an allowance for lag | Lead |
| 5 | Nit | AbilityInput:342-356 | The use bar's size and place are worked out every frame at a table, even with nothing showing | Do it only while `holder.Visible` | Mobile |
| 6 | Nit | TopDownView:274, Device:43 | `safeArea()` asks Roblox for two insets on each call, at least once a frame in the top-down view | Keep the last answer in Device and refresh it in `check` | Mobile |
| 7 | Nit | TouchControls:114 | Cancel shows while an ability's use bar fills, when it does nothing | Hide or dim it until placing starts | Mobile |

- **Checked and fine:** Swap takes down a late build at once, and Tray disconnects everything it made. FloorArrows reuses its
  parts, remembers the floor and does almost nothing while hidden. TouchControls' `destroy` undoes its two listeners, three
  connections and four buttons. View is hidden during the opening like every other screen. A finger is dropped when the
  turn, view, menu, table or device changes. Shots, targets and placements are still only requests to the server.
- **Doc:** MOBILE.md's audit still says two draws rebuild the table layout; c952d08 fixed both (Mobile).
- **RELEASE_BLOCKERS.md:** refreshed against this build. New: the Christmas look on Jan 15, the client start-up gap (#1), the
  shared place not being safe to deploy to, Daniel's uncommitted edits, and the step-off flag. Mobile is now "built, needs a person".
- **Checks:** read-only and docs. **Studio check:** none new. **Daniel:** nothing beyond the blockers list.

## P14: the slow Lune run

- **The hang doesn't reproduce, and I don't think it was one.** Nothing loops for ever: the next run without a limit passed
  all 764 in 104 s, and today the same specs took 75 s. The PC had 1.4 GB of memory free then, with other sessions running,
  so load is the likely cause; I didn't measure it directly. The runner prints almost nothing until the end, so slow looks stuck.
- **Why it grew:** five spec files are over 80% of the run, and four of them were added or extended on Dec 25 and 26.
- **Seconds per file,** old and new specs run in turn on the same PC, two full runs each:

| File | Before | After |
|---|---|---|
| ratiocombos | 17.8, 17.6 | 14.2, 14.0 |
| combos | 15.4, 15.2 | 9.1, 9.2 |
| games | 13.3, 13.2 | 13.3, 13.2 (not changed) |
| spinenergy | 10.3, 10.2 | 7.1, 7.2 |
| placements | 5.7, 5.6 | 3.9, 3.9 |
| jawpocket, pocketblock, physics, collisionorder | 9.7, 9.9 | 9.5, 9.6 (not changed) |
| **Whole run, 68 files** | **75.2, 74.7** | **60.2, 60.3** |
| **`lune run tests/runall`** (new) | | **22.2** (4 at a time), 38.3 (2), 20.7 (6) |

- **What changed. No sweep is smaller:** every seed, shot, power and spin is still there.
  - combos: spin combinations simulated a repeat shot and threw the result away; that's gone. The plain comparison shot only
    runs when the launch speed alone doesn't already prove the bound.
  - combos and ratiocombos: the "same twice" repeat now runs in one go instead of step by step, so it also proves that how a
    shot is stepped doesn't matter.
  - spinenergy: a shot without spin has its energy checked in "slip" mode, and "rails" and "capped" must then play exactly the
    same shot. That's stricter than before. Shots are built once, and resting balls are skipped.
  - placements: the vortex stress test built an error message for every ball on every step; now only on a failure.
- **They still catch what they caught.** I planted 11 bugs in copies of Simulate, one at a time, and ran the old and new version
  of all four files on each. Every test that failed before still fails, and one test catches one more bug. Ten of the bugs are
  caught by these files. The other, a missing Spring Pad speed cap, was missed by both versions; springpad.spec catches it.
- **tests/runall.luau (new):** each file in its own process, `JOBS` at a time (default 4). A file with no summary counts as a
  failure, and it exits 1 on any failure (checked with a broken spec). physics runs alone, last, because one of its tests
  requires a break to simulate in under 50 ms.
- **Requests for the lead:** `.claude/hooks/check.sh:56` can call `lune run tests/runall`. `tests/run` is unchanged and still
  takes a filter.
- **Daniel:** nothing. **Studio check:** none.
