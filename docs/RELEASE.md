# Release

How the game goes from development to a public server. Publishing, permissions and every flag below are Daniel's;
this page only says what to do once he says go. What still blocks launch: docs/RELEASE_BLOCKERS.md.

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
