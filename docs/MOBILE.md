# Touch controls

How Pool! plays by touch. The rules are GAME_SPEC's ("Taking a shot", "Using items"); this page says how they're built, what's tested and what still needs a look in Studio. **Nothing here has been seen on a phone or in the Device Simulator yet.**

## Where it lives

| File | What it does |
|---|---|
| `Client/Device` | `isTouch()`, `isPhone()`, `safeArea()` and `changed`. Its rules are in `Client/TouchDevice` (pure). A touch-screen laptop with a mouse is PC; a tablet with no mouse is touch, whatever else is plugged in |
| `Shared/TouchGesture` | What a finger going down, moving and lifting does, as a pure state machine. Power is `Shared/Pull`'s, the mouse's own rule |
| `Client/TouchControls` | Feeds it the fingers, and has the Lock, Cancel and Turn buttons. ShotController does what comes out, with the same state and remotes as the mouse |
| `Client/SpinSelector`, `Client/AbilityInput` | The spin card's finger drag, and the abilities' touch hints |
| `Config.Touch` | The phone limit, the tap's wobble and a fingertip's reach, in pixels |

## The controls

| To | Do this |
|---|---|
| Aim | Drag anywhere away from the cue ball and the cue; the aim turns as far as the finger sweeps round the cue ball |
| Shoot | Drag back from the cue ball or the cue and let go. With the aim locked, drag back from anywhere |
| Cancel a pull | Push back into the cancel zone and let go, or tap the Lock button |
| Lock, unlock | The button beside the meter |
| Change view | Roblox's own touch button for the F action, "View" |
| Ball in hand | Drag to move the ball, tap to put it down (a tap away from it moves it there first). Tap it to pick it up; a drag from it shoots |
| Call the 8's pocket | Tap the pocket |
| Spin | Tap the small ball, drag the dot, tap off the card |
| Abilities | Tap a square, hold a finger on the table to see what it would pick, lift to pick it. Cancel or the same square backs out |

One finger plays at a time and others are ignored, so a pinch does nothing. A touch the phone takes away (a system swipe) never shoots or picks.

## Power Shot's 150% pull

It fits on every screen measured, so nothing needs to change. The worst shot is the cue ball against a long rail, shooting straight across, with the pull running along the screen's short side. Numbers are from `tests/touchpull.spec.luau`, at UI scale 100% with today's HUD. "To spare" is the room left over between the top bar's cards and the bottom edge (shooting up), or between the ability squares and the top edge (shooting down).

| Screen | Pixels a stud | A 150% pull | To spare, up | To spare, down |
|---|---|---|---|---|
| PC, 1920 × 1080 | 78.1 | 746 px | 244 px | 180 px |
| Phone, 667 × 375 (1334 × 750) | 17.5 | 167 px | 118 px | 150 px |
| Phone, 800 × 360 (2400 × 1080) | 16.0 | 153 px | 117 px | 150 px |
| Phone, 844 × 390 | 18.9 | 180 px | 120 px | 149 px |
| Phone, 932 × 430 | 22.6 | 216 px | 124 px | 148 px |
| Tablet, 1024 × 768 | 42.6 | 407 px | 271 px | 250 px |

- **On touch this needs the aim locked.** Unlocked, a pull has to start near the cue ball, and against the near rail it runs out of screen at 102–137% on the phones and 96% on the tablet. On the tablet that's short of even a normal full shot.
- **The table is small on phones today.** The HUD's top and bottom bands are fixed pixels, about half of a 375 px screen, so a ball is about 8 px across. If the phone layout makes the table bigger, the pull grows with it: rerun the spec with the new sizes. The limit is about 90% of the screen's height, if the table filled it.
- **The cancel zone is about 10 px on the smallest phones,** where GAME_SPEC says about fingertip size. It's `Config.Shot.CancelRadius`, the same distance as on PC. Proposal for the lead: leave it until the phone layout is in, then look again.

## Tested in Lune

`tests/touchdevice.spec` (the device rules), `tests/touch.spec` (every phone rule above, and the power matching the mouse's) and `tests/touchpull.spec` (the table above).

## To check in Studio

The steps, task by task, are in `docs/agents/MOBILE-REPORT.md`. They need the Device Simulator on a phone in landscape, plus one pass on PC to confirm the mouse is unchanged. After that, 30 shots and a full game with abilities on a real phone, at 30 fps or more (BUILD_PLAN Phase 5).
