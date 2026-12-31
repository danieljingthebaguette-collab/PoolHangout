# Release blockers

Everything that has to be settled before the public launch (provisionally Jan 15, 2027), worst first. Written 2026-12-25, last checked against the build 2026-12-30 (dev-shubhan 75ba549). The launch settings, in order, are in RELEASE.md "Release candidate". Each row says who unblocks it. When one is cleared, strike it here and update the doc that owns it.

## Must fix or decide

| # | Blocker | Why it blocks | Who | Where |
|---|---|---|---|---|
| 1 | No real session with 4 players since 2026-12-03: 2v2 with abilities, two tables paying at once. **No multiplayer session at all on the current build:** everything merged on 2026-12-30 came after the last one, so the 2-player run is due again too. That run passed 2026-12-27: a real Server & Clients session with light clients, covering Quick Play, E, the coin flip, breaks, ball in hand, spin and Infinite Spin (every ball matching on the server and both screens), legal and illegal 8s, a rematch with a fresh flip, Back to lobby, Find a match, a real Parry, Leave during a placement, timeouts, a disconnect mid-shot, and early forfeits paying the stayer 3, 3 and 2, then 0 for the 4th of the day; every payout matched the end screen and the record | Coach tests can't show multiplayer correctness. 2 clients run with about 5.4 GB available before Play (each test window is about 2.3-2.6 GB private; the session leaves about 1.1 GB), so 4 clients don't fit this PC beside the main Studio | Daniel or Shubhan: Test ▾ → Server & Clients → 4 players → Play, on a PC with about 10 GB available | ACCEPTANCE.md, PROGRESSION.md "Early forfeits, revised" |
| 2 | Friends playtest (Phase 3) and 4-friend playtest (Phase 4) | They're the "Done when" gates for items and the tables | Daniel | BUILD_PLAN Phases 3–4 |
| 3 | Age check, Maturity & Compliance Questionnaire, store page | Needed before anyone outside Team Create can play | Daniel | BUILD_PLAN Phase 3 |
| 4 | Music and final sounds | No sound picks yet (placeholders); copyright-safe free audio only | Daniel picks, Claude wires | BUILD_PLAN Phase 4 |
| 5 | Every economy amount, price, rarity and box chance | Placeholders; the economy shapes retention and fairness | Daniel | PROGRESSION.md, Config.Progress |
| 6 | Turning on `PersistRepeats` (saves `recent`, `daily.xp`, `daily.abandoned`) | Without it the repeat rule and the 3-a-day forfeit cap reset when a player changes servers. Saving new fields needs Daniel's OK (CLAUDE.md) | Daniel | PROGRESSION.md "Across servers" |
| 7 | A real-DataStore session-lock test in a separate test experience | Saves have only run against the in-memory test store; real records must never be used for tests | Daniel creates the experience | PROGRESSION.md "Testing saves without real data" |
| 8 | The shared Studio place isn't safe to deploy to: the same old 72-script copy has replaced its scripts six times, last on 2026-12-30, seconds after TheWinningDJ's Studio joined | The release has to be published from that place. Until the source is found it's not deployed to or saved, and Script Sync stays off for everyone | Daniel runs "Check your build" on his computer and approves the Rojo switch | COLLABORATION.md, SYNC_MIGRATION.md |
| 9 | A person has to check the game on a phone. The touch controls and the phone layout are built and pass their Lune specs, but nobody has seen them on a phone or in the Device Simulator | Most players are on phones, and the specs can't see Roblox's own input, readable text or frame rate. Phase 5 needs 30 shots and a full game with items at 30+ fps | Daniel or Shubhan: the Device Simulator first, then a real phone | MOBILE.md "To check in Studio", BUILD_PLAN Phase 5 |
| 10 | `Config.Debug.PhysicsTestLive` off, Coach only in the tutorial | Owner test tools must not reach public servers | Claude, at launch prep | CLAUDE.md "Before launch" |
| 11 | Client frame time on a real PC and phone with the city | Couldn't be measured in Studio (background windows held at 15 fps) | Daniel runs, Claude reads | BUILD_PLAN known issues (Rooftop) |
| 12 | The looks waiting on Daniel's OK: rooftop direction, Christmas, opening, premium materials and light, HUD on the kit, signs, Profile, end-screen rewards, 47 cosmetics; and from 2026-12-30 the phone layout, big-moment cards, item effects, award ribbons, floor arrows and hand cues | Visual design is Daniel's call | Daniel | STYLE.md, VISUAL_HANDOFF.md |
| 13 | `Tutorial.TestersOnly` is on | With `PhysicsTestLive` off, no new player gets the tutorial, and GAME_SPEC gives it to every new player | Daniel OKs the flow, then Claude turns it off | RELEASE.md, TUTORIAL.md |
| 14 | `Season.Theme` is "Christmas" and never changes by date | A Jan 15 launch would open with snow and a decorated fir | Daniel chooses, then Claude sets `"Standard"` | RELEASE.md, GAME_SPEC "The Christmas season" |
| 15 | The acceptance run on the final build | The work merged on 2026-12-30 has had only a short solo pass in Studio: the opening, the tutorial room and Skip, and a break against Coach, with no errors | Claude, with Daniel or Shubhan at the PC and phone | ACCEPTANCE.md "The release-candidate run" |

## Should settle before launch

| Item | Status | Where |
|---|---|---|
| The storyboard abilities (9) | Development prototypes, testers only, never in the reward pool; specs and numbers waiting on Daniel | ABILITIES.md |
| Vortex model | "turn" with `TurnRate` 1 runs in development; stress-tested 2026-12-26 at rates 1 and 3 by pockets, cushions, the rack and two at once: no trap, orbit, speed-up or time-cap hit. Strength is a playtest feel question | ABILITIES.md |
| Ratio | Split prototypes: fixed 70/30 (`"split"`) and a chosen share (`"variable"`, 0.2-0.8); the half never scores and goes when the shot ends. Which, and whether balls the half knocks in count, is Daniel's | ABILITIES.md |
| Spin at cushions (`Physics.SpinHits`) | A drawn ball gains energy off a cushion (1.4× its speed at 0.6 power; a real ball about 1.02×). `"rails"` fixes it and leaves every other shot unchanged; built and off, native fingerprint 592203427 matches. Switching changes the spin and side fingerprints: Daniel's OK | PHYSICS_SPIN.md |
| `PersistForfeits` (saves `daily.abandoned` only) | Server-hopping arranged forfeits earn 450 Coins/h with it off, 36 with it on; one optional field. Built and off, recommended. Since P15 (2026-12-31) those forfeits no longer earn free boxes | PROGRESSION.md |
| The P15 balance proposals (`FewShotsPay`, `TeamPots`, `LossBonus`, `NewPlayerGames`/`NewPlayerBonus`, `Boxes.FirstBoxAt`) | A run-out loser gets nothing today, 2v2 pays about 70% of 1v1, and a new player has about 300 Coins and one box after an hour. Built and off, simulated | PROGRESSION.md "Economy pass P15" |
| Analytics funnel for new players | Built with its hooks, off (`Config.Data.Analytics`). Waits on Daniel's OK, and can only be confirmed in a published game | RELEASE.md "Analytics" |
| Games against Coach count in the saved `stats.games` and `stats.wins` | A new player who wins the first tutorial opens a Profile showing 1 game and 1 win. Coins, XP and achievements aren't affected. The fix is two lines in Server/Progression, but it changes what's saved, so it waits on Daniel (recommended: don't count them) | PRODUCTION-REPORT.md, P4 |
| A rehearsed rollback | The steps are written, never tried. Daniel or the deployment owner runs them once on the private build before launch day | RELEASE.md "Rolling back" |
| Controls can stay on the wrong table if the followed table changes while the client starts up | Found by reading 2026-12-30, unlikely, not reproduced; the fix is a few lines in Client/Main.local | PRODUCTION-REPORT.md, P13 #1 |
| E can do nothing after a game until the last shooter steps towards the table | The fix is built and off (`Stance.StepOffInReach`): Daniel's OK on the feel | RELEASE.md, BUILD_PLAN known issues |
| Daniel's uncommitted Cue, Intro and ShotController edits | They exist only in Shubhan's working tree, with a backup copy, so a release built from git doesn't have them. Daniel says whether they go in before the freeze | COLLABORATION.md |
| XP by game length (`ScaleAll` on) and no daily XP cap | Recommended and on as a placeholder; caps built and off | PROGRESSION.md "XP and how often you play" |
| Early forfeit share (`AbandonShare` 0.5, 3 a day) | On as a placeholder | PROGRESSION.md |
| Spin calibration against recordings, and Stage G (the cue tip at the strike point) | Waiting on recordings and on Daniel's Cue.luau and ShotController.luau work | BUILD_PLAN Core spin |
| Custom winter-sunset skybox upload | Generated, not uploaded (asset uploads need approval) | BUILD_PLAN Status 2026-12-14 |
| The level card's dead zone was Roblox's player list | Fixed by moving the card clear of it (2026-12-25); check on a real client at 1366 × 768 and 1920 × 1080 | LevelCard.luau |

## Where each system stands (2026-12-30)

"Validated" means tested against the real code in Lune or a Studio server. "Partly" means automated or solo against
Coach, without the real multiplayer check the system needs.

| State | Systems |
|---|---|
| Built and validated | Physics with the rail-order fix (764 Lune tests; all six fingerprints match on a native Studio server after the fix, and Astra's rail-order case fouls there as in Lune, 2026-12-27), 8-ball rules, spin (Approach A), the five items, saves on the test store (session lock, rollback, failed saves, ledger), Coins with anti-farming and own-ball pots, the shop's server side |
| Built, partly validated | Leaving and takeovers, early-forfeit payouts, Parry, rematch, Find a match, Quick Play (2-player session on 2026-12-27, before the 2026-12-30 merges); the tutorial and Training (solo). Seen live solo on 2026-12-27: the shop's confirm step, refusals ("Already owned", "Need 220 more"), a box bought, opened and closed mid-reveal (the item kept), the Inventory's filters, set progress and equipping, and the cues yourTurn, foul, abilityActivated, defeat, purchase, equip and refused. Victory, parry, levelUp and achievement played in the 2-player session of 2026-12-27. 2026-12-27, solo: E joins after a forfeit, a defeat, Back to lobby and before the first game; the case that failed (E doing nothing after a game) was the camera facing away, fixed in TopDownView's leave (31f4b2b). Boxes: a double-click on Open opened one, Skip and Reduced motion start at the final card, a second Cue Box gave a different cue, Equip from the card took (Walnut cue and Retro balls seen in a game). The Profile opens from every corner of the level card and shows Coins |
| Built and merged 2026-12-30: tested in Lune, with only a short solo pass in Studio (#15) | Touch controls, the phone layout and the tutorial's touch tips; big-moment cards, the ability card, the item effects' final look, screen shake, tooltips, award ribbons and the rematch score, floor arrows, cues in players' hands; the join and ready cooldowns; analytics (off). ACCEPTANCE.md "The release-candidate run" covers them |
| Development only (testers) | The nine storyboard abilities, Vortex "turn", Ratio split and variable, Coach outside the tutorial, the test panel, Give buttons, light clients |
| Built, waiting on approval | `SpinHits "rails"`, `PersistRepeats`, `PersistForfeits`, `Ratio.HalfCountsForRail` false, every economy amount, every look in #12, the Rojo switch, the tutorial for everyone |
| Waiting on assets | Music, final sounds and ambience (#4), the winter skybox upload |
| Deferred by decision | Streaks, challenges, purchases, passes, gifting, BUILD_PLAN 2c and 3b |
| Release blocking | #1-#15 above |

## Not blockers (decided)

Streaks, challenges, purchases, paid rolls, passes and gifting stay off until decided (GAME_SPEC "Raised but not decided").
