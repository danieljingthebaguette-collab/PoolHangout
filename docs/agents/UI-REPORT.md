# UI agent report

## U1 Phone HUD layout: 9fba09d
- **Changed:** new `Client/PhoneLayout` (pure maths), `Client/PhoneHud` (hands the layout round), `Client/DeviceStub` (says "PC"
  until Mobile's Device lands), `Theme.Phone`; phone branches in UiScale, Hud, TopBar, ShotClock, PowerMeter, Hints, Tray,
  ItemSlots, LobbyButtons, EconomyTip, LevelCard; STYLE.md; `tests/phonelayout.spec.luau`.
- **Checks:** 530 tests pass, selene 0, luau-lsp 0. Nothing seen on a screen yet: with the stub, the phone branches never run.
- **Needs a Studio check, PC:** the lobby row, top bar, clock, meter, hints, tray and squares look as before at UI scale 80, 100
  and 125%; switch tables once (the tray rebuilds).
- **Needs a Studio check, phone:** make `DeviceStub.isPhone` return true locally, Device Simulator, iPhone 8 and a 2400 x 1080
  Android, landscape: lobby buttons in two rows clear of the thumbstick and jump button; at a table no overlaps, the refusal
  badge readable, the longest touch hint not cut off, the UI scale slider still safe at both ends. Then an art-director review.
- **Requests, lead:** (1) TopDownView reads its reserves once as it's built: read `TopBar.height()` and `Hints.bottomBand()` in
  `framing`/`hudSpace` instead, and add the safe area's left and right insets. (2) Tutorial's card and AbilityInput's use
  effect scale by height / 1080, so they're tiny on a phone: read `PhoneHud.get()`.
- **Requests, Mobile:** once Device is merged, UI swaps one require in PhoneHud and deletes the stub.
- **Found, not changed (PC):** at UI scale 125% the power meter grows both ways and can cover the spin ball and its %.
- **Decisions, Daniel:** the phone look, above all the two-row lobby.
- **Not covered:** the menus' panels (U4), the banner and the ability name card (U2) on a phone.

## U2 Big-moment cards (4b): 6f852bd
- **Changed:** new `Client/Moments` (which messages are big moments, and the timing; pure), `Client/BigMoment` (the card),
  `Client/Headshot`; Banner, ItemName, Hud, PhoneLayout; `Theme.BigMoment`, `Theme.AbilityCard`; STYLE.md;
  `tests/moments.spec.luau`.
- **Checks:** 536 tests pass, selene 0, luau-lsp 0. Not seen on a screen yet.
- **Needs a Studio check (Coach, Table1):** scratch: "FOUL!" types on over "Cue ball in · ... has ball in hand", fades at 3 s, and
  the cue ball can still be placed. Let the clock run out: "TIME'S UP!". Sink a first ball: "YOU'RE SOLIDS" (or STRIPES).
  Reach the 8: "CALL YOUR POCKET". Use an ability: card at most 420 x 72, clear of the felt, your headshot, gone as a pull
  starts; under the banner if one is up. Coach's ability: a plain figure. Watch another table's game end from beside it:
  "... WINS!" with GAME OVER. "Starting in 3" stays small. Reduced motion: no line or typing. Then an art-director review.
- **Requests, lead (server words):** Match's REASON_TEXT can't name who sank the 8. Proposed: "Player2 sank the 8 in the called
  pocket" / "too early" / "in the wrong pocket" / "on a foul"; the card shows whatever comes after "wins: ". GAME_SPEC
  "8-ball rules" example would read "Player1 wins: Player2 sank the 8 in the wrong pocket", and "Using items" would say the
  name shows on a compact card under the top bar in Roboto Condensed Bold, not "big ... in Luckiest Guy".
- **Decisions, Daniel:** the cards' look; the new callout lines ("Sink balls 1 to 7, then the 8", "Pick where the 8 goes in").

## U3 Item effects' final look and screen shake: 9ca8298
- **Changed:** ItemEffects (round gold lid with an ink bar, cool glossy oil, ice shards, Blast Ball's burst, Power Shot's
  flames), Effects, AimIndicator (ticks out round a cue ball being placed, in on an ability's target), new `Client/Shake` and
  `Client/EffectMaths` (pure), Hud, `Theme.Shake`, `Theme.ItemEffects`, `Theme.Effects`; STYLE.md; `tests/effectmaths.spec.luau`.
- **Checks:** 539 tests pass, selene 0, luau-lsp 0, NativeCheck's six fingerprints unchanged (Lune). Not seen on a screen yet.
- **Needs a Studio check (Coach, Give buttons):** Pocket Block on a corner and a side pocket: the lid covers the hole, doesn't
  flicker against the plate or rail, and a ball resting against it stays visible. Oil: reads as wet, balls and shadows show
  on it. Freeze: ring and shards sit still round the ball and go when it thaws. Blast Ball: one burst, at the first hit
  only. Power Shot: flames on every shot of the turn, none on Coach's next. A break shakes for about 0.2 s, soft shots
  don't; none with Screen shake off or Reduced motion; the camera ends exactly where it was, in both views. Then an
  art-director review.
- **Requests:** none. (Shake can't be required by ItemEffects, TableView or Settings: that's a require cycle.)
- **Decisions, Daniel:** the looks. The art director suggests a cream lid, since gold also means the called pocket; kept gold
  (GAME_SPEC), and it's one line to change (`Theme.ItemEffects.Lid`).

## U4 The kit's panel pieces (3b) and the panels on them: 72017cf
- **Already there** (2026-12-10): the panel, tab row, toggle and slider look; Abilities, Settings and Shop on the shell.
- **Added:** Panel gains the tooltip, the ribbon (U5 uses it) and one shared filter tab (it was built by hand in 3 places);
  new pure `Client/KitMaths`; Abilities (tooltips on loadout squares and mastery tags), Inventory filters; the Shop says on
  every tab "Nothing is for sale for Robux. Coins come only from playing."; `Theme.Menu`; STYLE.md. Slider.luau untouched.
- **Checks:** 542 tests pass, selene 0, luau-lsp 0. Not seen on a screen yet.
- **Needs a Studio check:** Abilities (Z): hover a full and an empty loadout square, and a mastery tag: the tooltip sits over it,
  points at it, stays on screen, and goes on leaving, scrolling it out of view and closing the panel. Filters in Abilities
  and Inventory (B) lighten on hover and mark the chosen one. Shop (C): the note shows on all 6 tabs, uncut, at UI
  scale 80% and 125%. Then an art-director review.
- **Requests:** none. **Not built:** the owner-only kit sheet from BUILD_PLAN 3b, since the brief leaves it out.
- **Decisions, Daniel:** the looks.

## U5 End screen: rematch score and award ribbons (6d): b28e70c
- **Changed:** EndScreen, new pure `Client/EndLines`, `Theme.Awards` (words by Rules/Awards' ids), `Theme.Menu.EndScore` and
  `EndRibbons`, STYLE.md, `tests/endlines.spec.luau`.
- **The score:** nothing defines "rematch score", so it's the running score between the same players, RED 2 – 1 BLUE, from the first
  rematch on, the winner's number counting up. Each screen counts it from GameOver; it goes on only when everyone said yes to
  Rematch, and starts again for new players.
- **Ribbons:** only awards in the rows, with the rows' own numbers; tied players share one; none earned, none shown.
- **Checks:** 546 tests pass, selene 0, luau-lsp 0. Not seen on a screen yet.
- **Needs a Studio check:** finish a game with 1 or more awards: ribbons two to a row, an odd one centred, V-cut tails, long names
  shrink. Rematch and finish again: the score shows and the winner's number pops once (at once with Reduced motion).
  Back to lobby, rejoin with the same player: no score. The whole card fits at 1080p with rewards showing. Then an
  art-director review. The rematch needs 2 players or Coach.
- **Requests:** lead: a GAME_SPEC "End of a game" line for the score and the awards.
- **Decisions, Daniel:** the award names, and whether that's the rematch score they meant.

## U6 Floor arrows (7c) and a cue in players' hands (7d): 1fe89b6
- **Changed:** new `Client/FloorArrows`, `Client/HandCues` and pure `Client/OpenTable`, started from Hud; `Theme.FloorArrows`,
  `Theme.HandCue`; STYLE.md; `tests/opentable.spec.luau`. Cue.luau untouched.
- **Arrows:** after 30 s away from every table (counted from Play, and again after each game), up to 6 chevrons march to the
  nearest open table, or to a free seat if none is open; the choice is a tested pure function. A straight line, so any
  that would lie over a table or furniture are left out rather than led round it.
- **Hand cues:** every player and Coach during a game, in their equipped cue's colours; away for the shooter (the table's
  cue is out then) and in the top-down view.
- **Checks:** 551 tests pass, selene 0, luau-lsp 0. Not seen on a screen yet.
- **Needs a Studio check:** wait 30 s in the lobby: chevrons point the right way, lie flat with no flicker, march smoothly, and go
  on joining, on F and near the table. In a game against Coach, press F after your turn passes: Coach shoots without a
  hand cue, yours is in your right hand, its butt just off the floor, not through your body when walking; reset your
  character mid-game: it comes back. Equip another cue: it repaints within half a second. Then an art-director review.
- **Requests:** none. **Decisions, Daniel:** the looks; whether 3D watchers should also see a cue on the shooter.

## U7 Coach's avatar, two long 2v2 names, the tray in a small window: 7665b00
- **Changed:** TopBar (each 2v2 name on its own line, shrinking, then cut by itself), Tray and new pure `Client/HudMaths`, UiScale
  (`onChanged` returns a stop function), Theme.Ui, STYLE.md, `tests/hudmaths.spec.luau`.
- **Tray:** 15 balls already fitted 1100 x 580 at 100% (25 px each). At UI scale 125% the tray was stretched 15 px off the
  screen's bottom, over the hints: fixed, and tested from 80% to 125% (24 px or more each at 100% and up).
- **Coach's avatar:** no change needed. The top bar, coin flip, Play panel and ability card already draw a head and
  shoulders for Coach; the known issue in BUILD_PLAN is out of date.
- **Checks:** 554 tests pass, selene 0, luau-lsp 0. Not seen on a screen yet.
- **Needs a Studio check:** a 2v2 card with two 20-letter names: both readable, clear of the ball icons and item strips. The tray
  with 15 balls at 1100 x 580, at UI scale 80%, 100% and 125%: clear of Leave and the hints, live as the slider is let go.
  Coach's square on the top bar. Then an art-director review.
- **Requests:** lead: remove three BUILD_PLAN known issues once seen (Coach's square, two long names, the 15th ball).
- **Decisions, Daniel:** none.

## U8 Phone sizes: 254cb6c
- **Changed (phone only):** PhoneLayout, PhoneHud, TopBar, ShotClock, ItemSlots, Hints, LeaveButton, Tray, SpinSelector (sizes
  only), Theme.Phone, STYLE.md, `tests/phonelayout.spec.luau`.
- **Layout:** shorter cards and clock (43.6 px kept at the top); the two hints side by side in one line at the bottom (26.4 px plus
  any home bar); Leave, the two 48 px squares and their bar in a 72 px right column. The tray is hidden: the cards grey out
  sunk balls. The spin card's close and Reset are 64 x 44, beside its ball.
- **Ball, worked out not seen:** 800 x 360: 12.0 px. 667 x 375: 10.3 px now, 12.4 px once the left side keeps 72 px instead
  of 160 (needs the two requests). With a 21 px home bar: 11.2 px at 360 high, 12.3 at 390.
- **Checks:** 684 tests pass, selene 0, luau-lsp 0. PC paths are gated on PhoneHud; not compared on a screen.
- **Needs a Studio check:** Device Simulator at 667 x 375 and 800 x 360: a game in both views, a refused target's badge, the
  "+4", 2v2 cards, the spin card, the View reminder. Then a PC game at 1080p: nothing moved.
- **Requests:** Mobile: move View, Lock/Cancel and Turn under the squares (`PhoneHud.get()`: touchTop, touchWidth, touchGap,
  sideColumn). Lead, only after that: TopDownView keeps `phone.sideColumn` at each side.
- **Decisions, Daniel:** is hiding the sunk-ball tray on phones OK?

## U9 Touch wording and targets: ca76ebb
- **Changed (by touch only):** Panel (close button at least 44 px, in a header that holds it), Hints ("View" for F),
  AbilitiesPanel ("Tap its square to use it."), CosmeticLooks (an Emote button left of View in the normal view, for the
  equipped emote), CosmeticPreview (one finger turns it), KitMaths and its spec, STYLE.md.
- **All of it follows Device.changed,** so plugging in a mouse puts the PC words and sizes back.
- **Note:** everyone has a default emote (Wave), so the button shows for every touch player once their cosmetics load.
- **Checks:** 685 tests pass, selene 0, luau-lsp 0. Not seen on a screen yet.
- **Needs a Studio check:** Device Simulator: open and close every panel; the Emote button plays, hides in the top-down view
  and clears View and the jump button; turn a cue in the Inventory with a finger; the page behind doesn't scroll. PC: a
  panel's header is unchanged and G still emotes.
- **Known gap, not in this task:** other panel buttons and tiles are drawn at about half size on a phone, so some are likely
  under 44 px too. Suggest a measured pass next.
- **Requests, decisions:** none.

## U10 The tutorial's card on phones, and U11 BUILD_PLAN lines: d6a0a65
- **Changed (phone only):** `Client/Tutorial.luau`'s `place()` and one `PhoneHud.follow(place)`; Theme.Phone `TipScale` and
  `TipSide`; STYLE.md; `tests/phonelayout.spec.luau`. No step logic or remote handler touched; the PC branch keeps its sums.
- **Card:** along the bottom in the middle, 13-point words (about 7.5 before), over the hint line and the near rail. Two lines of
  tip stay off the playing surface on every phone tested. Next is 110 x 44; Skip stands where Leave does, 64 x 44.
- **A step with Next** makes the card taller, so it covers some felt until it's tapped.
- **Checks:** 686 tests pass, selene 0, luau-lsp 0. Not seen on a screen yet.
- **Needs a Studio check:** Device Simulator at 667 x 375 and 800 x 360: both tutorial courses; no tip over two lines; the card
  clear of the jump button and the thumbstick usable in the normal view; Next and Skip. PC: the card where it was.
- **U11:** three replacement lines for BUILD_PLAN's known issues sent to the lead, to use after the Studio look.
- **Decisions:** none.

## U12 Thumb-sized buttons in every panel, on phones: 1350780
- **Changed (phone only):** `Panel.touch(size)` grows a button to `Theme.Phone.MenuTarget` 65 units (44 points at the smallest scale a
  phone draws a panel, 0.68), used by Play, Shop, Inventory, Abilities, Settings, the end screen, reveals and the economy tip.
  Rows, strips and shop cards grow with their buttons. `KitMaths.menuScale` holds the panel's scale sum. STYLE.md.
- **End screen:** its three buttons come first on the card, since Rematch lasts 10 seconds and the card scrolls on a phone.
- **Reveals:** the card shrinks to fit the height, with a smaller picture; the opening box is at most 75% of the height.
- **Startup:** by touch, `PhoneHud.start` waits (at most 5 s) for the camera's size, since panels size themselves once, when built.
- **Limit:** a window that turns into a phone after joining (the Device Simulator switched mid-play) keeps the PC button sizes.
- **Checks:** 691 tests pass (new `tests/menutouch.spec.luau`), selene 0, luau-lsp 0. Not seen on a screen yet.
- **Needs a Studio check:** Device Simulator set BEFORE Play, 667 x 375 and 800 x 360: every panel and Shop tab, a setting's toggle
  and slider, a box opened to its card, the end screen's three buttons. PC: panels, end screen and reveals unchanged.
- **Decisions:** the end screen's buttons on top, phones only (Daniel).

## U13 Production's review P8, the UI's five: da56a40
- **FloorArrows:** the floor's height is looked for once per 1-stud square and remembered for 5 s (`OpenTable.floors`, pure), not up to
  6 raycasts a frame; colour, fade and parent are set only when they change. Not on the 0.5 s pick as suggested: the arrows march,
  so heights from one pick would be wrong between picks. Standing still that's at most 20 looks in 5 s, from up to 1,800.
- **Tray:** finds the 15 balls first, within `Theme.Ui.TrayWaitSeconds` (30); without them it makes no box and no connections.
- **ItemEffects, HandCues, UiScale:** nothing is kept for a table with no effects, for a table that's gone, or for destroyed elements.
  UiScale prunes when an element is added, not in `setFactor(item, nil)`, which living elements (the banner, the hints) call too.
- **Checks:** 693 tests pass (2 new in `tests/opentable.spec.luau`), selene 0, luau-lsp 0. Not run in Studio.
- **Needs a Studio check:** 30 s idle in the lobby: arrows march, skip tables and sofas, follow a step up; switch tables and see the
  tray; leave a tutorial room and see one tray at the next table.
- **Decisions:** none.

## U14 One tray, and the right column checked against Mobile's buttons: 12d9345
- **Merged** dev-shubhan e28c2d3 (Mobile's right column, the lead's side reserves) first; no conflicts.
- **Tray race:** switching A to B and back to A while A's balls were still loading could leave two trays. New pure `Client/Swap`: only
  the newest build stays, whichever finishes first; `Hud.setTable` uses it. `tests/swap.spec.luau` tries every finishing order.
- **Overlaps:** a new spec in `tests/phonelayout.spec.luau` puts PhoneLayout and TouchLayout together at 667x375, 800x360 and 956x440
  (the last two with and without a notch and home bar), UI scale 80, 100 and 125%. View, Lock or Cancel, and Turn stay clear of Leave
  or Skip, the squares and bar, a refusal, the cards, clock, hints, banner, big moments, ability name, tutorial card, spin card, meter
  and gear; the normal view's View also of the level card, lobby buttons and reminder. Nothing overlapped, so no layout changed.
- **Limits:** the spec copies each piece's position from its code. Roblox's jump button is covered by Mobile's touchlayout.spec.
- **Checks:** 757 tests pass, selene 0, luau-lsp 0. Not run in Studio.
- **Needs a Studio check:** switch between two tables quickly, one tray; a phone's right column in both views.
- **Decisions:** none.

## U15 The art director's four points: 76864ad
- **Touch buttons:** Emote is a dark kit button (#171513, 2 px cream border, cream-white text), cream with ink text while held. The
  look is `Theme.Phone.TouchButton`; `Ui.touchButton(text, parent)` builds one, for Mobile's View, Lock, Cancel and Turn too.
- **Coin flip, not changed:** the RED header already is side red #ED105D with cream-white text. The maroon in the screenshot is
  the losing side's header partway through its 0.15 s fade to the dark box (`LoserSeconds`): #ED105D 60% of the way to #171513 is
  #6D1331. Blue does the same when it loses.
- **Coach:** its own ink figure, a cap with a peak and a whistle on a cord (`Ui.figure`, `Theme.Coin.CoachPieces`), on the top bar, the
  coin flip and the ability's name card. Not the "CO" monogram, which looks like an app's placeholder for a missing photo.
  Players whose picture is loading keep the plain figure. In the Play panel Coach isn't listed by the server, so it's unchanged.
- **Level card:** the XP line 16 to 20 px and "Coins" 17 to 20 px at 1080p, about 11.5 px in a 623 px tall window.
- **Checks:** 764 tests pass, selene 0, luau-lsp 0. Not seen on a screen yet.
- **Needs a Studio check:** Emote on a phone, idle and held; Coach on the top bar (PC and phone, where it's about 20 px) and in
  the coin flip, both sides winning; the level card's words inside the card.
- **Decisions:** Coach's look (Daniel).

## U15 follow-up, the lead's field names: 35ace47
- **Changed:** `Theme.Phone.TouchButton` is now Fill, Text, Border, BorderThickness, plus HeldFill and HeldText. Looks the same.
- **Checks:** 764 tests pass, selene 0, luau-lsp 0.

## U15 change of plan, the kit's own button: a83eedf
- **Changed:** Emote is `Ui.kitButton`, like Mobile's View, Lock and Turn; `Theme.Phone.TouchButton` and `Ui.touchButton` are gone.
- **Glow:** `Ui.kitButton` ignores Hover while the device is touch, so a tap can't leave its glow on; it still shows while held.
- **Checks:** 764 tests pass, selene 0, luau-lsp 0. Not seen on a screen yet.
- **Needs a Studio check:** tap Emote and View on a phone: the glow goes as the finger lifts. PC: buttons still glow under the mouse.

## U16 No lit buttons left after a tap, and a dark "No": f65ea16
- **Merged** dev-shubhan 0100b00 first; no conflicts.
- **Panels:** tabs, filters, the close button and the toggle's edge (same fault, on tablets) light up only while held or under a mouse,
  through one shared `Ui.isLit`, which `Ui.kitButton` uses too. The slider's edge is Mobile's and unchanged.
- **Leave question:** "No" is a dark kit button, same size and place; "Yes" keeps side red.
- **Checks:** 764 tests pass, selene 0, luau-lsp 0. Not seen on a screen yet.
- **Needs a Studio check:** phone or tablet: tap Shop tabs, Inventory filters and a panel's close button; none stays lit. PC: they still
  light up under the mouse. Leave during a game: "No" is dark and closes the question, "Yes" is red.
- **Decisions:** none.
