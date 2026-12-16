'use strict';
// The town painter (2026-12-12): towns drawn as hand-coloured woodcut town views, ink over watercolour washes,
// seen from above in 3/4 (the user: "more like this, but with watercolors", a bird's-eye town plan in ink).
// One pixel a design unit in the game, so a town is bigger than the screen and scrolls.
//
// Things stand in 3D: walls, roofs and towers are flat faces (in true units: x east, y south, z up) projected
// along a view from the south at ELEV above the ground. Each object is anchored at a map point (X, Y: where its
// foot is drawn) and turned a little to its side of the map (a fake perspective: things on the left show their
// east walls, on the right their west walls, as in a drawn view). A depth buffer sorts them, so any order
// works. Faces write a wash (a material), a tone (lit, half, shade, cast shadow) and a region (one wash);
// lines and hatching are ink with a depth, shown only where nothing nearer covers them.
//
// compose() lays the washes: the paper's grain, each region a wash that varies, pools darker at its edges
// and sits a pixel off the print; then the ink. quantize() and pngIndexed() make the image for the game.

const zlib = require('zlib');

const ELEV = 40 * Math.PI / 180;
const K = Math.sin(ELEV); // map rows a true unit of depth
const HZ = Math.cos(ELEV); // map rows a unit of height
const PERSP = 0.3; // the turn at the map's edges (radians)
const SUN = norm([-0.55, 0.36, 0.76]); // toward the sun: south-west, high
const EPS = 1.3; // how far behind the surface ink may lie and still show

function norm(v) { const l = Math.hypot(...v); return v.map(c => c / l); }
function dot(a, b) { return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]; }
function sub(a, b) { return [a[0] - b[0], a[1] - b[1], a[2] - b[2]]; }
function add(a, b) { return [a[0] + b[0], a[1] + b[1], a[2] + b[2]]; }
function mul(a, k) { return [a[0] * k, a[1] * k, a[2] * k]; }
function cross(a, b) { return [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]; }
function hexrgb(h) { const n = parseInt(h.slice(1), 16); return [(n >> 16) & 255, (n >> 8) & 255, n & 255]; }

// ------------------------------------------------------------------ washes

const PAPER = hexrgb('#f3e9cf');
const INK = hexrgb('#1d1712');
const MAT = {NONE: 0};
const MATS = [null];
// A wash: its colour as laid on white paper, and how strongly (0..1).
function wash(name, hex, k = 0.85) { MAT[name] = MATS.length; MATS.push({name, rgb: hexrgb(hex), k}); }
wash('STREET', '#e2cfa0', 0.45);
wash('DIRT', '#d2b57c', 0.6);
wash('GRASS', '#a9b86c', 0.75);
wash('MEADOW', '#8fa65a', 0.8);
wash('FIELD', '#dcc070', 0.75);
wash('FIELD2', '#b8b86a', 0.75);
wash('FIELD3', '#c99a5a', 0.6);
wash('WATER', '#6a9cc4', 0.85);
wash('PLASTER', '#efdfb6', 0.7);
wash('OCHRE', '#e2c487', 0.7);
wash('WHITE', '#f6efdd', 0.5);
wash('TIMBER', '#7a5233', 0.85);
wash('STONE', '#c0b49c', 0.8);
wash('STONE2', '#a99d88', 0.8);
wash('TILE', '#bd573b', 0.85);
wash('TILE2', '#a5462f', 0.85);
wash('TILE3', '#c9744a', 0.85);
wash('THATCH', '#cfa95a', 0.85);
wash('SLATE', '#7d8da3', 0.85);
wash('LEAF', '#6f9b4c', 0.85);
wash('LEAF2', '#55834a', 0.85);
wash('LEAF3', '#8aa24f', 0.85);
wash('WOOD', '#9b6c42', 0.8);
wash('RED', '#b3323b', 0.85);
wash('BLUE', '#3566b8', 0.8);
wash('GOLD', '#d9b24f', 0.85);
wash('HAY', '#e0c35e', 0.85);
wash('DARK', '#4a3a2c', 0.9);
// the war road (2026-12-12)
wash('MARSH', '#8e9b62', 0.75);
wash('SHALLOW', '#a3c3cf', 0.7);
wash('CANVAS', '#efe3c4', 0.6);
wash('CHAR', '#4f433a', 0.85);
const TONE = [1, 0.87, 0.72, 0.8]; // lit, half, shade, a cast shadow

// ------------------------------------------------------------------ noise

function hash(x, y, s) {
	let h = (x * 374761393 + y * 668265263 + s * 2147483647) | 0;
	h = (h ^ (h >>> 13)) * 1274126177 | 0;
	return ((h ^ (h >>> 16)) >>> 0) / 4294967296;
}
function vnoise(x, y, s) {
	const xi = Math.floor(x), yi = Math.floor(y), fx = x - xi, fy = y - yi;
	const u = fx * fx * (3 - 2 * fx), v = fy * fy * (3 - 2 * fy);
	const a = hash(xi, yi, s), b = hash(xi + 1, yi, s), c = hash(xi, yi + 1, s), d = hash(xi + 1, yi + 1, s);
	return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v;
}
function fbm(x, y, s) { return (vnoise(x, y, s) * 0.6 + vnoise(x * 2.1, y * 2.1, s + 7) * 0.28 + vnoise(x * 4.3, y * 4.3, s + 13) * 0.12); }

function rng(seed) {
	let s = seed >>> 0;
	const r = () => { s = (s * 1664525 + 1013904223) >>> 0; return s / 4294967296; };
	r.range = (a, b) => a + (b - a) * r();
	r.int = (a, b) => Math.floor(a + (b - a + 1) * r());
	r.pick = arr => arr[Math.floor(r() * arr.length)];
	return r;
}

// ------------------------------------------------------------------ the map

// Fills the polygon (map pixels; pixel centres inside, even-odd), calling fn(i, x, y) for each pixel.
function scan(w, h, poly, fn) {
	let y0 = Infinity, y1 = -Infinity;
	for (const p of poly) { y0 = Math.min(y0, p[1]); y1 = Math.max(y1, p[1]); }
	for (let y = Math.max(0, Math.floor(y0)); y <= Math.min(h - 1, Math.ceil(y1)); y++) {
		const yc = y + 0.5, xs = [];
		for (let k = 0; k < poly.length; k++) {
			const a = poly[k], b = poly[(k + 1) % poly.length];
			if ((a[1] <= yc && b[1] > yc) || (b[1] <= yc && a[1] > yc)) xs.push(a[0] + (yc - a[1]) / (b[1] - a[1]) * (b[0] - a[0]));
		}
		xs.sort((p, q) => p - q);
		for (let k = 0; k + 1 < xs.length; k += 2)
			for (let x = Math.max(0, Math.ceil(xs[k] - 0.5)); x <= Math.min(w - 1, Math.floor(xs[k + 1] - 0.5)); x++) fn(y * w + x, x, y);
	}
}

class Map3 {
	constructor(w, h) {
		this.w = w; this.h = h;
		const n = w * h;
		this.dep = new Float32Array(n);
		this.mat = new Uint8Array(n);
		this.tone = new Uint8Array(n);
		this.reg = new Int32Array(n);
		this.ink = new Float32Array(n).fill(-1e9);
		for (let y = 0; y < h; y++) this.dep.fill(this.gdep(y), y * w, y * w + w);
		this.nreg = 1;
	}
	gdep(y) { return y / K * HZ; }
	newReg() { return this.nreg++; }
	in(x, y) { return x >= 0 && y >= 0 && x < this.w && y < this.h; }

	// ---- the ground (map pixels, at z 0)

	// A wash on the ground over the polygon; only(i, x, y) may limit it.
	ground(poly, mat, o = {}) {
		const reg = o.reg || this.newReg();
		scan(this.w, this.h, poly, (i, x, y) => {
			if (this.dep[i] > this.gdep(y) + 0.01) return; // something stands here
			if (o.only && !o.only(i, x, y)) return;
			this.mat[i] = mat; this.reg[i] = reg; this.tone[i] = o.tone || 0;
		});
		return reg;
	}
	// A ground pixel's tone (a cast shadow), hatched with ink every step on a diagonal.
	shade(poly, step = 3) {
		scan(this.w, this.h, poly, (i, x, y) => {
			if (this.dep[i] > this.gdep(y) + 0.01) return;
			this.tone[i] = 3;
			if (step && (x + y) % step === 0) this.inkAt(i, this.gdep(y) + 0.2);
		});
	}
	inkAt(i, d) { if (d > this.ink[i]) this.ink[i] = d; }
	// An ink dot or line on the ground.
	gdot(x, y) { x = Math.round(x); y = Math.round(y); if (this.in(x, y)) this.inkAt(y * this.w + x, this.gdep(y) + 0.3); }
	gline(x0, y0, x1, y1) { this.line2([x0, y0, this.gdep(y0) + 0.3], [x1, y1, this.gdep(y1) + 0.3]); }
	gpath(pts, closed = false) {
		for (let k = 1; k < pts.length; k++) this.gline(...pts[k - 1], ...pts[k]);
		if (closed) this.gline(...pts[pts.length - 1], ...pts[0]);
	}
	// An ink line between projected points [x, y, depth].
	line2(a, b, bias = 0) {
		let x0 = Math.round(a[0]), y0 = Math.round(a[1]);
		const x1 = Math.round(b[0]), y1 = Math.round(b[1]);
		const dx = Math.abs(x1 - x0), dy = -Math.abs(y1 - y0), sx = x0 < x1 ? 1 : -1, sy = y0 < y1 ? 1 : -1;
		const n = Math.max(dx, -dy) || 1;
		let e = dx + dy, k = 0;
		for (;;) {
			if (this.in(x0, y0)) this.inkAt(y0 * this.w + x0, a[2] + (b[2] - a[2]) * (k / n) + bias);
			if (x0 === x1 && y0 === y1) break;
			const e2 = 2 * e;
			if (e2 >= dy) { e += dy; x0 += sx; }
			if (e2 <= dx) { e += dx; y0 += sy; }
			k++;
		}
	}

	// ---- things that stand (true units about an anchor)

	// The view of things anchored at map point (X, Y): proj(p) gives [x, y, depth] for a true offset p. turn:
	// more of a turn (radians), to show a side that would face away; ground points stay where they are.
	view(X, Y, turn = 0) {
		const b = turn - PERSP * (X - this.w / 2) / (this.w / 2);
		const cb = Math.cos(b), sb = Math.sin(b), d0 = this.gdep(Y);
		const V = [sb * HZ, cb * HZ, K];
		const proj = p => {
			const f = p[0] * sb + p[1] * cb;
			return [X + p[0] * cb - p[1] * sb, Y + f * K - p[2] * HZ, d0 + f * HZ + p[2] * K];
		};
		// a direction in the map (dx, dy) as a true one at this anchor
		const dir = (dx, dy) => { const f = dy / K; return [dx * cb + f * sb, -dx * sb + f * cb]; };
		return {X, Y, V, proj, dir, map: this};
	}

	// A flat face through the true points pts (any winding). o: inside (a true point it faces away from),
	// tone (else lit by the sun), hatch (ink lines over it in shade: 'v' upright, 'd' diagonal, false none),
	// edges (false: no outline, or an array of booleans, one per edge), bias (depth), reg, both (draw facing
	// away too). Returns the face (its normal, tone, region), or null if it faces away.
	face(v, pts, mat, o = {}) {
		let n = [0, 0, 0];
		for (let k = 0; k < pts.length; k++) {
			const a = pts[k], b = pts[(k + 1) % pts.length];
			n[0] += (a[1] - b[1]) * (a[2] + b[2]); n[1] += (a[2] - b[2]) * (a[0] + b[0]); n[2] += (a[0] - b[0]) * (a[1] + b[1]);
		}
		if (Math.hypot(...n) < 1e-6) return null;
		n = norm(n);
		if (o.inside) {
			const c = pts.reduce((s, p) => add(s, p), [0, 0, 0]).map(q => q / pts.length);
			if (dot(n, sub(c, o.inside)) < 0) n = mul(n, -1);
		}
		const facing = dot(n, v.V);
		if (facing <= 0.04 && !o.both) return null;
		const P = pts.map(v.proj);
		// the depth across the face: a plane through the projected points
		let best = 0, A = 0, B = 0, Cc = 0;
		for (let i = 1; i < P.length; i++) for (let j = i + 1; j < P.length; j++) {
			const ux = P[i][0] - P[0][0], uy = P[i][1] - P[0][1], wx = P[j][0] - P[0][0], wy = P[j][1] - P[0][1];
			const det = ux * wy - uy * wx;
			if (Math.abs(det) > Math.abs(best)) {
				best = det;
				const ud = P[i][2] - P[0][2], wd = P[j][2] - P[0][2];
				A = (ud * wy - wd * uy) / det; B = (wd * ux - ud * wx) / det;
			}
		}
		if (Math.abs(best) < 0.05) return null; // edge-on
		Cc = P[0][2] - A * P[0][0] - B * P[0][1];
		const lit = dot(n, SUN);
		const tone = o.tone !== undefined ? o.tone : lit > 0.4 ? 0 : lit > 0.02 ? 1 : 2;
		const reg = o.reg || this.newReg();
		const bias = o.bias || 0;
		const hatch = o.hatch === undefined ? 'v' : o.hatch;
		scan(this.w, this.h, P, (i, x, y) => {
			const d = A * (x + 0.5) + B * (y + 0.5) + Cc + bias;
			if (d < this.dep[i] - 0.01) return;
			this.dep[i] = d;
			if (mat !== null) { this.mat[i] = mat; this.reg[i] = reg; this.tone[i] = tone; }
			if (tone >= 2 && hatch && (hatch === 'v' ? x % 2 === 0 : hatch === 'd' ? (x + y) % 3 === 0 : (x - y) % 3 === 0)) this.inkAt(i, d);
		});
		if (o.edges !== false) for (let k = 0; k < P.length; k++)
			if (!Array.isArray(o.edges) || o.edges[k]) this.line2(P[k], P[(k + 1) % P.length], 0.3 + bias);
		return {n, tone, reg, facing};
	}
	// An ink line between true points.
	line3(v, a, b, bias = 0.4) { this.line2(v.proj(a), v.proj(b), bias); }
}

// A frame on a face: the true point at (u, v) is o + u * U + v * Vv.
function frame(o, U, Vv) { return (u, v) => add(o, add(mul(U, u), mul(Vv, v))); }

// ------------------------------------------------------------------ composing

// The finished picture, RGB: paper, washes, ink.
function compose(m, seed = 1) {
	const {w, h} = m;
	const out = Buffer.alloc(w * h * 3);
	// a region's edge: a pixel next to a different region
	const edge = new Uint8Array(w * h);
	for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
		const i = y * w + x, r = m.reg[i];
		if (!m.mat[i]) continue;
		if ((x > 0 && m.reg[i - 1] !== r) || (x < w - 1 && m.reg[i + 1] !== r) || (y > 0 && m.reg[i - w] !== r) || (y < h - 1 && m.reg[i + w] !== r)) edge[i] = 1;
	}
	for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
		const i = y * w + x;
		const grain = 1 + (fbm(x * 0.02, y * 0.02, seed) - 0.5) * 0.05 + (hash(x, y, seed) - 0.5) * 0.035;
		let c = [PAPER[0] * grain, PAPER[1] * grain, PAPER[2] * grain];
		// the wash sits a pixel off the print, and wanders
		const ox = Math.round(-0.6 + (vnoise(x * 0.09, y * 0.09, seed + 3) - 0.5) * 2.4);
		const oy = Math.round(0.6 + (vnoise(x * 0.09, y * 0.09, seed + 5) - 0.5) * 2.4);
		const sx = Math.min(w - 1, Math.max(0, x + ox)), sy = Math.min(h - 1, Math.max(0, y + oy));
		const j = sy * w + sx;
		const mt = m.mat[j];
		if (mt) {
			const W = MATS[mt];
			const r = m.reg[j];
			let t = W.k * (0.72 + 0.4 * fbm(x * 0.035 + r * 3.1, y * 0.035, seed + 11)) + (vnoise(x * 0.3, y * 0.3, seed + 17) - 0.5) * 0.1;
			if (edge[j]) t += 0.16;
			t = Math.min(1, Math.max(0, t));
			const tf = TONE[m.tone[j]];
			for (let k = 0; k < 3; k++) c[k] = c[k] * (1 - t + t * W.rgb[k] / 255) * tf;
		}
		if (m.ink[i] >= m.dep[i] - EPS) c = INK;
		out[i * 3] = Math.max(0, Math.min(255, Math.round(c[0])));
		out[i * 3 + 1] = Math.max(0, Math.min(255, Math.round(c[1])));
		out[i * 3 + 2] = Math.max(0, Math.min(255, Math.round(c[2])));
	}
	return out;
}

// Median cut to at most n colours; returns {pal: [[r, g, b]], idx: Uint8Array}.
function quantize(rgb, n = 256) {
	const N = rgb.length / 3;
	const key = i => ((rgb[i * 3] >> 2) << 12) | ((rgb[i * 3 + 1] >> 2) << 6) | (rgb[i * 3 + 2] >> 2);
	const counts = new Map();
	for (let i = 0; i < N; i++) { const k = key(i); counts.set(k, (counts.get(k) || 0) + 1); }
	const cols = [...counts.entries()].map(([k, c]) => [((k >> 12) & 63) * 4 + 2, ((k >> 6) & 63) * 4 + 2, (k & 63) * 4 + 2, c]);
	let boxes = [cols];
	while (boxes.length < n) {
		let bi = -1, bs = -1, ch = 0;
		boxes.forEach((b, i) => {
			if (b.length < 2) return;
			for (let c = 0; c < 3; c++) {
				let lo = 255, hi = 0, wsum = 0;
				for (const p of b) { lo = Math.min(lo, p[c]); hi = Math.max(hi, p[c]); wsum += p[3]; }
				const s = (hi - lo) * Math.sqrt(wsum);
				if (s > bs) { bs = s; bi = i; ch = c; }
			}
		});
		if (bi < 0 || bs <= 0) break;
		const b = boxes[bi].sort((p, q) => p[ch] - q[ch]);
		const total = b.reduce((s, p) => s + p[3], 0);
		let acc = 0, cut = 1;
		for (let k = 0; k < b.length - 1; k++) { acc += b[k][3]; if (acc >= total / 2) { cut = k + 1; break; } }
		boxes.splice(bi, 1, b.slice(0, cut), b.slice(cut));
	}
	const pal = boxes.map(b => {
		const s = [0, 0, 0, 0];
		for (const p of b) { s[0] += p[0] * p[3]; s[1] += p[1] * p[3]; s[2] += p[2] * p[3]; s[3] += p[3]; }
		return [Math.round(s[0] / s[3]), Math.round(s[1] / s[3]), Math.round(s[2] / s[3])];
	});
	// ink stays pure
	const cache = new Map();
	const idx = new Uint8Array(N);
	for (let i = 0; i < N; i++) {
		const k = key(i);
		let best = cache.get(k);
		if (best === undefined) {
			let bd = Infinity;
			const r = rgb[i * 3], g = rgb[i * 3 + 1], b = rgb[i * 3 + 2];
			for (let p = 0; p < pal.length; p++) {
				const d = (pal[p][0] - r) ** 2 * 3 + (pal[p][1] - g) ** 2 * 4 + (pal[p][2] - b) ** 2 * 2;
				if (d < bd) { bd = d; best = p; }
			}
			cache.set(k, best);
		}
		idx[i] = best;
	}
	return {pal, idx};
}

let CRC;
function crc32(buf) {
	if (!CRC) { CRC = new Int32Array(256); for (let n = 0; n < 256; n++) { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; CRC[n] = c; } }
	let c = -1;
	for (let i = 0; i < buf.length; i++) c = CRC[(c ^ buf[i]) & 255] ^ (c >>> 8);
	return (c ^ -1) >>> 0;
}
function chunk(type, data) {
	const len = Buffer.alloc(4); len.writeUInt32BE(data.length);
	const td = Buffer.concat([Buffer.from(type), data]);
	const crc = Buffer.alloc(4); crc.writeUInt32BE(crc32(td));
	return Buffer.concat([len, td, crc]);
}
// An indexed PNG (sc: a whole-number zoom for previews).
function pngIndexed(q, w, h, sc = 1) {
	const ww = w * sc, hh = h * sc;
	const raw = Buffer.alloc((ww + 1) * hh);
	for (let y = 0; y < hh; y++) {
		raw[y * (ww + 1)] = 0;
		const sy = Math.floor(y / sc);
		for (let x = 0; x < ww; x++) raw[y * (ww + 1) + 1 + x] = q.idx[sy * w + Math.floor(x / sc)];
	}
	const ihdr = Buffer.alloc(13); ihdr.writeUInt32BE(ww, 0); ihdr.writeUInt32BE(hh, 4); ihdr[8] = 8; ihdr[9] = 3;
	const plte = Buffer.alloc(q.pal.length * 3);
	q.pal.forEach((c, i) => { plte[i * 3] = c[0]; plte[i * 3 + 1] = c[1]; plte[i * 3 + 2] = c[2]; });
	return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', ihdr), chunk('PLTE', plte),
		chunk('IDAT', zlib.deflateSync(raw, {level: 9})), chunk('IEND', Buffer.alloc(0))]);
}

module.exports = {K, HZ, SUN, MAT, MATS, Map3, frame, compose, quantize, pngIndexed, rng, fbm, vnoise, hash,
	norm, dot, add, sub, mul, cross, scan};
