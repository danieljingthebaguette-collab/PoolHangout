# Private multiplayer beta

A plan, not yet run (P26, 2027-01-01). It covers what one person in Studio can't check: real players on real
computers and phones, in the same server. Run it on the **private test experience** below, never on the shared place,
and never public. Each check has its steps and what counts as a pass. Each tester opens the Developer Console (F9,
Client tab) and reads out the "[Build] Client build …" line. Stop if two testers read different ids. The id label
bottom left shows only to testers, so with the production flags it's hidden.

## Who and what

- 4 testers at most: 2 on PC and 2 on phones if possible, all friends of the experience's owner.
- The experience is Private, with the testers added as collaborators or friends invited into a private server. It is
  never set to Public, and the shared place (the real game) is never opened during the beta.
- One person is the recorder. They note the time of every failure, each tester's Coins and level before and after,
  and take a screenshot of every end screen.
- Before starting, each tester opens the Profile and reads out their Coins, level, games and wins.

## The checks

| # | Check | Steps | Pass |
|---|---|---|---|
| 1 | 2-player 1v1 | Testers A and B press Quick Play 1v1. Play one full game to the 8 | Both walk to their seats; both screens show the same coin flip face; every ball rests in the same place on both screens after every shot (compare screenshots after 3 shots); the winner's end screen names the right reason |
| 2 | Rematch | At the end of check 1, both press Rematch | A fresh coin flip, the same seats, a full re-rack; both screens say who asked first |
| 3 | 4-player 2v2 | A, B, C and D press Quick Play 2v2. Play a full game | Turns go A1 → B1 → A2 → B2, with the card glowing for the right side on all four screens; teammates share a group; the end screen lists all four |
| 4 | Concurrent tables | A and B play 1v1 at one table while C and D play 1v1 at another, at the same time | Neither game affects the other: no ball moves, banner or turn from the other table on any screen; both games finish and both pay |
| 5 | Disconnect mid-shot | In a 1v1, the shooter closes Roblox while the balls roll | The shot finishes for the other player; the seat shows "Take seat" for 15 s, then the other player wins and is paid; the leaver is paid nothing |
| 6 | Seat takeover | In a 2v2, one player leaves the server mid-game; a fifth player (or the one who left, rejoining) presses E on "Take seat" | The taker gets the team, group, turn, abilities and bar; play goes on from that seat's next turn; if nobody takes it in 15 s, the teammate plays on alone |
| 7 | Leave forfeit | In a 1v1, one player presses Leave, then Yes, before 90 s | The other wins at once with "… left"; the stayer gets the half share (at most 3 a day) and the end screen matches what the Profile shows |
| 8 | Ability sync | In a 1v1, each player uses every ability they earn, including a placed one (Freeze, Oil Slick, Pocket Block) | Every screen shows the ability's card, the same target and the same effect; balls end in the same place on both screens after each ability shot |
| 9 | Ball-in-hand sync | Foul on purpose (scratch). The other player places the cue ball and shoots | The cue ball appears in the same spot on both screens before the shot, and the shot plays from there |
| 10 | Reward consistency | After every finished game, each player compares the end screen's Coins, XP and box with their Profile | Equal every time; a repeat game against the same opponent pays what PROGRESSION.md says; nobody is ever paid twice for one game |
| 11 | Mobile vs desktop | A phone tester plays a 1v1 against a PC tester: aim, pull, Lock, spin, an ability with a target, calling the 8 | Every control works by touch; neither player waits on the other's device; the phone holds about 30 fps (Shift+F5 shows it on PC; phones: the stats setting) |
| 12 | Persistence across sessions | Each tester notes Coins, owned items and equipped cue, leaves, waits 2 minutes, then rejoins (a new server if possible) | Everything is the same; settings (volume, camera, UI scale) are as they left them; anything bought just before leaving is still there |
| 13 | Shop under load | Two testers buy and open boxes at the same time, tapping Open twice quickly | Each box opens once; the Coins go down once per box; the item shown is the item owned |

Stop the beta at once if a game gets stuck (no turn for 60 s), a player loses Coins or items, or screens disagree on
where a ball is. Note the time, and send the note to Shubhan with the build id.

## Setting up the private test experience (needs Daniel's approval first)

This is a procedure for later. Nothing here has been done, and nothing may be done until Daniel approves it
(DECISIONS.md row 8). It makes a **separate** experience, so its saves can never touch a real player's record.

1. **A new experience, not the shared place.** In Roblox Studio: File → New, then File → Publish to Roblox As → Create
   new game. Call it "Pool! test". In the dialog, leave it **Private**. Never choose the existing Pool! game there.
2. **Its own saves.** DataStores belong to one experience, so the test experience's `PlayerData` store is empty and
   separate from the real game's. Don't copy any record into it. Studio playtests keep using the in-memory test store
   (`Config.Debug.TestStore` stays on).
3. **The build.** Build the place from the release-candidate commit only, after `bash tools/RC.sh` passes for it. Use
   the same clean-worktree steps as RELEASE.md, never the shared place's copy and never Script Sync from a tree with
   uncommitted files. Check the build id in the test experience matches the commit's BuildInfo.
4. **Access.** Game Settings → Permissions: Private. Add testers as collaborators with Play access only, or start a
   private server from the experience's page. Don't change the real game's permissions or settings.
5. **The owner's test tools.** They open for the test experience's owner while `Debug.PhysicsTestLive` is on. For the
   beta itself, use the production flag set (`bash tools/RCProd.sh`), so testers see exactly what players will.
6. **Afterwards.** Leave the experience Private. Delete its test records if Daniel wants (Creator Dashboard → Data
   Stores), and never publish it to the public.

What it proves that Studio can't: real DataStore saves and the session lock across servers (PROGRESSION.md "What a
save guarantees"), real network latency between players, phones on real hardware, and a player joining a server mid-game.
