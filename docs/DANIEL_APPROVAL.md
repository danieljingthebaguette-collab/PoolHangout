# Daniel's approval page

A few minutes' reading. Answer in any message to Shubhan or Claude, like "A1 yes, A2 yes, … B yes". Nothing changes
until you answer, and Claude then makes all the changes together and checks them. The details behind each line are in
docs/DECISIONS.md (the number in brackets is its row there).

## A. The launch needs an answer to each of these

1. **Turn off the owner's test tools for launch** (row 3). Today, on a published server, you get the test panel, free
   items and Coach. Recommended: yes, as the very last step before publishing. Yes / No
2. **Test saving on a separate private test game first** (row 8). Saving has only been tested in Studio's pretend
   store, and launch saves real players' Coins. Recommended: yes. Claude sets it up once you make the empty test game.
   Yes / No
3. **Your unsaved Cue, Intro and ShotController edits: keep or drop?** (row 14). They're only on Shubhan's PC, so the
   launch build doesn't have them. Keep / Drop
4. **Switch the Studio sync to one-way, git to Studio** (row 13). Old copies of the scripts have overwritten the shared
   place six times. Recommended: yes, after you run "Check your build" on your PC. Yes / No
5. **Confirm every image and sound the game loads is free, licensed or ours** (row 44). Claude lists all 22.
   Yes, they're fine / I'll check
6. **The tutorial for every new player** (row 1). Today only testers get it, so after launch no new player would learn
   to aim, pull or use abilities. Recommended: yes, after you try it once. Yes / No
7. **Today's Coins, prices, rarities and box chances as the launch numbers** (row 4). About 7-10 hours to own
   everything. Recommended: yes, and tune later from playtests. Yes / Change them
8. **No Christmas look at launch** (row 2). The season never changes by itself, so a January launch would still show
   snow and a tree. Recommended: the plain rooftop. Plain / Christmas
9. **Music and sounds** (row 12). The game has stand-in sounds and no music. Pick clips you have the rights to and
   Claude wires them in. I'll pick them / Launch with the stand-ins
10. **The look** (rows 9, 10, 11): the rooftop over the city instead of the lodge; the polished "premium" materials;
    and everything built since (opening, HUD, signs, Profile, rewards, cosmetics, box opening, effects, coin flip,
    Play panel, phone layout, ball rings). Recommended: approve all three as first looks. Yes / Not yet

## B. Recommended defaults: one answer for all of them

Say "B yes" to accept all of these, or name the ones you don't want.
- **Money:** a player who stayed in a game someone quit early still gets half (3 a day). The quitting limits and the
  "same opponent again" rule also work across servers, once A2 passes. A loser who played a full game gets paid, and
  2v2 players count their team's balls. New players get a small bonus for their first 3 games and a free box after
  their 2nd. Games against Coach don't count as wins on the Profile. XP follows how long a game was, with no daily cap.
- **Play:** the cue tip hits where the spin dot is (after A3). Drawn balls stop gaining speed off cushions. E works
  right after a game without a step in. The 9 new abilities stay testers-only until you approve each. The Vortex
  bends every shot the same. Ratio's half-ball never counts for the rail rule. The cinematic camera stays at real speed.
- **Phones:** a pull can start on the aim line, so a shot from the rail reaches full power.
- **Data:** count where new players stop (join, tutorial, first and second game), so you can see it from launch day.
- **Fairness and comfort:** the "reduced flashing" setting is remembered between visits. The end screen's buttons always
  fit on screen. The shop says its chances are rounded.
- **Feel:** the menu animation timings as they are now, and one sound slider until the real sounds arrive.

B yes / B except: ____

## C. Optional: your taste, or after launch

Answer any you care about. The rest wait.
- A custom winter sky, and custom wood textures for the deck and rails (both are uploads).
- Rarity colours from the game's own palette: tan Common, mint Uncommon, blue Rare and amber Epic, with no purple (DECISIONS row 45, a four-line change in Theme).
- The opening's POOL! in the game's normal bold font instead of Luckiest Guy.
- The Style Box in a colour no rarity uses (today it looks Epic).
- A bigger moment when a box gives a Rare or Epic item, never teasing a miss.
- Painted table rails and a calmer, darker floor under each table, so the green cloth stands out.
- The Aurora Cue in two colours instead of a rainbow, so the rainbow keeps meaning "your ability bar is full".
- Spin strength measured against recordings of 8 Ball Duels (needs recordings).
