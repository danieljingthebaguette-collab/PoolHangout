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

TASK M9 | COMMIT 05a51ef | FILES src/Client/TouchLayout.luau (new, pure), tests/touchlayout.spec.luau (new), src/Client/TouchControls.luau, src/Client/ShotController.luau (the F action and touch branches), src/Client/AbilityInput.luau, src/Client/SpinSelector.luau | CHECKS tests 641 passed, selene, luau-lsp, NativeCheck same | STUDIO-CHECKS below | REQUESTS none | DECISIONS none
- View is our own button now, since Roblox places its touch button itself and nothing could prove it stays clear. F's `BindAction` no longer asks for a touch button; on PC F does the same as before.
- 48 cases: four phones, notch left, right or both, UI scale 100% and 125%, and the screen inside or under the notch. The buttons now also grow with the UI scale, like the meter.
- Studio checks (Device Simulator, a phone with a notch, then turned round): View, Lock, Cancel and Turn clear of the notch, the meter, the spin card, the tray, the thumbstick and the jump button. View switches both ways, also when it isn't your turn.

TASK M8 | FILES src/Client/Tutorial.luau | CHECKS tests 641 passed, selene, luau-lsp, NativeCheck same | STUDIO-CHECKS below | REQUESTS the touch wording below | DECISIONS none
- Fixed (in M9's commit): the `view` step waited for the F key, so a phone player would have been stuck there with only Skip. The View button reports it now. Cancel also counts for the lesson on putting an ability back.
- `Remotes.Tutorial`'s client handler takes an optional 6th value, `touchTip`, and shows it by touch. Nothing sends it yet, so phones still read the PC words until the lead's part is in. PC strings are untouched.
- Request, lead (the text is in the protected Shared/Rules): add an optional `touchTip` to these steps, and send it as the 6th value at the four `Remotes.Tutorial:FireClient` calls in TutorialService that send a tip (`note` and `ack` before it, nil where they're missing today). Steps not listed name no key. All are within the specs' word limits (17 and 20).

| Step | Touch wording |
|---|---|
| Tutorial `join` | Walk to Coach's table and tap Join table. |
| Tutorial `breakShot` | Drag to aim. Drag back from the cue ball for power, let go. |
| Tutorial `spin` | Tap the white ball over the power. Drag the dot: high rolls on, low pulls back. |
| Tutorial `ballInHand` | End your turn. Coach fouls: drag the cue ball, tap to place it, shoot. |
| Tutorial `view` | Tap View to switch views. |
| Tutorial `eight` | Tap a pocket to call it, then sink the 8 there to win. |
| AbilityTutorial `JOIN_TIP` | Abilities lesson: walk to Coach's table and tap Join table to start. |
| STEPS `select` | Tap the Spring Pad's square to pick it. Nothing is used yet. |
| STEPS `deselect` | Tap its square again to put it back. |
| STEPS `activate` | Tap its square, then tap the table to use it. |
| STEPS `cancel` | The pad snaps to a cushion. Red means no. Tap Cancel to back out. |
| STEPS `place` | Use the pad again, drag to a cushion where it isn't red, let go. |
| STEPS `enhancer` | Tap 200% Shot's square, tap the table, then pull past 100%. |
| STEPS `counter` | Coach's Parry stops your next ability. Tap Bomb Ball's square, then the table. |
| STEPS `comboPad` | Now two abilities in one turn. Use the Spring Pad and place it. |
| STEPS `comboShot` | Use 200% Shot and drive the cue ball into the pad. |
| BASIC_STEPS `select` | Tap its square to pick it. Tap it again to put it back. |
| BASIC_STEPS `enhancer` | Tap the table to use it, then pull past 100% and shoot. |

- Studio checks (Device Simulator, phone): the whole first tutorial by touch, View step included; then Training's Advanced course.

TASK M7 | COMMITS 05a51ef (fixes), 52846fd (the audit, in docs/MOBILE.md "Everything outside the shot") | CHECKS tests 641 passed, selene, luau-lsp, NativeCheck same | STUDIO-CHECKS Device Simulator, phone: tap the Join prompt, every lobby button, and open and close every panel | REQUESTS below | DECISIONS none
- Every key-only action works by touch in the code, except G (emote). Fixed in Mobile's files: View, and the tutorial step that waited for the F key.
- Request, UI, blocking: `Client/PhoneHud.luau:11` still requires `DeviceStub`, which always says PC, so the phone layout never turns on. Require `script.Parent.Device` and delete DeviceStub.luau. Same interface.
- Request, lead: `Client/TopDownView.luau:270` should read `Device.isTouch()`, not `UserInputService.TouchEnabled`. `reserve` is also worked out once per table, so the top bar's and hints' phone sizes only count if the phone layout is on by then: work it out in `framing()`, or again on `Device.changed`.
- Request, UI: `Client/CosmeticLooks.luau:344`, an Emote button by touch in the normal view, shown only with an emote equipped, calling `CosmeticStore.emote()`.
- Request, UI: `Client/Panel.luau`, the close button at least 44 px on screen by touch (36 x the 0.75 MinScale is 27 now).
- Request, UI: `Client/Hints.luau:196`, "View" for "F"; `Client/AbilitiesPanel.luau:27`, "Tap its square to use it." for "Press 1 or 2 to use it."; both when `Device.isTouch()`.
- Request, UI, low: `Client/CosmeticPreview.luau:214-229`, take `UserInputType.Touch` as well as the mouse.
- Request, UI and lead: once the phone layout is on, tests/touchpull.spec and its table in docs/MOBILE.md need redoing with the new sizes. I'll do it when told.

The checks for M10-M13 ran once, on all four together (0311e72's code): tests 713 passed, selene, luau-lsp, NativeCheck same. The commits before it weren't checked on their own.

TASK M10 (first pass) | COMMIT 81e357e | FILES tests/touchpull.spec.luau, docs/MOBILE.md | CHECKS above | STUDIO-CHECKS none | REQUESTS none | DECISIONS none
- The spec reads its sizes from Theme and PhoneLayout, so it follows UI's U8 by itself; the table in MOBILE.md needs new numbers then.
- A 150% pull fits everywhere with the aim locked, at UI scale 80%, 100% and 125%: at least 75 px to spare at 100%. The felt takes 40-46% of a phone's height.

TASK M11 | COMMIT 55801ef | FILES src/Client/AbilityInput.luau | CHECKS above | STUDIO-CHECKS Device Simulator, phone: use a storyboard ability; its bar and name sit over the squares and are readable, and so is the red note when a spot is refused | REQUESTS none | DECISIONS none
- The use bar and its notes are drawn at 0.75 of their PC size, like the squares' badge (they were at about 0.35). Nothing else of Mobile's scales by height / 1080.

TASK M12 | COMMIT 81e357e | FILES src/Shared/Config.luau (Touch.CancelReach), src/Client/TouchControls.luau, docs/MOBILE.md | CHECKS above | STUDIO-CHECKS phone: push back near where you pressed and let go: no shot. Tap the cue ball with ball in hand: never a shot | REQUESTS none | DECISIONS Daniel: 24 px by touch, about a fingertip
- Before: 10-13.5 px on phones. After: 24 px. 0 turns it off. Pulls are up to 14 px longer; how power fills is unchanged. PC doesn't read it.

TASK M13 | COMMIT 0311e72 | FILES src/Shared/TouchGesture.luau, src/Client/TouchControls.luau, src/Client/ShotController.luau, tests/touch.spec.luau | CHECKS above | STUDIO-CHECKS phone, two fingers: hold one on the table while the other taps Lock, View, a square, Cancel or the spin ball, then lift the first: nothing fires | REQUESTS none | DECISIONS none
- Already right: a lifted or cancelled touch is let go; a second finger is ignored; View mid-pull cancels it; a turn ending mid-pull or mid-aim drops it.
- Fixed: a finger placing the cue ball or choosing a target outlived its turn, so lifting it later could put the next turn's ball down or use an ability just selected. The same after a second finger cancelled or started an ability.
- Fixed: with Roblox's menu open, lifting could still pick a target. A mouse plugged in mid-drag could leave the aim stuck. The spin card opened by a second finger didn't hold the aim.
- Fixed with M12: on small phones a wobbly tap on the cue ball could shoot, since the tap's wobble (10 px) reached the cancel zone's edge.
- The rule for dropping a touch (TouchGesture.keep) has specs. The menu, mouse and spin card wiring is only read through: it needs Roblox.
- ShotController lines outside its touch functions: MenuOpened also calls touch.cancel, and so does TurnStarted. By mouse both do nothing.
- In others' files: nothing found.

TASK M10 (second pass, with the move to the right column) | COMMIT 95bd719 | FILES src/Client/TouchLayout.luau, src/Client/TouchControls.luau, src/Client/SpinSelector.luau, src/Client/AbilityInput.luau, tests/touchphone.luau (new, sizes shared by the touch specs), tests/touchpull.spec.luau, tests/touchlayout.spec.luau, docs/MOBILE.md | CHECKS tests 743 passed, selene, luau-lsp, NativeCheck same | STUDIO-CHECKS below | REQUESTS lead: TopDownView's side reserves on phones | DECISIONS Daniel: Config.Touch.CancelReach, with the new numbers
- On phones View, Lock or Cancel, and Turn go down the right column under the ability squares, from PhoneHud's touchTop. In the normal view View is in the same column, never over the squares. Tablets and PC keep their places.
- 24 new cases: four phones, three UI scales, the screen inside or under the notch: on the screen, off the notch, inside the column, clear of the squares and the jump button.
- The spin card opens right beside the left column on phones, since Lock isn't there any more.
- The use bar sits right over the hint line on phones, on the rail. It would have floated over the felt, and a home bar was counted twice.
- A 150% pull fits everywhere with the aim locked, at least 43 px to spare at UI scale 100%. The felt takes 56-60% of a phone's height (was 40-46%). These count on the lead's side reserves.
- Unlocked, against the near rail, phones now reach 41-43% power (was 78-98%): the bigger table leaves less room under it. Locked, everything is in reach. CancelReach costs 4-6 points of that.
- Request, lead: in TopDownView's reserves, on a phone, left and right are each phone.sideColumn (UI scale already in it) plus the notch inset.
- Studio checks (Device Simulator, a phone with a notch, then turned round): the three buttons under the squares in the top-down view, View under them in the normal view; "Unlock" and "Cancel" fit their 64 px buttons; the spin card and the use bar are clear of the buttons.

TASK M14 | COMMIT f832111 | FILES src/Shared/TouchGesture.luau, src/Client/ShotController.luau (touchTarget only), tests/touch.spec.luau, tests/touchtips.spec.luau (new), docs/MOBILE.md (the audit table, "Phase 5's list against the code") | CHECKS tests 757 passed, selene, luau-lsp, NativeCheck same | STUDIO-CHECKS below | REQUESTS below | DECISIONS none
- Ball in hand by touch isn't missing: it was built in M3 (cc7a79c) and has specs. BUILD_PLAN's known issue is out of date.
- Also done: calling the pocket, item targets, the spin dot, tutorial tips, the phone HUD, the 150% pull. The spin dot's drag, the squares' tap and what View does have no spec: read through only.
- Built: a tap for Oil Slick just off the felt now means the felt beside it, within a fingertip (it picked nothing). A spec that every tutorial tip naming a key or the mouse has touch wording that doesn't.
- Not done: 30 fps and readable text on a real phone, and Daniel's own check.
- Request, lead: Client/ShotController.luau `showPickPreview` (outside my touch branches) and Client/AimIndicator.luau `showPocketRing` call Geometry.build every frame while they show; Geometry.cached gives the same layout. That finishes BUILD_PLAN's "build once and reuse".
- Request, lead: Server/Match.luau:1375 says "press E at the table" to phones too. "Anyone can take their seat at the table." suits both; GAME_SPEC quotes the line.
- Request, lead (docs): BUILD_PLAN's two known issues on touch are out of date. GAME_SPEC still says "(Phones: the Mobile phase.)" for ball in hand and the 8's pocket, and puts Lock next to the power meter; on phones it's in the right column.
- Studio checks (by touch, Device Simulator or a phone): after a scratch, drag the cue ball, tap elsewhere, tap it to pick it up, then drag back from it to shoot. On the 8, tap a pocket. Freeze, Oil Slick (once just over the rail) and Pocket Block by tap. Drag the spin dot. Tap an ability square.

TASK M15 | COMMIT c9efb72 | FILES src/Client/TouchControls.luau | CHECKS tests 764 passed, selene, luau-lsp, NativeCheck same | STUDIO-CHECKS below | REQUESTS UI: the same button for Emote | DECISIONS none
- View, Lock/Cancel and Turn are `Ui.kitButton(text, nil, parent)`, the kit's quiet dark button: #171513, a 2 px cream border, cream-white text, darker while pressed. Same places and sizes as before (64 x 44 on phones). Tablets get them too.
- Lock's border is mint and it says "Unlock" while the aim is held (locked, or mid-pull).
- It doesn't read Theme.Phone.TouchButton: that entry didn't exist on any branch, and the kit already has these values. Nothing was added to Theme.
- Request, UI: Emote (Client/CosmeticLooks.luau:70) can use the same call, so neither needs a Theme.Phone entry.
- Studio checks (by touch): the four buttons are dark with a cream border; Lock turns mint when tapped and back to cream after the shot; no cream glow stays round a button after a tap.

TASK M16 | COMMIT 453adb6 | FILES src/Client/AbilityInput.luau, Device.luau, TouchControls.luau, TouchLayout.luau, Slider.luau, ShotController.luau (the setTargeting call only), tests/touchlayout.spec.luau, docs/MOBILE.md | CHECKS tests 765 passed, selene, luau-lsp, NativeCheck same | STUDIO-CHECKS below | REQUESTS none | DECISIONS none
- (5) The use bar's size and place are worked out only while it or its note shows.
- (6) Device.safeArea() returns the area kept from the last check. Each check looks again one frame later, in case Roblox moves the insets just after the change it reported.
- (7) Cancel shows only when there's something to back out of: not while the server answers or the use bar fills. Which buttons show is TouchLayout.shown, with a spec. No Lock or Cancel shows during those moments.
- (8) MOBILE.md: the table layout is reused in every per-frame lookup. The Geometry.build calls left in src/Client run once per event or at load.
- (9) The settings sliders' edge ignores hover by touch.
- Studio checks: by touch, use a storyboard ability: Cancel is there once it's selected, gone while the bar fills, back while placing. A settings slider's edge goes out after a drag. Turn a notched phone round in the simulator: the buttons still clear the notch. By mouse, the slider's edge still lights on hover.
