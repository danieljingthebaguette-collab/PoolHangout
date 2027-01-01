# Release blockers

What's left before the public launch (provisionally Jan 15, 2027), worst first within each group. Rewritten
2027-01-01 (P28) against dev-shubhan c8c07df. Resolved entries are gone. When one clears, delete it here and update
the doc that owns it.

- **A.** Engineering still open.
- **B.** Waiting on Daniel: docs/DANIEL_APPROVAL.md, not repeated here.
- **C.** Needs real hardware or people.
- **D.** Launch-day steps (RELEASE.md).

## Where the build stands (evidence)

- **Release gate on the production flag set:** `bash tools/RCProd.sh` on c8c07df passes 9 of 9 steps, with 0 BLOCK and
  7 DANIEL. The steps: stamp, verify, selene, types, the full suite, NativeCheck's six fingerprints, the release
  profile and the gate. On today's flags, `tools/RC.sh` blocks only on `PhysicsTestLive` and Coach, which is A1 on the
  approval page.
- **Rematch, live in Studio against Coach (2027-01-01):** 4 rematches in a row, clicked for real 0.48 s to 3 s after
  GameOver. Each logged one vote and got a fresh rack and coin flip. Ability slots were cleared, the camera went back
  to Custom, and Coach games paid 0 Coins before and after. A 2-player rematch is still BETA.md's to prove (check 2).
- **No leak** over 5 Coach games in a row with 4 rematches: the server stayed at 62,061 instances (62,061 before), the
  client went from 107,210 to 107,207, and there were 0 server errors.
- **Boxes, live in Studio (2027-01-01, acceptance-20270101 y_01-y_11):** one box at each tier, forced with the
  fixture's `nextBoxRarity`: Common Maple Cue, Uncommon Gold Rim Set, Rare Neon Set, Epic Aurora Cue. Each card
  matched its tier and the server log, and the owned count went up by one each time. The equipped Aurora Cue and
  Neon Set showed in the next game.
- **Abilities and the clock, live (2027-01-01):** an Oil Slick placed, then a full-power shot across it, with 0 server
  errors. The TIME'S UP card was seen at 812 x 623 (z_01); where it sits is being reworked in M31.
- **Specs:** remote floods (remoteflood), the production configuration (prodconfig), launch-ability pairs
  (launchcombos) and crate correctness (crates), on top of the rest of the suite. docs/ABILITY_ACCEPTANCE.md maps each
  launch ability to its proof.

## A. Engineering still open

| # | What | Why it matters | Who | Where |
|---|---|---|---|---|
| A1 | **The approval commit.** Once Daniel answers, apply every approved change in one commit, with the 8 specs that pin today's defaults (DECISIONS "How Change was checked"). Then run `tools/RC.sh` and `tools/RCProd.sh` on it | Nothing Daniel approves is live until then | Lead | DECISIONS.md, RELEASE.md "Release candidate" 2 |
| A2 | **If `Physics.SpinHits "rails"` is approved:** 4 NativeCheck fingerprints change (spin 1718548093, side 302646100, placements 372546816, enhancers 1321276697). They go into `tools/RC.sh`'s `EXPECTED` and must match on a native Studio server | A physics change needs proof that the server and every screen agree | Lead, in Studio | PHYSICS_SPIN.md, DECISIONS row 16 |
| A3 | **Reduced motion and low effects:** Power Shot's flame trail and Blast Ball's burst ignore both (Client/Effects.luau:225, 249; Client/ItemEffects.luau:593, 616). Blast Ball's echo already respects them | GAME_SPEC's Reduced motion and the photosensitivity rules | UI | ABILITY_ACCEPTANCE.md |
| A4 | **The one-way deploy.** The shared place has held an old 72-script copy seven times. Until the Rojo switch (after Daniel's answer to A4 on the approval page), only the deployment owner deploys, with Script Sync off for everyone | The launch build has to be the tested commit | Lead, after Daniel | SYNC_RECOVERY.md, SYNC_MIGRATION.md |
| A5 | **Build what the B answers ask for**, where it isn't a flip: Coach games off the Profile (row 20), saving reduced flashing (row 33, a saved-data change), the rounded-odds line (row 39), the end screen's buttons (row 40, U30); wiring in the music and sounds once picked (approval page A9) | Each is small, but none is built or merged yet | Production (20, 33), UI (39, 40), Lead (sounds) | DECISIONS.md section B |

## B. Waiting on Daniel

Everything is on **docs/DANIEL_APPROVAL.md**: the A items one by one (A1-A10), the B defaults with one answer, and C
if he wants. The details are in DECISIONS.md. Until he answers, A1 and A4 above can't start.

## C. Needs real hardware or people

| # | What | Pass | Who | Where |
|---|---|---|---|---|
| C1 | **2- and 4-player sessions** on the current build: 1v1, 2v2, rematches, disconnects, seat takeovers, two tables at once, ability and ball sync, rewards matching the Profile | BETA.md's 13 checks. 4 clients need a PC with about 10 GB free (each test window is about 2.5 GB), or real players | Daniel or Shubhan | BETA.md |
| C2 | **A real phone:** the Device Simulator first, then a phone held sideways. Every touch control, the phone layout, the tutorial's touch tips | 30 shots in a row and a full game with abilities, no bugs, at 30+ fps | Daniel or Shubhan | MOBILE.md "To check in Studio", BUILD_PLAN Phase 5 |
| C3 | **Frame rate** on a real PC and a mid-range phone, with the city, the premium look and a game on. Studio can't measure it: background windows are held at 15 fps | A steady 60 on PC and 30+ on the phone | Daniel runs, Claude reads | BUILD_PLAN known issues (Rooftop) |
| C4 | **The real-DataStore test** of the session lock, rollback and failed saves, on the separate private test experience (approval page A2) | PROGRESSION.md "What a save guarantees", against real DataStores | Daniel makes the experience, Claude runs it | BETA.md "Setting up the private test experience" |
| C5 | **The acceptance run** on the frozen release commit, at the PC and the phone | Every row of ACCEPTANCE.md "The release-candidate run" | Claude, with Daniel or Shubhan | ACCEPTANCE.md |
| C6 | **Friends playtests:** 2 friends (Phase 3), then 4 (Phase 4) | BUILD_PLAN's "Done when" for items and the tables | Daniel | BUILD_PLAN Phases 3-4 |
| C7 | The level card clear of Roblox's player list on a real client at 1366 × 768 and 1920 × 1080 | The whole card opens the Profile | Anyone | LevelCard.luau |

## D. Launch-day steps (RELEASE.md)

In order. Only Daniel publishes.

1. The age check and the Maturity & Compliance Questionnaire; the store page's name, description, icon, 3-5
   thumbnails and the first videos (BUILD_PLAN Phases 3 and 6).
2. Game Settings: 24 players a server and voice chat on. `Lighting.Technology` set to Future in Properties (scripts
   can't set it).
3. The rollback, rehearsed once on the private build (RELEASE.md "If something goes wrong").
4. The last flip, `Debug.PhysicsTestLive` false (approval page A1). Then `tools/RCProd.sh` becomes plain
   `tools/RC.sh`, and it must pass with 0 BLOCK.
5. The day before: the acceptance run passes (C5). Save the place, write down the version, and tag the commit
   (`git tag launch-1`).
6. Publish, join the published game and repeat the acceptance run's step 7, then open it to the public for 16+
   (RELEASE.md "Launch day" 3-5).
7. Watch the first two hours (RELEASE.md "Launch day" 7). No new features and no economy changes on launch day.
