--!strict
-- For the specs: how wide a line of HUD text draws, in Theme.Font (Roboto Condensed Bold), without Roblox's
-- TextService. Each character's advance is Roboto's, in 2048ths of the font size, times CONDENSED, the share a
-- condensed bold face keeps of it, with SAFETY on top, so the model errs wide: a line it says fits, fits.
local TextWidth = {}

local ADVANCE: { [string]: number } = {
	a = 1114,
	b = 1124,
	c = 1047,
	d = 1127,
	e = 1058,
	f = 709,
	g = 1124,
	h = 1102,
	i = 497,
	j = 489,
	k = 1014,
	l = 497,
	m = 1751,
	n = 1104,
	o = 1141,
	p = 1124,
	q = 1134,
	r = 677,
	s = 1031,
	t = 654,
	u = 1102,
	v = 968,
	w = 1502,
	x = 991,
	y = 947,
	z = 991,
	A = 1336,
	B = 1275,
	C = 1333,
	D = 1343,
	E = 1164,
	F = 1132,
	G = 1395,
	H = 1460,
	I = 557,
	J = 1130,
	K = 1284,
	L = 1102,
	M = 1788,
	N = 1460,
	O = 1408,
	P = 1292,
	Q = 1408,
	R = 1261,
	S = 1217,
	T = 1222,
	U = 1328,
	V = 1303,
	W = 1817,
	X = 1284,
	Y = 1230,
	Z = 1226,
	[" "] = 507,
	["."] = 539,
	[","] = 393,
	[":"] = 485,
	["-"] = 552,
	["+"] = 1134,
	["%"] = 1500,
	["("] = 684,
	[")"] = 696,
	["?"] = 946,
	["!"] = 516,
	["'"] = 349,
	["/"] = 824,
}
local DIGIT = 1150
local UNKNOWN = 1400 -- anything else counts as wide
TextWidth.CONDENSED = 0.92
TextWidth.SAFETY = 1.08

-- The width of `text` drawn at `size`
function TextWidth.measure(text: string, size: number): number
	local units = 0
	for _, code in utf8.codes(text) do
		local char = utf8.char(code)
		units += ADVANCE[char] or (if string.match(char, "%d") then DIGIT else UNKNOWN)
	end
	return units / 2048 * size * TextWidth.CONDENSED * TextWidth.SAFETY
end

return TextWidth
