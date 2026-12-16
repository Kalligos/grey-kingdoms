'use strict';
// What towns are built from (2026-12-12), for wc.js: houses with gabled roofs, boxes, round towers with cones
// or battlements, runs of town wall, trees, streets, rivers, fences and the small things of a yard or market.
// Sizes are true units (a design unit of map across); every thing is anchored at the map point of its foot.
const {MAT, SUN, Map3, frame, rng, add, sub, mul, norm, scan} = require('./wc');

const SHADOW = [-SUN[0] / SUN[2], -SUN[1] / SUN[2]]; // the ground offset of a shadow, per unit of height

function hull(pts) {
	const p = pts.slice().sort((a, b) => a[0] - b[0] || a[1] - b[1]);
	const cr = (o, a, b) => (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0]);
	const lo = [], up = [];
	for (const q of p) { while (lo.length >= 2 && cr(lo[lo.length - 2], lo[lo.length - 1], q) <= 0) lo.pop(); lo.push(q); }
	for (let i = p.length - 1; i >= 0; i--) { const q = p[i]; while (up.length >= 2 && cr(up[up.length - 2], up[up.length - 1], q) <= 0) up.pop(); up.push(q); }
	return lo.slice(0, -1).concat(up.slice(0, -1));
}

// The shadow on the ground of the true points (each with its height), hatched.
function castShadow(m, v, pts, step = 5) {
	const g = [];
	for (const p of pts) {
		g.push(v.proj([p[0], p[1], 0]));
		g.push(v.proj([p[0] + SHADOW[0] * p[2], p[1] + SHADOW[1] * p[2], 0]));
	}
	m.shade(hull(g.map(q => [q[0], q[1]])), step);
}

const axes = rot => [[Math.cos(rot), Math.sin(rot), 0], [-Math.sin(rot), Math.cos(rot), 0]];

// A box: centre c (true offset in view v), turned rot, w by d, from z0 to z1. mats: side and top washes.
function box(m, v, c, rot, w, d, z0, z1, side, top = side, o = {}) {
	const [ex, ey] = axes(rot);
	const P = (a, b, z) => add(add(c, add(mul(ex, a * w / 2), mul(ey, b * d / 2))), [0, 0, z]);
	const inside = add(c, [0, 0, (z0 + z1) / 2]);
	const ring = [[-1, 1], [1, 1], [1, -1], [-1, -1]];
	const faces = [];
	for (let k = 0; k < 4; k++) {
		const [a0, b0] = ring[k], [a1, b1] = ring[(k + 1) % 4];
		faces.push(m.face(v, [P(a0, b0, z0), P(a1, b1, z0), P(a1, b1, z1), P(a0, b0, z1)], side, {inside, hatch: o.hatch}));
	}
	if (top !== false) faces.push(m.face(v, ring.map(([a, b]) => P(a, b, z1)), top, {inside, hatch: 'd'}));
	return faces;
}

// Masonry: short ink strokes over a wall face's frame f (L long, H high).
function masonry(m, v, f, L, H, r, density = 0.06) {
	const n = Math.floor(L * H * density);
	for (let k = 0; k < n; k++) {
		const u = r.range(1, L - 2), z = r.range(1, H - 1), l = r.range(1.2, 2.6);
		m.line3(v, f(u, z), f(Math.min(L - 0.5, u + l), z));
	}
}

// Windows and a door on a wall face: f its frame, L its length, h the wall's height.
function openings(m, v, f, L, h, r, o = {}) {
	const stories = h >= 13 ? 2 : 1;
	const sh = h / stories;
	const door = o.door ? (o.doorAt !== undefined ? o.doorAt : L / 2) : null;
	for (let s = 0; s < stories; s++) {
		const z0 = s * sh + sh * 0.42, z1 = z0 + Math.min(3.6, sh * 0.42);
		const n = Math.max(1, Math.floor((L - 2) / 7));
		for (let k = 0; k < n; k++) {
			const u = (k + 0.5) * L / n;
			if (s === 0 && door !== null && Math.abs(u - door) < 4.5) continue;
			if (r() < 0.15) continue;
			const ww = o.wide ? 3.4 : 2.4;
			m.face(v, [f(u - ww / 2, z0), f(u + ww / 2, z0), f(u + ww / 2, z1), f(u - ww / 2, z1)], MAT.DARK, {tone: 0, bias: 0.25, hatch: false, both: true});
			if (o.shutters) m.line3(v, f(u - ww / 2 - 1, z0 - 0.6), f(u + ww / 2 + 1, z0 - 0.6));
		}
		if (s === 0 && stories === 2 && !o.stone) m.line3(v, f(0, sh), f(L, sh)); // the jetty's beam
	}
	if (door !== null) {
		const dh = Math.min(h - 1.5, 7), dw = o.doorW || 3.6;
		const pts = [f(door - dw / 2, 0), f(door + dw / 2, 0), f(door + dw / 2, dh - 1.2), f(door, dh), f(door - dw / 2, dh - 1.2)];
		m.face(v, pts, o.doorMat || MAT.WOOD, {tone: 2, bias: 0.25, hatch: 'v', both: true});
	}
	if (o.timber && !o.stone) {
		for (let u = 4; u < L - 2; u += r.range(5, 8)) m.line3(v, f(u, 0.5), f(u, h - 0.5));
	}
}

// Lines over a roof slope f (L along the eave, S up the slope) after its kind.
function roofLines(m, v, f, L, S, kind, r) {
	if (kind === 'thatch') {
		for (let u = 0.8; u < L - 0.5; u += r.range(1.3, 2.4)) {
			const a = r.range(0, S * 0.3), b = Math.min(S - 0.3, a + r.range(S * 0.4, S));
			m.line3(v, f(u, a), f(u + r.range(-0.4, 0.4), b));
		}
		m.line3(v, f(0, 0.8), f(L, 0.8));
	} else if (kind === 'slate') {
		for (let s = 2.2; s < S - 0.5; s += 2.6) m.line3(v, f(0.3, s), f(L - 0.3, s));
		for (let s = 0; s < S - 1; s += 2.6) for (let u = (s / 2.6) % 2 ? 2 : 4; u < L - 1; u += 4) m.line3(v, f(u, s), f(u, Math.min(S, s + 2.6)));
	} else {
		for (let u = 1.6; u < L - 0.8; u += 2.6) m.line3(v, f(u, 0.3), f(u, S - 0.3));
	}
}

const ROOF_MAT = {tile: () => MAT.TILE, tile2: () => MAT.TILE2, tile3: () => MAT.TILE3, thatch: () => MAT.THATCH, slate: () => MAT.SLATE,
	canvas: () => MAT.CANVAS, red: () => MAT.RED, blue: () => MAT.BLUE, gold: () => MAT.GOLD};

// A house: o.X, o.Y its foot's centre on the map; w by d (true units), turned rot (radians: 0 has its front
// to the south); walls h high, the roof rh above them; ridge 'w' (along its width: eaves to the front) or
// 'd' (a gable to the front); wall: a wash (PLASTER, OCHRE, WHITE, STONE); roof: 'tile' 'tile2' 'tile3'
// 'thatch' 'slate'; door (on the front), timber, chimney (where along the ridge, 0..1), smoke (gathers its
// top), hip (a hipped roof). Returns its parts, for anything to add.
function house(m, o) {
	const r = o.r || rng(Math.round(o.X * 7 + o.Y * 13));
	const v = m.view(o.X, o.Y);
	const {w, d, h, rh} = o;
	const rot = o.rot || 0;
	const [ex, ey] = axes(rot);
	const P = (a, b, z) => add(add(mul(ex, a), mul(ey, b)), [0, 0, z]);
	const inside = [0, 0, h / 2];
	const wallMat = o.wall || MAT.PLASTER;
	const stone = wallMat === MAT.STONE || wallMat === MAT.STONE2;
	const kind = (o.roof || 'tile').replace(/\d$/, '');
	const roofMat = ROOF_MAT[o.roof || 'tile']();
	const alongW = o.ridge !== 'd';
	const ov = o.ov === undefined ? 1.4 : o.ov;
	const hw = w / 2, hd = d / 2;
	castShadow(m, v, alongW
		? [[...P(-hw, hd, h).slice(0, 2), h], [...P(hw, hd, h).slice(0, 2), h], [...P(-hw, 0, h + rh).slice(0, 2), h + rh], [...P(hw, 0, h + rh).slice(0, 2), h + rh], [...P(hw, -hd, h).slice(0, 2), h], [...P(-hw, -hd, h).slice(0, 2), h]]
		: [[...P(-hw, hd, h).slice(0, 2), h], [...P(hw, hd, h).slice(0, 2), h], [...P(0, hd, h + rh).slice(0, 2), h + rh], [...P(0, -hd, h + rh).slice(0, 2), h + rh], [...P(hw, -hd, h).slice(0, 2), h], [...P(-hw, -hd, h).slice(0, 2), h]]);
	// the walls, left to right as seen from outside: front, right, back, left
	const sides = [
		{p0: P(-hw, hd, 0), p1: P(hw, hd, 0), L: w, gable: !alongW, front: true},
		{p0: P(hw, hd, 0), p1: P(hw, -hd, 0), L: d, gable: alongW},
		{p0: P(hw, -hd, 0), p1: P(-hw, -hd, 0), L: w, gable: !alongW},
		{p0: P(-hw, -hd, 0), p1: P(-hw, hd, 0), L: d, gable: alongW},
	];
	const parts = {v, faces: []};
	for (const s of sides) {
		const U = norm(sub(s.p1, s.p0));
		const top0 = add(s.p0, [0, 0, h]), top1 = add(s.p1, [0, 0, h]);
		const pts = [s.p0, s.p1, top1];
		if (s.gable && !o.hip) pts.push(add(add(s.p0, mul(U, s.L / 2)), [0, 0, h + rh]));
		pts.push(top0);
		const fc = m.face(v, pts, wallMat, {inside});
		if (!fc) continue;
		const f = frame(s.p0, U, [0, 0, 1]);
		if (stone) masonry(m, v, f, s.L, h, r);
		openings(m, v, f, s.L, h, r, {door: s.front && o.door !== false, doorAt: o.doorAt, timber: o.timber, stone, wide: o.wide});
		if (s.gable && !o.hip && rh > 6) m.face(v, [f(s.L / 2 - 1, h + rh * 0.35), f(s.L / 2 + 1, h + rh * 0.35), f(s.L / 2 + 1, h + rh * 0.35 + 2.4), f(s.L / 2 - 1, h + rh * 0.35 + 2.4)], MAT.DARK, {tone: 0, bias: 0.25, hatch: false, both: true});
		parts.faces.push({fc, f, L: s.L, front: !!s.front});
	}
	// the roof
	const drop = ov * rh / (alongW ? hd : hw);
	const slopes = [];
	if (alongW) {
		const rx = o.hip ? hw * 0.45 : hw + ov;
		slopes.push([P(-hw - ov, hd + ov, h - drop), P(hw + ov, hd + ov, h - drop), P(rx, 0, h + rh), P(-rx, 0, h + rh)]);
		slopes.push([P(hw + ov, -hd - ov, h - drop), P(-hw - ov, -hd - ov, h - drop), P(-rx, 0, h + rh), P(rx, 0, h + rh)]);
		if (o.hip) {
			slopes.push([P(hw + ov, hd + ov, h - drop), P(hw + ov, -hd - ov, h - drop), P(rx, 0, h + rh)]);
			slopes.push([P(-hw - ov, -hd - ov, h - drop), P(-hw - ov, hd + ov, h - drop), P(-rx, 0, h + rh)]);
		}
	} else {
		const ry = o.hip ? hd * 0.45 : hd + ov;
		slopes.push([P(hw + ov, hd + ov, h - drop), P(hw + ov, -hd - ov, h - drop), P(0, -ry, h + rh), P(0, ry, h + rh)]);
		slopes.push([P(-hw - ov, -hd - ov, h - drop), P(-hw - ov, hd + ov, h - drop), P(0, ry, h + rh), P(0, -ry, h + rh)]);
		if (o.hip) {
			slopes.push([P(-hw - ov, hd + ov, h - drop), P(hw + ov, hd + ov, h - drop), P(0, ry, h + rh)]);
			slopes.push([P(hw + ov, -hd - ov, h - drop), P(-hw - ov, -hd - ov, h - drop), P(0, -ry, h + rh)]);
		}
	}
	for (const s of slopes) {
		const fc = m.face(v, s, roofMat, {inside, hatch: 'd'});
		if (!fc) continue;
		const U = norm(sub(s[1], s[0]));
		const L = Math.hypot(...sub(s[1], s[0]));
		const apex = s.length === 4 ? add(s[3], mul(sub(s[2], s[3]), 0.5)) : s[2];
		const mid = add(s[0], mul(sub(s[1], s[0]), 0.5));
		const Vd = sub(apex, mid), S = Math.hypot(...Vd);
		if (s.length === 4 && !o.hip) roofLines(m, v, frame(s[0], U, mul(Vd, 1 / S)), L, S, kind, r);
		else {
			// a hipped slope: lines toward its top, kept inside it
			const n = Math.floor(L / 2.6);
			for (let k = 1; k < n; k++) {
				const a = add(s[0], mul(sub(s[1], s[0]), k / n));
				const top = s.length === 4 ? add(s[3], mul(sub(s[2], s[3]), k / n)) : s[2];
				m.line3(v, add(a, mul(sub(top, a), 0.05)), add(a, mul(sub(top, a), kind === 'thatch' ? r.range(0.5, 0.95) : 0.92)));
			}
		}
		parts.faces.push({fc, roof: true});
	}
	if (o.chimney !== undefined && o.chimney !== null) {
		const t = o.chimney - 0.5;
		const c = alongW ? P(t * w * 0.8, -hd * 0.25, 0) : P(-hw * 0.25, t * d * 0.8, 0);
		box(m, v, c, rot, 2.6, 2.6, h, h + rh + 3.5, MAT.STONE2, MAT.DARK);
		if (o.smoke) { const p = v.proj(add(c, [0, 0, h + rh + 4])); o.smoke.push([Math.round(p[0]), Math.round(p[1])]); }
	}
	return parts;
}

// A round tower: n sides of radius rad, h tall; cone (its height) or battlements; slits.
function tower(m, o) {
	const r = o.r || rng(Math.round(o.X * 5 + o.Y * 11));
	const v = m.view(o.X, o.Y);
	const {rad, h} = o;
	const n = o.n || 16;
	const ring = (rr, z, a0 = 0) => Array.from({length: n}, (_, k) => { const a = a0 + k / n * Math.PI * 2; return [Math.cos(a) * rr, Math.sin(a) * rr, z]; });
	const top = o.cone ? h + o.cone : h + 3;
	castShadow(m, v, ring(rad, top).concat(ring(rad, 0)), 3);
	const lo = ring(rad, 0), hi = ring(rad, h);
	const inside = [0, 0, h / 2];
	const vis = [];
	for (let k = 0; k < n; k++) {
		const k1 = (k + 1) % n;
		const nx = (lo[k][0] + lo[k1][0]) / 2, ny = (lo[k][1] + lo[k1][1]) / 2;
		vis.push(nx * v.V[0] + ny * v.V[1] > 0.04 * rad);
	}
	for (let k = 0; k < n; k++) {
		if (!vis[k]) continue;
		const k1 = (k + 1) % n;
		const edges = [true, !vis[k1], true, !vis[(k + n - 1) % n]];
		const fc = m.face(v, [lo[k], lo[k1], hi[k1], hi[k]], o.mat || MAT.STONE, {inside, edges, hatch: 'v'});
		if (fc && fc.tone === 1 && k % 2 === 0) m.line3(v, add(lo[k], [0, 0, 0.5]), add(hi[k], [0, 0, -0.5]));
	}
	// masonry and slits on the side facing us (none on a plain one: a pavilion, a hut)
	const f0 = (a, z) => { const ang = Math.PI / 2 + a; return [Math.cos(ang) * rad, Math.sin(ang) * rad, z]; };
	for (let k = 0; k < (o.plain ? 0 : rad * h * 0.05); k++) {
		const a = r.range(-1, 1), z = r.range(1, h - 1);
		m.line3(v, f0(a, z), f0(a + 0.18, z));
	}
	for (const z of o.slits || [h * 0.45]) m.face(v, [f0(-0.07, z), f0(0.07, z), f0(0.07, z + 3.5), f0(-0.07, z + 3.5)], MAT.DARK, {tone: 0, bias: 0.3, hatch: false, edges: false, both: true});
	if (o.cone) {
		const base = ring(rad + 1.5, h - 1), apex = [0, 0, h + o.cone];
		const cv = [];
		for (let k = 0; k < n; k++) {
			const k1 = (k + 1) % n;
			const mx = (base[k][0] + base[k1][0]) / 2, my = (base[k][1] + base[k1][1]) / 2;
			const nn = norm([mx, my, (rad + 1.5) * (rad + 1.5) / o.cone]);
			cv.push(nn[0] * v.V[0] + nn[1] * v.V[1] + nn[2] * v.V[2] > 0.02);
		}
		const mat = ROOF_MAT[o.roof || 'slate']();
		for (let k = 0; k < n; k++) {
			if (!cv[k]) continue;
			const k1 = (k + 1) % n;
			m.face(v, [base[k], base[k1], apex], mat, {inside, edges: [true, !cv[k1], !cv[(k + n - 1) % n]], hatch: 'd'});
			m.line3(v, base[k], add(apex, mul(sub(base[k], apex), 0.04)));
		}
		if (o.flag) {
			const p = v.proj(apex);
			m.line2([p[0], p[1], p[2] + 2], [p[0], p[1] - 9, p[2] + 2]);
			if (o.flags) o.flags.push([Math.round(p[0]), Math.round(p[1]) - 9, o.flag]);
		}
	} else {
		m.face(v, ring(rad, h), MAT.STONE2, {inside: [0, 0, 0], tone: 1, hatch: false});
		const mer = 2 * Math.floor(n / 2);
		for (let k = 0; k < mer; k += 2) {
			const a0 = k / mer * Math.PI * 2, a1 = (k + 1) / mer * Math.PI * 2;
			const c = [Math.cos((a0 + a1) / 2) * (rad - 0.7), Math.sin((a0 + a1) / 2) * (rad - 0.7), 0];
			box(m, v, c, (a0 + a1) / 2 + Math.PI / 2, rad * (a1 - a0) * 1.02, 1.5, h, h + 3, o.mat || MAT.STONE);
		}
	}
	return v;
}

// A run of town wall between map points a and b (on the ground), h high and t thick, its battlements on the
// side away from out (a map point inside the town). gates: [[at (0..1), width]] arches through it.
function wallRun(m, a, b, o) {
	const r = o.r || rng(Math.round(a[0] * 3 + b[1] * 5));
	const X = (a[0] + b[0]) / 2, Y = (a[1] + b[1]) / 2;
	const v = m.view(X, Y);
	const A = [...v.dir(a[0] - X, a[1] - Y), 0], B = [...v.dir(b[0] - X, b[1] - Y), 0];
	const U = norm(sub(B, A)), L = Math.hypot(...sub(B, A));
	let N = [-U[1], U[0], 0];
	const c = [...v.dir(o.inside[0] - X, o.inside[1] - Y), 0];
	if (N[0] * c[0] + N[1] * c[1] > 0) N = mul(N, -1); // N: outward
	const {h, t} = o;
	const O0 = add(A, mul(N, t / 2)), O1 = add(B, mul(N, t / 2)), I0 = add(A, mul(N, -t / 2)), I1 = add(B, mul(N, -t / 2));
	const up = z => p => add(p, [0, 0, z]);
	castShadow(m, v, [[...O0.slice(0, 2), h + 3], [...O1.slice(0, 2), h + 3], [...I0.slice(0, 2), h], [...I1.slice(0, 2), h]]);
	const inside = add(add(A, mul(sub(B, A), 0.5)), [0, 0, h / 2]);
	const outer = m.face(v, [O0, O1, up(h)(O1), up(h)(O0)], o.mat || MAT.STONE, {inside});
	const inner = m.face(v, [I1, I0, up(h)(I0), up(h)(I1)], o.mat || MAT.STONE, {inside});
	m.face(v, [up(h)(O0), up(h)(O1), up(h)(I1), up(h)(I0)], o.palisade ? o.mat : MAT.STONE2, {inside: [0, 0, -1e3], tone: 1, hatch: false});
	for (const [fc, p0, p1] of [[outer, O0, O1], [inner, I1, I0]]) {
		if (!fc) continue;
		const f = frame(p0, norm(sub(p1, p0)), [0, 0, 1]);
		if (o.palisade) for (let u = 1.6; u < L - 0.5; u += 1.8) m.line3(v, f(u, 0.4), f(u, h - 0.2)); // the logs
		else masonry(m, v, f, L, h, r, 0.05);
		for (const [at, gw] of o.gates || []) {
			const u = p0 === O0 ? at * L : (1 - at) * L, gh = Math.min(h - 3, gw * 1.4);
			const arch = [];
			if (o.palisade) arch.push(f(u + gw / 2, gh), f(u - gw / 2, gh));
			else for (let k = 0; k <= 10; k++) { const an = Math.PI * k / 10; arch.push(f(u + Math.cos(an) * gw / 2, gh - gw / 2 + Math.sin(an) * gw / 2)); }
			m.face(v, [f(u + gw / 2, 0), ...arch, f(u - gw / 2, 0)], MAT.DARK, {tone: 2, bias: 0.3, hatch: false, both: true});
		}
	}
	if (o.palisade) { // sharpened tops
		for (let s = 0.9; s < L - 0.5; s += 1.8) {
			const c0 = add(add(A, mul(U, s - 0.9)), mul(N, t / 2)), c1 = add(add(A, mul(U, s + 0.9)), mul(N, t / 2));
			const tip = add(add(add(A, mul(U, s)), mul(N, t / 2)), [0, 0, h + 2.2]);
			m.face(v, [add(c0, [0, 0, h]), add(c1, [0, 0, h]), tip], o.mat, {inside, hatch: false, both: true});
		}
		return v;
	}
	// battlements along the outer edge
	const step = 4.4;
	for (let s = 1.6; s < L - 1.6; s += step) {
		const cpt = add(add(A, mul(U, s)), mul(N, t / 2 - 0.8));
		box(m, v, cpt, Math.atan2(U[1], U[0]), 2.4, 1.6, h, h + 3, o.mat || MAT.STONE);
	}
	return v;
}

// A tree: its foot at the map point (X, Y), a crown of radius rad (map pixels) on a trunk trunk high.
function tree(m, X, Y, rad, o = {}) {
	const r = o.r || rng(Math.round(X * 31 + Y * 17));
	const trunk = o.trunk || rad * 0.8;
	const cy = Y - trunk * 0.77 - rad;
	const d0 = m.gdep(Y);
	const dep = y => d0 + (Y - y) / 0.766 * 0.643 + 0.5; // a billboard standing at its foot
	// shadow to the north-east
	const sx = X + rad * 0.95, sy = Y - rad * 0.3;
	const sh = [];
	for (let k = 0; k < 16; k++) { const a = k / 16 * Math.PI * 2; sh.push([sx + Math.cos(a) * rad * 1.15, sy + Math.sin(a) * rad * 0.5]); }
	m.shade(sh, 5);
	// trunk
	for (let y = Math.round(cy + rad * 0.5); y <= Y; y++) for (let x = Math.round(X) - 1; x <= Math.round(X); x++) {
		if (!m.in(x, y)) continue;
		const i = y * m.w + x, d = dep(y);
		if (d < m.dep[i]) continue;
		m.dep[i] = d; m.mat[i] = MAT.WOOD; m.reg[i] = 0; m.tone[i] = 1;
		if (x === Math.round(X)) m.inkAt(i, d);
	}
	// the crown: lumps around its edge
	const k = o.lumps || Math.max(6, Math.round(rad * 0.9));
	const ph = r() * 6.28;
	const pts = [];
	for (let i = 0; i < 64; i++) {
		const a = i / 64 * Math.PI * 2;
		const lump = Math.abs(Math.sin(a * k / 2 + ph));
		pts.push([X + Math.cos(a) * rad * (0.86 + 0.16 * lump), cy + Math.sin(a) * rad * (0.82 + 0.14 * lump)]);
	}
	const reg = m.newReg();
	const leaf = o.leaf || MAT.LEAF;
	const inside = new Set();
	scan(m.w, m.h, pts, (i, x, y) => {
		const d = dep(y) + 0.4;
		if (d < m.dep[i]) return;
		inside.add(i);
		m.dep[i] = d; m.mat[i] = leaf; m.reg[i] = reg;
		const lx = (x - X) / rad, ly = (y - cy) / rad;
		const lit = -0.7 * lx - 0.6 * ly;
		m.tone[i] = lit > 0.25 ? 0 : lit > -0.35 ? 1 : 2;
		if (m.tone[i] === 2 && (x + y) % 3 === 0) m.inkAt(i, d);
	});
	for (const i of inside) {
		const x = i % m.w, y = (i - x) / m.w;
		if (!inside.has(i - 1) || !inside.has(i + 1) || !inside.has(i - m.w) || !inside.has(i + m.w)) m.inkAt(i, m.dep[i]);
	}
	// leafy curls inside
	const curls = Math.round(rad * rad * 0.06);
	for (let c = 0; c < curls; c++) {
		const a = r() * 6.28, rr = Math.sqrt(r()) * rad * 0.7;
		const x0 = X + Math.cos(a) * rr, y0 = cy + Math.sin(a) * rr * 0.9;
		for (let s = 0; s < 5; s++) {
			const t = Math.PI * (0.1 + s / 5 * 0.8);
			const x = Math.round(x0 + Math.cos(t) * 1.8), y = Math.round(y0 + Math.sin(t) * 1.3);
			const i = y * m.w + x;
			if (inside.has(i)) m.inkAt(i, m.dep[i]);
		}
	}
}

// Points spaced along a polyline, with the direction there: [[x, y, dx, dy, s]].
function along(pts, step, from = 0) {
	const out = [];
	let s = 0, next = from;
	for (let k = 1; k < pts.length; k++) {
		const [x0, y0] = pts[k - 1], [x1, y1] = pts[k];
		const l = Math.hypot(x1 - x0, y1 - y0);
		while (next <= s + l) {
			const t = (next - s) / l;
			out.push([x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, (x1 - x0) / l, (y1 - y0) / l, next]);
			next += typeof step === 'function' ? step() : step;
		}
		s += l;
	}
	return out;
}

// A band along a polyline (map pixels), wid wide: its pixels, through only(i, x, y) false to stop.
function band(m, pts, wid, fn) {
	const seen = new Uint8Array(m.w * m.h);
	for (let k = 1; k < pts.length; k++) {
		const [x0, y0] = pts[k - 1], [x1, y1] = pts[k];
		const n = Math.ceil(Math.hypot(x1 - x0, y1 - y0));
		for (let s = 0; s <= n; s++) {
			const cx = x0 + (x1 - x0) * s / n, cy = y0 + (y1 - y0) * s / n;
			const rw = typeof wid === 'function' ? wid(k - 1 + s / n) : wid;
			for (let y = Math.floor(cy - rw); y <= Math.ceil(cy + rw); y++) for (let x = Math.floor(cx - rw); x <= Math.ceil(cx + rw); x++) {
				if (!m.in(x, y) || (x + 0.5 - cx) ** 2 + (y + 0.5 - cy) ** 2 > rw * rw) continue;
				const i = y * m.w + x;
				if (!seen[i]) { seen[i] = 1; fn(i, x, y); }
			}
		}
	}
	return seen;
}

// A fence of posts and a rail from map point a to b.
function fence(m, pts, o = {}) {
	const ph = o.h || 4;
	for (let k = 1; k < pts.length; k++) {
		const a = pts[k - 1], b = pts[k];
		const n = Math.max(1, Math.round(Math.hypot(b[0] - a[0], b[1] - a[1]) / (o.step || 4)));
		for (let s = 0; s <= n; s++) {
			const x = a[0] + (b[0] - a[0]) * s / n, y = a[1] + (b[1] - a[1]) * s / n, d = m.gdep(y) + 1;
			m.line2([x, y, d], [x, y - ph * 0.77, d + ph * 0.64]);
		}
		const d0 = m.gdep(a[1]) + 1, d1 = m.gdep(b[1]) + 1;
		m.line2([a[0], a[1] - ph * 0.6, d0 + 2], [b[0], b[1] - ph * 0.6, d1 + 2]);
	}
}

// A river along the polyline pts (map pixels), wid(t) or wid wide: water with inked banks and ripples.
function river(m, pts, wid, r) {
	const reg = m.newReg();
	const cells = [];
	band(m, pts, wid, (i, x, y) => { m.mat[i] = MAT.WATER; m.reg[i] = reg; m.tone[i] = 0; cells.push(i); });
	const isW = i => m.mat[i] === MAT.WATER && m.reg[i] === reg;
	for (const i of cells) {
		const x = i % m.w, y = (i - x) / m.w;
		if (!isW(i - 1) || !isW(i + 1) || !isW(i - m.w) || !isW(i + m.w)) m.inkAt(i, m.gdep(y) + 0.3);
	}
	const n = Math.round(cells.length / 90);
	for (let k = 0; k < n; k++) {
		const i = cells[Math.floor(r() * cells.length)];
		const x = i % m.w, y = (i - x) / m.w;
		const l = r.int(3, 7);
		let ok = true;
		for (let s = -1; s <= l + 1; s++) for (let dy = -2; dy <= 2; dy++) if (!isW(i + s + dy * m.w)) ok = false;
		if (!ok) continue;
		for (let s = 0; s <= l; s++) m.gdot(x + s, y + (Math.floor(s / 2) % 2 === 0 ? 0 : -1));
	}
	return reg;
}

// ------------------------------------------------------------------ shared by the maps

function inPoly(x, y, poly) {
	let c = false;
	for (let i = 0, j = poly.length - 1; i < poly.length; j = i++) {
		const [xi, yi] = poly[i], [xj, yj] = poly[j];
		if ((yi > y) !== (yj > y) && x < (xj - xi) * (y - yi) / (yj - yi) + xi) c = !c;
	}
	return c;
}
function distSeg(px, py, a, b) {
	const dx = b[0] - a[0], dy = b[1] - a[1];
	const t = Math.max(0, Math.min(1, ((px - a[0]) * dx + (py - a[1]) * dy) / (dx * dx + dy * dy)));
	return Math.hypot(px - a[0] - t * dx, py - a[1] - t * dy);
}
function distLine(px, py, pts) {
	let d = 1e9;
	for (let i = 1; i < pts.length; i++) d = Math.min(d, distSeg(px, py, pts[i - 1], pts[i]));
	return d;
}

// A stone bridge from map point a to b: a deck w wide and h high on arches, with piers and parapets. turn:
// more of a turn for the view, so a bridge running up the map shows a side.
function bridge(m, a, b, o = {}) {
	const turn = o.turn === undefined ? -0.55 : o.turn, bw = o.w || 18, bh = o.h || 10;
	const X = (a[0] + b[0]) / 2, Y = (a[1] + b[1]) / 2;
	const v = m.view(X, Y, turn);
	const A = [...v.dir(a[0] - X, a[1] - Y), 0], B = [...v.dir(b[0] - X, b[1] - Y), 0];
	const U = norm(sub(B, A)), L = Math.hypot(...sub(B, A)) + 8;
	const rot = Math.atan2(U[1], U[0]);
	const N = [-U[1], U[0], 0];
	const end = s => add(mul(U, s * L / 2), [0, 0, 0]);
	const hw = bw / 2 + 1;
	castShadow(m, v, [[...add(end(-1), mul(N, hw)).slice(0, 2), bh + 2], [...add(end(1), mul(N, hw)).slice(0, 2), bh + 2], [...add(end(-1), mul(N, -hw)).slice(0, 2), bh + 2], [...add(end(1), mul(N, -hw)).slice(0, 2), bh + 2]]);
	// piers with cutwaters, upstream and down
	for (const t of [-1 / 6, 1 / 6]) for (const sgn of [1, -1]) {
		const c = add(mul(U, t * L), mul(N, sgn * (bw / 2 + 1.5)));
		box(m, v, c, rot, 7, 5, 0, bh * 0.8, MAT.STONE, MAT.STONE2);
	}
	box(m, v, [0, 0, 0], rot, L, bw, 0, bh, MAT.STONE, MAT.STREET);
	for (const sgn of [1, -1]) {
		const side = mul(N, sgn * bw / 2);
		const f = frame(add(mul(U, -L / 2), side), U, [0, 0, 1]);
		for (let k = 0; k < 3; k++) {
			const u = L * (k + 0.5) / 3, aw = L / 3 * 0.6;
			const arch = [];
			for (let q = 0; q <= 10; q++) { const an = Math.PI * q / 10; arch.push(f(u + Math.cos(an) * aw / 2, 1 + Math.sin(an) * bh * 0.6)); }
			m.face(v, [f(u + aw / 2, 0), ...arch, f(u - aw / 2, 0)], MAT.DARK, {tone: 2, bias: 0.3, hatch: false, both: true});
		}
		box(m, v, add(side, mul(N, -sgn * 1)), rot, L, 2, bh, bh + 3, MAT.STONE);
	}
}

function cart(m, X, Y, rot = 0.2) {
	const v = m.view(X, Y);
	box(m, v, [0, 0, 0], rot, 14, 8, 3, 7, MAT.WOOD, MAT.HAY);
	for (const s of [-1, 1]) {
		const c = [s * 3, 4.5, 3];
		const pts = [];
		for (let k = 0; k < 12; k++) { const a = k / 12 * Math.PI * 2; pts.push([c[0] + Math.cos(a) * 3, c[1], c[2] + Math.sin(a) * 3]); }
		m.face(v, pts, MAT.WOOD, {tone: 1, both: true, bias: 0.6, hatch: false});
	}
	m.line3(v, [7, 0, 4], [15, 0, 3]);
}
function barrel(m, X, Y) { tower(m, {X, Y, rad: 2.2, h: 4.5, n: 8, r: rng(X * 3 + Y), slits: [], mat: MAT.WOOD}); }

// A ridge tent: w along its ridge, d across, h to the ridge, turned rot; its door flap on the front end.
function tent(m, X, Y, o = {}) {
	const v = m.view(X, Y);
	const w = o.w || 14, d = o.d || 10, h = o.h || 7, rot = o.rot || 0;
	const [ex, ey] = axes(rot);
	const P = (a, b, z) => add(add(mul(ex, a), mul(ey, b)), [0, 0, z]);
	const mat = o.mat || MAT.CANVAS;
	const inside = [0, 0, h * 0.3];
	castShadow(m, v, [[...P(-w / 2, 0, h).slice(0, 2), h], [...P(w / 2, 0, h).slice(0, 2), h], [...P(-w / 2, d / 2, 0).slice(0, 2), 0], [...P(w / 2, d / 2, 0).slice(0, 2), 0], [...P(w / 2, -d / 2, 0).slice(0, 2), 0], [...P(-w / 2, -d / 2, 0).slice(0, 2), 0]], 4);
	for (const s of [1, -1]) {
		const fc = m.face(v, [P(-w / 2, s * d / 2, 0), P(w / 2, s * d / 2, 0), P(w / 2, 0, h), P(-w / 2, 0, h)], mat, {inside, hatch: 'd'});
		if (fc) for (let u = -w / 2 + 3; u < w / 2 - 1; u += 3.5) m.line3(v, P(u, s * d / 2 * 0.95, 0.3), P(u, 0, h - 0.2)); // the seams
	}
	for (const s of [1, -1]) {
		const fc = m.face(v, [P(s * w / 2, -d / 2, 0), P(s * w / 2, d / 2, 0), P(s * w / 2, 0, h)], mat, {inside});
		if (fc && o.door !== false) m.face(v, [P(s * w / 2, -d / 6, 0), P(s * w / 2, d / 6, 0), P(s * w / 2, 0, h * 0.6)], MAT.DARK, {tone: 2, bias: 0.3, hatch: false, both: true});
	}
	const top = v.proj(P(0, 0, h));
	if (o.flags && o.flag) { m.line2([top[0], top[1], top[2] + 1], [top[0], top[1] - 8, top[2] + 1]); o.flags.push([Math.round(top[0]), Math.round(top[1]) - 8, o.flag]); }
	return v;
}

// A burned-out house: its walls standing with broken tops, the roof gone, a charred floor and a few beams.
function ruin(m, o) {
	const r = o.r || rng(Math.round(o.X * 7 + o.Y * 13));
	const v = m.view(o.X, o.Y);
	const {w, d, h} = o;
	const rot = o.rot || 0;
	const [ex, ey] = axes(rot);
	const P = (a, b, z) => add(add(mul(ex, a), mul(ey, b)), [0, 0, z]);
	const hw = w / 2, hd = d / 2;
	castShadow(m, v, [[...P(-hw, hd, h).slice(0, 2), h * 0.7], [...P(hw, hd, h).slice(0, 2), h * 0.7], [...P(hw, -hd, h).slice(0, 2), h * 0.7], [...P(-hw, -hd, h).slice(0, 2), h * 0.7]]);
	m.face(v, [P(-hw, hd, 0.2), P(hw, hd, 0.2), P(hw, -hd, 0.2), P(-hw, -hd, 0.2)], MAT.CHAR, {tone: 1, hatch: false, edges: false, both: true});
	const corners = [P(-hw, hd, 0), P(hw, hd, 0), P(hw, -hd, 0), P(-hw, -hd, 0)];
	const tops = corners.map(() => h * r.range(0.55, 1));
	for (let k = 0; k < 4; k++) {
		const p0 = corners[k], p1 = corners[(k + 1) % 4];
		const U = sub(p1, p0), L = Math.hypot(...U);
		const n = Math.max(2, Math.round(L / 4));
		const top = [];
		for (let q = n; q >= 0; q--) {
			const t = q / n;
			const z = q === n ? tops[(k + 1) % 4] : q === 0 ? tops[k] : h * r.range(0.25, 0.9);
			top.push(add(add(p0, mul(U, t)), [0, 0, z]));
		}
		const fc = m.face(v, [p0, p1, ...top], o.wall || MAT.STONE, {inside: [0, 0, h / 2], both: true});
		if (fc && fc.facing > 0) {
			const f = frame(p0, norm(U), [0, 0, 1]);
			for (let s = 0; s < L * h * 0.012; s++) { // soot
				const u = r.range(1, L - 1), z = r.range(h * 0.4, h * 0.8);
				m.line3(v, f(u, z), f(u + r.range(0.6, 1.6), z + r.range(-0.5, 0.5)));
			}
		}
	}
	for (let k = 0; k < 2; k++) { // fallen beams
		const a = P(r.range(-hw, hw), hd * r.range(-0.8, 0.8), r.range(0.5, h * 0.5)), b = P(r.range(-hw, hw), hd * r.range(-0.8, 0.8), 0.4);
		m.line3(v, a, b, 0.8);
	}
	if (o.smoke && r() < (o.smokeChance || 0.5)) { const p = v.proj([0, 0, h * 0.6]); o.smoke.push([Math.round(p[0]), Math.round(p[1])]); }
	return v;
}

// A lumpy blob around (cx, cy), rx by ry: map points.
function blob(r, cx, cy, rx, ry, lumps = 5) {
	const ph = r() * 6.28, ph2 = r() * 6.28, pts = [];
	for (let k = 0; k < 40; k++) {
		const a = k / 40 * Math.PI * 2;
		const f = 1 + 0.14 * Math.sin(a * lumps + ph) + 0.08 * Math.sin(a * (lumps + 3) + ph2);
		pts.push([cx + Math.cos(a) * rx * f, cy + Math.sin(a) * ry * f]);
	}
	return pts;
}

// A pool of still water (a marsh's, a mere): the polygon washed WATER, its edge inked, a few ripples.
function pool(m, poly, r, o = {}) {
	const reg = m.newReg();
	const cells = [];
	scan(m.w, m.h, poly, (i, x, y) => {
		if (o.only && !o.only(i, x, y)) return;
		m.mat[i] = o.mat || MAT.WATER; m.reg[i] = reg; m.tone[i] = 0; cells.push(i);
	});
	const isW = i => m.reg[i] === reg;
	for (const i of cells) {
		const x = i % m.w, y = (i - x) / m.w;
		if (!isW(i - 1) || !isW(i + 1) || !isW(i - m.w) || !isW(i + m.w)) m.inkAt(i, m.gdep(y) + 0.3);
	}
	for (let k = 0; k < cells.length / 110; k++) {
		const i = cells[Math.floor(r() * cells.length)];
		const x = i % m.w, y = (i - x) / m.w;
		const l = r.int(2, 5);
		let ok = true;
		for (let s = -1; s <= l + 1; s++) for (let dy = -2; dy <= 2; dy++) if (!isW(i + s + dy * m.w)) ok = false;
		if (ok) for (let s = 0; s <= l; s++) m.gdot(x + s, y);
	}
	return {reg, cells};
}

// A tuft of reeds standing at the map point (x, y).
function reeds(m, x, y, r, n = 4) {
	const d = m.gdep(y) + 1;
	for (let k = 0; k < n; k++) {
		const dx = r.range(-2.5, 2.5), hh = r.range(4, 8), lean = r.range(-1.5, 1.5);
		m.line2([x + dx, y, d], [x + dx + lean, y - hh * 0.77, d + hh * 0.64]);
	}
}

// A hill seen from the south: a mound a wide each way and b high standing on its foot at the map point (X, Y),
// lit from the west and hatched in its shade, with a few strokes of contour.
function hill(m, X, Y, a, b, r, mat = MAT.GRASS) {
	const d0 = m.gdep(Y);
	const dep = y => d0 + (Y - y) / 0.766 * 0.643 + 0.5;
	const pts = [];
	const ph = r() * 6.28;
	for (let k = 0; k <= 40; k++) {
		const t = Math.PI * k / 40;
		const bump = 1 + 0.06 * Math.sin(t * 5 + ph);
		pts.push([X - Math.cos(t) * a, Y - Math.sin(t) * b * bump]);
	}
	const reg = m.newReg();
	const cells = new Set();
	scan(m.w, m.h, pts, (i, x, y) => {
		const d = dep(y);
		if (d < m.dep[i]) return;
		cells.add(i);
		m.dep[i] = d; m.mat[i] = mat; m.reg[i] = reg;
		const lx = (x - X) / a, ly = (Y - y) / b;
		const lit = -0.8 * lx + 0.5 * ly - 0.1;
		m.tone[i] = lit > 0.2 ? 0 : lit > -0.35 ? 1 : 2;
		if (m.tone[i] === 2 && (x - y) % 3 === 0) m.inkAt(i, d);
	});
	for (const i of cells) {
		const x = i % m.w, y = (i - x) / m.w;
		if (!cells.has(i - m.w) || ((!cells.has(i - 1) || !cells.has(i + 1)) && y < Y - 1)) m.inkAt(i, m.dep[i]);
	}
	for (let k = 0; k < 3; k++) { // contour strokes on the lit side
		const t0 = r.range(0.5, 1.2), rr = r.range(0.35, 0.8);
		let prev = null;
		for (let s = 0; s <= 8; s++) {
			const t = t0 + s * 0.08;
			const x = X - Math.cos(t) * a * rr, y = Y - Math.sin(t) * b * rr;
			if (prev && cells.has(Math.round(y) * m.w + Math.round(x))) m.line2([prev[0], prev[1], dep(prev[1]) + 0.1], [x, y, dep(y) + 0.1]);
			prev = [x, y];
		}
	}
}

// A standing stone.
function stone(m, X, Y, r, hgt = 9, girth = 1) {
	const v = m.view(X, Y);
	const rot = r.range(-0.6, 0.6), w = r.range(2.6, 4) * girth, d = r.range(1.8, 2.6) * girth;
	castShadow(m, v, [[-w / 2, 0, hgt], [w / 2, 0, hgt]], 3);
	const [ex, ey] = axes(rot);
	const P = (a, b, z) => add(add(mul(ex, a * w / 2), mul(ey, b * d / 2)), [0, 0, z]);
	const lean = r.range(0.75, 1);
	const ring = [[-1, 1], [1, 1], [1, -1], [-1, -1]];
	for (let k = 0; k < 4; k++) {
		const [a0, b0] = ring[k], [a1, b1] = ring[(k + 1) % 4];
		m.face(v, [P(a0, b0, 0), P(a1, b1, 0), P(a1 * lean, b1 * lean, hgt * (a1 > 0 ? 0.9 : 1)), P(a0 * lean, b0 * lean, hgt * (a0 > 0 ? 0.9 : 1))], MAT.STONE2, {inside: [0, 0, hgt / 2]});
	}
	m.face(v, ring.map(([a, b]) => P(a * lean, b * lean, hgt * (a > 0 ? 0.9 : 1))), MAT.STONE, {inside: [0, 0, 0], hatch: false});
}

module.exports = {river, box, house, tower, wallRun, tree, fence, along, band, hull, castShadow, masonry, openings, axes, SHADOW,
	inPoly, distSeg, distLine, bridge, cart, barrel, tent, ruin, blob, pool, reeds, stone, hill};
