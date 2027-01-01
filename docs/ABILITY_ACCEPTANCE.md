# Ability acceptance

What ships at launch and what proves each part of it (P27, 2027-01-01, from dev-shubhan 3ac4c9b). Nothing in the
roster was changed. Each cell cites the spec that proves it (`file`: the test's words), or "live" with the date of the
evidence, or **GAP**.

## The roster

| Ability | Ships at launch? | Why |
|---|---|---|
| Power Shot, Freeze, Oil Slick | **Yes**: starters, owned by every new player | `Progress/Abilities.luau` `live = true`, `unlock = "starter"`; `Config.Items.List` |
| Blast Ball, Pocket Block | **Yes**: unlocked with Coins (direct, by rarity Uncommon 300, or the random roll 100) | `live = true`, `unlock = "shop"`; `Config.Progress.Unlock` |
| Barriers, Spring Pad, 200% Shot, Vortex, Freeze Space, Parry, Ratio, Bomb Ball, Infinite Spin | **No**: development only | `live = false`; `Config.Abilities.DevOnly` true and `Abilities.Dev`; never in a loadout, the shop, a roll or a reward (progress: "the catalog…", "roll odds: only what can be given…"), and `tests/release.spec` blocks any of them reaching `Items.List`. Testers only, in Studio or at a Coach-only table (`tests/prodconfig`: "Give and the development abilities do nothing in a real game"). The ability tutorial lends 200% Shot, Spring Pad and Parry for its lessons only (abilitytutorial: "lends its charges… only tutorial-safe ones") |
| "Legacy" | none | The five launch abilities are the Phase 3 items. `Abilities.StoryboardFlowForLegacy` false keeps their own use flow: press 1 or 2, a target when needed |

## All 14 abilities at a glance (checked against the source, 2027-01-01, 85a37c5)

"Prod" is the build `tools/RCProd.sh` checks (PhysicsTestLive off). "Live" means seen in a Studio playtest. "2P"
means seen in a 2-player Server & Clients session.

| Ability | Built | Dev (Studio) | Prod build | Normal players | Its own effect on screen | Verified in play | Daniel |
|---|---|---|---|---|---|---|---|
| Power Shot | yes | yes | yes | starter | flame trail (placeholder) | live, Phase 3 onward; 2P 2026-12-27 | look (A10), numbers (A7) |
| Freeze | yes | yes | yes | starter | icy ring and tint | live 2026-12-21; 2P Phase 3 | same |
| Oil Slick | yes | yes | yes | starter | glossy patch | live 2027-01-01 | same |
| Blast Ball | yes | yes | yes | Coins | burst and ring | live Phase 3 onward | same |
| Pocket Block | yes | yes | yes | Coins | lid | live Phase 3; pocketblock.spec | same |
| Barriers | prototype | testers only | no | no | block, crack, chips | live 2026-12-27; 2P 2026-12-21 | A11 + its numbers |
| Spring Pad | prototype | testers only | no | no (lent in the ability tutorial only) | pad, spring, break | live vs Coach; 2P on a break 2026-12-21 | same |
| Vortex | prototype | testers only | no | no | turning disc | placed live; the bend in specs only | same, plus its strength |
| Freeze Space | prototype | testers only | no | no | icy disc | placed live, shot ended | same |
| 200% Shot | prototype | testers only | no | no (lent in the ability tutorial only) | the meter's stretch only | a 2.00 shot live | same |
| Bomb Ball | prototype | testers only | no | no | **none**: use banner only | live, no errors; 2P 2026-12-21 | same |
| Parry | prototype | testers only | no | no (lent in the ability tutorial only) | **none**: refusal badge only | 2P 2026-12-21 | same |
| Ratio | stand-in (a split, no real extra balls) | testers only | no | no | placeholder ring and text | live, solo | same, plus its split |
| Infinite Spin | prototype | testers only | no | no | **none**: use banner only | live 2026-12-27 | same |

**Why 5 and not 9.** GAME_SPEC's approved roster is the 5 Phase 3 items ("Items: The 5 items"). The storyboard's 9
arrived on 2026-12-16 as proposals. GAME_SPEC "Progression and money" says they show "as 'Coming soon' until approved
and built". They were built as tester-only prototypes on 2026-12-19 (`live = false`, `Config.Abilities.DevOnly`),
waiting on Daniel's numbers and on the 5 → 9 plan in ABILITIES.md. The code matches the spec, so nothing needs
correcting. Daniel's choice is DANIEL_APPROVAL A11. Switching one on is `live = true` plus leaving
`Config.Abilities.Dev`, one ability at a time, undone the same way.

## The matrix (the five launch abilities)

Specs are in `tests/`. "items" means `items.spec`, "physics" `items.physics.spec`, "touch" `touchabilities.spec`.

| | Power Shot | Blast Ball | Freeze | Oil Slick | Pocket Block |
|---|---|---|---|---|---|
| **Acquisition** | The bar fills at 12 points (items: "a full bar gives an item…", "each item is picked from the roll…"), only from the game's loadout (loadoutitems: "a full bar only gives abilities from its seat's loadout"); a starter (progress: "a new player owns the starters…") | as Power Shot; unlocked with Coins (progress: "buying an ability…", "rolling: charges once…") | as Power Shot (starter) | as Power Shot (starter) | as Blast Ball |
| **Selection** | Key or square, own turn, top-down only: live, 2026-12-21 walkthrough; one per shot (items: "one item per shot…") | as Power Shot | Waits for a target, with a ring preview: live 2026-12-21 (Freeze in the recovery walkthrough); touch pick (touch: "Freeze: on the ball the mouse picks…") | touch: "Oil Slick: on the felt the same spot…"; live, the Phase 3 build | touch: "Pocket Block: on each pocket…"; live, the Phase 3 build |
| **Activation** | items: "using an item spends it at once…"; server checks (serverremotes: "nonsense from a client…", remoteflood: "item and ability remotes flooded…") | items: "Blast Ball lasts one shot, even one the clock ran out on" | items: "Freeze needs a ball… that isn't the cue ball, the 8 or frozen already", "Freeze can't pick the last ball left in either group" | items: "Oil Slick needs a finite spot on the felt" | items: "Pocket Block needs a pocket that isn't blocked already", "…can't be used once the other side is shooting at the 8" |
| **Cancellation** | Power Shot and Blast Ball take effect at once: nothing to back out of (GAME_SPEC) | same | Back out before a target: touch: "selecting, backing out and cancelling by touch"; with the mouse, live (Phase 3) | same as Freeze | same as Freeze |
| **Gameplay effect** | physics: "past full power, with Power Shot, the cue ball leaves at that many times…"; items: "Power Shot lasts the turn, and a second can't be used while it's on"; the server takes power above 1 only while it is on (tableflow, around line 360; flow: maxPower ends as the turn passes) | physics: "the blast never pushes the cue ball or the hit ball", "a cue ball that hits nothing sets off no blast", "a blast shot comes out the same every time" | physics: "a ball glancing off a frozen ball comes off at the angle it hit", "the aim indicator stops at a frozen ball or a lid" | physics: "on oil a ball slows at OilSlowdown…, and two patches slow it no less than one" | physics: "a pocket with a lid takes no ball"; pocketblock (all 6 tests); items: "a lid already down stays for its full time…" |
| **Visual effect** | The flame trail: live (Phase 3, placeholder look, waits on Daniel's OK). Cleanup: effectcleanup "Effects: bursts, flames and hit sparks go on their own" | The burst and ring: live (Phase 3); effectcleanup as Power Shot | The icy ring: live 2026-12-21; effectcleanup "ItemEffects: every ability's look goes when the table clears…" | The patch: live; effectcleanup as Freeze | The lid: live; effectcleanup as Freeze |
| **With each other launch ability** | `launchcombos.spec` (new, P27): all 10 pairs and all five at once, 24 shots each. Every shot ends, stays under the break's speed, adds no speed beyond its launch (the blast aside), keeps a frozen ball still and out of the pockets, drops nothing into a lid, and plays the same twice. Rules: items "using an item spends it…" (a combo uses two slots) | launchcombos; physics "a blast never pushes a frozen ball" | launchcombos | launchcombos | launchcombos |
| **Turn transitions** | items: "Power Shot lasts the turn…" | items: "Blast Ball lasts one shot…" | items: "…last until the end of the other side's next turn", "in 2v2 an effect ends after the other team's next turn…", "a side can't pick the same ball or pocket on two of its turns in a row" | same as Freeze | same as Freeze |
| **Expiry** | Ends with the turn (items, as above) | Ends with the shot (items) | items: "the effects for the shot list frozen balls, blocked pockets and oil spots" (gone when expired) | same as Freeze | same as Freeze |
| **Match cleanup** | Every game starts with empty bars and slots (items: "a game starts with every seat's bar empty…"; `Match.new` makes a fresh `Items.new`, Match.luau:1211); `Match.destroy` clears every screen (ItemsChanged nil, Match.luau:1576); effectcleanup "ItemEffects: a table destroyed with its effects still up…". A taker gets the leaver's items and bar: live, 2- and 4-player sessions, 2026-11-30 | same | same | same | same |
| **Mobile** | touchpull: Power Shot's 150% pull fits every touch screen at every UI scale; touchtaps "an ability square tapped twice at once is used once". On a real phone: **GAP** (only a real-device check proves it) | touchtaps as Power Shot; real phone **GAP** | touch: "Freeze: …a fingertip just off it still means it"; real phone **GAP** | touch as above; real phone **GAP** | touch as above; real phone **GAP** |
| **Reduced Motion / low effects** | **GAP**: the flame trail (Client/Effects.luau:249, called from Client/ItemEffects.luau:593) doesn't read FeelBudget or the effects level, so it plays in full under Reduced motion and at the lowest level. UI's file: reported, not changed | **GAP**: the blast's burst (Client/Effects.luau:225, ItemEffects.luau:616) has the same problem. Its echo, `FeelDraw.blastEcho`, does respect FeelBudget | The ring and the patch are static: nothing to reduce. Placement looks go through FeelDraw, which respects Reduced motion (effectbudget, accessibility "Reduced motion and the effects level reach the game-feel moments…") | as Freeze | as Freeze |

### Gaps closed in P27

- **Launch abilities together.** `tests/combos.spec` only combined the storyboard abilities. It put the five launch
  abilities together in one case only, under placements. `tests/launchcombos.spec.luau` covers every pair: 11 tests,
  all passing.

### Gaps left, with owners

- **Reduced motion and low effects** for Power Shot's flame trail and Blast Ball's burst: `Client/Effects.luau:225,
  249` and `Client/ItemEffects.luau:593, 616` (UI). Either gate them on `FeelBudget.reduced()` and `FeelBudget.caps()`,
  as `FeelDraw` does, or confirm with Daniel that they stay.
- **A real phone** for every touch path (MOBILE.md, RELEASE_BLOCKERS C2).

## What only a live or 2-player check can prove

- Each ability's look, on screen, and Daniel's OK of it (they're placeholders; DECISIONS row 11).
- Every screen at the table seeing the same target and effect, and the same ball positions after an ability shot.
  That needs 2 or more players (BETA.md check 8). It was last seen for the storyboard abilities on 2026-12-21 and
  2026-12-27, and not in a recorded 2-player run of the five launch abilities since the progression changes.
- A seat takeover passing on items and the bar. Last seen live 2026-11-30; BETA.md check 6.
- Mouse back-out of a targeted ability before a target. Live only; there's no mouse spec.
- Touch on a real phone, and its frame rate during a Blast Ball or Power Shot shot.

## Crates

`tests/crates.spec.luau` (new, P27, 2 tests) runs on the real server handlers:
- **For every box and every rarity tier it can give**, the item the client is told to reveal is exactly the one
  granted and saved: the same id, new, of that tier, of a kind the box holds, one box spent, all of it in the saved
  record. The tier is forced through the Studio acceptance fixture.
- **Draining each box** through the handler never gives a duplicate while an unowned item remains, then refunds the
  empty box.

Already proven, reused rather than repeated:
- A repeated request id opens once: boxedge "a double open: the same request id opens once…"; cosmetics "a repeated
  open request opens nothing more…".
- A disconnect or close mid-opening keeps the item: boxedge "the result is told before the state that follows it, so
  closing mid-reveal keeps the item", "leaving right after the open is decided…", "a shutdown mid-opening…".
- The ledger names the told item for each tier: boxedge "every rarity through the acceptance fixture…".
- No duplicates at any roll: economy "a box never gives an owned item, from the first to the last, whatever the roll".
- The shop's listed chances are the ones the server rolls: boxedge "the Shop's chances are the server's…".
