# Progression: Coins, the ability collection and loadouts

Shubhan's brief of 2026-12-16 ("Persistent Ability Collection, Loadouts and Progression"), with Daniel's agreement to build it now, replaces GAME_SPEC's random-from-every-item rule and moves Progression ahead of launch. Every amount and price below is a placeholder in `Config.Progress`; nothing about the economy is final until Daniel approves it. Ability specs are in `docs/ABILITIES.md`.

## How it works

1. **Coins** come from playing: finishing a game you really played in, win or lose (`Coins.Complete`), plus a few for each of your own balls you sank (`PerPot`, at most `PotCap` a game) (your own as the item bar counts them: your group, or any but the 8 on an open table, never on the break or a foul; fixed 2026-12-26, when every fair drop counted, the other side's balls and the 8 included, from Astra's economy review), plus a bonus for the winning side (`Win`). Coins can't be bought. A future purchasable currency stays separate.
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

## What a save guarantees, and what it doesn't (2026-12-26)

Measured against the in-memory test store only (tests/savestore.spec: 18 cases with failures injected); a real
DataStore has never been used for testing, and needs a separate test experience (RELEASE_BLOCKERS C4).

- **Saved at once:** every purchase, box opening, unlock and a game's payment (`PlayerData.changed(player, true)`),
  each with its request or game id in the ledger, so a retry after a failure can't pay or charge twice.
- **Saved within `Data.AutosaveSeconds` (120 s):** settings, the equipped loadout and cosmetics, stats and seen marks.
  (The loadout moved here on 2026-12-30: saving each change at once let one player's repeated equips use up the
  server's DataStore requests. The tutorial is saved at once.)
- **On leaving and on shutdown** (`BindToClose` waits for every save under way): everything, then the lock is let go.
- **A save that fails** is retried (`Tries` 3, `RetrySeconds` 2 apart), and the next autosave writes the latest
  record; three failed autosaves in a row lose nothing that the fourth doesn't write.
- **Rejoining the same server** waits for the leaving save, so it can't load the copy from before it. **A server that
  closes while a player is loading** lets their record go (both fixed 2026-12-30, tests/serverremotes.spec).
- **Can be lost:** what changed since the last successful save if the server dies without `BindToClose` running
  (a crash): at most a payment whose save failed every try, or up to 120 s of settings. A purchase or opening lost
  this way is lost whole (Coins not spent, item not given), never half.
- **Never overwritten:** a record another live server holds (the session lock), a record that couldn't be loaded
  (the player plays without saving and is told so), fields a newer server added (kept unknown), and a newer version
  (never downgraded).
- **The optional fields** (`recent`, `daily.xp`, `daily.abandoned`) are written only with `PersistRepeats` (all
  three) or `PersistForfeits` (`daily.abandoned` alone); with both off, a record saved today is unchanged. With both
  on, a forfeit is counted once. Each flag works without the other: PersistForfeits alone keeps the XP count on the
  server, PersistRepeats alone already saves the forfeit count.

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
- **Earning:** a free box every `Boxes.GamesPerBox` real games that paid Coins (an early-forfeit share doesn't count, P15), in turn (Style, Cue, Ball), once per game. **Buying:** with earned Coins at the box's price. No Robux, no wagering, nothing to cash out.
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

## Economy simulation (2026-12-25)

`lune run tools/EconomySim` plays simulated players through the game's own pure rules (Rewards, Levels, Achievements, Mastery, Boxes and the Ledger's buys and openings, on a real SaveData record), 200 per profile, so it follows any Config change. `lune run tools/EconomySim presets` compares alternative values; none is applied. Play is assumed, not measured (the PROFILES table): casual 30 min a day at 40% wins, regular 90 min at 50%, skilled 90 min at 65%, "one friend" 60 min always against the same friend, and a friend group rotating 3 opponents. Every profile spends greedily (abilities, then the cheapest cosmetic, boxes opened at once), so collection times are the fastest possible.

| | casual | regular | skilled | one friend |
|---|---|---|---|---|
| Coins an hour (first 10 h) | 362 | 463 | 484 | 492 (270 under the old rule) |
| level at 10 h / 50 h / 100 h | 19 / 46 / 66 | 23 / 54 / 78 | 26 / 61 / 87 | 24 / 56 / 80 |
| first cosmetic bought | 0.3 h | 0.3 h | 0.2 h | 0.3 h |
| first free box | 0.5 h | 0.5 h | 0.4 h | 0.5 h |
| first ability unlocked | 4.8 h | 4.6 h | 3.5 h | 4.0 h |
| both live abilities | 7.4 h | 5.1 h | 6.7 h | 4.6 h |
| all 47 cosmetics (21 before 2026-12-25) | 19.9 h | 15.4 h | 15.7 h | 14.2 h |
| a Master (tier 4) ability | 27 h | 16 h | 12 h | 15 h |
| Coins for the 9 storyboard abilities (3,750) | 10.6 h | 7.9 h | 7.2 h | 7.3 h |
| Coins unspent at 50 h | 16,100 | 22,800 | 23,200 | 24,800 |

(Rerun 2026-12-30 on the current rules, 200 players a profile. The ability rows moved: this table still had their
numbers from before the 26 extra cosmetics, whose cheap ones a greedy player buys first, and the one-friend storyboard
row was from the old repeat rule. No amount changed.)

What it shows:
- **Too fast, then meaningless** (eased 2026-12-25 by 26 more cosmetics: everything now takes 14-20 h). Before, everything buyable was owned in 7-10 hours of play; after that Coins only pile up (about 20,000-27,000 unspent at 50 h). The fix is content and long goals, not prices: the 9 storyboard abilities going live (another 8-16 hours), more cosmetics per kind, and mastery and achievements that take weeks. Raising prices would only slow the first hours, which already feel right (a first cosmetic in 20 minutes, a box in 30).
- **The repeat rule hit friends unevenly** (fixed: "Playing with friends" below).
- **The daily cap (600) almost never matters:** only skilled 90-minute players reach it, on 20% of their games by 50 h. It's a safety net against farming, not a pacing tool; keep it.
- **Levels** reach 46-61 in 50 hours of the 100. "Slower levels" (each level +50 XP) gives 33-39 at 50 h, closer to a level that means something months in.
- **Mastery** gets a Master ability in 12-27 h; tiers at 10/40/100/250 uses push that to 32-35 h for regulars and beyond 50 h for casual players. Mastery counts uses capped at 6 a game, never a power change.
- **A box every 8 paid games** (not 5) stretches all 21 cosmetics from 7-9 h to 10-13 h without touching any price.

None of these is applied: every number stays a placeholder in `Config.Progress` until Daniel picks.

- **Anti-farming, proposed additions** (not built; the daily cap already counts per account, in the saved record): **built 2026-12-25:** the repeat-opponent rule counts any opponent in common (`Rewards.repeats`), so a rotated 4th player no longer resets it; built behind `PersistRepeats` (off): keeping it across servers (above, "Across servers"); flag accounts whose games all end close to `MinGameSeconds` for review, rather than block them automatically.

### Every profile, rerun 2026-12-30

Today's `Config.Progress`, 200 simulated players each. Medians for the times.

| Profile | Coins/h, first 10 h | level at 10 / 50 h | every cosmetic | games stopped by the daily cap by 50 h |
|---|---|---|---|---|
| casual | 362 | 19 / 46 | 19.9 h | 0 of 462 |
| regular | 463 | 23 / 54 | 15.4 h | 16 of 546 |
| skilled | 484 | 26 / 61 | 15.7 h | 120 of 600 |
| skilled, quick legal wins | 495 | 27 / 64 | 15.2 h | 373 of 858 |
| one friend, or 3 friends in turn | 492 | 24 / 56 | 14.2 h | 0 of 546 |
| four friends, 2v2 | 369 | 19 / 47 | 18.4 h | 0 of 462 |
| strangers, hopping servers | 492 | 24 / 56 | 14.2 h | 0 of 546 |
| regular, opponents leave early 1 in 4 | 404 | 20 / 48 | 17.1 h | 2 of 546 |
| quick forfeits by a friend | 36 | 3 / 9 | 70.2 h | 0 of 1,974 |
| **quick forfeits, hopping servers** | **450** | 16 / 39 | **5.4 h** | 0 of 1,974 |
| alt account, full-length games, hopping | 385 | 29 / 68 | 22.4 h | 675 of 984 |

The one row that's out of line is arranged forfeits while hopping servers: every cosmetic in 5.4 hours, about three
times faster than anyone playing properly. `PersistForfeits` or `PersistRepeats` brings it to the same 36 Coins an hour
as in one server and changes no honest profile. That is the case for turning one of them on before launch (Daniel).

What a preset changes, against today (the rows it leaves the same are left out):

| Preset | What moves |
|---|---|
| `PersistForfeits` alone, or `PersistRepeats` | forfeits while hopping servers 450 → 36 Coins/h; nothing else |
| the old repeat rule | one friend 492 → 270, four friends 368 → 218, forfeits by a friend 36 → 523 |
| real repeats at 75% | one friend 492 → 415, four friends 368 → 317 |
| early forfeits pay nobody | both forfeit profiles to 0; a regular whose opponents leave early 405 → 371 |
| XP not scaled by length | the alt reaches level 37 at 10 h, not 29; quick legal wins 32, not 27 |
| XP hard cap 1,500 a day | the alt 29 → 22, quick legal wins 27 → 26 |
| each level +50 XP, not +25 | casual 19 → 14, regular 23 → 17, alt 29 → 21 |
| a free box every 8 paid games, not 5 | every cosmetic: casual 19.9 → 29.0 h, regular 15.3 → 21.9 h, one friend 14.2 → 20.5 h |

## Economy pass P15 (2026-12-31): personas, two fixes, five proposals

`lune run tools/EconomySim personas [preset word] [runs]` plays the brief's kinds of player (40 each, about 50 s on
this PC) through the game's own reward code and prints Coins earned and held, XP, level, abilities and cosmetics owned
and free boxes earned at 30 min, 1, 5, 10 and 50 h. **Everything about play is assumed, not measured:** minutes a day,
game length, win rate, pots, how often the other side runs the table, and greedy spending (the cheapest ability, then
the cheapest cosmetic, every box opened at once). The persona table is `PERSONAS` in the tool.

**Today's rules** (after the two fixes below), each cell Coins earned · level · abilities owned (of 5) · cosmetics
owned (of 47) · free boxes earned:

| Persona (assumed play) | 30 min | 1 h | 5 h | 10 h | 50 h |
|---|---|---|---|---|---|
| new player (30 min a day, 35% wins, run over in 1 loss in 5) | 160 · L3 · 3 · 6 · 0 | 295 · L4 · 3 · 8 · 1 | 1,547 · L11 · 3.6 · 21 · 7 | 2,993 · L17 · 4.5 · 33 · 14 | 12,415 · L41 · 5 · 47 · 70 |
| casual (30 min, 40%) | 181 · L3 · 3 · 6 · 0 | 390 · L5 · 3 · 9 · 1 | 1,770 · L12 · 3.5 · 23 · 8 | 3,453 · L18 · 4.8 · 35 · 15 | 14,345 · L45 · 5 · 47 · 77 |
| skilled (90 min, 65%) | 285 · L4 · 3 · 8 · 1 | 695 · L7 · 3 · 12 · 2 | 2,798 · L17 · 4.1 · 29 · 10 | 4,837 · L26 · 5 · 41 · 20 | 20,792 · L61 · 5 · 47 · 98 |
| frequent loser (60 min, 20%, run over in 1 loss in 4) | 137 · L3 · 3 · 6 · 0 | 255 · L4 · 3 · 8 · 1 | 1,483 · L11 · 3.6 · 21 · 7 | 2,846 · L17 · 4.3 · 33 · 15 | 11,978 · L40 · 5 · 47 · 74 |
| two friends, 1v1 (60 min) | 259 · L4 · 3 · 8 · 1 | 592 · L6 · 3 · 11 · 2 | 2,740 · L16 · 4.6 · 28 · 10 | 4,764 · L23 · 5 · 41 · 20 | 20,691 · L55 · 5 · 47 · 103 |
| four friends, 2v2 (60 min) | 186 · L3 · 3 · 7 · 1 | 400 · L5 · 3 · 9 · 2 | 1,843 · L13 · 3.6 · 24 · 8 | 3,433 · L19 · 4.9 · 36 · 17 | 15,080 · L45 · 5 · 47 · 85 |
| cosmetic collector (90 min, cosmetics first) | 254 · L4 · 3 · 8 · 1 | 586 · L6 · 3 · 11 · 2 | 2,670 · L15 · 3 · 30 · 10 | 4,623 · L23 · 5 · 41 · 20 | 20,014 · L54 · 5 · 47 · 102 |
| long-term dedicated (3 h a day, 55%) | 269 · L4 · 3 · 8 · 1 | 624 · L6 · 3 · 12 · 2 | 1,942 · L16 · 4.2 · 21 · 6 | 3,085 · L24 · 4.3 · 32 · 12 | 11,026 · L56 · 5 · 47 · 53 |
| farmer: alt account, 2.5-min games, hopping | 790 · L5 · 4 · 11 · 2 | 900 · L8 · 4 · 12 · 2 | 2,550 · L20 · 5 · 23 · 7 | 3,848 · L29 · 5 · 34 · 13 | 16,191 · L68 · 5 · 47 · 66 |
| farmer: alt sits out 1.6-min games | 685 · L5 · 3 · 13 · 3 | 775 · L7 · 3 · 14 · 3 | 2,425 · L18 · 3 · 29 · 10 | 3,659 · L26 · 5 · 38 · 18 | 15,761 · L62 · 5 · 47 · 90 |
| farmer: arranged quick forfeits, hopping | 220 · L2 · 3 · 6 · 0 | 440 · L4 · 3 · 8 · 0 | 2,328 · L11 · 3 · 19 · 0 | 4,495 · L16 · 3 · 28 · 0 | 21,864 · L39 · 5 · 35 · 0 |

What it shows:
- **The first hour is thin for the players most likely to leave.** A new player or a frequent loser has 255-295
  Coins, one box and no new ability after an hour; a skilled player has 695.
- **2v2 pays about 70% of 1v1** for the same hour with the same friends (3,433 against 4,764 at 10 h): each player sinks
  about half the balls, and pots are counted per player.
- **The daily cap is what slows the 3-hours-a-day player:** 600 Coins a day leaves them about 200 Coins an hour after
  their first hour each day (11,026 at 50 h, against 20,792 for a skilled 90-minute player). Working as designed
  (anti-farming), but it's the one place a long session earns less; Daniel's call whether 600 is right.
- **Farmers stay inside honest pacing** thanks to the cap, except arranged quick forfeits while hopping servers: 4,495
  Coins at 10 h, the most of anyone. `PersistForfeits` (built, off; RELEASE_BLOCKERS) closes it; the box fix below
  already takes their free boxes (394 → 0 by 50 h).

### Fixed (correctness, with specs that failed before)

1. **A game reported twice counted twice** for everything but Coins (tests/economy.spec "the same game reported twice
   counts once"): the ledger refused the second Coins payment, but XP, `stats.games`, the achievement counters and
   mastery were added again (XP 100 → 200). Server/Progression now settles each game id once (the last 200 kept).
   Match doesn't report a game twice today, so no live record is known to be affected; this makes "paid once" true for
   every reward.
2. **Early-forfeit shares counted toward free boxes** (tests/economy.spec "early-forfeit shares don't count toward free
   boxes"). GAME_SPEC gives a free box "every few real games"; a half-Coins share for an opponent leaving early counted
   as a paid game, so arranged forfeits earned a box every 5 of them (394 boxes by 50 h hopping servers). Now only a
   real game ("complete", `Rewards.real`) counts in `stats.paidGames`. Its Coins are unchanged.
3. **A win the other side barely played counted as a real win** for First Win and Ten Wins (tests/achievements.spec),
   though the end screen said it paid no win bonus ("noWinBonus"). An idle second account could farm both (125 Coins
   once). `realWins` now needs the win bonus's own test.

No other defect found: every payment, buy and box opening has its id in the ledger; boxes and random unlocks never give
an owned item (economy.spec runs every box to empty); the daily cap and the 3-a-day forfeit cap hold; a leaver gets
nothing; nothing pays in a game with Coach.

### Balance proposals for Daniel (all built, all off; nothing players get today changed)

Each is a `Config.Progress` value, off by default, reversible by setting it back; compare any of them with
`lune run tools/EconomySim personas <word>` (30 players each). Numbers are Coins earned at 1 h / 10 h unless marked.

| Proposal (flag) | Why | Before → after | Recommendation |
|---|---|---|---|
| **A run-out loser is paid** (`Coins.FewShotsPay`) | A player who stayed for a real-length game (90 s, nobody left) but only got 1-2 shots because the other side ran the table is "idle" today and gets nothing, and the winner loses the win bonus. One shot is enough while it's on | frequent loser 255 → 340 / 2,846 → 3,326; new player 295 → 317 / 2,993 → 3,274; skilled, collector, dedicated unchanged. Risk: an alt that takes one shot in 1.6-min games now gives its main the win XP (level 62 → 73 at 50 h; Coins capped, unchanged) | **On.** It's what the rule says it does ("a player who stayed to the end and really played"); the XP risk is small and XP buys nothing |
| **2v2 counts the side's pots** (`Coins.TeamPots`) | Each teammate earns per ball as if they'd sunk all of their side's (at most `PotCap`), so 2v2 pays like 1v1 | four friends 2v2 400 → 484 / 3,433 → 4,025 (1v1 friends: 4,764); every 1v1 persona unchanged | **On.** Removes the reason to avoid 2v2 |
| **A little for losing** (`Coins.LossBonus`, 0 → 5) | Finishing a lost game pays 20 + pots today; +5 makes losing streaks hurt less without paying for losing on purpose (the idle, short and leave rules still apply) | frequent loser 255 → 287 / 2,846 → 3,117; skilled 4,837 → 4,850 | Optional; FewShotsPay does more for the same players |
| **A new player's first 10 paid games +10 Coins each** (`Coins.NewPlayerGames` 10, `NewPlayerBonus` 10) | A first unlock or cosmetic sooner, counted in games played, never in time, so nothing expires and nothing pressures a return | new player 295 → 375 at 1 h; everyone +100 once; 10 h within 3% | **On**, and the end screen should say "+10 welcome" (a UI request) |
| **An early first free box** (`Boxes.FirstBoxAt` 0 → 2) | One extra box after the 2nd paid game, then the usual every 5, so the box opening is seen in the first session | boxes at 1 h: new player 1.0 → 2.0, frequent loser 1.1 → 2.0; one extra box for everyone, nothing else | **On.** Cheapest way to show the best moment early |
| All five together | | new player 295 → 434 / 2,993 → 3,660; frequent loser 255 → 467 / 2,846 → 3,811; four friends 400 → 647 / 3,433 → 4,600; skilled 695 → 808 / 4,837 → 4,851; farmers unchanged in Coins | Turn on FewShotsPay, TeamPots and FirstBoxAt first |

Not proposed: anything with streaks, timers, daily logins or reminders, and no change to prices, rarities or odds.

## Boxes and purchases under failure, and the odds audit (P22, 2027-01-01)

`tests/boxedge.spec.luau` runs the real server modules on the in-memory store. Each case checks the record, the ledger, the store and what the client is told. Nothing needed fixing.

- **The same open request twice:** it opens once, and the repeat is refused "Already done" with no reveal. Two different ids open two boxes, never the same item. Two ids in the same moment: the cooldown takes one and the other does nothing.
- **Closing the Shop mid-reveal:** the result is sent before the state, and both are saved before any reveal plays, so closing keeps the item.
- **Leaving right after the decision:** the item and the spent box are saved once, and the record is released. After rejoining, the resent request opens nothing.
- **The save after the decision failing:** the store keeps the box and no item, with nothing half-written. The autosave then writes both, and the next load has the item once and no box.
- **The opening's save and three autosaves failing in a row:** nothing is lost, and the next autosave writes the latest record.
- **A shutdown mid-opening:** BindToClose writes it and releases the record.
- **Exactly enough Coins, twice:** one buy, then "Not enough Coins". The same holds for a cosmetic.
- **The midnight rollover:** an offer sells before midnight. After midnight, yesterday's offer is refused "That offer has ended", takes nothing, and today's offers are sent.
- **A box with only owned items left:** it can't be bought ("You own everything in this box", no Coins taken). One already held opens for its refund, never a duplicate.
- **Every reveal tier through the acceptance fixture:** the ledger's "open" entry names the item the client was told, at that rarity.
- **The odds audit:** the Shop's listed chances are the server's own (`Boxes.odds`) for nothing owned, one of each rarity owned, one item left and everything owned. Owned items are always excluded, and the rest are renormalised by rarity weight and split evenly, adding up to 100%. A 20,000-step sweep of the roll lands only on listed items, as often as listed. No chance is under 0.05%, so none shows as "0.0%".
- **Near misses:** none. The box's lead-up is the same for every result. Its inner glow is the box's own colour until the lid opens, and only then the real rarity's (Client/BoxModel `setGlow`). The ability capsule is cream until it glows in the real rarity, and there's no cycling through other items.

## Remote abuse audit (P23, 2027-01-01)

Every client-to-server remote in `Shared/Remotes.luau`, against its server handler. `tests/remoteflood.spec.luau`
floods each one the harness can drive (200 calls in a second, malformed and well-formed) and checks: no error, no state
change from bad input, and work bounded by the cooldown (DataStore writes, replies, shots, relays). "Dropped" means a
request inside the cooldown.

| Remote | Handler | Types | NaN / inf | Limit | 200 in 1 s | Dropped gets a reply? |
|---|---|---|---|---|---|---|
| EquipLoadout | Progression.luau `equip` | `Loadout.check`: array only, live owned ids | n/a (ids) | `RequestCooldown` 0.4 | ≤ 3 taken, no immediate save | No |
| UnlockAbility | Progression.luau `buy` | string id | n/a | 0.4 | ≤ 3 | No |
| RollAbility | Progression.luau `roll` | no arguments | n/a | 0.4, PolicyService | ≤ 3 rolls | No |
| TestCoins | Progression.luau:503 | none; tester and test store only | n/a | 0.4 | nothing on a live server | No |
| EquipCosmetic | Cosmetics.luau `equip` | kind in `DEFAULTS`, live owned id | n/a | 0.4 | ≤ 3, no immediate save | No |
| BuyCosmetic, BuyBox, OpenBox | Cosmetics.luau `buy`/`buyBox`/`open` | string id, `where`, request id 8-64 `[%w-]` | n/a | 0.4 + Ledger's seen ids | ≤ 3, one write each at most (P16 coalescing) | No |
| SeenCosmetics | Cosmetics.luau `seen` | table, first 64 entries | n/a | none (cheap, no immediate save) | ≤ 64 lookups a call | n/a |
| PlayEmote | Cosmetics.luau `emote` | none; the emote comes from the server's attribute | n/a | `EmoteCooldown` 3 | ≤ 1 broadcast | No |
| DevCosmetics | Cosmetics.luau `dev` | action string, value typed per action | `value == value`, `abs ≤ 365`, `0-10` | Studio only | nothing live | No |
| SaveSettings | PlayerData.luau `takeSettings` | `cleanSettings`: every field typed, clamped | `isNumber` rejects both | `SaveCooldown` 0.5 | one take per cooldown, no write (autosave) | **Fixed here:** the newest settings inside the cooldown are now taken when it ends |
| RequestShot | Match.luau:711 `shoot` | `readShot`, `readSpin`, `cueSpotAllowed` | `isFinite` on length and spin, range checks | `Shot.RequestCooldown` 0.5, shooter only, not rolling | exactly 1 shot | No (the shooter's screen times out its own pull) |
| AimUpdate | Match.luau:582 `relayAim` | `readAim` | `isFinite` on aim, ranges on pull and spot | `RelayMinGap` 0.08, shooter only | ≤ 13 relays | n/a (display) |
| UseItem | Match.luau:916 | `Items.use` | Items' own checks | `UseCooldown` 0.5 | nothing used from garbage | A refused target gets ItemRefused |
| ActivateAbility, PlaceAbility, CancelAbility | Match.luau:1010-1110 | `Items.activate`/`place` | Items' own checks | `ActivateCooldown` 0.5, dev abilities only | nothing from garbage | ItemRefused on a refusal |
| GiveItem | Match.luau:978 | string in `Items.List` | n/a | tester only, no cooldown | nothing for a non-tester | No |
| Rematch | TableService.luau:504 → Match.luau:1424 `vote` | boolean | n/a | one answer per game | ignored | n/a |
| PlayRequest | TableService.luau:519 | string ≤ 16 | n/a | `PlayCooldown` 1 | ≤ 2 replies | No |
| LeaveTable | TableService.luau:585, TutorialService.luau:905 | none | n/a | none (idempotent) | nothing for a player not at a table | n/a |
| Tutorial | TutorialService.luau:864 | string, known events only | n/a | `EventCooldown` 0.25, `ReplayCooldown` | no room from garbage | No |
| ClientReady | TableService.luau:488, PhysicsTest.luau:72 | none | n/a | `ReadyCooldown` 2, one late answer | ≤ 2 answers | Yes: one late answer |
| TestRack, TestTune, TestPrint, TestShoot | PhysicsTest.luau:103-175 | number checks, slider ranges | NaN fails the range | tester only, no cooldown | not driven here (no PhysicsTest in the harness) | No |

Found, for their owners (none is a defect a player can exploit):
- `Cosmetics.luau:100` and `Progression.luau:189` (`admit`) drop requests inside the cooldown with no reply. The
  client fires and forgets (`CosmeticStore.luau:113-127` keeps no pending state), so nothing gets stuck; a second press
  0.4 s later works. Recommended: keep it. A reply per dropped request would let a flood double the server's sends.
- `TableService.luau:522-527, 534`: PlayRequest inside `PlayCooldown`, or from a player with no character, gets no
  reply. Lead: check that the Play panel never waits on one.
- `TableService.luau:585`, `TutorialService.luau:905`: LeaveTable has no rate limit. It's idempotent and only pushes
  back the caller's own rejoin time, so a flood costs a loop over the games per call. Lead: fine as is.
- `Match.luau:1222-1251`: each game connects its own RequestShot, AimUpdate, UseItem and ability handlers, so one
  message runs once per game on the server (12 tables plus tutorial rooms), each rejected at `player ~= match.shooter`.
  Bounded; a single dispatcher by player would be cheaper. Lead, after launch.
- `PhysicsTest.luau:103, 129, 150`: TestRack, TestTune and TestPrint have no cooldown. TestTune on a pocket slider
  rebuilds Table1 on each message while the table is free. Tester only, and off with `Debug.PhysicsTestLive`.
- Server-to-client remotes (TurnStarted, Banner, ProgressState and the rest) have no server handler. Roblox queues a
  client's message to a remote with no listener up to its own limit and then drops it with a warning: bounded by the
  engine, nothing to do.

Also verified (the lead's check, 2027-01-01): a shot fired 0.1 s before the last player's Leave still finishes after
the table resets. No turn starts and the rack stays intact, as `Match.destroy` documents. Only the log's wording is
off: it still says "Coach keeps the turn". A log nit, nothing more.

## Acceptance fixtures (P20, 2027-01-01)

Studio-only tools for the acceptance session: they put a test record in the state a step needs, so a screen can be checked and screenshotted without hours of play. **This is fixture-based verification, not real play.** A screen checked through a fixture shows that it draws a given state correctly; it doesn't show that real games reach that state. The real path still needs its own check (ACCEPTANCE.md).

- **Where:** `src/Server/Fixtures.luau`, started by Server/Cosmetics as it starts. It makes `ServerStorage.AcceptanceFixture`, a BindableFunction, only when both guards hold: `RunService:IsStudio()` and the in-memory TestStore in use (`PlayerData.testStore()`, itself Studio-only behind `Config.Debug.TestStore`). It checks both again on every call. No Remote leads to it, and a BindableFunction in ServerStorage can only be called by server code, such as the Studio MCP's server `execute_luau`.
- **Calling it:** `game.ServerStorage.AcceptanceFixture:Invoke(action, userId, value)`. It returns a short status string, and every call is printed with `[AcceptanceFixture]`.
- **Actions:**

  | Action | What it sets up |
  |---|---|
  | `coins` n | n more Coins, paid through the ledger (kind "fixture") |
  | `xpToNextLevel` margin | XP set `margin` short of the next level (default 1), so the next real game levels up |
  | `achievementNear` id | That achievement's counter one short of its goal. For a level achievement, the XP is one short of that level |
  | `grantBox` boxId | One box, given like an earned one |
  | `nextBoxRarity` rarity | The player's next box opening lands on an item of that rarity, once, and is logged. The box must hold one of that rarity, or the opening uses the real odds. It's kept until a box of that kind is actually opened. Odds and prices don't change: Server/Cosmetics' opening takes its random number from `setStudioPick`, which only accepts a hook behind both guards, and it checks Studio again as it opens |
  | `grantCosmetic` id | Owned and marked new, as a buy at price 0 |
  | `grantAbility` id | Owned, as a direct unlock whose price the fixture pays first. Only live shop abilities |
  | `resetTutorial` | The first-join tutorial and the ability course as not done. The 50 Coins stay paid once, because the ledger has them |
- **After each call:** the record is saved, and both screens get their states, as after a real change.
- **Proof it's unreachable outside Studio:** `tests/fixtures.spec.luau` checks that:
  - outside Studio, or in Studio without the test store, there's no BindableFunction, every call is refused and the box hook can't be set;
  - Fixtures uses no Remote, and only Server/Cosmetics names it;
  - every entry point starts with the guard;
  - the hook is assigned in one guarded place;
  - each action goes through the ledger, and a forced opening lands on the rarity asked for, once, in every box.

## One collection count, a refused payment, and the box goal with FirstBoxAt (P19, 2026-12-31)

- `Cosmetics.collection(kind, owned)` gives (owned, of how many) for one kind, counting only live cosmetics (one that isn't live can't be got, so a goal on it could never finish) and defaults as owned. The goals use it. The box opening's card and the Profile counted every cosmetic, including any that aren't live; they agree today because all 47 are live, and are moving to the same count.
- A game whose Coins the ledger refuses (its `game:<id>` payment is already in the record) now gives nothing more: no stats, XP, achievements, mastery or box, and the end screen is told 0 Coins and 0 XP with no rewards list. Before, it showed the reward's Coins and added the rest again. The settled-once table already stops this on one server; this is the record's own guard (tests/economy.spec).
- The box goal reads the server's own schedule (`Boxes.earned`, what Server/Cosmetics gives a box by), so it stays right with the FirstBoxAt proposal on: at FirstBoxAt 2 and GamesPerBox 5 it reads 0/2, then 0/3 toward the box at 5, then every 5 (tests/goals.spec, every count up to 15). One difference stays by design: when the next box has nothing left to give, the goal hides, though the server still gives the box, which opens for its Coins refund.

## "Next up" goals, P17 (2026-12-31)

`Shared/Progress/Goals` works out a player's nearest goals from what their record really counts, and the client keeps
them current (`Progress.goals()`, `Progress.onGoals`, the API at the top of Goals.luau) for the lobby's and the end
screen's "Next up" card. One goal per kind, each `current` of `target`: the next level (XP), the next free box (real paid
games; the progress state now carries `stats.paidGames`), the unearned achievement closest to done, the owned ability
closest to its next mastery tier, the cosmetic kind with the fewest missing, and the cheapest unowned direct buy against
the Coins held. A kind with nothing left is left out, so a record that owns everything shows none. Nothing in it is an
estimate or a time: no "in N minutes", no streaks, no "come back tomorrow". The goals update only once a reveal's hold
ends, so they never spoil a box or a roll. No saved field changed.

Rewards' reasons gain `"welcome"` when the (off) `NewPlayerBonus` applies, so the end screen can say where the extra
Coins came from once Daniel turns it on (tests/balance.spec).

## Security and persistence, P16 (2026-12-31)

A read of every handler a client can reach (Remotes.luau's client-to-server remotes), with the malformed cases run
through the real handlers in tests/serverremotes.spec (NaN, ±inf, a 100,000-character string, a 5,000-entry list, a
keyed table, booleans, negatives, empty tables, on every Production remote: nothing changes, nothing errors).

| Remote | Handler | Checks |
|---|---|---|
| EquipLoadout, UnlockAbility, RollAbility | Server/Progression | `RequestCooldown`; loadout a plain list of owned, live, distinct ids within `Slots`; not while at a table; prices and rolls on the server; PolicyService for rolls; loadout saved with the autosave |
| EquipCosmetic, BuyCosmetic, BuyBox, OpenBox | Server/Cosmetics | `RequestCooldown`; string ids looked up in the catalogue; request id 8-64 plain characters, per player, kept in the ledger; daily offers checked against today; the open decided and saved before the reveal |
| SeenCosmetics | Server/Cosmetics | only the first 64 entries read; nothing saved at once |
| PlayEmote | Server/Cosmetics | `EmoteCooldown`; only the emote the server put on the player |
| SaveSettings | Server/PlayerData | `Data.SaveCooldown`; every field cleaned (NaN and inf fall back to defaults) |
| TestCoins, DevCosmetics | Progression, Cosmetics | a tester only, on a record that can't reach real saves; DevCosmetics Studio only |
| RequestShot, AimUpdate, UseItem, ActivateAbility, PlaceAbility, CancelAbility, GiveItem | Server/Match (lead) | the shooter only, their clock running, per-action cooldowns, finite numbers in range, Give and development abilities testers only; no new finding |
| ClientReady, Rematch, PlayRequest, LeaveTable, Tutorial, TestRack, TestTune, TestPrint, TestShoot | TableService, TutorialService, PhysicsTest (lead) | ready and play cooldowns, one rematch answer a game, string lengths, tutorial event cooldown and once-only pay, test tools behind `canTest`; no new finding |

**Fixed:** every purchase started its own save, each retrying `Data.Tries` times, so ten buys during a DataStore
outage made 30 calls for one key (spec: "purchases while the store is failing..."), spending the server's budget that
everyone's saves share. Now one immediate save runs at a time per player; a purchase made while one is under way is
written right after it (spec: "a purchase during a save in flight..."), and after a failed one by the next autosave or
the release save. A purchase still saves at once when nothing else is saving.

**Persistence, re-checked:**
- **A failed save** leaves the record marked changed; the next autosave or the release writes it (savestore.spec: three
  failed autosaves, a failed final save). Coins and items are never written half: each change is one ledger step.
- **The session lock** is claimed on load, renewed by every save (autosave writes every record), released on leave;
  a fresh lock held elsewhere is waited for, then the player plays unsaved; an expired one is taken over. Proven on the
  test store only: the real-DataStore test is RELEASE_BLOCKERS C4.
- **A reconnect mid-box:** the box is used up and the item owned in one step, saved before the reveal plays. Leaving
  mid-reveal releases with the item. A crash before that save loses both the box's use and the item together
  (savestore.spec), never one without the other.
- **Shutdown:** BindToClose releases every record at once and waits for every save under way (3 tries 2 s apart fit
  Roblox's 30 s). A record still loading is let go instead of kept.
- **Duplicate request ids:** caught for as long as the ledger keeps them (the last `Progress.Ledger`, 40). An older id
  repeated is a new request: it can only buy what the player pays for again, or open a box they hold.
- **P15's settled-once table** is per server, and that's enough: a game id is a fresh GUID made by the server running
  the game, so only that server can report it, and a restart ends its games. Coins are also kept once by the ledger in
  the saved record, across servers.

## Playing with friends, and the repeat rule across servers (2026-12-25)

**The problem.** The repeat rule (3 games with any opponent in common within 30 min, then 25%) treated friends playing each other as farming. Simulated: one friend 270 Coins an hour and four friends rotating in 2v2 218, against 492 for players meeting strangers. Meanwhile a friend leaving each game early, just past `MinGameSeconds`, still paid the winner in full.

**What's built** (`Shared/Progress/Rewards`, `Config.Progress.Coins`, all placeholders):
- **Real games aren't cut.** A repeat that was a real game (`Rewards.quality`: everyone stayed, at least `QualitySeconds` 150 s, and both sides took at least `QualityShots` 6 shots) pays `RepeatQualityShare` (1, so in full) and XP the same. A short or one-sided repeat still pays `RepeatShare` (25%). The end screen says which: "(a bit less: same players again)" or "(less: same players, short games)".
- **Early forfeits:** the leaver gets nothing; the player who stayed gets a capped share ("Early forfeits, revised" below).
- **Only real-length games count toward the repeat rule.** A game under `MinGameSeconds` pays nothing and isn't remembered.

**Compared** (`lune run tools/EconomySim presets`, Coins an hour over the first 10 h):

| | casual | one friend | 4 friends 2v2 | strangers, hopping | quick forfeits | alt, real games, hopping |
|---|---|---|---|---|---|---|
| old rule | 362 | 270 | 218 | 492 | 523 | 385 |
| 6 in 30 min, then 50% | 362 | 492 | 368 | 492 | 694 | 385 |
| quality rule, real repeats 75% | 362 | 415 | 317 | 492 | 0 | 385 |
| **today: real repeats in full, early forfeits a capped half** | 362 | **492** | **368** | 492 | **36** | 385 |

**Recommended (built as the default):** today's row. Friends earn exactly what anyone else does, quick forfeits earn nothing, and the only abuse left (an alt account playing full real games) costs the farmer real time at the normal rate, under the daily cap (600). The "friendlier count" alternative fixes friends too, but pays quick forfeits even more (694).

**What no rule can tell apart:** a second account playing real, full-length games looks exactly like a friend. It earns the normal rate, under the daily cap, so it can't earn faster than playing yourself. The answer for that is review (accounts whose every game is against one account), never automatic punishment.

**XP for very short games** (found in the simulation): an alt playing short real games reached level 37 in 10 h against 23 for a regular player. Fixed by scaling XP by each game's length, not a daily cap ("XP and how often you play" below).

### Early forfeits, revised (2026-12-25, later the same day)

Paying nobody when someone left within 150 s punished the wrong person: an opponent could leave on purpose to deny the other player everything. Now (`Rewards.forGame`, all in `Config.Progress.Coins`):

- **The leaver** gets nothing, as before ("left").
- **A player who stayed and played** (at least `MinShots`) gets `AbandonShare` (half) of a finished game's Coins and XP, never the win bonus, at most `AbandonDaily` (3) times a UTC day, and against the same leaver again and again the repeat rule's 25% on top ("abandoned"; the end screen says "part: the other side left early").
- Under `MinGameSeconds` (60 s) nobody is paid either way: too little was played.
- **Natural endings aren't forfeits:** a game decided on the 8 with everyone there counts as a real game for the repeat rule however few shots the loser took, so a quick legal win isn't treated like farming (`Rewards.quality`; `QualitySeconds` 90).

| Coins an hour, first 10 h | innocent player, opponent leaves at 2 min one game in 4 | arranged quick forfeits |
|---|---|---|
| paid in full (before 2026-12-25) | 468 | 523 |
| paid to nobody (this morning) | 371 | 0 |
| **half, 3 a day (now)** | **405** | **36** |

**Where the 3-a-day count lives (and what it protects):** with `PersistRepeats` off (live servers today) the count, like the repeat list and today's XP, is kept by the server, by user id, for that server's life: leaving and rejoining the same server keeps it, but a new server starts at 0, so a player hopping servers could collect the half share more than 3 times a day (Coins still stop at the 600 daily cap, which is saved). That is session-only protection, not a daily limit. With the flag on it's `daily.abandoned` in the record and follows the player everywhere. Only the in-memory test store has run with it on.

**`PersistForfeits` (built 2026-12-26, off, waiting on Daniel):** saves only `daily.abandoned`, the count, without the repeat list or today's XP, so the 3-a-day limit follows the player across servers. The field is already optional in SaveData v4 and old servers keep it, so nothing else in the record changes (tests/savestore.spec: it hops servers, a server with the flag off keeps it, the next UTC day starts at 0). Measured (`lune run tools/EconomySim presets "today" "forfeit"`, 60 runs): arranged quick forfeits while hopping servers every 3 games earn **450 Coins an hour** (level 39 at 50 h) with the flag off, against **36** for the same forfeits in one server; with `PersistForfeits` on, the hopper also earns **36**. An honest player whose opponents leave early 1 game in 4 is identical either way (405 Coins an hour). **Recommendation: turn it on**, independent of `PersistRepeats`; it is one small counter and closes the only big farm the simulation still finds.

### XP and how often you play (2026-12-25)

Compared in `lune run tools/EconomySim presets XP` (level at 10 h / 50 h):

| | regular | skilled, quick legal wins | alt account, short real games |
|---|---|---|---|
| per game, no scaling | 22.8 / 54.1 | 31.8 / 74.3 | 37 / 86 |
| hard cap 1,500 a day | 22.8 / 54.1 | 26 / 61 | 22 / 53 |
| half past 1,000 a day | 21.9 / 51.9 | | |
| only Complete scaled by length | 22.8 / 54.1 | 29.9 / 69.9 | 34 / 79 |
| **whole game scaled by length (now)** | **22.8 / 54.1** | **27.2 / 64.0** | **29 / 68** |

A hard cap punishes a strong, dedicated player as much as an alt (it can't tell them apart), and a soft cap trims ordinary regulars. Scaling each game's XP by its length (`Xp.FullSeconds` 240, never under `FullFloor` 0.5, `ScaleAll`) touches nobody playing normal-length games and makes XP an hour about the same however quick the games are, which is what "rewards for participation" means; an alt still earns no faster than a player who wins as often. `DailyCap` and `SoftCap` stay built and off. Coins keep their daily cap of 600.

### Across servers (behind `Config.Progress.Coins.PersistRepeats`, off)

Today the repeat list is kept in one server's memory, so moving server resets it. With `PersistRepeats` on, `Server/Progression` reads and writes it in the player's saved record instead.

- **Schema (optional fields, no version bump; changed 2026-12-25):** `recent: { { opponents: { number }, at: number } }?`, the newest last, plus `daily.xp` and `daily.abandoned` (for XP limits and the early-forfeit cap). They are written only while the flag is on (or in Studio's test store), so a record a live server saves with the flag off is byte-for-byte what it was before; with it off, the server keeps them per server. `SaveData.VERSION` stays 4: saving these needs Daniel's OK under CLAUDE.md, and a record that never has them needs no migration. Each entry is one paid real-length game: the opponents' user ids (at most 3, so 2v2's opponents plus a teammate) and its time.
- **Bounds:** at most `RecentKept` (30) entries, trimmed on every write (`Rewards.repeats(..., keep)`) and on load. Older than `RepeatWindowSeconds` (30 min) they stop counting. About 30 × 60 bytes, so under 2 KB of the 4 MB record.
- **Migration:** `SaveData.migrate` adds an empty list to version 4 records and cleans damaged ones (drops malformed entries, keeps 3 opponents, cuts to 30). Coins, XP, achievements and everything else are untouched (tests/progress.spec "the recent list").
- **Rollback:** a server running older code keeps fields it doesn't know (migrate copies the record), so a record with these fields survives a rollback and its list is still there if the flag comes back. Turning the flag off simply goes back to the per-server list. Nothing else reads `recent`.
- **Failure:** without a loaded record (a failed load) the rule falls back to the per-server list, so a player is never paid more than once for a game, and never refused for a store error.
- **Testing:** in Studio it runs only against the in-memory test store (`Config.Debug.PersistRepeatsInStudio` with `Config.Debug.TestStore`), never real records. Simulated hopping: the "alt account, hopping" profile reaches the repeat rate on 92% of its games with the flag on, 0% without; friends are unchanged either way, since their real games pay in full.
- **Waiting on Daniel:** turning `PersistRepeats` on for real servers (it changes what's saved).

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
  left, not idle), into `stats.realGames`, `realWins` (only a win that earned the win bonus, P15) and `pots` (at most
  15 a game). The older `games` and `wins`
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
| The P15 balance proposals ("Economy pass P15" above) | **Turn on `FewShotsPay`, `TeamPots` and `Boxes.FirstBoxAt` 2**; `NewPlayerGames`/`NewPlayerBonus` 10/10 too once the end screen can say "welcome"; `LossBonus` optional | All off |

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
