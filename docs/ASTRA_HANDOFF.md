# Engineering handoff for Astra's visual branch

Written 2026-12-26 from dev-shubhan for the `astra-review` worktree. Nothing of Astra's has been merged; this says what
the engineering side provides and where the two branches will meet. Keep it current when a contract below changes.

## Where things stand

- **Branch** dev-shubhan; the latest commit and cloud version are in BUILD_PLAN's Status (cloud v666 on 2026-12-27,
  after both preflights).
- **Astra's checkpoint, recorded 2026-12-26 (read only, nothing merged):** `astra-review` at 985437c on 7f9e540, plus
  uncommitted edits to `Client/CosmeticIcons.luau`, `Client/CosmeticLooks.luau` and `Shared/Theme.luau`, and untracked
  `docs/astra/` (AUDIO_DIRECTION, ECONOMY_REVIEW, LONGEVITY_ROADMAP, PHYSICS_REVIEW, two SVG studies) and
  `tools/astra/` (AbilityArt, AbilityGallery, AbilityGlyph, AbilityStudy, EconomyStudy, SpinStudy). Commit them on
  astra-review before any merge, or they can be lost.
- **Protected, never stage or overwrite:** `src/Client/Cue.luau`, `src/Client/ShotController.luau`,
  `src/Client/Intro.luau` (Daniel's uncommitted work). Changes they'd need go in as separate patches.
- **Checks:** `echo '{}' | bash .claude/hooks/check.sh` (lint, types, tests), `lune run tests/run [word]`,
  `lune run tools/NativeCheck` (six physics fingerprints, which must not change from visual work: 829713278,
  1768186774, 1656673147, 1356624346, 440575062 and, for the `SpinHits = "rails"` candidate, 592203427).
- **Deploy to Studio:** Script Sync was connected again on 2026-12-27 and carries edits both ways, so run
  `bash tools/Preflight.sh` first thing after Studio opens (its rollback check fails on any file Studio wrote back as
  an older commit's copy). Without Script Sync: `bash tools/Stamp.sh`, serve `src/` with `lune run tools/ServeSrc`, run
  `tools/StudioDeploy.luau` in Studio, stop ServeSrc. Either way `bash tools/Preflight.sh` and
  `tools/StudioPreflight.luau` must report the same fingerprint (ARCHITECTURE "Deploy preflight").
- **Code layout and rules:** docs/ARCHITECTURE.md; every colour, font, size and effect timing in `Theme.luau`, every
  gameplay number in `Config.luau`, UI built in code.

## Contracts the visual work can build on

| What | Where | Notes |
|---|---|---|
| Game events: cue strike, hits, cushions, pockets, fouls, scratches, turns, Parry blocks, ability impacts and breaks, results, Coins, XP, level-ups, achievements, mastery | `Client/GameEvents.luau`, docs/GAME_EVENTS.md | Display only, rate-limited, ordered. Subscribe with `GameEvents.on(kind, fn)` and keep the returned stop function |
| Table sounds | `Config.Sounds` ids, `TableView.playSound(part, name, share)` | Per-ball Sound instances, the loudest `MaxPerFrame` a frame, scaled by the Sound setting and the hit's speed |
| Moment and UI sounds | `Client/Audio.luau`, `Config.Sounds.Cues`, docs/AUDIO.md | One cue per moment (your turn, ability, ability broken, parry, foul, victory, defeat, purchase, equip, refused, level-up, achievement; `uiClick` and `Ambience` off): `{ clip, volume, pitch, gap }`, one pooled Sound each, a minimum gap so overlaps can't stack. Every clip is an existing placeholder; a new clip is an id in Config, never an upload without Daniel's OK. Astra's AUDIO_DIRECTION event map fits these hooks |
| Cosmetics: ids, kinds, collections, looks, previews, boxes, the reveal | docs/VISUAL_HANDOFF.md | Ids are forever. Looks never touch physics |
| Shop results as events | GameEvents `purchase`, `equip`, `reveal`, `refused`, and `matchResult.won` | From the server's own results only (CosmeticResult, ProgressResult, GameOver rows) |
| Shop, Inventory, Profile state | `CosmeticState`, `ProgressState` remotes (Remotes.luau comments); `Client/CosmeticStore`, `Client/Progress` hold the latest | The server sets every price and decides every buy and opening; the client only asks |
| End-screen rewards | `CoinsEarned`'s summary (`Client/Progress` type `Summary`) | Read back from the saved record after payment: show exactly this |
| Tutorial steps | `Tutorial` remote: (step, of, tip, note?) | Steps and tips in `Rules/Tutorial`, `Rules/AbilityTutorial` |
| Development flags | `Config.Debug`, `Config.Abilities.*.Mode`, `Config.Physics.SpinHits`, `Config.Progress.Coins.Persist*` | Defaults are the shipped behaviour |

## Where the branches will meet

As of astra-review 985437c (13 files) against dev-shubhan:

- **Name clash avoided:** Astra's `Client/Presentation.luau` (pure layout helpers) is unrelated to the engineering
  event stream, which is named `Client/GameEvents.luau` so both can coexist.
- **`Theme.luau`:** Astra's hunks are in the top-level sizes and HUD sections (lines 46–549); the engineering side
  added `Theme.GameEvents` near `ItemEffects` (line ~1482). Expect a clean merge; re-run the type check.
- **`BuildInfo.luau`:** always conflicts. Take either side, then `bash tools/Stamp.sh` after the merge.
- **No overlap** in TopBar, ShotClock, PlayPanel, ItemName, ItemSlots, LeaveButton, LobbyButtons, Settings and Ui:
  the engineering side hasn't changed them since 7f9e540.
- **Astra's uncommitted** `CosmeticIcons.luau` and `CosmeticLooks.luau` edits: the engineering side hasn't touched
  either; cosmetic ids and catalog (`Shared/Progress/Cosmetics`) are unchanged.
- **Banner** gained an optional 4th argument (a tag for GameEvents). Client code that reads only three is unaffected.

## Engineering changes since 985437c that touch Astra's areas

- **Physics:** Astra's PHYSICS_REVIEW rail-order case is fixed (9441ffc: a sub-step where a rail or jaw comes before a
  ball contact replays in halves, `Physics.MaxPieces` 16; `tests/railorder.spec`, every fingerprint unchanged). The
  topspin speed-up is documented in PHYSICS_SPIN.md; `SpinHits "rails"` stays off for Daniel.
- **Economy:** ECONOMY_REVIEW fix 1 is done (18896a3): Coins, XP and the pots achievement count only the player's own
  balls (`EightBall.Stats.own`, Items.scoringPots' rule); the end screen's "Balls sunk" is unchanged. Fixes 2-5 are
  Daniel's (prices, 2v2 participation, rematch pay, partial-pay wording).
- **Shop and Inventory:** the Inventory has owned/locked and collection filters with set progress, a loading line and
  the server's refusals; the ability shop confirms before spending and shows refusals (2d7e4eb). Layout orders in
  InventoryPanel moved (Show 3, Chosen 4, count 5, grid 6, empty 7, notice 8).
- **Theme:** `Menu.ConfirmSeconds` added beside `InventoryWidth`; nothing else in the sections Astra edits.
- **Ratio:** `Config.Abilities.Ratio.HalfCountsForRail` (true, unchanged). Ratio's split still has no game event.
- **Light clients:** `Config.Debug.LightClients` (Studio only) skips the opening, city and season decoration for
  multi-client tests.
- **Cosmetic previews (44ca9a1, 2026-12-27; CosmeticPreview.luau, not CosmeticLooks or CosmeticIcons):** a ball set's
  ink-edge shell now sits 0.2 behind each ball's front (at 0.08 it covered the balls, which read as black), and ball
  sets no longer orbit; shot effects sway ±0.5 rad instead of orbiting, so the flat streak stays in view. Any new
  preview drawn as a thin strip or a shell needs the same care.
- **Inventory tiles (44ca9a1, 4de7a2c):** an "EQUIPPED" tag in mint at a tile's top right (the "NEW" tag stays top
  left and is left off the equipped tile), and the Victory count reads "victories".
- **Camera (2ae4a23):** the cinematic result hold counts from when the balls stop on screen; `EndHoldSeconds`
  0.5 → 0.35. The aim line and meter now come back 0.60 s after the balls stop (was 1.05 s).
- **Camera (31f4b2b, TopDownView `leave`):** leaving the top-down view after the character moved more than
  `Config.Camera.RefaceMoved` (2 studs) faces the normal camera at the table, same pitch. A restyled exit ease should
  keep that, or the "Join table" prompt ends up off screen and E can't join after a game.
- **Profile (2cae8c7):** a coin and "N Coins" under the XP bar (`Theme.ProgressUi.Profile.CoinsSize`). The Profile
  reads only Client/Progress and Client/CosmeticStore; restyle freely, keep it showing only what the record counts.
- **Table (aaf2213, step 2b):** TableBuilder copies each CSG cut to every table with the same pieces; the break sparks
  are smaller (`Theme.Effects.SparkBreakThickness` 0.6, `SparkBreakLength` 1.05: about 10 × 18 px at 1080p).
- **Poses:** emotes and victories drive R6 `Motor6D` joints (Client/CharacterPose). Roblox's 2027 joint upgrade is for
  R15 only, so this stays valid while the game is R6.

## Known limitations that affect visuals

- Real multiplayer hasn't been rechecked since 2026-12-25 (RELEASE_BLOCKERS C1): anything that shows other players'
  state needs a 2-player Server & Clients run. On this PC that needs about 5 GB available before Play.
- Test-harness trap: an MCP client call made while a camera ease is running (the opening's Play, a turn starting)
  puts the camera back to Scriptable when it returns; it looks like a frozen camera but isn't the game's.
- Bomb/Blast bursts, Vortex, Freeze Space and Ratio's split moment have no game event yet (GAME_EVENTS.md).
- StyLua is blocked by Windows Smart App Control on this PC as of 2026-12-26: format by hand to its style.
