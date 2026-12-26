# Engineering handoff for Astra's visual branch

Written 2026-12-26 from dev-shubhan for the `astra-review` worktree. Nothing of Astra's has been merged; this says what
the engineering side provides and where the two branches will meet. Keep it current when a contract below changes.

## Where things stand

- **Branch** dev-shubhan; the latest commit and cloud version are in BUILD_PLAN's Status (the last cloud save is v649).
- **Protected, never stage or overwrite:** `src/Client/Cue.luau`, `src/Client/ShotController.luau`,
  `src/Client/Intro.luau` (Daniel's uncommitted work). Changes they'd need go in as separate patches.
- **Checks:** `echo '{}' | bash .claude/hooks/check.sh` (lint, types, tests), `lune run tests/run [word]`,
  `lune run tools/NativeCheck` (five physics fingerprints, which must not change from visual work).
- **Deploy to Studio** (Script Sync is not used): `bash tools/Stamp.sh`, serve `src/` with `lune run tools/ServeSrc`,
  run `tools/StudioDeploy.luau` in Studio, stop ServeSrc, then `bash tools/Preflight.sh` and `tools/StudioPreflight.luau`
  must report the same fingerprint (ARCHITECTURE "Deploy preflight").
- **Code layout and rules:** docs/ARCHITECTURE.md; every colour, font, size and effect timing in `Theme.luau`, every
  gameplay number in `Config.luau`, UI built in code.

## Contracts the visual work can build on

| What | Where | Notes |
|---|---|---|
| Game events: cue strike, hits, cushions, pockets, fouls, scratches, turns, Parry blocks, ability impacts and breaks, results, Coins, XP, level-ups, achievements, mastery | `Client/GameEvents.luau`, docs/GAME_EVENTS.md | Display only, rate-limited, ordered. Subscribe with `GameEvents.on(kind, fn)` and keep the returned stop function |
| Sounds | `Config.Sounds` ids, `TableView.playSound(part, name, share)` | Per-ball Sound instances, the loudest `MaxPerFrame` a frame, scaled by the Sound setting. New sound kinds: listen to GameEvents and play through `playSound`, so volume and the per-frame cap apply |
| Cosmetics: ids, kinds, collections, looks, previews, boxes, the reveal | docs/VISUAL_HANDOFF.md | Ids are forever. Looks never touch physics |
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

## Known limitations that affect visuals

- Real multiplayer hasn't been rechecked since 2026-12-25 (RELEASE_BLOCKERS #1): anything that shows other players'
  state needs a 2-player Server & Clients run.
- Bomb/Blast bursts, Vortex, Freeze Space and Ratio's split moment have no game event yet (GAME_EVENTS.md).
- StyLua is blocked by Windows Smart App Control on this PC as of 2026-12-26: format by hand to its style.
