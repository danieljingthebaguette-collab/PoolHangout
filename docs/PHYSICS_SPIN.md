# Spin physics: energy, calibration and candidates

Measured 2026-12-26 (Shubhan's engineering brief) with `tools/SpinEnergy.luau`, which steps fixed shots through the real
physics one sub-step at a time. Reproduce any table below with `lune run tools/SpinEnergy.luau [setting=value…]
[only=free|side|hit|rail|audit]`. Regression tests: `tests/spinenergy.spec.luau`. Nothing here changed play: every
candidate is behind `Config.Physics.SpinHits` or a number, and the defaults keep all five NativeCheck fingerprints.

## The model, in its own units

Per unit mass, a ball's energy is ½v² + ½·(2/5)·(Rω)², a solid ball (I = 2/5 mR²). Approach A stores the **slip**, the
velocity of the point touching the cloth, so the rolling-axis spin is Rω = v − slip, and side spin is sz.

- **Strike:** a contact point `top` ball radii above centre gives slip = −5/2 × StrikeSpin × top × v₀ (`Simulate.spin`).
  A real cue gives Rω = 5/2 × top × v₀ from rest. Approach A starts a centre hit already **rolling** (no stun, an
  arcade choice matched to 8 Ball Duels), so its spin is "rolling plus the extra"; the extra is StrikeSpin times a
  real strike's.
- **Cloth:** friction against the slip at SlideFriction: the slip shrinks at 7/2 of it and the speed changes by 2/7 of
  what the slip loses. These are a sliding solid sphere's exact equations: energy only ever falls (test).
- **Hits:** a hit changes v and keeps the slip as it was (`SpinHits = "slip"`), which is what makes a centre-hit
  cue ball stop dead on a full hit (the spec's "no follow"): the rolling part of the spin vanishes at the hit.

## The 37% topspin speed-up: real, not an energy leak

| Full topspin (0.5 R), power | strike v₀ | slip | rolls after | rolling speed / v₀ | cloth took |
|---|---|---|---|---|---|
| 0.3 | 7.0 | −13.2 | 0.63 s | 1.37 | 39% of the strike's energy |
| 0.6 | 12.4 | −23.2 | 1.10 s | 1.37 | 39% |
| 1.0 | 25.0 | −46.9 | 2.23 s | 1.37 | 39% |

The ball speeds up because spin turns into speed through friction, while total energy falls: exactly a real ball's
behaviour. Without rolling friction it would reach 1 + 5/7 × StrikeSpin × top = 1.54 v₀; rolling friction during the
slide brings that to 1.37 at every power.

**The earlier "a real ball gains about 7%" comparison was right but not the fair one.** A real ball struck at 0.5 R
rolls at 5/7 × 1.5 = 1.07 v₀, but a real centre hit rolls at only 0.71 v₀, while ours keeps 1.00. Compared fairly, as
the gain over a centre hit at the same strike speed: real +0.36 v₀, ours +0.54 v₀. **Our follow and draw are 1.5× a
real ball's, which is StrikeSpin itself.** `StrikeSpin = 1` would match real physics exactly on the cloth.

## The real defect: drawn balls gaining energy at cushions

Keeping the slip through a cushion means a drawn ball's slip still points at the cushion after it bounces, so the
cloth pushes it away faster. Straight into the end cushion from 2 studs, full draw:

| power | speed off the cushion | fastest afterwards | ratio | a real ball |
|---|---|---|---|---|
| 0.3 | 3.39 | 4.73 | **1.40×** | slows |
| 0.6 | 8.16 | 12.12 | **1.49×** | 1.02× |
| 1.0 | 17.84 | 21.16 | **1.19×** | 1.05× |

Across 600 seeded spin shots (5 object balls, any spin and power), 111 cushion sub-steps added energy, 6.2% of all
the strikes' energy together; 24 ball hits added 0.4% (the hit removing the rolling part deepens a drawn ball's
backspin). Shots without spin: never. It's bounded (the slip only shrinks on the cloth, so it can't loop), but a
drawn ball leaving a cushion faster than it arrived is the kind of thing players read as a bug.

## Candidates (none switched on)

`SpinHits` "capped" never lets a hit leave a ball spinning faster than before it (Rω keeps its new direction at its
old size); "rails" does that at cushions, lids, frozen balls and barriers only.

| | full-draw rebound, power 0.6 | draw off an object ball, 0.6 / 1.0 | cushion energy rises | ball-hit rises | follow, 0.6 |
|---|---|---|---|---|---|
| today (slip, StrikeSpin 1.5) | 1.49× | −0.33 / −0.35 | 111 (6.2%) | 24 (0.4%) | +0.32 |
| **rails** | **1.02×** | **−0.33 / −0.35 (unchanged)** | **0** | 21 (0.3%) | +0.32 |
| capped | 1.02× | −0.14 / −0.16 | 0 | 21 (0.2%) | +0.32 |
| StrikeSpin 1 (slip) | 1.30× | −0.19 / −0.22 | 53 (2.8%) | 11 (0.1%) | +0.20 |
| capped + StrikeSpin 1 | 1.00× | +0.01 / −0.03 (draw gone) | 0 | 12 (0.1%) | +0.20 |

(Draw and follow: the cue ball's rolling speed after a full hit 3 studs on, over its speed at the hit.)

**Recommendation for Daniel: `SpinHits = "rails"`, StrikeSpin left at 1.5.** It removes the one result that isn't
physically defensible (a cushion speeding a ball up by up to 49%) and changes nothing else: neutral shots, follow,
draw off object balls, side spin and every ability play exactly as today. The ball hits' small rises that remain are
the arcade rule that every moving object ball counts as rolling; they're intentional and bounded. Whether spin should
also be weaker (StrikeSpin 1, real-ball strength) is a feel question for the recordings calibration, not a defect:
it makes draw a third weaker and hard to use at long range.

Switching costs: the spin and side-spin NativeCheck fingerprints change (expected; neutral, placements and enhancers
stay), and the change needs the native Studio check like any Simulate change.

## Other measurements

- **Side spin:** never moves a ball by itself on the cloth (no massé: the path matched a no-spin shot to 0.0000
  studs). Full right english at full power starts at sz −46.9 and fades at SideDecay 3/s², so it outlasts the roll.
- **Time to rolling:** slip / (3.5 × SlideFriction): 0.6 s for a soft full-spin shot, 2.2 s at full power, so a
  full-power follow keeps accelerating for about 50 studs (3 table lengths, several cushions on a real table).
- **Stun:** a quarter draw (−0.25 R at StrikeSpin 1.5) makes slip ≈ v, Rω ≈ 0: the cue ball slides with no spin and
  stops dead on a full hit at every power, as in real pool.

## Rail before ball (2026-12-26, from Astra's review)

Astra found an ordinary shot whose foul call depended on the time step: the cue ball grazes the right cushion 0.0012
studs before it reaches the 1, both inside one 1/960 s sub-step. Every ball hit in a sub-step ran before any rail, so
production logged "ball, rail" and passed the shot; at 1/3840 s and finer it was "rail, ball", a `noRail` foul. The
same happened with a pocket's jaw: a cue ball that really touches the jaw first was sent into the 3, then scratched.

**Fix:** a sub-step where a ball in a ball contact also touched a rail, or went into an open pocket, longer ago in that
sub-step is played again in halves (at most `Physics.MaxPieces`, 16), so the two land in different pieces. Every other
sub-step runs whole, exactly as before: all six NativeCheck fingerprints are unchanged.

**How often:** in 13,863 random grazing shots from legal spots by cushions and corner pockets, none changed verdict
(before or after), against 8 and 32 times finer references. It's a real defect with a definite answer, but rare.
`tests/railorder.spec.luau` pins both cases, their mirror images, a ball-first control and agreement with a 16 times
finer step. The aim indicator (Physics/Preview) already showed the rail first.

Not changed: later trajectories still differ between step sizes after several hits (sensitive multi-ball paths, as
with any fixed-step simulation); only the order of contacts within one sub-step was wrong.

## Recommendation for Daniel: SpinHits "rails" (2026-12-26)

Turn on `Config.Physics.SpinHits = "rails"`. Measured on 45 bank shots (3 powers, full draw to full follow, left,
none and right side): today 5 cushion contacts add energy, up to 1.54× (a drawn ball leaving a cushion faster than it
arrived); with rails none do. What players can do with spin stays: side spin bends the rebound exactly as today
(−19.8° / −30.0° / −55.7° for left, none and right at 60% power), draw off an object ball is unchanged, and every
shot without spin, follow or draw at a cushion is untouched. Switching changes the spin and side fingerprints (the
neutral, placements and enhancers ones stay), so NativeCheck's spin values get new numbers that day; the rails
candidate already matches native (592203427). `StrikeSpin` 1.5 (follow 1.5× a real ball's) is a separate feel
question that waits on recordings.
