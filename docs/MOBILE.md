# Touch controls

How Pool! plays by touch. The rules are GAME_SPEC's ("Taking a shot", "Using items"); this page says how they're built, what's tested and what still needs a look in Studio. **Nothing here has been seen on a phone or in the Device Simulator yet.**

## Where it lives

| File | What it does |
|---|---|
| `Client/Device` | `isTouch()`, `isPhone()`, `safeArea()` and `changed`. Its rules are in `Client/TouchDevice` (pure). A touch-screen laptop with a mouse is PC; a tablet with no mouse is touch, whatever else is plugged in |
| `Shared/TouchGesture` | What a finger going down, moving and lifting does, as a pure state machine. Power is `Shared/Pull`'s, the mouse's own rule |
| `Client/TouchControls` | Feeds it the fingers, and has the View, Lock, Cancel and Turn buttons, placed by `Client/TouchLayout` (pure) clear of a notch on either side: on a phone in the right column under the ability squares, on a tablet beside the meter. ShotController does what comes out, with the same state and remotes as the mouse |
| `Client/SpinSelector`, `Client/AbilityInput` | The spin card's finger drag, and the abilities' touch hints |
| `Client/EffectLevel`, `Shared/EffectBudget` | How much of the effects a screen gets: "full", "reduced" or "minimal" from the graphics level (a phone one level less), with caps for particles, effects at once, trails, lights, flashes and camera emphasis, and a pool for reused instances. Photosensitive rule: never more than 3 flashes a second, and none full-screen with Reduced motion or reduced flashing (session only for now). The API is at the top of EffectLevel; numbers in `Config.Effects`; specs in `effectbudget.spec` |
| `Config.Touch` | The phone limit, the tap's wobble, a fingertip's reach and the shortest cancel zone, in pixels |

## The controls

| To | Do this |
|---|---|
| Aim | Drag anywhere away from the cue ball and the cue; the aim turns as far as the finger sweeps round the cue ball |
| Shoot | Drag back from the cue ball or the cue and let go. Or put a finger on the aim line ahead of the cue ball and drag straight back along it (within 35°): that pulls too, from where it pressed, so a shot off the near rail has room for full power without Lock. With the aim locked, drag back from anywhere |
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
| Phone, 568 × 320 | 22.8 | 57% | 229 px | 47 px | 64 px |
| Phone, 667 × 375 | 28.1 | 60% | 277 px | 54 px | 71 px |
| Phone, 800 × 360, notch | 25.4 | 56% | 252 px | 43 px | 60 px |
| Phone, 844 × 390, notch | 28.2 | 58% | 278 px | 48 px | 65 px |
| Phone, 932 × 430, notch | 32.0 | 59% | 312 px | 54 px | 71 px |
| Tablet, 1024 × 768 | 42.6 | 44% | 407 px | 271 px | 249 px |
| Tablet, 1366 × 1024, home bar | 61.0 | 48% | 582 px | 332 px | 295 px |

- **The phones' numbers count on TopDownView's side reserves** being `phone.sideColumn` plus the notch at each side, which the lead is changing together with this. Before that the table is a little smaller.
- **Unlocked, a pull from the cue ball itself off the near rail runs out of screen** at 41–48% power on the phones, 84–95% on the tablets (64% on PC, where a pull can start anywhere anyway). **Fixed 2026-12-31 (M17), touch only:** an unlocked touch on the aim line ahead of the cue ball (`Config.Touch.LineReach`, 32 px either side) whose first move runs straight back along it (within `LineAngle`, 35°) pulls from where it pressed, like the mouse's best pull "in front of the cue ball". Any other first move, sideways or at a slant, still aims, and a tap there is still a tap. So the near-rail shot reaches 100%, and 150% with Power Shot, unlocked or locked, on every screen above at 80%, 100% and 125% UI scale, shooting up or down the screen (`tests/touchpull.spec`, which failed for every touch screen unlocked before the change). The pull's power per finger travel, `Shared/Pull`, the physics and the server's accepted power are all unchanged, and nothing changes on PC. `LineReach = 0` puts back the old behaviour.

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

## Tablets (2026-12-31)

A tablet (shorter side 500 px or more, `Config.Touch.PhoneShortSide`) is touch but not a phone, at 1024 × 768 and 1366 × 1024 either way round: it gets the PC HUD with the touch buttons in a column beside the meter (`tests/touchlayout.spec`). Fixed: at the 80% UI scale the View, Lock, Cancel and Turn buttons were 35 px tall; they're never under `Config.Touch.MinTarget` (44 px) now. The open spin card used the PC layout on a tablet, with a 22 px close button and a 26 px Reset; by touch it now always uses the phone's card, the two 44 px buttons beside the ball. Left: the small spin ball is 44 px at 100% but 35 px at 80% UI scale (it's drawn by the HUD's UIScale), for UI to decide.

On the smallest phone (568 × 320) the right column's third button, Turn (only for the Barrier), ran 6 px off the bottom; there it now sits left of Lock.

## Accidental input (audit, 2026-12-31)

| What | What happens | Proof |
|---|---|---|
| A second finger taps an ability square mid-pull | Nothing: no ability can start while a pull is on (`canUseItem`), and the pulling finger is untouched | read through; `touch.spec` "a second finger on the aim line" |
| A second finger taps Lock mid-pull | The pull is cancelled and the aim unlocked, as Space does; lifting the first finger fires nothing | `touch.spec` "Lock tapped mid-pull" |
| A second finger anywhere on the table | Ignored, down, moving and lifting | `touch.spec` |
| A second finger opens the spin card mid-pull | The pull is dropped (the card holds the aim), lifting fires nothing | `touch.spec` "the turn ending mid-drag" (same rule) |
| A tap on a panel's card over the table | Never reaches the table: the card is Active, so the touch is the game's | read through (`Panel.shell`) |
| A tap on a label over the table (banner, ability name card) | Reaches the table as a tap: it can call the 8's pocket or put the cue ball down, never shoot (a shot needs a drag past the cancel zone) | `touch.spec` |
| A pull released over a button (an ability square, Lock) | The shot goes as pulled; the button doesn't fire, since Roblox only activates a button the touch began on | Studio check 4 below |
| A finger on the aim line meaning to aim | Its first move decides: straight back pulls, anything else aims; a pull only shoots past the cancel zone, with the cue and meter showing it | `touch.spec` "a first move sideways or at a slant still aims" |

## Double taps and the HUD (2026-12-31, M18)

`tests/touchtaps.spec` checks, on the real Match, Balls and TableService (serverharness), that two taps in a row can't use anything twice: an ability square (UseItem twice, or the other square straight after: one is used), a development ability (ActivateAbility twice: one), its placement (PlaceAbility twice: one), an enhancer (one), a shot (RequestShot twice: one ShotStarted). By gesture: two quick taps on the cue ball, the cue, the aim line or the felt never shoot, locked or not or with Power Shot on; on the 8's pocket they call it and shoot nothing; with ball in hand they put the ball down and pick it up again, as GAME_SPEC says. A tap that lands on the HUD: the spec checks that ShotController hands touch input on with `gameProcessed`, that TouchControls drops processed touches and follows only the finger that went down on the table, and that everything a tap opens or confirms in a game (ability squares, kit buttons, spin balls, the spin card and its backdrop, panel cards, the meter, the top bar's cards, the clock, the tray) is a button or Active. Nothing failed, so nothing in other owners' files needed changing. Only the small spin ball was too small: by touch it now has a clear touch area (`SpinHit`) of at least `Config.Touch.MinTarget` on the screen at any UI scale (`TouchLayout.hitSize`, `touchlayout.spec`), hidden with a mouse, so PC is unchanged.

## Every action by touch

| Action | By touch | Proof |
|---|---|---|
| Aim | Drag round the cue ball | `touch.spec` "a drag elsewhere turns the aim" |
| Full power, 150% | Drag back from the ball, the cue or the aim line ahead; Lock to pull from anywhere | `touchpull.spec` "near rail"; `touch.spec` "on the aim line" |
| Spin | Tap the small ball (a 44 px area), drag the dot, tap off the card | `touchlayout.spec` "spin ball's touch area"; `phonelayout.spec` "spin card"; the drag needs device |
| Place the cue ball | Drag it, tap to put down, tap to pick up | `touch.spec` "ball in hand"; `touchtaps.spec` "ball in hand" |
| Call the 8's pocket | Tap the pocket | `touch.spec` "on the 8"; `touchtaps.spec` "the 8's pocket" |
| Power Shot, Blast Ball | Tap the square | `touchtaps.spec` "an ability square tapped twice" |
| Freeze, Oil Slick, Pocket Block | Tap the square, hold on the table to preview, lift to pick | `touch.spec` "choosing a target", "a spot on the felt", "a tap picks" |
| Spring Pad, Barriers, Vortex, Freeze Space, Ratio (placed) | Tap the square, then the table to place; Turn turns a Barrier | `touchtaps.spec` "its placement tapped twice"; `touchlayout.spec` (Turn's place) |
| 200% Shot, Bomb Ball, Infinite Spin (enhancers), Parry | Tap the square | `touchtaps.spec` "an enhancer tapped twice"; Parry needs device |
| Cancel | Cancel button, the same square, or push a pull back into the cancel zone | `touch.spec` "letting go back inside the cancel zone", "Lock tapped mid-pull" |
| Lock, View | Their buttons | `touchlayout.spec` |
| Menus (Play, Abilities, Shop, Inventory, Settings, Profile) | Their buttons; Close | `menutouch.spec`, `phonelayout.spec` "lobby's rows" |
| Crates (boxes): buy, open, Skip | Buttons | `menutouch.spec` "a reveal's card"; needs device |
| Equip | The Equip button | `menutouch.spec`; needs device |
| Join, leave a table | Tap the prompt; Leave | needs device |
| Tutorial | Tips name the touch controls; Skip, Next | `touchtips.spec`; needs device |
| Results (end screen): Rematch, Back to lobby, Find a match | Buttons | `menutouch.spec`; needs device |

## Real-device acceptance

For the acceptance session, use the shorter "Real-touch session" below, which covers these checks and the newer ones.

Run on a real phone (Daniel's), held sideways, and again in Studio's Device Simulator (Test → Device: iPhone SE, then iPad) by touch with the mouse emulating a finger. Each passes only as written.

1. **Join and view:** tap a table's Join prompt; at your turn the top-down view opens; the View button switches views. Pass: no key or mouse word in any tip.
2. **Aim:** drag away from the cue ball; the cue turns as far as the finger sweeps. Pass: a pinch with two fingers changes nothing.
3. **Pull from the ball:** drag back from the cue ball and let go; push back to the ball and let go. Pass: the first shoots at the meter's %, the second fires nothing and the hint said Cancel.
4. **Near the rail, unlocked:** with the cue ball against the long rail nearest you (ball in hand), aim straight across, put a finger on the aim line near the far rail and drag straight back to the screen's edge. Pass: the meter reaches 100% before the edge, and with a Power Shot on, 150%. Lift over an ability square: the shot goes, no ability starts.
5. **Locked:** tap Lock, drag back from anywhere. Pass: full power anywhere; tapping Lock mid-pull cancels with no shot.
6. **Ball in hand:** drag the cue ball, tap to put it down, tap it to pick it up. Pass: it never overlaps a ball or a pocket's mouth.
7. **The 8:** tap a pocket. Pass: the gold ring moves there and the aim doesn't.
8. **Abilities:** tap a square, hold a finger on the table to preview, lift to pick; Cancel backs out. Pass: mid-pull, a tap on a square does nothing.
9. **Spin:** tap the small ball, drag the dot, tap off the card. Pass: no shot, the dot kept; on the iPad the card has the two 44 px buttons beside the ball.
10. **Targets:** every button you tap is at least a fingertip (44 px); nothing sits under the notch or the home bar.
11. **A full game** with abilities, then 30 shots in a row without a wrong shot. Pass: no stuck pull, no stray shot, 30 fps or more (show stats in Settings).

## TestInput: Studio's layout and screenshot aid (M24)

**Studio only, for layout checks and screenshots, not for testing touch.** Every mouse or keyboard input, the MCP's included, puts `UserInputService.PreferredInput` back to KeyboardAndMouse. That drops the Device Simulator out of the phone HUD. To hold it, set a Workspace attribute in Studio: `TestInput` = `"Touch"` (the touch HUD) or `"Desktop"` (the PC HUD). Delete it to go back to real detection. `Client/Device` reads it only when `RunService:IsStudio()` is true. Nothing in the game sets it, and a live server never reads it (`tests/testinput.spec`). Changing it fires `Device.changed`, so the HUD relays out at once. Phone or not still comes from the screen: a short side under `Config.Touch.PhoneShortSide` (500) is a phone.

A mouse click is still a mouse click. The override changes which layout draws, never what counts as a touch, so every gesture in `Client/TouchControls` and `Shared/TouchGesture` still needs a real finger. With `"Touch"` set, the mouse's hover previews stop following the mouse, because they follow the finger: the cue ball in hand and an ability's target preview. Drive shots with the attribute deleted, then set it again for the screenshot.

What the Device Simulator can check with `TestInput = "Touch"`, from the code:

| Screen | Drawn as | Can check |
|---|---|---|
| 568 × 320 | Phone (`PhoneLayout`) | <ul><li>The top bar at its phone scale</li><li>The meter, with the spin ball and the gear</li><li>The right column: Leave, the ability squares, then View, Lock and Turn, with Turn in View's place on the smallest phones (`TouchLayout`, M27)</li><li>The lobby rows</li><li>The compact spin card</li><li>Touch wording in the tutorial tips, the hints and View</li><li>The end screen with its buttons first and the body scrolling</li><li>The reward card's fit</li><li>The Shop and Inventory at 0.58–0.61 scale (the U24 size fixes)</li></ul> |
| 812 × 375 (iPhone, landscape) | Phone, with the Simulator's notch and home bar | <ul><li>Everything above</li><li>Nothing under the notch or the home bar (`Device.safeArea`)</li><li>The right column clear of the jump button</li></ul> |
| 1024 × 768 (tablet) | Touch, not a phone: the PC layout with the touch buttons | <ul><li>View, Lock and Turn placed for a tablet (`touchlayout.spec`'s tablets)</li><li>The compact spin card, used by touch on any device</li><li>Panels at their PC scale</li></ul> |
| 1280 × 720 | Touch, not a phone (short side 720) | <ul><li>The same as the tablet</li><li>Then `TestInput = "Desktop"` to confirm the PC HUD is exactly as before</li></ul> |

Clicking with the mouse can still press GUI buttons (`Activated`): View, Lock, the ability squares, the spin ball, and panel and end screen buttons. That checks where they sit and what they do, not how a finger reaches them.

## Real-touch session

The shortest session that covers what only a finger can prove: 12 steps, about 10 minutes, on a real phone held sideways. Write down the phone model and the build id first. A step passes only if the Pass line is exactly what happened; otherwise write what did happen. Before starting, in Studio: turn Config.Debug.Coach on, and give yourself Power Shot, Freeze, Oil Slick and Pocket Block with the testers' Give buttons.

1. **Lobby:** tap Play, Shop, Inventory, Abilities, Settings and the level card (Profile); in each, tap a tab and Close. In the lobby, with an emote equipped, tap Emote. Pass: each takes the first tap, nothing sits under the notch or the home bar, and Emote plays. ☐ pass ☐ fail
2. **Join and view:** tap Quick Play 1v1, then at your turn tap View twice. Pass: the top-down view opens and closes, and Emote isn't shown at the table. ☐ pass ☐ fail
3. **Aim:** drag round the cue ball, then put a second finger down. Pass: the cue follows the first finger; the second changes nothing. ☐ pass ☐ fail
4. **Pull, cancel, shoot:** drag back from the cue ball, push back to it and let go. Then pull again and let go. Pass: the first fires nothing and the hint read "Cancel · Let go"; the second shoots at the meter's %. ☐ pass ☐ fail
5. **Near rail, unlocked:** put the cue ball against your near long rail and aim straight across. Drag straight back from the aim line near the far rail. Pass: 100% before the screen's edge. ☐ pass ☐ fail
6. **Locked, Power Shot:** tap Power Shot's square, tap Lock ("Pull anywhere · Tap Lock"), then pull from anywhere to 150%. Pass: 150% is reached and the shot goes. ☐ pass ☐ fail
7. **Lift over the HUD:** finish a pull with your finger over an ability square. Pass: the shot goes and no ability starts. ☐ pass ☐ fail
8. **Spin:** tap the small cue ball, drag the dot, tap off the card. Pass: no shot, and the dot is kept. ☐ pass ☐ fail
9. **Ball in hand** (let the clock run out on Coach's turn, or scratch): drag the cue ball, tap to set it down, tap it to pick it up, set it down again. Pass: it follows the finger and never overlaps a ball or a pocket's mouth. ☐ pass ☐ fail
10. **Abilities by the bottom rail, with a thumb resting on the hint row:**
    - Freeze: tap just beside a ball near the rail.
    - Oil Slick: tap half a fingertip past the cushion.
    - Pocket Block: tap beside a bottom pocket.
    - Then tap a square and tap Cancel.

    Pass: each lands on the ball, spot or pocket you meant; a tap on the hints does nothing; Cancel puts the ability back. ☐ pass ☐ fail
11. **The 8, and the end** (Coach's table can be set up with the test panel): tap a pocket to call it and sink the 8. On the end screen, tap Rematch once; after the next game, tap Find a match. Pass: the gold ring moves to the tapped pocket with the aim unchanged; each end screen button takes the first tap. ☐ pass ☐ fail
12. **Box and stray input:** open a box from the Shop, then tap Skip, then Equip. During a game, rest a palm on the screen's edge and tap the felt. Pass: the box gives one item and equips it; the palm causes no aim change or shot. ☐ pass ☐ fail

Also note the frame rate shown by Settings → show stats during step 5. Pass: 30 fps or more.

### What the specs and layout models already verify (no phone needed)

- Full power and Power Shot's 150% near all four rails, locked and unlocked, on every phone and tablet size from 568x320 to 1366x1024 and at every UI scale (tests/touchpull.spec, now with the short rails, 812x375 and 1280x720).
- Pull power matching the mouse's, the cancel zone, second fingers, taps, double taps, the turn ending under a finger, and system-cancelled touches (touch.spec, touchtaps.spec).
- Ball in hand and calling the 8 by touch (touch.spec).
- Every launch ability's target, reach and cancel, and that their payloads match the mouse's (touchabilities.spec). The development abilities are covered too, but they're testers-only (Config.Abilities.DevOnly).
- Touch buttons clear of the table and of the notch, at 568x320, 667x375, 812x375, 812x623, 1024x768 and 1280x720 (touchclear.spec, touchlayout.spec).
- Emote only in the lobby (touchclear.spec). Every touch hint fits on one line (touchhints.spec).
- Panel targets of 44 pt or more on phones, including 812x375, and panels pinned clear of the top bar and home bar (touchpanels.spec, menutouch.spec).
- The reveal's buttons and the end screen's three buttons fitting the card (touchpanels.spec, menutouch.spec).
- Presses on a springing card staying off the table (touchcards.spec).
- Tablets: panel buttons and tabs are still under 44 pt until UI floors Panel.touch on every touch device (touchpanels.spec tracks this as a known request). The UI scale is now never under 1 by touch.

### What still needs a real finger

- Whether each step above feels right: drag smoothness, a finger covering the target, and the thumb's reach on a real device.
- Roblox's own gesture handling: the system's edge swipes, palm rejection and notifications.
- The spin dot's drag, the preview following a finger, and the Inventory preview's turn-by-drag.
- Frame rate on a mid-range phone.

## Pinned panels and text size (M25)

- **Pinned panels** (U27): a panel's screen keeps Roblox's insets, so its top sits under the top bar, inside a notch and above the home bar. At 568x320 the Shop and the Inventory draw at 0.69: the card's top is 26 pt under the top bar, its header 48 pt with a 44 pt close button, the tabs 45 pt and whole on opening, and its tallest bottom 10 pt above the screen's. At 812x375 with a notch and home bar the scale is 0.75. tests/touchpanels.spec checks every lobby panel on both screens. The tab strip is inside the scrolling body, so it scrolls away with the contents and comes back when you scroll up.
- **Text at 568x320** (tests/accessibility.spec): 17 sizes draw under 11 pt and are listed in its KNOWN_SMALL, waiting on UI's files. Among them: Shop and Inventory tile words (8.9-10.3 pt at the 0.69 scale), Settings' ON/OFF 9.8, the level card's LEVEL 8.4, a top bar name shrunk to 7.3, and the tutorial's STEP line 8.7. To reach 11 pt, a size needs at least 16 in the Shop and Inventory, 15 in the 600-640 panels, 16 on the level card, 17 on the hints and top bar, and 19 on the tutorial card.
- **Rarity words:** the Inventory's detail and the reveal use Theme.Menu.RarityText. The Shop's tile words and the ability shop's row and odds still use the bright Theme.Menu.Rarity on a cream Band, at 1.6-2.7:1.
- **Motion and flashes:** the foul and end-of-game edge pulses go through FeelBudget.screenFlash, which needs screenFlashes and the shared limit of 3 a second. Reduced motion skips the reveals' animation, the chest's bob included. BoxReveal's cream flash and beams don't check the effects level or the reduced-flashing switch.

## Ability targets by touch (M26)

Every ability with a target or a place, traced from TouchControls through Shared/TouchGesture to the remote, in tests/touchabilities.spec. By touch, a tap or a drag released is one pick where the finger lifts, and the preview follows the finger until then. The payload and the remote are the mouse's. A fingertip reaches at least Config.Touch.FingerReach (24 pt), which is about 1.05 studs at 568x320. The mouse reaches 2 ball radii for a ball and 2.5 for a pocket.

| Ability | By touch | Cancel |
|---|---|---|
| Freeze | the nearest ball within a fingertip → UseItem(slot, id) | Cancel button (no remote) |
| Oil Slick | the felt point nearest, a fingertip over the edge counts → UseItem(slot, {x, y}) | Cancel button |
| Pocket Block | the nearest pocket within a fingertip → UseItem(slot, index) | Cancel button |
| Spring Pad | the finger's point; the server snaps it to the cushion → PlaceAbility | Cancel → CancelAbility |
| Barriers | the finger's point, turned by the Turn button (R or the wheel on PC) → PlaceAbility {x, y, turn} | Cancel → CancelAbility |
| Vortex, Freeze Space | the finger's point → PlaceAbility | Cancel → CancelAbility |
| Ratio | the nearest ball's centre within a fingertip, with the marker → PlaceAbility {x, y, turn = marker} | Cancel → CancelAbility |
| Parry | no step on screen: the server answers the other side's ability | none |

A turn ending or the view closing drops a finger still down, with nothing picked, and backs out of placing on the server. Buttons, such as the squares, Cancel, Turn, the meter, the clock, the tray and the top bar cards, take their taps. The hints along the bottom don't, but the view keeps 30 pt or more of rail between them and the felt, which is more than a fingertip.

## Touch buttons off the table (M27)

tests/touchclear.spec models the top-down framing from TopDownView's reserves. It checks that View, Lock or Cancel, and Turn stay off the framed table and at least a fingertip (24 pt) from the felt, at 568x320, 812x375, 812x623 and 1024x768, with the UI scale at 80%, 100% and 125%.

- **Turn on the smallest phones.** At 568x320 there was no room for Turn under Lock, and the spot beside Lock was over the table's right rail. Turn now takes View's place in the column while a Barrier is being placed, and View hides until then (TouchLayout.turnOverView).
- **Tablets.** The column stays beside the meter. TopDownView keeps MeterReserve + LockButtonWidth + Padding clear for it. At 812x623 the buttons end 14 pt before the rail and 48 pt before the felt.
- **Emote.** The touch Emote button shows only in the lobby: not while joined, in a game or in the tutorial (TouchLayout.emoteShown).

## Touch hint words (M28)

Every touch hint fits its row on one line at its full text size (tests/touchhints.spec, using the width model in tests/textwidth.luau). Phones use their layout's hintWidth, and tablets use Theme.Controls.TouchWidth 240. One of the game's hints, GAME_SPEC's "Lock aim to pull from anywhere · Tap Lock", needs about 344 and fits neither. By touch, Client/Hints shows it as **"Pull anywhere · Tap Lock"**. This is a display mapping (TOUCH_WORDS). The game's words and GAME_SPEC stay as they are.

The short form is a suggestion only, waiting on Daniel's OK. If he prefers other words, they must fit 240 at TextSize 18, and the spec checks that. I didn't use two lines: a taller row would break the phone's one-line hint band and the tablet's bottom reserve.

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
| Power Shot's 150% pull, PC rechecked | Done, fits, locked or unlocked from the aim line, on every screen from 568 × 320 to 1366 × 1024 | `touchpull.spec` |
| Table layout built once and reused | Done: every lookup made each frame uses `Geometry.cached` (the last two in c952d08) | None |
| 30 fps on a mid-range phone, readable text | **Not measured.** Needs a real phone | None |
| My real phone | **Not done.** Daniel's | None |

## Tested in Lune

`tests/touchdevice.spec` (the device rules), `tests/touchlayout.spec` (the buttons clear of a notch, the meter, the jump button and each other), `tests/touch.spec` (every phone rule above, and the power matching the mouse's), `tests/touchtips.spec` (the tutorial's touch wording) and `tests/touchpull.spec` (the table above).

## To check in Studio

The steps, task by task, are in `docs/agents/MOBILE-REPORT.md`. They need the Device Simulator on a phone in landscape, plus one pass on PC to confirm the mouse is unchanged. After that, 30 shots and a full game with abilities on a real phone, at 30 fps or more (BUILD_PLAN Phase 5).

## Cards under the top bar (M30, M31)

The banner's cards (FOUL!, TIME'S UP!, callouts, results and the one-line banner) and the ability card must never cover any of these at rest:

- the felt and the pockets' mouths (0.45 studs past the felt, `Theme.BigMoment.SlotRail`; see below for why not the whole rail);
- the top bar's cards;
- the clock;
- Leave.

Client/MomentMaths picks the placement from the screen and the UI scale, never from a single card, so the table doesn't jump when a card shows. Client/MomentSlot feeds it and also holds TopDownView's reserves. M31 dropped the "over the top bar" mode, which the art director rejected. The order is now:

1. **Under the top bar at full size**, 8 px below its cards (STYLE.md). The table moves down only when that costs it nothing, which happens where the screen is wider than the table.
2. **Beside the top bar** on wide screens: the banner goes right of the cards and the ability card left of them.
3. **Under the top bar, each card shrunk** to fit the band above the rail. A card never goes below its smallest readable size: its small words stay at 11 px or more (`SlotMinText`).
4. **Under the top bar at the smallest readable size**, with the table moved down (and shrunk) only as far as the cards need.

The ability card stays in its own slot while a banner is up, drawn over the banner.

The accent line along the top of a big moment card is clipped to the card's own width.

Felt width on screen at UI 1, before → after (tests/bannerclear.spec; set PRINT for every scale), for three sizes of the area kept clear:

| Screen | felt + whole rail (SlotRail 1.1) | felt + pocket mouths (SlotRail 0.45, committed) | felt only (SlotRail 0) |
|---|---|---|---|
| PC 1920x1080 | 1250 → 1250 (beside) | 1250 → 1250 | 1250 → 1250 |
| PC 1366x768 | 843 → 761 (−9.7%) | 843 → 811 (−3.8%) | 843 → 843 |
| PC 812x623 | 588 → 570 (−3.1%) | 588 → 588 | 588 → 588 |
| Tablet 1024x768 | 695 → 695 | 695 → 695 | 695 → 695 |
| Tablet 1366x1024 | 989 → 989 | 989 → 989 | 989 → 989 |
| Phone 667x375 | 450 → 374 (−16.8%) | 450 → 400 (−11.1%) | 450 → 418 (−7.1%) |
| Phone 812x375 | 429 → 343 (−20.1%) | 429 → 365 (−14.8%) | 429 → 383 (−10.6%) |
| Phone 568x320 | 365 → 291 (−20.1%) | 365 → 311 (−14.8%) | 365 → 324 (−11.0%) |

The whole rail (1.1) isn't committed. At 568x320 it shrinks the table so far that the rail left between the felt and the hint line is narrower than a fingertip (23.7 pt against 24), which fails touchabilities.spec's hint-tap rule. It would also cost 1366x768 laptops 9.7% of their table.

On phones and at 1366x768 there is no room under the top bar. What limits them is the ability card: at its smallest readable size, with 11 px description lines, it is 53 px tall.
