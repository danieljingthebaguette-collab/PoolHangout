# Decisions for Daniel

Every choice still waiting on Daniel, in three groups (P26, 2027-01-01, from dev-shubhan 3ac4c9b). The one-page form
to answer them is docs/DANIEL_APPROVAL.md. Row numbers never change, since other docs and `tests/releasegate` cite them.

- **A. Mandatory for launch:** the public launch can't happen until each is answered. Each says why.
- **B. Recommended defaults:** one yes approves every recommendation in the group at once; any row can be answered
  separately instead.
- **C. Optional:** visual preferences and things that can wait until after launch.

"Daniel" means Daniel alone: gameplay, looks, money, saved data and publishing. "Shubhan" means Daniel or Shubhan,
for technical work (CLAUDE.md "Who approves what").

**How to approve.** Daniel answers the A rows one by one and B with one yes or no, and C only if he wants to.
Shubhan can answer the technical rows. The lead then applies every approved change in one commit. Each row's
Change column gives that change, with the specs that pin today's default to be updated in the same commit, and the
commit is checked with `bash tools/RC.sh` and `bash tools/RCProd.sh`. Nothing is applied yet: every flag is as
committed.

**Stamp the release candidate from a clean worktree.** `tools/Stamp.sh` adds "+N" to the build id for N uncommitted
files under src/, and the release gate blocks on it. `tools/RC.sh` and `tools/RCProd.sh` make that clean worktree
themselves (RELEASE.md "Release candidate", step 2).

**How Change was checked** (P25, 2027-01-01): each flip applied alone to a scratch copy of the commit's tree, with its
specs run one filter at a time.
- **PASS**: every spec named passes.
- **PASS, update specs**: the flip works, but the specs named pin today's default (an "off until Daniel agrees")
  check or an off-state baseline). They fail until the approving commit updates them. None failed for any other reason.
- **needs work**: not a flip; the task to do is given.
- **no code**: nothing to change but the docs.

## Recommended configuration

What the game would launch with if Daniel says yes to every recommendation below. Activated by nothing yet.

| Area | Recommended | Rows |
|---|---|---|
| Economy | Today's placeholder Coins, prices, rarities and box chances as the launch numbers. The early-forfeit half share stays (3 a day). A loser who played a full game is paid (`FewShotsPay` on, `LossBonus` 0). 2v2 players count their side's pots (`TeamPots` on). A welcome bonus of 10 Coins on the first 3 paid games. A first free box after 2 games. The forfeit cap and repeat rule are saved across servers once the real-DataStore test passes | 4-7, 23-26 |
| Progression | XP scales with game length, with no daily or soft cap. Achievements and mastery stay on with their placeholder amounts. Games against Coach don't count on the Profile. The starters stay Power Shot, Freeze and Oil Slick, with a loadout of 3 | 4, 20, 22 |
| Mobile shot controls | The aim-line pull stays on (`Touch.LineReach` 32), so a shot off the near rail reaches full power without Lock. 44 px touch targets stay as built | 19 |
| Premium environment | `"Premium"` stays. Later: painted rails and a darker, flatter floor under each table (C) | 10, 42 |
| Seasonal theme | `"Standard"` for the January launch | 2 |
| Animation timings | `Theme.Motion` as built (card spring 0.24 s, count-ups 0.8 s, all instant with Reduced motion). The cinematic camera stays without slow motion | 32, 37 |
| Accessibility | Reduced motion as built. The reduced-flashing setting is saved, not session-only. The end screen's buttons always show (U30). The shop says its odds are rounded | 33, 39, 40 |
| Cosmetic direction | Cosmetics keep to two palette tones, so the rainbow means a full ability bar. The Style Box moves away from Epic's purple. Rare and Epic reveals get more ceremony, with no near-miss (C) | 38, 41, 43 |
| Production flags | `Debug.PhysicsTestLive` false, always and last. `Tutorial.TestersOnly` false. `Data.Analytics` true. `Physics.SpinHits` "rails". `Ratio.HalfCountsForRail` false. `Stance.StepOffInReach` true once its fix is in. `Abilities.DevOnly`, `Debug.TestStore` and `Vortex.Model "turn"` stay as they are. `tools/RCProd.sh` checks the production flag set today: every step passes, 0 BLOCK | 1, 3, 16, 18, 21, 27-29 |

## A. Mandatory for launch

### Safety

| # | Decision | Recommended | Why launch waits on it | Now | Change (checked) | Why / risk | Who |
|---|---|---|---|---|---|---|---|
| 3 | The owner test tools off (`Debug.PhysicsTestLive`) | `false` at launch prep, as the last flip | Until it's off, the owner's test panel, Give buttons, test Coins and Coach work on every published server. | `true`: the owner gets the test panel, Give buttons and Coach on a published server | `Config.luau:1054 Debug.PhysicsTestLive true → false` (the last flip) — PASS: release 5, testinput 3, fixtures 5, servertables 4, serverremotes 13. Rows 1-3 applied together: releasegate's PhysicsTestLive and Coach BLOCKs clear, leaving only DANIEL lines (and BuildInfo, which only a real stamp fixes) | If yes: Coach only plays in the tutorial, and no test tool reaches a public server. Why: CLAUDE.md "Before launch". Risk: Nothing can be tested on a published server afterwards, so finish that testing first. Studio testing is unaffected | Daniel says go, Claude flips it |
| 8 | A real-DataStore session-lock test | Make a separate private test experience for it | Every launch player's Coins and items will be saved, and the session lock, rollback and failed-save handling have only ever run on the in-memory test store. | Saves have only run on the in-memory test store | needs work: a separate private test experience with real DataStores, then one run of the session lock, rollback and failed saves (PROGRESSION.md) — needs work (Daniel makes the experience) | If yes: One real-DataStore run of the session lock, rollback and failed saves. Why: Real records must never be used for tests, and rows 6 and 7 wait on it. Risk: None if it's a separate experience | Daniel creates the experience |
| 14 | Daniel's uncommitted Cue, Intro and ShotController edits | Say in or out before the freeze (Jan 8) | A build from git leaves these edits out, and the release stamp has to come from a tree without uncommitted files, so they must be committed or dropped first. | They exist only in Shubhan's working tree (backed up), so a build from git leaves them out | needs work: commit Daniel's Cue, Intro and ShotController edits, or discard them (COLLABORATION.md) — needs work | If yes: If in: committed and tested like any change. If out: kept aside. Why: The release has to be one frozen commit. Risk: Left undecided, the launch build silently leaves them out | Daniel |
| 13 | The Studio sync: switch to Rojo, one way from git to Studio (SYNC_MIGRATION.md) | Switch, after Daniel runs "Check your build" on his computer | The shared place has been overwritten with an old copy of the scripts six times, so the launch build can't be trusted to be the tested commit until the sync is one-way. | Script Sync off; the shared place has received the same old 72-script copy six times, last 2026-12-30 | needs work: the Rojo migration (SYNC_MIGRATION.md), after Daniel's "Check your build" — needs work | If yes: Studio only gets what's in git. Why: The release has to be published from that place, and today it isn't safe to deploy to. Risk: A new workflow for both of you; a rollback plan is written | Daniel |
| 44 | Rights to every asset id (releasegate's list: 22 ids, in Theme and Config) | Confirm each is free, properly licensed or our own upload | Releasegate lists every asset id the build loads, and the game can't go public until each one is confirmed free, licensed or our own. | Unconfirmed | no code: confirm the list `lune run tests/releasegate` prints — no code | Roblox moderation and copyright. Risk: A taken-down asset breaks a screen | Daniel |

### What every new player gets

| # | Decision | Recommended | Why launch waits on it | Now | Change (checked) | Why / risk | Who |
|---|---|---|---|---|---|---|---|
| 1 | The tutorial for every new player (`Tutorial.TestersOnly`) | Approve the flow (TUTORIAL.md "Decisions for Daniel", 6 questions), then set it to `false` | With it on, once the test tools are off no new player gets a tutorial, and nothing else teaches aiming, the pull or abilities. | `true`: only testers get it, so once `PhysicsTestLive` is off **no new player gets a tutorial** | `Config.luau:789 Tutorial.TestersOnly true → false` — PASS: tutorial 23, servertables 4, release 5, abilitytutorial 8 | If yes: Every first join plays the short pool course and the 200% Shot lesson, then the lodge. Why: GAME_SPEC gives it to every new player; without it, nothing teaches aiming, the pull or abilities. Risk: Its looks and pacing have only been checked by us, solo. A stuck step would hit every new player (Skip always works) | Daniel |
| 4 | Every economy amount: Coins per game, prices, rarities, box chances, achievement Coins, the starters, loadout size | Approve today's placeholders as the launch numbers, then tune from playtests | Every Coin a player earns and every price they pay at launch comes from these numbers, and they are hard to lower once players have them. | Placeholders (Config.Progress). Everything is owned in about 7-10 hours | no code: approve the placeholders in `Config.Progress` as they stand — no code | If yes: The same numbers, now final. Why: They shape retention and fairness, and they're hard to lower after launch without upsetting players. Risk: Too generous and players run out of things to get; too stingy and they leave | Daniel |
| 2 | The season (`Season.Theme`) | `"Standard"` for a January 15 launch | The season never switches by date, so without an answer a mid-January launch ships the Christmas look. | `"Christmas"`, and it **never switches by date** | `Config.luau:656 Season.Theme "Christmas" → "Standard"` — PASS: christmaslayout 5, release 5, config 5 | If yes: No snow, fir, garlands or lights. Why: A mid-January launch with a Christmas tree looks stale. Risk: None: Standard puts back exactly the plain rooftop (checked live) | Daniel |
| 12 | Music and final sounds | Pick free, properly licensed clips; Claude wires them (AUDIO.md) | The build ships placeholder sounds and no music, and every clip at launch must be one Daniel picked and has the rights to. | Placeholder sounds, no music | needs work: Daniel picks licensed clips, then a sound pass wires them (AUDIO.md) — needs work | If yes: A full sound pass. Why: A launch with placeholder sounds feels unfinished. Risk: Only copyright-safe free audio; each clip needs inserting in Studio | Daniel picks, Claude wires |

### The look (Daniel decides visual design)

| # | Decision | Recommended | Why launch waits on it | Now | Change (checked) | Why / risk | Who |
|---|---|---|---|---|---|---|---|
| 9 | The look of the rooftop (it replaces the lodge in GAME_SPEC and STYLE.md) | Approve the rooftop | GAME_SPEC still describes the lodge, and the rooftop is what every player would see. | The sunset rooftop over the city is what the place shows; the lodge is kept in ServerStorage | no code: approve the rooftop; GAME_SPEC's arena and STYLE.md's setting get rewritten to match — no code | If yes: GAME_SPEC's arena becomes the rooftop. Why: Built out, reviewed by the art director and much richer than the lodge. Risk: A direction change this late would cost the rest of the look work | Daniel |
| 10 | The premium environment (`Environment.Look`) | `"Premium"`: real materials on the deck and the wood, a flat felt, the golden-hour light | It decides which of two looks every player sees at launch. | `"Premium"` | no code: keep `Config.luau:653 Environment.Look "Premium"` — no code | If yes: Keep it, or `"Standard"` for the painted look stored in the place. Why: The art director prefers it; it costs about +0.1 ms GPU and +12 MB of texture memory. Risk: It breaks STYLE.md's matte painted rule; the low-poly props now look cheapest next to it | Daniel |
| 11 | The other looks waiting on an OK | Approve them as first looks, with the art director's top fixes | These are live in the build, and none has Daniel's OK as the look of record. | Built, reviewed once or more, and live in the build | no code: approve the looks; STYLE.md records them — no code | If yes: They become the look of record in STYLE.md. Why: Visual design is Daniel's call (DANIEL_APPROVAL A10). Risk: Changing one later is a small task each | Daniel |

Row 11's looks:
- the opening, the HUD on the kit, the table signs, the Profile and the end screen's rewards;
- the 47 cosmetics, the box opening, the big-moment cards, the item effects, the award ribbons, the floor arrows and
  the cues in hands;
- the coin flip and the Quick Play panel;
- the phone layout and Next up;
- the wrong-ball warning, the red and blue rings at players' feet, the soft-green "your balls" rings, and the table
  prototype (step 2b).

## B. Recommended defaults, approved together

One yes approves the Recommended column of every row here. Rows 6 and 7 wait on A's row 8, row 15 on row 14, and row 18 on its fix (PRODUCTION-REPORT P10 #4).

### Economy and progression

| # | Decision | Recommended | Now | Change (checked) | Why / risk | Who |
|---|---|---|---|---|---|---|
| 5 | The early-forfeit share (`Coins.AbandonShare` 0.5, 3 a day) | Keep it | On, as a placeholder: the player who stayed gets half a finished game's Coins and XP, with no win bonus | no code: keep `Config.luau:945 Coins.AbandonShare 0.5` — no code | If yes: Keep as is. Why: Leaving can't deny the opponent everything; arranged forfeits earn 36 Coins an hour (with `PersistForfeits` on). Risk: Without `PersistForfeits`, hopping servers resets the 3-a-day cap | Daniel |
| 6 | Saving the forfeit cap across servers (`Coins.PersistForfeits`) | Yes, after row 8's test | `false` | `Config.luau:949 Coins.PersistForfeits false → true`, after row 8 — PASS, update specs: economy "an early forfeit…" (asserts `daily.abandoned` is never saved); savestore 18, savedata 5, release 5 | If yes: One optional saved field, `daily.abandoned`; the 3-a-day cap survives changing servers. Why: Arranged forfeits while hopping servers: 450 → 36 Coins an hour. Risk: It changes what's saved (CLAUDE.md: Daniel), and it's only tested on the in-memory store so far | Daniel |
| 7 | Saving the repeat rule across servers (`Coins.PersistRepeats`) | Yes, after row 8's test (it also covers row 6) | `false`: the "same opponent again" rule resets on a new server | `Config.luau:963 Coins.PersistRepeats false → true`, after row 8 — PASS, update specs: economy "an early forfeit…" and "the forfeit cap resets on a new server…" (both assume nothing is saved); savestore, savedata and release pass | If yes: Saves `recent` (at most 30 entries), `daily.xp` and `daily.abandoned`. Why: Friends farming each other by hopping servers. Risk: Bigger records, and a new save format to migrate. Same test as row 6 | Daniel |
| 20 | Games against Coach in the Profile's games and wins | Don't count them | A new player who wins the tutorial's game has "1 game, 1 win" | needs work: skip `stats.games`/`wins` for Coach games in Server/Progression, with a spec — needs work | If yes: Coach games skip `stats.games`/`wins`. Why: The Profile shows only real games. Risk: It changes what's saved (two lines in Server/Progression) | Daniel |
| 22 | XP by game length (`Xp.ScaleAll`) with no daily cap (`Xp.DailyCap` 0) | Keep: scaled on, caps off | On, as a placeholder | no code: keep `Config.luau:929 Xp.ScaleAll true` and `:931 Xp.DailyCap 0` — no code | If yes: Keep. Why: A daily cap hits a skilled player as hard as an alt; length scaling slows alts (37 → 29 levels in 10 h). Risk: An alt still levels up by hopping servers until row 7 | Daniel |
| 23 | Paying a loser who played a full game (`Coins.FewShotsPay`, `LossBonus`) | Yes to FewShotsPay; LossBonus small or 0 | Off: a loser who got few shots because of a run-out gets nothing | `Config.luau:968 Coins.FewShotsPay false → true` (`LossBonus` stays 0) — PASS, update specs: balance's "every proposal is off by default", "FewShotsPay: off…" and "LossBonus…" (off-state baselines); economy 16, goals 11 pass | If yes: A real-length game pays everyone present. Why: Being run out shouldn't pay zero. Risk: Slightly more Coins overall (simulated in PROGRESSION.md "Economy pass P15") | Daniel |
| 24 | Team pots in 2v2 (`Coins.TeamPots`) | Yes | Off: 2v2 pays about 70% of 1v1 | `Config.luau:970 Coins.TeamPots false → true` — PASS, update specs: balance's "every proposal…", "TeamPots: off…", "LossBonus…" and "NewPlayerBonus…" (baselines in own pots); economy, goals pass | If yes: Each player counts their side's pots. Why: 2v2 shouldn't pay less for the same game. Risk: More Coins in 2v2 | Daniel |
| 25 | A welcome bonus (`Coins.NewPlayerGames`, `NewPlayerBonus`) | Yes, small (e.g. 3 games) | 0: a new player has about 300 Coins and one box after an hour | `Config.luau:972 Coins.NewPlayerGames 0 → 3` and `:973 NewPlayerBonus 0 → 10` — 972: PASS, update specs (balance "every proposal is off by default"); 973 alone: PASS (balance 6, economy 16, goals 11) | If yes: Extra Coins on the first few paid games, explained on the end screen. Why: A faster first unlock. Risk: More Coins early; a farm target only with alts | Daniel |
| 26 | An early first box (`Boxes.FirstBoxAt`) | Yes, at 2 | 0: the first free box comes after `GamesPerBox` real games | `Config.luau:1006 Boxes.FirstBoxAt 0 → 2` — PASS, update specs: economy "a free box comes with every GamesPerBox-th…", goals "a brand-new record…" and "box: paid games since…", cosmetics "free boxes come every GamesPerBox…" (all assume the plain schedule); boxedge 11 passes | If yes: One early box, then the usual schedule; Next up counts it right. Why: A reward in the first session. Risk: One more box per player, once | Daniel |

### Gameplay and physics

| # | Decision | Recommended | Now | Change (checked) | Why / risk | Who |
|---|---|---|---|---|---|---|
| 15 | Stage G: the cue tip at the chosen spin point | Yes, after row 14 | The cue strikes the centre whatever spin is set; the patch is ready (PoolHangout-Validation/spin/stageG) | needs work: apply `PoolHangout-Validation/spin/stageG` after row 14 — needs work | If yes: GAME_SPEC's "The 3D cue strikes at the chosen point". Why: The spin shows on the cue. Risk: It touches Cue.luau and ShotController.luau, which hold row 14's edits | Daniel |
| 16 | Spin at cushions (`Physics.SpinHits`) | `"rails"` | `"slip"`: a drawn ball comes off a cushion up to 1.4× faster at 0.6 power (a real ball about 1.02×) | `Config.luau:57 Physics.SpinHits "slip" → "rails"` — PASS: spin 31, physics 36, railorder 4, combos 18. NativeCheck's spin, side spin, placements and enhancers fingerprints change (to 1718548093, 302646100, 372546816, 1321276697; 829713278 and 592203427 unchanged), so `tools/RC.sh`'s `EXPECTED` needs the new ones and a native Studio server has to match them (awaiting Studio validation) | If yes: A drawn ball stops gaining energy at cushions; no other shot changes. Why: A physics defect players can feel on draw shots. Risk: New NativeCheck fingerprints, matched in Lune and on a native Studio server | Daniel |
| 18 | E after a game (`Stance.StepOffInReach`) | Yes, once the PRODUCTION-REPORT P10 #4 fix is in | `false`: the last shooter can step off out of the prompt's reach, so E does nothing until they step in | `Config.luau:748 Stance.StepOffInReach false → true`, after the P10 #4 fix — PASS, update specs: stepoffreach "the flag is off until Daniel OKs the feel"; stance 7, servertables 4 pass | If yes: They step off within reach. Why: A confusing moment after every game. Risk: It changes where the shooter ends up (the feel) | Daniel |
| 27 | The storyboard's 9 abilities (`Abilities.DevOnly`) | Keep them testers-only at launch, approving them one at a time after | On: development prototypes for testers, never in the reward pool | no code: keep `Config.luau:151 Abilities.DevOnly true` — no code | If yes: An approved one joins the shop and loadouts. Why: Each needs Daniel's spec and numbers (ABILITIES.md). Risk: Off by mistake, every player would get unreleased abilities | Daniel |
| 28 | Vortex's model (`Vortex.Model` "turn", `TurnRate` 1) | "turn" | "turn" in development: it bends balls about 2 ball widths at any power | no code: keep `Config.luau:216 Vortex.Model "turn"`, `:217 TurnRate 1` — no code | If yes: Replaces the spec's "slow" model in ABILITIES.md. Why: "slow" only bent slow balls; stress-tested with no traps or orbits. Risk: A feel question for playtests | Daniel |
| 29 | Ratio (`Ratio.Mode` "split", `HalfCountsForRail` false) | "split" at 70/30, with the half never counting for the rail rule | A fixed split prototype; a variable one is built too | `Config.luau:275 Ratio.HalfCountsForRail true → false` (`:267 Mode "split"` stays). Row 29 reads "false" for today, but the commit has `true` — PASS: ratiocombos 8, combos 18 | If yes: The ability's final rule. Why: The spec's extra balls mid-game were ruled out. Risk: Only reachable through row 27's abilities | Daniel |
| 37 | The cinematic camera without slow motion (`Camera.Shot.SlowMotion` false) | Keep it off | Balls drawn at their real speed (Shubhan, 2026-12-22) | no code: keep `Config.luau:349 Camera.Shot.SlowMotion false` — no code | If yes: GAME_SPEC's Cinematic loses its slow start. Why: Easing back to full speed made slowing balls look as if they sped up. Risk: None | Daniel |

### Phones

| # | Decision | Recommended | Now | Change (checked) | Why / risk | Who |
|---|---|---|---|---|---|---|
| 19 | The phone pull from the aim line (`Touch.LineReach` 32) | Keep it on | On: a touch on the aim line ahead of the ball that moves straight back starts a pull, so a shot off the near rail reaches full power without Lock | no code: keep `Config.luau:1098 Touch.LineReach 32` — no code | If yes: Keep it, or 0 for the old rule. Why: GAME_SPEC step 6a; near-rail shots were hard by touch. Risk: Untested on a real phone (RELEASE_BLOCKERS C2) | Daniel, on the feel |

### Analytics

| # | Decision | Recommended | Now | Change (checked) | Why / risk | Who |
|---|---|---|---|---|---|---|
| 21 | New-player analytics (`Data.Analytics`) | Yes | `false` | `Config.luau:1029 Data.Analytics false → true` — PASS, update specs: analytics "analytics is off until Daniel agrees"; release 5 passes | If yes: The funnel from join to the second game. Why: Where new players quit; launch day's data can't be recovered later. Risk: Only confirmable in a published game | Daniel |

### Accessibility and honesty

| # | Decision | Recommended | Now | Change (checked) | Why / risk | Who |
|---|---|---|---|---|---|---|
| 33 | Saving "reduced flashing" | Yes | Session only: it resets on every join | needs work: a `reducedFlashing` field in SaveData's settings (a saved-data change), with savedata specs — needs work | If yes: A new setting kept in the player's saved settings. Why: A player who needs it shouldn't have to set it every time (photosensitivity). Risk: A saved-data change (CLAUDE.md: Daniel) | Daniel |
| 39 | Saying that the listed odds are rounded | Yes: a short "Chances are rounded" under each box's chances | Chances show to one decimal (CosmeticShop.luau:267, `%.1f`); the exact weights are in Config and PROGRESSION.md | needs work: a "Chances are rounded" line under the chances (CosmeticShop.luau:267, UI's file) — needs work (UI) | If yes: A player can't read a rounded 0.1% as a promise. Why: Roblox requires the odds of random items to be shown; honest rounding avoids disputes. The sums were checked in P22. Risk: None | Daniel |
| 40 | The end screen's buttons below the fold | Approve UI's fix (U30) once it lands, after a look at 1366×768 | On small screens Rematch, Back to lobby and Find a match can sit under the rewards, out of sight | needs work: UI's U30 — needs work (UI) | If yes: The buttons always show without scrolling. Why: A player who can't find Rematch leaves the table. Risk: None; UI owns it | Daniel (the look) |

### Animation and sound

| # | Decision | Recommended | Now | Change (checked) | Why / risk | Who |
|---|---|---|---|---|---|---|
| 32 | Animation timings (`Theme.Motion`) | Approve as a first look | Card spring 0.24 s, count-ups 0.8 s, press 94%, staggered rows; all instant with Reduced motion | no code: keep `Theme.luau:675 Motion` — no code | If yes: The motion of record in STYLE.md. Why: A cohesive feel across menus. Risk: None: each number is in Theme | Daniel |
| 35 | The sound setting split into effects and interface | Keep one slider until the sound pass | One "sound" slider | no code: keep one sound slider — no code | If yes: Two sliders. Why: Only matters once there are real sounds. Risk: None | Daniel |

## C. Optional: visual preferences and after launch

Nothing here holds the launch. Each is a look Daniel may prefer, or work that needs recordings or uploads.

### Visual preferences

| # | Decision | Recommended | Now | Change (checked) | Why / risk | Who |
|---|---|---|---|---|---|---|
| 30 | The winter skybox upload | Yes, if Christmas stays in any season | Generated and checked locally, not uploaded; the overhead sky is still Roblox's blue | needs work: upload the winter skybox (Daniel), then fill `Theme.luau:1005 Winter.Skybox` — needs work | If yes: Fills `Theme.Winter.Skybox`. Why: The art director's top remaining environment fix. Risk: An asset upload needs Daniel's OK | Daniel |
| 31 | Other environment assets (VISUAL_HANDOFF.md 2026-12-28) | Yes to the oak deck and walnut rail MaterialVariants | Roblox's WoodPlanks and Wood | needs work: upload the MaterialVariants (Daniel), then wire them — needs work | If yes: Custom matte textures. Why: WoodPlanks repeats visibly from the opening's camera. Risk: Uploads, and texture memory on phones | Daniel |
| 34 | Rarity colours (VISUAL_HANDOFF.md) | Replaced by row 45 (was: tan `#C2927B` for Uncommon) | Uncommon green sits next to mint (equipped, the main action) | `Theme.luau:457 Rarity.Uncommon Color3.fromRGB(86, 196, 120) → Color3.fromRGB(194, 146, 123)` (`#C2927B`); `:465 RarityText.Uncommon` should follow with a dark tan at 4.5:1 — PASS: revealcontrast 1, kitcards 2, cosmetics 15, accessibility 4. The dark text tan still needs picking (needs work) | If yes: Uncommon reads differently from "equipped". Why: Clearer at a glance. Risk: None | Daniel |
| 36 | The opening's POOL! font (Luckiest Guy, retired by STYLE.md) | Use the kit's font, as the art director suggests | Luckiest Guy on the logo only | `Theme.luau:30 DisplayFont Font.fromEnum(Enum.Font.LuckiestGuy) → Font.new(Font.fromEnum(Enum.Font.RobotoCondensed).Family, Enum.FontWeight.Bold)` (used only by Intro.luau, which stays untouched) — PASS: intropath 5, config 5, accessibility 4; awaiting a Studio look at the logo | If yes: The kit's font. Why: STYLE.md retired Luckiest Guy. Risk: None | Daniel |
| 38 | The Style Box's colour | Move it away from Epic's purple, toward a colour no rarity uses | Its body is 170, 80, 160 (Theme, about line 2545), close to Epic's 186, 104, 240 | needs work: pick a Style Box colour no rarity uses for `Theme.luau:2546 Body` (and its trim) — needs work (a look) | If yes: A Style Box no longer looks like an Epic item on the shop shelf. Why: Rarity colours should mean one thing; a purple box reads as "Epic inside". Risk: None: a Theme colour | Daniel |
| 41 | The payoff of a Rare or Epic box reveal (U29) | Approve UI's stronger reveal for Rare and Epic once it lands, if it stays within the "no near-miss, no pressure" rules | Every rarity gets nearly the same reveal | needs work: UI's U29 — needs work (UI) | If yes: A Rare or Epic lands with more ceremony. Why: Rewards should feel rewarding; the chances stay as listed. Risk: A reveal that teases a miss would break the rules in CLAUDE.md and PROGRESSION.md | Daniel |
| 42 | The premium look's rails and the floor under the table | The art director's: painted rails, and a flatter, darker floor under each table, so the felt wins | Realistic wood grain on the rails and a busy photo-stone court under the tables (`Config.Environment.Look` "Premium") | needs work: painted rails and a flatter, darker floor under the tables in `Theme.Premium` / Client/PremiumLook — needs work (a look) | If yes: The table reads as one painted object and the felt is the calmest, brightest thing in view. Why: STYLE.md's Never list: "realistic wood grain next to flat painted colour". Risk: None to gameplay: looks only, and Standard is untouched | Daniel |
| 43 | The Aurora Cue's rainbow gradient | The art director's: keep cosmetics to two palette tones | The Aurora Cue is a rainbow gradient | needs work: a two-tone Aurora Cue at `Theme.luau:2273` and `:3131` — needs work (a look) | If yes: The rainbow stays the one sign of a full ability bar with both slots taken. Why: STYLE.md keeps the rainbow for the full bar; a rainbow cue blurs that signal. Risk: A placeholder cosmetic's look changes | Daniel |
| 45 | Rarity colours inside the palette (the art director, 2027-01-01) | Tan Common, mint Uncommon, side blue `#3384FA` Rare, lantern amber `#FFC46A` Epic; gold stays the turn's, purple goes | Common 190, 182, 166; Uncommon green 86, 196, 120; Rare blue 70, 150, 245; Epic purple 186, 104, 240, and neither the blue nor the purple is in STYLE.md's palette | `Theme.luau:459-464 Rarity`: Common `Color3.fromRGB(194, 146, 123)`, Uncommon `(56, 255, 165)`, Rare `(51, 132, 250)`, Epic `(255, 196, 106)`; `:467-472 RarityText` gets darker tones of the same four at 4.5:1 on the Band (a look) — PASS on a scratch copy with the four Rarity values: revealcontrast 2, kitcards 2, cosmetics 15, accessibility 4, reveal 3 | If yes: Every rarity colour comes from the game's own palette. Why: Purple and that blue are the only UI colours outside it. Risk: Replaces row 34. Mint also means "equipped" and the main action, and Rare blue is Side B's colour, so a tag needs its word beside the colour (it has one today). Row 38's Style Box then needs a colour away from amber, not purple | Daniel |

### After launch

| # | Decision | Recommended | Now | Change (checked) | Why / risk | Who |
|---|---|---|---|---|---|---|
| 17 | Spin strength (`StrikeSpin` 1.5) and calibration | Calibrate against 8 Ball Duels recordings | Full topspin speeds the cue ball up to ×1.37 | needs work: calibrate `Config.luau:45 Spin.StrikeSpin 1.5` against recordings — needs work (recordings) | If yes: Numbers measured from clips. Why: Spin is stronger than a real ball's. Risk: Needs Daniel's recordings | Daniel records, Claude measures |

## 3. Not decisions, but only Daniel can do them

- The age check and the Maturity & Compliance Questionnaire, and the store page's name, description, icon and
  thumbnails (BUILD_PLAN Phase 3 and Phase 6).
- The friends playtests: 2 friends for Phase 3, then 4 friends for Phase 4 (RELEASE_BLOCKERS C6), and a real 4-player
  Server & Clients session on a PC with about 10 GB free (C1).
- A real phone: the Device Simulator first, then 30 shots and a full game at 30+ fps (C2).
- The server size of 24 players and voice chat, in Game Settings (BUILD_PLAN Phase 4).
- `Lighting.Technology` set to Future in Properties; scripts can't set it.
- Publishing. The place stays Private until Daniel launches it.
