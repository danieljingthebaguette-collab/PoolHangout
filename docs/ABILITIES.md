# The storyboard's abilities: proposed specs

Proposals from Claude (2026-12-16) for Daniel and Shubhan to approve, change or replace with the official ability design document. Each ability shows in the collection as "Coming soon" (`live = false` in `Shared/Progress/Abilities.luau`) until its spec is approved; eight of them now exist as development prototypes that only testers can give themselves (Development status, below), and none is in normal games. Today's 5 abilities keep working meanwhile. Every number would live in `Config`.

**Balance aim:** rarer means more unusual, not stronger. Each ability has a situation where it's the best pick, a cost or risk, and an answer the other side can play. Commons are simple and reliable; Epics are strong but take skill or timing to pay off. Items still never change what counts as a foul or a win (GAME_SPEC).

**Storyboard rules kept for all of them:** pressing 1 or 2 selects (a white highlight) without using; pressing it again deselects; a left-click uses it. The storyboard also asks for an animation of about 3 seconds on use that doesn't count against the shot clock, and for slot 2 to move up into slot 1 once slot 1 is used.
- **Recommendation:** keep the use animation to 1 second or less. 3 seconds paused on every use adds up over a 3–5 minute game, and its notes say it doesn't like big pop-ups.
- **Decision needed:** whether these two rules replace today's (instant use, slots stay put).

## Development status (2026-12-19)

Built as development prototypes only: `Config.Abilities.Dev` lists them, they're given only through the owner-only test panel, they never enter the reward pool or a normal match's item bar, and every number is provisional in `Config.Abilities`. All four use the storyboard flow (select, activate with a paused animation, place).

| Ability | Physics | Placement and lifetime | On screen | Tests | Live in Studio |
|---|---|---|---|---|---|
| Spring Pad | cushion range, launch, cap, one hit per collision per ball (`HitGap`) | snaps to the nearest cushion; pockets, overlap, one per side | pad, preview, crack, spring, break | springpad.spec, placements.spec | yes, vs Coach |
| Barriers | 4 rail segments round its outline (round ends), two-hit durability, one hit per collision per ball, gone from the shot once broken | free; 4 turn steps (wheel or R); on the felt, clear of balls, pockets and other barriers; one per side; ball in hand can't go inside one (server) | block, preview, crack, break chips | placements.spec | yes: 2 hits logged at 0.05 s and 1.00 s (broke), removed after; again 2026-12-27 (0.13 s and 1.54 s, broke, the `abilityDestroyed` cue played, nothing left on the table) |
| Vortex | pull toward its centre on moving balls, linear falloff, never speeds a ball up (speed clamped), so it adds no energy and every shot ends | area; centre on the felt; one per side | turning disc, preview | placements.spec | placed and drawn; the bend itself only in tests |
| Freeze Space | no slowdown and spin held inside; a ball slower than `CreepSpeed` slows normally, a vortex overlapping it wins, and the time cap is the last backstop | area; one per side | icy disc, preview | placements.spec | placed, drawn, shot ended normally |

| 200% Shot | none needed: power past 1 already gives speed in step | one shot; refused on the break while `DoubleShot.OnBreak` is off (it would leave at 125 studs/s) | the meter's orange stretch rescales to 200% | enhancers.spec | a 2.00 shot accepted, 2.05 ignored |
| Bomb Ball | at the cue ball's first hit, balls within `Reach` of the cue ball are pushed away (not the hit ball unless `PushHitBall`, never frozen ones), each capped at the break's speed; computed in the simulation, never by Roblox physics | one shot | the use banner only (no burst effect yet) | enhancers.spec | activated and shot, no errors |
| Infinite Spin | side spin doesn't fade on the cloth this shot; cushions still halve it; a stopped ball drops it so the shot ends | one shot | the use banner only | enhancers.spec | activated, a 0.80 shot with full side spin accepted and logged ("side 0.50"), no errors (2026-12-27); the screen-against-server comparison wasn't valid (Coach had shot again) |

| Parry | none | a guard until the end of the other side's next turn, one per side; their first ability while it's up (on either flow) is spent and does nothing ("Parried!"), and the guard goes; a refused target doesn't trigger it; `Parry.Blocks` "any" or "targeted" | the refusal badge only | enhancers.spec | 2 players (2026-12-21): Player2's Barrier parried, spent, both screens and the server agree; a second ability that shot refused ("One ability per shot") |
| Ratio (stand-in) | the first time the cue ball touches the marked ball this shot, that ball leaves `Ratio.Boost` times as fast if the marker was stopped within `Window` of `Sweet` (capped at the break's speed); otherwise nothing. No extra balls | pick any ball but the cue ball and the 8; a marker sweeps 0→1→0 every `SweepSeconds`, the click stops it; one shot | a ring on the ball and "Ratio 7:3 ★" text (placeholder) | enhancers.spec (2 tests) | solo: malformed target refused, mark with boost 1.6, "ratio hit on ball 6" in the shot log |

**2-player Server & Clients run (2026-12-21):** Parry vs a real Barrier; a Barrier placed (an off-table spot refused), hit once by a foul shot that hit only it ("no ball hit"), then the other player's ball in hand stopped at it with the new note; Spring Pad on the foot cushion before a break; Bomb Ball; Infinite Spin with full side spin; Vortex placed by one player and seen by the other; an ability tried out of turn ignored; Leave while placing Freeze Space ended the game cleanly with nothing left on either screen. After every shot both clients and the server had all 16 balls in the same place to 3 decimals (one exception was the test tool firing a ball-in-hand shot without the screen's own shot code; not reachable by a player). Not covered: seat takeover with effects on the table (needs a 3rd client), a rematch after abilities (needs a game played to the 8), 2v2.

**Vortex strength, measured (2026-12-21, real physics in a Studio server):** a ball rolling past 2 ball radii from the centre ends this far sideways: 30% (the spec) 0.1–0.2 ball widths; 50% 0.2–0.4; 70% 0.3–0.6; 90% 0.3–0.7. Never faster, every shot ends. Recommendation: try 70% in a playtest; unchanged until Daniel decides.

**Vortex strength, measured again (2026-12-25, `lune run tools/VortexLab`: identical shots past one vortex, 1-3 ball radii off its centre, at 4, 10 and 20 studs/s).** The spec's model (a pull of `Strength` times the cloth's slowdown) bends a ball by the square of the time it spends inside, so only slow balls feel it: at 0.3 a 4 studs/s roll bends 0.05-0.14 ball widths and a 10 studs/s shot 0.01; even at 4 (13 times the spec) a medium shot bends 0.16 while a slow one nearly stops (21% of its speed left). No single `Strength` is useful at both speeds. Built beside it, behind `Vortex.Model = "turn"`: the pull bends a ball by `TurnRate` per stud travelled at the centre, whatever its speed (the same cap: never faster, the cloth still slows it, so every shot ends).

| TurnRate | bend at 1 / 2 / 3 ball radii off (every speed) | speed kept leaving it | shot length |
|---|---|---|---|
| 0.5 | 1.0 / 0.9 / 0.4 ball widths | 87-98% | +0.01-0.05 s |
| **1** | **2.2 / 2.1 / 0.9** | 74-97% | +0.02-0.1 s |
| 1.5 | 3.8 / 4.2 / 1.5 | 61-94% | up to +0.2 s |
| 2 | 6.4 / 5.9 / 2.4, a slow ball held | 49-92% | up to +1 s |
| 3 | balls curl round it and back | 30-82% | up to +3 s |

**Recommendation: `Model = "turn"`, `TurnRate = 1`** (provisional): a pass near the centre bends about two ball widths at any power, readable and useful for curving round a blocker, with nothing held and shots barely longer; 2 and up starts holding and orbiting balls. The default stays `"slow"` until it's switched, because the placements fingerprint (NativeCheck's 4th) covers vortex shots: switching it changes that fingerprint, which must then match again in Lune and on a native Studio server. tests/placements.spec checks the turn model bends the same at 10 and 20 studs/s, never speeds a ball up, and ends a shot aimed at the centre.

## Development status, 2026-12-25 (later)

- **Vortex** runs the speed-independent model in development (`Model = "turn"`, `TurnRate` 1, Shubhan's decision). Identical shots, 2 ball radii off the centre: the old model bent a 4 / 10 / 20 studs/s shot 0.11 / 0.01 / 0.00 ball widths, the new one 1.84 / 2.09 / 2.10, keeping 75-87% of the speed, never faster, nothing held (`lune run tools/VortexLab`). NativeCheck's placements fingerprint changes as expected, 692757477 → 1356624346; the other four are unchanged. `"slow"` brings the old one back.
- **Ratio, fixed against chosen** (2026-12-26, 400 shots each at the marked ball, 30-90% power, the same seeds; `tests/ratiocombos.spec` runs both against Spring Pad, Barriers, Vortex, Freeze Space, Bomb Ball, Infinite Spin and the 200% Shot: every shot ends, nothing passes the break's speed, the half never stays, scores or counts as the first ball hit, and each plays the same twice). Split in 232 of 400 (the rest missed the marked ball first).

  | Mode | Object balls potted | The marked ball travels | A foul made legal by the half's cushion |
  |---|---|---|---|
  | none (no Ratio) | 65 | 2.90 studs | – |
  | fixed 70/30 | 53 | 2.58 | 5 |
  | chosen 80% | 52 | 2.69 | 3 |
  | chosen 50% | 51 | 2.25 | 21 |
  | chosen 20% | 42 | 1.35 | 89 |

  Splitting always takes speed off the marked ball, so Ratio is a positional tool, not a power one. The chosen split gives more control (a soft 20% half moves the ball 1.35 studs instead of 2.58) at the cost of a timing skill. **The rule question:** the half touching a cushion counts as "a ball touched a rail after the first hit" today, which lets a low split rescue shots that would foul (89 of 400 at 20%). `Ratio.HalfCountsForRail` (true, today's behaviour) switches it; **false is recommended**, so only real balls satisfy the rule. Still Daniel's: which mode, and whether balls the half knocks in count (they do today).
- **Vortex stress** (2026-12-26, `lune run tools/VortexLab [rate]`: a full rack, 40 shots a spot including breaks, against the same shots without it). At `TurnRate` 1, a vortex at the centre, by a corner pocket, on a long cushion, on the rack or two overlapping changed what dropped in 0-23% of shots, made shots 0.01 s longer to 0.41 s shorter on average (it bends balls into cushions and other balls) and at most 1.37 s longer, and held a moving ball inside for at most 1.67 s. At `TurnRate` 3, the same picture, shots at most 0.84 s longer. No shot hit the time cap, no ball sped up without a hit, nothing orbited or stayed trapped (placements.spec "Vortex stress", rates 1 and 3). The strength is a feel question for playtests, not a safety one: up to 3 is safe for the physics.
- **Ratio split** (`Ratio.Mode = "split"`, a playable prototype of the storyboard's split; `"boost"` is the stand-in): stop the marker on the sweet spot and the cue ball's first touch splits the marked ball. It keeps 70% of its speed (the "7" of 7:3), turned about 16° one way, and a temporary half leaves touching it with the other 30%, turned the other way. The half bounces off balls, cushions and barriers like a ball, but it never scores: `Simulate.dropped` leaves it out, dropping just removes it, and it's gone when the shot ends, so the rules, the stats and the next layout only ever see the 16 real balls. With no room beside the ball (the felt's edge, a ball or a barrier) nothing splits. It's all inside the deterministic physics, so the server and every screen see the same half; screens draw it as a see-through copy of the ball (`Theme.ItemEffects.SplitHalfTransparency`). No network change. Tested in enhancers.spec (70:30, touching not overlapping, turned apart, off the sweet spot nothing, boxed in nothing, 151 shots near the foot rail where halves drop: none ever in the drops). Not yet seen live. **Questions for Daniel:** does the half hitting a ball first count for anything (today: no, the marked ball was already the first hit), and should the split be 7:3 always or follow where the marker stopped?
- **Ratio variable** (`Ratio.Mode = "variable"`, a second prototype beside the 70:30 baseline, 2026-12-26): the marker's stop point is the split itself: anywhere between `VariableMin` 0.2 and `VariableMax` 0.8 the marked ball keeps that share of its speed and the half takes the rest; outside, nothing. It turns a hit-or-miss timing window into a choice (a soft 20:80 nudge or a hard 80:20 drive), the split never adds energy (keep² + rest² ≤ the ball's speed²), and the server already receives the marker's stop (the `turn` it checks in `Items.mark`), now passed to the physics as `effects.ratio.share`. Everything else is the split mode's (temporary half, no scoring, gone at the end). Tested in enhancers.spec. Not yet seen live. **Still Daniel's:** the same two questions, and one the split raises in both modes: an object ball the half knocks in counts as pocketed for the rules like any other ball, so the half can help or hurt the shooter.
- **Combinations** (tests/combos.spec, 24 seeded shots each): Spring Pad + 200% Shot, Spring Pad + Infinite Spin, Vortex + Barriers, Vortex + Freeze Space, Bomb Ball + Barriers, Freeze Space + Infinite Spin, every placement at once, every enhancer at once, the five items under Vortex and a Barrier, Ratio + Vortex. Every shot ends by slowing (never the time cap), no ball passes the break's speed, combinations with nothing that launches are never faster than the same shot with no abilities, every ball ends on the felt or in a pocket, frozen balls never move, and the same shot plays the same twice. All pass.
- **Parry against every ability** (enhancers.spec): with `Blocks = "any"`, each of the 8 others is spent and does nothing, asks for no target, places and turns on nothing, the guard goes, the shot's one ability is used up, and the next shot works; with `"targeted"`, 200% Shot and Infinite Spin pass and the guard stays.
- **Found, not changed (spin, provisional):** ordinary topspin with no ability speeds the cue ball up after the strike: at full topspin and soft power it leaves at 7.03 studs/s and peaks at 9.64 (×1.37); ×1.22 at 0.3 top. A real ball struck at half a radius above centre gains at most about 7%. The cause is `Physics.StrikeSpin` 1.5 (spin 1.5 times a solid sphere's), which waits on calibration against recordings (BUILD_PLAN Core spin). Not changed: ordinary spin isn't to be touched without the calibration.

**Ratio, what the prototype is and isn't:** the storyboard says the marked ball "splits into different ratios when hit". A real split adds a ball mid-game, which needs these decisions first: (1) both halves must go down, or either? (2) a half's size and mass; (3) can the 8 or the cue ball be marked (prototype: neither); (4) what the marker's timing changes. Compared: real extra balls (rules and fingerprint changes, not built), a split-impact effect (the stand-in built: timing rewards a stronger hit), a ratio-based direction split (the hit ball's speed shared between two directions; deterministic, no extra ball; a good next step if Daniel wants a "split" feel), a drawn-only split (visual, no rules). The marker's value comes from the client like power does: a cheater could always send the sweet spot, as an aimbot could aim perfectly; the server checks it's a finite number from 0 to 1.

`tools/NativeCheck.luau` has a fourth fingerprint for placement shots and a fifth for the enhancers, all matched in Lune, a native Studio server and a client (2026-12-19: 692757477 and 440575062).

**200% Shot, the readings:** (1) the meter goes to 200% at twice the full pull and speed rises in step, like Power Shot (built: `Max = 2`); (2) every pull's speed doubles, so a gentle pull goes twice as far (not built: it makes soft shots hard to control); (3) a fixed 200% shot with no pull needed (not built: it skips the skill). Reading 1 keeps the slingshot feel and reuses Power Shot's checks. Its catch: 2× the full pull is about 13.2 studs plus the cancel zone, so like Power Shot's 150% it may not fit on screen for a cue ball near a rail (BUILD_PLAN's Power Shot check). **Questions:** is it allowed on the break (`OnBreak`), and should it replace Power Shot, as ABILITIES.md proposes?

**Infinite Spin, the readings:** literal infinite spin would never end a shot, so it isn't built that way. Side spin held on the cloth is built: it bends every cushion bounce for the whole shot, and each cushion still uses up half, so it can only add a little speed (at most about 5%, as ordinary side spin already does). Holding draw or follow for the whole roll isn't built: the cloth would keep pushing the ball backwards or forwards with nothing to use it up, which adds energy. **Question:** is side-only what Daniel wants?

**Parry, the readings:** (1) a guard set on your turn that stops their next ability (built: the storyboard's "reaction" without any reaction timing, decided entirely on the server, so ping can't change the result); (2) a real-time reaction, pressing a key in a short window as they use theirs (not built: a 150 ms ping would decide who wins the window, and the server would have to wait for it); (3) reflecting the ability back at them (not built: many abilities have no sensible "back"). **Questions:** "any" or "targeted" (`Parry.Blocks`): should it also stop the other side's Power Shot, which doesn't touch you? Should their ability come back to their slot instead of being spent?

**Aim line and ball in hand (2026-12-21):** the aim line now stops at a standing Barrier exactly where the shot first touches it (`Geometry.barrierRails`, the same outline Simulate uses), and a held cue ball stops at a barrier's edge with "Can't put the cue ball in a barrier" above the squares. Vortex and Freeze Space change the roll after it starts, so the line doesn't bend for them; their areas are drawn instead.

**Bomb Ball, the question:** should the hit ball be pushed too (`PushHitBall`)? ABILITIES.md says "every ball within 4 ball widths"; the prototype leaves it out by default so a full hit doesn't double up.

**Rules questions these raise** (not decided; today's behaviour in brackets): does a barrier count as a rail for "a ball touches a rail after the first hit" [yes: it's a rail event]; does the cue ball hitting only a barrier count as "nothing hit" [yes, a foul, as proposed]; may a barrier touch a cushion [no: it must keep `PocketClearance` from pockets and stay inside the cushions, but may touch them].

**Tuning notes:** at the proposed 30% a Vortex bends a medium-speed pass by about a sixth of a ball width, hard to notice; try 60–80% (`Vortex.Strength`) in a playtest. Freeze Space's `CreepSpeed` (1 stud/s) decides how long a slow ball can glide inside it.

**Known gaps:** the ball-in-hand preview on screen doesn't yet avoid barriers (the server refuses the shot, so the cue ball can't end up inside one, but the screen gives no hint); the aim indicator ignores barriers, vortices and spaces; Coach ignores all of them.

## Placements (objects on the table)

### Barriers (Common)
A wall placed anywhere on the felt; it breaks after being hit twice by any ball.
- **Proposed:** 3 ball widths long, turned to follow the mouse wheel or by 45° steps. It can't overlap a ball, a pocket mouth or another barrier. Balls bounce off it like a rail (about 73%). It lasts until 2 hits or the end of the other side's next turn.
- **Counter:** it blocks both sides' shots, and two hits break it.
- **Questions:** can it be placed touching a cushion? Does the cue ball hitting it first count as "nothing hit" (a foul)? Proposed: yes, like a rail.

### Spring Pad (Common)
A pad on a cushion that launches whatever ball hits it at 100% extra speed, twice, then breaks. Placed by moving an outline that snaps to the nearest point on a cushion. It can't sit over a pocket's mouth, and must fit completely on one cushion.
- **Proposed:** 2 ball widths long. A ball leaving it keeps its bounce angle at twice its speed, capped at full-power speed so it never breaks the physics' step size. It cracks after the first hit and breaks after the second, with a short crumble and a spring popping out. It lasts until 2 hits or the end of the other side's next turn.
- **Questions the storyboard asks Claude to raise:**
  1. Does any ball trigger it, or only object balls? Proposed: any ball, so the cue ball can use it for position, and both sides can use it.
  2. "100% additional": double the speed it arrived with (proposed), or a fixed launch speed? Doubling rewards hard shots; a fixed speed makes soft banks wild.
  3. Two pads at once, from both sides? Proposed: at most one per side on the table.
  4. Should the aim line show the boost? Proposed: yes, the bounce line through the pad, since the aim line already shows rails.
- **Visual references to gather:** a trampoline or pinball bumper (Daniel picks, for tone only).

### Vortex (Uncommon)
A swirl on the felt that pulls passing balls toward its middle.
- **Proposed:** a circle 4 ball widths across. Balls inside are pulled toward the centre at about 30% of the normal slowdown rate. The pull is a gentle bend, not a stop. The ball resting inside isn't moved until something hits it. It lasts until the end of the other side's next turn.
- **Counter:** it bends the other side's shots too, and a ball can be banked around it.
- **Physics note:** a pull needs care to stay deterministic (no `sin`/`cos`; only arithmetic and `sqrt`), so the native check still matches.

### Freeze Space (Uncommon)
An area with no friction: balls keep their speed across it.
- **Proposed:** a patch 5 ball widths across. Inside, balls don't slow at all. Today's Oil Slick (balls slow at a quarter) is the gentler version.
- **Recommendation:** Freeze Space replaces Oil Slick once it's built, so the two don't overlap.

## Enhancers (change how the cue or balls behave)

### 200% Shot (Common)
- **Proposed:** for one shot, the meter fills to 200% at 2× the full pull, and speed rises in step. Power Shot (150%, the whole turn) becomes this. Trade-off: twice the power on one shot, instead of 1.5× all turn.
- **Physics note:** a 200% shot is 50 studs/s, still inside one physics step (the break is 62.5), so no physics change is needed.

### Parry (Uncommon)
- **Proposed:** a reaction ability. Used on your turn, it sets a guard that lasts until the end of the other side's next turn. The first ability they use against you fails, and both are spent. It's useless if they use nothing.
- **Counter:** they can wait it out by holding their ability.

### Ratio (Rare)
Mark a ball; time a moving marker on it; when it's hit, it splits where the marker stopped.
- **Proposed:** the ball splits into two half-size balls of the same number that each count as that ball. Sinking either counts, and both must go down. The split happens on the first hit.
- **Questions:** does a split ball need both halves sunk? (Proposed: yes, which makes it a cost to use on your own ball and an attack on theirs.) Can the 8 be marked? (Proposed: no, like Freeze.)
- **Hard part:** changing the number of balls mid-shot touches the physics and rules more than any other ability. It's the last to build, with its own tests and native check.

### Bomb Ball (Rare)
- **Proposed:** the cue ball bursts on its first hit, pushing every ball within 4 ball widths away from it. Blast Ball pushes from the hit ball; Bomb Ball pushes from the cue ball, reaches further and pushes harder (60% of full speed at contact). Blast Ball becomes this.

### Infinite Spin (Epic)
- **Proposed:** for one shot the spin never fades: side spin keeps changing the angle at every cushion, and draw or follow lasts the whole roll. It's strong for position, but takes skill to use, since the spin selector is already there.
- **Note:** builds on the existing spin physics (`Config.Spin`). It needs the spin decay switched off for that shot only, so shots without it keep today's fingerprint.

## Moving from the 5 abilities to the 9 (proposal, nothing built)

Today players own and equip the 5 live abilities; the 9 are in the collection as "Coming soon". ABILITIES.md proposes three replacements: Power Shot → 200% Shot, Blast Ball → Bomb Ball, Oil Slick → Freeze Space. Freeze and Pocket Block have no replacement. Nobody loses anything they own without Daniel's approval; this is the plan to approve or change.

1. **Switch on per ability, never in bulk.** An approved ability gets `live = true` in `Shared/Progress/Abilities.luau`, leaves `Config.Abilities.Dev`, and its tests and a playtest pass first. Ids stay as they are: the item ids already equal the collection's (`barriers`, `shot200`, …).
2. **Replacing an ability keeps what players paid for.** When an old ability is retired, every record that owns it gets its replacement for free (a versioned SaveData migration, like v1 → v2, run on load, written in the Coin ledger as a grant, not a purchase). A player who already owns the replacement gets the refund amount instead (`Unlock.refund`).
3. **Loadouts follow.** The migration swaps the retired id for its replacement in the saved loadout, in the same slot; `Loadout.clean` already drops anything not live, so a loadout can never hold a retired id.
4. **Retired, not deleted.** A retired ability stays in the catalogue with `live = false` and a `retired` note, so old records and logs still read, and the migration can be rerun safely (it's idempotent: owning the replacement already means nothing more is given).
5. **Starters.** New players' 3 starters (today Power Shot, Freeze, Oil Slick) would become 200% Shot, Freeze, Freeze Space.
6. **Test it on copies first.** The in-memory test store (PROGRESSION.md, "Testing saves without real data") with v2 records owning every combination, then a real-DataStore test in a separate test experience, never this place's live data.

**Decisions needed:** whether each replacement happens at all (Power Shot and 200% Shot could both stay); free replacement versus Coins back; and when (all at once in one update, or one ability per weekly update).

## Order to build, once approved
1. Spring Pad (the storyboard's worked example)
2. 200% Shot and Barriers (Commons, so the starters can switch)
3. Freeze Space and Vortex
4. Parry, Bomb Ball and Infinite Spin
5. Ratio, last

**Security check (2026-12-21, by reading Server/Match):** ActivateAbility and PlaceAbility act only for the current shooter, while their clock runs and no ball rolls, inside `Abilities.ActivateCooldown`, and only for testers (`PhysicsTestAccess`) while `Abilities.DevOnly` is on; in a published server a tester is the place's owner, and only while `Debug.PhysicsTestLive` is on (turned off before launch). Every target goes through `Items.place`/`Items.markSpot` on the server (a malformed Ratio target errored before 609c451; now refused). GiveItem is testers only and accepts only known item ids. CancelAbility has no rate limit; it only drops the sender's own pending placement, so it's harmless. No development ability can be rolled, bought or equipped (7719561).
