# Models guide

How we build every model in Pool!. There's no modeler. Claude builds each model from parts with a script. For shapes parts can't do well, Claude writes prompts for Studio's AI model and texture tools, and I run them. Every model follows `docs/STYLE.md`.

## The rules

- **Config is the source of truth.** Anything the game measures (the felt, cushions, pockets, balls, cue and pocket lid) gets its size from `Config.luau`, never from a model, and the physics never reads a model's shape. When Config's table, ball, pocket or cue numbers change, rebuild with the builder script and update this file in the same change.
- **Found by name.** The game finds parts by exact name, so the names below must match, including capitals.
- **Place models come from builder scripts.** Tables, with their seat markers, and the arena are built by scripts in `tools/`, like `BuildTable.luau`. Each one reads Config, rebuilds its model from scratch so running it twice gives the same result, keeps the parts the game owns (like `Felt` and the runtime `Balls`), and supports Undo: from the command bar a whole run is one undo step and a run that fails is undone at once; through the MCP, which keeps its own recording open, a run that fails removes what it made and leaves every table whole. The parts a run replaces stay where they are until the new ones are in, then only leave the place (Parent = nil, never Destroy, in edit mode): Destroy locks a part's parent, so Studio's undo can't bring it back. Claude runs them through the MCP's `execute_luau` in edit mode, then I save the place (Cmd+S). The place file isn't in git but the scripts are, so the place can always be rebuilt.
- **Spawned models come from game code.** Balls, the cue, the pocket lid and item effects are built at runtime by the game's own modules, like the balls and the cue today, so they live in git and the place holds no copy.
- **Organic shapes come from Studio's AI tools.** For plants and other shapes parts can't do well, Claude writes a prompt (see AI prompts below), I run it, and the result goes in `ServerStorage/Props` under the prompt's name. The arena builder copies props from there into place. They live only in the place file, so their prompts are kept here, so we can generate one again if it's lost. Never use these tools for anything the game measures.

## The look

`docs/STYLE.md`, applied to parts:

- SmoothPlastic with flat, warm colors everywhere. Detail comes from shape and color, not textured materials. No Glass, Foil, Metal, DiamondPlate or Ice. Neon only for small accents inside effects.
- Chunky shapes that read from straight above, since players aim from a top-down view.
- Wood as strips or planks in two or three close tones with dark seams between them, like the test floor and the table's rails.
- Rock and crystal low-poly: wedges and blocks at angles, flat colors, and a lighter tone on the faces that point up. Crystals in one saturated hue with a soft glow.
- Reuse the colors in `BuildTable.luau` and `Theme.luau`, so everything matches.
- **Content:** no alcohol: no bottles, taps, beer signs, wine glasses or drink names; the counter serves sodas, milkshakes and coffee. No guns or weapons. Illegal Soccer is a mood reference only: never copy its models, textures or art, and never name it or any other game in an AI prompt.

## Table

Built by `src/Server/TableBuilder.luau` from table params. `tools/BuildTable.luau` runs it from `Config.Table` in edit mode, and the physics test mode runs it live when a pocket slider moves, without changing the saved place. The tool builds the lodge's six tables where `src/Shared/TableLayout.luau` puts them (from `Config.Lodge`), making any that's missing and moving any that stands elsewhere.

The rails are slim: the whole table, cushions and wooden rails included, is about **18.2 × 10.2 studs** (about 1.1 studs on every side of the playing surface) and must stay within 20 × 12. Black plates cover the corner pockets, each with a round opening the pocket's size so a ball at the pocket's edge never shows sunk into the plate, the side pockets are set into the rails, the cushions are angled at each pocket mouth, and white diamonds sit on the rails: 6 on each long rail, every eighth of the length, and 3 on each end. The felt's top sits about **2.5 studs** above the floor, about an avatar's hip height.

| Name | What it is | Must have |
| --- | --- | --- |
| `Felt` | The playing surface | A single flat Part, exactly **16 × 8 studs** on top (its X axis along the length, Z across). Its top face is where the balls sit. Its center is the table's center. Any thickness |
| `Seats` | A Folder | The seat markers below. The builder makes it |
| `Balls` | A Folder | Made by the game at runtime; the builder keeps it |
| Anything else | Rails, pockets, body, legs, trim | Any names and any number of parts |

**Cushions:** the face the balls bounce off sits exactly on the felt's edges: 8 studs either side of the center along the length, and 4 studs either side across it. Rail tops stay no more than **0.8 studs** above the felt, because the cue is drawn just above them.

**Pockets:** 6 of them, measured from the felt's center at its top face (X along the length, Z across):

| Pocket | Center (X, Z) | Mouth |
| --- | --- | --- |
| 4 corners | (±8, ±4) | 0.68 studs, measured diagonally across the opening. The cushions on either side end **0.48 studs** from the corner along each edge |
| 2 sides | (0, ±4) | 0.71 studs. The cushions on either side end **0.355 studs** from the center of the side |

The cushion ends are the pockets' jaws. Inside the pocket, anything that looks like a hole works: a ball disappears once its center is over the opening.

**1v1 and 2v2 tables are the same size.** One builder serves both.

**Step 2b's look, a prototype on Table1 only** (built 2026-12-10, waiting on Daniel's OK; `TableBuilder.build(..., "prototype")`, `tools/BuildTable.luau`'s `PROTOTYPE` list, colors and sizes in `Theme.Table.Prototype`). Every part the physics or the HUD lines up with keeps today's outline: the felt, cushions, rails' footprint, pockets and plates. On top of that:
- each rail carries three painted planks (`Plank`) in close tones, with thin seams of darker wood (`#5C3420`) between them; on the long rails they stop 0.14 studs past the side pocket's hole, so the same darker wood rings it;
- the corner plates are that darker wood too, so only the pocket holes are black; the side pockets' cups under the rail are in shade (`#2A1810`), not black;
- a lighter head line across the felt at a quarter of its length from the head end (the break's cue ball sits on it), and a foot spot where the rack's apex sits (`Marking`, CanQuery off so clicks reach the felt);
- a deeper apron (1 stud under the felt's top) with a lighter trim band (`ApronTrim`), and square column legs (0.7 studs) on wider foot blocks (`LegFoot`), standing on the floor the builder finds below the table;
- a soft shadow on the floor (`FloorShadow`): two see-through layers, the inner inset 0.3 studs from the outline, the outer 0.3 studs past it.

The physics test mode's pocket sliders rebuild Table1 in today's look until the prototype is approved for every table.

## Seats

Players join a table with its "Join table" prompt, which the game makes. When the game starts, each player is moved to their seat's marker, facing the table.

- Each marker is **a single invisible Part**, named `A1`, `B1`, and on 2v2 tables also `A2` and `B2`, inside the table's `Seats` folder. They don't collide, so nobody trips on them.
- `A` seats go on one long side of the table (the felt's −Z side), `B` seats on the other. On 2v2 tables (`Mode` = `"2v2"`), A1 and A2 sit side by side along their long side, 3 studs either side of its middle, and so do B1 and B2.
- 4 × 3 studs, 0.2 thick, on the floor 7.1 studs from the table's center, just clear of the rails: where the platforms they replaced were. A player is placed standing on the marker's top.

## Cue

Built in code by `src/Client/Cue.luau`, on the shooter's screen only: a cylinder Part named `Cue`, `Config.Aim.CueLength` of the table length long (**9.6 studs**) and `CueThickness` of a ball's width thick (**0.22 studs**), drawn `CueHeight` ball radii (**0.88 studs**) above the felt.

## Balls

Built at runtime by the server in `src/Server/Balls.luau`: 16 balls named `Ball0` (the cue ball) to `Ball15`, `2 × Config.Table.BallRadius` across (**0.44 studs**), in the table's `Balls` folder. They're anchored and don't collide, query or touch; the game moves them.

- **One sphere each, no added parts:** a MeshPart made from `Theme.BallMesh` with `AssetService:CreateMeshPartAsync` (Box collision fidelity) the first time a table's balls are made, then copied for each ball, so the place keeps no copy. Each wears its texture (`Theme.BallTextures`, by id) and keeps its main color under it (`Theme.BallColors`: a stripe's band color), which shows while a texture loads. If the mesh can't load, Output warns once and the balls are plain colored spheres.
- **Colors,** flat and matte (SmoothPlastic), by id in `Theme.BallColors`: 1 and 9 yellow, 2 and 10 blue, 3 and 11 red, 4 and 12 violet (`#8C50C8`, lighter than the 8), 5 and 13 orange, 6 and 14 green (`#58B83A`, lighter than the felt), 7 and 15 brick brown (`#7A2E1C`); the 8 ink `#15130F`; the cue ball cream `#FEFAEA`, with dark tan (`#A8735C`) roll dots.
- **Where the paint sits** on each ball, in its own axes: a stripe's band round its Z axis, 1.4 radii wide (`BandWidth`); the two number circles on its ±X axis, the middle of the band, 1 radius across (`CircleDiameter`); the cue ball's dots on its ±Y axis.
- **The mesh:** `tools/BallTextures.py OUT mesh` writes `sphere.obj`, a sphere of radius 1 in 32 × 16 slices (960 triangles), its texture laid out once round the Y axis from pole to pole. It was brought in with Studio's Import 3D (Home → Import 3D, default settings) on 2026-11-17, which turned it half a turn round Y, so the script turns the textures to match (`IMPORT_TURN`). Importing a new mesh means checking that turn again with the test grid.
- **The textures:** `tools/BallTextures.py OUT --font FONT` makes all 16 (or `... 12 0` for some), 512 × 256 each, from Theme through `tools/BallLook.luau`, so Theme stays the one place the colors and sizes live. FONT is Roboto Condensed Bold, or Google Fonts' variable Roboto Condensed (free, Open Font License), kept out of git. After changing a ball color or size: run it, upload the changed PNGs (the Studio MCP's image upload from a server on 127.0.0.1 that serves only that folder), and put the new IDs in `Theme.BallTextures`. `... grid` makes the test grid, which labels each axis on a sphere to check how the mesh lays a texture out.
- **The ink edge,** made by each client in `src/Client/TableView.luau`, not by the server: a flat see-through part named like `Ball12Edge` in the table's client-only `Shadows` folder (anchored, no shadow, no collide, query or touch), with a `SurfaceGui` holding an ink ring. It moves with its ball the same way the ball's shadow does, and every frame turns to the camera, `EdgeRaise` radii in front of the ball's center, so it stays on the ball's outline and nothing on the ball covers it. Hidden while the ball is hidden or sinking. Not a `BillboardGui`: a billboard is drawn where its ball was a frame earlier, so it trails fast balls.
- **The rack:** `Balls.rack` places a fresh rack and turns each numbered ball so one number circle faces straight up, spun at random around the vertical. Only the parts turn; the physics never sees it. After a shot each screen keeps the turn its replay rolled the ball to.
- `TableSpace.setShown` hides a pocketed ball by making it see-through.

## Pocket lid

Built in code with the item effects while Pocket Block covers a pocket. It spans the pocket's mouth from jaw to jaw, where the Pockets table above puts the cushion ends, because the physics bounces balls off that line. Its top stays below the rail tops, so the cue still clears it. Plain and chunky, in a color that reads as "closed" against the black pocket.

## The arena

- A Folder named `Tables` in Workspace holding `Table1` to `Table6`. Each is a table model with an attribute **`Mode`** set to `"1v1"` (3 tables) or `"2v2"` (3 tables).
- `tools/BuildArena.luau` builds everything else into a Workspace folder named `Lodge`, all from parts (Shubhan chose "all from parts" on 2026-12-09: nothing uploaded, no Creator Store models, no AI meshes): one cozy lodge room with timber beams, a plank floor, lanterns that throw warm pools of light over each table, places to sit, the counter and the plants.
- The layout (`Config.Lodge`, worked out by `src/Shared/TableLayout.luau`): tables on a 30 × 26-stud grid, never rotated, in two rows of three on either side of a central aisle at z = 0: odd tables 1v1 south of it, even tables 2v2 north of it, so Table1 stays the physics test mode's 1v1. The grid holds 30 spots (5 columns × 6 rows); the first 6 are built, the rest stay free for later wings, which grow east and outward. Each table, its seats and its shooters need 26.2 × 17.2 studs.
- The first cut (2026-11-30): a plank floor 122 × 55 studs inside, its top at 0.1 (the felt's top 2.4 above it); the entrance and spawn area at the west end behind a low divider, both open on the aisle, the spawn 34 studs from the nearest table (outside every join prompt and banner range); a red runner along the aisle.
- The finished room (2026-12-10), all from parts in `tools/BuildArena.luau` (about 2,520 parts after the second pass, 9 lights), numbers in `Config.Lodge`, colors in the builder's palette:
  - `Walls`: one model per wall (`WallN`, `WallS`, `WallE`, `WallW`), 16 high. A dark backing shows in the seams between horizontal planks in three tones; below them, wainscoting (a dark baseboard, a red-brown panel with battens, a honey rail at 4 studs); a timber top plate; timber posts under each tie beam and in the corners. Windows 8 wide from 5 to 12 studs up, opposite each column of tables, either side of the aisle's end and either side of the door: honey frames, a cross of mullions and a warm pane 20% see-through, which glows with daylight and stops a player's camera at the wall (Roblox's camera passes anything more see-through or that doesn't collide). The entrance has timber posts and a lintel 10 up. Wedge gables above the end walls; the low divider has a honey cap.
  - `Overhead`, a Persistent model, so every client always has all of it: a gabled roof rising 9 studs to a ridge over the aisle, with boards in three tones, dark (about `#4A2A18`, so the room's top recedes), a ridge cap, exposed rafters every 4 studs, a ridge beam, purlins over each row of tables, and a truss on each pair of posts (tie beam, king post, two struts). And `Lanterns`: over every table a wooden bar on two rods from the purlin, two lanterns with small amber (`#FFC46A`) Neon panes, their bottoms 9.5 studs above the felt (`LampHeight`), and a `LightSpot` part under them, `LanternLightHeight` (5.5) over the felt, carrying the table's PointLight (`LanternBrightness` 6, `LanternRange` 11, shadows on): low, short and bright, so it fades out past the rails. Lantern parts don't collide, so a player's camera passes them. **Client/TopDownView hides all of Overhead on your own screen while the top-down view is on** (shot camera included), since the camera sits above it; its lights still shine and the hidden roof still shades the room, so the light doesn't change between views.
  - `Props`: the counter along the south wall of the spawn area (a coffee machine, a milkshake mixer, sodas in lidded cups with straws, shakes, a cake stand, a back shelf of mugs and plates, two pendant lights, four stools); the stone fireplace on the north wall with three logs, five Neon flames about the firebox's width and a warm PointLight, a mantel, the chimney running on up past the tie beam and out through the roof with a cap, a couch and two armchairs on a rug, and a low table; bookshelves, framed landscape paintings, low-poly potted plants (tilted leaf blocks, lighter on top), benches, planters on the divider, rugs at the spawn and the door. The two pendants (`PendantBrightness`, `PendantRange`) and the fire (`FireBrightness`, `FireRange`) each leave their own pool. The stools', couch's and armchairs' cushions are Seats; the benches beside the tables are plain parts, so nobody is stuck seated within reach of a join prompt.
  - **No mirror symmetry** (second pass, 2026-12-10): each long wall rolls its own mix per space, never the same thing twice running: a bench of its own length (3.5 to 7) and style (two-slat back, low back, or backless with a cushion) set off-centre with a painting of its own size and height, or a bench beside a plant, or a plant. Frames come in three woods; pots in four glazes (terracotta, cream, slate green, dark clay) with their own proportions and turn. Planters on the divider are spaced differently each side, and the spawn's plants and west-wall paintings don't match across the door. Three `BigPlant`s, 3.3 to 3.8 tall (a squat pot and tiers of long leaf blades, lighter on top, narrow enough for the 2.2-stud wall band): at the aisle's west end beside the opening, at its east end beside the painting (a bookshelf on the other side), and in the south-east corner.
  - `Outside`: painted ground over the baseplate (the Baseplate stays, untouched and covered; no script uses it): `Grass` in `#4E6B34` everywhere, a darker band (`GroundBand`) out at the tree line and a lighter `#5C7A3C` clearing (`GroundClear`) round the lodge, each a few thin slabs at small turns so their edges are ragged; a worn path in three legs from the porch. The porch has its doors swung open and a railing (`PorchRailing`, `PorchRailHeight` 3) round its three open sides with a gap onto the path. Faceted low-poly pines (each tier four wedges round the trunk, so every side shows a crease; each tier turned 45°, the top lighter): five of clearly different heights 15 to 40 studs past the porch (`PineNear`, `PineFar`), the first thing a new player sees through the door; more past the windows; a loose ring of big ones 95 to 140 studs out; and 18 faceted `Hills` 250 to 310 studs out, so the horizon never shows bare ground.
  - The SpawnLocation is laid flat on its rug (12 × 0.1 × 12, no side face showing) in muted rust with its stock decal hidden; the spawn rug is dark rust and umber with a thin tan line round the pad, and the aisle runner (`AisleWidth` 4.2) dark rust `#6A2E1E` with thin tan stripes. Floor pieces never use side red or gold (`docs/STYLE.md`). The two old lamps went to `ServerStorage.RetiredLamps` (kept, not deleted).
  - The build checks, before changing the place, that props stay out of every table's reach, the aisle and the way in, that beside the tables they stay within `WallPropDepth` (2.2) of a wall so the walkway stays at least 3.8 wide, and that nothing outside Overhead stands over a table.
- Camera clearance, measured 2026-12-10 in an 812 × 663 Play window: the top-down camera sits 52.2 studs above the felt on your turn and 65.3 while it isn't (higher in narrower windows); the cinematic shot camera's wide break frame sits 17 above the felt, and a shot's low frame 10.7 above it. No ceiling clears the top-down view, which is why Overhead hides locally; the walls' tops (16) and the roof never enter the top-down view's cone.
- Mostly warm reds, oranges and browns, with some green from the plants. The felt stays the strongest color in the room.
- One lodge room, 24 players per server. Leave room around each table for its seats and for people to walk past and watch. Voices fade with distance, so spread the tables out enough that each one has its own conversation.
- The builders don't make signs over the tables, arrows, buttons, screens or item effects; the game makes those.

## The rooftop (2026-12-12, waiting on Daniel's OK)

The tables stay where `Config.Lodge` and `TableLayout` put them; the lodge comes out of the place and the rooftop goes round them. All from parts, like the lodge: nothing uploaded, no Creator Store models, no AI meshes.

- **The deck,** `tools/BuildRooftop.luau` into a Workspace folder named `Rooftop`, stored in the place: the room's rectangle plus `Config.Rooftop`'s margins (`CityLayout.deck()`, about 184 × 103 studs), a plank deck with a stone court under the tables, the edge (fascia, a soft glow strip, posts every 8 studs, glass panes, a brass handrail, and an invisible guard `RailGuardHeight` tall), the elevator lobby and spawn on the north side, a sunset terrace to the west, lounges to the north and south, the bar to the east, and a warm light over each table (`TableLight*`). It stages and checks everything before installing (props never on a table's area, the spawn or the deck's edge) and rolls back on any failure. The first run moves `Lodge` and the `Baseplate` into `ServerStorage.RetiredLodge` and saves the lodge's lighting there; `RESTORE = true` brings them back. Colors in `Theme.Rooftop`, the sky and sun in `Theme.Sunset`.
- **The city and the tower,** built on each screen by `Client/City.luau` from `Shared/CityLayout.luau`, never stored in the place (it streams). Seeded, so every screen and every run builds the same city. Tiers by distance from the tower: near (to `NearRadius`, 560) with detailed buildings in five styles (glass with fins, office and residential with window ribbons and balconies, stepped art deco with spires, round towers), streets with centre lines, crosswalks, sidewalks and streetlights; mid (to 1,500) as boxes with setbacks and bands; far (to 3,200) and a coarser horizon ring (to 6,000) as one or two boxes each, sitting off their lots' centres with an open avenue every 5th row, carried by the haze. Four hand-placed landmarks give the skyline its shape. Toward the sunset every top stays under the sun as seen from the deck, each at its own share of that limit, so the sun sets over a ragged skyline. Built off screen as about 10,000 anchored parts, then merged into about 385 unions (`GeometryService:UnionAsync`), one per square of `MergeCell` studs, kind (matte or Neon) and tier, nearest first; about 1,500 parts stay loose: the beacons (they blink) and the horizon past `MergeLimit`. Ready about 10 s after joining in Studio. None of it collides, takes queries or touches.
- **Life,** `Client/CityLife.luau`: cars on the road graph, parked cars, three flocks of birds, a plane, blinking beacons, all on each screen and moved together once a frame.
- **Distance and flicker:** Roblox stops drawing a part once its nearest point is past the graphics level's reach (measured 2026-12-12: about 500 studs at level 1, 1,200 at level 3, 1,500+ from level 5), and moves that reach with the frame rate, so a city of plain parts popped in and out at its edge. Each union also holds a small hidden block inside the tower's top, so its bounds reach the deck and it's drawn at every level: the city to about 1,800 studs out shows even at the lowest setting. A union can't span more than 2,048 studs, which sets `MergeReach`. No two surfaces share a plane anywhere: the ground is edge-to-edge slabs (asphalt inside the street grid, the sidewalks raised on it), road paint stands `PaintHeight` proud, the layout drops horizon lots that overlap far buildings (tested), the court is tiles with real gaps, and the tables' markings, pocket discs, diamonds and floor shadow stand clear of what's under them (`MARK_RAISE`, `SHADOW_*` in TableBuilder). A face audit (every block pair with same-facing faces within 0.02 studs) found none left. Neither EditableMesh (a game setting, off) nor mesh offsets help: culling follows a mesh's own bounds.
- **Flicker's root cause (2026-12-13):** with no shared planes left, the shimmer that remained while the camera moved was geometric aliasing: facade lines (glass bands, fins, window ribbons, balcony slabs, piers, road centre lines, street-light poles) thinner than a pixel from the deck, which a moving camera catches on some frames and misses on others, and, with Christmas, thin snow on ledges and bands. Measured with frame-by-frame toggle maps at a slow, steady camera move (`PoolHangout-Validation/flicker-20261213`): about 30% fewer pixels toggling at the highest graphics level, 19% at level 4. Every such line is now at least `FeaturePixels` (2) pixels wide as seen from the deck (`City.feature`, sized by its distance), spaced so the gaps stay at least as wide, and Christmas puts no snow on facade bands, fins or brass. What still changes frame to frame is real: near parallax, the cars, and Roblox's terrain clouds, which update in steps. Shadows: only the tower casts them; the rest of the city doesn't (its shadow triangles were 1.2 M of about 1.5 M a frame for no visible difference from the deck). Unions merge with `MergeWorkers` (8) running at once: 16 s with one, 8 s with eight.
- **The city overhaul (2026-12-14, waiting on Daniel's OK):** the buildings near the opening's flight and the deck get full facades (`Client/Facade`), and the streets the flight passes low over get a street kit (`Client/Street`); cars have wheels, a glass cabin, bumpers and lights (`Client/CityLife`). Detail thinner than `Config.City.FinePixels` on screen sits in "Fine" folders that `Client/CityLOD` shows only within reach of the building's box; measuring to a bounding sphere showed a tall glass tower's 0.35-stud mullions from 330 studs and brought the level-4 flicker back (24,527 toggles against 16,511; 16,711 with the box). Deck seams and grout are soft (Theme), since dark butt joints seen edge-on from eye height toggled. Snowbanks are wedges built in a right-handed frame: a mirrored `CFrame.fromMatrix` turns cylinders into slivers. A winter-sunset skybox is ready (`tools/SkyBox.js`; Roblox's faces: Lf is +X, Rt is -X, Up is turned and mirrored) for `Theme.Winter.Skybox` once Daniel approves the upload. Evidence: `PoolHangout-Validation/overhaul-20261213`.
- **Christmas** (`Client/Season`, waiting on Daniel's OK): everything seasonal is made on each screen, never stored in the place, and taken away whole on a switch. `Client/WinterKit` makes the pieces (snow on a part's top, evergreens, the deck's fir, presents, wreaths, garlands); `Client/ChristmasDeck` dresses the deck (snow on furniture tops, never over the court; banks along the railing; the fir by the spawn with an invisible collider; garlands and lights); `Client/ChristmasCity` adds snow to the city's parts before they merge, street trees from `Shared/ChristmasLayout` (tested clear of roads and buildings), roof bulbs and lit windows; `Client/Snowfall` the falling snow.

## The premium environment (2026-12-27, waiting on Daniel's OK)

`Client/PremiumLook` (started by `Client/Season`, so the light stack stays one owner) dresses the place on each screen; the place file and every builder stay as they are, and switching to Standard puts back each property it saved.

- **Restyling** goes by name: a table's `Felt`, `Cushion`, `Rail`, `Plank`, `Body`/`ApronTrim`, `CornerPlate`, `SidePocket` and `Diamond` (diamonds shrink and thin, their foot where it was); a Rooftop model's parts by `Theme.Premium.Parts[model][part]` (a material, a colour or `Colors` picked by position so neighbours differ, optional `Transparency` and `Fire`). Unions get `UsePartColor`. Parts that stream in later get it too.
- **Added parts** go in `Workspace.PremiumLook.<TableName>`, all anchored with CanCollide, CanQuery and CanTouch off: apron boards and beads, turned legs, shadow layers and an invisible light housing (corner castings too, with `Casting.Enabled`). They sit outside the rails, under the felt or on the corner blocks, never over the playing surface or a pocket. The block legs, `LegFoot` and `FloorShadow` are hidden (Transparency only); the legs keep colliding.
- **Not touched:** the felt's size and place, cushions, pockets' capture geometry, rails' collision, balls, seats, prompts, signs and floor markings. The physics never reads parts (it runs on `Config` numbers), so none of this can change a shot.
- **The top-down view** hides `PremiumLook.overhead()` like the lodge's overhead.
- **Cost** (2026-12-27, the solo Play client): 697 instances and 672 parts added, 12 shadow-casting SurfaceLights in place of 12 shadowless PointLights, texture memory 60.3 → 72.7 MB (the textured materials). Switching looks on one screen: render CPU 8.1 against 8.4 ms (noise), GPU 1.69 against 1.57 ms; see `PoolHangout-Validation/env-20261227/perf.txt`.

## AI prompts

For shapes parts can't do well: plants, leaves, and rounded or organic props. Claude writes each prompt as a block I can paste:

- **Name:** what it's called in `ServerStorage/Props`, like `FernPot`.
- **Prompt:** what it is, then the look: low-poly and chunky, stylized, not realistic, with flat, matte, hand-painted colors, no shine and the warm palette.
- **Size:** in studs, for the tool's bounding box.
- **Budget:** a triangle limit if the tool asks for one, about 2,000 for a small prop, so phones hold 30 fps.

For the texture tool, the same look words: "flat, matte, hand-painted colors, no shine, no realistic texture".

Example:

> **Name:** `FernPot` · **Size:** 3 × 4 × 3 studs · **Budget:** 2,000 triangles
>
> A potted fern for a warm wooden lodge. Low-poly and chunky, stylized, not realistic. Flat, matte, hand-painted colors with no shine: leaves in two or three close greens, a terracotta pot. One piece.

Before a prop is used, check that it's the right size, matte, anchored and within its triangle budget. The arena's prompt list gets added here in Phase 4.

## For every model

- Anchored, with no scripts inside. Builder scripts live in `tools/`.
- Light enough for phones: keep part counts low and merge static decoration where you can, avoid lots of transparent parts, and keep lights few, with only a few casting shadows. The game has to hold 30 fps on a mid-range phone.
- After a builder runs or a prop goes in, Claude reminds me to save the place (Cmd+S).
