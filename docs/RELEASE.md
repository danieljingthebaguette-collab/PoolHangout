# Release

How the game goes from development to a public server. Publishing, permissions and every flag below are Daniel's;
this page only says what to do once he says go. What still blocks launch: docs/RELEASE_BLOCKERS.md.

## The release profile

`tests/release.spec.luau` lists, by name, everything that could reach a public server and shouldn't.

| Run | What it does |
|---|---|
| `lune run tests/run release` | Development, and part of the normal suite. Development flags may be on, but each must be known to the spec and behind its gate (`IsStudio()` or `PhysicsTestAccess.canTest`) |
| `lune run tests/run release RELEASE` | Release. Fails while anything development-only could reach a public server, naming each one, and prints the choices still open. `RELEASE=1` in the environment does the same for the whole suite |

Today (2026-12-30) RELEASE fails on four names, all opened by one flag: `Debug.PhysicsTestLive`, `Debug.Coach`,
`Debug.TestCoins` and `Abilities.Dev`. That is expected until launch.

### The flip

1. In `src/Shared/Config.luau`, section `Debug`: `PhysicsTestLive = true` → `false`. This is the only change needed.
   `Coach`, `PhysicsTest` and `TestCoins` can stay as they are: outside Studio they all go through
   `PhysicsTestAccess.canTest`, which then refuses everyone, the owner included. Studio testing keeps working.
2. Leave `Debug.TestStore` **on**. Off, a Studio playtest would read and write real players' records; the check fails
   if it's off. It does nothing in a published server, which always uses the real DataStore.
3. Leave `Abilities.DevOnly` **on** unless Daniel approves the storyboard abilities. Off, every player can use them.
4. Run `lune run tests/run release RELEASE`: it must pass. Then the whole suite, lint and the type check.

### Choices the check prints but doesn't fail on

These don't leak anything; they decide what players get, and they're Daniel's.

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
(`Config.Data.Analytics`), sends nothing from Studio, and needs three things before it reports: Daniel's OK, the calls
in the lead's files (docs/agents/PRODUCTION-REPORT.md, P4), and a published game.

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
