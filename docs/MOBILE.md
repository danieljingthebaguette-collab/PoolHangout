# Touch controls

How Pool! plays by touch. The rules are GAME_SPEC's ("Taking a shot", "Using items"); this page says how they're built, what's tested and what still needs a look in Studio. **Nothing here has been seen on a phone or in the Device Simulator yet.**

## Where it lives

| File | What it does |
|---|---|
| `Client/Device` | `isTouch()`, `isPhone()`, `safeArea()` and `changed`. Its rules are in `Client/TouchDevice` (pure). A touch-screen laptop with a mouse is PC; a tablet with no mouse is touch, whatever else is plugged in |
| `Shared/TouchGesture` | What a finger going down, moving and lifting does, as a pure state machine. Power is `Shared/Pull`'s, the mouse's own rule |
| `Client/TouchControls` | Feeds it the fingers, and has the View, Lock, Cancel and Turn buttons, placed by `Client/TouchLayout` (pure) clear of a notch on either side. ShotController does what comes out, with the same state and remotes as the mouse |
| `Client/SpinSelector`, `Client/AbilityInput` | The spin card's finger drag, and the abilities' touch hints |
| `Config.Touch` | The phone limit, the tap's wobble and a fingertip's reach, in pixels |

## The controls

| To | Do this |
|---|---|
| Aim | Drag anywhere away from the cue ball and the cue; the aim turns as far as the finger sweeps round the cue ball |
| Shoot | Drag back from the cue ball or the cue and let go. With the aim locked, drag back from anywhere |
| Cancel a pull | Push back into the cancel zone and let go, or tap the Lock button |
| Lock, unlock | The button beside the meter |
| Change view | The View button |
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

## Everything outside the shot (audit, 2026-12-30)

Every action that has a key, and how it's done by touch. Read from the code, not yet tried on a device.

| Action | Where | By touch |
|---|---|---|
| F, switch views | Client/ShotController.luau:911 | Our own View button (Client/TouchControls), beside the meter in the top-down view and at the right edge in the normal one. It replaces Roblox's touch button |
| Space, lock | Client/ShotController.luau:889 | The Lock button |
| 1 and 2, abilities | Client/ShotController.luau:895 | Tap the square (Client/ItemSlots.luau:60) |
| Right-click, back out | Client/ShotController.luau:752 | The Cancel button; a pull cancels with Lock or by pushing back |
| Wheel or R, turn a Barrier | Client/AbilityInput.luau:296 | The Turn button |
| P, Z, B, X, C, V, the lobby | Client/LobbyButtons.luau:89 | The buttons themselves |
| E, join a table | Server/TableService.luau:324, Server/TutorialService.luau:805 | Tap the prompt: no hold, no line of sight needed, and Roblox's own prompt style, which takes taps |
| Esc, close a panel | Client/Panel.luau:323 | Every panel has a close button (Client/Panel.luau:318), but it's about 27 px on a phone |
| Enter, Play after the opening | Client/Intro.luau:547 | The Play button, and Skip |
| Leave, the end screen, reveals, Skip and Next | LeaveButton, EndScreen, RewardReveal, Tutorial | All buttons |
| **G, emote** | Client/CosmeticLooks.luau:344 | **Nothing: no way to emote by touch** |
| Turning a cosmetic preview | Client/CosmeticPreview.luau:214 | Mouse only. It turns by itself, so nothing is hidden |
| R and K, testers' rack and camera | Client/PhysicsTestPanel.luau:218 | Keys only; testers' tools, left alone |

Words that still name keys on a phone: "Watch from above, F" (Client/Hints.luau:196) and "Press 1 or 2 to use it" (Client/AbilitiesPanel.luau:27).

## Tested in Lune

`tests/touchdevice.spec` (the device rules), `tests/touchlayout.spec` (the buttons clear of a notch, the meter, the jump button and each other), `tests/touch.spec` (every phone rule above, and the power matching the mouse's) and `tests/touchpull.spec` (the table above).

## To check in Studio

The steps, task by task, are in `docs/agents/MOBILE-REPORT.md`. They need the Device Simulator on a phone in landscape, plus one pass on PC to confirm the mouse is unchanged. After that, 30 shots and a full game with abilities on a real phone, at 30 fps or more (BUILD_PLAN Phase 5).
