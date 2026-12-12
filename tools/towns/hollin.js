'use strict';
// Hollin, Rook's home town (Chapter 0, Part One): a walled market town on a river, drawn as a hand-coloured
// woodcut town view from above (the user, 2026-12-12, after a bird's-eye ink town plan: "more like this, but
// with watercolors. if scrolling is needed so be it"). One pixel a design unit, W x H, so the map screen
// scrolls it. The town's landmarks are placed by hand; its houses are packed along the streets by a seeded
// random, so it paints the same every time. It exports the picture and the layout the game uses: the places
// (what to tap, the street node at the door, the label), the streets Rook's token moves along, and where smoke
// and flags go.
const {MAT, Map3, frame, compose, rng, add, sub, mul, norm, scan} = require('./wc');
const Kt = require('./kit');
const {spline} = require('../portraits/lib');

const NAME = 'Hollin';
const W = 688;
const H = 1560;
const CENTRE = [350, 800];

// The town wall, round from the north gate; gates at N, E and S.
const WALL = [[350, 122], [468, 134], [572, 182], [636, 276], [660, 418], [664, 560], [656, 712], [644, 852],
	[630, 990], [604, 1124], [560, 1252], [478, 1356], [362, 1418], [244, 1400], [146, 1334], [76, 1216], [44, 1068],
	[34, 906], [38, 744], [52, 584], [80, 426], [128, 286], [206, 178], [282, 132]];
const GATES = {0: 'N', 5: 'E', 12: 'S'};

// The river, west to east, and its half width.
const RIVER = spline([[-20, 824], [40, 862], [130, 880], [230, 868], [330, 884], [430, 912], [530, 928], [620, 944], [710, 966]], false, 2);
const RIVER_W = 17;

// Streets (map pixels) and their half widths.
const S = {
	main_n: [[350, 100], [348, 180], [352, 262], [356, 400], [352, 556], [344, 640], [338, 720], [332, 820], [324, 856]],
	main_s: [[378, 930], [372, 980], [356, 1040], [338, 1120], [334, 1200], [346, 1300], [360, 1420], [362, 1500]],
	east: [[352, 556], [450, 552], [560, 558], [664, 560], [700, 562]],
	nw: [[352, 262], [290, 280], [230, 300], [170, 330]],
	ne: [[356, 400], [420, 388], [470, 372]],
	west: [[338, 712], [262, 712], [190, 716], [120, 728], [70, 748]],
	bank: [[70, 828], [150, 838], [230, 830], [300, 838], [332, 820]],
	lane_w: [[356, 1040], [290, 1044], [220, 1048], [160, 1030], [120, 990]],
	se: [[356, 1040], [420, 1052], [500, 1072], [570, 1100]],
	sw: [[334, 1200], [270, 1232], [210, 1270]],
	s_e: [[346, 1300], [430, 1296], [500, 1270]],
	nw2: [[230, 300], [200, 420], [150, 520], [120, 600]],
	mid_w: [[338, 640], [260, 600], [180, 560], [110, 560]],
	mid_e: [[344, 640], [430, 660], [520, 680], [600, 690]],
	e2: [[560, 558], [580, 460], [600, 380]],
	bank_s: [[420, 950], [500, 970], [580, 980]],
};
const SW_ = {main_n: 11, main_s: 11, east: 10, west: 8, lane_w: 8, se: 8};

// Where Rook's token goes: street nodes, and the places' doors among them.
const NODES = {
	ngate: [350, 140], n1: [352, 262], n2: [356, 400], yard: [452, 378], n3: [352, 556], tavern: [520, 556],
	egate: [640, 560], gate: [622, 560], sq_n: [344, 640], square: [330, 700], bridge_n: [326, 850], bridge_s: [376, 932],
	s1: [356, 1040], smithy: [262, 1046], bakery: [452, 1060], s2: [334, 1200], home: [228, 1260], chapel: [230, 300],
};
const EDGES = [['ngate', 'n1'], ['n1', 'n2'], ['n2', 'yard'], ['n2', 'n3'], ['n3', 'tavern'], ['tavern', 'gate'],
	['gate', 'egate'], ['n3', 'sq_n'], ['sq_n', 'square'], ['square', 'bridge_n'], ['bridge_n', 'bridge_s'],
	['bridge_s', 's1'], ['s1', 'smithy'], ['s1', 'bakery'], ['s1', 's2'], ['s2', 'home'], ['n1', 'chapel']];

// Places: the rect a tap takes, the door (a node), the label's centre and the name.
const PLACES = {
	yard: {name: 'Training yard', rect: [420, 196, 180, 176], door: 'yard', label: [508, 196]},
	tavern: {name: 'The Crooked Pike', rect: [470, 470, 110, 84], door: 'tavern', label: [522, 466]},
	gate: {name: 'East gate', rect: [590, 500, 98, 110], door: 'gate', label: [610, 618]},
	square: {name: 'Market', rect: [240, 620, 200, 110], door: 'square', label: [300, 760]},
	smithy: {name: 'Smithy', rect: [200, 980, 110, 64], door: 'smithy', label: [252, 976]},
	bakery: {name: 'Bakery', rect: [404, 990, 104, 66], door: 'bakery', label: [452, 984]},
	home: {name: 'Home', rect: [150, 1196, 110, 70], door: 'home', label: [196, 1192]},
};
const start = 'home';

// Places kept free of the packed houses: [x, y, w, h].
const PLOTS = [[420, 200, 180, 176], [140, 286, 150, 170], [236, 620, 204, 112], [480, 490, 104, 56], [214, 992, 94, 44],
	[420, 1006, 84, 50], [164, 1214, 92, 100], [90, 838, 80, 40], [296, 836, 110, 110], [610, 530, 54, 60]];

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

function paint() {
	const m = new Map3(W, H);
	const r = rng(1468);
	const smoke = [], flags = [];
	const occ = new Uint8Array(W * H); // 1: taken; 2: a street
	const inside = (x, y) => inPoly(x, y, WALL);
	const wallDist = (x, y) => { let d = 1e9; for (let i = 0; i < WALL.length; i++) d = Math.min(d, distSeg(x, y, WALL[i], WALL[(i + 1) % WALL.length])); return d; };

	// ---- the ground: fields and meadows outside, paper inside
	m.ground([[0, 0], [W, 0], [W, H], [0, H]], MAT.MEADOW);
	const fieldMats = [MAT.FIELD, MAT.FIELD2, MAT.MEADOW, MAT.FIELD3, MAT.FIELD, MAT.GRASS];
	for (let k = 0; k < 70; k++) {
		const cx = r.range(-40, W + 40), cy = r.range(-40, H + 40);
		if (inside(cx, cy) && wallDist(cx, cy) > 30) continue;
		const a = r.range(-0.5, 0.5), w = r.range(60, 140), h = r.range(30, 70);
		const ca = Math.cos(a), sa = Math.sin(a);
		const poly = [[-w, -h], [w, -h], [w, h], [-w, h]].map(([x, y]) => [cx + x * ca - y * sa, cy + (x * sa + y * ca) * 0.7]);
		const mat = r.pick(fieldMats);
		m.ground(poly, mat, {only: (i, x, y) => !inside(x, y)});
		if (mat !== MAT.MEADOW && mat !== MAT.GRASS) {
			// furrows
			for (let s = -h; s < h; s += 5) {
				const p0 = [cx + (-w) * ca - s * sa, cy + ((-w) * sa + s * ca) * 0.7], p1 = [cx + w * ca - s * sa, cy + (w * sa + s * ca) * 0.7];
				const n = Math.ceil(Math.hypot(p1[0] - p0[0], p1[1] - p0[1]));
				for (let q = 0; q <= n; q += 2) {
					const x = Math.round(p0[0] + (p1[0] - p0[0]) * q / n), y = Math.round(p0[1] + (p1[1] - p0[1]) * q / n);
					if (m.in(x, y) && !inside(x, y) && m.mat[y * W + x] === mat && (q % 9) < 6) m.gdot(x, y);
				}
			}
		}
	}
	// hedges between fields
	for (let k = 0; k < 40; k++) {
		const x = r.range(0, W), y = r.range(0, H);
		if (inside(x, y) || wallDist(x, y) < 26) continue;
		Kt.tree(m, x, y, r.range(4, 8), {leaf: r.pick([MAT.LEAF, MAT.LEAF2, MAT.LEAF3]), r});
	}
	// inside: bare paper with a little grit, and the wall's ditch-side grass
	m.ground(WALL, MAT.NONE);
	scan(W, H, WALL, (i, x, y) => { if (hash01(x, y) < 0.005) m.inkAt(i, m.gdep(y) + 0.2); });
	m.ground(WALL, MAT.GRASS, {only: (i, x, y) => wallDist(x, y) < 12});

	// ---- the river
	Kt.river(m, RIVER, RIVER_W, r);
	Kt.band(m, RIVER, RIVER_W + 6, i => { occ[i] = 1; });

	// ---- streets
	for (const [k, pts0] of Object.entries(S)) {
		const pts = spline(pts0, false, 2);
		const sw = SW_[k] || 6;
		const reg = m.newReg();
		Kt.band(m, pts, sw, (i, x, y) => {
			if (m.mat[i] === MAT.WATER) return;
			m.mat[i] = MAT.STREET; m.reg[i] = reg;
			if (!occ[i]) occ[i] = 2;
		});
		// cobbles here and there
		Kt.band(m, pts, sw - 1, (i, x, y) => { if (m.mat[i] === MAT.STREET && hash01(x * 3, y * 7) < 0.012) m.inkAt(i, m.gdep(y) + 0.2); });
	}
	// the market square and the yard's ground
	const square = [[236, 628], [438, 622], [444, 728], [242, 736]];
	m.ground(square, MAT.STREET);
	const yard = [[426, 230], [596, 222], [604, 364], [436, 372]];
	m.ground(yard, MAT.DIRT);
	m.ground([[146, 300], [286, 292], [290, 446], [150, 452]], MAT.GRASS); // the churchyard
	m.ground([[136, 1272], [252, 1268], [254, 1312], [140, 1316]], MAT.GRASS); // home's garden
	for (const p of PLOTS) scan(W, H, [[p[0], p[1]], [p[0] + p[2], p[1]], [p[0] + p[2], p[1] + p[3]], [p[0], p[1] + p[3]]], i => { occ[i] = 1; });
	scan(W, H, [[0, 0], [W, 0], [W, H], [0, H]], (i, x, y) => { if (!inside(x, y) || wallDist(x, y) < 16) occ[i] = occ[i] || 1; });

	// ---- the walls, towers and gates
	for (let i = 0; i < WALL.length; i++) {
		const a = WALL[i], b = WALL[(i + 1) % WALL.length];
		const gates = [];
		// a water gate where the river crosses
		for (let k = 1; k < RIVER.length; k++) {
			const t = segX(a, b, RIVER[k - 1], RIVER[k]);
			if (t !== null) gates.push([t, 22]);
		}
		Kt.wallRun(m, a, b, {h: 22, t: 8, inside: CENTRE, gates, r});
	}
	WALL.forEach((p, i) => {
		if (GATES[i]) return;
		if (segNearRiver(p)) return;
		Kt.tower(m, {X: p[0], Y: p[1], rad: 9.5, h: 30, cone: i % 3 === 1 ? 20 : 0, roof: 'slate', r, flags, flag: i === 3 ? 'RED' : null});
	});
	gatehouse(m, 350, 122, 0, flags, 'RED');
	gatehouse(m, 664, 560, Math.PI / 2, flags, 'BLUE');
	gatehouse(m, 362, 1418, Math.PI, flags, 'RED');

	// ---- landmarks
	bridge(m, [324, 848], [380, 934]);
	chapel(m, r, smoke);
	trainingYard(m, r, flags, smoke);
	market(m, r);
	// the Crooked Pike: a big inn with its gable to the street and a sign
	Kt.house(m, {X: 522, Y: 524, w: 64, d: 34, h: 18, rh: 16, roof: 'tile2', wall: MAT.OCHRE, timber: true, chimney: 0.8, smoke, r, wide: true});
	Kt.house(m, {X: 574, Y: 520, w: 22, d: 28, h: 12, rh: 12, ridge: 'd', roof: 'thatch', r, door: false});
	sign(m, 498, 545, MAT.RED);
	// the smithy: stone, an open forge with a glow and a big chimney
	Kt.house(m, {X: 250, Y: 1020, w: 50, d: 30, h: 13, rh: 13, roof: 'slate', wall: MAT.STONE, chimney: 0.2, smoke, r, wide: true});
	Kt.house(m, {X: 290, Y: 1025, w: 20, d: 18, h: 9, rh: 6, roof: 'thatch', r, door: false});
	anvil(m, 226, 1040);
	// the bakery, with its oven and a stack of wood
	Kt.house(m, {X: 452, Y: 1030, w: 46, d: 28, h: 13, rh: 13, roof: 'tile3', wall: MAT.WHITE, timber: true, chimney: 0.75, smoke, r});
	Kt.tower(m, {X: 492, Y: 1044, rad: 7, h: 6, cone: 6, roof: 'tile3', r, slits: []});
	// home: a small house with a garden
	Kt.house(m, {X: 196, Y: 1240, w: 40, d: 26, h: 11, rh: 13, roof: 'thatch', wall: MAT.PLASTER, timber: true, chimney: 0.25, smoke, r});
	Kt.fence(m, [[138, 1272], [138, 1314], [252, 1312], [252, 1270]]);
	for (let k = 0; k < 6; k++) for (let j = 0; j < 3; j++) m.gline(150 + k * 9, 1284 + j * 9, 156 + k * 9, 1284 + j * 9);
	Kt.tree(m, 240, 1300, 9, {leaf: MAT.LEAF3, r});
	// the mill on the river
	mill(m, 128, 862, r, smoke);

	// ---- houses packed along the streets, then in the blocks
	const houses = [];
	for (const [k, pts0] of Object.entries(S)) {
		const pts = spline(pts0, false, 2);
		for (const side of [-1, 1]) for (const p of Kt.along(pts, 3, r.range(0, 6))) tryStreetHouse(m, r, occ, p, side, houses, smoke);
	}
	for (let k = 0; k < 2500; k++) {
		const x = r.range(40, W - 40), y = r.range(120, H - 120);
		const i = Math.round(y) * W + Math.round(x);
		if (occ[i]) continue;
		tryBlockHouse(m, r, occ, x, y, houses, smoke);
	}
	// gardens and trees in what is left
	for (let k = 0; k < 900; k++) {
		const x = Math.round(r.range(40, W - 40)), y = Math.round(r.range(140, H - 140));
		if (!inside(x, y)) continue;
		let ok = true;
		for (let dy = -6; dy <= 6 && ok; dy += 3) for (let dx = -8; dx <= 8; dx += 4) if (occ[(y + dy) * W + x + dx]) { ok = false; break; }
		if (!ok) continue;
		Kt.tree(m, x, y, r.range(5, 9), {leaf: r.pick([MAT.LEAF, MAT.LEAF2, MAT.LEAF3]), r});
		for (let dy = -8; dy <= 3; dy++) for (let dx = -9; dx <= 9; dx++) occ[(y + dy) * W + x + dx] = 1;
	}
	// trees along the outside of the walls
	for (let k = 0; k < 220; k++) {
		const x = r.range(0, W), y = r.range(0, H);
		if (inside(x, y) || wallDist(x, y) < 22 || m.mat[Math.round(y) * W + Math.round(x)] === MAT.WATER || nearRoad(x, y)) continue;
		if (r() < 0.5) continue;
		Kt.tree(m, x, y, r.range(6, 11), {leaf: r.pick([MAT.LEAF, MAT.LEAF2, MAT.LEAF3]), r});
	}
	return {m, smoke, flags};
}

function hash01(x, y) { let h = (x * 374761393 + y * 668265263) | 0; h = (h ^ (h >>> 13)) * 1274126177 | 0; return ((h ^ (h >>> 16)) >>> 0) / 4294967296; }

function nearRoad(x, y) {
	for (const k of ['main_n', 'main_s', 'east']) {
		const p = S[k];
		for (let i = 1; i < p.length; i++) if (distSeg(x, y, p[i - 1], p[i]) < 16) return true;
	}
	return false;
}

// Where segment a-b crosses c-d, as a share of a-b, or null.
function segX(a, b, c, d) {
	const den = (b[0] - a[0]) * (d[1] - c[1]) - (b[1] - a[1]) * (d[0] - c[0]);
	if (Math.abs(den) < 1e-9) return null;
	const t = ((c[0] - a[0]) * (d[1] - c[1]) - (c[1] - a[1]) * (d[0] - c[0])) / den;
	const u = ((c[0] - a[0]) * (b[1] - a[1]) - (c[1] - a[1]) * (b[0] - a[0])) / den;
	return t >= 0 && t <= 1 && u >= 0 && u <= 1 ? t : null;
}
function segNearRiver(p) { return RIVER.some(q => Math.hypot(q[0] - p[0], q[1] - p[1]) < RIVER_W + 10); }

// The footprint of a house (map pixels) with its centre at map point (X, Y).
function footprint(m, X, Y, w, d, rot, grow = 0) {
	const v = m.view(X, Y);
	const [ex, ey] = Kt.axes(rot);
	return [[-1, -1], [1, -1], [1, 1], [-1, 1]].map(([a, b]) => {
		const p = v.proj(add(mul(ex, a * (w / 2 + grow)), mul(ey, b * (d / 2 + grow))));
		return [p[0], p[1]];
	});
}
// What a house covers on the map: its footprint and the walls and roof above it.
function silhouette(fp, hs) {
	const up = (hs.h + hs.rh * 0.6) * 0.766;
	return Kt.hull(fp.concat(fp.map(p => [p[0], p[1] - up])));
}
function fits(occ, poly, allowStreet = false) {
	let ok = true, street = false;
	scan(W, H, poly, i => { if (occ[i] === 1) ok = false; else if (occ[i] === 2) street = true; });
	if (poly.some(p => p[0] < 0 || p[1] < 0 || p[0] >= W || p[1] >= H)) ok = false;
	return ok && (allowStreet || !street);
}
function take(occ, poly) { scan(W, H, poly, i => { occ[i] = 1; }); }

function randomHouse(r, big = 1) {
	const roof = r() < 0.12 ? 'thatch' : r() < 0.1 ? 'slate' : r.pick(['tile', 'tile', 'tile2', 'tile3']);
	const wall = r() < 0.15 ? MAT.STONE : r() < 0.3 ? MAT.OCHRE : r() < 0.25 ? MAT.WHITE : MAT.PLASTER;
	const h = r() < 0.4 * big ? r.range(14, 18) : r.range(9, 12);
	return {w: r.range(18, 32) * big, d: r.range(15, 22), h, rh: r.range(9, 14), roof, wall, ridge: r() < 0.3 ? 'd' : 'w', timber: wall !== MAT.STONE && r() < 0.35};
}

// A house fronting the street at p ([x, y, dx, dy]) on side side (-1 left, 1 right of the way).
function tryStreetHouse(m, r, occ, p, side, houses, smoke) {
	const [x, y, dx, dy] = p;
	const nx = -dy * side, ny = dx * side; // toward the house, map
	const hs = randomHouse(r);
	const v = m.view(x, y);
	const t = v.dir(dx, dy); // the street, true
	let rot = Math.atan2(t[1], t[0]);
	const nt = v.dir(nx, ny);
	if (-Math.sin(rot) * nt[0] + Math.cos(rot) * nt[1] > 0) rot += Math.PI; // its front to the street
	for (let off = 4; off < 40; off += 1) {
		const X = x + nx * off, Y = y + ny * off;
		const fp = footprint(m, X, Y, hs.w, hs.d, rot);
		let street = false, blocked = false;
		scan(W, H, fp, i => { if (occ[i] === 1) blocked = true; });
		scan(W, H, silhouette(fp, hs), i => { if (occ[i] === 2) street = true; });
		if (fp.some(q => q[0] < 0 || q[1] < 0 || q[0] >= W || q[1] >= H)) blocked = true;
		if (blocked) return;
		if (street) continue;
		if (!fits(occ, footprint(m, X, Y, hs.w, hs.d, rot, r.range(0.3, 1.6)), true)) return;
		take(occ, footprint(m, X, Y, hs.w, hs.d, rot, 0.8));
		Kt.house(m, {X, Y, rot, ...hs, chimney: r() < 0.6 ? r.range(0.15, 0.85) : null, smoke: r() < 0.25 ? smoke : null, r});
		houses.push([X, Y]);
		return;
	}
}

// A house in a block, turned like the nearest street.
function tryBlockHouse(m, r, occ, x, y, houses, smoke) {
	const hs = randomHouse(r, 0.85);
	let best = null, bd = 1e9;
	for (const pts of Object.values(S)) for (let i = 1; i < pts.length; i++) {
		const d = distSeg(x, y, pts[i - 1], pts[i]);
		if (d < bd) { bd = d; best = [pts[i][0] - pts[i - 1][0], pts[i][1] - pts[i - 1][1]]; }
	}
	const v = m.view(x, y);
	const t = v.dir(best[0], best[1]);
	const rot = Math.atan2(t[1], t[0]) + (r() < 0.5 ? 0 : Math.PI) + r.range(-0.08, 0.08);
	const fp = footprint(m, x, y, hs.w, hs.d, rot, 1.2);
	if (!fits(occ, fp, true)) return;
	let street = false;
	scan(W, H, silhouette(fp, hs), i => { if (occ[i] === 2) street = true; });
	if (street) return;
	take(occ, fp);
	Kt.house(m, {X: x, Y: y, rot, ...hs, door: r() < 0.5, chimney: r() < 0.5 ? r.range(0.15, 0.85) : null, smoke: r() < 0.15 ? smoke : null, r});
	houses.push([x, y]);
}

// ---------------------------------------------------------------- landmarks

function gatehouse(m, X, Y, rot, flags, flag) {
	const parts = Kt.house(m, {X, Y, w: 30, d: 24, h: 34, rh: 14, rot, roof: 'slate', wall: MAT.STONE, hip: true, door: false, r: rng(X + Y)});
	for (const f of parts.faces) {
		if (f.roof || f.L < 25) continue;
		const u = f.L / 2;
		const arch = [];
		for (let k = 0; k <= 10; k++) { const an = Math.PI * k / 10; arch.push(f.f(u + Math.cos(an) * 6, 11 + Math.sin(an) * 6)); }
		m.face(parts.v, [f.f(u + 6, 0), ...arch, f.f(u - 6, 0)], MAT.DARK, {tone: 2, bias: 0.3, hatch: false, both: true});
		for (let k = -1; k <= 1; k++) m.face(parts.v, [f.f(u + k * 8 - 1, 22), f.f(u + k * 8 + 1, 22), f.f(u + k * 8 + 1, 26), f.f(u + k * 8 - 1, 26)], MAT.DARK, {tone: 0, bias: 0.3, hatch: false, both: true});
	}
	const p = parts.v.proj([0, 0, 34 + 14]);
	m.line2([p[0], p[1], p[2] + 3], [p[0], p[1] - 10, p[2] + 3]);
	flags.push([Math.round(p[0]), Math.round(p[1]) - 10, flag]);
}

function bridge(m, a, b) {
	const X = (a[0] + b[0]) / 2, Y = (a[1] + b[1]) / 2;
	const v = m.view(X, Y, -0.55);
	const A = [...v.dir(a[0] - X, a[1] - Y), 0], B = [...v.dir(b[0] - X, b[1] - Y), 0];
	const U = norm(sub(B, A)), L = Math.hypot(...sub(B, A)) + 8;
	const rot = Math.atan2(U[1], U[0]);
	const N = [-U[1], U[0], 0];
	const end = s => add(mul(U, s * L / 2), [0, 0, 0]);
	Kt.castShadow(m, v, [[...add(end(-1), mul(N, 10)).slice(0, 2), 12], [...add(end(1), mul(N, 10)).slice(0, 2), 12], [...add(end(-1), mul(N, -10)).slice(0, 2), 12], [...add(end(1), mul(N, -10)).slice(0, 2), 12]]);
	// piers with cutwaters, upstream (west) and down
	for (const t of [-1 / 6, 1 / 6]) for (const sgn of [1, -1]) {
		const c = add(mul(U, t * L), mul(N, sgn * 10.5));
		Kt.box(m, v, c, rot, 7, 5, 0, 8, MAT.STONE, MAT.STONE2);
	}
	Kt.box(m, v, [0, 0, 0], rot, L, 18, 0, 10, MAT.STONE, MAT.STREET);
	for (const sgn of [1, -1]) {
		const side = mul(N, sgn * 9);
		const f = frame(add(mul(U, -L / 2), side), U, [0, 0, 1]);
		for (let k = 0; k < 3; k++) {
			const u = L * (k + 0.5) / 3, aw = L / 3 * 0.6;
			const arch = [];
			for (let q = 0; q <= 10; q++) { const an = Math.PI * q / 10; arch.push(f(u + Math.cos(an) * aw / 2, 1 + Math.sin(an) * 6)); }
			m.face(v, [f(u + aw / 2, 0), ...arch, f(u - aw / 2, 0)], MAT.DARK, {tone: 2, bias: 0.3, hatch: false, both: true});
		}
		Kt.box(m, v, add(side, mul(N, -sgn * 1)), rot, L, 2, 10, 13, MAT.STONE);
	}
}

function chapel(m, r, smoke) {
	// the nave, east-west, and its tower at the west end with a spire
	Kt.house(m, {X: 226, Y: 372, w: 70, d: 30, h: 22, rh: 18, roof: 'slate', wall: MAT.STONE, r, door: true, doorAt: 30});
	Kt.house(m, {X: 186, Y: 378, w: 22, d: 22, h: 44, rh: 34, roof: 'slate', wall: MAT.STONE, hip: true, r, door: true});
	Kt.tower(m, {X: 264, Y: 376, rad: 12, h: 18, cone: 12, roof: 'slate', r, slits: [8]});
	// graves and trees in the churchyard
	for (let k = 0; k < 16; k++) {
		const x = 160 + (k % 8) * 14 + r.range(-2, 2), y = 410 + Math.floor(k / 8) * 16 + r.range(-2, 2);
		const d = m.gdep(y) + 2;
		m.line2([x, y, d], [x, y - 6, d]); m.line2([x - 2, y - 4, d], [x + 2, y - 4, d]);
	}
	Kt.tree(m, 160, 330, 11, {leaf: MAT.LEAF2, r}); Kt.tree(m, 282, 340, 9, {leaf: MAT.LEAF, r});
	Kt.tree(m, 280, 444, 10, {leaf: MAT.LEAF3, r});
	Kt.fence(m, [[146, 300], [146, 452], [290, 446]], {h: 3, step: 5});
}

function trainingYard(m, r, flags, smoke) {
	// the barracks along the north side, a store by the east
	Kt.house(m, {X: 500, Y: 240, w: 80, d: 26, h: 14, rh: 12, roof: 'tile2', wall: MAT.STONE, timber: false, chimney: 0.2, smoke, r});
	Kt.house(m, {X: 584, Y: 300, w: 24, d: 34, h: 11, rh: 10, ridge: 'd', rot: Math.PI / 2, roof: 'thatch', wall: MAT.PLASTER, timber: true, r});
	Kt.fence(m, [[436, 262], [436, 372], [470, 372]]);
	Kt.fence(m, [[486, 374], [604, 364], [600, 330]]);
	// pells: posts to strike, in a row
	for (let k = 0; k < 4; k++) {
		const x = 452 + k * 16, y = 300;
		const d = m.gdep(y) + 3;
		Kt.box(m, m.view(x, y), [0, 0, 0], 0, 2.4, 2.4, 0, 13, MAT.WOOD, MAT.WOOD);
		m.line2([x - 5, y - 8, d], [x + 5, y - 8, d]);
	}
	// archery butts: straw targets facing us
	for (let k = 0; k < 3; k++) target(m, 540 + k * 20, 338);
	// a rack of spears and a pile of shields
	for (let k = 0; k < 6; k++) { const x = 460 + k * 3, y = 350; m.line2([x, y, m.gdep(y) + 2], [x + 1, y - 16, m.gdep(y) + 14]); }
	m.line2([456, 342, m.gdep(350) + 6], [480, 342, m.gdep(350) + 6]);
	for (let k = 0; k < 3; k++) shield(m, 492 + k * 8, 350, k === 1 ? MAT.BLUE : MAT.RED);
	// the yard's banner
	const v = m.view(520, 320);
	const p = v.proj([0, 0, 0]);
	m.line2([p[0], p[1], p[2] + 2], [p[0], p[1] - 34, p[2] + 2]);
	flags.push([Math.round(p[0]), Math.round(p[1]) - 34, 'RED']);
}

function market(m, r) {
	// the town hall on the square's north side, with an arcade
	const hall = Kt.house(m, {X: 300, Y: 640, w: 74, d: 34, h: 24, rh: 18, roof: 'tile2', wall: MAT.STONE, hip: true, door: false, r});
	for (const f of hall.faces) {
		if (!f.front) continue;
		for (let k = 0; k < 6; k++) {
			const u = 7 + k * 12, arch = [];
			for (let q = 0; q <= 8; q++) { const an = Math.PI * q / 8; arch.push(f.f(u + Math.cos(an) * 3.5, 6 + Math.sin(an) * 3.5)); }
			m.face(hall.v, [f.f(u + 3.5, 0), ...arch, f.f(u - 3.5, 0)], MAT.DARK, {tone: 2, bias: 0.3, hatch: false, both: true});
		}
	}
	// the well
	Kt.tower(m, {X: 370, Y: 690, rad: 5, h: 5, r, slits: []});
	const v = m.view(370, 690);
	for (const s of [-1, 1]) m.line3(v, [s * 5, 0, 5], [s * 5, 0, 13]);
	Kt.house(m, {X: 370, Y: 690, w: 14, d: 10, h: 12, rh: 4, roof: 'tile', door: false, ov: 0, r});
	// stalls with awnings
	const cols = [MAT.RED, MAT.BLUE, MAT.GOLD, MAT.RED, MAT.LEAF3];
	[[262, 700], [284, 712], [404, 706], [420, 668], [258, 668]].forEach(([x, y], k) => stall(m, x, y, cols[k], r));
	cart(m, 330, 724);
	for (let k = 0; k < 4; k++) barrel(m, 400 + k * 5, 728);
}

function mill(m, X, Y, r, smoke) {
	const parts = Kt.house(m, {X, Y, w: 40, d: 26, h: 16, rh: 14, roof: 'thatch', wall: MAT.STONE, chimney: 0.7, smoke, r, door: false});
	// the wheel in the water on its front side
	const v = parts.v;
	const c = [8, 16, 6];
	const pts = [];
	for (let k = 0; k < 20; k++) { const a = k / 20 * Math.PI * 2; pts.push([c[0] + Math.cos(a) * 9, c[1], c[2] + Math.sin(a) * 9]); }
	m.face(v, pts, MAT.WOOD, {tone: 1, both: true, bias: 1, hatch: false});
	for (let k = 0; k < 6; k++) { const a = k / 6 * Math.PI; m.line3(v, add(c, [Math.cos(a) * 9, 0, Math.sin(a) * 9]), add(c, [-Math.cos(a) * 9, 0, -Math.sin(a) * 9]), 1.4); }
}

function stall(m, X, Y, col, r) {
	const v = m.view(X, Y);
	Kt.box(m, v, [0, 0, 0], 0, 14, 7, 0, 4, MAT.WOOD, MAT.WOOD);
	for (const s of [-1, 1]) m.line3(v, [s * 7, 3.5, 4], [s * 7, 3.5, 9]);
	const n = 5;
	for (let k = 0; k < n; k++) {
		const x0 = -7.5 + 15 * k / n, x1 = -7.5 + 15 * (k + 1) / n;
		m.face(v, [[x0, 5, 8.5], [x1, 5, 8.5], [x1, -4, 11], [x0, -4, 11]], k % 2 ? MAT.WHITE : col, {tone: 0, hatch: false, both: true, edges: [true, false, true, false]});
	}
	m.line3(v, [-7.5, 5, 8.5], [-7.5, -4, 11]); m.line3(v, [7.5, 5, 8.5], [7.5, -4, 11]);
}
function cart(m, X, Y) {
	const v = m.view(X, Y);
	Kt.box(m, v, [0, 0, 0], 0.2, 14, 8, 3, 7, MAT.WOOD, MAT.HAY);
	for (const s of [-1, 1]) {
		const c = [s * 3, 4.5, 3];
		const pts = [];
		for (let k = 0; k < 12; k++) { const a = k / 12 * Math.PI * 2; pts.push([c[0] + Math.cos(a) * 3, c[1], c[2] + Math.sin(a) * 3]); }
		m.face(v, pts, MAT.WOOD, {tone: 1, both: true, bias: 0.6, hatch: false});
	}
	m.line3(v, [7, 0, 4], [15, 0, 3]);
}
function barrel(m, X, Y) { Kt.tower(m, {X, Y, rad: 2.2, h: 4.5, n: 8, r: rng(X * 3 + Y), slits: [], mat: MAT.WOOD}); }
function target(m, X, Y) {
	const v = m.view(X, Y);
	for (const [rr, col] of [[5, MAT.HAY], [3.4, MAT.WHITE], [1.6, MAT.RED]]) {
		const pts = [];
		for (let k = 0; k < 16; k++) { const a = k / 16 * Math.PI * 2; pts.push([Math.cos(a) * rr, 0, 7 + Math.sin(a) * rr]); }
		m.face(v, pts, col, {tone: 0, both: true, bias: 2 - rr * 0.2, hatch: false});
	}
	m.line3(v, [-3, 1, 0], [-2, 0, 4]); m.line3(v, [3, 1, 0], [2, 0, 4]);
}
function shield(m, X, Y, col) {
	const v = m.view(X, Y);
	m.face(v, [[-2.5, 0, 7], [2.5, 0, 7], [2.5, 0, 3], [0, 0, 0.5], [-2.5, 0, 3]], col, {tone: 0, both: true, hatch: false});
}
function sign(m, X, Y, col) {
	const v = m.view(X, Y);
	m.line3(v, [0, 0, 14], [0, 8, 14]);
	m.face(v, [[-0.2, 3, 13.5], [-0.2, 8, 13.5], [-0.2, 8, 8], [-0.2, 3, 8]], col, {tone: 0, both: true, hatch: false});
}
function anvil(m, X, Y) {
	const v = m.view(X, Y);
	Kt.box(m, v, [0, 0, 0], 0, 3, 3, 0, 4, MAT.WOOD, MAT.WOOD);
	Kt.box(m, v, [0, 0, 0], 0, 7, 3, 4, 6, MAT.SLATE, MAT.SLATE);
}

function render() {
	const {m, smoke, flags} = paint();
	return {rgb: compose(m, 7), smoke, flags};
}

module.exports = {NAME, W, H, NODES, EDGES, PLACES, start, render};
