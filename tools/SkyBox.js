// Paints the winter-sunset skybox's six faces (Shubhan's 2026-12-13 brief; not uploaded: uploading needs Daniel's
// OK). Every pixel is worked out from its direction in the sky, so the faces meet without seams: a gradient from
// gold at the horizon through pink and lavender to deep blue overhead, a warm glow round the sun's bearing (the
// game's own sun is drawn on top, so there's no disc here), low cloud banks lit pink and orange on the sun's side
// and lavender away from it, and wispy high cirrus.
//
//   node tools/SkyBox.js <out folder> [size]      (size defaults to 1024)
//
// Writes Bk, Dn, Ft, Lf, Rt and Up PNGs, named for Roblox's Sky properties (SkyboxBk ...), plus preview.png, a
// strip of the four sides and the top. Roblox's faces: Ft looks along -Z, Bk +Z, Lf +X, Rt -X, Up +Y, Dn -Y (measured in Studio).
// Directions here are world directions; the sun sets toward (-0.95, 0.30) in x and z (Config.City.SunBearingDegrees),
// about 5 degrees up.

const fs = require("fs");
const path = require("path");
const zlib = require("zlib");

const out = process.argv[2];
const size = Number(process.argv[3] || 1024);
if (!out) {
	console.error("usage: node tools/SkyBox.js <out folder> [size]");
	process.exit(1);
}
fs.mkdirSync(out, { recursive: true });

// ---- the look ----
const SUN = norm([-0.95, Math.tan((5 * Math.PI) / 180), 0.3]);
// Sky colors by elevation in degrees, low to high (sRGB 0-255)
const GRADIENT = [
	[-10, [150, 132, 150]], // below the horizon: the haze the city sits in
	[0, [246, 190, 150]], // horizon: gold-peach
	[4, [238, 166, 160]], // pink
	[12, [196, 150, 176]], // rose-lavender
	[24, [140, 132, 182]], // lavender
	[45, [84, 96, 156]], // dusk blue
	[90, [58, 68, 122]], // deep winter blue overhead
];
const GLOW = [255, 196, 120]; // round the sun's bearing, strongest at the horizon
const CLOUD_LIT = [255, 168, 120]; // low clouds facing the sun
const CLOUD_RIM = [250, 150, 160]; // pink rims
const CLOUD_SHADE = [128, 112, 150]; // lavender undersides, away from the sun
const CIRRUS_LIT = [255, 200, 170];
const CIRRUS_FAR = [214, 178, 200];

// ---- helpers ----
function norm(v) {
	const l = Math.hypot(v[0], v[1], v[2]);
	return [v[0] / l, v[1] / l, v[2] / l];
}
const mix = (a, b, t) => [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t];
const clamp = (x, lo, hi) => Math.min(hi, Math.max(lo, x));
const smooth = (e0, e1, x) => {
	const t = clamp((x - e0) / (e1 - e0), 0, 1);
	return t * t * (3 - 2 * t);
};

// 3D value noise from an integer hash, smooth-interpolated, and fractal sums of it
function hash(x, y, z) {
	let h = (x * 374761393 + y * 668265263 + z * 2147483647) | 0;
	h = Math.imul(h ^ (h >>> 13), 1274126177);
	h ^= h >>> 16;
	return (h >>> 0) / 4294967295;
}
function noise(x, y, z) {
	const xi = Math.floor(x), yi = Math.floor(y), zi = Math.floor(z);
	const xf = x - xi, yf = y - yi, zf = z - zi;
	const u = xf * xf * (3 - 2 * xf), v = yf * yf * (3 - 2 * yf), w = zf * zf * (3 - 2 * zf);
	const c = (a, b, d) => hash(xi + a, yi + b, zi + d);
	const x00 = c(0, 0, 0) + (c(1, 0, 0) - c(0, 0, 0)) * u;
	const x10 = c(0, 1, 0) + (c(1, 1, 0) - c(0, 1, 0)) * u;
	const x01 = c(0, 0, 1) + (c(1, 0, 1) - c(0, 0, 1)) * u;
	const x11 = c(0, 1, 1) + (c(1, 1, 1) - c(0, 1, 1)) * u;
	const y0 = x00 + (x10 - x00) * v, y1 = x01 + (x11 - x01) * v;
	return y0 + (y1 - y0) * w;
}
function fbm(x, y, z, octaves) {
	let sum = 0, amp = 0.5, f = 1, total = 0;
	for (let o = 0; o < octaves; o++) {
		sum += amp * noise(x * f, y * f, z * f);
		total += amp;
		amp *= 0.5;
		f *= 2.03;
	}
	return sum / total;
}

function gradient(elev) {
	for (let i = 1; i < GRADIENT.length; i++) {
		if (elev <= GRADIENT[i][0]) {
			const [e0, c0] = GRADIENT[i - 1], [e1, c1] = GRADIENT[i];
			return mix(c0, c1, smooth(0, 1, (elev - e0) / (e1 - e0)));
		}
	}
	return GRADIENT[GRADIENT.length - 1][1];
}

// The sky's color in a world direction
function sky(d) {
	const elev = (Math.asin(clamp(d[1], -1, 1)) * 180) / Math.PI;
	let c = gradient(elev);
	// Toward the sun: a warm glow, widest and strongest on the horizon
	const toSun = d[0] * SUN[0] + d[1] * SUN[1] + d[2] * SUN[2];
	const flat = norm([d[0], 0.0001, d[2]]);
	const bearing = flat[0] * SUN[0] + flat[2] * SUN[2] / Math.hypot(SUN[0], SUN[2]);
	const near = Math.pow(clamp((toSun + 1) / 2, 0, 1), 18);
	const band = Math.pow(clamp((bearing + 1) / 2, 0, 1), 3) * Math.exp(-Math.max(elev, 0) / 9);
	c = mix(c, GLOW, clamp(near * 0.85 + band * 0.45, 0, 0.9));

	// Low cloud banks between about 1 and 16 degrees: stretched sideways, thinning upward
	if (elev > -2 && elev < 22) {
		const s = 2.4;
		const n = fbm(d[0] * s + 11, d[1] * s * 5, d[2] * s - 7, 6);
		const fade = smooth(-1, 2, elev) * (1 - smooth(10, 20, elev));
		const cover = smooth(0.44, 0.6, n) * fade;
		if (cover > 0) {
			// Lit from the sun's side, darker underneath (lower in the bank), pink at the edges
			const lit = clamp((bearing + 1) / 2, 0, 1);
			const under = 1 - smooth(-1, 9, elev + (n - 0.55) * 20);
			let cc = mix(CLOUD_SHADE, CLOUD_LIT, Math.pow(lit, 1.6));
			cc = mix(cc, CLOUD_RIM, (1 - smooth(0.5, 0.75, n)) * 0.6);
			cc = mix(cc, mix(CLOUD_SHADE, [96, 86, 122], 0.5), under * 0.45);
			c = mix(c, cc, clamp(cover * 0.95, 0, 0.95));
		}
	}
	// Mid-level patches (altocumulus) between about 16 and 45 degrees, pink on the sun's side
	if (elev > 12 && elev < 50) {
		const s = 4.5;
		const n = fbm(d[0] * s - 3, d[1] * s * 1.6 + 4, d[2] * s + 2, 5);
		const fade = smooth(12, 22, elev) * (1 - smooth(36, 50, elev));
		const cover = smooth(0.6, 0.72, n) * fade * 0.7;
		if (cover > 0) {
			const lit = Math.pow(clamp((bearing + 1) / 2, 0, 1), 1.4);
			c = mix(c, mix([168, 140, 178], [252, 176, 160], lit), cover);
		}
	}
	// High cirrus between about 14 and 70 degrees: soft streaks along one bearing
	if (elev > 10 && elev < 75) {
		const s = 2.2;
		const rx = d[0] * 0.8 - d[2] * 0.6, rz = d[0] * 0.6 + d[2] * 0.8; // streak direction
		const warp = fbm(d[0] * 3 + 5, d[1] * 3, d[2] * 3 + 9, 3) * 1.6;
		const n = fbm(rx * s * 0.7 + warp, d[1] * s * 2.5, rz * s * 6 + warp, 5);
		const fade = smooth(10, 20, elev) * (1 - smooth(55, 75, elev));
		const wisp = smooth(0.6, 0.82, n) * fade * 0.4;
		if (wisp > 0) {
			const lit = Math.pow(clamp((toSun + 1) / 2, 0, 1), 3);
			c = mix(c, mix(CIRRUS_FAR, CIRRUS_LIT, lit), wisp);
		}
	}
	return c;
}

// ---- faces ----
// For each face: the direction through pixel (u, v), u and v in -1..1, u to the right and v down the image
const FACES = {
	Ft: (u, v) => [u, -v, -1],
	Bk: (u, v) => [-u, -v, 1],
	Lf: (u, v) => [1, -v, u],
	Rt: (u, v) => [-1, -v, -u],
	// Up is turned a quarter and mirrored against the sides: measured in Studio on 2026-12-14 with a sky whose every
	// pixel's color was its direction, until all six faces met without an edge
	Up: (u, v) => [-v, 1, -u],
	Dn: (u, v) => [u, -1, -v],
};

function png(file, width, height, rgb) {
	const raw = Buffer.alloc((width * 3 + 1) * height);
	for (let y = 0; y < height; y++) {
		raw[y * (width * 3 + 1)] = 0;
		rgb.copy(raw, y * (width * 3 + 1) + 1, y * width * 3, (y + 1) * width * 3);
	}
	const chunk = (type, data) => {
		const len = Buffer.alloc(4);
		len.writeUInt32BE(data.length);
		const td = Buffer.concat([Buffer.from(type), data]);
		const crc = Buffer.alloc(4);
		crc.writeUInt32BE(crc32(td) >>> 0);
		return Buffer.concat([len, td, crc]);
	};
	const ihdr = Buffer.alloc(13);
	ihdr.writeUInt32BE(width, 0);
	ihdr.writeUInt32BE(height, 4);
	ihdr[8] = 8;
	ihdr[9] = 2;
	fs.writeFileSync(
		file,
		Buffer.concat([
			Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]),
			chunk("IHDR", ihdr),
			chunk("IDAT", zlib.deflateSync(raw, { level: 9 })),
			chunk("IEND", Buffer.alloc(0)),
		])
	);
}
const CRC = (() => {
	const t = new Int32Array(256);
	for (let n = 0; n < 256; n++) {
		let c = n;
		for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
		t[n] = c;
	}
	return t;
})();
function crc32(buf) {
	let c = -1;
	for (let i = 0; i < buf.length; i++) c = CRC[(c ^ buf[i]) & 0xff] ^ (c >>> 8);
	return c ^ -1;
}

const faces = {};
for (const [name, dir] of Object.entries(FACES)) {
	const rgb = Buffer.alloc(size * size * 3);
	for (let y = 0; y < size; y++) {
		for (let x = 0; x < size; x++) {
			const u = ((x + 0.5) / size) * 2 - 1, v = ((y + 0.5) / size) * 2 - 1;
			const c = sky(norm(dir(u, v)));
			// A little dither against banding in the long gradients
			const dither = (hash(x, y, name.charCodeAt(0)) - 0.5) * 1.5;
			const i = (y * size + x) * 3;
			rgb[i] = clamp(Math.round(c[0] + dither), 0, 255);
			rgb[i + 1] = clamp(Math.round(c[1] + dither), 0, 255);
			rgb[i + 2] = clamp(Math.round(c[2] + dither), 0, 255);
		}
	}
	faces[name] = rgb;
	png(path.join(out, `Skybox${name}.png`), size, size, rgb);
	console.log(`Skybox${name}.png`);
}

// A preview strip: Lf, Ft, Rt, Bk side by side (a full turn), with Up above Ft, at a quarter size
const q = Math.max(64, Math.floor(size / 4));
const pw = q * 4, ph = q * 2;
const prev = Buffer.alloc(pw * ph * 3, 0);
const put = (name, ox, oy) => {
	for (let y = 0; y < q; y++)
		for (let x = 0; x < q; x++) {
			const sx = Math.floor((x / q) * size), sy = Math.floor((y / q) * size);
			const si = (sy * size + sx) * 3, di = ((oy + y) * pw + ox + x) * 3;
			faces[name].copy(prev, di, si, si + 3);
		}
};
put("Up", q, 0);
["Lf", "Ft", "Rt", "Bk"].forEach((n, i) => put(n, i * q, q));
png(path.join(out, "preview.png"), pw, ph, prev);
console.log("preview.png");
