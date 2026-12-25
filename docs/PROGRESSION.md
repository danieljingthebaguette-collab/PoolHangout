# Progression: Coins, the ability collection and loadouts

Shubhan's brief of 2026-12-16 ("Persistent Ability Collection, Loadouts and Progression"), with Daniel's agreement to build it now, replaces GAME_SPEC's random-from-every-item rule and moves Progression ahead of launch. Every amount and price below is a placeholder in `Config.Progress`; nothing about the economy is final until Daniel approves it. Ability specs are in `docs/ABILITIES.md`.

## How it works

1. **Coins** come from playing: finishing a game you really played in, win or lose (`Coins.Complete`), plus a few for each of your own balls you sank (`PerPot`, at most `PotCap` a game), plus a bonus for the winning side (`Win`). Coins can't be bought. A future purchasable currency stays separate.
2. **The collection** (Abilities, Z): every ability, owned or not, with its rarity (Common, Uncommon, Rare, Epic), kind (Placement or Enhancer), line and status. An ability once owned is owned for good; using it in a game never removes it.
3. **The loadout:** up to `Loadout.Slots` (3) owned abilities, equipped in the collection, saved between sessions, and locked while you're joined to a table or playing.
4. **Unlocking** (Shop, C, Abilities tab): a random unlock (`Unlock.RollCost`) with the exact chance of each result shown (they add up to 100%), or a direct unlock of one ability (`Unlock.DirectCost` by rarity).
5. **In a game:** your bar fills as before (GAME_SPEC: Earning items) and gives one ability at random from the loadout you had when the game started, into slot 1 or 2. Pressing 1 or 2 uses it as before. The game only ever gives abilities you own and equipped. Coach and test tools are the only exceptions.

## Safety (all on the server)

- **Session lock** (Server/PlayerData): a server claims a player's record when they join, renews the claim at every save (autosave writes every record, so a held lock stays fresh), and lets it go when they leave. A record held by another live server is waited for a little; if it's still held, the player plays the session without saving. A lock not renewed for `Data.LockSeconds` belongs to a dead server and is taken over. Studio playtests share one lock name, so a stopped playtest can't lock the tester out.
- **Transactions** (Shared/Progress/Ledger): every payment and purchase has an id kept in the record's ledger (the last `Progress.Ledger`), so a game is paid once and a repeated request can't charge twice. Checks come first; the record changes only when all pass. A purchase saves straight away.
- **Requests** are rate-limited (`RequestCooldown`) and every argument is checked. The server decides prices, rolls and rewards; the reveal only shows the server's result.
- **Farming:** no Coins from a game with Coach in it, one decided in under `MinGameSeconds`, one you left, or one where you took fewer than `MinShots` shots. The win bonus needs the losing side to have played (`MinShots` between them), so throwing a game pays less. Games against the same opponents pay in full `RepeatLimit` times in `RepeatWindowSeconds`, then `RepeatShare`. Match Coins stop at `DailyCap` a UTC day.
- **Random unlocks** use earned Coins only, so Roblox's paid-random-item rules don't apply today. The server still checks `PolicyService` for each player and hides random unlocks from restricted players (direct unlocks stay), so a later paid path is already covered.
- **Data:** SaveData version 2 adds Coins, owned abilities, the loadout, cosmetics, boxes, the tutorial, stats, the day's Coins, the ledger and the lock. A version 1 record migrates cleanly. Keys stay `player_<UserId>`, and each write passes the user id for Roblox's right-to-be-forgotten tooling.

## Cosmetics

Looks only: no cosmetic changes the physics, a shot, the rules or any stat. Separate from abilities in every way: their own catalog, inventory, saving fields, transactions and reveal.

- **The catalog** (`Shared/Progress/Cosmetics`): cues, ball sets, shot effects, victories and emotes. Each item has a stable id that never changes when its look does, a kind, name, line, rarity, look (a key into `Theme.Cosmetics`), icon, preview, where it comes from (`default`, `shop` or `box`) and whether it's live. Everyone owns each kind's default. An id the catalog doesn't know (from a newer server) stays in the record untouched.
- **The Inventory** (B, in the lobby): a tab per kind, a rarity filter, every item owned or locked, the equipped one outlined in mint, "NEW" on items not looked at yet (cleared once their tab has been shown), a turning 3D preview of the chosen item (drag to turn it), and Equip. Equipping the default is how you take an item off. The server checks and saves every equip.
- **In play** (`Client/CosmeticLooks`): the server shows each player's choices on their Player as `Cosmetic_<kind>` attributes, so every screen draws them the same way.
  - **Cue:** each table's cue wears its current shooter's colors, on every screen. Only colors change; the cue's shape, length, tip, alignment and strike point are Daniel's `Client/Cue.luau`, untouched.
  - **Ball set:** your own, on your own screen, on every table: the balls' ink edges and an optional cue ball glow. Numbers, colors, stripes and the 8 stay as they are, so a set never hides which ball is which. A local prototype, as the brief asks.
  - **Shot effect:** a trail behind the shooter's cue ball while their shot rolls, on every screen.
  - **Victory:** a pose and a burst on each winner when a game ends.
  - **Emote:** G in the lobby plays your emote on every screen (`Progress.EmoteCooldown` apart; not in the top-down view).
- Poses play through `Client/CharacterPose` on the R6 joints and put them back exactly when they end.

## Boxes

- Three boxes: Cue Box, Ball Box and Style Box (shot effects, victories, emotes), each with its own pool (`Shared/Progress/Boxes`). The chance of every item is shown before you buy or open one, adding up to 100%: a rarity's weight (`Boxes.Weights`) shared evenly among the items of that rarity you can still get.
- A box gives one item you don't own. One with nothing left to give is swapped for half its price (`Boxes.RefundShare`).
- **Earning:** a free box every `Boxes.GamesPerBox` games that paid Coins, in turn (Style, Cue, Ball), once per game. **Buying:** with earned Coins at the box's price. No Robux, no wagering, nothing to cash out.
- **Opening** (`Client/BoxReveal`, on `Client/RewardReveal`): the server picks the item, takes the box and saves before the opening starts; the opening only shows it. The box (`Client/BoxModel`, built from parts) eases in, rocks the same way whatever is inside, the lid opens with sparkles in the item's rarity color, and the item rises out; then its card with Equip and Close. Skip, a click, or Reduced motion jump to the card. The shop behind doesn't update until the card shows, so nothing is spoiled. Closing the game mid-opening loses nothing: the item is already saved.

## The daily shop

- Four shop cosmetics a day (`Cosmetics.DailyCount`), the same in every server: they come from the UTC day number alone (`Shared/Progress/DailyShop`), and change at midnight UTC with a countdown from the server's clock. Prices are the item's normal price: no discounts, no "only 2 left", no fake timers.
- Every shop cosmetic is also for sale any day on the Cosmetics tab. Box-only items aren't sold directly.
- Each buy asks first ("Buy for 250?"), says how many Coins are missing when you're short, and shows "Owned" for what you have. The server checks everything again.

## Testing saves without real data

- In Studio, `Config.Debug.TestStore` puts every save in an in-memory store (`Server/TestStore`) that lasts one test session and never touches a real record. Published servers ignore it.
- `tests/savestore.spec.luau` runs the real claim, write and unlock against it: a fresh record, a second server waiting on a live lock and taking over an expired one, leaving, a stale server refused, a failed save and its retry, a store that's down, a version 1 migration, a crash before a purchase's save, a reward repeated across a reload, an opened box across a reload.
- Testing against the real DataStore needs Studio Access to API Services, which reaches production records, or a separate test experience. Neither is done: a separate test place is the safe way, and needs Daniel or Shubhan to create it.

## Dev tools (Studio only)

The owner's test panel has buttons that fire `DevCosmetics`: give a box, own every cosmetic, reset cosmetics, move the daily shop a day on, and make the next saves fail. The server ignores them outside Studio, and on a real store, so they can't reach production records. `TestCoins` (500 Coins) works the same way.

## Economy estimate (2026-12-21)

`tools/EconomySim.luau` (run in Studio through the MCP) reads today's placeholder numbers from Config. Play is assumed, not measured: 4-minute games plus 1 minute between, a winner sinking all 7 of their group and a loser 0-6. Rerun after any price change, and again with playtest numbers.

| win rate | Coins a game | Coins an hour | hours to the 600 daily cap |
|---|---|---|---|
| 30% | 32.8 | 394 | 1.5 |
| 50% | 37.5 | 450 | 1.3 |
| 70% | 42.0 | 504 | 1.2 |

A 20-minute session earns about 196 Coins (4 games), 45 minutes about 347 (9 games, 1.8 free boxes), 90 minutes the cap. At 50% wins, a random ability costs 2.7 games; a chosen one 4 (Common) to 32 (Epic) games; a cosmetic 3.2 (Common) to 26.5 (Epic) games.

What it shows:
- **Abilities run out fast:** with 5 live abilities and 3 starters, a new player owns all 5 after about 200 Coins, 5-6 games or half an hour. With all 14 live it is about 1,100 Coins by random unlocks, about 29 games or 2-3 days at the cap. Either more abilities go live before launch, or the roll costs more, or abilities need more than one unlock (levels, mastery); Daniel's call.
- **The shop's cosmetics** (4 Common, 5 Uncommon, 1 Rare) cost 2,230 Coins, about 59 games or 5 hours: a reasonable first week. The 6 box-only items take 30 games of free boxes.
- **Losing still pays 78% of winning** (about 32 against 41 Coins a game), so players who lose keep progressing, and throwing games or trading wins earns little: the win bonus is only 15.
- **Anti-farming, proposed additions** (not built; the daily cap already counts per account, in the saved record): **built 2026-12-25:** the repeat-opponent rule counts any opponent in common (`Rewards.repeats`), so a rotated 4th player no longer resets it; still to do: keep it across servers (today `Server/Progression` keeps it in one server's memory, so moving server resets it); flag accounts whose games all end close to `MinGameSeconds` for review, rather than block them automatically.

## XP and levels (2026-12-22, behind `Config.Progress.Xp.Enabled`)

- XP comes from real games only, under the Coins rules (`Rewards.forGame`'s reasons): nothing with Coach, for a game
  under `MinGameSeconds`, for a player who left or took fewer than `MinShots`; the repeat-opponent rule cuts it by the
  same share. No daily cap, since XP buys nothing. Placeholders: 40 for finishing, 25 more for a win, 5 per own pot
  (up to 7), so a typical game gives 50 to 100.
- Levels need `LevelBase` (100) XP for the first, 25 more for each later one, up to level 100: about 2 games for level 2
  and about 25 for level 10 (1,800 XP). Levels unlock nothing; they're for the level card (UI to come) and later ranked play.
- Saved as `xp` in the record (SaveData version 3; an older record starts at 0), sent with the progress state
  (`xp`, `level`) and with each game's `CoinsEarned`.

## Achievements (2026-12-25, behind `Config.Progress.Achievements.Enabled`)

- One-time goals, each paying a few Coins once: First Win, 10 and 50 real games finished, 10 wins, 50 and 250 own
  balls sunk, levels 5 and 10 (placeholders, 25 to 200 Coins, 750 in all). The list and amounts are in
  `Config.Progress.Achievements.List`.
- Counted only from real games: a game counts when the Coins rules call it "complete" (not with Coach, not short, not
  left, not idle), into `stats.realGames`, `realWins` and `pots` (at most 15 a game). The older `games` and `wins`
  still count every game, as before.
- Paid by `Progress/Achievements.award` through the ledger (kind `achievement`, outside the daily match cap), and the
  id kept in the record's `achievements`, so nothing pays twice (SaveData version 4; older records start at 0 with
  none earned). The progress state carries each achievement's value, goal and whether it's done. No UI yet.

- **What they add** (worked from the economy estimate's assumptions: 37.5 Coins and about 75 XP a game at 50% wins):
  First Win after about 2 games, Level 5 after 7, Regular 10, Potter 11, Ten Wins 20, Level 10 24, Veteran 50, Pot
  Master 55. That's about 400 Coins in the first 25 games on top of about 940 from matches (+43%), and 750 by game 55
  (+36%), so they speed up the early game, where abilities already run out fast (above). **Recommendation for
  Daniel:** halve the amounts, or pay the bigger ones in a free box (cosmetic) instead of Coins.

## Ability mastery (2026-12-25, behind `Config.Progress.Mastery.Enabled`)

- Each ability's uses in real games (the same "complete" rule) count towards tiers at 5, 20, 50 and 120 uses (Bronze,
  Silver, Gold, Master; placeholders), at most 6 uses from one game, so long games or spamming don't race it.
- For show only: a tier unlocks nothing and never changes how an ability works. Saved as `mastery` (ability id →
  uses) in the record (SaveData version 4) and sent with the progress state. Match counts each player's uses
  (`Match.Finished` seats' `used`). No UI yet.

## Decisions waiting on Daniel (recommendations first)

| Question | Recommendation | Built as |
|---|---|---|
| Random from the loadout, or choose when the bar fills? | **Random from the loadout.** Choosing at full bar adds a menu mid-turn, and the best pick would always be the same ability, so a 3-ability loadout would play like 1. Random keeps the 1/2 flow and makes the whole loadout matter. | Random |
| Loadout size: 2, 3 or 4 | **3.** 2 is close to always the same two; 4 dilutes the pick so much that a player can't plan around their abilities. Try 2 and 4 in playtests (`Loadout.Slots`). | 3 |
| Duplicates | **Exclude:** a random unlock only gives abilities you don't own, so Coins are never wasted. "Refund" (half the cost back on a duplicate) is the configurable alternative. | Exclude |
| Starter abilities | Today: **Power Shot, Freeze, Oil Slick** (one Enhancer, two Placements). Once the storyboard's are live: **the three Commons, Barriers, Spring Pad and 200% Shot**, so new players compete with real tools. | Power Shot, Freeze, Oil Slick |
| Rarities of today's 5 | Power Shot, Freeze, Oil Slick Common; Blast Ball, Pocket Block Uncommon | As recommended |
| Amounts | Complete 20, Win 15, 2 per own ball (7 max), roll 100, direct 150 / 300 / 600 / 1,200, tutorial 50, 600 a day: an Uncommon in about 3–4 games | Placeholders |
| A no-abilities mode beside the ability mode | Wait for player numbers: two queues halve the people at each kind of table. Revisit at the big playtest. | Not built |
| Studio saving | Keep Studio on the in-memory test store (`Config.Debug.TestStore`, below). Turning on Studio Access to API Services would point Studio at the real DataStore, which the brief rules out for testing | Test store in Studio |
| Cosmetic prices and rarities | Common 120, Uncommon 250, Rare 500, Epic 1,000 Coins direct; boxes 150–200; a free box every 5 paid games. A Rare is then about 10 games of play. | Placeholders (`Config.Progress.Cosmetics`, `Boxes`) |
| Which cosmetics are box-only | The flashiest of each kind (Aurora Cue, Neon Set, Comet and Rainbow trails, Fireworks, Spin), so boxes feel worth opening, but every kind has shop items too | As recommended |
| Box duplicates | **Exclude**: a box only gives what you don't own; one with nothing left is swapped for half its price. "Refund" is the configurable alternative (`Boxes.Duplicates`) | Exclude |
| Gamepasses and gifts | Not until monetization is decided; the shop's tabs say so | "Coming soon" tabs |

## Built so far

- [x] Progression core, session lock and transaction ledger (bb0e371)
- [x] Collection, loadout, the shop's Abilities tab and the reveal (33da4a1)
- [x] In-match abilities from the loadout snapshot (fda7eef)
- [ ] The storyboard's 9 abilities: specs in `docs/ABILITIES.md`, waiting on approval
- [x] Testable saves and the cosmetics core: test store, catalog, boxes, daily shop, ledger (59fa3ba)
- [x] Cosmetics in play, the Inventory, the shop's Daily Shop, Boxes and Cosmetics tabs, the box opening on a shared reveal, dev tools
- [ ] Gamepasses and gifting: waiting on the monetization decision
- [ ] Tutorial steps for Coins, the collection, the loadout and the shop
- [x] A 2-player Server & Clients test of rewards: two real games and a rematch, each paid once with the right amounts
- [ ] The session lock against a real DataStore, in a separate test experience
