# Architecture

How the code fits together. Follow it. If something here is wrong or gets in the way, propose the change, and update this file once I agree.

## Principles

1. **The server is the referee.** It owns every table's state, seats, turns, clocks, the shot simulation and rule decisions. Clients send intents ("shoot this way with this power") and draw what the server says happened.
2. **Pure core.** Ball physics (`src/Shared/Physics/`) and 8-ball rules (`src/Shared/Rules/`) are plain Luau with no Roblox APIs. Plain tables and numbers go in and come out, and Lune tests cover them.
3. **Same simulation everywhere.** The server simulates each shot for the rules. Clients run the same deterministic simulation from the same inputs to animate it, then snap to the server's final positions. No Roblox physics touches the balls.
4. **One config.** All tuning lives in `src/Shared/Config.luau` as plain numbers, strings and booleans, so Lune can load it too. Colors, fonts and UI sizes go in `src/Shared/Theme.luau`, in the look `docs/STYLE.md` describes.
5. **Code finds the world by name.** Tables in the place follow the place contract below.

## Modules (planned; create each when a task needs it)

| File (under `src/`) | Job |
| --- | --- |
| `Shared/Config.luau` | Every tuning number |
| `Shared/Theme.luau` | Colors, fonts, UI sizes |
| `Shared/Remotes.luau` | Creates (server) or finds (client) every remote. Remote names appear nowhere else |
| `Shared/TableSpace.luau` | World ↔ table space, from a table's `Felt` |
| `Shared/CityLayout.luau` | Pure and seeded (`Config.City.Seed`): the rooftop deck's rectangle, the street level, the plaza, every building (near, mid, far and horizon tiers, footprints, heights, style, setbacks; tops toward the sunset kept under the sun as seen from the deck) and the road graph the cars drive. Tested in Lune (`tests/citylayout.spec.luau`) |
| `Shared/Physics/Geometry.luau` | Rails, pockets, head line, foot spot and rack positions, from Config |
| `Shared/Physics/Simulate.luau` | A stepper: start it from balls, a shot, the item effects and params (Config by default), advance it N steps at a time, read the `ShotResult` when done. `run()` does it all at once for tests |
| `Shared/Physics/Preview.luau` | Where the cue ball first touches a ball, rail or pocket, for the aim indicator, and after a hit, which way each ball goes and with what share of the speed. Same contacts and hit rule as Simulate, solved exactly, with frozen balls and pocket lids as walls |
| `Shared/Seat.luau` | Who sits in a seat: a player, or Coach's character model. Its name, character and avatar id either way |
| `Shared/Rules/ShotPicker.luau` | Shots for bots: Coach's easiest clear pot (ghost ball aimed at the middle of the pocket's mouth, power from the distances and the steady slowdown, a small random aim error, and with ball in hand the cue ball straight behind its best pot), and the legal targets the whole-game test bots use. Pure, so Lune tests it in `tests/games.spec.luau`, where Coach plays Coach |
| `Shared/ShotStance.luau` | Where the shooter stands (behind the cue ball, `Stance.Side` to the left of the shot's line, facing along it) and the point they face, whether that's over the table, keeping a spot off the table `Stance.Clear` from its edge, where they step off to, and one frame of gliding. Pure, so Lune tests it |
| `Shared/Pull.luau` | The slingshot pull's power: how far the pointer has moved from where it pressed, straight back toward the stick. Forward lowers it to 0, sideways does nothing. Pure, so Lune tests it |
| `Shared/Items.luau` | A game's items as plain tables: slots, each player's item bar, active effects, and what each side targeted last. Adds bar points, awards items, checks every item rule and builds the simulation's `effects`. Pure, so Lune tests it (see Items) |
| `Shared/Rules/EightBall.luau` | New game, resolve a shot, timeouts, forfeits, per-player game stats |
| `Shared/Rules/TableFlow.luau` | How a table runs, by seat number: seat names, sides and counts, turn order, who shoots for a seat whose player left, joining and the countdown's token, every shot-request check, and what a shot leaves behind (the next seat, ball in hand, the 8 and the cue ball put back). `TableService` and `Match` call it and keep the players, remotes, timers and ball parts. Tested in `tests/tableflow.spec.luau`, in `tests/games.spec.luau`, where seeded bots play whole 1v1 and 2v2 games through it with `Simulate` and `EightBall`, and in `tests/flow.spec.luau`, which runs `Match`'s turn, timeout and item calls in `Match`'s order through scripted turns (keep its `startTurn`, `shot` and `timeOut` in step with `Match`) |
| `Server/Main.server.luau` | Starts the services |
| `Server/RooftopGuard.luau` | Out-of-bounds recovery: every `RecoverCheckSeconds`, any character below the deck by `FallRecoverDepth` or past its edge by `EdgeRecoverDistance` goes back to the spawn |
| `Server/PlayerData.luau` | Each player's saved record: loads it on join (tries 3 times), sends their settings (`PlayerDataLoaded`), takes their changes (`SaveSettings`, cleaned and rate-limited), and saves what changed every 2 minutes, when they leave and at shutdown. The only place that calls DataStores. If a load fails it never saves over that record |
| `Shared/SaveData.luau` | The record's shape, defaults, `cleanSettings` and `migrate`: pure, tested in Lune |
| `Server/TableService.luau` | Finds tables, runs their Join prompts, countdowns and signs, moves players to their seats, starts and resets games, and hides Roblox's name tags for everyone joined or playing, and Coach |
| `Server/Balls.luau` | Each table's ball parts (copies of the sphere mesh, each wearing its texture), where its balls rest, a fresh rack turned so each ball shows a number up, and playing a shot on them: simulate in slices, `ShotStarted`, wait out the replay. Games and the test mode both shoot through it |
| `Server/Match.luau` | One game: seats, turn order, shot clock, ball in hand, items (through `Items.luau`), leaving and takeovers (every way of leaving goes through its `vacate` and `Shared/Rules/Leaving.luau`), end-screen data |
| `Shared/Rules/Leaving.luau` | GAME_SPEC's leaving rules, pure: each seat "in", "left" (Leave), "open" (left the server or timed out too often, takeable, the game waits on its turn) or "gone" (wait over, still takeable), who shoots for a seat, when that decides the game or resets the table, the seat a taker gets, timeouts in a row. Tested in `tests/leaving.spec.luau` |
| `Shared/BallSync.luau` | Which ball messages a screen applies: only numbers newer than the last it applied at that table, so an old replay never draws over a newer rack. Tested in `tests/ballsync.spec.luau` |
| `Server/Progression.luau` | Coins, the ability collection and loadouts (docs/PROGRESSION.md): pays each decided game once (`Match.onFinished`, `Rewards`), equips, unlocks and rolls through `Ledger`, gives `Match` each player's loadout (`Match.setLoadouts`), checks `PolicyService` for random unlocks, and sends `ProgressState` and `ProgressResult` |
| `Shared/Progress/*.luau` | Pure and tested (`tests/progress.spec.luau`): `Abilities` (the catalog), `Loadout` (checks and cleaning), `Unlock` (odds, rolls, prices), `Rewards` (Coins per game, anti-farming), `Ledger` (every change to a record, once per transaction id) |
| `Client/Progress.luau` | The player's progression as last sent, change and result listeners, and the requests; holds a new state back while an unlock's reveal plays |
| `Client/AbilitiesPanel.luau` | The collection (Z): Coins, the loadout's squares, filters and every ability with Equip, Unequip, Unlock in Shop or Coming soon |
| `Client/AbilityShop.luau` | The shop's Abilities tab: the random unlock with its odds, and direct unlocks |
| `Client/AbilityReveal.luau` | The unlock reveal on `RewardReveal`: capsule, rarity glow, the ability, NEW! or the refund |
| `Client/RewardReveal.luau` | The shared reward reveal (abilities and boxes): overlay, scrim, Skip, Reduced motion, step timing, sound and the final card. It only shows a result the server decided |
| `Server/Cosmetics.luau` | Cosmetics (docs/PROGRESSION.md): equipping, buying (daily and direct), boxes (buy, open, one earned every few paid games), new marks, emotes; shows each player's choices as `Cosmetic_<kind>` attributes on their Player; the Studio-only dev tools. Every change goes through `Ledger` with the client's request id |
| `Server/TestStore.luau` | An in-memory DataStore (pure) for Studio (`Config.Debug.TestStore`) and the save tests: copies, forced failures, a store that's down |
| `Shared/Progress/Cosmetics.luau`, `Boxes.luau`, `DailyShop.luau` | The cosmetic catalog and defaults, each box's pool and odds and picks, and the day's offers from the UTC day. Pure, tested in `tests/cosmetics.spec.luau` |
| `Client/CosmeticStore.luau` | This player's cosmetics as last sent, and the requests (each buy or open with a fresh request id); holds a new state back while a box opens |
| `Client/CosmeticLooks.luau` | Cosmetics in play: each table's cue in its shooter's colors (never touching `Cue.luau`), your ball set's edges, shot trails, victories and emotes (G) |
| `Client/CharacterPose.luau` | Plays a pose (`Theme.Cosmetics.Poses`) on an R6 character's joints and restores them |
| `Client/InventoryPanel.luau` | The Inventory (B): kind tabs, rarity filter, owned and locked items, NEW marks, a 3D preview and Equip |
| `Client/CosmeticShop.luau` | The shop's Daily Shop, Boxes and Cosmetics tabs, each buy asking first |
| `Client/BoxReveal.luau`, `BoxModel.luau` | Opening a box in a ViewportFrame on `RewardReveal`, and the box built from parts with its hinged lid |
| `Client/CosmeticIcons.luau`, `CosmeticPreview.luau` | Code-drawn 2D icons and small 3D models of each cosmetic, made from its look |
| `Server/PhysicsTest.luau` | Physics test mode on Table1 (Studio, or the owner in a published server): rack and test shots while no game is on, and the sliders |
| `Server/TableBuilder.luau` | Builds a greybox table's cushions, rails, plates, pockets, body and legs around its `Felt`, from table params. `tools/BuildTable.luau` runs it in edit mode from Config; the test mode runs it live when a pocket slider moves |
| `Client/Main.local.luau` | Starts the controllers |
| `Client/TableView.luau` | Replays shots on the ball parts, plays their sounds, draws the balls' shadows and their camera-facing ink edges, and starts the shooter's shot before the server's copy arrives |
| `Client/GameEvents.luau` | Display-only events (cue strike, hits, pockets, fouls, turns, results, rewards) from the replay and the server's messages, for effects, sounds and UI to listen to (docs/GAME_EVENTS.md) |
| `Client/ShotController.luau` | The shot controls: F and when the view turns on and off, placing the cue ball, aim, pocket call, using items (keys 1 and 2, slot taps, picking a target), the pull for power, the cue's strike and follow-through. The three modules below draw what it decides |
| `Client/TopDownView.luau` | The top-down camera: framing the table between the HUD's reserves, close in on your turn and `WatchingHeight` farther out when it isn't, easing over `EaseSeconds` into the view, between heights and back out to the normal camera behind your character, and turning it to face the table from a seat. While a shot runs on its table (`TableView.isBusy`), the shot camera (`Config.Camera.Shot`) can take over inside the view: "cinematic" (the default) swings down low (`Pitch` 36°, `FieldOfView` 42) behind the shot, the table turning on screen only as the camera tilts (`TurnShare`), facing from its first frame the way the cue ball starts rolling (`TableView.currentShot`, so the swing never turns halfway), while the shot plays in slow motion (`TableView.slowMotion`: `SlowRate` of normal speed for `SlowHold`, easing back over `SlowRamp`; display only, and `Balls.shoot` waits the time it costs, `ShotCamera.slowMotionDebt`, before sending the result, so no screen is cut off), and follows the balls with `Shared/ShotCamera` (its distance fitted along that heading in true perspective, so the frame's near edge fits too, and the break's whole-table frame may pull back past `MaxDistance`), staying clear of the room: inside the lodge's walls (`TableLayout.room`, `WallMargin`) when the lodge is in the place, and in front of anything solid in `Workspace.Rooftop` or `Workspace.Lodge` between the felt and the camera; "reduced" shows one fixed angled view from your side; "classic" stays above. Its eases in and out keep aiming at the felt the whole way, so the table never leaves the screen mid-swing, and it holds `EndHoldSeconds` on the result before swinging back up. A moving ball close to a pocket leans the frame toward it (`PocketLeanDistance`, `PocketLeanWeight`), anyone standing at the table is hidden during the shot (`NearTableHide`) and anyone else in the way faded, and the next turn's cue, aim indicator, power meter, spin ball and control hints wait (`AimIndicator.setPaused`, `Hints.setPaused`, `PowerMeter.setPaused` for the meter and the spin ball, the cue's `LocalTransparencyModifier`) until the swing back up is at least `ControlsPitch` down. Each player picks the mode on the settings page (Shot camera, saved in `SaveData.Settings.shotCamera` with `shotCameraChosen`, default `Config.Settings.ShotCamera`, Cinematic); until a player chooses, the default applies whatever was saved before, so a later default change reaches them but a choice is never overridden. A tester's K (PhysicsTestPanel) steps the same setting. The shot camera keeps clear of the HUD's reserves, holds at least `MinHoldSeconds`, and fades characters between it and the action on this screen only (`ShotPose.setObstructing`, `LocalTransparencyModifier`). **Camera ownership (2026-12-12):** one table view at a time owns the camera (`owner`); a view that loses it stops easing and never hands the camera back, so an old view finishing can't set Custom under a new one. The way back to the normal view eases to a target pulled in front of the deck, roof or walls (`Config.Camera.NormalClearance`), so looking up before F never parks the camera under the floor. While a view holds the camera the mouse is kept free every frame, so Shift Lock can't lock the cursor mid-aim; Shift Lock itself is never switched (a LocalScript can't change `DevEnableMouseLock`), so it is as the player left it once the view hands back. Eases use smootherstep |
| `Shared/ShotCamera.luau` | Pure framing for the shot camera, tested in Lune: from the balls as drawn each frame, which move, which were just hit or just sank, the weighted middle and size to keep in frame (never tighter than a minimum, never past the table, the whole table on the break), the camera's distance to fit it, and capped smooth easing. Display only |
| `Client/ActiveTable.luau` | Which table the shot controls and HUD follow: the one you're playing at, else the one you joined, else the nearest. `Main` rebuilds the shot controls and switches the HUD when it changes; replays, sounds, the Turn arrow, the end screen and the pose work on every table |
| `Client/Spin.luau` | This player's chosen spin contact point (top, side, in ball radii, held inside `Config.Spin.MaxOffset`), with change listeners. ShotController sends it with the shot and resets it when the server starts that shot |
| `Client/SpinSelector.luau` | The spin selector on the power meter's screen: the small cue ball under a "Spin" tag over the meter, and the card it opens (a large ball with a dot to drag, Reset, a close button) over a clear click-catcher that keeps clicks off the table and closes it. `isOpen()` tells ShotController to hold the aim and a held cue ball while it's open. Shows, hides and scales with the meter; mouse only until the Mobile phase |
| `Client/Stance.luau` | On your turn in the view, glides your character to stand `Stance.Distance` behind the cue ball, facing it, on top of the table when needed, and off the table again after |
| `Client/ShotPose.luau` | In the top-down view (`setTopDown`, from `Main`), hides this screen's own character whole the whole time the view is open, and any other character whole while its root is over a table, face and accessories included, never part by part. On every screen, poses each table's shooter (R6 joint offsets, no animation asset) once they stand still, turns off the shooter's shadow (giving each part its own back after), and draws a shooter on top of the table see-through |
| `Client/AimIndicator.luau` | The aim indicator (the line, circle and dot, and the cue ball's and hit ball's lines), the faint ring with ball in hand, the called pocket's ring and, with Blast Ball on, the blast's reach round the ball the cue ball will hit, drawn on the screen. On your own turn (`setFirstBallRule`, set by Hud from `EightBall.legalFirstBall`), a predicted first ball that isn't legal eases the line, circle and dot to `Theme.Colors.AimWrong` and shows a "Wrong ball" tag under the circle; guidance only, the server still decides the foul |
| `Client/OwnBalls.luau` | Your balls on your screen only: a thin soft-green ring on the felt round each ball your side is trying to sink (`EightBall.isYours`), from each turn message through Hud; none on an open table, for watchers or once the game ends. Each ring follows its ball and hides as it drops |
| `Client/FeetRings.luau` | Everyone playing a game, on every screen: a flat ring on the floor round their feet in their side's color (Kit Red for A, Kit Blue for B), from each table's turn messages; cleared when its game ends, hidden while a character stands over a table |
| `Client/City.luau` | Builds the city on each screen once the deck (`Workspace.Rooftop`) has streamed in, into `Workspace.City` (Tower, Ground, Near, Mid, Far, Horizon), a few hundred anchored, non-colliding, non-querying parts a frame (`Config.City.BuildPerFrame`) off screen, from `Shared/CityLayout`, then merges them into unions with `GeometryService:UnionAsync`, each holding a hidden block inside the tower's top so it's drawn at every graphics level (`MergeCell`, `MergeReach`, `MergeLimit`). Beacons stay parts for CityLife. On the client because the place streams (StreamingEnabled) and a city stored in it would stream out past a few hundred studs; it costs the server and the network nothing. Sets `Ready`, `Parts` and `Merged` on the folder when done |
| `Client/CityLife.luau` | The city's movement, all on this screen and visual only: cars following `CityLayout.roads()` lane by lane (far ones updated every `CarFarUpdateEvery` frames), parked cars, flocks of birds circling the tower clear of the deck, a plane crossing far out, blinking roof beacons; one Heartbeat connection moving everything with `BulkMoveTo` |
| `Client/Season.luau` | The season on this screen (`Config.Season.Theme`, or Workspace's "Season" attribute in a test): starts the city, applies `Theme.Winter`'s light and sky for Christmas and puts back what it found when switched, starts and stops `ChristmasDeck`, `ChristmasCity` and `Snowfall`; `setTableView` stops the snow while a table's view is open |
| `Client/WinterKit.luau` | Christmas pieces made from parts: snow on a part's top, evergreens, the deck's fir (`fir`), presents, wreaths, garlands |
| `Client/ChristmasDeck.luau` | Dresses the deck for Christmas on this screen (snow, the fir and its presents, lights, garlands); `stop` takes it all away and puts the cushions' colors back |
| `Client/ChristmasCity.luau` | The city's Christmas layer: snow on its parts before they merge, street and rooftop trees, roof bulbs, steam |
| `Shared/CityDetail.luau` | Pure: which buildings get full facades (`facades()`, the near ones in the opening's view and the deck's) and the street segments the opening's flight passes low over (`corridor()`), from `CityLayout` and `Shared/IntroPath`. Tested in Lune (`tests/citydetail.spec.luau`) |
| `Client/Facade.luau` | Full facades for `CityDetail.facades()`'s buildings: brick, stone, glass curtain walls, round towers with fins, storefronts with doors and lit interiors at street level. Fine pieces go in "Fine" folders that `CityLOD` shows only up close |
| `Client/Street.luau` | The street kit along `CityDetail.corridor()`: lane paint, crossings, kerbs, traffic signals, lamps, benches, bus shelters, bare trees, manholes, wheel tracks and slush, snowbanks, and with Christmas, wreaths and bulb strings (`Config.Street`, `Theme.Street`) |
| `Client/CityLOD.luau` | Shows a "Fine" folder's parts only while the camera is within its Reach of the folder's box (Center, Half), and hides them past `FineHysteresis` × Reach, checked every `FineCheckSeconds`; Reach comes from the thinnest piece at `FinePixels` on screen, so nothing under a pixel or two is drawn |
| `Client/Snowfall.luau` | Falling snow in three particle layers that follow the camera, thinned at low graphics levels |
| `Client/Intro.luau` | The opening (GAME_SPEC: The arena): loading screen tied to `Workspace.City`'s Progress and Ready, the flight along `Shared/IntroPath`, the title and Play, then the hand-back. Started first by `Main`. **It owns the camera until Play**, set every frame after Roblox's camera, with the game's keys (F, Space, 1, 2, Z X C V, E, Shift) sunk at `ContextActionService` priority 3000, the PlayerModule's controls off, `ProximityPromptService` off and every other ScreenGui hidden (each put back as its owner last set it), so no table view, shot camera or Shift Lock can take the camera mid-flight. `Intro.active`, `Intro.onDone` |
| `Shared/IntroPath.luau` | Pure: the flight's camera position and look target at any second, a Catmull-Rom curve through `Config.Intro.Keys` eased at both ends, and its clearance from every building and the tower (tested: at least `Config.Intro.Clearance`) |
| `Client/Cue.luau` | The cue stick, a Part only the shooter's screen sees, and laying it along the aim |
| `Client/Hud.luau` | Starts the HUD's parts below, shows them in the top-down view, and "TEST MODE"; your ability squares (`ItemSlots`: what they hold from `ItemsChanged`, picking, dimming and the refusal from `ShotController` every frame through `setSlots`, and clicks back to it through `onSlotPress`), an item's name shown big as it's used at your table (`ItemName`), and in the lobby its buttons (`LobbyButtons`) and the Abilities panel (`AbilitiesPanel`); `LeaveButton` tells all three whether you're at a table |
| `Client/ShotClock.luau` | The shot clock between the top bar's cards, counting to the server's clock end time, with a coral border pulsing for the last few seconds and whose turn it is under it (from `Hud`) |
| `Client/TurnArrow.luau` | The gold "Turn" card over each table's shooter in the normal view, with their name under "Turn" |
| `Client/TopBar.luau` | Each side's card: avatars, names, the turn glow, and the group with its balls; under each avatar, the other players' 2 item slots with their icons (`ItemIcons`) and their item bar, glowing when full, with a "+4" rising each time it fills; your own card shows neither, since your bar and abilities are `ItemSlots` at the bottom. From `ItemsChanged` |
| `Client/ItemSlots.luau` | Your 2 ability squares and your item bar under them, bottom center whenever you're at a table (`setAtTable`), on their own ScreenGui sized for a 1080-pixel-high screen with a `UIScale`: `showItems` fills the squares (icons from `ItemIcons`) and the bar's 4 segments, with its pops, from `Hud`'s `ItemsChanged`; `setState` marks the square picking a target, dims them while you can't use one and shows the refusal note above them, called every frame and touching only what changed. Each square is a button that does what its key does (`onPress`). `reserve` says how much of the screen's bottom they take, for `TopDownView` |
| `Client/LobbyButtons.luau` | The lobby's row of buttons bottom center while you're not at a table (`setAtTable`): Abilities (Z, opens `AbilitiesPanel`), Invite (X, Roblox's invite prompt through `SocialService`), Shop (C, `ShopPanel`) and Settings (V, `SettingsPanel`), each with its key on a tag above it, the keys bound with `ContextActionService` only while the row shows |
| `Client/Banner.luau` | The banner under the top bar for the server's messages, for everyone at the table, and this screen's callouts (`show`, which waits for a message still up; `whoBreaks`), which `Hud` sends from each turn message: "Who breaks?", "You're Solids", "Call your pocket for the 8" |
| `Client/NiceShot.luau` | "Nice shot!" rising from a pocket on the server's `NiceShot`, as a BillboardGui, so it shows in either view |
| `Client/ItemIcons.luau` | Each item's icon drawn in code from rounded and turned frames, no images: `draw(item, parent)` fills any square from about 18 to 52 px. Colors in `Theme.ItemIcons` |
| `Client/AbilitiesPanel.luau` | The cream card the lobby's Abilities button opens and closes (`toggle`): how you earn and use abilities in plain words, then every item in `Config.Items.List` order with its icon, name and line (`Items.NAMES`, `Items.LINES`). Its Close button, Esc (`GuiService.MenuOpened`) and joining a table close it. Players see "Abilities"; code says items |
| `Client/ItemName.luau` | An item's name shown big as it's used, at the top center under the banner, on its own screen in both views: the name in the display font, its description under it and its icon, on a dark box. Pops in, fades out within `Theme.Ui.ItemNameSeconds` (about 3 s), and a newer one replaces it |
| `Client/LeaveButton.luau` | The Leave button and the question it asks mid-game. `build(playerGui, onAtTable?)` tells `onAtTable` whether you're at a table (when the button shows), once at build and on each change |
| `Client/EndScreen.luau` | The end screen: who won and why, each player's stats, Rematch and Back to lobby |
| `Client/PowerMeter.luau` | The power meter and its %; past 100% with Power Shot, an orange fill rises again over the full gold one, up to `PowerShotMax` |
| `Client/Tray.luau` | The sunk-ball tray |
| `Client/Hints.luau` | The control hints, bottom right, and the F reminder on its own screen in the normal view (`showWatch`, from `ShotController` every frame) |
| `Client/SettingsPanel.luau` | The gear in the top-down view and the settings page it opens (also `toggle`, from the lobby's V): sliders and On/Off buttons that call `Settings.set` |
| `Client/Settings.luau` | This player's settings: starts on the defaults, takes the saved ones from `PlayerDataLoaded`, applies every change (TableView's volume, the "Music" SoundGroup, `TopDownView.setGlide`, `Hints.setEnabled`, `UiScale.set`, the stats label bottom left) and sends it to the server a second later |
| `Client/UiScale.luau` | The UI scale setting: a UIScale on every element of the screens `Hud` lists; `ItemSlots`, `LobbyButtons`, `Panel`, `Banner`, `ItemName` and `TopDownView`'s framing use `get` and `onChanged` |
| `Client/Panel.luau` | A panel in the middle of the screen: a card with a title, a Close button and a list to fill, closed by Esc, and never taller than the screen. The settings page and the shop use it |
| `Client/ShopPanel.luau` | The mock shop (`toggle`): Daily Shop, Bundles and Passes tabs of example items, every buy button saying "Coming soon" |
| `Client/Ui.luau` | Small shared builders: rounded corners, labels, accent buttons and ball icons |
| `Client/ItemEffects.luau` | Item effects on every table, on every screen, from `ItemsChanged`: an icy ring and tint on each frozen ball, a dark glossy patch for each oil slick and a gold lid across each blocked pocket's mouth (`Geometry.lid`). Each message is the full set: new ones are built once, gone ones destroyed. Placeholder looks until Phase 4, in `Theme.ItemEffects` |
| `Client/Effects.luau` | Effects on the table, built from parts in code once per effect and destroyed when it ends. Today: chunky sparks on hard hits and a pop at the pocket, from `TableView`'s loudest few events per frame, capped at `Theme.Effects.MaxParts`; and the turn-start pulse, a flat gold ring on the felt round each of your balls (your group's or the 8, none on an open table), growing and fading over `PulseSeconds` and following its ball, which `Hud` asks for. Later the item effects and screen shake: flame trail, blast, frozen balls, oil patches, pocket lids |
| `Client/Slider.luau` | A labelled slider row for mouse and touch, for the settings and the test panel |
| `Client/Card.luau` | The card look from `docs/STYLE.md`: cream or dark, with corner brackets and a faint dot texture |
| `Client/CoinFlip.luau` | The Red v Blue coin flip before a game's break: a 3D coin in a ViewportFrame on its own screen, the two sides' cards, and "RED BREAKS" or "BLUE BREAKS". It only shows the server's result (`CoinFlip`), timed from the server's start time so a late message skips ahead, and never touches the camera; Hud starts it for the table's players and anyone at the table and stops it with the first turn, the game ending or Leave. Reduced motion gets a calm reveal |
| `Client/Spectate.luau` | "Watch from above" (first week after launch; until then F) |
| `Client/PhysicsTestPanel.luau` | Physics test mode controls (Studio, or the owner in a published server), and Give buttons that put any item in your slots during a game (`GiveItem`) |

Pure modules require each other only by relative string path, like `require("./Geometry")` or `require("../Config")`. That form works in both Roblox and Lune.

## Table space

- Physics runs in 2D table space, in studs. The origin is the center of the playing surface, x runs along the length (head end negative, foot end positive), and y runs across the width.
- A ball is `{ id, x, y, vx, vy, pocket }`. Id 0 is the cue ball, 1–7 the solids, 8 the 8, 9–15 the stripes. `pocket` is nil until it drops.
- The head line is at x = −Length/4 and the foot spot at x = +Length/4.
- World ↔ table: each table's `Felt` part. Table x is the Felt's local X axis, table y its local Z axis, and balls rest on the Felt's top face. Keep this conversion in one helper.

## Physics

- **Deterministic:** the same balls and shot give the same result on every machine. Fixed time step, balls processed in id order, no `math.random`, no clock reads, and only exactly-rounded math in the hot loop. `Simulate.luau` is `--!native`: about 2× faster on a server (a fixed set of 40 breaks and 40 shots, 1,641 → 844 ms in Studio) with bit-identical results, which `tools/NativeCheck.luau` checks (see `.claude/rules/core-logic.md`).
- **Model:** balls travel in straight lines and slow at a constant rate. Ball-to-ball hits are equal-mass collisions with a restitution value, resolved at the exact moment the balls touch. A ball that rolls into a hit keeps `Follow` of the speed the hit takes away, like natural roll. Rails reflect a ball at the angle it came in and cut its speed. The shot ends when every ball is below the stop speed, or at a safety time cap.
- **Pockets:** one at each corner of the felt and one in the middle of each long side. A ball drops when its center comes within half the pocket's mouth of that point. A corner mouth is measured across its diagonal opening, so the rails stop `CornerPocketMouth / √2` from each corner, and the rails' ends act as the pockets' jaws. Only a pocket's opening lets a ball's center past the edge of the felt, so that drops it too.
- **Accurate:** no ball moves more than `MaxStepTravel` (a third of its radius) in one step. A normal shot fits the fixed step (a test checks this against Config); while any ball is faster, like on the break, the step splits into equal sub-steps, so nothing passes through a ball or rail.
- **Spin (Approach A, 2026-12-03; GAME_SPEC: Spin):** the cue ball can carry an extra slip `sx, sy` (studs/s, R·ω beyond natural roll; nil is none), from the contact point: slip = −5/2 × `StrikeSpin` × `spinTop` (radii) × start speed, along the shot. Each sub-step, cloth friction (`SlideFriction`, μ·g) shrinks the slip by up to 7/2 × μ·g × h and changes the ball's velocity by −2/7 of what the slip lost (solid sphere), snapping exactly to zero when it runs out. Ball hits keep today's exchange and keep the slip, so follow and draw come from friction after the hit, never a velocity change at it; cushions reflect the velocity and leave the slip as it is. A shot with no spin never sets any state (`sim.spinning` false), and once the slip is used up the rest of the shot runs without the spin checks, so spin-free shots are bit-identical to before (NativeCheck 829713278; spin shots 1768186774, Lune and native). `TableFlow.readSpin` is the server's check (finite, inside `Config.Spin.MaxOffset`, a circle). Side spin (stages C and D): `spinSide` (radii right of centre, as the player sees it) gives `sz` = −5/2 × `StrikeSpin` × `spinSide` × start speed (R·ω about the vertical, counter-clockwise in table-space maths). The minus is because table space is mirrored on screen: from above, +x is right and +y is down (`TableSpace` maps y to the felt's Z), so the player's right, facing along d, is (−d.y, d.x). It never curves the path on the cloth and never touches a ball-to-ball hit, so pockets and collision order are unchanged; it fades at a steady `SideDecay` (studs/s²) to exactly zero and goes with a ball that drops. Where the ball meets a cushion, a lid or a frozen ball (normal n), friction adds `RailEnglish` × sz along the cushion, (−n.y, n.x) × sz, and takes 5/2 of that share off the spin, so right english comes off to the player's right on screen (checked live 2026-12-03). Top/back and side spin combine freely inside the circle. A tiny offset can fade out before it reaches a cushion and do nothing, as real english does (tests/sidespin.spec.luau; NativeCheck side spin 1656673147, Lune and native). Stage E: `RequestShot` (and `TestShoot`) carry the contact point; the server drops a request whose point fails `readSpin` and leaves a centre hit as no spin (nil), so it is the same shot as before; `ShotStarted` sends the shot with its spin, so the shooter's prediction and every replay simulate the same numbers. The aim indicator (`Preview`) is exact up to the first contact with or without spin; its after-hit lines show the hit itself, not the curve that follow, draw and english add afterwards. The engine has a pre-existing step of up to about 0.0004 studs in a stopping cue ball's last position as its speed changes (stop snapping, sub-step timing); spin's smallest effects fall within it (tests/spin.spec.luau).
- **Tuning:** `tools/BreakStats.luau` runs 20 breaks in Lune and summarizes them (balls sunk, bunched, spread, where the cue ball stops, time to stop), for comparing with 8 Ball Duels.
- **Spin calibration:** `tools/SpinLab.luau` runs fixed spin shots in Lune and prints what they do: follow and draw by contact point and power, draw fading with distance, cushion rebound angles with side spin, combined spin, and cut-shot headings. `lune run tools/SpinLab StrikeSpin=1.2 SideDecay=2 MaxOffset=0.6` tries other values without touching Config; `only=cushion` runs one section. In Studio, the owner-only test panel has live sliders for `StrikeSpin`, `SlideFriction`, `RailEnglish` and `SideDecay` (`Config.Debug.TestSliders`), which reach every screen through `ShotStarted`'s params. `MaxOffset` changes in Config (the server's check, the selector's clamp and its ring all read it). All provisional until calibrated against recordings.
- **Fast:** skip pairs where neither ball moves. `tools/BenchPhysics.luau` times a full break in Lune slice by slice, as the server steps it; if the whole break takes more than about 50 ms, speed it up before building on it. Nobody runs a whole shot in one frame in the game: the server and clients both advance the stepper a slice at a time.
- **`ShotResult`** holds the final balls, timestamped events (ball hit, rail hit, pocketed) for sounds and rules, the first ball the cue ball touched, pocketed balls in order with their pockets, and the duration.

Starting values for Config (tune by feel):

| Setting | Start | Why |
| --- | --- | --- |
| Table length × width | 16 × 8 studs | 2:1 like a real table; about 18.2 × 10.2 with the cushions and rails |
| Ball radius | 0.22 studs | 8 Ball Duels' ball-to-table proportion, measured from recordings |
| Pocket mouth, corner / side | 0.68 / 0.71 studs | 8 Ball Duels' mouths in ball widths, about 1.55 and 1.6, measured from recordings. The test panel's sliders tune them |
| Full-power speed | 25 studs/s | Measured from 8 Ball Duels, like the rows below |
| Break power | 2.5 | The break's full power is 2.5× a normal shot's, about 62.5 studs/s |
| Softest shot / power curve | 0.21 / 2 | Speed is full × (0.21 + 0.79 × pull²): even the softest shot leaves at 21% of full speed and rolls about half the table, 50% on the meter gives about 41% of full speed and 76% about 67% |
| Rolling slowdown | 1.84 studs/s² | Full power rolls about 170 studs, about 11 table lengths. Matches 8 Ball Duels' rail-to-rail shot |
| Speed drag | 0 | Optional extra slowdown per stud/s of speed, so fast balls lose speed quicker while slow rolls barely change. 0 is a steady slowdown, like 8 Ball Duels |
| Rail bounce | 0.73 | Keeps about 73% of the speed, from 8 Ball Duels' rail-to-rail shot |
| Ball bounce | 0.94 | A full hit leaves the cue ball 3% of its speed, almost dead |
| Follow | 0 | No follow, like 8 Ball Duels: a cut sends the cue ball along the tangent line. Natural roll in real pool would be 2/7 |
| Rack gap | 0.01 studs | Nearly tight, like 8 Ball Duels' rack, so the break spreads like theirs |
| Stop speed / time step / time cap | 0.032 studs/s / 1/960 s / 20 s | 1/960 keeps any normal shot under a third of a radius per step |
| Max step travel | 1/3 ball radius | A faster ball, like on the break, splits the step into equal sub-steps, so hits stay exact at any speed |
| Shot clock / warning | 45 s / last 10 s | |
| Coach | 1.5 s pause, 1.5 s aim, 1 s pull; 0.25° aim error; cuts up to 70° | Slow enough to watch. Coach-vs-Coach keeps the turn on about 55% of shots after the break, about 20 shots a game |
| Countdown / takeover / open-spot wait / end screen | 3 / 5 / 15 / 10 s | |
| Cancel zone | 2.5 ball radii | The first stretch of pull back, roughly fingertip size on a phone. Letting go back inside it cancels |
| Full-power pull | 6 studs past the cancel zone, straight back from the shot | 6.6 studs in all, about 41% of the table length. Measured on the table, so it's the same share of the screen on every device. Tuned on the test panel's slider |

## A shot, end to end

1. `Match` starts a turn: it sets the shooter, `clockEndsAt` from `workspace:GetServerTimeNow()`, the ball-in-hand area and whether a pocket must be called, adds `TurnPoints` to the seat's bar when a new turn starts, then fires `TurnStarted` to everyone, and `ItemsChanged` with every seat's bar and slots and the points just earned.
2. The shooter's `ShotController` runs the camera, placement, aim, pocket call, any item use and power meter locally, then fires `RequestShot` with the aim direction, power (0–1, or up to `PowerShotMax` while the shooter's Power Shot is on), cue ball placement, called pocket and the spin contact point (`Client/Spin.luau`, put back to the centre once the server starts the shot). An item goes first, through `UseItem` (see Items).
3. The server validates the request (see `.claude/rules/server.md`) and normalizes the direction.
4. It works out the cue ball's starting speed once (`Simulate.speed`; `pull ^ PowerCurve` can round differently on different devices) and fires `ShotStarted` with the exact start balls, the shot with that speed, the item effects and the physics params it used, so every client simulates with the server's numbers even while test mode changes them live. Then it simulates the shot in slices of a couple of milliseconds per frame, so even a break never stalls the server. It finishes long before the replay does.
5. Each client steps the same simulation as it plays the shot back in real time, so every client sees the same shot and no frame does much work.
6. Once the server's simulation is done and the shot's duration plus a short buffer has passed, the server runs `EightBall.resolveShot`, moves the ball parts to their final positions and fires `ShotResolved` with the final balls, after adding the sink points to the bars (sent with the next turn's `ItemsChanged`). Clients snap to those positions, which also corrects any drift.
7. Then the next turn, or the end of the game.

- **Ball parts** are anchored, non-colliding parts the server creates for each table and moves only between shots. During a replay each client moves them locally. Players who join later get the resting positions through normal replication.
- **Live aim for everyone at the table (Phase 2, after the health pass):** while aiming, the shooter's client sends `AimUpdate` over an UnreliableRemoteEvent at most 10 times a second: the aim, the pull and the called pocket. The server checks the sender is the shooter and relays it as `AimRelay`. Every other client in the top-down view smooths it and draws the cue, the aim indicator and the pocket ring from it. It's display only: the shot still comes from `RequestShot` alone, so a late or lost update never changes it.

## Items

- **State:** `Shared/Items.luau` holds a game's items as plain tables, and `Match` owns that state: each player's slots and item bar (its points, and whether it's full and waiting for a slot), the active effects and when each one ends, and what each side targeted on its last turn. Its checks cover every item rule in GAME_SPEC, lock-outs included. It never calls `math.random`: the server passes in a random number for each item rolled, so tests can choose them.
- **Earning:** at the start of each turn, `Match` gives the shooter `TurnPoints`. After `EightBall.resolveShot` it passes the outcome to `Items.luau`. Each legal pot of the shooter's own group (any legal pot on an open table) gives the shooter `OwnBallPoints` and the other side's player who shoots next `OpponentBallPoints`, all of it, so points stay whole. Break pots, foul pots and the 8 give nothing. Every `BarPoints` gives a random item into the first empty slot. With both slots full, the bar stops at `BarPoints`, extra points are dropped, and the item arrives when the player uses one. With `SinkItemsWaitForTurnEnd` on, an item the shooter's own pots filled waits for the end of their turn. Every change to a bar is sent with how many points it added, for the pops.
- **The rules stay out of it:** `EightBall.luau` never sees items, because items only change how balls move. `Items.luau` reads its outcomes but never changes them. The one check that touches a rule, that nobody can call a blocked pocket, lives in `Items.luau`, and the server checks it when validating `RequestShot`.
- **Using an item:** the shooter's client fires `UseItem` with a slot and a target. The server checks it with `Items.use`: it's their turn and their clock is running, no item used yet this shot, the slot holds an item, no second Power Shot while one is on, and the target is allowed. Then it updates the state, frees the slot (a full bar's waiting item arrives) and fires `ItemUsed` to everyone, for the big name and the effect, then `ItemsChanged`.
- **How long effects last:** `Items.newShot` runs at every shot's start (no item used yet; last shot's Blast Ball spent, even if the clock ran out on it), and on a fresh turn marks the other side's lasting effects as in their next turn. `Items.turnEnded` runs when the turn passes: Power Shot ends, and so does every effect whose next turn that was.
- **Power Shot isn't a simulation effect:** it only lets the shot's power go past 1. While it's on, `Pull.luau` keeps adding power at the same rate past full, up to `PowerShotMax` at `PowerShotMax` × `FullPullDistance`. Up to 1, speed follows the power curve as today; above 1 it's `FullPowerSpeed` × power, so 1.5 is 1.5× full speed. The server drops any `RequestShot` with power above 1 unless the shooter's Power Shot is on.
- **Into the simulation:** `Items.luau` turns the active effects into an `effects` table that goes with the shot in `ShotStarted`, so every client simulates the same shot. An empty table is a normal shot.
  - `blast`: at the cue ball's first ball contact, every other ball within the reach is pushed away from the hit ball's center, at a speed that fades to nothing at the edge. Not the cue ball, the hit ball or frozen balls.
  - `frozen`: ids of balls that never move. Other balls hit them as a fixed circle and keep `RailBounce` of their speed along the line of centers.
  - `oil`: circles where a ball whose center is inside slows at `OilSlowdown` × the normal rate.
  - `blocked`: ids of pockets whose mouth becomes a rail from jaw to jaw.
- **Still exact and deterministic:** no randomness or clock reads inside the simulation. A cap on contacts in one step stops a ball wedged between a frozen ball and a rail from looping forever. Each effect gets Lune tests, and every existing test still passes with empty `effects`.
- **Aim preview:** `Preview.luau` takes the same `effects`. Frozen balls and pocket lids are walls that stop the line, and with `blast` it reports the ring around the ball it would hit. It ignores oil, because oil changes how far balls roll, not where the cue ball first touches anything.
- **Client:** `ShotController` handles keys 1 and 2, slot taps and target picking; on phones, the nearest ball or pocket to the finger, within a tolerance. `Hud` draws the slots, their icons and the cards. `Effects.luau` draws each effect when it starts and destroys it when it ends, so nothing is created every frame.

Starting values for `Config.Items`, every one a default to tune by feel. Distances are in ball radii and speeds a share of full power:

| Setting | Start | Why |
| --- | --- | --- |
| `BarPoints` | 12 points per item | GAME_SPEC |
| `TurnPoints` | +3 at the start of each turn | GAME_SPEC |
| `OwnBallPoints` | +4 for each of your balls you sink | GAME_SPEC |
| `OpponentBallPoints` | +2 for each ball the other side sinks; in 2v2, all to the opponent who shoots next | The comeback: the side being run on still fills up. The balance pass tries 3 |
| `SinkItemsWaitForTurnEnd` | false | When true, an item your own sinks fill arrives at the end of your turn |
| `Slots` | 2 | GAME_SPEC |
| `Odds` | Equal for all 5 items | GAME_SPEC |
| `PowerShotMax` | 1.5: the meter reaches 150% at 1.5× `FullPullDistance`, for 1.5× full-power speed | GAME_SPEC |
| `BlastReach`, `BlastPush` | 6 ball radii (3 ball widths); 40% of full-power speed for a touching ball, fading to 0 at the edge | Clears a cluster without emptying the table |
| `OilRadius`, `OilSlowdown` | 5 ball radii (5 ball widths across); 0.25 × the normal rate | "Much less", while balls still stop |
| `NameSeconds` | 1.5 s for the item's name on screen | Long enough to read, short enough to keep play moving |
| `ShakeSpeed` | Shake on hits and rail bounces faster than 60% of full-power speed | The break, blasts and Power Shots shake; normal shots don't |

### Ready for items: where they plug in (written 2026-11-07)

Notes from the health pass on where each part of the Items phase joins today's code, so it starts without a refactor.

- **Turn hooks in `Match`:**
  - `startTurn` runs once at the start of every turn: after a shot passes it, after a timeout, for Coach, and for the 2v2 teammate taking over a leaver's turn. `TurnPoints` go in here.
  - `shoot` already has what `Items.luau` needs for the sink points: the `EightBall.resolveShot` outcome and `Simulate.dropped(sim)`, next to `EightBall.countShot`.
  - The point where `shoot` clears `match.clock` (the shot has gone) is where "an item was used this shot" resets.
  - Effects that last "until the end of the other side's next turn" end where the turn passes: `TableFlow.afterShot` or `TableFlow.afterTimeout` returning a different seat.
- **Key item state by seat number, not by player.** `stats` and `votes` are keyed by the seat's occupant (a Player or Coach's model). GAME_SPEC gives a player who takes over a leaver's spot that spot's items and bar, so slots and bars belong to the seat.
- **Items get their own remote, `ItemsChanged`** (decided 2026-11-08, instead of growing `TurnStarted` into a table): the bars, slots and pops go to every screen right after each `TurnStarted`, so no `TurnStarted` listener changes.
- **`effects` through the simulation** (done 2026-11-08 for Blast Ball): `Simulate.start(balls, shot, params, effects)` takes `Items.effects`, an empty table being a normal shot, and it goes through `Balls.shoot`, `ShotStarted` and `TableView`'s replay and `predict`, so every screen simulates the same shot. `Preview` takes no effects yet: frozen balls and lids join it with those items. Coach's `ShotPicker` ignores effects.
- **Power past 100%** (done 2026-11-08). Four places capped power at 1, and each takes `PowerShotMax` while the shooter's Power Shot is on (`Items.maxPower`):
  - `Pull.power`
  - `TableFlow.readShot` (power) and `TableFlow.readAim` (live-aim pull)
  - the speed formula in `Simulate.start`, which is linear above 1
- **Client:**
  - `ShotController` owns input. Keys 1 and 2 bind only in the top-down view, like Space. Target picking catches the click in `pointerBegan` before a pull starts, the way ball in hand does.
  - `TopBar.showSide` draws each card, and the slots and bar go under the names.
  - The item slots sit bottom center, clear of the hints bottom right.
  - Item effects and screen shake join `Effects.luau`, which already caps live parts.
- **Tests.** The whole-game bots in `tests/games.spec.luau` can use a random held item now and then, to fuzz the item rules the way they fuzz the 8-ball rules.

## Tables

- States: `Idle` → `Countdown` → `Playing` → `GameOver` → reset → `Idle`.
- Joining: each table has a ProximityPrompt over its centre, made at runtime on an Attachment in the `Felt`. Pressing it only joins. The HUD's Leave button fires `LeaveTable`: off the table while waiting, the countdown called off at once, or mid-game `Match.leave`, which in 1v1 ends the game for the other side and in 2v2 leaves the teammate playing for the leaver's seat. A table's seat count comes from its `Mode` attribute, and joined players keep a display-only `JoinedTable` attribute so their own screen reads "Waiting for players". When every seat is taken, a countdown, then each player is moved once to their seat marker, facing the table, and their `ShotController` turns the normal camera to face the table from behind that marker (`Config.Camera.SeatPitch`). Players are never locked in place. Clients hide prompts in the top-down view, where they'd sit on the felt.
- Every state change goes through one function that updates the sign and fires `TableChanged`.
- Timers (countdown, shot clock, takeover window, end screen) carry the game id and the step they were made for, and do nothing if that step is over. This is what keeps tables from getting stuck.
- One `Match` object holds everything about a game. Resetting the table destroys it and disconnects everything it made.
- **Debug, Studio only:** with `Config.Debug.Coach` on, a tester (`PhysicsTestAccess`) alone in the server who joins a table gets Coach in every other seat (on a 2v2 table a teammate, "Coach 2", and both opponents): plain grey R6 figures that `TableService` makes on their seats' spots and destroys when the game ends or the tester leaves the start. On its turn a Coach glides behind the cue ball like a player, and back to its seat when the turn passes. `Match` plays Coach's turns with `ShotPicker`, showing its aim live (`Config.Coach`: a pause, the aim swinging onto the shot, the cue drawing back), through the same checks as a player's shot, and Coach always presses Rematch. Coach never joins with two players in the server, and like the test mode it only reaches published servers for the owner while `PhysicsTestLive` is on. With Coach off, `Config.Debug.SoloTables` and one player in the server, joining with the prompt starts the table and that player takes every turn. `Config.Debug.LogShots` prints each shot's input and outcome. `Config.Debug.PhysicsTest` turns on the physics test mode on Table1 while no game is on it. It plays like a game without turns: R or the Rack button racks an 8-ball rack, the next shot is the break from the middle of the head line, a scratch gives ball in hand anywhere, a small "TEST MODE" label shows bottom-left, anyone can shoot with the real shot controls while the balls are still, and sliders tune the settings in `Config.Debug.TestSliders` live for everyone. The two pocket sliders, `CornerPocketMouth` and `SidePocketMouth`, also rebuild Table1 with `Server/TableBuilder.luau` in the running game, never the saved place, so they only move while the test mode has the table: no game on it and the balls still. The server turns down a change any other time, and that player's slider goes back. The server keeps the slider values and sends the physics ones with each shot; the shot controls read the rest, like `FullPullDistance`, at the start of each pull. Print values prints them to Output. The first shot after a rack is the break; the server sets Table1's `BreakNext` attribute so the shooter's screen starts it at break power. All of them check `RunService:IsStudio()`, so they can never run in a live server, with one exception: `Config.Debug.PhysicsTestLive` also runs the physics test mode in published servers, for the place's owner only, so I can test on my real phone. `Shared/PhysicsTestAccess.luau` decides who may use it, and the server checks it on every test request. It's turned off before launch.

## Place contract

What the code expects in the place. Claude builds it with builder scripts in `tools/`, following `docs/MODELS.md`. Code finds everything by these names, so any model can be rebuilt or restyled without code changes.

```text
Workspace
├─ Rooftop (Folder): the deck, its edge and railings, the elevator lobby, lounges and bar, built by tools/BuildRooftop.luau.
│                    The city and the tower below are built on each screen at runtime (Client/City), not stored
└─ Tables (Folder)
   └─ Table1 … Table6 (Model, attribute Mode = "1v1" or "2v2")
      ├─ Felt (Part): the playing surface. Size X and Z match Config's table length and width
      └─ Seats (Folder): A1 and B1, plus A2 and B2 on 2v2 tables (invisible Parts where each seat's player
                         is moved when a game starts). A seats on one long side, B on the other
```

- Rails and pocket visuals must line up with Config. When pocket or table sizes change in Config, rebuild the greybox with `tools/BuildTable.luau`, which reads Config and runs `Server/TableBuilder.luau`.
- Ball parts, the Join prompts, signs, the Turn arrow and all UI are made by code at runtime. Don't build them in the place.
- At startup, TableService warns in the output about anything missing or mismatched.
- The lodge (`Workspace.Lodge`) and the old Baseplate are kept in `ServerStorage.RetiredLodge`, with the lodge's lighting saved as attributes on that folder; `tools/BuildRooftop.luau` with `RESTORE = true` puts them and the lighting back and takes the rooftop out. The code works with either: FeetRings, the shot camera and the view's clearance look for both folders.

## Script Sync and the place (verified 2026-12-02)

The disk (`src/`, in git) is the source of truth for code. The place is a Team Create place saved in the cloud, and every save, by anyone, stores that Studio's copy of every script in it. Studio opens with those saved copies, so a save from a session whose scripts weren't current (another collaborator's Studio, an auto-save before sync caught up) brings old code back on the next open. Script Sync then sees Studio and disk differ and pauses with a red mark on the folder ("Local file does not match the version in Roblox Studio"). It changes nothing either way until someone chooses, and choosing the Studio version writes the old scripts over `src/`. That is how `src/` was overwritten twice on 2026-11-30.

It has happened since on 2026-12-12, 12-13 and 12-21, the last time live: a collaborator joined the Team Create session and the place's scripts became a Dec 12 set within minutes, which this PC's Script Sync wrote over `src/` (docs/ACCEPTANCE.md has the details and the recovery). Since then every build carries `Shared/BuildInfo` (made by `tools/Stamp.sh`): at startup `Shared/BuildCheck` prints `[Build] … all N scripts present` or names the missing ones, and testers see the build id bottom left, over the gear, so two computers can check they run the same build. Restamp before each cloud save.

- **Before closing, restarting or reopening Studio:** `bash tools/Snapshot.sh`. It copies `src/`, `tests/`, the uncommitted diff and HEAD to `../PoolHangout-Validation/snapshots/` with checksums, and keeps the newest 20.
- **After every open:** look for the red mark on Server, Client or Shared. To resolve it, right-click the folder → Script Sync → Resume Sync. In the dialog, open the **Disk version** tab, read the list, then press **Keep Disk version**, but only on a computer where `bash tools/Preflight.sh` passed today (on the branch, not behind GitHub): on a stale folder, Keep Disk is what pushes the old copy into the place for everyone (docs/COLLABORATION.md). Never press Keep Studio version unless Studio holds work that isn't on disk. Never "Sync to…" from a Studio folder.
- **Before playtesting or committing:** run `tools/SyncStudio.luau` in Studio (through the MCP's execute_luau), save its output to a file, then run `lune run tools/SyncCheck <file>`. It must print `problems 0`: no script missing, extra, duplicated, nested, of the wrong type or with different source. A connected sync icon isn't proof that it's syncing. Then `bash tools/Snapshot.sh --verify` confirms `src/` hasn't changed since the snapshot.
- **After resolving:** save the place (File → Save to Roblox), so the cloud copy matches disk and the next open has nothing to resolve.
- **Collaborators:** anyone else who saves the place should have the same Script Sync connected to an up-to-date checkout, or not edit scripts in Studio. Otherwise their save restores whatever scripts their Studio has.
- Sync's mappings: Studio's Server, Client and Shared folders connect to `src/Server`, `src/Client` and `src/Shared`. "Sync with Directory" makes a folder named after the instance, so choose `src`, never `src/Shared`. SyncCheck reports any nested `Server`, `Client` or `Shared` folder on disk.

## Deploy preflight and deploying without Script Sync (2026-12-25)

- **Preflight,** before a playtest that counts, a commit or a cloud save: `bash tools/Preflight.sh` (the branch isn't
  behind GitHub, no deleted or unexpected files under `src/`, no nested folders, BuildInfo matches `src/`; it prints
  the fingerprint Studio must show), then `tools/StudioPreflight.luau` in an Edit execute_luau (scripts match the
  BuildInfo they carry, nothing disabled, duplicated, misplaced or stray, 12 tables with Felt, Seats and Mode, the
  rooftop and a spawn). Both must PASS with the same fingerprint. A FAIL prints a loud banner: don't playtest for a
  commit or save. They detect; they don't prevent.
- **Rollback check** (in Preflight.sh, 2026-12-27): any changed file under `src/` whose contents are byte for byte an
  older commit's version of it FAILs, naming the commit. That is the signature of every stale-copy overwrite so far
  (Studio's old scripts written back over disk by two-way Script Sync); real edits never match an old commit. Run
  the preflight first thing in a session, right after Studio opens and Script Sync connects, before editing.
- **What we know about the stale copies** (2026-12-27): each was a whole older set (72 scripts, the Dec 12/13 files)
  in the place Studio opened, never a mix; on 2026-12-21 and -22 it came minutes after a collaborator joined Team
  Create (TheWinningDJ's computer on -22). This morning Studio opened the right build (v663's scripts), but cloud
  versions 664 and 665 were saved between v663 and our next save (v666) by something other than this session:
  Team Create autosave or a collaborator's Studio. 667 and 668 came the same way between our v666 and v669 while
  this session was working alone, so they're most likely Team Create's own autosaves, which hold whatever scripts
  the session has: harmless while the session is right, and a way a stale copy gets saved over a good one if a
  session opened stale. Studio shows no author for a version through the MCP, so the source of the stale copies
  isn't proven; check File → Version History (it names who saved each version) after the next bad open.
- **Deploying without Script Sync:** `lune run tools/ServeSrc <absolute path to src> 80` serves `src/` read-only on
  localhost (it rescans on every manifest request), and `tools/StudioDeploy.luau` in an Edit execute_luau creates
  missing folders and scripts, rewrites changed ones and checks each after writing. Dry run first; it never deletes
  and reports anything it won't touch. Then the preflight. Needs `localhost` in the Studio assistant's HTTP
  allowlist.
- The long-term plan, Rojo with a one-way flow from git, is in docs/SYNC_MIGRATION.md.

## Remotes (starting list; `Remotes.luau` is the source of truth)

| Remote | Direction | Carries |
| --- | --- | --- |
| `RequestShot` | client → server | Aim direction, power, cue ball placement, called pocket, spin contact point (top, side; checked by `TableFlow.readSpin`) |
| `AimUpdate` | client → server, unreliable | The shooter's live aim, at most `Config.Aim.RelayRate` (10) a second and only on change: angle, pull, locked or pulling, placing, the placed cue ball and the called pocket. The server checks it with `TableFlow.readAim`, drops ones closer than `RelayMinGap` and passes it on |
| `LeaveTable` | client → server | The Leave button |
| `PlayRequest` | both | Client → server: "1v1" or "2v2" (Quick Play: the server picks the table, `Rules/QuickPlay`) or a table's name (the Play panel), at most one per `Config.Join.PlayCooldown`; the player joins as with the prompt and is walked to their seat. Server → that client: why it was turned down, in words |
| `PlayerDataLoaded` | server → client | (settings, saving): the saved settings, and whether changes will be saved |
| `SaveSettings` | client → server | (settings): the settings page after a change; cleaned and taken twice a second at most |
| `ClientReady` | client → server | Once the player's scripts listen. The server answers with `TurnStarted` for every game on, and the test mode's ball in hand, which a player who just joined would have missed |
| `SayPhrase` | client → server | A quick phrase, by index (Later list) |
| `UseItem` | client → server | Slot, and a target: a ball id, a point `{ x, y }` on the felt or a pocket id. At most one per `Config.Items.UseCooldown` |
| `TableChanged` | server → clients | Sign text, state, seats |
| `TurnStarted` | server → clients | Shooter, the game's players in turn order (a 2v2 player who pressed Leave shows as their teammate), clock end time, ball in hand (true or false), pocket call needed, each side's group and the balls down (the top bar draws from these, so every screen agrees). Players with no shooter: the game is over and its result is showing, so nobody shoots. No players means no game is on: the game just ended, or the physics test mode's ball in hand |
| `ItemsChanged` | server → clients | Each seat's item bar in turn order: its points and its slots (an item name, or false when empty), the `{ seat, points }` pops earned since the last message, and the effects on the table (`Items.effects`: frozen ball ids, blocked pocket ids, oil spots). Sent after each `TurnStarted` and whenever slots change; none when the game ends, which clears them |
| `ItemUsed` | server → clients | The seat, the item and its checked target, for the big name and the effect |
| `ItemRefused` | server → the shooter | The slot and why its target was turned down, in words for the player (from `Items.use`), shown on that slot's row |
| `ActivateAbility` | client → server | Slot 1 or 2: the shooter activates the storyboard ability they selected (development, testers only while `Config.Abilities.DevOnly`). At most one per `Config.Abilities.ActivateCooldown` |
| `PlaceAbility` | client → server | Where they pointed, `{ x, y }` in table space; the server snaps and checks it itself (`Items.place`, `Placement.cushion`) |
| `CancelAbility` | client → server | Nothing: back out of placing it (`Config.Abilities.PlacementCancel`). The shooter only, testers only while `DevOnly`, at most one per `Config.Abilities.ActivateCooldown` |
| `AbilityActivated` | server → clients | Table, seat, ability, whether it waits for a place, when the paused shot clock now ends and when its use animation ends (server time). No shot is accepted before then, or while it waits |
| `AbilityPlaced` | server → clients | Table, seat, ability and its checked place (a `Placement.CushionSpot` for a Spring Pad) |
| `AbilityCancelled` | server → clients | Table, seat, ability and whether it went back into a slot |
| `CoinFlip` | server → clients | A new game's coin flip: table, winning side ("A" Red or "B" Blue), seats in turn order, server start time, seconds; the first turn and its clock start once it's over (`Match.new`, `Config.Timers.CoinFlipSeconds`) |
| `ShotStarted` | server → clients | Start balls, shot (with the cue ball's starting speed the server worked out), item effects, physics params to replay, and the table's next message number |
| `ShotResolved` | server → clients | Balls at rest (a shot's result or a fresh rack, with each ball's spin for a rack) and the table's next message number; a screen applies only numbers newer than the last it applied (`Shared/BallSync.luau`) |
| `NiceShot` | server → clients | (table, pocket id): the shooter's pot off a rail or across the table (`TableFlow.niceShot`) |
| `Banner` | server → clients | A message for everyone at the table and how many seconds to show it: a foul and who has ball in hand, or until the end screen, who won and why, and a tag for `Client/GameEvents` (the foul, "timeout" or "parried") |
| `GameOver` | server → clients | To each player still in a decided game: who won and why, the winning side, each seat's stats (with its "Nice shot!" count and the award ids it earned, `Rules/Awards`), whether a rematch is possible, and when the end screen closes |
| `Rematch` | client → server, and server → clients | Rematch (true) or Back to lobby (false), once per game. Back to the game's players: every answer so far. Once every player still in has answered and anyone said no, the table lets them go at once instead of at the end screen's time |
| `AimRelay` | server → clients, unreliable | That aim to everyone but the shooter. Screens in the top-down view draw the cue and aim indicator from it, easing towards each update over `RelaySmoothSeconds` |
| `TestRack` | client → server | Physics test mode: rack Table1 |
| `TestShoot` | client → server | Physics test mode: like `RequestShot`, the called pocket ignored |
| `TestTune` | client → server, and server → client | Physics test mode: a slider's name and value. Its attributes hold every slider's current value. Back to one client, with nothing, when the server turned its change down, so its panel shows the kept values |
| `TestPrint` | client → server | Physics test mode: the server prints every slider's value to the Output |
| `GiveItem` | client → server | Test panel, testers only: an item name, put in the sender's first empty slot in their game |
| `ProgressState` | server → client | This player's progression after any change (`Progression.view`): Coins, owned abilities, loadout, slots, saving, roll odds, roll cost, prices, whether random unlocks are allowed; XP, level and each achievement's progress, mastery, and whether to show the economy pointer |
| `EquipLoadout` | client → server | A list of ability ids to equip; checked by `Loadout.check`, refused while joined to a table or playing |
| `UnlockAbility` | client → server | An ability id to unlock directly with Coins |
| `RollAbility` | client → server | A random unlock with Coins |
| `ProgressResult` | server → client | What a request did: `{ kind = "unlock" \| "roll" \| "equip" \| "refused", id?, duplicate?, refund?, why? }`, decided before the reveal plays |
| `CoinsEarned` | server → client | The Coins a finished game paid and why (`Rewards.forGame`), and the XP it gave (`Progress/Levels`) |
| `TestCoins` | client → server | Test panel, testers only: `Config.Debug.TestCoins` Coins, logged as "test" |
| `CosmeticState` | server → client | This player's cosmetics (`CosmeticService.view`): owned, equipped, new, boxes held with their price, odds and refund, direct prices, today's offers and when they end |
| `EquipCosmetic` | client → server | (kind, id?): equip an owned cosmetic; nil puts the default back |
| `BuyCosmetic` | client → server | (id, "daily" \| "direct", requestId) |
| `BuyBox` | client → server | (boxId, requestId) |
| `OpenBox` | client → server | (boxId, requestId): the server picks, saves, then answers |
| `SeenCosmetics` | client → server | Ids whose NEW marks the Inventory has shown |
| `CosmeticResult` | server → client | `{ kind = "equip" \| "buy" \| "box" \| "open" \| "earned" \| "refused", id?, box?, duplicate?, refund?, why? }` |
| `PlayEmote` | client → server, server → all clients | Ask to emote; then (player, emote id) to every screen |
| `DevCosmetics` | client → server | Studio and test store only: (action, value) for the test panel's cosmetic tools |

## Tutorial (Phase 4, planned)

- **Rooms in the same server.** When a new player joins, the server builds them a room far out of sight of the lodge, in its own slot so several fit at once: walls, a floor, and a 1v1 table built by `TableBuilder` (named like `Tutorial_<UserId>`, with no join prompt), with Coach in the other seat. The player is moved in; nobody else can reach it, and it's too far away for proximity voice. The client's active-table pick follows them there like any table.
- **The steps** are a small scripted layer over a normal `Match` with Coach: each step places the balls it needs (like Studio's test racks), shows its tip card, waits for the shot it teaches, and tries again on a miss. Coach's turns use `ShotPicker` and the live aim. The item step gives the player an item through `Items.luau`.
- **Skip and the end** move the player to the lodge's spawn and destroy the room, its Match and its Coach; so does leaving the server. Whether they've finished or skipped is one more saved field, `tutorialDone`, in `StatsService`, which needs my OK before it's added. If saving fails, the player gets the tutorial again, never an error. Each step logs an analytics funnel step.
- Everything runs in Studio playtests; a debug switch starts the tutorial for a player who has already done it.

## Saving and analytics

- `Server/PlayerData` is the only module that touches DataStores, with its own session lock (no third-party code): see docs/PROGRESSION.md, Safety. The record's shape and migrations are `Shared/SaveData` (version 2: settings, Coins, abilities, loadout, cosmetics, boxes, tutorial, stats, the day's Coins, the ledger, the lock, the new-item marks). In Studio it saves to `Server/TestStore` instead (`Config.Debug.TestStore`), never to real records.
- Lifetime game stats beyond games and wins (shots, balls sunk, fouls, best run) aren't saved yet. Bump `version` and migrate old data when the shape changes.
- If saving fails, the game carries on. For saving to work in Studio playtests, I turn on Game Settings → Security → Enable Studio Access to API Services.
- Analytics (Phase 4): server-side `AnalyticsService:LogOnboardingFunnelStepEvent` with steps: joined, then each tutorial step finished (or the tutorial skipped), then first game started, first game finished and second game started. It only reports from published games.

## Performance

- Hold 30+ fps on a mid-range phone. Replays move only balls that are moving, and nothing creates Instances every frame.
- Watch connections: one RenderStepped connection per active system at most, disconnected when it's done.
