--!strict
-- Every cosmetic: what a player can own and show, never anything that changes a shot (docs/PROGRESSION.md:
-- Cosmetics). Pure, so Lune tests it. A cosmetic's id is forever: its look (the `look` key into the client's Looks,
-- its icon and preview) can be redrawn or replaced by final art without touching who owns it.
--
-- Every item here is a working placeholder (docs/VISUAL_HANDOFF.md): plain colors and simple effects in code, until the
-- art pass replaces each look. Rarities, prices and which box holds what are placeholders until Daniel approves.

local Cosmetics = {}

-- The kinds, in the inventory's tab order, and the one equipped by default in each (owned by everyone)
Cosmetics.KINDS = { "cue", "balls", "effect", "victory", "emote" }
Cosmetics.KIND_NAMES = {
	cue = "Cues",
	balls = "Ball sets",
	effect = "Shot effects",
	victory = "Victories",
	emote = "Emotes",
} :: { [string]: string }
Cosmetics.DEFAULTS = {
	cue = "cueClassic",
	balls = "ballsClassic",
	effect = "effectNone",
	victory = "victoryCheer",
	emote = "emoteWave",
} :: { [string]: string }

-- Collections: themed sets across the kinds, in the inventory's order. Each has a short line for its header
Cosmetics.COLLECTIONS = { "Classic", "Winter", "Modern", "Celestial", "Retro", "Luxury" }
Cosmetics.COLLECTION_LINES = {
	Classic = "The house look and its first variations",
	Winter = "Frost, snow and the rooftop's Christmas",
	Modern = "Clean lines, steel and carbon",
	Celestial = "Stars, comets and the night sky",
	Retro = "Old-school colors and bold ink",
	Luxury = "Gold, ebony and fireworks",
} :: { [string]: string }

export type Kind = "cue" | "balls" | "effect" | "victory" | "emote"
export type Cosmetic = {
	id: string,
	kind: Kind,
	name: string,
	-- One short line for the inventory and the reveal
	line: string,
	rarity: string,
	-- The client's Looks entry that draws it (cue colors, a ball set, a trail, a confetti burst, a pose)
	look: string,
	-- The code-drawn icon in Client/CosmeticIcons, by name, until real icons replace it
	icon: string,
	-- How its preview shows it: "cue" (a turning cue), "balls" (a row of balls), "effect" (a ball rolling with the
	-- trail), "victory" or "emote" (an avatar playing it)
	preview: string,
	-- How it can be had: "default" (everyone owns it), "box" (only from boxes), "shop" (boxes, the daily shop and the
	-- shop's Cosmetics tab)
	source: string,
	-- False for an item not ready to give or sell: it shows as "Coming soon"
	live: boolean,
	-- The set it belongs to (COLLECTIONS), for collection progress in the inventory and the Profile
	collection: string,
}

local function item(
	id: string,
	kind: Kind,
	name: string,
	line: string,
	rarity: string,
	source: string,
	collection: string,
	look: string?
): Cosmetic
	return {
		id = id,
		kind = kind,
		name = name,
		line = line,
		rarity = rarity,
		look = look or id,
		icon = id,
		preview = kind,
		source = source,
		collection = collection,
		live = true,
	}
end

Cosmetics.LIST = {
	-- Cues: the stick's colors and finish; its shape, length and tip never change, so aiming is the same with any cue
	item(
		"cueClassic",
		"cue",
		"Classic Cue",
		"The house cue: warm wood and a dark grip",
		"Common",
		"default",
		"Classic"
	),
	item("cueMaple", "cue", "Maple Cue", "Pale maple with a cream grip", "Common", "shop", "Classic"),
	item("cueMint", "cue", "Mint Cue", "A cool mint shaft and a white grip", "Uncommon", "shop", "Modern"),
	item("cueEmber", "cue", "Ember Cue", "Dark wood with coals that glow and fade", "Rare", "shop", "Luxury"),
	item("cueAurora", "cue", "Aurora Cue", "The northern lights flowing up the shaft", "Epic", "box", "Celestial"),
	item("cueWalnut", "cue", "Walnut Cue", "Deep walnut with a brass ferrule", "Common", "shop", "Classic"),
	item("cuePastel", "cue", "Pastel Cue", "Soft pink and sky blue", "Common", "shop", "Retro"),
	item("cueSteel", "cue", "Steel Cue", "Brushed steel and a black grip", "Uncommon", "shop", "Modern"),
	item("cueMarble", "cue", "Marble Cue", "Cream marble with a grey grip", "Uncommon", "shop", "Luxury"),
	item(
		"cueCandy",
		"cue",
		"Candy Cane Cue",
		"Red and white, shifting like a candy cane",
		"Uncommon",
		"shop",
		"Winter"
	),
	item("cueFrost", "cue", "Frost Cue", "Icy blue with a cold shimmer drifting along it", "Rare", "shop", "Winter"),
	item("cueCarbon", "cue", "Carbon Cue", "Matte carbon with a mint ferrule", "Rare", "shop", "Modern"),
	item(
		"cueEbony",
		"cue",
		"Gilded Ebony Cue",
		"Black ebony, with a gold glint down its length",
		"Epic",
		"box",
		"Luxury"
	),
	item(
		"cueCelestial",
		"cue",
		"Celestial Cue",
		"Night blue drifting into violet, and a passing star",
		"Epic",
		"box",
		"Celestial"
	),
	-- Ball sets: on your own screen; numbers, solids, stripes, the 8 and the cue ball always read the same
	item("ballsClassic", "balls", "Classic Set", "The table's own balls", "Common", "default", "Classic"),
	item("ballsInk", "balls", "Bold Ink Set", "Thicker outlines, easy to read", "Common", "shop", "Retro"),
	item("ballsGold", "balls", "Gold Rim Set", "A gold outline on every ball", "Uncommon", "shop", "Luxury"),
	item(
		"ballsNeon",
		"balls",
		"Neon Set",
		"Bright outlines and a cue ball whose glow breathes",
		"Rare",
		"box",
		"Modern"
	),
	item("ballsRetro", "balls", "Retro Set", "Warm brown outlines", "Common", "shop", "Retro"),
	item("ballsSteel", "balls", "Silver Rim Set", "A silver outline on every ball", "Uncommon", "shop", "Modern"),
	item("ballsFrost", "balls", "Frosted Set", "Icy outlines and a frosty cue ball", "Uncommon", "shop", "Winter"),
	item(
		"ballsCelestial",
		"balls",
		"Celestial Set",
		"Violet outlines and a softly breathing starlit cue ball",
		"Rare",
		"box",
		"Celestial"
	),
	-- Shot effects: a trail behind your cue ball on your shots, seen by everyone at the table
	item("effectNone", "effect", "No Effect", "Just the shot", "Common", "default", "Classic"),
	item(
		"effectChalk",
		"effect",
		"Chalk Dust",
		"A puff of blue chalk behind the cue ball",
		"Common",
		"shop",
		"Classic"
	),
	item("effectSpark", "effect", "Sparks", "Hot sparks fly off behind your shots", "Uncommon", "shop", "Retro"),
	item("effectComet", "effect", "Comet", "A long blazing tail and a sparkling head", "Rare", "box", "Celestial"),
	item("effectRainbow", "effect", "Rainbow Trail", "Every color, running down a long tail", "Epic", "box", "Retro"),
	item("effectInk", "effect", "Ink Line", "A crisp dark line behind your shot", "Common", "shop", "Retro"),
	item("effectSoft", "effect", "Soft Light", "A gentle cream glow", "Common", "shop", "Classic"),
	item("effectFrost", "effect", "Frost Trail", "Icy sparkle and frost behind the ball", "Uncommon", "shop", "Winter"),
	item(
		"effectStars",
		"effect",
		"Stardust",
		"Gold and white stars scatter behind your shots",
		"Rare",
		"shop",
		"Celestial"
	),
	item("effectElectric", "effect", "Electric", "A crackling cyan bolt that throws sparks", "Rare", "box", "Modern"),
	item(
		"effectConfetti",
		"effect",
		"Confetti Trail",
		"Party colors running behind every shot, with confetti",
		"Epic",
		"box",
		"Luxury"
	),
	-- Victory: plays on your character when your side wins, for everyone nearby
	item("victoryCheer", "victory", "Cheer", "Arms up for the win", "Common", "default", "Classic"),
	item("victoryConfetti", "victory", "Confetti", "A burst of confetti", "Uncommon", "shop", "Retro"),
	item("victoryFireworks", "victory", "Fireworks", "Three rockets burst over your head", "Rare", "box", "Luxury"),
	item(
		"victorySpotlight",
		"victory",
		"Spotlight",
		"A warm spotlight eases onto the winner",
		"Uncommon",
		"shop",
		"Modern"
	),
	item("victorySnow", "victory", "Snow Burst", "Snow drifts down all around you", "Uncommon", "shop", "Winter"),
	item("victoryStars", "victory", "Starfall", "Stars drift down around the winner", "Rare", "shop", "Celestial"),
	item("victoryTrophy", "victory", "Trophy", "A golden shower and a turning golden halo", "Epic", "box", "Luxury"),
	-- Emotes: play one any time you're not shooting, with G
	item("emoteWave", "emote", "Wave", "A friendly wave", "Common", "default", "Classic"),
	item("emoteClap", "emote", "Clap", "Clap for a good shot", "Common", "shop", "Classic"),
	item("emoteThink", "emote", "Think", "Hmm, which ball next?", "Uncommon", "shop", "Modern"),
	item("emoteSpin", "emote", "Spin", "A happy spin", "Rare", "box", "Retro"),
	item("emoteBow", "emote", "Bow", "A polite bow: good game", "Common", "shop", "Classic"),
	item("emoteCheer", "emote", "Cheer", "Cheer your teammate on", "Uncommon", "shop", "Modern"),
	item("emoteThumbs", "emote", "Thumbs Up", "Nice shot!", "Uncommon", "shop", "Retro"),
}

local byId: { [string]: Cosmetic } = {}
for _, cosmetic in Cosmetics.LIST do
	byId[cosmetic.id] = cosmetic
end

function Cosmetics.get(id: unknown): Cosmetic?
	return if type(id) == "string" then byId[id] else nil
end

-- Whether a player owning `owned` has `id`: everyone has the defaults
function Cosmetics.owns(owned: { [string]: boolean }, id: string): boolean
	local cosmetic = byId[id]
	return cosmetic ~= nil and (cosmetic.source == "default" or owned[id] == true)
end

-- Every cosmetic of one kind, in catalog order
function Cosmetics.ofKind(kind: string): { Cosmetic }
	local list = {}
	for _, cosmetic in Cosmetics.LIST do
		if cosmetic.kind == kind then
			table.insert(list, cosmetic)
		end
	end
	return list
end

-- How much of kind `kind`'s collection a player has: (owned, of how many), counting live cosmetics only, since one
-- that isn't live can't be got yet, and defaults as owned. The one count for the "Next up" goals, the box opening's
-- card and the Profile (P19, 2026-12-31). `owned` is a set of ids (SaveData.owned or a client's owned list made a set).
function Cosmetics.collection(kind: string, owned: { [string]: boolean }): (number, number)
	local have, total = 0, 0
	for _, cosmetic in Cosmetics.LIST do
		if cosmetic.kind == kind and cosmetic.live then
			total += 1
			if cosmetic.source == "default" or owned[cosmetic.id] == true then
				have += 1
			end
		end
	end
	return have, total
end

-- What a player shows in each kind: their saved choice if they still own it and it's live, else the default
function Cosmetics.equipped(owned: { [string]: boolean }, saved: { [string]: string }): { [string]: string }
	local shown = {}
	for _, kind in Cosmetics.KINDS do
		local id = saved[kind]
		local cosmetic = if id then byId[id] else nil
		shown[kind] = if cosmetic
				and cosmetic.kind == kind
				and cosmetic.live
				and Cosmetics.owns(owned, cosmetic.id)
			then cosmetic.id
			else Cosmetics.DEFAULTS[kind]
	end
	return shown
end

return Cosmetics
