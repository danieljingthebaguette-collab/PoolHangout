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
