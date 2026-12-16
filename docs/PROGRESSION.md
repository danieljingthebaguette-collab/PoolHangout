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
| Studio saving | Turn on Game Settings → Security → Enable Studio Access to API Services, so the session lock and saves can be tested in Studio | Off today: Studio plays on a fresh record |

## Built so far

- [x] Progression core, session lock and transaction ledger (bb0e371)
- [x] Collection, loadout, the shop's Abilities tab and the reveal (33da4a1)
- [x] In-match abilities from the loadout snapshot (fda7eef)
- [ ] The storyboard's 9 abilities: specs in `docs/ABILITIES.md`, waiting on approval
- [ ] Cosmetics (cue skins, ball skins, emotes, animations, effects), boxes and their opening, equipping
- [ ] Daily shop rotation from the server, direct cosmetic purchases, gamepass and gifting groundwork (no real-money purchases without approval)
- [ ] Tutorial steps for Coins, the collection, the loadout and the shop
- [ ] A 2-player test of rewards (a real game against a person, not Coach) and of the session lock in a published server
