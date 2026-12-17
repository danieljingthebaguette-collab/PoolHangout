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
	victory = "Victory",
	emote = "Emotes",
} :: { [string]: string }
Cosmetics.DEFAULTS = {
	cue = "cueClassic",
	balls = "ballsClassic",
	effect = "effectNone",
	victory = "victoryCheer",
	emote = "emoteWave",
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
}

local function item(
	id: string,
	kind: Kind,
	name: string,
	line: string,
	rarity: string,
	source: string,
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
		live = true,
	}
end

Cosmetics.LIST = {
	-- Cues: the stick's colors and finish; its shape, length and tip never change, so aiming is the same with any cue
	item("cueClassic", "cue", "Classic Cue", "The house cue: warm wood and a dark grip", "Common", "default"),
	item("cueMaple", "cue", "Maple Cue", "Pale maple with a cream grip", "Common", "shop"),
	item("cueMint", "cue", "Mint Cue", "A cool mint shaft and a white grip", "Uncommon", "shop"),
	item("cueEmber", "cue", "Ember Cue", "Dark wood that glows like coals", "Rare", "shop"),
	item("cueAurora", "cue", "Aurora Cue", "Shifting colors along the whole shaft", "Epic", "box"),
	-- Ball sets: on your own screen; numbers, solids, stripes, the 8 and the cue ball always read the same
	item("ballsClassic", "balls", "Classic Set", "The table's own balls", "Common", "default"),
	item("ballsInk", "balls", "Bold Ink Set", "Thicker outlines, easy to read", "Common", "shop"),
	item("ballsGold", "balls", "Gold Rim Set", "A gold outline on every ball", "Uncommon", "shop"),
	item("ballsNeon", "balls", "Neon Set", "Bright outlines and a glowing cue ball", "Rare", "box"),
	-- Shot effects: a trail behind your cue ball on your shots, seen by everyone at the table
	item("effectNone", "effect", "No Effect", "Just the shot", "Common", "default"),
	item("effectChalk", "effect", "Chalk Dust", "A puff of blue chalk behind the cue ball", "Common", "shop"),
	item("effectSpark", "effect", "Sparks", "Bright sparks trail your shots", "Uncommon", "shop"),
	item("effectComet", "effect", "Comet", "A long glowing tail", "Rare", "box"),
	item("effectRainbow", "effect", "Rainbow Trail", "Every color behind every shot", "Epic", "box"),
	-- Victory: plays on your character when your side wins, for everyone nearby
	item("victoryCheer", "victory", "Cheer", "Arms up for the win", "Common", "default"),
	item("victoryConfetti", "victory", "Confetti", "A burst of confetti", "Uncommon", "shop"),
	item("victoryFireworks", "victory", "Fireworks", "Fireworks over your head", "Rare", "box"),
	-- Emotes: play one any time you're not shooting, with G
	item("emoteWave", "emote", "Wave", "A friendly wave", "Common", "default"),
	item("emoteClap", "emote", "Clap", "Clap for a good shot", "Common", "shop"),
	item("emoteThink", "emote", "Think", "Hmm, which ball next?", "Uncommon", "shop"),
	item("emoteSpin", "emote", "Spin", "A happy spin", "Rare", "box"),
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

-- What a player shows in each kind: their saved choice if they still own it and it's live, else the default
function Cosmetics.equipped(owned: { [string]: boolean }, saved: { [string]: string }): { [string]: string }
	local shown = {}
	for _, kind in Cosmetics.KINDS do
		local id = saved[kind]
		local cosmetic = if id then byId[id] else nil
		shown[kind] = if cosmetic and cosmetic.kind == kind and cosmetic.live and Cosmetics.owns(owned, cosmetic.id)
			then cosmetic.id
			else Cosmetics.DEFAULTS[kind]
	end
	return shown
end

return Cosmetics
