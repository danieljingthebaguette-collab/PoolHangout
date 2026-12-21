# Storyboard tracker

Every requirement in "Pool! Story Board.pdf" (20 pages; pages 3–4, 8 and 20 are blank) against what's built, checked
2026-12-21 against the code, not earlier reports. Status words: **Validated** (built and tested in Studio, with two
players where it matters), **Built, thin testing**, **Partial**, **Prototype** (development only, testers only, never
in normal games), **Not built**, **Needs a decision**, **Visual pass** (functional now, for Astra/Daniel to restyle).

| Page | Requirement | Status | What exists / what's missing |
|---|---|---|---|
| 1 | Map: spacious, nice scenery, a high-rise | Built, visual pass | The rooftop over a 3D city (waiting on Daniel's OK of the direction) |
| 1 | Graphics: simplistic realism, cel-shaded look | Visual pass | Balls have an ink edge; no cel-shading pass yet |
| 1 | Inventory: equip cue, skins, animations, balls, effects | Built, thin testing | Inventory (B): cues, ball sets, shot effects, victories, emotes; equipping saved |
| 1 | Settings, including entering codes | Partial | Settings page built; **codes not built** (needs a decision on what codes give) |
| 1 | Trophy tab: Mastery, Quests, Achievements ("for later") | Not built | Storyboard marks it "for later"; see PROGRESSION.md proposals |
| 1, 5 | Shop: passes, gacha for cues/balls, gifting, daily shop | Partial | Abilities, Daily Shop, Boxes, Cosmetics tabs work with earned Coins; Passes and Gifts "Coming soon" by design (no Robux) |
| 1 | Abilities, dynamic and fun | Prototype | 9 storyboard abilities as development prototypes (below) |
| 1 | Group-focused, 10–13, playtested | Needs playtests | 1v1 and 2v2 tables; no friend playtest yet |
| 2 | Tutorial: blank map, Coach at a table, "go to the table and press E" | Not built | No tutorial room or flow yet. Coach exists as the Studio test opponent |
| 2 | Tutorial: you always break; power shown on the left | Not built | The controls exist (power meter left); the guided step doesn't |
| 2 | Tutorial: spin "top right" | Not built | The spin control is above the power meter (top left), so the tip must name its real place |
| 2 | Tutorial: first pot sets solids/stripes | Not built | The rule is built and tested; the guided step isn't |
| 2 | Tutorial: keep shooting until a miss; F changes the view; Coach does the same | Not built | Rules and F are built |
| 2 | Tutorial: the 8 — illegal pot resets to the last position and explains; legal pot wins | Not built | Needs a table snapshot/restore for the tutorial only |
| 2 | Second Coach (looks different) for the abilities tutorial | Not built | |
| 3 | Abilities tutorial: how abilities are played, given and combined | Not built | Page 3's body is blank: no written steps to follow yet |
| 6 | A tab to invite friends | Built | Invite (X) opens Roblox's invite prompt |
| 7 | Equip ball skins, stick skins, animations, emotes | Built, thin testing | Inventory; emotes on G |
| 9 | "No big banner pop-ups (who breaks, ability banners)" | Needs a decision | The coin flip and the ability name card are still big; Daniel's call on replacing them |
| 9 | Turn vs round wording | Built | Items use "turn"/"shot" as GAME_SPEC defines |
| 9–10 | Your-turn, opponent-turn and lobby layouts | Built, visual pass | Matches the storyboard's screenshots (they are our own screens) |
| 11 | Layout: spin, players, timer, power meter, ball count, 2 ability squares, 4-part bar | Built | |
| 11 | Barriers (Common): wall anywhere, gone after 2 hits | Prototype, validated with 2 players | See ABILITIES.md |
| 11 | Spring Pad (Common): pad on a cushion, +100%, 2 hits | Prototype, validated live | |
| 11 | Vortex (Uncommon): pulls balls to its middle | Prototype | Works; weak at the spec's 30% (measured, ABILITIES.md) |
| 11 | Freeze Space (Uncommon): no friction | Prototype | Creep safeguard so shots end (documented difference) |
| 12 | Ratio (Rare): mark a ball, time a marker, split when hit | Prototype (stand-in) | Marks and times; the hit gives a boost instead of a split (needs a rules decision) |
| 12 | 200% Shot (Common) | Prototype, validated live | No spec text; our reading documented |
| 12 | Bomb Ball (Rare) | Prototype, validated with 2 players | No spec text |
| 12 | Parry (Uncommon) | Prototype, validated with 2 players | No spec text |
| 12 | Infinite Spin (Epic) | Prototype, validated with 2 players | Side spin only (no literal infinite energy) |
| 13–14 | Slot icon; 1 selects (white highlight) without using; left-click activates; 1 again deselects | Prototype | Highlight is gold, not white (visual pass) |
| 14, 16 | ~3 s activation animation that pauses the shot clock; slot 2 moves up | Prototype | Placeholder animation (a filling bar) |
| 16–17 | Pad preview follows the cursor, snaps to the nearest cushion, can't cover pockets; particles and yellow rings on placing | Prototype | Rings built; particles minimal |
| 18 | Pad cracks on the 1st hit, crumbles with a spring popping out on the 2nd; springs up when hit | Prototype, visual pass | Functional placeholders |
| 19 | "A table landing on the opponent and shattering" (animation reference) | Not built | Unclear which ability it belongs to: needs Daniel |
