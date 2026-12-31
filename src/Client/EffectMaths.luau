--!strict
-- The numbers behind the table's effects, with no Roblox services, so Lune tests them (tests/effectmaths.spec.luau):
-- how big a hit's screen shake is and how it dies away, and where a blocked pocket's round lid sits. Display only.

local EffectMaths = {}

export type ShakeLook = {
	FromShare: number,
	Least: number,
	Hard: number,
	Most: number,
	MostShare: number,
	Seconds: number,
	Turns: number,
}

-- The shake for a hit at `share` of normal full speed, in pixels on a 1080-pixel-high screen: none under FromShare, up
-- to Hard at full speed, and on up to Most for the break and Power Shots, which hit harder than that
function EffectMaths.shakeFor(share: number, look: ShakeLook): number
	if share < look.FromShare then
		return 0
	elseif share <= 1 then
		return look.Least + (look.Hard - look.Least) * (share - look.FromShare) / (1 - look.FromShare)
	end
	return look.Hard + (look.Most - look.Hard) * math.min((share - 1) / (look.MostShare - 1), 1)
end

-- How far the picture is off `at` seconds into a shake of `pixels`: across and up, never past `pixels`, dying away to
-- nothing at Seconds
function EffectMaths.shakeAt(at: number, pixels: number, look: ShakeLook): (number, number)
	if at < 0 or at >= look.Seconds then
		return 0, 0
	end
	local left = 1 - at / look.Seconds
	local reach = pixels * left * left
	local angle = 2 * math.pi * look.Turns * at / look.Seconds
	-- Two speeds, so it rattles rather than circles
	return reach * math.cos(angle) * 0.8, reach * math.sin(1.7 * angle) * 0.6
end

-- How far past the lid's line (the pocket's jaws, where balls bounce) the middle of a round lid `radius` across the
-- middle goes, for a pocket whose own middle is `pocket` past it: over the pocket, but never over the felt, so it can't
-- cover a ball resting against the lid
function EffectMaths.lidOut(pocket: number, radius: number): number
	return math.max(pocket, radius)
end

return EffectMaths
