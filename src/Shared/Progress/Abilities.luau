--!strict
-- Every ability a player can own (docs/PROGRESSION.md): its stable id, name, one line for players, category, rarity,
-- icon, how it plays and where it's unlocked. Pure, so Lune tests it.
--
-- `live` abilities can be equipped and play in games today: the 5 items built in Phase 3, each played by Shared/Items
-- under the same id. The storyboard's 9 wait on Daniel's approved specs (docs/ABILITIES.md) with `live` false: they
-- show in the collection and the shop as "Coming soon", and nothing can unlock, equip or award them yet.

local Abilities = {}

export type Rarity = "Common" | "Uncommon" | "Rare" | "Epic"
export type Category = "Placement" | "Enhancer"
export type Ability = {
	id: string,
	name: string,
	line: string,
	category: Category,
	rarity: Rarity,
	-- The icon ItemIcons draws (a key, so the art pass can swap the drawing without touching the catalog)
	icon: string,
	-- Plays in games now, through Shared/Items under `id`
	live: boolean,
	-- Where its rules are written: Shared/Items for live ones, its docs/ABILITIES.md section otherwise
	spec: string,
	-- "starter" (every player owns it) or "shop" (unlocked with Coins)
	unlock: string,
}

Abilities.RARITIES = { "Common", "Uncommon", "Rare", "Epic" } :: { Rarity }
Abilities.CATEGORIES = { "Placement", "Enhancer" } :: { Category }

-- In the order the collection lists them: live first, then the storyboard's, each by rarity
Abilities.LIST = {
	-- Built in Phase 3. Rarities proposed, waiting on Daniel
	{
		id = "powerShot",
		name = "Power Shot",
		line = "Hit harder: up to 150% power for the rest of your turn",
		category = "Enhancer",
		rarity = "Common",
		icon = "powerShot",
		live = true,
		spec = "Shared/Items",
		unlock = "starter",
	},
	{
		id = "freeze",
		name = "Freeze",
		line = "Pick a ball: it can't move, and balls bounce off it, until after their next turn",
		category = "Placement",
		rarity = "Common",
		icon = "freeze",
		live = true,
		spec = "Shared/Items",
		unlock = "starter",
	},
	{
		id = "oilSlick",
		name = "Oil Slick",
		line = "Pick a spot: balls roll farther across the oil",
		category = "Placement",
		rarity = "Common",
		icon = "oilSlick",
		live = true,
		spec = "Shared/Items",
		unlock = "starter",
	},
	{
		id = "blastBall",
		name = "Blast Ball",
		line = "The first ball you hit blasts the balls around it away",
		category = "Enhancer",
		rarity = "Uncommon",
		icon = "blastBall",
		live = true,
		spec = "Shared/Items",
		unlock = "shop",
	},
	{
		id = "pocketBlock",
		name = "Pocket Block",
		line = "Pick a pocket: a lid blocks it until after their next turn",
		category = "Placement",
		rarity = "Uncommon",
		icon = "pocketBlock",
		live = true,
		spec = "Shared/Items",
		unlock = "shop",
	},
	-- The storyboard's 9, waiting on their specs
	{
		id = "barriers",
		name = "Barriers",
		line = "Place a wall anywhere on the felt; it breaks after two hits",
		category = "Placement",
		rarity = "Common",
		icon = "barriers",
		live = false,
		spec = "docs/ABILITIES.md#barriers",
		unlock = "shop",
	},
	{
		id = "springPad",
		name = "Spring Pad",
		line = "Put a pad on a cushion: it launches the ball that hits it, twice",
		category = "Placement",
		rarity = "Common",
		icon = "springPad",
		live = false,
		spec = "docs/ABILITIES.md#spring-pad",
		unlock = "shop",
	},
	{
		id = "shot200",
		name = "200% Shot",
		line = "One shot at up to double power",
		category = "Enhancer",
		rarity = "Common",
		icon = "shot200",
		live = false,
		spec = "docs/ABILITIES.md#200-shot",
		unlock = "shop",
	},
	{
		id = "vortex",
		name = "Vortex",
		line = "A swirl on the felt pulls passing balls toward its middle",
		category = "Placement",
		rarity = "Uncommon",
		icon = "vortex",
		live = false,
		spec = "docs/ABILITIES.md#vortex",
		unlock = "shop",
	},
	{
		id = "freezeSpace",
		name = "Freeze Space",
		line = "An icy patch where balls glide with no friction",
		category = "Placement",
		rarity = "Uncommon",
		icon = "freezeSpace",
		live = false,
		spec = "docs/ABILITIES.md#freeze-space",
		unlock = "shop",
	},
	{
		id = "parry",
		name = "Parry",
		line = "Turn back the other side's next ability",
		category = "Enhancer",
		rarity = "Uncommon",
		icon = "parry",
		live = false,
		spec = "docs/ABILITIES.md#parry",
		unlock = "shop",
	},
	{
		id = "ratio",
		name = "Ratio",
		line = "Mark a ball, time the marker, and it splits where you stopped it",
		category = "Enhancer",
		rarity = "Rare",
		icon = "ratio",
		live = false,
		spec = "docs/ABILITIES.md#ratio",
		unlock = "shop",
	},
	{
		id = "bombBall",
		name = "Bomb Ball",
		line = "Your cue ball bursts on its first hit, scattering the balls near it",
		category = "Enhancer",
		rarity = "Rare",
		icon = "bombBall",
		live = false,
		spec = "docs/ABILITIES.md#bomb-ball",
		unlock = "shop",
	},
	{
		id = "infiniteSpin",
		name = "Infinite Spin",
		line = "Spin as far as the cue ball goes, for one shot",
		category = "Enhancer",
		rarity = "Epic",
		icon = "infiniteSpin",
		live = false,
		spec = "docs/ABILITIES.md#infinite-spin",
		unlock = "shop",
	},
} :: { Ability }

local byId: { [string]: Ability } = {}
for _, ability in Abilities.LIST do
	byId[ability.id] = ability
end

function Abilities.get(id: unknown): Ability?
	return if type(id) == "string" then byId[id] else nil
end

-- Can be owned, equipped and awarded now
function Abilities.isLive(id: unknown): boolean
	local ability = Abilities.get(id)
	return ability ~= nil and ability.live
end

return Abilities
