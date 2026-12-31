--!strict
-- The shared UI motion's curves (Client/Motion), with no Roblox services, so Lune tests them
-- (tests/motionmaths.spec.luau). Every share `t` runs 0 to 1 and each curve starts at exactly 0 and ends at exactly 1.

local MotionMaths = {}

function MotionMaths.clamp01(t: number): number
	return math.clamp(t, 0, 1)
end

-- Fast then settling, with no overshoot: for fades, fills and count-ups
function MotionMaths.out(t: number): number
	local u = 1 - MotionMaths.clamp01(t)
	return 1 - u * u * u
end

-- Past the end and back, for a spring: `overshoot` 0 is a plain ease out, and bigger values swing further past 1
-- before settling (about 10% past at 1.7)
function MotionMaths.back(t: number, overshoot: number): number
	local u = MotionMaths.clamp01(t) - 1
	return 1 + (overshoot + 1) * u * u * u + overshoot * u * u
end

-- A number counting from `from` to `to` at share `t` of the way, eased out and rounded, landing exactly on `to`
function MotionMaths.count(from: number, to: number, t: number): number
	if t >= 1 then
		return to
	end
	return math.round(from + (to - from) * MotionMaths.out(t))
end

-- How long after the first item the `index`th of `count` starts: `step` apart, but squeezed so the last one starts
-- no later than `longest`, so a long list never keeps a player waiting
function MotionMaths.stagger(index: number, count: number, step: number, longest: number): number
	if count <= 1 then
		return 0
	end
	return (index - 1) * math.min(step, longest / (count - 1))
end

-- A shake at share `t`: `cycles` back-and-forths whose size grows from `from` to `to`, starting and ending at 0
function MotionMaths.shake(t: number, cycles: number, from: number, to: number): number
	t = MotionMaths.clamp01(t)
	return math.sin(t * cycles * 2 * math.pi) * (from + (to - from) * t)
end

-- Up and back down once: 0 at both ends, 1 halfway
function MotionMaths.pulse(t: number): number
	return math.sin(MotionMaths.clamp01(t) * math.pi)
end

-- `counts` cut down in proportion so they add up to no more than `max` (each rounded down, none below 0), for a
-- bounded number of effect pieces
function MotionMaths.budget(counts: { number }, max: number): { number }
	local total = 0
	for _, count in counts do
		total += math.max(0, count)
	end
	local share = if total > max then max / total else 1
	local cut = {}
	for i, count in counts do
		cut[i] = math.floor(math.max(0, count) * share)
	end
	return cut
end

-- A value from `from` to `to` at eased share `e`
function MotionMaths.lerp(from: number, to: number, e: number): number
	return from + (to - from) * e
end

return MotionMaths
