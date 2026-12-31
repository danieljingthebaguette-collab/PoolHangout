# Touch controls

How Pool! plays by touch. The rules are GAME_SPEC's ("Taking a shot", "Using items"); this page says how they're built, what's tested and what still needs a look in Studio. **Nothing here has been seen on a phone or in the Device Simulator yet.**

## Where it lives

| File | What it does |
|---|---|
| `Client/Device` | `isTouch()`, `isPhone()`, `safeArea()` and `changed`. Its rules are in `Client/TouchDevice` (pure). A touch-screen laptop with a mouse is PC; a tablet with no mouse is touch, whatever else is plugged in |
| `Shared/TouchGesture` | What a finger going down, moving and lifting does, as a pure state machine. Power is `Shared/Pull`'s, the mouse's own rule |
| `Client/TouchControls` | Feeds it the fingers, and has the View, Lock, Cancel and Turn buttons, placed by `Client/TouchLayout` (pure) clear of a notch on either side: on a phone in the right column under the ability squares, on a tablet beside the meter. ShotController does what comes out, with the same state and remotes as the mouse |
| `Client/SpinSelector`, `Client/AbilityInput` | The spin card's finger drag, and the abilities' touch hints |
| `Config.Touch` | The phone limit, the tap's wobble, a fingertip's reach and the shortest cancel zone, in pixels |

## The controls

| To | Do this |
|---|---|
| Aim | Drag anywhere away from the cue ball and the cue; the aim turns as far as the finger sweeps round the cue ball |
| Shoot | Drag back from the cue ball or the cue and let go. With the aim locked, drag back from anywhere |
| Cancel a pull | Push back into the cancel zone and let go, or tap the Lock button |
| Lock, unlock | The Lock button: on a phone in the right column, under the ability squares; on a tablet beside the meter |
| Change view | The View button, over Lock |
| Ball in hand | Drag to move the ball, tap to put it down (a tap away from it moves it there first). Tap it to pick it up; a drag from it shoots |
| Call the 8's pocket | Tap the pocket |
| Spin | Tap the small ball, drag the dot, tap off the card |
| Abilities | Tap a square, hold a finger on the table to see what it would pick, lift to pick it. Cancel or the same square backs out |

One finger plays at a time and others are ignored, so a pinch does nothing. A touch is dropped, and lifting it does nothing, once what it was doing is over: the turn changes, the view or the menu opens, an ability starts or is cancelled, the spin card opens, or a mouse takes over. A touch the phone takes away (a system swipe) never shoots or picks.

## Power Shot's 150% pull

It fits on every screen measured, with the aim locked. The worst shot is the cue ball against a long rail, shooting straight across, with the pull running along the screen's short side. Numbers are from `tests/touchpull.spec.luau`, which reads the sizes from Theme and `Client/PhoneLayout`, at UI scale 100% and with the touch cancel zone below (80% and 125% fit too). "To spare" is the room left over between the top bar's cards and the bottom edge or home bar (shooting up), or between the ability squares (on a phone, the hint line) and the top edge (shooting down).

| Screen | Pixels a stud | The felt's share of the height | A 150% pull | To spare, up | To spare, down |
|---|---|---|---|---|---|
| PC, 1920 × 1080 | 78.1 | 58% | 746 px | 244 px | 180 px |
| Phone, 667 × 375 | 28.1 | 60% | 277 px | 54 px | 71 px |
| Phone, 800 × 360, notch | 25.4 | 56% | 252 px | 43 px | 60 px |
| Phone, 844 × 390, notch | 28.2 | 58% | 278 px | 48 px | 65 px |
| Phone, 932 × 430, notch | 32.0 | 59% | 312 px | 54 px | 71 px |
| Tablet, 1024 × 768 | 42.6 | 44% | 407 px | 271 px | 249 px |

- **The phones' numbers count on TopDownView's side reserves** being `phone.sideColumn` plus the notch at each side, which the lead is changing together with this. Before that the table is a little smaller.
- **On a phone, a strong shot off the near rail needs the aim locked.** Unlocked, a pull has to start near the cue ball, and there it runs out of screen at 41–43% power on the phones (it was 78–98% while the table was smaller), 64% on PC, where a pull can start anywhere anyway, and 95% on the tablet. Locked, it can start anywhere, so nothing is out of reach.

## The cancel zone by touch

**Proposal, built and on: at least 24 px by touch** (`Config.Touch.CancelReach`), half a 48 px fingertip, like `FingerReach`. GAME_SPEC says "about fingertip size on a phone". PC keeps `Config.Shot.CancelRadius`, and 0 turns the floor off.

| Screen | Cancel zone before | After | Most power unlocked, worst shot, before | After |
|---|---|---|---|---|
| Phone, 667 × 375 | 15.5 px | 24 px | 49% | 43% |
| Phone, 800 × 360 | 14.0 px | 24 px | 49% | 43% |
| Phone, 844 × 390 | 15.5 px | 24 px | 46% | 41% |
| Phone, 932 × 430 | 17.6 px | 24 px | 45% | 41% |
| Tablet, 1024 × 768 | 23.4 px | 24 px | 96% | 95% |

- **Why:** a finger may wobble 10 px (`TapSlop`) and still be a tap. The zone was 10 px on the smallest phone with the first phone layout, so a tap on the cue ball could slip out of it and shoot. With the bigger table it would be 14 px or more, so the floor is now about matching a fingertip, with room to spare over a wobble. The zone is now never smaller than that wobble, even with the floor off.
- **The cost:** every pull is up to 10 px longer. How far power takes to fill, and the speed it gives, are unchanged.

## Everything outside the shot (audit, 2026-12-30)

Every action that has a key, and how it's done by touch. Read from the code, not yet tried on a device.

| Action | Where | By touch |
|---|---|---|
| F, switch views | Client/ShotController.luau:911 | Our own View button (Client/TouchControls), at the right edge (on a tablet in the top-down view, beside the meter). It replaces Roblox's touch button |
| Space, lock | Client/ShotController.luau:889 | The Lock button |
| 1 and 2, abilities | Client/ShotController.luau:895 | Tap the square (Client/ItemSlots.luau:60) |
| Right-click, back out | Client/ShotController.luau:752 | The Cancel button; a pull cancels with Lock or by pushing back |
| Wheel or R, turn a Barrier | Client/AbilityInput.luau:296 | The Turn button |
| P, Z, B, X, C, V, the lobby | Client/LobbyButtons.luau:89 | The buttons themselves |
| E, join a table | Server/TableService.luau:324, Server/TutorialService.luau:805 | Tap the prompt: no hold, no line of sight needed, and Roblox's own prompt style, which takes taps |
| Esc, close a panel | Client/Panel.luau:323 | Every panel has a close button (Client/Panel.luau:318), at least 44 px on a phone |
| Enter, Play after the opening | Client/Intro.luau:547 | The Play button, and Skip |
| Leave, the end screen, reveals, Skip and Next | LeaveButton, EndScreen, RewardReveal, Tutorial | All buttons |
| G, emote | Client/CosmeticLooks.luau | The Emote button, in the normal view with an emote equipped |
| Turning a cosmetic preview | Client/CosmeticPreview.luau:214 | Drag it with a finger |
| R and K, testers' rack and camera | Client/PhysicsTestPanel.luau:218 | Keys only; testers' tools, left alone |

Words that still name a key on a phone: the banner "Anyone can take their seat: press E at the table" (Server/Match.luau).

## Phase 5's list against the code (audit, 2026-12-30)

"Spec" is the test that proves the rule in Lune. Specs can't see Roblox's own input, so everything still needs its Studio check.

| Task or rule | State | Spec |
|---|---|---|
| Aim by drag, pull from the ball or cue, Lock, cancel | Done | `touch.spec` |
| View button | Done | `touchlayout.spec` (its place); what it does is read through only |
| **Ball in hand by touch** | Done: drag to move, tap to put down, tap to pick up | `touch.spec`, "ball in hand". The legal spot is the mouse's own `EightBall.nearestCueSpot` |
| Call the 8's pocket | Done: tap the pocket, aim unchanged | `touch.spec`, "on the 8" |
| Item targets by tap, the nearest within a finger's reach | Done for balls and pockets; a spot just off the felt picked nothing, fixed in this pass | `touch.spec`, "choosing a target", "a tap picks", "a spot on the felt" |
| Tap a square to use it | Done (`Activated`) | None: read through only |
| The spin dot by finger | Done, one finger, the card clear of the pull | `phonelayout.spec` (the card fits); the drag has none, read through only |
| Tutorial tips name the touch controls | Done | `touchtips.spec`, new: no touch tip names a key or the mouse, and none is missing |
| Phone HUD layout, targets of 44 px | Done | `phonelayout.spec`, `touchlayout.spec`, `menutouch.spec` |
| Power Shot's 150% pull, PC rechecked | Done, fits | `touchpull.spec` |
| Table layout built once and reused | **Partly.** The aim line reuses it. Two per-frame draws still rebuild it: the called pocket's ring (Client/AimIndicator.luau, `showPocketRing`) and Pocket Block's preview (Client/ShotController.luau, `showPickPreview`) | None |
| 30 fps on a mid-range phone, readable text | **Not measured.** Needs a real phone | None |
| My real phone | **Not done.** Daniel's | None |

## Tested in Lune

`tests/touchdevice.spec` (the device rules), `tests/touchlayout.spec` (the buttons clear of a notch, the meter, the jump button and each other), `tests/touch.spec` (every phone rule above, and the power matching the mouse's), `tests/touchtips.spec` (the tutorial's touch wording) and `tests/touchpull.spec` (the table above).

## To check in Studio

The steps, task by task, are in `docs/agents/MOBILE-REPORT.md`. They need the Device Simulator on a phone in landscape, plus one pass on PC to confirm the mouse is unchanged. After that, 30 shots and a full game with abilities on a real phone, at 30 fps or more (BUILD_PLAN Phase 5).
