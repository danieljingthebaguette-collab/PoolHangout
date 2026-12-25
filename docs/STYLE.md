# Style guide

How Pool! looks: the full look rulebook. Every task that adds or changes something players see follows this file. Written 2026-10-16, when the art direction moved from a chill bar to an intense, item-based look in the spirit of the Roblox game Illegal Soccer; made the full rulebook 2026-11-03. On 2026-11-12 Daniel decided the UI should match Illegal Soccer's tone, texture, shape and interactions almost one for one first, and more pool-like later: the measured spec is in `docs/audits/ILLEGAL_SOCCER.md`, its values are in `Theme.Kit`, and the step 7 style pass rebuilds every screen on them. Until a screen is rebuilt it keeps today's look, described in the UI table below. Items marked **(approve)** are Claude's proposals that Daniel hasn't approved yet.

- **A guide, not a source.** Screenshots in `references/` show the style we're after: lodge rooms, real pool halls, and the feel of Illegal Soccer and 8 Ball Duels. Never copy their models, textures, images, UI art or effects. Everything in Pool! is made by us: in code, in Studio, or with Studio's AI tools from our own prompts, which never name another game.
- **Spec vs style.** Where GAME_SPEC.md and this file disagree about how things look, this file wins. For how the game plays, GAME_SPEC.md wins.
- **Placeholders.** The table and floor in the place are early versions in this style until Phase 4's final-look pass. `docs/MODELS.md` covers how models are built.

## In one line

Warm, golden and readable at a glance: chunky shapes and flat painted colors in a soft, glowing world, with bold UI that pops on top.

## Palette

The UI's colors were sampled from Illegal Soccer's screens (`Theme.Kit.Colors`); the table and world colors are ours. Everything else is a lighter or darker tone of one of these, except the balls' own colors in `Theme.BallColors`. The step 7 style pass moves each screen from today's UI colors (`Theme.Colors`: cream `#F6EFE0`, ink `#241C16`, gold buttons, coral warnings) to these.

| Color | Hex | Used for |
| --- | --- | --- |
| Cream | `#FEFAEA` | Cards, labels, panels' bodies, tooltips; cream-white `#FFFEED` for key tabs and the close button |
| Ink | `#15130F` | Text on cream, and its lines |
| Dark box | `#171513` | Key boxes, the timer, panels' header bars, dark labels |
| Warm grey | `#807B6F` | Second lines: what a setting does, an award's reason. Section bands inside panels are `#EBE7DB` |
| Tan | `#C2927B` | Cards' corner brackets and the timer's digits |
| Mint | `#38FFA5` | The main action (Play, Rematch), toggles that are on, sliders' fill, full bars, the tag on a big moment. A thin `#D4EED5` border round mint pieces |
| Side red | `#ED105D` | Side A (a square by each name, the ring at their feet, their name tags underlined), warnings (the shot clock's last seconds, a refused target, Leave) and badges |
| Side blue | `#3384FA` | Side B, the same way |
| Gold | `#F8D734` | Only the turn (the shooter's card, the "Turn" card) and the called pocket |
| Pastels | blue `#DBDEDB`→`#BDCDE0`, beige `#E7DDD1`→`#E1D0C1`, lilac `#E5D1DA`→`#D6AFDE` | Second-rank buttons, as soft top-to-bottom gradients with a cream border and the dot texture |
| Rainbow | `#F35CE8`→`#F6B379`→`#99FF7A`→`#4FB8FF` | Only a full ability bar, scrolling |
| Felt green | `#327A4C` | The playing surface, the strongest color in the room |
| Cushion green | `#225834` | Cushions |
| Painted wood | `#7A4628` | The table's rails and wood; its darker tone is the body and legs |
| Icy blue | `#96D7FF` | Only for Freeze: its icon, and the ring and tint on a frozen ball |

## Fonts

- **RobotoCondensed Bold** (`Theme.Font`) for all UI text: names, numbers, labels, banners, and big moments too. Bold (700) is the heaviest weight Roblox ships for it (it has Light, Regular and Bold), so big text is simply Bold, big: the score's numerals are 5.6% of the screen's height.
- **RobotoCondensed Regular** for second lines in warm grey: what a setting does, an award's reason, "3 spots available".
- **Luckiest Guy** (`Theme.DisplayFont`) is retired in step 7: today it still shows an item's name big; the style pass moves that to RobotoCondensed Bold.
- One family, two weights. It's in Roblox's built-in set, so nothing is uploaded.

## Lighting

Warm golden light, soft shadows, warm color grading, a light haze and gentle bloom. The place's Lighting service holds these values; change them together with this table.

| Setting | Value | Why |
| --- | --- | --- |
| Technology | Future | Soft shadows and the lanterns' light. Set it by hand in Properties; scripts can't |
| ClockTime, GeographicLatitude | 16, 30 | A late-afternoon sun: low enough to be golden, high enough that shadows stay short |
| Brightness, ExposureCompensation | 2.4, 0.1 | |
| Ambient, OutdoorAmbient | (72, 54, 42), (150, 120, 92) | Shade stays warm, never grey. Ambient was (96, 74, 58) until 2026-12-10: a little deeper, so the room's shade reads and the lanterns' pools stand out, while avatars at the spawn still read |
| ColorShift_Top, ColorShift_Bottom | (255, 222, 178), (70, 48, 34) | A golden tint on lit faces |
| EnvironmentDiffuseScale, EnvironmentSpecularScale | 0.5, 0 | No reflections, so everything stays matte |
| ShadowSoftness | 0.6 | Soft shadows |
| Atmosphere | Density 0.25, Offset 0.1, Color (255, 220, 176), Decay (214, 150, 104), Glare 0.1, Haze 1 | A light warm haze. Keep it light so the top-down view stays crisp |
| Bloom | Intensity 0.4, Size 28, Threshold 1.6 | Gentle: only bright accents and effects glow |
| WarmGrade (a ColorCorrectionEffect) | Brightness 0.02, Contrast 0.06, Saturation 0.03, TintColor (255, 240, 220) | The warm grade over everything |
| DepthOfField | Off | It would blur the top-down view |

## Materials

- **Matte and hand-painted looking, no shine.** Use SmoothPlastic with flat, warm colors, and get detail from shape and color, not from textured materials. Don't use Glass, Foil, Metal, DiamondPlate or Ice. Neon is only for small accents inside effects.
- **Painted wood grain.** Show wood as strips or planks in two or three close tones with dark seams between them, not with the Wood material's realistic grain. The test floor is built this way.
- **Low-poly rock and crystal.** Faceted shapes made of wedges and blocks at angles, flat colors, a lighter tone on the faces that point up. Crystals use one saturated hue with a soft glow.
- **Content.** GAME_SPEC.md's rule still applies: no alcohol anywhere, so no bottles, taps or drink signs among the lodge props.

## Setting

One cozy lodge room: timber beams, plank floors, plants, and lanterns that throw warm pools of light over each table. Mostly warm reds, oranges and browns, some green from the plants, and the pool felt as the strongest color in the middle of each table.

How it's lit (built 2026-12-10, `docs/MODELS.md` has the parts): the roof shades the room, so the Lighting values above give a warm, dim shade inside, and the light comes from the lanterns, one PointLight over each table, brightest on the felt's middle and falling off towards the rails. Warm amber window panes glow with daylight, and the fireplace and the counter's two pendants each leave their own warm pool in the spawn area. 9 lights in all, only the 6 lanterns casting shadows. Neon only as small accents: the lanterns' amber panes (`#FFC46A`), the pendants' bulbs and the fire's flames. A SpotLight drew nothing in Studio on 2026-12-10, so the lanterns use PointLights. In the top-down view the roof, beams and lanterns hide on your screen. Their lights still shine, but a hidden roof casts no shade, so the sun and the open sky flooded in and washed the felt and floor out (found 2026-12-10); while the roof is hidden, your screen turns the sun off and gives the sky the room's Ambient (`Theme.RoofShade`), so the table looks the same lit either way.

**Warm pools, not a flat room** (the second pass, 2026-12-10). The lantern's light sits low (`Config.Lodge.LanternLightHeight`, 5.5 studs over the felt) with a short range and a gentle brightness (`LanternRange` 12, `LanternBrightness` 1.8), so it fades out past the rails. **Readability comes first:** the second pass's brightness of 6 washed the felt to a pale lime and the balls to pastels (the third pass, 2026-12-10, found the lantern light alone did it); at 1.8 the felt stays a rich green, every ball keeps its color, and the pool still shows as a soft warm centre. Don't raise it to make the room feel brighter; lighten the room's surfaces instead. The floor planks and the ceiling boards (about `#4A2A18`) are dark enough that the floor midway between tables measures about half the felt centre's brightness or less (felt 175, floor 80 to 93 in an edit capture; 167 against 38 to 47 in Play). Future lighting spreads a local light's bounce well past its range, so dark surfaces, more than a lower Ambient, are what keep the shade. Checked in the top-down view: the felt is the brightest thing on screen, its corners a little darker, and the balls and lines stay crisp. Floor pieces never use side red or gold: the aisle runner is dark rust `#6A2E1E` with thin tan `#C2927B` stripes, and the spawn rug and pad are the same muted rust and umber.

### The rooftop (Shubhan, 2026-12-12; waiting on Daniel's OK, and it replaces the lodge above once he approves)

A luxurious rooftop pool lounge at golden hour, on top of a skyscraper over a big city: still warm and matte, never photoreal. Values live in `Theme.Sunset` (sky and light) and `Theme.Rooftop` and `Theme.City` (colors); `tools/BuildRooftop.luau` applies them, and these override the Lighting table above while the rooftop is in the place.

**Open question for Daniel (2026-12-14):** the city overhaul brief asked for a realistic city, which fights "never photoreal" and the Materials rule (SmoothPlastic only): the near facades use Roblox's Brick and Concrete materials. Recommended: allow textured materials for the city's buildings and streets only, never on the deck, the tables or anything you play with, and write that here once decided.

- **Light:** the sun low in the west, about 4 to 5 degrees up (`ClockTime` 17.7 at latitude 41; `Config.City.SunElevationDegrees` must match, since the city keeps every top under it), warm `ColorShift_Top`, a peach-to-plum atmosphere (Density 0.26, Haze 1.4, a small warm Glare 0.4 as the sun's halo), pink clouds, no stars, gentle bloom (0.15, threshold 2), no sun rays, a soft warm grade. A warm light over each table. Readability still comes first: in the top-down view the felt is the brightest thing on screen and the floor round the table at about half its brightness or less.
- **The deck:** SmoothPlastic only, as in Materials: plank strips in three warm browns with dark seams, a warm dark stone court with dark grout under the tables, cream planters, faceted block foliage in two greens. The one exception is the railing: clear panes (Glass at 0.88 transparency, no reflectance) under a brass handrail, so the city stays in view. Neon only for small accents: lamp cores, the edge strip, the canopy line.
- **The city:** layered silhouettes, darker than the sky behind them, in plum, brick, slate and a warm mid; nearer buildings darker and more detailed, far ones paler in the haze. A few lit windows, never many. No black-and-cream stripes: bands in two close tones.
- **The bar** serves sodas, milkshakes and coffee, and looks it: cans, shakes with straws, cups, and a "Sodas · Shakes · Coffee" menu card. Nothing bottle-shaped.
- **Not yet:** the sky overhead is Roblox's default and stays fairly blue; a custom painted sunset skybox (peach to rose to dusty violet) would fix it but needs an upload, which is Daniel's call.

### The Christmas season (2026-12-13, waiting on Daniel's OK)

The same rooftop at a winter sunset (`Theme.Winter`, `Theme.Christmas`; `Client/Season` applies them and puts the standard light back when it's switched off).

- **Light:** the sun a touch higher than Standard (`ClockTime` 17.72) so it still sits over the skyline as a warm glow; a peach haze round it fading to lavender and blue away from it (Density 0.27, Haze 2.1, a wide Glare 0.85), gold light, a cool violet shade, a faint warm sun-ray fan (0.03), soft bloom and a warm grade. No moon (`MoonAngularSize` 0 in both seasons).
- **Snow:** warm cream in the light (`#FAF6EC`), cool blue-grey in the shade; resting on tops with soft edges and drifts, never as plain white blocks on thin ledges (sub-pixel ledge snow is what flickered). Falling snow in three layers, cream and a little self-lit, small at every distance (0.08–0.17 studs near, 0.16–0.3 mid); none in the top-down view.
- **The tree:** a full fir of drooping branch tiers in two greens (`#2F6B3A`, `#3F8A4C`) round a darker core, thin snow strips on about half the branches, about 22 small ornaments in deep red, cream and amber (`#FFC46A`), a spiral of warm lights, a painted (not neon) five-point star, presents on a red skirt and a soft warm light at its foot.
- **The city:** snowy roofs, lit street trees, a few roofs with strings of warm bulbs (never solid neon outlines, which read as selection boxes), a few more lit windows.

### The opening (2026-12-13, waiting on Daniel's OK)

`Theme.Intro`. A near-black loading screen with the POOL! word in Luckiest Guy and a thin cream bar; the flight; then the title over the rooftop, seen from above the bar looking west down the deck to the sunset so the title sits on the sky: POOL! in Luckiest Guy, cream with an ink stroke and a soft ink shadow, the letters sweeping in from the left one after another with a small overshoot and the "!" dropping in tilted and settling; "A ROOFTOP CHRISTMAS" under it in ink on a cream kit card, during the Christmas season only; and the one mint main button, PLAY, with an "Enter" key tab. Skip is a dark kit button top right. With Reduced motion the letters fade in instead.

## Balls

Flat, matte and numbered, built in step 2a. Each ball is one sphere with its paint in one texture, like a real pool ball: its color, the band on stripes, its numbers and the cue ball's dots. The textures are made in code by `tools/BallTextures.py` from `Theme.BallColors`, `Theme.Colors` and `Theme.BallMarks` (sizes in ball radii, so the look scales with `Config.Table.BallRadius`), then uploaded; `docs/MODELS.md` says how. The sphere is SmoothPlastic.

- **Solids 1–7:** one full color: yellow, blue, red, violet, orange, green, brick brown. The violet (`#8C50C8`) is clearly lighter than the 8, the green (`#58B83A`) light and yellow enough to stand out on the felt, and the brick brown (`#7A2E1C`) differs from red by hue, not just darkness.
- **The 8:** ink `#15130F`.
- **Stripes 9–15:** a cream `#FEFAEA` ball with one band of its solid's color, 70% of the ball's width: the width where its cream ends seen from the side and its colored ring seen end-on come out about the same, so a stripe passes neither for a solid nor for the cue ball.
- **Cue ball:** plain cream with two dark tan `#A8735C` roll dots on opposite sides, so one is always in view while it rolls.
- **Numbers:** every numbered ball has two cream number circles on opposite sides, on the middle of the band for stripes, painted on so they roll with the ball: sometimes facing you, sometimes sideways or away. Each circle is half the ball's width, with a thin ink ring (about half a pixel on a ball 30 px wide) and the number in plain ink, in Roboto Condensed Bold (`Theme.Font`'s face), so the circle still reads as cream when small. The number is as big as fits inside the ring: a single digit about 70% of the circle tall, two digits about 55%. They show at every size and distance. A fresh rack turns each numbered ball so one number faces straight up, at a random spin around the vertical, so the rack shows its numbers before the break.
- **Ink edge:** an ink line 0.15 of a ball radius thick (about 2.2 px on a ball 30 px wide, the top-down view at 1080p) just inside every ball's outline, drawn by each screen and always facing the camera, so balls read against the felt and against each other without looking bigger. Unlit, at every size and distance, and hidden while a ball sinks into a pocket.

## Characters

Normal Roblox avatars on the R6 rig only (set in the game's avatar settings), otherwise unchanged. Roblox's own name tags are hidden at the tables, since they'd be bare text over the felt; the "Turn" card names the shooter. Each player has a soft ring at their feet: a thin cream circle with a faint glow, a little wider than the avatar. The ring isn't built yet.

## UI

Every value lives in `src/Shared/Theme.luau`, and UI is built in code. `src/Client/Card.luau` draws the card look.

**The UI kit (step 7).** One client module holds every piece, each with its hover, press and selected states and its sounds built in, every value from `Theme.Kit` (sizes in pixels on a 1080-pixel-high screen, scaled with `UIScale`). Measured from Illegal Soccer (`docs/audits/ILLEGAL_SOCCER.md`):
- **Shape:** square corners everywhere, never rounded. Cards carry thin tan corner brackets (arms 13 px, lines 2 px, 9 px in from the edge) and a faint halftone dot grid (2 px dots every 5.5 px, tan at about 15%). No drop shadows; glows only for hover and big moments.
- **Card:** cream with ink text. **Button:** mint for the one main action, pastel gradients for second-rank ones, dark with cream text for a quiet choice; each with a 2 px cream border and the dot texture; hover adds a soft cream glow (12 px) at once; press darkens it.
- **Key tab:** a cream-white square with the key in ink, half over a button's top edge or about two-thirds inside a slot's bottom edge. On a dark label the key box is cream; on a cream label it's dark.
- **Toggle:** a square knob on a light track: mint on the right when on, ink on the left when off. **Slider:** 10 square segments, mint up to the value and ink after.
- **Tab row:** dark tabs in a header bar; the hovered tab lights up, the selected one gets a cream outline, and the content swaps at once.
- **Panel:** a black header bar with the title in cream and a square cream close button at its right; a cream body with section bands and rows that each have a bold title and a grey second line. Opens and closes with a 0.1 s fade, no slide.
- **Tooltip:** a cream card with a small pointer toward what it explains. **Badge:** a dark box with a red-pink square and white text ("! 21h"). **Ribbon:** a cream card with cut ribbon tails each side and a pointer down: a bold title over a one-line grey reason. **Timer box:** a dark box with tan corner brackets and tan digits.
- **Controls column:** every control in one column at the right edge, stacked from the bottom: a cream label with a black key box (Lock aim `Space`, Shoot, Watch from above `F`, Abilities `1` `2`, Join `E`), its label going about 30% see-through when you can't use it, its key box inverting while the key is held. It replaces the two hints at the bottom right and is the F reminder. Built in step 4d (2026-12-10) for today's rows; Abilities and Join join it later.
- **Sides:** red and blue mark the two sides: a square by each name, a ring at each player's feet, name tags underlined.
- **Big moments:** a short mint tag over a cream card (a potted 8, the winner), in the goal banner's timing: a line wipes out, the card flashes in the side's color, its name types on. At the end, award ribbons over players' heads, each a bold title and a one-line reason (6 to 8 pool awards, like "Sniper: longest pot").
- **Ability effects** chunky and saturated like their auras, and a full ability bar shimmers with a moving rainbow.

The table below describes what's built today; the style pass rebuilds each piece on the kit and rewrites its row.

| Piece | Look |
| --- | --- |
| Cards | Cream (246, 239, 224) with ink (36, 28, 22) text, thin corner brackets set just inside each corner, and a faint dot texture. Corners nearly square (4 px), and dark brackets and dots, on cards not yet on the kit. The top bar's side cards are on the kit (step 4a): square corners, tan `#C2927B` brackets and dots, a 12 px side square (red `#ED105D` for side A, blue `#3384FA` for side B) on the avatars' side of the names, square avatars on tan, and for Coach (no headshot) or a headshot still loading an ink head and shoulders on that tan, the same drawing as the coin flip's cards (`Ui.silhouette`). The turn's gold outline and glow stay. Their group's ball icons are drawn like the balls: solids in their color, stripes cream with a band of color (56% of the icon, so the cream caps show at 14 px), with an ink edge, sunk ones greyed. Since step 4c each card is 82 px tall (the kit's score card), with each other player's item slots and bar inside it under their avatar (see Item slots); a card with a strip showing has its avatars at the top, one without has them centred. Both cards are up to 300 px wide and shrink together, keeping the bar centred, so the right one always ends at least 12 px (scaled) left of Leave, which never covers a card; the names shrink to fit (down to 14 px) and then end in "…", and the ball icons shrink to share what's left of their row |
| Font | RobotoCondensed Bold, `Theme.Font`, set as `FontFace`: big and bold for names and numbers. Big moments use the display font (see Fonts) |
| Dark boxes | Near-black (32, 26, 22) with cream text: the % readout and the power meter's track (both the kit's dark `#171513`). Bigger ones get corner brackets: cream on boxes not yet on the kit, tan on the timer and the tray (step 4a). Dark boxes are always solid: the only see-through UI is a control you can't use right now (see Never). The sunk-ball tray is a solid dark `#171513` box with tan brackets, from just under the Leave button down to the controls column; its balls stack from the bottom, each drawn like the real ball with a cream number circle half its width and its number in ink, sized so all 15 fit in any window |
| Power meter | On the kit (step 4d): a square dark track with a 1 px pale mint-edge border, filling mint `#38FFA5` from the bottom, and a cream-white flash over it that fades in 0.25 s as the pull reaches 100%. With Power Shot, past 100% the track turns mint and an orange fill rises again: orange is only for that extra 50%. The % readout is a square dark box under it (`Theme.Colors.Meter*`, `Theme.Ui.Meter*`) |
| Aim indicator | The aim line, its circle and dot, and the cue ball's line after the hit in the kit's cream, 3 px (`Theme.Ui.AimLineThickness`), with a 1 px ink edge; the hit ball's line yellow. See-through while aiming, solid while locked. Drawn above the called-pocket ring, Blast Ball's ring and an item's target ring |
| Timer | The kit's timer box (steps 4a and 4c): one solid dark `#171513` box with tan corner brackets, filling the gap between the top bar's two cards (4 px clear of each) and reaching from their top down to where the table's room starts, 8 px below them, so the world never shows through the gap. No foot: one clean shape. The seconds in tan, 34 px RobotoCondensed Bold (about 60% of the box's top part); the last 10 in side red at 40 px, with a side-red border pulsing once a second for the last 5. Under a thin tan line, whose turn it is in cream, shrinking to fit a long name. While the balls roll a warm grey `#807B6F` "--" holds the seconds' place (`Theme.Colors.Clock*`, `Theme.Ui.Clock*`) |
| Control hints | The controls column (step 4d): at the right edge, stacked up from the bottom under the sunk-ball tray, each row a solid cream label (34 px tall, 8 px apart) with the control's name in ink and, inside its right end, a square-cornered dark key box with the key or a short word in cream-white, like "Lock aim" `Space`. While a key or the mouse button it names is held, its box inverts to cream-white with ink text and a thin ink edge. While the spin selector is open (it holds the mouse) every label goes about 30% opaque. The same column shows the F reminder ("Watch from above" `F`) in the normal view, and the Control hints setting hides it all (`Theme.Controls`) |
| Item slots | Players see items called "Abilities" everywhere on screen; code and docs keep "items". On the kit since step 4c: each other player's 2 slots are small dark `#171513` squares (19 px) inside their top bar card, under their avatar and as wide as it together, with their ability bar under them: a 6 px dark box with 4 segments filling mint `#38FFA5`, and the rainbow while it's full with both slots taken, like yours. Your own card shows neither: your bar and slots are at the bottom (Ability squares). While a seat's Power Shot is on, its avatar carries a small flame badge (an 18 px dark box with the flame icon) in its bottom corner on the names' side, until the turn passes |
| Ability squares | Bottom center whenever you're at a table, in either view, sized for a 1080-pixel-high screen and scaled to the real one (`Theme.Abilities`): On the kit (step 4c): 2 squares of 100 px side by side, square-cornered, each an opaque dark `#171513` tile with a 2 px cream border, empty or held, so it reads on the felt and over your avatar in the normal view; held, the ability's icon fills it. Each square's key (`1` or `2`) is on a kit key tab, a 28 px cream-white square with the key in ink, two-thirds inside its bottom edge. Under the squares, your ability bar, a little wider than both: a 16 px dark box with 4 segments inside it, darker tracks filling mint `#38FFA5`, with its mint "+4" pops; while it's full with both slots taken, the segments show the kit's rainbow scrolling sideways about once a second instead. A 5 px gold outline with a 2 px ink ring outside it round the square you're picking a target for (gold here marks your turn's action), a dark veil over held squares while you can't use one, and when a target is refused a kit badge just above the squares: a dark box with a red-pink square and the reason in cream-white. Clicking a square does what its key does. Arranged like Illegal Soccer's item slots, drawn in our look |
| Lobby buttons | On the kit (step 6a). While you're not at a table (exactly when the Leave button doesn't show), a centered row of pastel kit buttons at the bottom center, 202 × 58 px and 13 px apart at 1080p (`Theme.Kit.Button`, scaled with the screen and the UI scale setting), 17 px up from the bottom: Play (P) first, in mint with the pale mint edge (the lobby's one main action; its panel in `Theme.Menu.Play*`, Quick Play 1v1 mint and 2v2 pastel blue), Abilities (Z) lilac, Inventory (B) peach, Invite (X) blue, Shop (C) beige and Settings (V) sage, each a soft top-to-bottom gradient with ink text, square corners, a 2 px cream border and the faint tan dot texture, with its key in ink on a 26 px cream-white tab half over its top edge. Hover adds the soft cream glow at once; a press, or its key, darkens it. The row fades out in 0.1 s under an open panel or the end screen (any screen at `Theme.Lobby.CoverDisplayOrder` or above showing something) and back in when it closes. |
| Table signs | Built 2026-12-23, reworked 2026-12-25 after an art-director round (Shubhan asked), waiting on Daniel's OK of the look (`Client/TableSigns`, `Theme.TableSigns`). Each table's mode in its own colour, on this screen only: 1v1 kit mint, 2v2 a saturated azure `#28A0FF` (the Play panel's pastel blue and a periwinkle both read lavender-grey on the deck). **On the floor**, at each short end of the table, 1.3 studs past the rail: a 7.2 × 3 stud plate painted on the deck like a court marking, matte (no glow, no pulse): one 0.15-stud mode-coloured border round a dark plate, the mode big in the middle in its colour ("1v1", 62% of the plate's height), and each side's players as head-and-shoulders figures toward the ends, one a side for 1v1 and two a side for 2v2, reading from outside the table looking in. **Over the table**, 6.8 studs above the felt: a 2.55-stud-high sign that shrinks with distance like the table (7.4 studs wide for 1v1, 8.2 for 2v2, so four figures keep 8 px clear of the count), a dark box with a 3 px mode-coloured edge, the mode in ink on a mode-coloured block at the left, then a figure per seat (solid once taken, a faint fill with a faint cream edge while free), the count ("1/2") in cream and the state under it in light warm grey capitals ("OPEN", "NEEDS 1 MORE", "STARTING", "PLAYING", "SEAT FREE"). Only the sign shines: while its table can be joined it breathes slowly between Brightness 1.05 and 1.3 (1.8 s each way) and a cream sheen sweeps across it every 5.6 s, neighbouring tables a little apart; while a game is on it sits steady at 0.7 with the mode colour 35% see-through, and the plates dim the same way. The sign shows only between 28 and 55 studs from the camera, fading in from 28 to 32 (closer, the plates, the Join prompt and the Turn card speak for the table and the sign would be cut off at the top; farther, the plates carry the mode, so far signs never pile up over the skyline); nearest first, a sign shows only if it sits whole at least 40 px (at 1080p) inside the screen and clear of a nearer sign; drawn under 150 px wide (measured at the 1v1 width, so neighbours switch together) it turns compact, 6.4 studs wide with only the mode block and the count (at least 18 px at 1080p out to 55 studs), never for the table's own players while their game is on, and never in the top-down view, where the plates hide too. The sign's glow bends "Matte, no shine" for the one thing players must find across the deck **(approve)** |
| Menus | On the kit (steps 3b, 6b, 6c and 6d's look, 2026-12-10; waiting on Daniel's OK of the look). The Shop, Settings and Abilities panels and the end screen share one shell (`Panel.shell`, `Theme.Menu`): a cream kit card with tan brackets and dots and square corners, a dark `#171513` header bar 60 px tall with the title in cream RobotoCondensed Bold 31 px and a 36 px square cream-white close button with an ink cross drawn in code (it lightens on hover, darkens on a press), and a body with 26 px margins that scrolls, with a solid tan 6 px bar the contents keep clear of, when it's taller than 92% of the screen. Sized for 1080p and scaled to the screen's height times the UI scale setting, never below 0.75 of the 1080 size (times the setting) while it fits across. Opening one panel closes any other; each fades in over 0.1 s and out over 0.13 s where it sits, and with the Reduced motion shot camera it just shows and hides. Pieces: **section bands** (the kit's band , the name in warm grey capitals), **rows** (a bold 23 px title over a warm grey RobotoCondensed Regular 17 px line saying what it does, a thin rule under each, the control at the right), the **toggle** (a light gradient track with a 26 px square knob: mint on the right with ON, ink on the left with OFF, sliding in 0.08 s), the **slider** (the value in a dark box, then 10 square segments, whole ones only, mint up to the value and dark after, one segment per step where the steps match (UI scale: 100% lights 5), a tan edge on hover), a **choice** button (pastel blue, its choice and a ›; the row's line describes the choice), and the **tab row** (a dark strip of dark tabs: the hovered one lightens, the selected one is cream with ink words). **Settings** is 560 px wide: Sound, Camera and Screen bands over its rows, and the can't-save note on a band-coloured box. **Abilities** is 360 px wide so no line runs past about 40 characters: two short lines on earning and using them on a band-coloured box, an "All 5 abilities" band, then each ability's icon on a 52 px dark square beside its name (23 px) and its line in warm grey (19 px). **Shop** is 860 px wide, and nothing in it may look buyable: the tab row; a "PREVIEW" dark tag (26 px) with "Nothing is for sale yet: items and prices are examples." in ink, bold 20 px; a "Today's items" band with the countdown at its right in plain warm grey; then each item on a kit card with a band-coloured body, a small preview drawn in code on a dark tile (a cue, three balls, a felt in a wood rail, a pocket in a soft cream glow, a cue and balls for a bundle, a ticket for a pass) under a cream tag naming its kind, its name, its price as plain warm grey words (regular 17 px), and under them a flat band-coloured box with a 1 px tan edge that always reads "Coming soon", with no hover or press. No old prices, no discounts. The featured item spans the card: a 300 × 190 px preview at the left; its name (bold 28 px), kind (warm grey 17 px) and one 19 px line beside it; its price and a 220 × 44 px "Coming soon" box at the bottom right. **End screen** 620 px wide: the result is the header's title, 36 px and wrapping, the biggest words on the card; under it the stats with small warm grey column names (14 px capitals), each player's line 21 px bold with a red or blue side square, and a winner's line on the band colour with an ink crown drawn in code before the name; the status and countdown in warm grey; Rematch the one mint button (mint gradient, pale mint edge, dimmed once pressed) beside a pastel blue Back to lobby |
| Buttons | Kit buttons (`Ui.kitButton`, step 6a): square corners and a 2 px cream border; pastel ones (the lobby row) with ink text and the dot texture, dark ones `#171513` with cream-white text: the settings gear and the owner-only Test button beside it are dark, so gold is only the turn's. Every kit button glows cream on hover (12 px at 1080p, three fading rings) and darkens on a press (`Theme.Kit.ButtonStates`). The one main action is a mint kit button (`Panel.mainButton`: Rematch), with a pastel second choice beside it (Back to lobby). Buttons not yet on the kit: a bright accent with ink text: sunny gold (255, 196, 46), coral for undoing. Leave, and the Yes under its question, are on the kit (step 4a): side red `#ED105D` with cream-white `#FFFEED` text and square corners. Only the palette's colors; never neon |
| Text over the world | Always on a card or a dark box, never bare, so it reads on any background |

**Screen layout:**
- **Top center:** each side's card, yours on the left, with the timer between them. The side whose turn it is glows gold. Under the cards, the banner, and under the banner an item's name shown big, so the two never overlap.
- **Top right:** the side-red Leave button while you're at a table, in both views.
- **Left:** the power meter, with the phones' Lock button beside it, and the spin selector over it (GAME_SPEC: Spin, decided 2026-12-03): a small cream cue ball under a dark "Spin" tag, showing the chosen strike point as an ink dot with a cream ring. Clicking it opens a cream card beside it, with a dark header and a close button, a 140 px cue ball with a shaded ring where the dot may go and a faint cross, and a dark Reset button. The open card takes the mouse: aiming and placing the cue ball wait until it closes, and a click off it closes it. (`Theme.Ui.Spin*`, `Theme.Colors.Spin*`)
- **Right:** the sunk-ball tray, with the controls column under it.
- **Bottom left:** the settings gear and, in test mode, the Test button.
- **Bottom center:** the lobby buttons while you're not at a table; at a table, in either view, your ability squares with your item bar under them. The top-down view shrinks the table a little to keep clear of them.

Touch targets stay at least 44 px, and everything fits a phone held sideways. Both are checked in the Mobile phase; until then the UI is built and tested on PC.

**Built so far:** cards, the font, dark boxes, control hints (on the kit, step 4d), accent buttons, the top bar's side cards, the timer, the sunk-ball tray and the Leave button (on the kit, step 4a), the lobby buttons, the gear and the Test button (on the kit, step 6a), the Shop, Settings and Abilities panels and the end screen (on the kit, steps 3b, 6b, 6c and 6d's look), your ability squares and bar, the other players' slots and bars inside their cards, the refusal badge and the Power Shot flame (on the kit, step 4c), the banner, and the gold "Turn" card over the shooter's head, with their name under "Turn". Item icons drawn in code (an orange flame, a gold burst, an icy snowflake, a glossy dark oil drop over a wide puddle, both edged in cream with a cream highlight on each, and a black pocket in a wood rim under a gold lid with a knob, the lid's gold matching the lid on the table), shown on the other players' small slots on the cards and on your own ability squares bottom center (see Item slots and Ability squares above), the lobby buttons and the Abilities panel. Still a placeholder until the GUI pass: the item's name shown big at the top center under the banner: the name in Luckiest Guy with its one-line description under it in `Theme.Font`, on a dark box with its icon, popping in and fading out. Placeholder item effects on the table until Phase 4: an icy blue ring and tint on a frozen ball, a dark glossy oil patch edged in cream, and a gold lid across a blocked pocket. **Not built yet:** the ring at players' feet, and the final item effects (flame trail, blast burst, screen shake).

## Effects

Stylized and chunky, never realistic:
- **Auras:** flame and energy auras made of a few big, soft particles in flat colors with a bright core.
- **Trails:** dashed trails behind fast-moving things.
- **Sparks:** small, short bursts of chunky sparks on impact.

Keep them short so the game stays readable, and keep particle counts low for phones. Custom particle and trail textures are assets, so ask before uploading any.

**Timings:**

| What | Rule |
| --- | --- |
| Feedback | Every input and hit answers within 100 ms: a sound, a click, a pressed button |
| UI motion (from Illegal Soccer) | Panels fade in 0.1 s and out 0.13 s, where they sit; what a panel covers cross-fades with it; tabs swap at once; hover glows show at once. A big moment is a 0.7 s sequence: 0.1 s line, 0.15 s flash in the side's color, 0.1 s settle, then the name typing on at about 0.03 s a letter. A full ability bar's rainbow scrolls about once a second |
| Hit stop | A 0.05–0.1 s hold on big moments only: the break, a winning 8, a blast. Default 0.06 s **(approve)**. It holds only the picture, never the physics, so every screen still shows the same shot |
| Screen shake | 2–10 px, about 0.2 s, fading out: 2–4 px for hard hits and rail bounces, up to 10 px for the break and the blast **(approve)** |
| Sparks and small pops | 0.2–0.3 s |
| Item name | About 3 s on screen, long enough to read its line, popping in and fading out (`Theme.Ui.ItemNameSeconds`) |
| Banners | 3 s for fouls and notices, 5 s for the result (`Config.Timers`) |

**Hit effects (built):** chunky gold and cream spark blocks with a thin ink edge on hard ball and rail hits (bigger and farther on the break), and a cream ring that pops out of a pocket, growing and fading in 0.25 s. Values in `Theme.Effects`.

**Big effects only for big moments:** the break, a winning 8, an item, a foul. A normal pot gets a small pop and its sound, nothing more.

## Never

Things that make a game look generic or AI-made:
- The default Roblox look: a grey baseplate, studs, the default sky, default fonts like Legacy, Arial or SourceSans, or unstyled Roblox buttons.
- Glossy buttons, bevels, strong gradients, drop shadows on everything, or see-through "glass" panels. The only gradients are the soft pastel ones on second-rank buttons; the only see-through UI is a control you can't use right now.
- Neon glow and bloom on everything, lens flares, or sparkles and stars as decoration.
- Purple-and-blue "gamer" gradients, or random rainbow colors from outside the palette. The one rainbow is a full ability bar's shimmer.
- Emoji or stock icons in the UI. Icons are drawn in code, in this style.
- Text straight over the world without a card, a dark box or a dark edge, more than one font family, or rounded corners.
- Photoreal textures, shiny materials or realistic wood grain next to flat painted color.
- Free models dropped in as they are, or props in perfect grids, in mirror symmetry, or all the same size.
- AI-made meshes or textures left as generated: mushy detail, melted edges, or garbled text or logos. Clean them up or make them again.
- Effects that hide the balls or the aim line, or more than a few big particles in one effect.

## Performance

Hold 30+ fps on a mid-range phone:
- Future lighting scales itself down on weaker devices.
- Merge static decoration where you can.
- Keep only a few lights casting shadows.
- Keep particle counts low.
