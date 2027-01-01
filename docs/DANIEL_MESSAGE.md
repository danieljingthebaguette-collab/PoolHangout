# Message for Daniel (2027-01-01, build 85a37c5)

Hey Daniel, here's where Pool! is, in one page.

**Where it is.** Everything we planned is built and checked on Shubhan's PC: 1v1 and 2v2, spin, 5 abilities, the
tutorial, Coins, the shop, boxes, 47 cosmetics, the Profile, and a phone layout. The automatic checks pass, and the
release check passes with the test tools switched off. What's left is your decisions, real players and a real phone.
Nothing is published and the game is still Private.

**What we need from you.** Open `docs/DANIEL_APPROVAL.md` (a few minutes) and reply like "A1 yes, A2 yes, … B yes".
My recommendation for every question is written beside it. The big ones:
- **Abilities (A11).** Players get the 5 from the game spec: Power Shot, Freeze and Oil Slick to start, Blast Ball
  and Pocket Block for Coins. The storyboard's 9 (Barriers, Spring Pad, Vortex, Freeze Space, Ratio, 200% Shot,
  Bomb Ball, Parry, Infinite Spin) are built, but only as test versions only you can try. Their numbers are
  guesses, and three have no effect of their own on screen yet. **Recommended:** launch with the 5, then add the 9
  one at a time in the weekly updates.
- **Your unsaved Cue, Intro and ShotController edits (A3):** keep or drop? They're only on Shubhan's PC.
- **The look (A10):** the rooftop, the premium materials, and the new screens, as first looks.
- **Coins and prices (A7):** today's numbers, tuned later from playtests.
- **The tutorial for everyone (A6)**, and the plain rooftop instead of Christmas (A8).
- **"B yes"** accepts all the small recommended defaults at once.

**Music and sounds (yours).** The game has stand-in sounds and no music. Pick the music and the ball, rail, pocket and
ability sounds, only ones we have the rights to. Claude wires them in. Also confirm the 22 images and sounds the game
already uses are fine (A5).

**Fixing the "old scripts came back" problem.** It has happened six times. Old copies of the scripts arrived in the
shared place when a second computer joined with Script Sync on. Until we fix it together:
1. Both of us keep Script Sync off in the shared place.
2. Only Shubhan's computer puts new scripts into the place. You only press Play.
3. In Play, the Output window's first `[Build]` line shows a build id. If yours matches Shubhan's, you have the latest
   version.
4. Once you say yes to A4, we switch to one-way sync (git to Studio) so an old copy can't come back.

The full steps are in `docs/SYNC_RECOVERY.md`. Nothing gets changed in the shared place until you're there.

**How we can play it together safely.** The safest way is a new, empty private test game that only we and invited
friends can open (A2; steps in `docs/BETA.md`). It has its own saves, so no real data is touched. You create it, since
you own the game. Shubhan puts the checked build in. Then we play.

**Tests only people can do.**
- A 2-player game, and later a 4-player one. We'll check: rematch, Coins paid once, someone leaving and their seat
  being taken, and the abilities on both screens. The list is in `docs/BETA.md`; Shubhan's PC doesn't have enough
  memory to run it alone.
- 10 minutes on a real phone held sideways, following the checklist in `docs/MOBILE.md`.

**Before the public launch.**
1. Your answers.
2. The friends beta on the test game.
3. The phone check.
4. Your music and sounds.
5. The store page, the age check and the questionnaire.
6. Switching the test tools off.
7. You press Publish.
