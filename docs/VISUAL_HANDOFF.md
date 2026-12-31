# Visual handoff: cosmetics, boxes, the shop and the Inventory

For whoever does the art pass (Astra, or the style-builder). Everything here works with placeholder looks built in code. Replace the looks; keep the ids, the structure and the rules below, and the systems keep working. The economy and the rules are in `docs/PROGRESSION.md`; the overall style is `docs/STYLE.md`. The city, rooftop and opening aren't part of this.

## Where things live

| What | Where |
|---|---|
| The catalog: ids, names, lines, rarities, which look each item uses | `src/Shared/Progress/Cosmetics.luau` |
| Every look: colors, sizes, timings, poses, box colors, the opening | `Theme.Cosmetics` in `src/Shared/Theme.luau` |
| Panel and shop sizes, rarity colors, reveal sizes | `Theme.Menu` (`Rarity`, `Shop*`, `Inventory*`, `Reveal*`) |
| Code-drawn icons (2D) | `src/Client/CosmeticIcons.luau` |
| Small 3D models for previews and the opening | `src/Client/CosmeticPreview.luau` |
| The box | `src/Client/BoxModel.luau` |
| The opening's steps | `src/Client/BoxReveal.luau`, on `src/Client/RewardReveal.luau` |
| How cosmetics show in play | `src/Client/CosmeticLooks.luau`, `src/Client/CharacterPose.luau` |

**Ids are forever.** Players' saves hold ids like `cueMint`. Rename an item's `name`, change its `look`, swap its art: never change or reuse its `id`. To retire an item, set `live = false`; never delete it (owners keep it).

## Swapping in real assets

- Each item's `look` names an entry in `Theme.Cosmetics` (`Cues`, `Balls`, `Effects`, `Victory`, `Emotes`). Several items can share a look.
- `icon` and `preview` on each item are reserved for uploaded art (an image id, a model name). Today both are drawn from the look. When art exists, teach `CosmeticIcons.draw` to show the image when `icon` is an `rbxassetid://` and `CosmeticPreview.model` to clone a model from `ReplicatedStorage` when `preview` names one, and keep the code-drawn fallback.
- Ask Daniel or Shubhan before uploading anything or inserting Creator Store models.

## Cues

- The game's cue is Daniel's `Client/Cue.luau`, which clones `ReplicatedStorage.CueTemplate` (or falls back to a plain cylinder). **Don't edit `Cue.luau` or `ShotController.luau`**: they hold his uncommitted work.
- A cue skin only recolors the template's pieces by name: `WoodColour` takes `Shaft`, `GripColour` and `GripEndColour` take `Grip`, `EndColour` takes `End`. `ChalkColour` (the tip) always keeps its own color. Optional `Glow` adds a light, `Shift` cycles the shaft through a list of colors (`CueShiftSeconds`).
- Never change a piece's size, position or the model's pivot: the aim, the pull-back, the strike point and spin's contact point depend on them. A new cue model must keep the template's length, tip position and piece names.

## Ball sets

- A ball set changes the balls' ink edge (`Edge` color, `EdgeScale` thickness) and can add a glow to the cue ball (`CueGlow`). It's drawn on its owner's screen only.
- Rules a ball set must keep: every number readable, solids and stripes told apart at a glance, the 8 black, the cue ball plain cream, and each ball's color as in `Theme.BallColors`, because the rules and the HUD name balls by color. Textures come from `tools/BallTextures.py`; a set with its own textures needs its own uploaded images and Daniel's OK.

## Shot effects, victories and emotes

- **Effects:** a `Trail` on the cue ball for the shooter's shot. `Colors` (one or more), `Lifetime`, `Width` (a share of the ball's radius), `Light` (light emission). `effectNone` has no colors and draws nothing.
- **Victories:** a pose (`Pose`, `Seconds`) and a burst of confetti (`Burst` colors, `BurstCount`, `Rise` above the head).
- **Emotes:** a pose and its length.
- **Poses** (`Theme.Cosmetics.Poses`): a list of keyframes, each a time and degrees per R6 joint (`Neck`, `Right Shoulder`, `Left Shoulder`, `Right Hip`, `Left Hip`, `RootJoint`). Played on the joints' `Transform`, eased between keyframes, and put back exactly at the end. A real animation can replace a pose later: keep the pose's name, play it in `CharacterPose.play`.
- ParticleEmitters, Trails and lights don't draw inside a ViewportFrame, so previews and the opening use parts and 2D sparkles instead.

## The box

- `BoxModel.build(look, at)` builds a darker plinth, the body with corner posts and a band, a lid with a rim, a strap and a latch on a plate, on a hinge along the back top edge, and a neon glow slab inside that shows as the lid lifts (2026-12-31, U18). Colors per box in `Theme.Cosmetics.Boxes` (`cue`, `balls`, `style`: `Body`, `Lid`, `Trim`, `Base`, `Glow`; `Glow` is the box's own colour, never a rarity's); sizes `BoxSize`, `BoxLidHeight`, `BoxTrim` and `BoxShape`.
- A replacement model needs: its pivot at the middle of the body's bottom, the lid's parts separate from the body's, the hinge line along the back top edge, and an inner glow part. `BoxModel.pose(box, { rock, sway, lift, squash, open })` places it each frame and `BoxModel.setGlow(box, color)` colours the glow; keep those meanings and the opening needs no change.

## The opening (`Theme.Cosmetics.Opening`)

In order, about 1.3 s to the lid: the camera eases from `CameraStart` to `CameraEnd` over `CameraSeconds` while the box bobs and sways (`BobHeight`, `BobSeconds`, `SwayDegrees`); the anticipation, identical for every result: a squash (`Squash`, `SquashSeconds`) and shakes that grow (`ShakeCycles`, `ShakeFromDegrees` → `ShakeToDegrees`, `ShakeSeconds`); the lid flies open past `LidOpenDegrees` and settles (`LidOvershoot`, `LidSeconds`) as the box stretches out of its squash (`Stretch`), with a cream flash (`FlashSeconds`, `FlashSize`). Only then does the real rarity show: the inside glow, a halo of soft rings behind the box (`HaloRings`, `HaloSize`) and the tier's effect from `Tiers` (Common: a clean pop of sparkles; Uncommon: a ring burst; Rare: turning beams and sparkles; Epic: long soft rays, beams, a second burst and a held showcase; Legendary, unused by any cosmetic yet, a little more of each). All 2D pieces over the view, at most `MaxPieces` per opening (`MotionMaths.budget` cuts a tier down to fit). The item rises `RiseHeight` over `RiseSeconds` and is held turning (`ShowcaseTurn`) for its tier's `Hold`, then the result card springs in: the item's preview turning, a NEW! tag in the rarity's colour (or the Coins back for a duplicate), name, rarity, the kind's collection count filling ("Cues 4/9"), line, Equip and Close. `ViewSize` is the view's size at 1080p, `Ambient`, `Light` and `LightDirection` its lighting. Sounds come from `Config.Sounds` today; give the opening its own when Daniel picks them.

Rules the opening must keep: the result never shows before the lid opens (no rarity colour anywhere before it), a tier never shows a higher tier first, nothing spins through other items, no "almost" moments, Skip and Reduced motion always work, and the shop behind doesn't update until the card shows.

## Shop and Inventory UI

- Built on the kit (`Panel`, `Card`, `Ui.kitButton`, `Panel.mainButton`, `Panel.tabs`), so restyling the kit restyles them.
- Shop tabs: Abilities, Daily Shop, Boxes, Cosmetics, Passes, Gifts. Daily and Cosmetics are grids of cards (`ShopDailyColumns`): the icon on a dark tile, the kind's tag, the name, the rarity, and a buy button that asks first. Boxes are wide cards with every chance listed.
- Inventory: kind tabs, a rarity filter, a 3D preview (`InventoryPreview`), a grid of tiles (`InventoryTile`, outlined in the rarity's color, mint when equipped, cream when chosen, dimmed when locked, "NEW" in mint).
- Rarity colors are `Theme.Menu.Rarity`. The Common grey is hard to read on cream (seen in the Inventory and the shop): worth a darker Common.
- The lobby's Inventory button (B) uses `Theme.Kit.Colors.PastelPeach`, our own provisional pastel.

## Open questions for Daniel

- The look of every cosmetic, the box and the opening (all placeholders).
- Sounds for the opening and the reveal card.
- Whether ball sets should go further than the edge and glow (textured sets), within the rules above.
- Rarity colours: Uncommon's green sits next to mint (equipped, the main action) and Rare's blue next to side blue. The art director recommends tan `#C2927B` for Uncommon.

## The art director's first look (2026-12-16)

Not built yet; for the art pass. Worst first:

1. **Readability.** The rarity line ("COMMON · Cues"), "NEW!" and locked tile names are too pale. `Theme.Menu.Rarity.Common` to `#5E594F`, rarity words bold 17 px, "NEW!" as a mint tag with ink text, tile names always cream and 13 px or more, with locked shown by a dark veil over the icon.
2. **The opening's stage.** The shop shows through a grey veil under the box. Fade the shop out, put the ViewportFrame on an opaque `#171513` stage with tan corner brackets, a glow ring in the rarity's colour, and boxes with tan trim, never gold (Style Box: Body `#D6AFDE`, Lid `#E5D1DA`), with the 2D box icons drawn from the same colours and sparkles in the rarity's colour.
3. **The Inventory's detail area.** "Equipped" should be a dark 220 × 44 box (a mint Equip button when owned and not equipped); mark the equipped tile with a mint corner check instead of an outline that looks like Uncommon's; frame the preview cue to fill about 85% of its tile.

Also: the result card should use `Panel.shell`'s card (tan brackets, dot texture); the Clap icon reads as a restroom sign; the Boxes tab's buy buttons should be pastel beige so mint stays the one main action (Open).

## The storyboard abilities' placeholders (2026-12-19)

Development prototypes, functional looks only, all in `Theme.AbilityLooks` and drawn in `Client/ItemEffects.luau` and `Client/AbilityInput.luau`. Nothing here is a design decision; each is for the visual pass to replace.

- **Selection:** the selected square uses the gold picking outline; the storyboard asks for white.
- **Use animation:** a slim bar over the ability squares with the name above it (cream with an ink outline), filling for `ActivationSeconds`.
- **Placement preview:** a see-through white outline (red where it can't go, with the reason above the squares). Spring Pad: a block over the nearest cushion. Barrier: a block on the felt, turned with the wheel or R. Vortex and Freeze Space: a flat disc.
- **Spring Pad:** a gold block with a cream strike face, cracks after its first hit, a grey spring that pops out on each hit, chips and a fade on the second; rings when placed.
- **Barrier:** a cream block on an ink base, cracks after its first hit, cream chips and a fade when it breaks.
- **Vortex:** a violet disc with a cream edge and three cream arcs turning once every 4 s.
- **Freeze Space:** a pale icy disc with a cream edge.
- **200% Shot:** the meter's orange stretch rescales to reach 200%.
- **Bomb Ball, Infinite Spin, Parry:** no effect yet beyond the use banner; Parry shows "Parried!" in the refusal badge to the player it stops.
- **Missing:** the aim line doesn't show barriers, vortices or spaces; no sounds for any of them.
- **Readability found in the 2-player test (2026-12-21):** from above, a placed Barrier (a long cream bar with cracks) looks a lot like the cue stick lying beside the cue ball. It needs a shape or colour the cue never has.
- **Ratio (2026-12-21):** while marking, a flat ring on the ball under the mouse (mint when the marker is in the sweet window) and the text "Ratio 7:3 ★" above the squares stand in for the storyboard's ratio marker. Needs a real marker drawn on the ball and a hit effect when the boost fires (the shot log already records it: `Simulate` sets `sim.ratio`). Nobody else sees the mark yet.
- **Ball in hand against a barrier:** a small red line above the squares ("Can't put the cue ball in a barrier"), the same label placement uses. Small at 1080p; a proper badge in the visual pass.
- **Parry:** only the blocked player is told ("Parried!"); the player whose Parry worked sees nothing. A small "Parry blocked it" moment for both is wanted.

## Profile, end-screen rewards and Training (2026-12-25)

- **End screen rewards** (`Theme.ProgressUi.EndRewards`, Client/EndScreen): a "Rewards" band, the coin (34 px) with "+N Coins · +N XP" in ink bold at 26 px, "Level N" at 22 px with a 260 × 14 px mint bar, each achievement as a tinted row (`RowTint`) with a mint tick square, its name at 21 px and a small coin with its Coins, then mastery and box lines at 17 px. "LEVEL UP!" is a mint tag beside the level. Find a match turns mint whenever Rematch is gone (a leaver, someone said no, or the card lingering after the reset), so the card always has one main action. One art-director round (2026-12-25), its 3 fixes built; still open from it: the empty space above the buttons when no status line shows, and "Closes in N" may read faint.
- **The Profile** (Client/ProfilePanel, `Theme.ProgressUi.Profile`): built on the kit panel (head with avatar, level and XP bar; Games tiles; Mastery rows; Achievements; Collection bars). Not yet reviewed by the art director: due with the next visual pass.
- **The Play panel's Training band** now sits between Quick Play and the tables (`Theme.Menu.PlayTrainingOrder`), with two pastel buttons and a grey note.
- **For Daniel:** all three looks, and whether achievements also deserve a short toast in the lobby.

## More cosmetics and collections (2026-12-25)

26 more placeholders (47 in all), each a Theme entry drawn by the existing code, so none needed a new asset: 9 cues (Walnut, Pastel, Steel, Marble, Candy Cane with a two-color shift, Frost, Carbon, Gilded Ebony, Celestial), 4 ball sets (Retro, Silver Rim, Frosted, Celestial: outline colors and a cue-ball glow only, so every ball reads the same), 6 shot effects (Ink Line, Soft Light, Frost Trail, Stardust, Electric, Confetti Trail), 4 victories (Spotlight, Snow Burst, Starfall, Trophy) and 3 emotes (Bow, Cheer, Thumbs Up, with two new R6 poses, `bow` and `thumbs`).

Every cosmetic now belongs to one of 6 collections (`Cosmetics.COLLECTIONS`: Classic, Winter, Modern, Celestial, Retro, Luxury), shown on the Inventory's detail line ("RARE · Cues · Winter") and as one "Sets" line of owned out of each set in the Profile. For the art pass: give each collection one shared accent so a set reads as a set, and replace the code-drawn icons per item. Names, rarities, prices and which are box-only are placeholders for Daniel. Cosmetics never touch a shot: cue colors only, never shape, length or tip.

## Environment assets waiting on Daniel (2026-12-28)

None of these are uploaded. Each needs Daniel's OK first (CLAUDE.md: ask before uploading assets). The premium look works without them; these are its biggest remaining gaps.

1. **A winter-sunset skybox:** six 1024 × 1024 faces (Bk, Dn, Ft, Lf, Rt, Up) of a warm sunset: rose and amber at the horizon, mauve going to dusk blue overhead, thin high cloud, with the sun's glow at the bearing of `Lighting.ClockTime` 18.0 (GeographicLatitude 41). It fills `Theme.Winter.Skybox`. A local version was made and checked on 2026-12-14 (PoolHangout-Validation). Today the haze hides the default sky's blue, but at the cost of a hazier skyline.
2. **Oak deck MaterialVariant:** a 1024 px color, normal and roughness set of long oak boards, matte oil finish, pale-to-honey tones, studs per tile matching the planks (`Theme.Premium.Parts.Deck`). Roblox's WoodPlanks repeats visibly from the opening's camera.
3. **Walnut rail MaterialVariant:** a fine straight grain in a dark walnut, low gloss, for the table rails and body; Roblox's Wood is coarse at the top-down view's scale.
4. **City facade atlases:** two or three 512 px window-grid textures (office glass, brick with sashes, stone) with a few lit rooms baked in, for the mid and far city's boxes, which are SmoothPlastic or Glass with neon bars today.
5. **Foliage cards (optional):** a leaf-cluster texture with alpha for planter trees, if the part clusters ever cost too much on phones.

## Launch polish looks for the art director (U17-U20, M20; 2026-12-31)

All built in code, nothing uploaded, none rendered or reviewed yet. Each is a first look waiting on Daniel's OK. For each one, take the screenshot named below at 1920 × 1080, and on a phone in the Device Simulator where it says so. Repeat with the Reduced motion shot camera wherever something moves: it should be instant or fade only.

| Look | Where (numbers) | What to screenshot |
| --- | --- | --- |
| UI motion (U17) | `Client/Motion`, `Theme.Motion` | A panel mid-spring opening (record it), a kit button held down, the end screen's Coins/XP counting, LEVEL UP! popping, the ability bar's "+4" |
| Box opening (U18) | `Client/BoxModel`, `Client/BoxReveal`, `Theme.Opening`, `Theme.BoxShape` | A Common and an Epic box: idle, the shake, the lid flying open, the item rising, the final card with NEW! and the collection bar |
| Game feel on the table (U19) | `Client/FeelDraw`, `Theme.Feel` | The cue-strike puff; a break's ring; Power Shot at 130% (shockwave and bigger flames); a legal 8's gold burst; a parry's rail flash |
| Abilities' identities (U19) | `Theme.Feel.Items` | One frame each, as it's used/placed and as it goes: Freeze and Freeze Space crystals, Oil ripple, Pocket Block slam, Spring Pad sparkle, Barrier dust, Vortex swirl, Power Shot embers, 200% Shot twin flash, Bomb Ball embers, Infinite Spin comet, Ratio split, Parry flash, Blast echo |
| Foul and match end (U19) | `Client/GameFeel`, `Theme.Feel` | A foul's red edge pulse at its peak; the winner's confetti and the loser's motes behind the end card; Reduced motion's edge glow |
| Animated cosmetics (M20) | `Client/CosmeticLooks`, `Client/CosmeticPreview`, `Theme.CosmeticMotion` | The Aurora, Celestial, Ember, Frost and Gilded Ebony cues in play and in the Inventory preview; the Neon and Celestial ball sets' breathing cue ball; the Spark, Comet, Frost, Stars, Electric, Rainbow and Confetti trails behind a fast shot; the Fireworks, Starfall, Snowfall, Trophy and Spotlight victories |
| Animated items' icons (U20) | `Client/CosmeticIcons` (`hintMotion`) | The Inventory's cue, shot effect and victory grids: the animated items get a soft diagonal wash of their colours, and the cues a painted shaft. Check they read as "special" next to the still ones and that no icon gets lost against the wash |
| Next up (U20) | `Client/NextUp`, `Client/GoalText`, `Theme.ProgressUi.NextUp` | The lobby with the card under the level card (player list on and off, a phone), with 2 goals and with an affordable buy (3 rows); the end screen's rewards band with the goals under it |
| Welcome bonus line (U20) | `Theme.ProgressUi.EndWelcomeNote` | The end screen with `Config.Progress.Coins.NewPlayerGames` above 0 in Studio (it's off by default) |
| Panel states (U20) | `Panel.note`, `Panel.confirm`, `Theme.Menu` Loading/NoMatch/Refused texts | The Inventory with a filter that matches nothing; any shop button's "Buy for …?" and "Need … more"; a refusal note (red) in the ability shop, the cosmetic shop and the Inventory |
