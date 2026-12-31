# Review: U19 game feel (M21, Mobile worker, read-only for UI's files)

Reviewed on dev-shubhan 0fd0943: src/Client/GameFeel.luau, FeelDraw.luau, FeelBudget.luau, FeelMaths.luau, and U19's
changes in Effects.luau, ItemEffects.luau and Shake.luau (0e62999), together with Mobile's EffectLevel (M19) and the
M20 CosmeticLooks. Line numbers are at 0fd0943. Nothing in UI's files is changed here; the findings in Mobile's own
code are fixed in the same commit as this file (last section).

## Findings, worst first

### 1. High: every table's effects play on every screen and share one budget
- **Where:** FeelDraw.luau:191 `strike`, :228 `breakHit`, :249 `goldPocket`, :294 `rail`, :402 `placed`, :552 `removed`,
  :612 `impact` and :622 `blastEcho` never check the table. GameFeel.luau:198-256 calls them for each GameEvents
  message, and those come from every table: TableView replays every table's shots on every screen, and ItemsChanged and
  the foul banners are sent with FireAllClients. Only the foul pulse (:93) and the shakes check `FeelBudget.here`.
- **Failure:** on a full 24-player server, 12 tables' strikes, breaks, ability uses, pad hits and placements build
  parts, SurfaceGui rings and tweens on every client, including phones. They all take the same `FeelBudget.begin` slots
  (FeelBudget.luau:64) and the same flash history (:74). On a phone at "minimal" (4 effects, 1 flash a second), one
  break across the room (a puff slot and a break slot) plus another table's Spring Pad (a rail band slot and a flash)
  means your own table's Power Shot wave is skipped and your foul's edge pulse is refused.
- **Fix:** add `near: (tableModel) -> boolean` to `FeelBudget.setup`. Shake passes `here(t)`, or the table's felt being
  within a new `Theme.Feel.NearDistance` (about 40 studs; tables are 26 apart) of `workspace.CurrentCamera`. Each
  FeelDraw entry point above starts with `if not FeelBudget.near(tableModel) then return end`, and so does GameFeel's
  parry (:243). Only flashes from a table that is `here` count against the flash history.

### 2. High: `screenFlashes` is never read, so screen flashes play when they're switched off
- **Where:** GameFeel.luau:92-96 (the foul's edge pulse) and :106-110 (the edge glow used with Reduced motion or past
  the effect cap). FeelBudget's `Caps` type has `screenFlashes`, but nothing checks it.
- **Failure:** EffectBudget sets `screenFlashes = false` for Reduced motion, reduced flashing and "minimal". A player who
  turned on reduce flashing (or picked Reduced motion) still sees the red edge pulse on every foul, and a gold or cream
  edge glow at the end of every game. The Reduced motion path relies on that glow.
- **Fix:** `foul`: `if FeelBudget.here(t) and FeelBudget.caps().screenFlashes and FeelBudget.flash() then`. `celebrate`:
  the fallback glow needs `caps().screenFlashes` too. When it's off, show nothing on the screen; the end screen still
  says who won.

### 3. Medium: two separate counts for "effects at once" and "flashes a second"
- **Where:** FeelBudget.luau:64-77 keeps its own slots and flash history. Client/Effects.luau has its own `MaxParts`.
  CosmeticLooks (victory bursts, halos) had none at all.
- **Failure:** EffectBudget's contract (EffectLevel's header) is per screen: "the most flashes a second anywhere on the
  screen", "the most effects playing at once on this screen". A legal-8 win plays GameFeel's gold burst and
  celebration, the winner's victory burst, halo and spotlight, and the item removal looks all at once, each module
  under its own count. Flashes from two modules can add up to more than 3 a second.
- **Fix:** M21 adds the shared counts: `EffectLevel.begin(seconds)` and `EffectLevel.flash()`, on Shared/EffectBudget's
  `slots()` and `flashes()`, with tests. CosmeticLooks uses them now. Shake.luau:91 should pass both into
  `FeelBudget.setup`, and `FeelBudget.begin` and `flash` should call them. FeelMaths' own versions keep their tests.

### 4. Medium: delayed pieces survive a table reset
- **Where:** FeelDraw.luau:123-124 (`ring` with a delay: ripples, the blast echo), :304 (`bands` after `TwinGap`) and
  :481-512 (the lid slam's ring, dust and shake after `SlamSeconds`). Each checks only `felt.Parent`.
- **Failure:** at game end the server sends ItemsChanged nil (Match.luau:639) and FeelDraw.clear runs
  (ItemEffects.luau:679). A delay that was already scheduled then makes a new "Feel" folder and draws on the cleared
  table: a 200% Shot's second band, a Freeze Space ripple, or a Pocket Block slam with its dust and screen shake, all
  after the table has reset. The same happens if the game ends from a Leave inside the 0.16 s slam.
- **Fix:** keep a per-table `cleared: { [Model]: number }` counter in FeelDraw that `clear` increases. Capture it when
  the delay is scheduled, and return early in the delayed function if it has changed.

### 5. Medium: per-table maps keep tables that are gone
- **Where:** GameFeel.luau:30-34 (`breakNext`, `breakHitNext`, `eightAt`, `legalAt`, `usedAt`) are cleared only by
  `rack` (:193). ItemEffects.luau:659 (`placedAt`) is cleared only by ItemsChanged nil.
- **Failure:** TutorialService destroys a room's folder and its table (TutorialService.luau:287) on Skip, on finishing
  and after each Training replay. `breakNext[room] = true` (set by the room's rack) is never cleared. The same goes for
  the 8 step's `eightAt` and the ability course's `usedAt` and `placedAt`. Every tutorial or Training run keeps one
  destroyed Model, and its tables, for the rest of the session.
- **Fix:** the first time either module sees a table, connect `tableModel.Destroying:Once(...)` to clear all of its
  entries (GameFeel: `forget(t)`, `breakNext[t] = nil`; ItemEffects: `placedAt[t] = nil`). CosmeticLooks had the same
  leak and is fixed this way in M21.

### 6. Low to medium: a catch-up ItemsChanged replays every placing look
- **Where:** ItemEffects.luau:675-735 (`feel`). With `placedAt[t]` nil, every effect on the table counts as new.
- **Failure:** a player who takes over a seat, or joins the server mid-game, gets the table's whole state in one
  message (Match.luau:275). Every frozen ball's crystals, every oil ripple and every lid slam then play at once, with a
  shake if they're at the table, though nothing was just placed.
- **Fix:** let the first ItemsChanged a table gets on this screen set `placedAt` with no looks (a
  `known: { [Model]: true }` set, cleared on Destroying). Looks play only for changes after that.

### 7. Low: per-frame work in the orbit, and caps read per piece
- **Where:** FeelDraw.luau:377-391 starts one thread per orbit piece, each looping on `task.wait()`: 6 resumes a frame
  per orbit, per table (finding 1 multiplies it). :73 reads `FeelBudget.caps()` for every piece.
- **Fix:** one Heartbeat (or RenderStepped) per orbit that moves all of its pieces and disconnects when they're gone.
  After M21, `EffectLevel.caps()` returns the frozen caps with no copy, so reading caps per piece now costs nothing.
  Before M21 each read cloned a table, and Shake.luau:68 did the same on every hit event.

### 8. Low: watchers never see the legal 8, and a nil table would error
- **Where:** GameFeel.luau:229-235. `matchResult` comes from GameOver, which only the game's players get
  (Match.luau:671). The 8's `pocket` event reaches every screen. At :233, `legalAt[nil]` errors if GameOver ever sends
  a nil model.
- **Fix:** add `if not tableModel then return end`. Whether watchers get the gold burst is UI's call; if they should,
  key it off the Banner result message, which everyone near the table gets.

### 9. Low: the feel screen sits over the HUD
- **Where:** GameFeel.luau:189. `Theme.Feel.DisplayOrder` is 1, and the aim indicator and HUD ScreenGuis use the
  default 0.
- **Failure:** the foul's red band (7% of the screen at each edge, :70-73, 0.55 see-through, 0.5 s) goes over the top
  bar's cards and clock, the power meter at the left, and, on phones, the controls column at the right edge. Ball in
  hand starts during it. It's brief and doesn't reach the aim line or a ball.
- **Fix:** acceptable as it is. If it bothers players, give it DisplayOrder -1, or keep the band out of the meter's and
  controls column's strips.

## Checked and fine
- Reduced motion: `caps.camera` is false, so no shakes (FeelBudget.shake, Shake.shake). FeelDraw only fades: no
  scatter, puffs or rays, and the orbit falls back to bands.
- Covering the play: the rings sit under the balls (`WaveHeight` 0.06 r, `RippleHeight` 0.02 r). Puffs start 1.3 r
  behind the cue ball and fly backwards. The rail looks are outside the felt (`RailOut` 0.7 r, past a ball touching
  the cushion). The gold rays point out of the table over the plates. The aim line is a ScreenGui, so nothing in the
  world covers it.
- Lifetimes: every piece has its own Destroy delay and lives in the table's "Feel" folder, which a rack clears. Screen
  frames have their own delays. The GameEvents listeners and the one ScreenGui live as long as the module, by design.
- Caps: each burst keeps to `caps.particles` (FeelMaths.pieces), Neon only with light accents (FeelDraw.luau:73), and
  flashes go through a 1-second history.
- Effects.luau's flame scale stays under its `MaxParts`. ItemEffects' bigger flames only follow a strike past 100%.

## Fixed in Mobile's own code (M21)
- `EffectLevel.caps()` cloned a table on every call. It was called every frame by each animated cue, twice (caps and
  samples), and by the ball glow, Shake's hit events and FeelDraw's pieces. Now EffectBudget.caps is frozen and
  `caps()` returns it (tests/effectbudget.spec: frozen, can't be changed).
- New shared counts for finding 3: `EffectBudget.slots()` and `flashes()` (at most 3 a second whatever rate is asked;
  only the last second is kept), and `EffectLevel.begin(seconds)` and `EffectLevel.flash()`
  (tests/effectbudget.spec).
- CosmeticLooks:
  - Animated cue ribbons no longer build a NumberSequence every frame: only when a piece's transparency changes.
  - A cue farther than `Theme.CosmeticMotion.CueAnimateDistance` (45 studs) from the camera holds its last frame,
    though it's always drawn once. This covers the "unwatched tables" case for cosmetics.
  - The ball glow's breathing walked every table with GetChildren and FindFirstChild each frame. It now walks only the
    lights paintBalls made.
  - Destroyed tables (tutorial and Training rooms) drop their `shooters` entry and their trail, which also ends the
    trail's wait loop, which polled forever if a room went mid-shot.
  - Victory bursts and the Trophy halo take an `EffectLevel.begin` slot, and the halo is Neon only with light accents.
  - tests/feelreview.spec checks these in the source.
- Left as is (low): the plain "Shift" cue colour cycle still walks the cue's descendants each frame
  (CosmeticLooks.paintCue). It runs only for cues with `Shift` and no animated skin.
