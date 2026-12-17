'use strict';
// The portrait painter: busts cut like Urs Graf's woodcuts and drawings (c. 1520), painted pixel by pixel
// on a W x H grid of palette indices (one pixel a design unit in the game), with a shape id per pixel.
// Shapes are smooth closed curves (Catmull-Rom through control points); every shape is hatched with lines
// parallel to its edges and to guide curves (folds, sockets), thick where the form turns from the light and
// breaking up where it is lit; beards are layered curls; strokes swell and taper. See build.js.

const zlib = require('zlib');

const W = 256;
const H = 296;
const C = {NONE: 0, INK: 1, PAPER: 2, SKIN: 3, RED: 4, HAIR: 5, LEATHER: 6, OCHRE: 7, GOLD: 8, STEEL: 9,
	GREY: 10, GREEN: 11, STRAP: 12, FUR: 13, BLACK: 14, PALE: 15};
const COLORS = ['#00000000', '#1b1611', '#f2e9d2', '#f4e0c2', '#b5482f', '#6e4a2f', '#93603c', '#d6b866',
	'#c9922e', '#e2dccb', '#d6cfbc', '#5a8f6e', '#6b4630', '#c3a47a', '#46413b', '#dcd6c6'];
const WASHES = [C.RED, C.HAIR, C.LEATHER, C.OCHRE, C.GOLD, C.STEEL, C.GREY, C.GREEN, C.STRAP, C.FUR, C.BLACK];
const LIGHT = norm([-0.55, -0.55, 0.63]);

function norm(v) { const l = Math.hypot(v[0], v[1], v[2]); return [v[0] / l, v[1] / l, v[2] / l]; }
function clamp(v, a = 0, b = 1) { return v < a ? a : v > b ? b : v; }
function fmod(a, b) { return ((a % b) + b) % b; }

class Canvas {
	constructor() { this.c = new Uint8Array(W * H); this.r = new Uint8Array(W * H); }
	clone() { const k = new Canvas(); k.c.set(this.c); k.r.set(this.r); return k; }
	in(x, y) { return x >= 0 && x < W && y >= 0 && y < H; }
	px(x, y, col) { x = Math.round(x); y = Math.round(y); if (this.in(x, y)) this.c[y * W + x] = col; }
	col(x, y) { return this.in(x, y) ? this.c[y * W + x] : C.NONE; }
	reg(x, y) { return this.in(x, y) ? this.r[y * W + x] : 0; }
}

// ------------------------------------------------------------------ curves

// Points along a Catmull-Rom spline through ctrl ([[x, y], ...]), about step pixels apart.
function spline(ctrl, closed = false, step = 0.4) {
	const n = ctrl.length;
	if (n < 2) return ctrl.slice();
	const P = i => closed ? ctrl[fmod(i, n)] : ctrl[Math.max(0, Math.min(n - 1, i))];
	const out = [];
	const segs = closed ? n : n - 1;
	for (let i = 0; i < segs; i++) {
		const p0 = P(i - 1), p1 = P(i), p2 = P(i + 1), p3 = P(i + 2);
		const len = Math.hypot(p2[0] - p1[0], p2[1] - p1[1]);
		const k = Math.max(1, Math.ceil(len / step));
		for (let j = 0; j < k; j++) {
			const t = j / k, t2 = t * t, t3 = t2 * t;
			const f = (a, b, c, d) => 0.5 * (2 * b + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t2 + (-a + 3 * b - 3 * c + d) * t3);
			out.push([f(p0[0], p1[0], p2[0], p3[0]), f(p0[1], p1[1], p2[1], p3[1])]);
		}
	}
	if (!closed) out.push(ctrl[n - 1].slice());
	return out;
}

// Fills the polygon poly (even-odd, pixel centres inside) in colour col as shape reg (reg 0: colour only).
function fillPoly(cv, poly, col, reg) {
	let y0 = H, y1 = 0;
	for (const p of poly) { y0 = Math.min(y0, Math.floor(p[1])); y1 = Math.max(y1, Math.ceil(p[1])); }
	for (let y = Math.max(0, y0); y <= Math.min(H - 1, y1); y++) {
		const sy = y + 0.5, xs = [];
		for (let i = 0; i < poly.length; i++) {
			const a = poly[i], b = poly[(i + 1) % poly.length];
			if ((a[1] <= sy && b[1] > sy) || (b[1] <= sy && a[1] > sy)) xs.push(a[0] + (sy - a[1]) / (b[1] - a[1]) * (b[0] - a[0]));
		}
		xs.sort((p, q) => p - q);
		for (let k = 0; k + 1 < xs.length; k += 2) {
			for (let x = Math.max(0, Math.ceil(xs[k] - 0.5)); x <= Math.min(W - 1, Math.floor(xs[k + 1] - 0.5)); x++) {
				if (col !== null) cv.c[y * W + x] = col;
				if (reg) cv.r[y * W + x] = reg;
			}
		}
	}
}

// A smooth closed shape through ctrl.
function shape(cv, ctrl, col, reg) { const p = spline(ctrl, true); fillPoly(cv, p, col, reg); return p; }

function ellipse(cv, cx, cy, rx, ry, col, reg, rot = 0) {
	const pts = [];
	for (let i = 0; i < 64; i++) {
		const a = i / 64 * Math.PI * 2, x = Math.cos(a) * rx, y = Math.sin(a) * ry;
		pts.push([cx + x * Math.cos(rot) - y * Math.sin(rot), cy + x * Math.sin(rot) + y * Math.cos(rot)]);
	}
	fillPoly(cv, pts, col, reg);
}

function disc(cv, x, y, r, col) {
	if (r <= 0.55) { cv.px(x, y, col); return; }
	for (let yy = Math.floor(y - r); yy <= Math.ceil(y + r); yy++)
		for (let xx = Math.floor(x - r); xx <= Math.ceil(x + r); xx++)
			if ((xx + 0.5 - x - 0.5) ** 2 + (yy + 0.5 - y - 0.5) ** 2 <= r * r) cv.px(xx, yy, col);
}

// A stroke along the spline through ctrl. w: a width, or [w0, w1] (from start to end), or [w0, wmid, w1]
// (swelling), or a function of t (0..1). only: if given, a test (x, y) => bool for the pixels it may touch.
function stroke(cv, ctrl, w = 1, col = C.INK, closed = false, only = null) {
	const pts = spline(ctrl, closed, 0.3);
	const n = pts.length;
	for (let i = 0; i < n; i++) {
		const t = n > 1 ? i / (n - 1) : 0;
		let ww;
		if (typeof w === 'number') ww = w;
		else if (typeof w === 'function') ww = w(t);
		else if (w.length === 2) ww = w[0] + (w[1] - w[0]) * t;
		else ww = t < 0.5 ? w[0] + (w[1] - w[0]) * t * 2 : w[1] + (w[2] - w[1]) * (t - 0.5) * 2;
		if (ww <= 0.2) continue;
		const [x, y] = pts[i];
		if (only && !only(Math.round(x), Math.round(y))) continue;
		disc(cv, x, y, ww / 2, col);
	}
}

// Parallel strokes beside the guide ctrl: n of them, gap pixels apart, each tapering (a lock of hair, a fold).
function lock(cv, ctrl, n, gap, w, only = null) {
	const pts = spline(ctrl, false, 1);
	for (let k = 0; k < n; k++) {
		const off = (k - (n - 1) / 2) * gap;
		const shifted = pts.map((p, i) => {
			const a = pts[Math.max(0, i - 1)], b = pts[Math.min(pts.length - 1, i + 1)];
			const dx = b[0] - a[0], dy = b[1] - a[1], l = Math.hypot(dx, dy) || 1;
			const taper = Math.sin(Math.PI * Math.min(1, i / (pts.length - 1)));
			return [p[0] - dy / l * off * (0.4 + 0.6 * taper), p[1] + dx / l * off * (0.4 + 0.6 * taper)];
		});
		const sparse = shifted.filter((p, i) => i % 3 === 0 || i === shifted.length - 1);
		stroke(cv, sparse, w, C.INK, false, only);
	}
}

// A spiral curl round (cx, cy): turns times round, out to radius r, turning dir (1 or -1), from angle a0.
function spiral(cv, cx, cy, r, turns, dir, a0, w = 1, only = null) {
	const pts = [];
	const n = Math.ceil(turns * 24);
	for (let i = 0; i <= n; i++) {
		const t = i / n, a = a0 + dir * t * turns * Math.PI * 2, rr = r * (0.15 + 0.85 * t);
		pts.push([cx + Math.cos(a) * rr, cy + Math.sin(a) * rr]);
	}
	stroke(cv, pts, w, C.INK, false, only);
}

// ------------------------------------------------------------------ outline and colour

// Ink where two shapes meet (on the later shape's side, except round soft shapes) and 2 pixels deep round
// the silhouette against the background (shape 1).
function outline(cv, soft = []) {
	const ink = new Uint8Array(W * H), edge = new Uint8Array(W * H);
	const D = [[1, 0], [-1, 0], [0, 1], [0, -1]];
	for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
		const me = cv.r[y * W + x];
		if (me <= 1) continue;
		for (const [dx, dy] of D) {
			const q = cv.reg(x + dx, y + dy);
			if (q === 1) edge[y * W + x] = 1;
			else if (q !== 0 && q < me && !soft.includes(me) && !soft.includes(q)) ink[y * W + x] = 1;
		}
	}
	for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
		if (cv.r[y * W + x] <= 1 || edge[y * W + x]) continue;
		for (const [dx, dy] of D) {
			const nx = x + dx, ny = y + dy;
			if (nx >= 0 && nx < W && ny >= 0 && ny < H && edge[ny * W + nx]) ink[y * W + x] = 1;
		}
	}
	for (let i = 0; i < W * H; i++) if (ink[i] || edge[i]) cv.c[i] = C.INK;
}

// The washes laid a pixel down and right of the print: paper along the top and left of every coloured
// shape, colour running past the line into the background on the other side.
function misregister(cv) {
	const old = cv.c.slice();
	for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
		const i = y * W + x;
		const src = x > 0 && y > 0 ? old[i - W - 1] : C.NONE;
		if (WASHES.includes(src) && (WASHES.includes(old[i]) || cv.r[i] === 1)) cv.c[i] = src;
		else if (WASHES.includes(old[i])) cv.c[i] = C.PAPER;
	}
}

// ------------------------------------------------------------------ cutting

// How far each pixel is from the nearest seed (chamfer 1 / 1.414); seeds: a Uint8Array mask.
function chamfer(seeds) {
	const d = new Float32Array(W * H);
	for (let i = 0; i < W * H; i++) d[i] = seeds[i] ? 0 : 1e6;
	for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
		const i = y * W + x; let m = d[i];
		if (m === 0) continue;
		if (x > 0) m = Math.min(m, d[i - 1] + 1);
		if (y > 0) {
			m = Math.min(m, d[i - W] + 1);
			if (x > 0) m = Math.min(m, d[i - W - 1] + 1.414);
			if (x < W - 1) m = Math.min(m, d[i - W + 1] + 1.414);
		}
		d[i] = m;
	}
	for (let y = H - 1; y >= 0; y--) for (let x = W - 1; x >= 0; x--) {
		const i = y * W + x; let m = d[i];
		if (m === 0) continue;
		if (x < W - 1) m = Math.min(m, d[i + 1] + 1);
		if (y < H - 1) {
			m = Math.min(m, d[i + W] + 1);
			if (x < W - 1) m = Math.min(m, d[i + W + 1] + 1.414);
			if (x > 0) m = Math.min(m, d[i + W - 1] + 1.414);
		}
		d[i] = m;
	}
	return d;
}

// Seeds for a hatching field: the pixels outside the shapes regs (if edge), and the guide curves.
function seedsFor(cv, regs, edge, guides) {
	const s = new Uint8Array(W * H);
	if (edge) for (let i = 0; i < W * H; i++) if (!regs.includes(cv.r[i])) s[i] = 1;
	for (const g of guides) for (const p of spline(g, false, 0.5)) {
		const x = Math.round(p[0]), y = Math.round(p[1]);
		if (x >= 0 && x < W && y >= 0 && y < H) s[y * W + x] = 1;
	}
	return s;
}

// A form for the light: an ellipsoid (centre c, radii r) facing us, lit by LIGHT, its shade starting
// below light from and deepening by gain; dents: [x, y, rx, ry, amount] hollows (negative: highlights).
function form(c, r, gain = 1, from = 0.55, dents = [], light = LIGHT) {
	return (x, y) => {
		let nx = (x + 0.5 - c[0]) / r[0], ny = (y + 0.5 - c[1]) / r[1];
		let q = nx * nx + ny * ny;
		if (q > 0.97) { const k = Math.sqrt(0.97 / q); nx *= k; ny *= k; q = 0.97; }
		const nz = Math.sqrt(1 - q);
		let d = (from - (nx * light[0] + ny * light[1] + nz * light[2])) * gain;
		for (const [dx, dy, rx, ry, a] of dents) {
			const e = ((x + 0.5 - dx) / rx) ** 2 + ((y + 0.5 - dy) / ry) ** 2;
			if (e < 1) d += a * (1 - e) * (1 - e);
		}
		return clamp(d);
	};
}

// Cuts the shapes regs: lines parallel to their edges (edge, default true) and to the guide curves, period
// pixels apart, as Graf cut them: whole lines, every third one where the form is lit (tone under 0.3),
// every other one in half light, all of them in shade, thicker in deep shade, and above cross a second set
// across them (along angle crossAngle). base: the lightest tone given to every pixel. avoid: [x, y, w, h]
// rects left clear. depth: the tone fades out this far from the seeds.
function hatch(cv, regs, o) {
	const field = chamfer(seedsFor(cv, regs, o.edge !== false, o.guides || []));
	const p = o.period || 3, base = o.base || 0, depth = o.depth || 0;
	const ca = o.crossAngle === undefined ? 0.6 : o.crossAngle;
	const cosA = Math.cos(ca), sinA = Math.sin(ca);
	const cross = o.cross === undefined ? 0.7 : o.cross;
	for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
		const i = y * W + x;
		if (!regs.includes(cv.r[i]) || cv.c[i] === C.INK) continue;
		if (o.avoid && o.avoid.some(a => x >= a[0] && x < a[0] + a[2] && y >= a[1] && y < a[1] + a[3])) continue;
		let d = Math.max(base, o.tone(x, y));
		const t = field[i] + (o.phase || 0);
		if (depth) d *= clamp(1.3 - field[i] / depth);
		if (d <= 0.08) continue;
		const n = Math.floor(t / p);
		const every = d < 0.3 ? 3 : d < 0.55 ? 2 : 1;
		const w = d > 0.8 ? 2 : 1.15;
		if (fmod(n, every) === 0 && fmod(t, p) < w) cv.c[i] = C.INK;
		else if (d > cross && fmod(x * cosA + y * sinA, p + 1) < 1.1) cv.c[i] = C.INK;
	}
}

// ------------------------------------------------------------------ engraving

// A form to engrave (see cut): an ellipsoid centred c = [x, y] with radii r = [rx, ry] and depth rz (default
// their mean), facing us. It is cut where it meets planes facing dir, s pixels apart (in depth too), so the
// lines wrap round it, and where darker than cross by a second set facing dir2. Its tone: how far it turns
// from the LIGHT past from, times gain, plus dents [x, y, rx, ry, amount] (negative: highlights), or o.tone;
// lighter than t0 is left bare. mask: (x, y) => bool, the pixels it covers (default all).
function ovoid(c, r, o = {}) {
	const F = Object.assign({c, r, rz: (r[0] + r[1]) / 2, s: 3.2, s2: 0, gain: 1.2, from: 0.5, dents: [], t0: 0.2,
		cross: 0.74, mask: null, wmax: 0.72}, o);
	F.dir = norm(o.dir || [0, 1, -0.4]);
	F.dir2 = norm(o.dir2 || [1, -0.35, 0.2]);
	if (!F.s2) F.s2 = F.s + 0.6;
	if (!F.tone) F.tone = form(c, r, F.gain, F.from, F.dents, F.light ? norm(F.light) : LIGHT);
	return F;
}

function plane(F, dir, s, x, y) {
	const u = (x - F.c[0]) / F.r[0], v = (y - F.c[1]) / F.r[1];
	const z = Math.sqrt(Math.max(0, 1 - u * u - v * v));
	return (u * F.r[0] * dir[0] + v * F.r[1] * dir[1] + z * F.rz * dir[2]) / s;
}

// How far (x, y) is from the nearest line of planes dir, s apart, and how far apart the lines are there.
function lineDist(F, dir, s, x, y) {
	const f = plane(F, dir, s, x, y);
	const fx = plane(F, dir, s, x + 0.5, y) - plane(F, dir, s, x - 0.5, y);
	const fy = plane(F, dir, s, x, y + 0.5) - plane(F, dir, s, x, y - 0.5);
	const g = Math.max(Math.hypot(fx, fy), 1e-6);
	return [Math.abs(f - Math.round(f)) / g, 1 / g, Math.round(f)];
}

// Engraves the shapes regs as Graf cut a head: each pixel takes the first form whose mask holds it; its
// lines are bare where the form is lit, every other one in half light, all of them further in, swelling in
// the shade and crossed where it is darkest. avoid: [x, y, w, h] rects left clear.
function cut(cv, regs, forms, o = {}) {
	const avoid = o.avoid || [];
	for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
		const i = y * W + x;
		if (!regs.includes(cv.r[i]) || cv.c[i] === C.INK) continue;
		if (avoid.some(a => x >= a[0] && x < a[0] + a[2] && y >= a[1] && y < a[1] + a[3])) continue;
		const F = forms.find(f => !f.mask || f.mask(x, y));
		if (!F) continue;
		const t = F.tone(x, y);
		if (t <= F.t0) continue;
		const k = (t - F.t0) / (1 - F.t0);
		const [d, sp, n] = lineDist(F, F.dir, F.s, x + 0.5, y + 0.5);
		const w = k < 0.5 ? 1 : 1 + (k - 0.5) * 2 * (Math.min(sp, 4.5) * F.wmax - 1);
		if (d < w / 2 && (k >= 0.25 || fmod(n, 2) === 0)) { cv.c[i] = C.INK; continue; }
		if (t > F.cross) {
			const [d2] = lineDist(F, F.dir2, F.s2, x + 0.5, y + 0.5);
			if (d2 < (0.5 + (t - F.cross) / (1 - F.cross) * 0.8) / 2) cv.c[i] = C.INK;
		}
	}
}

// Masks for forms: inside an ellipse, inside a smooth closed shape, and combinations.
function oval(cx, cy, rx, ry) { return (x, y) => ((x + 0.5 - cx) / rx) ** 2 + ((y + 0.5 - cy) / ry) ** 2 <= 1; }
function inside(ctrl) {
	const k = new Canvas();
	fillPoly(k, spline(ctrl, true), null, 1);
	return (x, y) => k.reg(x, y) === 1;
}
function not(m) { return (x, y) => !m(x, y); }
function both(a, b) { return (x, y) => a(x, y) && b(x, y); }

// Curls, as Graf cut beards: overlapping c's in rows, each of rings arcs, open toward angle open, the lower
// rows over the upper; their insides dark where the tone is deep.
function curls(cv, regs, o) {
	const s = o.size || 6, rings = o.rings || 3, fill = o.fill || C.GREY;
	let seed = o.seed || 7;
	const rnd = () => { seed = (seed * 16807) % 2147483647; return seed / 2147483647; };
	const centres = [];
	for (let y = 0; y < H + s; y += s * 1.15) {
		const row = Math.round(y / (s * 1.15));
		for (let x = (row % 2) * s; x < W + s; x += s * 1.9) {
			const cx = x + (rnd() - 0.5) * s * 0.6, cy = y + (rnd() - 0.5) * s * 0.5;
			if (regs.includes(cv.reg(Math.round(cx), Math.round(cy)))) centres.push([cx, cy]);
		}
	}
	centres.sort((a, b) => a[1] - b[1]);
	const inRegs = (x, y) => regs.includes(cv.reg(x, y));
	for (const [cx, cy] of centres) {
		const d = o.tone(Math.round(cx), Math.round(cy));
		const r = s * (0.95 + rnd() * 0.25);
		const open = (o.open || 0) + (cx - (o.mid || 128)) * (o.splay || 0) + (rnd() - 0.5) * 0.6;
		// cover what is under it, then the rings
		for (let yy = Math.floor(cy - r); yy <= Math.ceil(cy + r); yy++)
			for (let xx = Math.floor(cx - r); xx <= Math.ceil(cx + r); xx++)
				if ((xx - cx) ** 2 + (yy - cy) ** 2 <= r * r && inRegs(xx, yy)) cv.px(xx, yy, fill);
		for (let k = 1; k <= rings; k++) {
			const rr = r * k / rings;
			const pts = [];
			const gapA = 0.9 + 0.35 * (rings - k);
			for (let a = open + gapA; a <= open + Math.PI * 2 - gapA; a += 0.12) pts.push([cx + Math.cos(a) * rr, cy + Math.sin(a) * rr]);
			if (pts.length > 1) stroke(cv, pts, k === rings ? (d > 0.5 ? 1.6 : 1.1) : 1, C.INK, false, inRegs);
		}
		if (d > 0.45) {
			for (let yy = Math.floor(cy - r); yy <= Math.ceil(cy + r); yy++)
				for (let xx = Math.floor(cx - r); xx <= Math.ceil(cx + r); xx++) {
					const e = Math.hypot(xx - cx, yy - cy);
					const a = Math.atan2(yy - cy, xx - cx);
					const away = Math.cos(a - open);
					if (e <= r && e > r * 0.3 && away < -0.2 && inRegs(xx, yy) && (xx + yy) % 2 === 0 && d > 0.6) cv.px(xx, yy, C.INK);
				}
		}
	}
}

// Locks, as Graf cut beards: bundles of strands running down and hooking out from the middle (mid) at the
// end, in staggered rows, each row laid over the one above (so whatever was cut under them shows in the
// hollows between), more strands and a heavier edge on the shaded side where the tone is deep.
function locks(cv, regs, o) {
	const len = o.len || 20, wid = o.wid || 9, fill = o.fill || C.GREY, mid = o.mid || 128;
	let seed = o.seed || 5;
	const rnd = () => { seed = (seed * 16807) % 2147483647; return seed / 2147483647; };
	const inRegs = (x, y) => regs.includes(cv.reg(x, y));
	const list = [];
	let row = 0;
	for (let y = (o.top || 0); y < H + len; y += len * (o.step || 0.5), row++)
		for (let x = (row % 2) * wid * 0.5 - wid; x < W + wid; x += wid * 0.92) {
			const cx = x + (rnd() - 0.5) * wid * 0.3, cy = y + (rnd() - 0.5) * len * 0.15;
			if (inRegs(Math.round(cx), Math.round(cy - len * 0.2))) list.push([cx, cy]);
		}
	for (const [cx, cy] of list) {
		const side = cx < mid ? -1 : 1;
		const lean = (cx - mid) * (o.splay || 0.25);
		const l = len * (0.85 + rnd() * 0.3), w = wid * (0.9 + rnd() * 0.25);
		const d = o.tone(Math.round(cx), Math.round(cy));
		// the spine: down, leaning out, hooking at the end
		const spine = [[cx - lean * 0.1 - side * w * 0.15, cy - l / 2], [cx + lean * 0.15 + side * w * 0.12, cy - l / 6],
			[cx + lean * 0.35 - side * w * 0.05, cy + l / 5], [cx + lean * 0.5 + side * w * 0.45, cy + l / 2 - 1]];
		const pts = spline(spine, false, 1);
		const n = pts.length;
		const left = [], right = [];
		for (let i = 0; i < n; i++) {
			const a = pts[Math.max(0, i - 1)], b = pts[Math.min(n - 1, i + 1)];
			const dx = b[0] - a[0], dy = b[1] - a[1], ll = Math.hypot(dx, dy) || 1;
			const half = w / 2 * Math.pow(Math.sin(Math.PI * (0.12 + 0.88 * i / (n - 1))), 0.6);
			left.push([pts[i][0] - dy / ll * half, pts[i][1] + dx / ll * half]);
			right.push([pts[i][0] + dy / ll * half, pts[i][1] - dx / ll * half]);
		}
		const body = left.concat(right.reverse());
		const k = new Canvas();
		fillPoly(k, body, null, 1);
		for (let yy = Math.floor(cy - l); yy <= Math.ceil(cy + l); yy++) for (let xx = Math.floor(cx - l); xx <= Math.ceil(cx + l); xx++)
			if (k.reg(xx, yy) === 1 && inRegs(xx, yy)) cv.px(xx, yy, fill);
		const strands = d > 0.55 ? 4 : d > 0.25 ? 3 : 2;
		lock(cv, spine, strands, w / (strands + 0.6), [0.3, d > 0.6 ? 1.3 : 1, 0.5], inRegs);
		// the edge on the shaded side (away from the light: the right, and the hook's underside)
		const edge = side > 0 || d > 0.5 ? right.slice().reverse() : left;
		stroke(cv, edge.filter((p, i) => i % 2 === 0), [0.4, d > 0.5 ? 1.8 : 1.2, 1.4], C.INK, false, inRegs);
		// the hook: a curl turning back under the tip
		const tip = pts[n - 1];
		spiral(cv, tip[0] - side * 2, tip[1] - 1.5, w * 0.36, 0.9, side, side > 0 ? 0 : Math.PI, d > 0.5 ? 1.4 : 1, inRegs);
	}
}

// Rows of little rings (mail), the gaps between rows dark where the tone is deep.
function mail(cv, regs, tone) {
	for (let y = 0; y < H; y += 3) for (let x = -4; x < W; x += 4) {
		const mx = x + ((y / 3) % 2) * 2;
		if (regs.includes(cv.reg(mx + 1, y)) && cv.col(mx + 1, y) !== C.INK) {
			cv.px(mx, y, C.INK); cv.px(mx + 1, y + 1, C.INK); cv.px(mx + 2, y, C.INK);
		}
	}
	for (let y = 0; y < H; y++) for (let x = 0; x < W; x++)
		if (regs.includes(cv.reg(x, y)) && cv.col(x, y) !== C.INK && y % 3 === 2 && tone(x, y) > 0.4) cv.px(x, y, C.INK);
}

// ------------------------------------------------------------------ output

function rgba(cv, washes = true) {
	const out = Buffer.alloc(W * H * 4);
	for (let i = 0; i < W * H; i++) {
		let k = cv.c[i];
		if (!washes && WASHES.includes(k)) k = C.PAPER;
		if (!washes && k === C.SKIN) k = C.PAPER;
		const h = COLORS[k];
		out[i * 4] = parseInt(h.slice(1, 3), 16); out[i * 4 + 1] = parseInt(h.slice(3, 5), 16);
		out[i * 4 + 2] = parseInt(h.slice(5, 7), 16); out[i * 4 + 3] = h.length > 7 ? parseInt(h.slice(7, 9), 16) : 255;
	}
	return out;
}

const CRC = (() => { const t = new Int32Array(256); for (let n = 0; n < 256; n++) { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; t[n] = c; } return t; })();
function crc32(b) { let c = -1; for (let i = 0; i < b.length; i++) c = CRC[(c ^ b[i]) & 255] ^ (c >>> 8); return (c ^ -1) >>> 0; }

// A PNG of an RGBA buffer w x h, scaled up sc times (nearest).
function png(buf, w, h, sc = 1) {
	const ww = w * sc, hh = h * sc;
	const raw = Buffer.alloc((ww * 4 + 1) * hh);
	for (let y = 0; y < hh; y++) {
		raw[y * (ww * 4 + 1)] = 0;
		for (let x = 0; x < ww; x++) buf.copy(raw, y * (ww * 4 + 1) + 1 + x * 4, ((Math.floor(y / sc) * w) + Math.floor(x / sc)) * 4, ((Math.floor(y / sc) * w) + Math.floor(x / sc)) * 4 + 4);
	}
	const chunk = (type, data) => {
		const len = Buffer.alloc(4); len.writeUInt32BE(data.length);
		const td = Buffer.concat([Buffer.from(type), data]);
		const crc = Buffer.alloc(4); crc.writeUInt32BE(crc32(td));
		return Buffer.concat([len, td, crc]);
	};
	const ihdr = Buffer.alloc(13); ihdr.writeUInt32BE(ww, 0); ihdr.writeUInt32BE(hh, 4); ihdr[8] = 8; ihdr[9] = 6;
	return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', ihdr),
		chunk('IDAT', zlib.deflateSync(raw)), chunk('IEND', Buffer.alloc(0))]);
}

module.exports = {W, H, C, COLORS, WASHES, LIGHT, norm, Canvas, spline, fillPoly, shape, ellipse, disc, stroke, lock, spiral,
	outline, misregister, chamfer, hatch, form, ovoid, cut, oval, inside, not, both, curls, locks, mail, rgba, png, clamp, fmod};
