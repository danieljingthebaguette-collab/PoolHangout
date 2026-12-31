# Review of U17 and U18 against the server's truth (P18, 2026-12-31)

Read-only review by Production of the UI worker's shared motion (U17) and box opening (U18), against what the
server really gives (Server/Progression, Server/Cosmetics, Shared/Progress/Ledger). Files read: Client/Motion,
MotionMaths, Panel, Ui, EndScreen, ItemSlots, BoxReveal, BoxModel, RewardReveal, with Client/Progress,
CosmeticStore, AbilityReveal and CosmeticPreview where they meet them. Line numbers are at dev-shubhan 9b6bd5f.
Worst first. Only #2 touched Production's files, and it's fixed in this commit.

## Findings

### 1. High: a second reveal on the other screen leaves the first overlay stuck (UI's file, not fixed)
- **Where:** RewardReveal.luau:258-262 (`new` takes `current` without closing the reveal that held it) and
  :303-317 (`close` only hides its screen while `current == token`), with :319-321 (`finish` returns once
  `current ~= token`).
- **How it fails:** AbilityReveal and BoxReveal each have their own ScreenGui but share `current`.
  1. A player rolls an ability and opens a box within one round trip (the server's cooldowns are per module, 0.4 s
     each).
  2. The roll's reveal starts, then the box's replaces `current`.
  3. The ability overlay's steps stop (`live()` is false), but its screen stays Enabled with its scrim.
  4. Its Skip and scrim call `finish`, which returns at once, and `close` never disables the screen.
  5. The dark overlay with no card covers the game until the player rejoins. Its `onShown` (Progress.release) never
     runs either; the hold's 8 s timer is the only thing that ends it.
- **Fix:** keep the live reveal's close with its token, and close it before starting a new one:
  ```lua
  local current: { token: {}, close: () -> () }? = nil
  -- in new(), before ClearAllChildren:
  if current then current.close() end
  -- set current = { token = token, close = close } once close exists; close() checks current.token == token
  ```
  Also make `close` always disable and clear its own `screen` when that screen still holds this reveal's children
  (for example `stage.Parent == screen`), whatever `current` is.

### 2. Medium: one reveal's release ended another reveal's hold, spoiling its result (Production, fixed here)
- **Where:** Client/Progress.luau `hold`/`release` (one shared `holding` token) and CosmeticStore.luau `release`,
  which always called `Progress.release()`. RewardReveal calls `onShown` twice, at :335 (the card shows) and :313
  (it closes).
- **How it failed:**
  1. During an ability reveal, a box opening's card showed or closed.
  2. CosmeticStore.release called Progress.release(), which ended the ability's hold.
  3. The shop, the collection and the "Next up" goals applied the held ProgressState (the new ability, the Coins
     after the roll) before the ability's card showed.
  4. The reverse also happened: Progress's own timer ended the box's Coins hold.
- **Fix (this commit):**
  - New pure module Shared/Progress/Holds: one token per hold, and the state applies only once no hold is left.
  - `Progress.hold()` returns its token, and `Progress.release(token?)` ends only that hold. With no token it ends
    Progress's own roll or unlock hold, so AbilityReveal's `onShown = Progress.release` is unchanged.
  - CosmeticStore keeps its opening's Progress token and releases only that one, once. A second `onShown` call ends
    nothing.
  - A new roll or opening ends the previous one's own hold.
  - Spec: tests/progress.spec.luau "reveal holds".

### 3. Low: the end screen can reuse the last game's payment (UI's file, not fixed)
- **Where:** EndScreen.luau:276 (`paid`), :684-689 (show() reuses it within `Theme.Menu.EndCoinsFresh`, 5 s),
  :750-755.
- **How it fails:** `paid` is never cleared and isn't tied to a game.
  1. A GameOver arrives within 5 s of the previous game's CoinsEarned, either a second table's game or a payment that
     landed after its own card closed.
  2. The new card shows the old Coins and XP and replays the old LEVEL UP!, achievements and boxes.
  3. The real payment, if one follows, overwrites them.
  - Today a new game can't end that quickly (countdown 3 s plus a 5 s flip), so this is hard to reach. It's still a
    way to show a reward this game didn't give.
- **Fix:** store the table with it (`paid.model`, from the GameOver that's showing or the last one), use it only
  when `paid.model == model`, and set `paid = nil` once used.

### 4. Low: a collection counts differently in the goals than on the reveal and the Profile (shared, not fixed)
- **Where:**
  - Shared/Progress/Goals.luau `collectionGoal` counts live cosmetics only.
  - BoxReveal.luau:42-58 and ProfilePanel.luau:425-431 count every cosmetic of the kind.
- **How it fails:** all 47 cosmetics are live today, so the counts agree. Once a cosmetic that isn't live is added,
  the reveal says "Cues 4/10" while "Next up" says "Cues 4/9".
- **Fix:** one shared count. I can add `Cosmetics.collection(kind, owned): (have, total)` (live only, since a goal
  must be reachable) for BoxReveal and the Profile to call. Say if you want it.

### 5. Info: the goals are worked out twice when an opening's hold ends (Production)
- **Where:** CosmeticStore.release applies the cosmetic state, which recomputes the goals, then releases Progress,
  which recomputes them again.
- **What happens:** both onGoals calls run in the same frame. The first has the new item with the Coins from before
  any refund. No frame draws it as long as the card redraws from every call, which it should.

### 6. Info: the end screen's Coins line trusts that the payment went through (Production, not changed)
- **Where:** Progression.luau:338-343 and :384 send `reward.coins` even if `Ledger.pay` refused.
- **Why it can't happen today:** the only refusal is a transaction already in the ledger, and the settled-once table
  at the top of `paid()` stops that first.
- **Defensive fix if wanted:** `local given = Ledger.pay(...)`, then send `if given then reward.coins else 0`. It isn't
  made here because no spec can reach it.

### 7. Info: a motion step that errors keeps running (UI's file, not fixed)
- **Where:** Motion.luau:63-76.
- **What happens:** `frame` calls `run.step(t)` with no pcall. A step that errors stays in `running` and errors
  every frame until its key is destroyed. No step today can error: they only set properties.
- **Fix if wanted:** `local ok = pcall(run.step, t); if not ok then drop(run) end`.

## Checked and fine
- **No count-up overshoots:** MotionMaths.out is clamped, MotionMaths.count lands exactly on `to` at t = 1, and the
  overshooting `back` curve only drives scales, never a number.
  - Coins, XP and the collection all count from 0 (or the state before) to the server's own value.
  - finishWithin (a click on the card) lands every count and bar on its final value.
- **Refused or repeated opens show no reveal:** a repeated request id is refused "Already done" (Ledger.openBox),
  and only `kind == "open"` starts one (BoxReveal.luau:427-431).
  - The rarity, item, duplicate and refund all come from the server's result.
- **The collection count is right in both message orders:** BoxReveal's `collection()` gives the right
  before/after whether the CosmeticState arrives before or after the result.
- **The goals agree with the reveal:**
  - The goals only change in Progress `apply` and CosmeticStore `apply`, both held until the card shows. With #2
    fixed, no other reveal ends that hold early.
  - The longest opening (Epic: about 3.5 s, plus up to 1.3 s of showcase) is well inside RevealHoldSeconds (8 s).
- **Closing or skipping at any point keeps the client in step:** `close` and `finish` both release the holds, so the
  inventory, shop and goals show the server's state. Closing mid-count leaves nothing behind: the card is destroyed
  and Motion drops runs on destroyed keys (Motion.luau:100).
- **LEVEL UP! shows at most once per payment:** it comes only from `summary.levelFrom` against the server's
  `xpTotal`, CoinsEarned is sent once per game (the settled-once table), and GameEvents emits `levelUp` once per
  CoinsEarned. Finding #3 is the only way to see it again.
- **No leaks across many opens:**
  - RewardReveal clears its screen on every new reveal and every close, destroying the ViewportFrame, WorldModel,
    box and item.
  - CosmeticPreview disconnects its RenderStepped on Destroying (CosmeticPreview.luau:512).
  - The reveal's `during` loops and the second burst stop on `live()`.
  - Motion's `running` table only holds live instances, with one Heartbeat while any run. It drops a run when its key
    is destroyed, and a key that's only unparented drops it when the run's seconds end.
  - Panel's springs are cleared on Destroying (Panel.luau:267-270), and the tooltip goes once its target leaves sight
    (Panel.luau:684).
  - The end screen disconnects its own connections on close (EndScreen.luau:77-85).
- **No stale ability bar between games:** ItemSlots and the Ui bar rise eased only on a rise, a drop (a game
  ending, nil points) lands at once, and the shares are clamped per segment.
