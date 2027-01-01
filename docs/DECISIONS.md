# Decisions for Daniel

Every choice still waiting on Daniel, in one place (P20b, 2027-01-01, from dev-shubhan b29e1f3). Release blockers
come first. Each row gives:

- the choice, and the option Claude recommends;
- what the game does today, and what the yes would change;
- why, and what could go wrong;
- who approves, and whether the public launch waits on it.

"Daniel" means Daniel alone: gameplay, looks, money, saved data and publishing. "Shubhan" means Daniel or Shubhan,
for technical work (CLAUDE.md "Who approves what").

**Stamp the release candidate from a clean worktree.** `tools/Stamp.sh` adds "+N" to the build id for N uncommitted
files under src/, and the release gate (`lune run tests/releasegate`) blocks on it. The lead's tree always holds
Daniel's three uncommitted files (Cue, Intro, ShotController), so stamp the RC in a worktree with none (P23, checked in
launch-production's).

**How to approve.** Answer each row with yes, no or a different value. Daniel answers every row marked Daniel;
Shubhan can answer the technical ones (CLAUDE.md "Who approves what"). Then the lead applies every approved flip from
"Approve in one line" (below section 2) in one commit. That commit also updates the specs listed for each flip, the
ones that pin today's default, and runs `bash tools/RC.sh` on the result. Nothing in that table is applied yet: every
flag is still as committed.

When a row is decided, write the answer in the doc named in its row, flip the flag in its own commit
(RELEASE.md "Release candidate", step 2), and delete the row here.

Sources:
- BUILD_PLAN Status ("Waiting on Daniel")
- GAME_SPEC's "waiting on Daniel's OK" marks
- RELEASE_BLOCKERS.md and RELEASE.md
- PROGRESSION.md, ABILITIES.md, TUTORIAL.md, MOBILE.md, STYLE.md, VISUAL_HANDOFF.md and AUDIO.md
- the Config flags that are off pending approval

## 1. These block the public launch

| # | Decision | Recommended | Now | If yes | Why | Risk | Who |
|---|---|---|---|---|---|---|---|
| 1 | The tutorial for every new player (`Tutorial.TestersOnly`) | Approve the flow (TUTORIAL.md "Decisions for Daniel", 6 questions), then set it to `false` | `true`: only testers get it, so once `PhysicsTestLive` is off **no new player gets a tutorial** | Every first join plays the short pool course and the 200% Shot lesson, then the lodge | GAME_SPEC gives it to every new player; without it, nothing teaches aiming, the pull or abilities | Its looks and pacing have only been checked by us, solo. A stuck step would hit every new player (Skip always works) | Daniel |
| 2 | The season (`Season.Theme`) | `"Standard"` for a January 15 launch | `"Christmas"`, and it **never switches by date** | No snow, fir, garlands or lights | A mid-January launch with a Christmas tree looks stale | None: Standard puts back exactly the plain rooftop (checked live) | Daniel |
| 3 | The owner test tools off (`Debug.PhysicsTestLive`) | `false` at launch prep, as the last flip | `true`: the owner gets the test panel, Give buttons and Coach on a published server | Coach only plays in the tutorial, and no test tool reaches a public server | CLAUDE.md "Before launch" | Nothing can be tested on a published server afterwards, so finish that testing first. Studio testing is unaffected | Daniel says go, Claude flips it |
| 4 | Every economy amount: Coins per game, prices, rarities, box chances, achievement Coins, the starters, loadout size | Approve today's placeholders as the launch numbers, then tune from playtests | Placeholders (Config.Progress). Everything is owned in about 7-10 hours | The same numbers, now final | They shape retention and fairness, and they're hard to lower after launch without upsetting players | Too generous and players run out of things to get; too stingy and they leave | Daniel |
| 5 | The early-forfeit share (`Coins.AbandonShare` 0.5, 3 a day) | Keep it | On, as a placeholder: the player who stayed gets half a finished game's Coins and XP, with no win bonus | Keep as is | Leaving can't deny the opponent everything; arranged forfeits earn 36 Coins an hour (with `PersistForfeits` on) | Without `PersistForfeits`, hopping servers resets the 3-a-day cap | Daniel |
| 6 | Saving the forfeit cap across servers (`Coins.PersistForfeits`) | Yes, after row 8's test | `false` | One optional saved field, `daily.abandoned`; the 3-a-day cap survives changing servers | Arranged forfeits while hopping servers: 450 → 36 Coins an hour | It changes what's saved (CLAUDE.md: Daniel), and it's only tested on the in-memory store so far | Daniel |
| 7 | Saving the repeat rule across servers (`Coins.PersistRepeats`) | Yes, after row 8's test (it also covers row 6) | `false`: the "same opponent again" rule resets on a new server | Saves `recent` (at most 30 entries), `daily.xp` and `daily.abandoned` | Friends farming each other by hopping servers | Bigger records, and a new save format to migrate. Same test as row 6 | Daniel |
| 8 | A real-DataStore session-lock test | Make a separate private test experience for it | Saves have only run on the in-memory test store | One real-DataStore run of the session lock, rollback and failed saves | Real records must never be used for tests, and rows 6 and 7 wait on it | None if it's a separate experience | Daniel creates the experience |
| 9 | The look of the rooftop (it replaces the lodge in GAME_SPEC and STYLE.md) | Approve the rooftop | The sunset rooftop over the city is what the place shows; the lodge is kept in ServerStorage | GAME_SPEC's arena becomes the rooftop | Built out, reviewed by the art director and much richer than the lodge | A direction change this late would cost the rest of the look work | Daniel |
| 10 | The premium environment (`Environment.Look`) | `"Premium"`: real materials on the deck and the wood, a flat felt, the golden-hour light | `"Premium"` | Keep it, or `"Standard"` for the painted look stored in the place | The art director prefers it; it costs about +0.1 ms GPU and +12 MB of texture memory | It breaks STYLE.md's matte painted rule; the low-poly props now look cheapest next to it | Daniel |
| 11 | The other looks waiting on an OK | Approve them as first looks, with the art director's top fixes | Built, reviewed once or more, and live in the build | They become the look of record in STYLE.md | Visual design is Daniel's call (RELEASE_BLOCKERS #12) | Changing one later is a small task each | Daniel |
| 12 | Music and final sounds | Pick free, properly licensed clips; Claude wires them (AUDIO.md) | Placeholder sounds, no music | A full sound pass | A launch with placeholder sounds feels unfinished | Only copyright-safe free audio; each clip needs inserting in Studio | Daniel picks, Claude wires |
| 13 | The Studio sync: switch to Rojo, one way from git to Studio (SYNC_MIGRATION.md) | Switch, after Daniel runs "Check your build" on his computer | Script Sync off; the shared place has received the same old 72-script copy six times, last 2026-12-30 | Studio only gets what's in git | The release has to be published from that place, and today it isn't safe to deploy to | A new workflow for both of you; a rollback plan is written | Daniel |

Row 11's looks:
- the opening, the HUD on the kit, the table signs, the Profile and the end screen's rewards;
- the 47 cosmetics, the box opening, the big-moment cards, the item effects, the award ribbons, the floor arrows and
  the cues in hands;
- the coin flip and the Quick Play panel;
- the phone layout and Next up;
- the wrong-ball warning, the red and blue rings at players' feet, the soft-green "your balls" rings, and the table
  prototype (step 2b).

## 2. Settle before launch (not blocking)

| # | Decision | Recommended | Now | If yes | Why | Risk | Who | Blocks |
|---|---|---|---|---|---|---|---|---|
| 14 | Daniel's uncommitted Cue, Intro and ShotController edits | Say in or out before the freeze (Jan 8) | They exist only in Shubhan's working tree (backed up), so a build from git leaves them out | If in: committed and tested like any change. If out: kept aside | The release has to be one frozen commit | Left undecided, the launch build silently leaves them out | Daniel | no |
| 15 | Stage G: the cue tip at the chosen spin point | Yes, after row 14 | The cue strikes the centre whatever spin is set; the patch is ready (PoolHangout-Validation/spin/stageG) | GAME_SPEC's "The 3D cue strikes at the chosen point" | The spin shows on the cue | It touches Cue.luau and ShotController.luau, which hold row 14's edits | Daniel | no |
| 16 | Spin at cushions (`Physics.SpinHits`) | `"rails"` | `"slip"`: a drawn ball comes off a cushion up to 1.4× faster at 0.6 power (a real ball about 1.02×) | A drawn ball stops gaining energy at cushions; no other shot changes | A physics defect players can feel on draw shots | New NativeCheck fingerprints, matched in Lune and on a native Studio server | Daniel | no |
| 17 | Spin strength (`StrikeSpin` 1.5) and calibration | Calibrate against 8 Ball Duels recordings | Full topspin speeds the cue ball up to ×1.37 | Numbers measured from clips | Spin is stronger than a real ball's | Needs Daniel's recordings | Daniel records, Claude measures | no |
| 18 | E after a game (`Stance.StepOffInReach`) | Yes, once the PRODUCTION-REPORT P10 #4 fix is in | `false`: the last shooter can step off out of the prompt's reach, so E does nothing until they step in | They step off within reach | A confusing moment after every game | It changes where the shooter ends up (the feel) | Daniel | no |
| 19 | The phone pull from the aim line (`Touch.LineReach` 32) | Keep it on | On: a touch on the aim line ahead of the ball that moves straight back starts a pull, so a shot off the near rail reaches full power without Lock | Keep it, or 0 for the old rule | GAME_SPEC step 6a; near-rail shots were hard by touch | Untested on a real phone (RELEASE_BLOCKERS #9) | Daniel, on the feel | no |
| 20 | Games against Coach in the Profile's games and wins | Don't count them | A new player who wins the tutorial's game has "1 game, 1 win" | Coach games skip `stats.games`/`wins` | The Profile shows only real games | It changes what's saved (two lines in Server/Progression) | Daniel | no |
| 21 | New-player analytics (`Data.Analytics`) | Yes | `false` | The funnel from join to the second game | Where new players quit; launch day's data can't be recovered later | Only confirmable in a published game | Daniel | no |
| 22 | XP by game length (`Xp.ScaleAll`) with no daily cap (`Xp.DailyCap` 0) | Keep: scaled on, caps off | On, as a placeholder | Keep | A daily cap hits a skilled player as hard as an alt; length scaling slows alts (37 → 29 levels in 10 h) | An alt still levels up by hopping servers until row 7 | Daniel | no |
| 23 | Paying a loser who played a full game (`Coins.FewShotsPay`, `LossBonus`) | Yes to FewShotsPay; LossBonus small or 0 | Off: a loser who got few shots because of a run-out gets nothing | A real-length game pays everyone present | Being run out shouldn't pay zero | Slightly more Coins overall (simulated in PROGRESSION.md "Economy pass P15") | Daniel | no |
| 24 | Team pots in 2v2 (`Coins.TeamPots`) | Yes | Off: 2v2 pays about 70% of 1v1 | Each player counts their side's pots | 2v2 shouldn't pay less for the same game | More Coins in 2v2 | Daniel | no |
| 25 | A welcome bonus (`Coins.NewPlayerGames`, `NewPlayerBonus`) | Yes, small (e.g. 3 games) | 0: a new player has about 300 Coins and one box after an hour | Extra Coins on the first few paid games, explained on the end screen | A faster first unlock | More Coins early; a farm target only with alts | Daniel | no |
| 26 | An early first box (`Boxes.FirstBoxAt`) | Yes, at 2 | 0: the first free box comes after `GamesPerBox` real games | One early box, then the usual schedule; Next up counts it right | A reward in the first session | One more box per player, once | Daniel | no |
| 27 | The storyboard's 9 abilities (`Abilities.DevOnly`) | Keep them testers-only at launch, approving them one at a time after | On: development prototypes for testers, never in the reward pool | An approved one joins the shop and loadouts | Each needs Daniel's spec and numbers (ABILITIES.md) | Off by mistake, every player would get unreleased abilities | Daniel | no |
| 28 | Vortex's model (`Vortex.Model` "turn", `TurnRate` 1) | "turn" | "turn" in development: it bends balls about 2 ball widths at any power | Replaces the spec's "slow" model in ABILITIES.md | "slow" only bent slow balls; stress-tested with no traps or orbits | A feel question for playtests | Daniel | no |
| 29 | Ratio (`Ratio.Mode` "split", `HalfCountsForRail` false) | "split" at 70/30, with the half never counting for the rail rule | A fixed split prototype; a variable one is built too | The ability's final rule | The spec's extra balls mid-game were ruled out | Only reachable through row 27's abilities | Daniel | no |
| 30 | The winter skybox upload | Yes, if Christmas stays in any season | Generated and checked locally, not uploaded; the overhead sky is still Roblox's blue | Fills `Theme.Winter.Skybox` | The art director's top remaining environment fix | An asset upload needs Daniel's OK | Daniel | no |
| 31 | Other environment assets (VISUAL_HANDOFF.md 2026-12-28) | Yes to the oak deck and walnut rail MaterialVariants | Roblox's WoodPlanks and Wood | Custom matte textures | WoodPlanks repeats visibly from the opening's camera | Uploads, and texture memory on phones | Daniel | no |
| 32 | Animation timings (`Theme.Motion`) | Approve as a first look | Card spring 0.24 s, count-ups 0.8 s, press 94%, staggered rows; all instant with Reduced motion | The motion of record in STYLE.md | A cohesive feel across menus | None: each number is in Theme | Daniel | no |
| 33 | Saving "reduced flashing" | Yes | Session only: it resets on every join | A new setting kept in the player's saved settings | A player who needs it shouldn't have to set it every time (photosensitivity) | A saved-data change (CLAUDE.md: Daniel) | Daniel | no |
| 34 | Rarity colours (VISUAL_HANDOFF.md) | Tan `#C2927B` for Uncommon | Uncommon green sits next to mint (equipped, the main action) | Uncommon reads differently from "equipped" | Clearer at a glance | None | Daniel | no |
| 35 | The sound setting split into effects and interface | Keep one slider until the sound pass | One "sound" slider | Two sliders | Only matters once there are real sounds | None | Daniel | no |
| 36 | The opening's POOL! font (Luckiest Guy, retired by STYLE.md) | Use the kit's font, as the art director suggests | Luckiest Guy on the logo only | The kit's font | STYLE.md retired Luckiest Guy | None | Daniel | no |
| 37 | The cinematic camera without slow motion (`Camera.Shot.SlowMotion` false) | Keep it off | Balls drawn at their real speed (Shubhan, 2026-12-22) | GAME_SPEC's Cinematic loses its slow start | Easing back to full speed made slowing balls look as if they sped up | None | Daniel | no |
| 38 | The Style Box's colour | Move it away from Epic's purple, toward a colour no rarity uses | Its body is 170, 80, 160 (Theme, about line 2545), close to Epic's 186, 104, 240 | A Style Box no longer looks like an Epic item on the shop shelf | Rarity colours should mean one thing; a purple box reads as "Epic inside" | None: a Theme colour | Daniel | no |
| 39 | Saying that the listed odds are rounded | Yes: a short "Chances are rounded" under each box's chances | Chances show to one decimal (CosmeticShop.luau:267, `%.1f`); the exact weights are in Config and PROGRESSION.md | A player can't read a rounded 0.1% as a promise | Roblox requires the odds of random items to be shown; honest rounding avoids disputes. The sums were checked in P22 | None | Daniel | no |
| 40 | The end screen's buttons below the fold | Approve UI's fix (U30) once it lands, after a look at 1366×768 | On small screens Rematch, Back to lobby and Find a match can sit under the rewards, out of sight | The buttons always show without scrolling | A player who can't find Rematch leaves the table | None; UI owns it | Daniel (the look) | no |
| 41 | The payoff of a Rare or Epic box reveal (U29) | Approve UI's stronger reveal for Rare and Epic once it lands, if it stays within the "no near-miss, no pressure" rules | Every rarity gets nearly the same reveal | A Rare or Epic lands with more ceremony | Rewards should feel rewarding; the chances stay as listed | A reveal that teases a miss would break the rules in CLAUDE.md and PROGRESSION.md | Daniel | no |
| 42 | The premium look's rails and the floor under the table | The art director's: painted rails, and a flatter, darker floor under each table, so the felt wins | Realistic wood grain on the rails and a busy photo-stone court under the tables (`Config.Environment.Look` "Premium") | The table reads as one painted object and the felt is the calmest, brightest thing in view | STYLE.md's Never list: "realistic wood grain next to flat painted colour" | None to gameplay: looks only, and Standard is untouched | Daniel | no |
| 43 | The Aurora Cue's rainbow gradient | The art director's: keep cosmetics to two palette tones | The Aurora Cue is a rainbow gradient | The rainbow stays the one sign of a full ability bar with both slots taken | STYLE.md keeps the rainbow for the full bar; a rainbow cue blurs that signal | A placeholder cosmetic's look changes | Daniel | no |

## Approve in one line

The exact change that carries out each row's recommendation, at f3c3779 (P25, 2027-01-01). Each flip was applied
alone to a scratch copy of that commit's tree (`git archive`, never a worktree), and the specs named were run with
`lune run tests/run <word>`, one filter at a time. Key to the verdicts:
- **PASS**: every spec named passes with the flip.
- **PASS, update specs**: the flip works, but the specs named pin today's default (an "off until Daniel agrees"
  check, or an off-state baseline in the same test). They fail until the approving commit updates them. No spec
  failed for any other reason.
- **needs work**: not a flip; the task to do is given.
- **no code**: nothing to change but the docs.

A "keep" answer changes nothing.

| # | Change | Verified |
|---|---|---|
| 1 | `Config.luau:789 Tutorial.TestersOnly true → false` | PASS: tutorial 23, servertables 4, release 5, abilitytutorial 8 |
| 2 | `Config.luau:656 Season.Theme "Christmas" → "Standard"` | PASS: christmaslayout 5, release 5, config 5 |
| 3 | `Config.luau:1054 Debug.PhysicsTestLive true → false` (the last flip) | PASS: release 5, testinput 3, fixtures 5, servertables 4, serverremotes 13. Rows 1-3 applied together: releasegate's PhysicsTestLive and Coach BLOCKs clear, leaving only DANIEL lines (and BuildInfo, which only a real stamp fixes) |
| 4 | no code: approve the placeholders in `Config.Progress` as they stand | no code |
| 5 | no code: keep `Config.luau:945 Coins.AbandonShare 0.5` | no code |
| 6 | `Config.luau:949 Coins.PersistForfeits false → true`, after row 8 | PASS, update specs: economy "an early forfeit…" (asserts `daily.abandoned` is never saved); savestore 18, savedata 5, release 5 |
| 7 | `Config.luau:963 Coins.PersistRepeats false → true`, after row 8 | PASS, update specs: economy "an early forfeit…" and "the forfeit cap resets on a new server…" (both assume nothing is saved); savestore, savedata and release pass |
| 8 | needs work: a separate private test experience with real DataStores, then one run of the session lock, rollback and failed saves (PROGRESSION.md) | needs work (Daniel makes the experience) |
| 9 | no code: approve the rooftop; GAME_SPEC's arena and STYLE.md's setting get rewritten to match | no code |
| 10 | no code: keep `Config.luau:653 Environment.Look "Premium"` | no code |
| 11 | no code: approve the looks; STYLE.md records them | no code |
| 12 | needs work: Daniel picks licensed clips, then a sound pass wires them (AUDIO.md) | needs work |
| 13 | needs work: the Rojo migration (SYNC_MIGRATION.md), after Daniel's "Check your build" | needs work |
| 14 | needs work: commit Daniel's Cue, Intro and ShotController edits, or discard them (COLLABORATION.md) | needs work |
| 15 | needs work: apply `PoolHangout-Validation/spin/stageG` after row 14 | needs work |
| 16 | `Config.luau:57 Physics.SpinHits "slip" → "rails"` | PASS: spin 31, physics 36, railorder 4, combos 18. NativeCheck's spin, side spin, placements and enhancers fingerprints change (to 1718548093, 302646100, 372546816, 1321276697; 829713278 and 592203427 unchanged), so `tools/RC.sh`'s `EXPECTED` needs the new ones and a native Studio server has to match them (awaiting Studio validation) |
| 17 | needs work: calibrate `Config.luau:45 Spin.StrikeSpin 1.5` against recordings | needs work (recordings) |
| 18 | `Config.luau:748 Stance.StepOffInReach false → true`, after the P10 #4 fix | PASS, update specs: stepoffreach "the flag is off until Daniel OKs the feel"; stance 7, servertables 4 pass |
| 19 | no code: keep `Config.luau:1098 Touch.LineReach 32` | no code |
| 20 | needs work: skip `stats.games`/`wins` for Coach games in Server/Progression, with a spec | needs work |
| 21 | `Config.luau:1029 Data.Analytics false → true` | PASS, update specs: analytics "analytics is off until Daniel agrees"; release 5 passes |
| 22 | no code: keep `Config.luau:929 Xp.ScaleAll true` and `:931 Xp.DailyCap 0` | no code |
| 23 | `Config.luau:968 Coins.FewShotsPay false → true` (`LossBonus` stays 0) | PASS, update specs: balance's "every proposal is off by default", "FewShotsPay: off…" and "LossBonus…" (off-state baselines); economy 16, goals 11 pass |
| 24 | `Config.luau:970 Coins.TeamPots false → true` | PASS, update specs: balance's "every proposal…", "TeamPots: off…", "LossBonus…" and "NewPlayerBonus…" (baselines in own pots); economy, goals pass |
| 25 | `Config.luau:972 Coins.NewPlayerGames 0 → 3` and `:973 NewPlayerBonus 0 → 10` | 972: PASS, update specs (balance "every proposal is off by default"); 973 alone: PASS (balance 6, economy 16, goals 11) |
| 26 | `Config.luau:1006 Boxes.FirstBoxAt 0 → 2` | PASS, update specs: economy "a free box comes with every GamesPerBox-th…", goals "a brand-new record…" and "box: paid games since…", cosmetics "free boxes come every GamesPerBox…" (all assume the plain schedule); boxedge 11 passes |
| 27 | no code: keep `Config.luau:151 Abilities.DevOnly true` | no code |
| 28 | no code: keep `Config.luau:216 Vortex.Model "turn"`, `:217 TurnRate 1` | no code |
| 29 | `Config.luau:275 Ratio.HalfCountsForRail true → false` (`:267 Mode "split"` stays). Row 29 reads "false" for today, but the commit has `true` | PASS: ratiocombos 8, combos 18 |
| 30 | needs work: upload the winter skybox (Daniel), then fill `Theme.luau:1005 Winter.Skybox` | needs work |
| 31 | needs work: upload the MaterialVariants (Daniel), then wire them | needs work |
| 32 | no code: keep `Theme.luau:675 Motion` | no code |
| 33 | needs work: a `reducedFlashing` field in SaveData's settings (a saved-data change), with savedata specs | needs work |
| 34 | `Theme.luau:457 Rarity.Uncommon Color3.fromRGB(86, 196, 120) → Color3.fromRGB(194, 146, 123)` (`#C2927B`); `:465 RarityText.Uncommon` should follow with a dark tan at 4.5:1 | PASS: revealcontrast 1, kitcards 2, cosmetics 15, accessibility 4. The dark text tan still needs picking (needs work) |
| 35 | no code: keep one sound slider | no code |
| 36 | `Theme.luau:30 DisplayFont Font.fromEnum(Enum.Font.LuckiestGuy) → Font.new(Font.fromEnum(Enum.Font.RobotoCondensed).Family, Enum.FontWeight.Bold)` (used only by Intro.luau, which stays untouched) | PASS: intropath 5, config 5, accessibility 4; awaiting a Studio look at the logo |
| 37 | no code: keep `Config.luau:349 Camera.Shot.SlowMotion false` | no code |
| 38 | needs work: pick a Style Box colour no rarity uses for `Theme.luau:2546 Body` (and its trim) | needs work (a look) |
| 39 | needs work: a "Chances are rounded" line under the chances (CosmeticShop.luau:267, UI's file) | needs work (UI) |
| 40 | needs work: UI's U30 | needs work (UI) |
| 41 | needs work: UI's U29 | needs work (UI) |
| 42 | needs work: painted rails and a flatter, darker floor under the tables in `Theme.Premium` / Client/PremiumLook | needs work (a look) |
| 43 | needs work: a two-tone Aurora Cue at `Theme.luau:2273` and `:3131` | needs work (a look) |

Tally: 16 flips over 15 rows, each tested alone.
- 8 pass as they are: rows 1, 2, 3, 16, 25's bonus, 29, 34 and 36.
- 8 work but need their pinned specs updated in the approving commit: rows 6, 7, 18, 21, 23, 24, 25's games and 26.
- None fail for any other reason.
- 16 rows need work, and 12 are no code.

## 3. Not decisions, but only Daniel can do them

- The age check and the Maturity & Compliance Questionnaire, and the store page's name, description, icon and
  thumbnails (BUILD_PLAN Phase 3 and Phase 6).
- The friends playtests: 2 friends for Phase 3, then 4 friends for Phase 4 (RELEASE_BLOCKERS #2), and a real 4-player
  Server & Clients session on a PC with about 10 GB free (#1).
- A real phone: the Device Simulator first, then 30 shots and a full game at 30+ fps (#9).
- The server size of 24 players and voice chat, in Game Settings (BUILD_PLAN Phase 4).
- `Lighting.Technology` set to Future in Properties; scripts can't set it.
- Publishing. The place stays Private until Daniel launches it.
