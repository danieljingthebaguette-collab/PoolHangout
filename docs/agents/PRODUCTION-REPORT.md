# Production report (Claude 4, branch launch-production)

Newest last. The lead reads this before merging (docs/PARALLEL_DEVELOPMENT.md "Reporting").

## P1 (#20) Release profile check: 8015857

- **Changed:** tests/release.spec.luau (new), docs/RELEASE.md (new). No Config value changed.
- **What it does:** `lune run tests/run release` passes in development; `lune run tests/run release RELEASE` fails
  today naming `Debug.PhysicsTestLive`, `Debug.Coach`, `Debug.TestCoins` and `Abilities.Dev`, all closed by the one
  flag `PhysicsTestLive`. It also scans `src/`: every Studio-only flag must be read behind `IsStudio()` (checked by
  removing one gate: it failed as it should), and any new `Config.Debug` key must be classified.
- **Checks:** 529 passed, 0 failed; selene 0; luau-lsp 0.
- **Studio check:** none. **Requests:** none.
- **Daniel:** `Tutorial.TestersOnly` has to go off for launch too, or no new player gets the tutorial.

## P2 (#21) Security pass since bf3063f: 218aef4

- **Changed:** Server/PlayerData, Server/Progression, docs/PROGRESSION.md; new tests/serverharness.luau (runs the real
  server modules in Lune on fakes and the test store) and tests/serverremotes.spec.luau (10 tests).
- **Fixed, each with a test that failed before the fix:**
  1. Rejoining the same server while the leaving save was still under way loaded the older copy (75 Coins lost in the test).
  2. A server closing while a player was loading left their record locked, so their next session couldn't save for up to 15 min.
  3. Every loadout change was its own DataStore write: 20 equips made 20 writes, enough for a few players to use up a
     server's requests. Now it's saved with the autosave and on leaving, like cosmetics.
  4. A returning player whose record couldn't load was treated as new and sent into the tutorial.
- **Checks:** 539 passed, 0 failed; selene 0; luau-lsp 0. No physics file touched.
- **Studio check:** join, change the loadout, leave, rejoin at once: the loadout is kept and saving is on.
- **Daniel:** none.
- **Requests (lead's files, both low priority):**
  1. `Server/TableService`, joining and leaving has no limit: pressing E then Leave over and over calls off a table's
     start and banners everyone each time. Beside `lastPlay`, add `local lastLeft: { [Player]: number } = {}` (cleared on
     PlayerRemoving); in the `LeaveTable` handler set `lastLeft[player] = os.clock()` after `unjoin(player)`; in the
     prompt's `Triggered` handler and `PlayRequest`, return while
     `os.clock() - (lastLeft[player] or -math.huge) < Config.Join.PlayCooldown`.
  2. `Server/PhysicsTest`: `ClientReady` → `announce` has no limit, while TableService's handler for the same remote
     does. Add the same `Config.Join.ReadyCooldown` check per player. It only runs with the test mode on.

### Every remote a client can send

Read in full on 2026-12-30. "Harness" means tests/serverremotes.spec sends it nonsense and too-fast requests.

| Remote | Who may, and when | Arguments | Rate | Verdict |
|---|---|---|---|---|
| RequestShot | this turn's shooter, balls at rest, no ability pending | direction and power finite and in range, called pocket exists and is open, spin within MaxOffset, cue spot legal | RequestCooldown | OK |
| AimUpdate | the shooter, balls at rest | readAim: types, finite, in range | RelayMinGap | OK, display only |
| UseItem | the shooter with the clock running | slot whole 1-2, target checked with the lock-outs | UseCooldown | OK |
| ActivateAbility, PlaceAbility | as UseItem, and a tester or the ability course while DevOnly is on | slot; point finite, snapped by the server | ActivateCooldown | OK |
| CancelAbility | the shooter with one pending, same gate | none | ActivateCooldown | OK |
| GiveItem | a tester; outside Studio only when every other seat is Coach | a known item name | none | OK, closed by the release flag |
| Rematch | a player still in a decided game | boolean | one vote a game | OK |
| PlayRequest | not at a table or in the tutorial | string up to 16 long, a mode or a real table | PlayCooldown | OK |
| LeaveTable | anyone | none | none | Low: request 1 |
| ClientReady | anyone | none | ReadyCooldown in TableService, none in PhysicsTest | Low: request 2 |
| Tutorial | anyone; each event checked against their room and course | string from a fixed list | EventCooldown, ReplayCooldown | OK |
| SaveSettings | record loaded | rebuilt field by field, clamped | SaveCooldown | OK, harness |
| EquipLoadout | record loaded, not at a table | list of owned live ids, no repeats, 1 to Slots | RequestCooldown | Fixed (3), harness |
| UnlockAbility | record loaded, enough Coins | known id, not owned | RequestCooldown | OK, harness. No request id: a second one is refused as already owned |
| RollAbility | record loaded, enough Coins, policy allows | none | RequestCooldown | OK. No request id, so two sends past the cooldown are two rolls, each paid for |
| EquipCosmetic | record loaded | known kind, owned live id of that kind | RequestCooldown | OK, harness |
| BuyCosmetic, BuyBox, OpenBox | record loaded; Coins, offer or box held | ids checked, request id 8-64 plain characters | RequestCooldown | OK, harness: a repeat does nothing |
| SeenCosmetics | record loaded | first 64 entries only | none | OK: no save, only clears marks |
| PlayEmote | an owned emote equipped | none | EmoteCooldown | OK |
| TestCoins | a tester, and only a record that can't reach real saves | none | RequestCooldown | OK, harness |
| DevCosmetics | Studio only, test store only | each action checked | none | OK, harness |
| TestRack, TestShoot, TestTune, TestPrint | a tester | numbers finite, in the slider's range | none | OK. In a published server the owner's sliders change every table's physics, real games included, until the release flag is off |

Boxes don't check PolicyService as rolls do. Neither is paid for with Robux, so nothing is wrong today; if a paid path
is ever added, boxes need the same check first.
