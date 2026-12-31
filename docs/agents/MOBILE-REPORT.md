# Mobile report (Claude 3, branch launch-mobile)

TASK M1 | COMMIT 0891903 | FILES src/Client/Device.luau, src/Client/TouchDevice.luau (its pure rules), Config.Touch (new), tests/touchdevice.spec.luau | CHECKS tests 531 passed, selene, luau-lsp, NativeCheck same | STUDIO-CHECKS Device Simulator on a phone: `Device.isTouch()` and `isPhone()` true, `safeArea()` leaves out the notch; on a tablet `isPhone()` false; without the simulator both false and `safeArea()` the whole window | REQUESTS none | DECISIONS none
- `safeArea()` counts from the screen's real top left (a ScreenGui with IgnoreGuiInset) and doesn't leave out Roblox's top bar.
- A touch-screen laptop with a mouse is PC. A tablet with only a keyboard or gamepad is still touch, since it has no mouse to aim with.
- The phone limit, a shorter side under 500 pixels, is `Config.Touch.PhoneShortSide`, not yet checked on devices.

TASK M3 | FILES src/Client/TouchControls.luau (new), src/Client/ShotController.luau | CHECKS tests 555 passed, selene, luau-lsp, NativeCheck same | STUDIO-CHECKS below | REQUESTS below | DECISIONS none
- ShotController: 22 small edits, no `Cue.show`/`Cue.place`/`cue.part` line. Two mouse-code lines change: the mouse now also needs `not Device.isTouch()` to aim or move the held ball. One mouse block in `pointerBegan` only lost its touch-only `if` around it (`git diff -w` shows it).
- The View button is still Roblox's own touch button for the F action, as before.
- Studio checks (Device Simulator, iPhone landscape, `Config.Debug.Coach` on, Table1), none of it seen yet:
  1. Your turn: Lock shows beside the meter, the View button is on screen and neither it, Lock, the meter nor the hints overlap.
  2. Drag on empty felt: the aim turns with the finger. Drag back from the cue ball: the meter fills. Let go: it shoots.
  3. Tap Lock, then drag back from anywhere: it pulls and the aim holds. Drag forward again and let go: no shot, still locked.
  4. Tap Lock mid-pull with a second finger, and separately open Roblox's menu mid-pull: no shot when the finger lifts.
  5. Ball in hand (let the clock run out on Coach's side): drag moves the ball, a tap puts it down, a tap on it picks it up, a drag from it shoots.
  6. On the 8: tap a pocket, the ring moves there and stays; the aim doesn't move.
  7. Pinch on the table: nothing jumps. Leave the view mid-pull: no shot.
  8. PC, simulator off: aim, Space, pull, right-click cancel, ball in hand and calling a pocket all as before, and no Lock button.
- Request, lead: `TopDownView`'s `reserve.left` reads `UserInputService.TouchEnabled`; it should be `Device.isTouch()`, or a touch-screen laptop leaves room for a Lock button it doesn't show.
- Request, UI: "Lock aim to pull from anywhere" is GAME_SPEC's hint, but `Theme.Controls.Width` (200) likely cuts it short; the phone layout needs a wider row. The F reminder's key box should say "View" when `Device.isTouch()`.

TASK M4 | FILES src/Client/SpinSelector.luau (and two stray blank lines out of ShotController) | CHECKS tests 555 passed, selene, luau-lsp, NativeCheck same | STUDIO-CHECKS below | REQUESTS below | DECISIONS none
- `Spin.set` keeps the dot inside `Config.Spin.MaxOffset`, as for the mouse. The mouse's drag code is the same; its snap to the centre moved into a function both use.
- Studio checks (Device Simulator, phone landscape, your turn), not seen yet:
  1. Tap the small ball: the card opens right of the Lock button, covering neither it nor the meter, and fits the screen.
  2. Drag the dot with a finger past the ring: it stops at the ring. Lift near the centre: it snaps to it. A second finger does nothing.
  3. With the card open, drag on the felt: nothing aims or pulls, and a tap off the card closes it. Then shoot: the spin applies and resets.
  4. PC: the card opens where it always did and the mouse drags the dot as before.
- Request, UI: the card's close button (22 px) and Reset (26 px) are under 44 px; tapping off the card also closes it, but both should grow in the phone layout.

TASK M5 | FILES src/Client/AbilityInput.luau, src/Client/TouchControls.luau, src/Client/ShotController.luau (touch branches) | CHECKS tests 555 passed, selene, luau-lsp, NativeCheck same | STUDIO-CHECKS below | REQUESTS below | DECISIONS none
- Tapping a square already works (ItemSlots' `Activated`). Then a finger on the table shows what it would pick, and lifting it picks: the nearest ball or pocket within `Config.Touch.FingerReach` (24 px) or the mouse's own radius, whichever is more (`TouchGesture.nearest`, in tests/touch.spec). Lifting off the felt picks no spot.
- While an ability waits for its target, Cancel takes the Lock button's place, and a Turn button shows under it for a Barrier.
- Studio checks (Device Simulator, phone landscape, items from the Give buttons), not seen yet:
  1. Freeze: tap its square, hold a finger near a ball: the icy ring is on the nearest. Slide to another, lift: that one freezes. On the 8: the refusal shows and you can pick again.
  2. Pocket Block and Oil Slick the same way. Cancel, and tapping the square again, both back out without using it.
  3. Barrier (development): drag shows it, Turn turns it (a second finger works), lifting places it. Ratio: lifting near a ball marks that ball.
  4. While choosing, no touch aims or shoots. Afterwards Lock is back.
  5. PC: 1 and 2, the previews under the mouse, right-click, wheel and R all as before, with no Cancel or Turn button.
- Request, UI: the ability squares are about 35 px on a 375 px high phone (100 at 1080), under the 44 px target.

TASK M6 | FILES tests/touchpull.spec.luau, docs/MOBILE.md, Config.Touch, src/Client/TouchControls.luau, tests/touch.spec.luau | CHECKS tests 561 passed, selene, luau-lsp, NativeCheck same | STUDIO-CHECKS Device Simulator, small phone: a tap that wobbles a little still taps, and a touch about a fingertip from the cue ball pulls | REQUESTS below | DECISIONS none
- A 150% pull fits on all six screens with the aim locked: 118 px to spare at worst on the smallest iPhone, 180 px at 1920 × 1080. No Config.Aim or Config.Shot change.
- Unlocked, against the near rail, phones reach 102-137% and a 1024 × 768 tablet 96%.
- Fixed from M3: the tap's wobble was in ball radii, only 6 px on a small phone. It's 10 px now, and grabbing the cue ball reaches at least a fingertip (24 px).
- The spec copies Theme's HUD sizes, since Lune can't load Theme. Request, UI: when the phone layout changes the reserves, tell Mobile so the spec and the table in MOBILE.md are redone.
- Proposal, lead: the cancel zone is about 10 px on small phones, where GAME_SPEC says fingertip size. Look again once the phone layout has enlarged the table.
