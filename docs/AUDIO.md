# Audio

Every sound the game plays, where it comes from, and what's still waiting for a pick. Only free, authorized clips:
today that's the five placeholder pool sounds from the free "Pool Table SFX" set on the Creator Store
(`Config.Sounds`). Final sounds are Daniel's pick (BUILD_PLAN Phase 3, "Pick the music and final sounds"); nothing
here uploads or inserts audio.

## Table sounds (Client/TableView)

Played from each screen's replay of the server's shot, at the ball's position, fading with distance
(`FullVolumeDistance` 10 to `SilentDistance` 60 studs), so each table sounds like its own. Volume follows how hard
the hit was (the square root of its share of full-power speed), and only the loudest `MaxPerFrame` (4) play in one
frame, so a break isn't a wall of clicks.

| Sound | When | Clip |
|---|---|---|
| Cue strike | the cue reaches the cue ball (the shooter's own in Client/ShotController, Daniel's file) | `CueStrike` |
| Ball hit | two balls touch; under `LightHitShare` (15%) of full speed the light clip | `BallHit`, `BallHitLight` |
| Cushion | a ball meets a cushion, lid, frozen ball or barrier | `RailHit` |
| Pocket | a ball drops | `Pocket` |

## Cues (Client/Audio, from GameEvents)

`Config.Sounds.Cues`: each names one of the clips above with a volume (times the sound setting), a pitch and a
`gap`, the least time between two of the same cue. `false` plays nothing until a sound is picked. Each cue reuses one
Sound in `SoundService.GameSounds`, so nothing piles up. Table cues play only for the table this screen follows.

| Cue | Event | Placeholder |
|---|---|---|
| `yourTurn` | `turnChange` to this player | light hit, pitched up |
| `abilityActivated` | `abilityActivated` | rail, pitched up |
| `abilityDestroyed` | a Spring Pad or Barrier breaks | ball hit, pitched down |
| `parry` | a Parry blocks an ability | rail, low |
| `foul` | `foul` or `scratch` | rail, very low |
| `victory`, `defeat` | `matchResult` for this player's own game | pocket, up / down |
| `purchase` | the server confirmed a buy, box or ability unlock | pocket, high |
| `equip` | the server confirmed an equip | light hit |
| `refused` | the server refused a request | rail, very low and quiet |
| `levelUp`, `achievement` | from the game's reward summary | pocket, high |
| `uiClick` | (hook only, not wired to buttons) | none |
| reveals | box openings and ability rolls (Client/RewardReveal, Client/BoxReveal) | pocket and rail |

Ambience: `Config.Sounds.Ambience` (false today) names a looping sound for the rooftop, at `AmbienceVolume` times
the music setting. The music setting drives `SoundService.Music`; nothing plays in it yet.

## Waiting on Daniel

- Final clips for every row above, the music and the rooftop ambience. To use one: insert it in Studio from a free,
  properly licensed source, put its `rbxassetid://` in `Config.Sounds` under a new name, and point the cue's `clip`
  at it.
- Whether to split the sound setting into separate effects and interface volumes (one slider today).
