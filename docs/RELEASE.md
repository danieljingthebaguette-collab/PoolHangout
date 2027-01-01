# Release

How the game goes from development to a public server. Publishing, permissions and every flag below are Daniel's;
this page only says what to do once he says go. What still blocks launch: docs/RELEASE_BLOCKERS.md.

## The launch checklist (one list, P16, 2026-12-31)

Every launch requirement from RELEASE_BLOCKERS, ACCEPTANCE, BUILD_PLAN, GAME_SPEC and the release flags, one row each.
Each row has one of the six statuses: Implemented and verified (on the current build) / Implemented, awaiting Studio
validation / Implemented, awaiting real-device validation / Awaiting Daniel's approval / Externally blocked / Deferred
until after launch. Detail lives in the doc named.

| # | Requirement | Status | Where |
|---|---|---|---|
| 1 | Physics, spin (Approach A), rail-order fix: Lune tests and the six NativeCheck fingerprints | Implemented and verified | PHYSICS_SPIN.md |
| 2 | 8-ball rules, fouls, groups, the 8, 2v2 turn order (Lune) | Implemented and verified | GAME_SPEC |
| 3 | The five items and their lock-outs (Lune) | Implemented and verified | GAME_SPEC "Items" |
| 4 | Server checks on every remote: types, NaN/inf, huge payloads, rate limits, out of turn, test tools gated (P16 audit, serverremotes.spec) | Implemented and verified | PROGRESSION.md "Security and persistence, P16" |
| 5 | Saves on the test store: session lock, failed and final saves, rollback, ledger ids, one save at a time per player | Implemented and verified | PROGRESSION.md "What a save guarantees" |
| 6 | Coins, XP, achievements and mastery paid once per game, anti-farming, free boxes from real games only (P15) | Implemented and verified | PROGRESSION.md "Economy pass P15" |
| 7 | Release profile: nothing development-only reachable outside Studio once `PhysicsTestLive` is off (release.spec) | Implemented and verified | "The release profile" below |
| 8 | The opening, lobby, shop, Inventory, Profile, end-screen rewards on the current build | Implemented, awaiting Studio validation | ACCEPTANCE "Consolidated session" 2-3 |
| 9 | The first tutorial, the ability course and Training | Implemented, awaiting Studio validation | ACCEPTANCE session 3 |
| 10 | Join, coin flip, 1v1 to the end, rematch, Back to lobby, Find a match, Quick Play | Implemented, awaiting Studio validation | ACCEPTANCE session 4, 7 |
| 11 | Leaving, disconnects, seat takeovers, 15-second wait (2 players on the current build) | Implemented, awaiting Studio validation | ACCEPTANCE session 7, RELEASE_BLOCKERS #1 |
| 12 | 2v2 with 4 real players, two tables paying at once | Externally blocked (needs about 10 GB free: another PC) | RELEASE_BLOCKERS #1 |
| 13 | Work merged 2026-12-30/31: big-moment cards, item effects, screen shake, ribbons, floor arrows, hand cues, tooltips | Implemented, awaiting Studio validation | ACCEPTANCE session 4-5 |
| 14 | Cosmetics: previews, animated looks, trails, victories, emotes, boxes per tier | Implemented, awaiting Studio validation | ACCEPTANCE session 6, VISUAL_HANDOFF.md |
| 15 | Touch controls and the phone layout in the Device Simulator | Implemented, awaiting Studio validation | ACCEPTANCE session 8, MOBILE.md |
| 16 | Touch on a real phone: 30 shots and a full game with items at 30+ fps | Implemented, awaiting real-device validation | MOBILE.md "Real-device acceptance" |
| 17 | Client frame time with the city on a real PC and a mid-range phone | Implemented, awaiting real-device validation | RELEASE_BLOCKERS #11 |
| 18 | Saves against a real DataStore (session lock), in a separate test experience | Externally blocked (Daniel creates it) | RELEASE_BLOCKERS #7 |
| 19 | Loadout, Coins and settings kept across a rejoin on a private published build | Externally blocked (needs a publish) | ACCEPTANCE G1 |
| 20 | The shared place safe to deploy to (the stale 72-script copy) | Externally blocked (Daniel's computer check) | RELEASE_BLOCKERS #8, COLLABORATION.md |
| 21 | Age check, Maturity & Compliance Questionnaire, store page name and description | Externally blocked (Daniel's account) | RELEASE_BLOCKERS #3 |
| 22 | Friends playtest (Phase 3) and 4-friend playtest (Phase 4) | Externally blocked (Daniel) | RELEASE_BLOCKERS #2 |
| 23 | Music and final sounds | Awaiting Daniel's approval (picks), then Claude wires them | RELEASE_BLOCKERS #4 |
| 24 | Every economy amount, price, rarity and box chance; the P15 proposals | Awaiting Daniel's approval | PROGRESSION.md |
| 25 | `PersistForfeits` / `PersistRepeats` (new saved fields) | Awaiting Daniel's approval, after #18 | "Release candidate" 1 |
| 26 | Every look waiting on OK (rooftop, Christmas, opening, premium, HUD, cosmetics, phone layout, effects) | Awaiting Daniel's approval | RELEASE_BLOCKERS #12 |
| 27 | `Tutorial.TestersOnly` off, so every new player gets the tutorial | Awaiting Daniel's approval (the flow) | RELEASE_BLOCKERS #13 |
| 28 | `Season.Theme` for a mid-January launch | Awaiting Daniel's approval | RELEASE_BLOCKERS #14 |
| 29 | `Environment.Look`, `Data.Analytics`, `Physics.SpinHits`, `Stance.StepOffInReach` | Awaiting Daniel's approval | "Release candidate" 1 |
| 30 | The storyboard abilities: keep `Abilities.DevOnly` on unless approved | Awaiting Daniel's approval | ABILITIES.md |
| 31 | Daniel's uncommitted Cue, Intro and ShotController edits in or out | Awaiting Daniel's approval | COLLABORATION.md |
| 32 | Games against Coach counting in `stats.games`/`wins` (needs a saved-data change) | Awaiting Daniel's approval | RELEASE_BLOCKERS "Should settle" |
| 33 | `Debug.PhysicsTestLive` off, so Coach only plays in the tutorial | Awaiting Daniel's approval (go for launch prep), then Claude flips it | "The flip" below |
| 34 | Acceptance run on the frozen commit, then on the private published build | Implemented, awaiting Studio validation; then Externally blocked (publish) | "The acceptance run" below |
| 35 | Rollback rehearsed once on the private build | Externally blocked (needs a publish) | "If something goes wrong" |
| 36 | Store icon, 3-5 thumbnails, 6 short videos | Externally blocked (Daniel, after the look freezes) | BUILD_PLAN Phase 6 |
| 37 | Publish and set Public for 16+ | Externally blocked (Daniel only) | "Launch day" |
| 38 | Spin calibration against recordings, Stage G cue tip | Externally blocked (recordings, Daniel's Cue work) | BUILD_PLAN Core spin |
| 39 | Winter skybox upload | Awaiting Daniel's approval (asset upload) | VISUAL_HANDOFF.md |
| 40 | Parties, streaks, challenges, purchases, passes, gifts, paid rolls, ranked, quick phrases, more items, "Watch from above" | Deferred until after launch | BUILD_PLAN "After launch" |
| 41 | BUILD_PLAN 2c (cue look) and 3b (kit panel pieces), XP daily cap | Deferred until after launch | BUILD_PLAN |

## Release candidate: every flag, in order

Written 2026-12-30 from `Config.luau` on dev-shubhan. This is the launch checklist: do the steps in order, and don't
start one until the decision it waits on is written next to it. "Daniel" means Daniel alone: gameplay, looks, money, saved
data and publishing. "Shubhan" means either of them, for technical work (CLAUDE.md "Who approves what").

### 1. Get the decisions (before the feature freeze, provisionally Jan 8)

Each row is one yes or no. "If nobody decides" is what launches.

| Flag | Now | Yes means | Decides | If nobody decides |
|---|---|---|---|---|
| `Tutorial.TestersOnly` | `true` | `false`: every new player gets the tutorial. Recommended, since GAME_SPEC asks for it | Daniel, on the flow | No new player gets it |
| `Season.Theme` | `"Christmas"` | `"Standard"`: no snow, fir or lights. **It never switches by date, so a Jan 15 launch is still Christmas** | Daniel | Christmas in mid-January |
| `Environment.Look` | `"Premium"` | Keep it, or `"Standard"` for the place as stored | Daniel | Premium |
| `Progress.Coins.PersistForfeits` | `false` | `true`: the 3-a-day forfeit cap survives changing servers (450 → 36 Coins an hour for arranged forfeits). Recommended. Saves one new field | Daniel, after the real-DataStore test (RELEASE_BLOCKERS #7) | The cap resets on every server |
| `Progress.Coins.PersistRepeats` | `false` | `true`: the repeat rule survives too. It covers the forfeit cap, so `PersistForfeits` then changes nothing. Saves new fields | Daniel, after the same test | The repeat rule resets on every server |
| `Data.Analytics` | `false` | `true`: the new-player funnels | Daniel | No funnel data from launch day, and it can't be recovered later |
| `Physics.SpinHits` | `"slip"` | `"rails"`: a drawn ball stops gaining energy at cushions. Recommended (PHYSICS_SPIN.md). Needs new NativeCheck fingerprints, matched in Lune and on a native Studio server | Daniel | As today |
| `Stance.StepOffInReach` | `false` | `true`: after a game, E works without a step towards the table. Fix PRODUCTION-REPORT.md P10 #4 first | Daniel, on the feel | The known issue stays |

Not flags, but decided at the same time: every price and amount in `Config.Progress` (Daniel, RELEASE_BLOCKERS #5), and
whether games against Coach count on the Profile (Daniel; it needs a code change).

### 2. Flip what was approved, one commit each

1. The approved rows above, `SpinHits` first, since it needs the native check again.
2. **Last: `Debug.PhysicsTestLive`, `true` → `false`.** Always flips. Waits on Daniel's go for launch prep. After it, nobody
   has the test tools on a published server, so finish any testing there first. Studio testing keeps working.
3. `lune run tests/run release RELEASE` passes, and the choices it prints match the decisions. It doesn't print
   `Season.Theme`, `Environment.Look`, `SpinHits` or `StepOffInReach`: check those by eye.
4. `lune run tests/releasegate` (P21) prints PASS, BLOCK or DANIEL for each launch item, naming its DECISIONS.md row, and lists every asset id with its file so the rights can be confirmed. It must end with 0 BLOCK and exit 0 on the frozen, freshly stamped commit before publishing.
5. `bash tools/RC.sh [commit]` (P24) is the dry run of items 3 and 4 and everything else the build must pass, on a commit
   exactly as it would ship (default: the commit dev-shubhan points at). It makes a throwaway worktree,
   `../PoolHangout-RC`, detached at that commit, so no uncommitted file (Daniel's Cue, Intro, ShotController) gets into
   the stamp. Then it runs, one at a time: `Stamp.sh`, `Stamp.sh --verify`, `selene src`, the sourcemap and luau-lsp,
   the full `lune run tests/run`, `lune run tools/NativeCheck` against the six fingerprints, and `tests/releasegate`.
   It prints one PASS or FAIL line per step and the gate's BLOCK lines, removes the worktree (also when a step fails
   or the run is stopped), and exits 1 on any failure. It never commits, pushes, touches another tree or reaches
   Studio, and takes about 2 minutes. If `../PoolHangout-RC` is already there, it stops rather than delete it.
   On 2027-01-01 (f5ee5bd) every step passed but the gate, which blocked only on `PhysicsTestLive` and `Coach`, as
   expected before the flip. The release candidate is the commit where it prints "RC: every step passed". Stamp
   that commit's cloud save from the same clean state.
6. `bash tools/RCProd.sh [commit]` (P26) is the same run with the production flag set applied to the throwaway copy
   only: `Debug.PhysicsTestLive` true → false. It adds the release profile (`tests/run release RELEASE`), and the gate
   accepts that one line as the only difference from the commit. On 2027-01-01 (launch-production f4d7817) every
   step passed with 0 BLOCK and 7 DANIEL. `tests/prodconfig.spec` checks that in that configuration nobody reaches
   the test panel, Give, development abilities, TestCoins, DevCosmetics, the AcceptanceFixture, the TestStore or Coach
   outside the tutorial.

### 3. Leave these as they are

| Flag | Value | Why |
|---|---|---|
| `Debug.TestStore` | `true` | Off, Studio playtests would touch real players' records |
| `Abilities.DevOnly` | `true` | Off, every player could use the storyboard abilities. Only Daniel's approval of those abilities changes it |
| `Debug.PhysicsTest`, `Coach`, `TestCoins` | on | Closed to everyone outside Studio once `PhysicsTestLive` is off |
| `Debug.SoloTables`, `LogShots`, `PersistRepeatsInStudio` | on | Studio only |
| `Debug.LightClients` | `false` | A multi-client test aid. The release check fails if it was left on |
| `Debug.TutorialCourse` | `nil` | The same |
| `Tutorial.AbilityCourse`, `FirstPoolCourse`, `FirstAbilityCourse`, `EconomyTip` | as set | Part of the tutorial flow Daniel approves in step 1 |
| `Progress.Achievements`, `Mastery`, `Xp` | `Enabled = true` | Live today with placeholder amounts, which Daniel approves in step 1 |
| `Progress.Xp.DailyCap`, `SoftCap` | `0` | Off by recommendation: game length already limits XP (PROGRESSION.md) |
| `Camera.Shot.SlowMotion` | `false` | It made slowing balls look as if they sped up |
| `Vortex.Model`, `Ratio.Mode`, `Ratio.HalfCountsForRail` | as set | Only reachable through the `DevOnly` abilities |

### 4. Freeze, check, publish

| Step | Who | Section |
|---|---|---|
| 1. The commit is frozen: from here, any change goes back to step 2 | Shubhan | |
| 2. The acceptance run on that commit | Claude, with Daniel or Shubhan at the PC and phone | "The acceptance run" |
| 3. The playtest is confirmed, the place saved, the version number written down, the commit tagged | Shubhan | "Launch day" 1 |
| 4. The rollback has been tried once on the private build | Shubhan runs it; Daniel publishes | "If something goes wrong" |
| 5. Publish and open to the public | **Daniel only** | "Launch day" 2 to 7 |

## The release profile

`tests/release.spec.luau` lists, by name, everything that could reach a public server and shouldn't.

| Run | What it does |
|---|---|
| `lune run tests/run release` | Development, and part of the normal suite. Development flags may be on, but each must be known to the spec and behind its gate (`IsStudio()` or `PhysicsTestAccess.canTest`) |
| `lune run tests/run release RELEASE` | Release. Fails while anything development-only could reach a public server, naming each one, and prints the choices still open. `RELEASE=1` in the environment does the same for the whole suite |

Today (2026-12-30) RELEASE fails on four names, all opened by one flag: `Debug.PhysicsTestLive`, `Debug.Coach`,
`Debug.TestCoins` and `Abilities.Dev`. That is expected until launch.

### The flip

1. In `src/Shared/Config.luau`, section `Debug`: `PhysicsTestLive = true` → `false`. This is the only change the check needs.
   `Coach`, `PhysicsTest` and `TestCoins` can stay as they are: outside Studio they all go through
   `PhysicsTestAccess.canTest`, which then refuses everyone, the owner included. Studio testing keeps working.
2. Leave `Debug.TestStore` **on**. Off, a Studio playtest would read and write real players' records; the check fails
   if it's off. It does nothing in a published server, which always uses the real DataStore.
3. Leave `Abilities.DevOnly` **on** unless Daniel approves the storyboard abilities. Off, every player can use them.
4. Run `lune run tests/run release RELEASE`: it must pass. Then the whole suite, lint and the type check.

### Choices the check prints but doesn't fail on

These don't leak anything; they decide what players get, and they're Daniel's. The full list is
"Release candidate" above.

| Flag | As it is today | What it means at launch |
|---|---|---|
| `Tutorial.TestersOnly` | on | With `PhysicsTestLive` off, **nobody** in a public server gets the tutorial. GAME_SPEC wants every new player to, so it has to be turned off for launch once Daniel OKs the flow |
| `Progress.Coins.PersistRepeats` | off | Changing servers resets the repeat rule (PROGRESSION.md "Across servers") |
| `Progress.Coins.PersistForfeits` | off | Changing servers resets the 3-a-day forfeit cap |

### Adding a development flag

A new key in `Config.Debug` fails the normal suite until it's added to the spec's `DEBUG` list with its gate.

## Before launch, one by one

Every item from CLAUDE.md "Before launch" and BUILD_PLAN Phase 6, and how to tell it's done.

| Item | From | Who | Done when |
|---|---|---|---|
| Turn off `PhysicsTestLive` | both | Claude, on Daniel's go | "The flip" above: the RELEASE check passes |
| Coach only plays in the tutorial | CLAUDE.md | Claude | The same flip. Check it live: alone on a public server, join a 1v1 table and wait. Nobody takes the other seat |
| Fix the bug list, worst first; items by Config numbers only | Phase 6 | Daniel and Claude | Nothing game-breaking is left in RELEASE_BLOCKERS.md "Must fix or decide" |
| Final test with friends, PC and phones | Phase 6 | Daniel | "The acceptance run" below, on the published build. The phone half needs Phase 5 (Mobile) first |
| Store page icon and 3–5 thumbnails | Phase 6 | Daniel | Uploaded, showing the real game, after the look is frozen |
| 6 short videos from playtest clips | Phase 6 | Daniel | Edited and ready to post |
| Launch day: Public for 16+, videos, link | Phase 6 | Daniel | "Launch day" below |

Also needed first, from Phase 3: the store page's name and description, the music and sounds, Daniel's age check and the
content questionnaire. **After the feature freeze** (provisionally Jan 8, 2027) only fixes go in.

## The acceptance run

On the exact commit that will be published, in this order. Any failure stops the release; fix it and start again.

1. **On disk:** the flip is committed. `lune run tests/run release RELEASE`, `lune run tests/run`, `selene src` and the type
   check all pass. If a physics file changed since the last NativeCheck, run it in Lune and on a native Studio server:
   the fingerprints must match.
2. **The build:** the deployment owner (tools/DEPLOY_OWNER) stamps it (`bash tools/Stamp.sh`), and
   `bash tools/Preflight.sh` passes. Write down the build id and fingerprint.
3. **In Studio:** deploy, then `tools/StudioPreflight.luau` passes with the same fingerprint. Nobody else is in the
   Team Create session, and Script Sync is off everywhere (COLLABORATION.md).
4. **The checklist:** all of ACCEPTANCE.md "Checklist", with a real mouse and keyboard, and its 2-player run.
5. **Multiplayer:** the 4-player run in RELEASE_BLOCKERS.md #1.
6. **Saves:** the session-lock test in a separate test experience, never on real records (RELEASE_BLOCKERS.md #7).
7. **On the published build, while it's still private,** with 2 friends who have playtest access:
   - Nobody sees the Test panel, Give buttons, the build label or the storyboard abilities, Daniel included.
   - A real game pays both players; leave, rejoin, and the Coins, loadout and settings are still there.
   - A brand-new player gets the tutorial if `Tutorial.TestersOnly` was turned off, and none if it wasn't.
   - Server and client logs (F9) show no errors.

## Launch day (Daniel)

Roblox's rules here were read on 2026-12-30. Check them again the week before, because they change.

1. **The day before:** the acceptance run passed on this build. Save the place, note the cloud version number, and tag the
   commit (`git tag launch-1`). That pair is what a rollback goes back to.
2. **Requirements for 16+:** an age check on Daniel's account and the content questionnaire. Roblox applies release
   requirements to every update as well as the first release. Reaching under-16s needs more, including a 48-hour
   review that starts again if a violation is found, so it isn't a same-day step.
3. **Publish** from Studio (File → Publish to Roblox), with only Daniel or the deployment owner in the session.
4. **Join the published game** from the Roblox app and repeat step 7 of the acceptance run. This takes a few minutes and is
   the last check before anyone else gets in.
5. **Open it:** Creator Hub → the game → Publish settings → Manage Audience → Manage access → Public.
6. **Post the first videos and share the link.**
7. **Watch for the first two hours:** error reports and server memory on the Creator Hub, and play some games in public
   servers. Funnel charts take up to 24 hours to appear, so an empty chart on day one is normal.

No new features on launch day, and no economy changes: the first numbers are only useful if the rules stay still.

## If something goes wrong

| What | Do this |
|---|---|
| Annoying, but games finish | Leave it up. Fix on disk, run the acceptance steps 1–4, publish, then restart outdated servers |
| Games break, or a development tool is showing | Roll back (below) |
| Coins or items are being lost or duplicated | Make the game private **first** (Publish settings → Manage access), then restart all servers, so no server keeps writing. Then find the cause |

**Rolling back:**
1. Studio → File → Version History → the version noted the day before → restore, then publish it.
2. Creator Hub → the game → Configurations → Server management → **Restart Servers**, with "Restart only servers with
   outdated versions" ticked. Publishing alone doesn't move anyone: old servers keep running until they empty. For
   something urgent, don't add a delay.
3. Join, and check the build is the old one and a game pays.
4. In git, revert the bad commit on the dev branch (`git revert`, never a force-push) before the next deploy, or it comes back.

**A rollback doesn't undo saves.** Player records stay as the newer build wrote them. Settings and owned ids an older build
doesn't know are kept, and a record is never downgraded (PROGRESSION.md, save guarantees). So never raise
`SaveData.VERSION` in launch week. Never edit real records by hand to fix a loss: find the cause first, then Daniel
decides about compensation.

## Analytics

`src/Server/Analytics.luau` reports where new players stop, to the Creator Hub's funnel page. It's **off**
(`Config.Data.Analytics`), sends nothing from Studio, and needs two things before it reports: Daniel's OK and
a published game. The calls that feed it are in.

| Where | What is counted |
|---|---|
| Onboarding funnel | 1 Joined, 2 Tutorial over (finished or skipped), 3 First game started, 4 First game finished, 5 Second game started |
| Funnel `Tutorial` | Each step of the first pool course, as it's finished |
| Funnel `AbilityTutorial` | Each step of the first ability course |
| Custom event `TutorialEnded` | Value: steps done. Fields: the course, and finished or skipped |

- The tutorial's steps have their own funnels because Roblox counts every earlier step as done when a later one is logged.
  In one funnel, someone who skipped the tutorial and played a game would look like they finished it.
- For the same reason, while new players get no tutorial, step 2 fills in by itself once they start a game: ignore it.
- "First" means a real game in the saved record: finished, not short, left or idle, and not against Coach.
- Only Roblox's own Player object and these names are sent. Nothing is estimated or made up.
- The step order is fixed by tests/analytics.spec. Never renumber a live funnel; make a new one.
