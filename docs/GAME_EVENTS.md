# Game events

`Client/GameEvents.luau` is one stream of what just happened, for effects, sounds, animation and UI (built
2026-12-26 for Astra's visual work). It's display only: every event comes after the fact, from this screen's replay of
the server's shot or from a message the server already sent, so nothing listening can change the game.

```lua
local GameEvents = require(script.Parent.GameEvents)
local stop = GameEvents.on("pocket", function(event)
	-- event.kind, event.at (os.clock()), event.order (only goes up), plus the fields below
end)
-- stop() disconnects; call it when your screen or table goes away
```

- Listeners must not yield. One that errors is reported once with `warn` and never stops the others.
- **Rate limits:** ball and cushion hits are the loudest `Config.Sounds.MaxPerFrame` of each frame (the same few the
  sounds play), then spaced per table by `Theme.GameEvents.MinGap` (0.03 s). Spacing resets at each turn.
- **Order:** within a frame, events arrive in the replay's order; `order` lets a queue keep it.
- **Prediction:** the shooter's screen starts a shot before the server's copy arrives (`cueStrike.predicted`), then
  switches to the server's numbers mid-shot without repeating events.

## Events

| kind | from | fields |
|---|---|---|
| `cueStrike` | replay start, every screen at the table | `table`, `speed` (studs/s), `dirX`, `dirY` (table space), `predicted` |
| `ballHit` | replay | `table`, `id` (the lower ball id; the cue ball is 0), `share` (0–1 of full-power speed), `part` |
| `cushion` | replay | `table`, `id`, `share`, `part` (cushions, lids, frozen balls, barriers) |
| `pocket` | replay | `table`, `id`, `share` (1), `part`; a ball id ≥ `Simulate.SPLIT_BASE` is Ratio's temporary half |
| `abilityImpact` | replay | `table`, `item` (`"springPad"` or `"barrier"`), `index`, `id` (the ball) |
| `abilityDestroyed` | replay | `table`, `item`, `index`: that pad or barrier broke on this hit |
| `shotSettled` | ShotResolved | `table`: the balls are at rest where the server says |
| `rack` | ShotResolved with rack spins | `table`: a fresh rack |
| `turnChange` | TurnStarted | `table`, `shooter` (Player, Coach's model, or nil when no turn is on), `ballInHand` |
| `foul` | Banner tag | `table`, `foul` (EightBall's Foul: `"wrongBall"`, `"nothingHit"`, `"noRail"`, or `"timeout"`), `text` |
| `scratch` | Banner tag | `table`, `foul` = `"scratch"`, `text` |
| `parry` | Banner tag | `table`, `text`: someone's ability was blocked by a Parry |
| `abilityActivated` | ItemUsed, AbilityActivated | `table`, `seat`, `item`, and `target` (ItemUsed) or `waits` (needs a place next) |
| `matchResult` | GameOver (players of that game only) | `table`, `headline`, `winner` (`"A"` or `"B"`), `won` (this player's side won; nil if not in it) |
| `purchase` | CosmeticResult, ProgressResult | `what` (`"buy"`, `"box"`, `"unlock"`), `id` |
| `equip` | CosmeticResult, ProgressResult | `id` (a cosmetic; nil for a loadout) |
| `reveal` | CosmeticResult `open`, ProgressResult `roll` | `what`, `id`, `duplicate` |
| `refused` | CosmeticResult, ProgressResult | `why` |
| `rewards` | CoinsEarned | `coins`, `why` (Rewards.forGame's reasons), `xp` |
| `levelUp` | CoinsEarned summary | `from`, `to` |
| `achievement` | CoinsEarned summary | `name`, `coins` |
| `mastery` | CoinsEarned summary | `id` (ability), `tier` |

Reward events carry exactly what the server's summary says it gave (read back from the saved record), never an
estimate.

Sounds for these events: Client/Audio and docs/AUDIO.md.

## Not covered yet

- Bomb Ball's and Blast Ball's bursts, Vortex and Freeze Space entries, and Ratio's split moment have no event of
  their own (the sim records them in `sim.blast`, `sim.bomb`, `sim.split`; ItemEffects draws them).
- The shooter's own cue-strike sound plays in `Client/ShotController.luau` (Daniel's file), not from `cueStrike`.
- Crate openings: `Client/RewardReveal` (the server has already decided and saved the item before the reveal plays;
  see ASTRA_HANDOFF.md).
