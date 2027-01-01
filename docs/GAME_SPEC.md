# Game spec

How the game works. Written 2026-10-11 from my design chats with Claude. Updated 2026-10-16 for the intense, item-based direction, 2026-10-24 for the full 8-ball rules, and 2026-11-03 for players, parties, progression and money.

Markers: no marker = decided by me. *(default)* = Claude's proposal I haven't confirmed; build it this way unless I say otherwise. Every number is a starting value in `Config.luau`, tuned by feel.

## The game

An intense, item-based pool game: 8-ball, 1v1 or 2v2, at tables in a big, warm wooden arena. Each player's item bar fills as they take turns and as balls drop, theirs or the other side's, and gives a gadget each time it's full. They use them before a shot. Items bend the physics but never the rules. Between turns players walk around and talk on voice chat. How it looks is in `docs/STYLE.md`, in the spirit of Illegal Soccer's style only. The heart of it is still the shot: a top-down view, the cue following your mouse (or your finger on phones), an aim lock, and a slingshot pull for power. Mechanics come first. 8-ball only, 1v1 and 2v2 only for now, and a game lasts 3–5 minutes. Abilities are collected with Coins earned by playing (see Progression and money), and nothing is for sale. After launch, small updates every week.

## Audience and platform

- Players are 10–15, maybe a little older. Launch for 16+ first, and open it to all ages later (tentative).
- Chat: proximity voice chat, fading with distance so each table has its own conversation, and normal Roblox text chat. Roblox only offers voice chat to players 13 and over who pass its age check. Text chat also needs an age check, and only works between players in nearby age groups, so not every player can chat with every other.
- No alcohol anywhere: names, models, decals, menus. Showing alcohol makes a game Restricted (ID-verified 18+ only). The counter serves sodas, milkshakes and coffee.
- No guns or weapons: items are gadgets.
- PC and phones. Phones play in landscape, and every feature must work by touch.
- R6 avatars only: the game's avatar type is set to R6, so every character uses the same classic rig.

## The arena

- 24 players per server *(the limit is mine to set in Game Settings)* and 12 tables (Shubhan, 2026-12-22, with my agreement; was 6): 8 for 1v1 and 4 for 2v2 *(default split, `Config.Lodge.TwoVsTwo`)*, 32 seats, in 3 columns by 4 rows with the aisle down the middle. Both kinds are the same size. Even all 12 breaking in the same frame costs the server about 14 ms of physics without native code (`tools/BenchTables.luau`).
- One cozy lodge room, as `docs/STYLE.md` describes: timber beams, plank floors, plants, and lanterns throwing warm light over each table. Players arrive in the lobby: the room's spawn area *(default)*.
- **The rooftop** (Shubhan, 2026-12-12; waiting on Daniel's OK, and it replaces the lodge above once he approves): the tables on a luxurious rooftop pool lounge on top of a skyscraper about 460 studs tall, over a big 3D city at golden-hour sunset. A wooden deck with a stone court under the tables, glass railings with a brass handrail round the edge, an elevator lobby where players arrive (the spawn), lounges with sofas and fire tables, a sunset terrace and a bar serving sodas, milkshakes and coffee. Below, streets with moving cars, sidewalks, crosswalks and streetlights; birds, clouds and a distant plane. All of the city is scenery: nothing in it affects a game. Anyone who falls or climbs over the edge is put back at the spawn. The lodge is kept, so it can come back.
- **The Christmas season** (Shubhan, 2026-12-13; waiting on Daniel's OK of the look): the rooftop and the city can wear a winter-sunset Christmas look, chosen in `Config.Season.Theme` ("Christmas" or "Standard", never switched by the date): snow on roofs, ledges, the deck's furniture and the streets, falling snow round the camera, a big decorated fir by the spawn with presents, garlands and lights along the railings, lit trees and strings of lights in the city. It's scenery on each screen only and changes nothing in a game; no snow falls in the top-down view, and nothing seasonal goes over the court. Switching back to Standard removes all of it.
- **The premium look** (Shubhan, 2026-12-27; a development variant waiting on Daniel's OK): the rooftop and the tables can wear real materials, a golden-hour light and a shadowed light over each table (`Config.Environment.Look`, `docs/STYLE.md` "The premium environment"). Looks only, on each screen: no table, pocket, cushion, ball, seat or rule changes either way.
- **The opening** (Shubhan, 2026-12-13; waiting on Daniel's OK): once per join, a short loading screen while the city builds, then a 10-second camera flight down a city street, up beside the tower and out over the rooftop, ending low over the deck's east end looking west across the tables to the sunset (the tables about 70 to 130 px wide at 1080p), under a big "POOL!" title and a Play button (Enter works too). Skip, top right, leaves out the flight; with the Reduced motion camera setting there's no flight, only a slow drift. Until Play the player can't move, join a table or open any view, and every other screen is hidden; Play eases the camera down behind their character at the spawn. It never plays on a respawn or a rematch. When the tutorial is built, a new player's tutorial starts after Play.
- A counter serving sodas, milkshakes and coffee, and places to sit.
- Upbeat music and punchy sounds: I pick them.
- Tables in green felt and painted warm wood: dark green cushions, slim rails with white diamonds, and black pockets.
- The game is made entirely with AI, models included; there's no modeler. Claude builds every model from parts with scripts, and writes prompts for Studio's AI model and texture tools for the shapes parts can't do well, like plants, which I run. `docs/MODELS.md` is the guide.

## Table and balls

- Playing surface 16 × 8 studs, 2:1 like a real table. With its cushions and slim wooden rails the whole table is about 18.2 × 10.2 studs: black plates over the corner pockets, the side pockets set into the rails, cushions angled at the pocket mouths, and white diamonds on the rails. The playing surface is about an avatar's hip height.
- 16 balls: the cue ball, solids 1–7, the 8, stripes 9–15. Stylized balls with icons (details coming).
- Balls and pockets in 8 Ball Duels' proportions, measured from recordings: balls 0.44 studs across, and 6 pockets, tighter than real, the corners about 1.55 ball widths across and the sides about 1.6.
- A full-power shot leaves at about 25 studs/s and rolls about 11 table lengths if nothing stops it. Balls slow at a steady rate at every speed.
- A ball loses about 27% of its speed when it bounces off a rail, and comes off at the same angle it hit.
- No follow with no spin set: on a full straight hit the cue ball stops almost dead (it keeps about 3% of its speed), and on a cut it leaves along the tangent line, nudged only slightly forward, with no curve afterwards. The object ball takes about 97% of the speed along the line of centers. Spin (below) adds follow, draw and side spin on top.
- Feel: matched to 8 Ball Duels, measured frame by frame from a full match.

## Joining a table

- A "Join table" prompt floats above each table's centre: press E to join (phones: tap it). It shows how many have joined, like "1/2 joined". The first player takes side A, the next side B, and so on. A player who has joined sees "Waiting for players" there instead. The prompt only joins. To leave, press the Leave button at the top right, in either view: while waiting it takes you off the table, during the 3-second start it calls the start off, and during a game it asks first (see Leaving).
- A sign floats over each table with its mode ("1v1" or "2v2"), a figure per seat, filled as players join, the count ("1/2") and what it is doing ("OPEN", "PLAYING"), and the mode is painted on the floor at both ends of the table, with one figure a side for 1v1 and two for 2v2, 1v1 in mint and 2v2 in azure blue, so open tables and their kind show from across the arena (Shubhan, 2026-12-23; waiting on Daniel's OK of the look: docs/STYLE.md "Table signs"). The sign shows from 28 to 55 studs away, only where it fits on screen clear of a nearer sign, and hides for the table's players during their game, and in the top-down view.
- 1v1 tables have 2 seats, one on each long side. 2v2 tables have 4, two on each long side. Your side is your team.
- When every seat is taken, everyone at the table sees a 3-second countdown on the banner, "Starting in 3", "2", "1", and the prompt hides. Then each player is moved once to their seat's spot beside the table, facing it, their normal camera turns to look at the table from behind them, and the game starts. Players walk freely before, during and after a game.
- If a player leaves during those 3 seconds, with the Leave button or by leaving the server, the start is called off, everyone at the table sees "Start called off: Player1 left.", and the others stay joined.
- The prompt hides whenever nobody can join: during the 3-second start and while a game is on, end screen included. It comes back when the end screen closes without a rematch.
- A player joins one table at a time, and a player in a game can't join another table.
- No waiting line and no "winner stays on": whoever has joined when the last seat is taken plays.
- **Quick Play and the Play panel** (Shubhan, 2026-12-22, with the 12 tables; waiting on Daniel's OK of the look): the lobby's Play button (P) opens a panel with **Quick Play 1v1** and **Quick Play 2v2** and a list of every table: its number and mode, what it's doing ("Open", "1/2 waiting", "Starting", "Playing", "A seat is free"), the avatars of who's there, and a Join button that dims when nobody can join. Quick Play picks a table of that mode for you on the server: one where someone is already waiting, the fullest first, then an empty one, and only then a free seat in a game going on, nearest first (`Rules/QuickPlay`). Either way you join exactly as with the prompt, are walked to your seat's spot, and wait there; when nothing is free the panel says why. The E prompt still works the same.
- **Parties** (the first update after launch): when a party's leader joins a table, their partner joins too: as their teammate on a 2v2 table, or their opponent on a 1v1 table *(default)*. A player on their own can take an open seat on a 2v2 table and get a random partner.

## First join: the tutorial

- New players start with a short solo tutorial against Coach, the game's only bot, before they reach the lodge. It replaces the earlier plan of tips during a player's first match. **Built 2026-12-22 for testers only** (docs/TUTORIAL.md): the storyboard's 8 steps, a room floating over the city, and Coach passing or fouling on purpose between your turns instead of shooting; waiting on my OK.
- **Where:** a private room in the same server, out of sight of the lodge: one table and Coach, just for them. Nobody else can get in, and several new players can each have their own room at once. Staying in the same server means no extra loading screens, and a new player stays with the friend they joined.
- **The flow,** about 3 minutes *(default)*. Coach walks them through a short game one step at a time. Each step has a tip card, shows the control it teaches, and sets the table up for it:
  1. **Aiming:** the cue follows the mouse. Aim at an easy ball.
  2. **Power:** hold, drag back and let go, and sink it.
  3. **Ball in hand:** Coach scratches on purpose; they place the cue ball and shoot.
  4. **Groups:** their first legal pot gives them solids or stripes, shown on their card.
  5. **Calling the 8:** with only their last ball and the 8 left, they call a pocket and sink the 8 there.
  6. **Items:** Coach gives them an item to try *(default: Power Shot)*, and the bar under their ability squares fills.
  - Coach takes short, easy turns between steps, slow enough to watch. A miss just tries the step again.
- **The ability tutorial** (Shubhan, 2026-12-25; waiting on my OK): right after it, in the same room, Coach teaches abilities with charges lent for the lesson, never owned. A first join gets the short version, about a minute: a lent 200% Shot, picking it and one shot past 100%. The full 15 steps (selecting and backing out, placing a Spring Pad and shooting into it, a shot enhancer, a Parry, two abilities in one turn) are Training's "Advanced" (docs/TUTORIAL.md "Pacing"). The first pool course leaves spin out too, for Training's "Pool and spin"; a new player reads about 100 words in all. During the first tutorial the ability squares and the bar are off. Skip ends both, and neither course pays more than the first tutorial's 50 Coins.
- **Skip:** a Skip button top right, any time.
- **Training** (Shubhan, 2026-12-25): once the tutorial is done, the Play panel's Training band opens a course again, "Pool and spin" (the full pool course), "Abilities" (the short one) or "Advanced" (all 15 ability lessons), with Coach in a private room. A replay pays and records nothing, gives no XP or mastery, and the pool course doesn't go on to the ability course.
- **After:** at the end, or on Skip, they're put straight into the lodge, at its spawn, and their room goes away. Finishing or skipping is saved, so each player sees it once *(saving needs my OK when it's built)*. Returning players start in the lodge.
- Coach only ever plays in the tutorial, never in a normal match. In Studio, Coach is also my test opponent (`Config.Debug.Coach`).
- On phones, the tips name the touch controls (Mobile phase).

## Starting a game

- Balls are racked in a triangle at the foot spot: the 8 in the middle, a solid and a stripe in the back corners, the rest random *(default)*.
- **Red and Blue:** side A plays Red and side B Blue, for the whole game: in 1v1 one player each, in 2v2 both teammates. The colors only name the sides; groups (solids or stripes) still come from the first legal pot. While a game is on, everyone playing it has a flat ring on the floor round their feet in their side's color, on every screen, hidden while they stand on the table to shoot (Shubhan, 2026-12-10; waiting on Daniel's OK of the look).
- **The coin flip** picks the side that breaks (decided 2026-12-09, Shubhan): a fair 50/50 drawn by the server as every seat fills and the game starts, and every screen at the table shows it landing on the same face. A 3D coin, one face red and one blue with a brass rim, flips end over end between the two sides' cards ("RED" and "BLUE", with the players' names and "YOU" on your side), lands on the winner's face and says "RED BREAKS" or "BLUE BREAKS". About 5 seconds, with a slow spin and a teeter before it settles (`Config.Timers.CoinFlipSeconds`); with Reduced motion it reveals the winner without the spinning. It's its own screen over the HUD and never moves the camera. Nobody can shoot, aim or use an ability during it, and the first turn and its shot clock only start once it's over. A rematch is a new game, with a fresh flip; taking over a seat mid-game shows none.
- The winning side's first seat breaks: A1 for Red, B1 for Blue. Turns then go round the seats from the breaker as usual: A1 → B1 → A2 → B2, or B1 → A2 → B2 → A1 in 2v2.
- The cue ball starts in the middle of the head line and can't be moved: there's no ball in hand on the break, and the server rejects any other spot. The break's full power is 2.5× a normal shot's, about 62.5 studs/s, like 8 Ball Duels.

## Taking a shot

1. A "Turn" arrow appears over the shooter's head and their shot clock starts. The arrow is a small gold card reading "Turn" with the shooter's name under it, pointing down at the head; Roblox's own name tags are hidden for everyone joined to or playing at a table, and for Coach, so they never float over the felt; everyone sees it in the normal view, and the top-down view hides it, since the top bar's glow shows the turn there.
2. The shooter is already in the top-down view (step 10). F (phones: an on-screen button) switches between it and the normal view from anywhere. Where they stand doesn't matter.
3. The top-down view shows the whole table, fixed and horizontal on screen, turned for each viewer so the long side farthest from them is at the top: across from their seat, or if they have none, across from where they stand as the view opens. It stays that way while the view is on, so it never swirls as the shooter's character moves.
4. Ball in hand only comes after a foul, like a scratch, and lets the shooter place the cue ball anywhere on the table. The cue ball follows the mouse, stopping at the nearest spot it's allowed, with a faint white ring around it: never overlapping a ball or in a pocket's mouth. The hint reads "Place ball · Click". A click sets it down, then they aim and shoot as normal. Until they shoot, clicking on or near the cue ball (within 3 ball radii of its center) picks it up again. (Phones: the same by touch: drag the cue ball, tap a pocket.)
5. Aim, on PC: only the mouse aims. The cue always points from the cue ball toward the cursor, even when the cue ball moves under a still mouse, like after a shot. No keys aim. On phones, dragging on the table turns the aim around the cue ball.
6. Aim lock (optional): Space locks the aim, and Space again unlocks it and goes back to aiming. On phones, a thumb-sized Lock button in the right column, under the ability squares, does the same. Space never shoots. Locking first lets you move the mouse freely before you pull. The aim indicator (step 7) shows the state: see-through white while aiming, solid white whenever the aim is locked, including during a pull. Control hints on the bottom right, each a label and its key, read "Lock aim · Space" and "Shoot · Hold + drag back" while aiming, and "Unlock · Space" and "Shoot · Drag back" while locked (phones: "Pull anywhere · Tap Lock" and "Shoot · Drag back from ball", then "Unlock · Tap Lock" and "Shoot · Drag back"; "Pull anywhere" was "Lock aim to pull from anywhere" until 2027-01-01, shortened so every touch hint fits its label; the wording waits on Daniel's OK). Each new shot starts unlocked.
6a. Power, like a slingshot and like 8 Ball Duels: on PC, hold the mouse button anywhere, best in front of the cue ball near where you're aiming, and drag back along the aim line toward the cue ball and the stick. The cursor moves freely the whole time. If the aim isn't locked, pressing locks it where it is. On phones, while unlocked a touch on or near the cue ball or the cue starts a pull, and so does a touch on the aim line ahead of the cue ball whose first move runs straight back along it, so a shot off the near rail reaches full power without locking (Shubhan, 2026-12-31; waiting on Daniel's OK of the feel, `Config.Touch.LineReach` 0 turns it off); a touch anywhere else turns the aim; while locked, a pull can start anywhere, so tap Lock first to start the pull wherever there's room. Power is how far the pointer has moved from where you pressed, measured only along the line straight back toward the stick. Moving toward the ball lowers it, down to 0, and it stays at 0 however far you keep going; it only comes back once the pointer is behind where you pressed again. Sideways movement neither adds nor removes power. The first stretch back is a small cancel zone, about fingertip size on a phone, that isn't drawn. Power counts from its edge, with full power 6 studs past it: 6.6 studs of pull in all, about 41% of the table length (`FullPullDistance` in Config, with a slider on the test panel to tune it). Speed follows 8 Ball Duels' curve, measured from recordings: even the softest shot leaves at 21% of full speed, about 5 studs/s, enough to roll about half the table, and the rest of the speed rises with the square of the pull, so 50% on the meter gives about 41% of full speed and 76% about 67% (`SoftestShot` and `PowerCurve` in Config). The cue slides back as you pull, and the power meter on the left fills up, with the power as a % under it; the meter only shows power, you don't drag it. Let go to shoot.
6b. Cancelling: push back toward the ball into the cancel zone and the cue slides back to rest, the meter empties, the aim indicator turns see-through again and the hint says "Cancel · Let go"; let go there to cancel with no shot. Right-clicking, opening the Roblox menu (Esc) or a release the game misses also cancels. These put you back where you were before the pull: still locked if you'd pressed Space first, aiming again if not. Space or the Lock button mid-pull cancels and unlocks, and leaving the view cancels and resets.
7. Aim indicator, always on, like 8 Ball Duels: a white line from the cue ball to the center of a white circle where the cue ball will be when it first touches a ball, with a small dot at that center. From the dot, a short white line shows where the cue ball goes after the hit; from the hit ball's center, a yellow line shows where that ball goes. Both follow the physics' own hit rule, so the white line includes the cue ball's slight drift forward of the tangent line. Each line's length follows the share of the speed its ball gets: a full hit draws a long yellow line and a short white one, a thin cut the opposite, and neither gets shorter than a minimum. If the cue ball would hit a rail or drop in a pocket first, the line and circle stop there, with no bounce lines. Every line, the circle and the dot have a thin dark outline, so they stay readable over white and yellow balls. **Wrong-ball warning** (Shubhan, 2026-12-10; waiting on Daniel's OK): on the shooter's own screen, when the ball the cue ball would first hit isn't a legal first ball (the 8 on an open table, the other side's group, anything but the 8 once you're on it; any ball on the break), the line, circle and dot ease to side red, the line a little heavier, and a small "Wrong ball" tag shows beside the circle, clear of the cue ball and the cue. It reads the same first contact the indicator draws, with the same rule the server fouls by, so a rail, a lid or nothing hit first leaves it cream. It only warns: the shot still goes, and it says nothing about the shot's other fouls. Watchers never see it. It uses the physics' own geometry, so it's exact. Anyone in the top-down view, not just the shooter, sees the shooter's cue and aim indicator move live: the aim line, the circle, both direction lines, the called-pocket ring, and the cue sliding back during a pull. The updates are display-only and smoothed, so a slow connection never affects the shot. The power meter stays the shooter's alone. It hides while balls roll. `Config.Aim.ShowAimLine` switches the line, circle and dot, `Config.Aim.ShowCueLine` the white line after the hit and `Config.Aim.ShowTargetLine` the yellow line; there's no player setting.
8. When shooting at the 8, the shooter calls a pocket. A gold ring marks the pocket the 8's yellow line points at, and follows the aim. Clicking near another pocket calls that one instead for the rest of the shot. A press that pulls back still starts a pull, so a pull can start over a pocket. At the start of the turn the ring is on the pocket nearest the 8, and it stays on the last one while the aim isn't on the 8. On the 8 the hint "Lock aim · Space" becomes "Call pocket · Click a pocket". Everyone in the top-down view sees the ring move live, like the aim indicator (step 7). (Phones: the same by touch: drag the cue ball, tap a pocket.)
9. When they let go, the cue strikes forward and the shot fires the moment it touches the cue ball; the cue carries on a little and fades out. Everyone sees the balls roll.
10. The camera eases between views; it never cuts. Your turn starting eases you into the top-down view, even if you'd pressed F to leave it. When your turn ends (the balls stop and the turn passes), you stay in the top-down view and it eases a little farther from the table, so you can tell at a glance it isn't your turn; a turn you keep leaves the view as it is. Your turn starting eases it back in close. F eases between the top-down view and your normal view any time, and F's top-down view also sits farther out while it isn't your turn. Only the shooter controls the cue; everyone else in the top-down view sees it move live. Players only waiting or watching aren't moved. When the game ends, the camera eases back to your normal view.

- **Items:** before each shot, the shooter can use one item (see Items).
- **Top-down only:** you can only aim and shoot from the top-down view. The cue and the power meter only show there, and leaving the view in the middle of a pull cancels it with no shot.
- **Shot clock:** 45 seconds per shot (I said 30–60). It covers placing and aiming and stops when the shot fires; while the balls roll its box stays with the seconds hidden. The next shot gets a fresh 45. Running out is a foul, so the next shooter gets ball in hand, and everyone at the table sees "Time's up. Player2 has ball in hand." On the break there's no ball in hand: the next player breaks instead. 2 timeouts in a row remove the player, the same as leaving (`Config.Shot.TimeoutsToRemove`): "Time's up 2 times in a row: Player2 is out of the game. Player1 has ball in hand." A player's run of timeouts ends when they take a shot. The clock is a dark box filling the middle of the top bar between the two cards, with tan corner brackets, that shows the seconds left in tan, turning side red with bigger numbers for the last 10, with a side-red border pulsing round it once a second for the last 5. Along its foot, under a thin tan line, whose turn it is: "Your turn", "Opponent's turn", "Teammate's turn" in 2v2, or "Player1's turn" for anyone watching.
- **Between turns:** players can press F to leave the top-down view and walk around, sit or grab a drink. In the normal view, at or near a table with a game on while it isn't your turn, a hint bottom right reminds you: "Watch from above · F".
- **Callouts:** players in the game see "You're Solids" or "You're Stripes" on the banner when their side gets its group, and "Call your pocket for the 8" when their turn on the 8 starts. A callout waits for a foul or result message to finish rather than hiding it.
- **Nice shot:** when the shooter sinks one of their own balls off a rail, or one that crossed at least half the table's length to its pocket (`Config.Shot.NiceShotLength`), on a shot that isn't the break or a foul, everyone at the table sees "Nice shot!" rise from that pocket and fade, as the balls stop.
- **Spin** (core gameplay, decided 2026-12-03): every player can choose where the cue strikes the cue ball, on every shot. It's part of the shot, not an item: no points, purchases or unlocks. See Spin below.

## Spin

Decided 2026-12-03 (Shubhan and Daniel): spin is core gameplay for launch, equal for everyone and separate from items. The physics is "Approach A" (PoolHangout-Validation/spin/SPIN-ARCHITECTURE-v2.md): a shot with no spin set plays exactly as it does today, and spin adds real cloth friction on top.

- **The control:** a small white cue ball above the power meter. Clicking it (phones: tapping it) opens a larger cue ball with a dot you drag to where the cue will strike: above centre for topspin (follow), below for backspin (draw), left or right for side spin, or any mix. The small icon shows the chosen dot, and Reset puts it back in the centre. While the larger ball is open it takes the mouse: the aim and a cue ball being placed wait until it closes, and clicking off it closes it. Choosing spin never fires a shot.
- **Limits:** the dot stays within 0.5 ball radius of the centre (`Config.Spin.MaxOffset`, provisional). The server checks it.
- **Resets** to the centre once a shot is accepted.
- **What it does:**
  - **Topspin** makes the cue ball roll on through after a full hit.
  - **Backspin** pulls it back. Backspin fades as the ball slides, so draw is weaker on long shots.
  - **Side spin** changes the angle the cue ball comes off a cushion.
  - **Strength:** all of this comes from the cloth's friction after the cue strikes, never from changing speeds at a hit, and it grows smoothly from nothing at the centre.
- **No spin set:** a full hit still stops the cue ball almost dead, as in Table and balls.
- **Not included:** jump shots, massé (curving on the cloth) and miscues.
- **Items:** no item reads or changes spin. Items only change what spin starts from (Power Shot's speed); frozen balls and pocket lids act like cushions for side spin. How items and spin interact beyond that waits for the ability design document.
- **The 3D cue** strikes at the chosen point.
- **The aim indicator** stays about the shot itself: the path to the first contact and the hit, exact with or without spin. It never previews where follow, draw or side spin take the cue ball afterwards, so players learn position play themselves (decided 2026-12-03).
- Friction and spin strength are provisional until calibrated against recordings.

## The screen

Laid out like 8 Ball Duels, in the look `docs/STYLE.md` describes: cream cards, dark boxes and bright accent buttons.

- **In the top-down view:**
  - a top bar with two cards: your side on the left and the other side on the right, with a gap in the middle for the shot clock. Anyone watching sees side A on the left. Each card shows the side's avatars and names (both teammates in 2v2), its group ("Solids", "Stripes" or "Open table") and small icons of that group's balls, greyed out once they're down, with the 8 added once all seven are. The side whose turn it is glows gold, and the shooter's avatar gets a gold ring. Every screen draws it from the server's turn message, so they all agree; the icons change when the next turn starts. With no game on, only your own card shows
  - the power meter on the left, with a % readout under it; on phones the Lock button is in the right column, under the ability squares
  - a tray on the right where sunk balls collect, the first one sunk at the bottom
  - soft shadows under the balls (the normal view has Roblox's own shadows)
  - the shot clock in the middle of the top bar, between the two cards
  - a Leave button top right while you're at a table, in both views (see Leaving)
  - a settings button bottom-left (the gear) that opens the settings page (see Settings). It shows only in the top-down view, so it never covers the phones' thumbstick.
  - a gold ring pulses once around each of your balls, growing and fading over 2 seconds, when your turn starts, while the balls keep their own colors, so you can see which are yours: your group's, or the 8 once your group is cleared. No rings show on an open table, where no ball is yours yet
  - **your balls,** a thin soft-green ring on the felt round each ball your side is trying to sink, for the whole game once your side has a group: your group's, then only the 8 once it's cleared, in both views and during the shot camera (Shubhan, 2026-12-10; waiting on Daniel's OK). Your screen only, so teammates see the same balls and the other side sees theirs; nothing on an open table, for the cue ball, for watchers, or once the game ends. A ring goes as its ball drops. A frozen ball's ring is icy blue and tints the ball too
  - inside each other player's card, under their avatar, their 2 item slots as small squares and their item bar under them, filling mint, with a "+4" rising from it each time it fills and a moving rainbow while it's full with both slots taken. Your own card shows neither: yours are at the bottom. While a player's Power Shot is on, a small flame shows on their avatar until their turn ends
  - your abilities at the bottom center whenever you're at a table, in either view, laid out like Illegal Soccer's item slots: 2 large squares side by side, about 100 px each on a 1080-pixel-high screen and scaling with it, each with its key (1 or 2) on a small tab on its bottom edge. Every square is a dark tile with a cream border; a held ability's icon, drawn in code, fills its square. Directly under the squares, your item bar, a little wider than both together, in 4 segments of 3 points each, filling mint, with its "+4" pops and a moving rainbow while it's full with both slots taken. The square waiting for a target is outlined in gold, the squares dim while you can't use one, and when a target isn't allowed a small dark badge just above the squares says why, like "Can't freeze the 8". Clicking a square does the same as its key. The table shrinks a little to keep clear of them
- **Anywhere, while you're not at a table:** a row of buttons at the bottom center, where your ability squares sit at a table, each with its key letter on a tag above it, laid out like Illegal Soccer's lobby buttons: **Play (P)**, the one main action, in mint (see Joining a table: Quick Play), **Abilities (Z)**, **Invite (X)**, **Shop (C)**, **Inventory (B)** and **Settings (V)**. Shop opens the shop (see The shop), Inventory your cosmetics (see Progression and money) and Settings the settings page (see Settings). Abilities opens one panel listing all 5 abilities, each with its icon, name and one line (see Items), under a short part on how you earn them (the bar under your ability squares fills as you play) and use them (press 1 or 2, or click a square, on your turn). Its close button, Esc and Z close it, and so does joining a table. Invite opens Roblox's invite-friends prompt. A plain look in `docs/STYLE.md`'s colors until the GUI pass

## Settings

- One settings page, opened by the gear in the top-down view or the lobby's Settings button (V); Close, Esc and V close it:
  - **Sound:** music volume and sound volume, as sliders.
  - **Camera:** camera glide on/off; off, the camera cuts between views instead of easing. Shot camera: Cinematic (when the cue strikes, the view swings down low beside the table, behind the shot, with the balls always shown at their real speed (a slow-motion start, tried from 2026-12-09, was turned off by Shubhan on 2026-12-22: easing back up to full speed made balls that were slowing down look as if they sped up; `Config.Camera.Shot.SlowMotion`), follows the cue ball and the balls it hits, leans toward balls dropping into pockets, frames the whole table on a break, holds a moment once the balls stop, then swings back up to top-down; the table stays on screen the whole way), Classic (stays straight above) or Reduced motion (one fixed angled view, no following). Cinematic is the default for anyone who hasn't chosen (decided 2026-12-03); a player's own choice is kept, including Classic (`Config.Settings.ShotCamera`, `SaveData.shotCameraChosen`).
  - **Screen:** screen shake on/off (it has nothing to switch until screen shake is built in Phase 4), control hints on/off (the hints and the F reminder), UI scale (80% to 125% in 10 steps, from Illegal Soccer), and show stats (frame rate and ping, bottom left, from Illegal Soccer).
- Each change applies at once and is saved in the player's record, one DataStore key with a version number, with room for the tutorial, XP, coins and owned items later. If the record can't be loaded the player keeps the defaults, a note on the page says changes last this session only, and nothing is saved over their record. In Studio, saving needs Game Settings → Security → Enable Studio Access to API Services.

## The shop

- The lobby's Shop button (C) opens it, with six tabs: **Abilities** (unlocking abilities with Coins), **Daily Shop** (4 cosmetics a day, the same on every server, leaving at midnight UTC with a countdown), **Boxes** (each with its chances listed), **Cosmetics** (bought directly), and **Passes** and **Gifts**, which say "Coming soon". Prices are in Coins earned by playing; every buy asks to confirm first, and the shop says when you need more Coins or already own something. No discounts, "only N left" or fake timers.
- Nothing costs Robux, and there are no paid rolls until they're decided (see "Raised but not decided").

## 8-ball rules

Items never change these rules: what counts as a legal shot, a foul or a win is the same with or without them.

- **Break:** any break counts, so a scratch is its only foul: no first-ball or rail rule. Any ball in keeps the breaker shooting, unless the cue ball went in, which gives the other side ball in hand anywhere. If the 8 goes in on the break, it goes back on the foot spot, or the nearest free spot behind it toward the foot rail if that's taken, and play goes on: it's never a win or a loss.
- **Open table:** after the break the table is open, even if balls went in. On an open table you may hit any ball first except the 8.
- **Groups:** the first ball legally sunk on an open table gives the shooter's side that group, solids or stripes. If both kinds drop on that shot, the first to drop decides *(default)*.
- **Legal shot:** the cue ball first hits one of your group (any ball but the 8 on an open table, the 8 once your group is cleared), and the cue ball doesn't go in. After that first hit, a ball goes in or some ball touches a rail, the cue ball included.
- **Turns:** you keep shooting after legally sinking one of your balls, or any ball on the break or an open table. Anything else passes the turn.
- **Fouls:** the cue ball goes in, nothing is hit, the first ball hit isn't legal (the 8 on an open table; anything but the 8 when you're on it), no ball goes in or touches a rail after the first hit, or the clock runs out. After a foul the turn passes and the next shooter gets ball in hand anywhere. Balls that went in on a foul stay down. Everyone at the table sees a banner for 3 seconds naming the foul and who has ball in hand, like "Foul: wrong ball first. Player2 has ball in hand."
- **The other side's balls:** sinking one of theirs leaves it down; it counts for them.
- **Winning:** once your group is cleared, call a pocket and legally sink the 8 there.
- **Losing on the 8:** sinking it before your group is cleared (except on the break), including on the same shot as your last ball; in a pocket you didn't call; or on a shot that fouls (like the cue ball going in too).
- A foul while shooting at the 8 that doesn't sink it is just a foul.
- **When the 8 decides the game,** nobody's turn is on, and its players see the end screen at once, headed with who won and why, like "Player1 wins: Player2 sank the 8 in the wrong pocket" (see End of a game). Anyone else near the table sees the same words as a banner for 5 seconds.

## 2v2

- Same table, 2 seats per long side. Your side is your team, and teammates share a group.
- Turns go A1 → B1 → A2 → B2. Sinking a ball keeps the turn with the same player; the next time the team is up, the teammate shoots.
- After a foul, ball in hand goes to the next shooter.

## Items

Items are gadgets that change how balls move, never the rules. On screen players see the word "Abilities", never "items"; the docs and the code say items. Here a **turn** means one player's visit to the table: every shot they take until the turn passes.

### Earning items

Each player has one item bar. At 12 points it gives an item, and leftover points carry over.

| Points | When |
| --- | --- |
| +3 | At the start of each of your turns. The break counts as the breaker's first turn |
| +4 | For each of your own group's balls you sink, when the balls stop. On an open table, any legal pot counts |
| +2 | For each ball the other side sinks that earns them +4, when the balls stop. In 2v2 it all goes to the opponent who shoots next |

- Break pots, foul pots and the 8 give no points to anyone. Neither does a ball from the other side's group that you sink.
- Each item is random from the abilities in your loadout (see Progression and money), each equally likely; Coach draws from all 5. Nobody starts a game with one.
- Each player holds up to 2 items, in slots 1 and 2. A new item goes in the first empty slot. If the bar fills while both slots are full, it stops at full and shimmers with a moving rainbow, and the item arrives as soon as you use one. Points past full are lost.
- `Config.Items.SinkItemsWaitForTurnEnd` (off by default): when it's on, an item that your own sink fills arrives when your turn ends, not right away.
- Every other player's card shows their 2 slots with the item bar under them, and yours are at the bottom of your screen, so everyone sees everyone's. Each fill shows a small pop on the bar, like "+4", so players learn what fills it. The exact look waits for the GUI pass.
- In 2v2, each player has their own slots and bar, and balls sunk count for the shooter.

### Using items

- On your own turn, before a shot, press 1 or 2, or click its square (phones: tap it). One item per shot. Like shooting, it works only in the top-down view.
- Power Shot and Blast Ball take effect at once. Freeze, Oil Slick and Pocket Block then ask for a target: click or tap a ball, a spot on the felt or a pocket, and their square lights up while they wait. While one waits, the cue and the aim line hide, and what a click would pick shows under the mouse: an icy ring round the ball for Freeze, the patch's outline for Oil Slick, and a gold ring over the pocket for Pocket Block. Pressing the same key or clicking the square again backs out without using it. If the target isn't allowed, a note above the squares says why, like "Can't freeze the 8", and you can pick another. Items can't be used mid-pull.
- An item is spent the moment you use it, even if you then foul or the clock runs out. The shot clock keeps running while you pick a target.
- Everyone at the table, players and watchers, sees the item's name on a compact card under the top bar and the banner, clear of the felt (at most about 420 × 72 px at 1080p), in Roboto Condensed Bold with the user's avatar and its one-line description, for about 3 seconds, long enough to read; it fades as a pull starts (Fable pass 4b, 2026-12-30; the look waits on my OK). Its effect stays visible on the table while it lasts. Every player's held items show on their card, for everyone to see.
- **What players read,** one short line per item, written for 10-year-olds, in the Abilities panel and under its big name:
  - Power Shot: "Hit harder: up to 150% power for the rest of your turn"
  - Blast Ball: "The first ball you hit blasts the balls around it away"
  - Freeze: "Pick a ball: it can't move, and balls bounce off it, until after their next turn"
  - Oil Slick: "Pick a spot: balls roll farther across the oil"
  - Pocket Block: "Pick a pocket: a lid blocks it until after their next turn"
- **How long they last:** Power Shot lasts your whole turn: every shot until you miss or foul. Blast Ball lasts one shot. Freeze, Oil Slick and Pocket Block last from when you use them until the end of the other side's next turn, so they also affect your own shots this turn. In 2v2, the other side's next turn is the next turn the other team takes.
- A second Power Shot can't be used while one is on, since it would do nothing.
- Combos are allowed: Power Shot on one shot, then Blast Ball on a later shot in the same turn, since each uses its own slot.
- Effects from both sides can be on the table at once. A ball that's already frozen or a pocket that's already blocked can't be picked again.
- **No lock-outs:** Freeze can't pick the 8, or the last ball left in either side's group. Pocket Block can't be used once the other side has cleared their group and is shooting at the 8. A lid that's already down stays for its full time, even if the other side clears their group while it's there, and they can't call that pocket until it lifts. A side can't target the same ball or pocket on two of its turns in a row.
- Items and bars are cleared at the end of a game. A player who takes over a leaver's spot gets their items and bar.

### The 5 items

| Item | What it does | Numbers |
| --- | --- | --- |
| **Power Shot** | For every shot in the rest of your turn, the meter can go past 100%. Up to 100% it works as normal. Pulling further keeps filling it at the same rate, up to 150% at 1.5× `FullPullDistance` (9 studs past the cancel zone today). Past 100%, speed rises in step with the meter, so 125% is 1.25× full speed *(default)*. Past 100% the meter's fill turns orange and fills again from the bottom, with the % reading up to 150% (a placeholder until the GUI pass). A flame trail follows the cue ball. The server only accepts power above 100% while the shooter's Power Shot is on | `Config.Items.PowerShotMax` 1.5: 150% sends the cue ball at 1.5× full speed, 37.5 studs/s today |
| **Blast Ball** | On this shot, the first ball the cue ball hits sends out a blast that pushes nearby balls away from it. The cue ball, the hit ball and frozen balls aren't pushed. If the cue ball hits nothing, nothing happens. The aim indicator shows the blast's reach as a ring around the ball it's going to hit | Reaches about 3 ball widths from the hit ball's center. A ball right next to it is pushed at about 40% of normal full speed, fading to nothing at the edge |
| **Freeze** | Pick any ball except the cue ball (freezing it would leave nothing to shoot), the 8, and the last ball left in either side's group (it couldn't drop, so that side couldn't finish their group). Until the end of the other side's next turn it can't move or drop, and balls bounce off it like a wall. It still counts as a ball for the rules, so hitting it first is legal when it's yours to hit. It glows icy blue | Balls bounce off it like a rail, keeping about 73% of their speed |
| **Oil Slick** | Place a round patch anywhere on the felt, even under balls. Balls on it slow down much less. It lasts until the end of the other side's next turn. Patches don't stack | About 5 ball widths across. Balls on it slow at a quarter of the normal rate |
| **Pocket Block** | Pick a pocket. A lid covers its mouth until the end of the other side's next turn, and balls bounce off it like a rail. Can't be used while the other side is shooting at the 8, but a lid already down stays for its full time. Nobody can call a blocked pocket for the 8, and the cue ball can't scratch there either. The lid is built in code | Balls keep about 73% of their speed off the lid, like a rail |

### Feedback

- Chunky, stylized effects as `docs/STYLE.md` describes: a flame trail for Power Shot, a burst and a ring for the blast, an icy glow on a frozen ball, a glossy patch for oil and a lid over a blocked pocket.
- Screen shake on big hits: the blast, and any hit or rail bounce faster than about 60% of normal full speed, so the break and Power Shots shake too. It's short and small, so the table stays readable.
- The item's name shown big when it's used (above).
- More items come in the Friday updates after launch.

## Watching and hanging out

- In a real game, the other players and anyone watching from the top-down view see the shooter's cue and aim indicator move live while they aim (Taking a shot, step 7).
- Anyone can watch a game in 3D from where they stand, or press F for the same top-down view, with the shooter's live aim. A "Watch from above" button near a table with a game on comes in the first week after launch *(default)*.
- While the shooter aims, their character glides to stand a few studs behind the cue ball and a little to the left of the shot's line, so the cue passes their back hand, always facing along the shot: on top of the table when that spot is over it, and at least 2 studs clear of its edge when it isn't. It leans into a ready-to-shoot pose once it stands still, so 3D watchers see who's shooting and where. In the normal view a shooter on top of the table is drawn see-through (40% opaque), with their accessories (hair, hats, wings) hidden, so the balls stay easy to see. In the top-down view, your own character is hidden completely on your screen, face and accessories included, from the instant the view opens (F or your turn starting) until the instant it closes, and any other character, like Coach or another player, is hidden whole while it stands on a table (its root over the table), never part by part; the cue shows who's shooting. After their turn they step off to at least 2 studs clear of the table, and Coach goes back to its seat.
- Roblox's own emotes, text chat and voice chat. Quick phrases (like "Nice shot!" and "GG") are on the Later list.
- Public servers have no way to lock a table.

## Progression and money

- **The ability collection** (Shubhan's brief, 2026-12-16, with Daniel's agreement to build it now; details and open questions in `docs/PROGRESSION.md`): players earn **Coins** by playing real games (finishing, winning, sinking their own balls), never against Coach and with limits that stop farming. Coins unlock abilities for good, either directly or at random with every chance shown. Each player equips a **loadout** of up to 3 owned abilities between games, and their item bar only gives abilities from the loadout they had when the game started. New players own 3 starters *(default: Power Shot, Freeze, Oil Slick)*. Every amount is a placeholder until Daniel approves it. The storyboard's 9 abilities are proposals in `docs/ABILITIES.md`, shown as "Coming soon" until approved and built.
- **Cosmetics** (Shubhan's brief, 2026-12-16; prices, rarities and looks wait on my OK): cues, ball sets, shot effects, victories and emotes, kept apart from abilities, shown in the Inventory (B) and equipped one per kind. They never change the physics or any stat. Coins buy them from a daily shop (4 a day, the same on every server, changing at midnight UTC) or directly, or from **boxes** that list their chances and only give items you don't own; a free box comes every few real games. Nothing costs Robux. Details in `docs/PROGRESSION.md`. XP levels are built behind a flag (`Config.Progress.Xp`).
- **The Profile** (Shubhan, 2026-12-25; the look waits on my OK): clicking the lobby's level card opens it: the player's avatar, names, level and XP bar; games finished, wins and win rate, and the real games, wins and own balls sunk the achievements count; each owned ability's mastery tier; the achievements (moved here from the Abilities panel); and the cosmetic collection, owned out of each kind with what's equipped. It shows only what the saved record counts: nothing is estimated for older records, and personal records like a best run aren't saved yet, so they don't show. No streaks.
- Free private servers. No paid boosters. $0 budget: free tools and assets only.
- Nothing is for sale. Don't build any purchases; see "Raised but not decided".

## End of a game

- When a side wins, an end screen shows the winner and each player's stats *(default definitions)*:
  - **Shot accuracy:** the share of your shots that kept your turn or won the game
  - **Balls sunk:** balls you sank on shots that weren't fouls
  - **Best run:** the most balls you sank in one turn
  - **Fouls:** your fouls, timeouts included
- The end screen opens at once when the game is decided, for its players only, headed with who won and why. The winners' lines are highlighted. It offers Rematch and Back to lobby *(default)*, and stays up 10 seconds *(default)*, counting down. It shows in both views. Once every player still in has answered and anyone chose Back to lobby or Find a match, there's no rematch to wait for, so it closes then (Shubhan, 2026-12-25).
- **Rewards on the end screen** (Shubhan, 2026-12-25; the look waits on my OK): under the stats, the Coins the game paid (or why it paid nothing) and its XP, then the level with its XP bar and "LEVEL UP!" when it rose, each achievement earned with its Coins, each ability mastery tier reached and any free box. All of it is read back from the player's saved record after the server pays, so it never shows anything the server didn't give. If anything beyond the Coins line is listed, the card stays up after the table resets, without Rematch or the countdown, until Close, Find a match or joining a table, so it can be read.
- **Find a match** (beside Back to lobby): leaves this table and asks Quick Play for the same mode as soon as the table lets the player go.
- **Rematch:** if every player at the table presses it before the end screen closes, the table re-racks and the same players are moved to their seats and play again, with a fresh coin flip for the break. It's a replay for the same players, not "winner stays on". Each player's screen says who has pressed it, like "Player2 wants a rematch". There's no Rematch once someone has pressed Leave.
- **Back to lobby** closes your end screen and rules out the rematch; the others see "Player1 went back to the lobby". Nobody is moved: the room is the lobby.
- When the end screen closes without a rematch, the balls are re-racked, the prompt opens again and the sign goes back to "0/2 players" or "0/4 players". Joining again starts a new game.
- Each player's lifetime stats are saved, and the Profile shows the ones the record really counts (Progression and money: the Profile).

## Leaving

Leaving means leaving the server, disconnecting, or 2 timeouts in a row. Walking away from the table doesn't count. The Leave button is a choice to give up, below the table.

| Situation | What happens |
| --- | --- |
| Someone leaves the server during the 3-second start | The start is called off, and the others stay joined |
| A player leaves mid-game | Their seat opens: the prompt reads "Take seat", and the first player to press E takes over their spot: team, group and turn *(default)* |
| Nobody takes over within 15 seconds, 1v1 | The other player wins |
| Nobody takes over within 15 seconds, 2v2 | The teammate plays on alone and shoots every time the team is up |
| A whole 2v2 team is gone for 15 seconds | The other team wins |
| It was the leaver's turn | The game waits for a takeover, up to 15 seconds *(default)* |
| They leave while balls are rolling | The shot counts, then the rows above apply |
| Everyone leaves | The table resets |

- **The Leave button mid-game** asks "Leave and lose this game?" (Yes / No). Yes in 1v1 means the other side wins at once, shown like a win on the 8: "Player2 wins: Player1 left". In 2v2 it asks "Leave? Your teammate plays on alone.": Yes leaves the teammate to play on alone, shooting every time the team is up, and the other team wins once both have left.
- A seat that opens shows on the prompt as "Take seat", and everyone at the table sees "Player2 left. Anyone can take their seat at the table." While the game waits on it, the clock box counts down the wait with "Waiting for a player" under it.
- While the game waits for someone to take a seat, the shot clock stops; whoever then plays that seat, the taker or a 2v2 teammate after the 15 seconds, gets a fresh 45 seconds and keeps any ball in hand *(default)*.
- In 2v2 an open seat can be taken until the game ends, even after the teammate starts playing for it; the taker plays from the seat's next turn *(default)*.
- A player who takes over is moved once to the seat's spot, facing the table, like at a game's start. They get the seat's team, group, turn, items and bar; their end-screen stats start fresh, and the leaver's row is dropped *(default)*.
- A seat left with the Leave button can't be taken: Leave is a choice to give up.
- Shubhan chose the three *(default)* rules above on 2026-11-30, where the spec didn't say.

## Later list (after launch, roughly in this order)

The planned updates after launch, parties and progression first and extras like streaks later, are in BUILD_PLAN. These ideas come after or between them.

1. More items, a few at a time in the weekly updates.
2. Lifetime stats on each player's profile, beside their level.
3. Missions and a coin pot for matches.
4. Ranked mode, alongside casual.
5. A back room with extra tables, for when servers fill up.
6. Quick phrases like "Nice shot!" and "GG" (moved from Phase 4 to make room for items).

(Spin moved off this list into the launch game on 2026-12-03: see Spin.)

## Decided against (don't re-propose)

- Bots or computer opponents in normal matches. The only bot is Coach, in the tutorial (and as my test opponent in Studio).
- A waiting line or "winner stays on". Every game ends with the table reset.
- Locking tables in public servers.
- Where you stand changing your aim, or walking to a spot to shoot or to place the cue ball.
- W/S controls, or holding Space to shoot.
- A/D or arrow-key aiming.
- Alcohol.
- Guns or weapon items.
- Items that change what counts as a foul or a win.
- Item boxes on the felt: players earn items instead.
- Shooting from the normal view.
- My fading aim line (shown only near the end of a forward stroke): the slingshot pull has no forward stroke.
- Ranked mode before the mechanics are done. (The economy and cosmetics moved ahead on 2026-12-16: see Progression and money.)

## Raised but not decided (don't build)

- A practice table for a player who's alone, since new players leave empty servers fast.
- A daily trick-shot challenge with a leaderboard.
- Catch-up help for the player who's behind: decide with playtesters. Today the only help is the item bar's +2 for each of the other side's pots.
- Paid gacha rolls, and whether Robux can buy items or coins. Don't build any purchases. Roblox requires paid random items to show their odds.
