'use strict';
// The Ostry Marches, the war road of Chapter 0, Part Two (2026-12-12): the country north of the river Ostry
// that the Marsh Warband has overrun, drawn like Hollin (a hand-coloured woodcut view from above, one pixel a
// design unit, so it scrolls). The road runs north from the Grey Company's camp at Ostry Ford: over the ford,
// along the old causeway through the fens, through burned Fenwick, past the Greywatch tower, over Saltbridge,
// past the Hagstone where the Free Company camps, to Mudhold, Gorran Mudjaw's stockade on an island in a mere.
// The places are the battles' sites; Rook's token walks the road between them.
const {MAT, Map3, compose, rng, scan} = require('./wc');
const Kt = require('./kit');
const {spline} = require('../portraits/lib');
const {inPoly, distLine} = Kt;

const NAME = 'The Ostry Marches';
const W = 688;
const H = 1800;

// The road, south to north (map pixels): its vertices are the token's nodes.
const ROAD = [[330, 1792], [330, 1704], [331, 1640], [334, 1580], [340, 1520], [350, 1470], [356, 1410], [358, 1360],
	[360, 1300], [356, 1250], [334, 1192], [308, 1134], [298, 1074], [312, 1012], [360, 956], [420, 906], [456, 852],
	[460, 792], [432, 742], [404, 704], [378, 652], [366, 600], [380, 546], [420, 496], [450, 444], [460, 392],
	[440, 322], [398, 274], [352, 246], [344, 196]];
const ROAD_W = 6;
// The road's vertices that are places' doors; the others are r<i>.
const DOORS = {1: 'camp', 7: 'causeway', 11: 'fenwick', 19: 'saltbridge', 25: 'hagstone', 29: 'mudhold'};
// The path to the Greywatch, off the road.
const SPUR = [[456, 852], [492, 862], [524, 872]];

const RIVER = spline([[-20, 1606], [100, 1626], [220, 1614], [330, 1632], [450, 1624], [560, 1644], [710, 1634]], false, 2);
const RIVER_W = 21;
const BECK = spline([[-20, 690], [120, 712], [260, 698], [404, 706], [540, 690], [710, 702]], false, 2);
const BECK_W = 8;
const FEN = [[0, 1236], [180, 1250], [300, 1226], [420, 1240], [560, 1226], [688, 1240], [688, 1530], [520, 1520], [380, 1540], [220, 1526], [0, 1540]];
const NORTH_FEN = [[0, 0], [688, 0], [688, 300], [560, 290], [420, 312], [260, 300], [120, 318], [0, 300]];
const MERE = [338, 118, 210, 108]; // centre, radii
const ISLE = [338, 112, 112, 62];

const NODES = {};
ROAD.forEach((p, i) => { NODES[DOORS[i] || 'r' + i] = p; });
NODES.spur = SPUR[1];
NODES.greywatch = SPUR[2];
const EDGES = [];
for (let i = 1; i < ROAD.length; i++) EDGES.push([DOORS[i - 1] || 'r' + (i - 1), DOORS[i] || 'r' + i]);
EDGES.push(['r16', 'spur'], ['spur', 'greywatch']);

const PLACES = {
	camp: {name: 'Camp at Ostry Ford', rect: [200, 1660, 290, 130], door: 'camp', label: [330, 1666]},
	causeway: {name: 'The old causeway', rect: [300, 1300, 140, 120], door: 'causeway', label: [440, 1306]},
	fenwick: {name: 'Fenwick', rect: [210, 1060, 190, 130], door: 'fenwick', label: [236, 1060]},
	greywatch: {name: 'The Greywatch', rect: [490, 780, 110, 110], door: 'greywatch', label: [560, 780]},
	saltbridge: {name: 'Saltbridge', rect: [330, 650, 150, 100], door: 'saltbridge', label: [470, 720]},
	hagstone: {name: 'The Hagstone', rect: [380, 330, 200, 110], door: 'hagstone', label: [540, 332]},
	mudhold: {name: 'Mudhold', rect: [220, 40, 240, 160], door: 'mudhold', label: [338, 30]},
};
const start = 'camp';

// Kept free of woods and fields: [x, y, w, h].
const PLOTS = [[170, 1650, 350, 150], [280, 1300, 160, 140], [190, 1040, 230, 170], [480, 780, 130, 120],
	[320, 640, 170, 120], [370, 320, 230, 130]];
const inPlot = (x, y, grow = 0) => PLOTS.some(p => x > p[0] - grow && y > p[1] - grow && x < p[0] + p[2] + grow && y < p[1] + p[3] + grow);
const inEllipse = (x, y, e, k = 1) => ((x - e[0]) / (e[2] * k)) ** 2 + ((y - e[1]) / (e[3] * k)) ** 2 < 1;

function paint() {
	const m = new Map3(W, H);
	const r = rng(2207);
	const smoke = [], flags = [];
	const roadD = (x, y) => Math.min(distLine(x, y, ROAD), distLine(x, y, SPUR));
	const fen = (x, y) => inPoly(x, y, FEN) || inPoly(x, y, NORTH_FEN);

	// ---- the ground: meadow, fields in the farmland, the fens
	m.ground([[0, 0], [W, 0], [W, H], [0, H]], MAT.MEADOW);
	const fieldMats = [MAT.FIELD, MAT.FIELD2, MAT.MEADOW, MAT.FIELD3, MAT.FIELD, MAT.GRASS];
	for (let k = 0; k < 46; k++) {
		const cx = r.range(-30, W + 30), cy = r.range(520, 1240);
		if (k < 14 && (cy < 960 || cy > 1240)) continue;
		const a = r.range(-0.5, 0.5), w = r.range(50, 110), h = r.range(24, 52);
		const ca = Math.cos(a), sa = Math.sin(a);
		const poly = [[-w, -h], [w, -h], [w, h], [-w, h]].map(([x, y]) => [cx + x * ca - y * sa, cy + (x * sa + y * ca) * 0.7]);
		const mat = r.pick(fieldMats);
		const ok = (i, x, y) => !fen(x, y) && roadD(x, y) > 10;
		m.ground(poly, mat, {only: ok});
		if (mat !== MAT.MEADOW && mat !== MAT.GRASS) {
			for (let s = -h; s < h; s += 5) {
				const p0 = [cx + (-w) * ca - s * sa, cy + ((-w) * sa + s * ca) * 0.7], p1 = [cx + w * ca - s * sa, cy + (w * sa + s * ca) * 0.7];
				const n = Math.ceil(Math.hypot(p1[0] - p0[0], p1[1] - p0[1]));
				for (let q = 0; q <= n; q += 2) {
					const x = Math.round(p0[0] + (p1[0] - p0[0]) * q / n), y = Math.round(p0[1] + (p1[1] - p0[1]) * q / n);
					if (m.in(x, y) && m.mat[y * W + x] === mat && (q % 9) < 6) m.gdot(x, y);
				}
			}
		}
	}
	m.ground(FEN, MAT.MARSH);
	m.ground(NORTH_FEN, MAT.MARSH);

	// ---- water: the Ostry and its ford, the Salt Beck, the fens' pools, the mere
	Kt.river(m, RIVER, RIVER_W, r);
	Kt.band(m, ROAD.slice(1, 4), 9, (i, x, y) => { if (m.mat[i] === MAT.WATER) m.mat[i] = MAT.SHALLOW; });
	for (let k = 0; k < 26; k++) { // stepping stones over the ford
		const y = 1608 + k * 1.6, x = 331 + (k % 3 - 1) * 4;
		if (k % 2 === 0) m.gdot(x, y), m.gdot(x + 1, y);
	}
	Kt.river(m, BECK, BECK_W, r);
	for (let k = 0; k < 60; k++) {
		const x = r.range(10, W - 10), y = r.range(1250, 1515);
		if (!inPoly(x, y, FEN) || roadD(x, y) < 22) continue;
		Kt.pool(m, Kt.blob(r, x, y, r.range(10, 30), r.range(5, 13)), r, {only: (i, px, py) => roadD(px, py) > 14 && m.mat[i] === MAT.MARSH});
	}
	const mere = Kt.blob(r, MERE[0], MERE[1], MERE[2], MERE[3], 4);
	const isle = Kt.blob(r, ISLE[0], ISLE[1], ISLE[2], ISLE[3], 3);
	Kt.pool(m, mere, r, {only: (i, x, y) => !inPoly(x, y, isle)});
	m.ground(isle, MAT.DIRT);
	for (let k = 0; k < 30; k++) {
		const x = r.range(10, W - 10), y = r.range(10, 290);
		if (!inPoly(x, y, NORTH_FEN) || inPoly(x, y, mere) || roadD(x, y) < 20) continue;
		Kt.pool(m, Kt.blob(r, x, y, r.range(8, 22), r.range(4, 10)), r, {only: (i, px, py) => m.mat[i] === MAT.MARSH});
	}

	// tussocks (short strokes) over the marsh, around its waters
	scan(W, H, [[0, 0], [W, 0], [W, H], [0, H]], (i, x, y) => {
		if (m.mat[i] === MAT.MARSH && hash01(x, y) < 0.012) m.gline(x, y, x + 2, y);
	});

	// ---- the road: a dirt track with ruts, a stone causeway through the fens
	const roadPts = spline(ROAD, false, 2);
	const road = m.newReg();
	Kt.band(m, roadPts, ROAD_W, (i, x, y) => {
		if (m.mat[i] === MAT.WATER || m.mat[i] === MAT.SHALLOW) return;
		m.mat[i] = MAT.DIRT; m.reg[i] = road;
	});
	Kt.band(m, spline(SPUR, false, 2), 4, (i, x, y) => { if (m.mat[i] !== MAT.WATER) { m.mat[i] = MAT.DIRT; m.reg[i] = road; } });
	for (const p of Kt.along(roadPts, 3)) for (const s of [-2.5, 2.5]) if (hash01(Math.round(p[0] * 7), Math.round(p[1] * 3)) < 0.6) m.gdot(p[0] - p[3] * s, p[1] + p[2] * s);
	const cw = roadPts.filter(p => p[1] > 1222 && p[1] < 1532);
	const causeway = m.newReg();
	Kt.band(m, cw, ROAD_W + 1, (i, x, y) => { m.mat[i] = MAT.STREET; m.reg[i] = causeway; });
	for (const p of Kt.along(cw, 4)) for (const s of [-1, 1]) { // kerbstones
		const x = p[0] - p[3] * s * (ROAD_W + 1.5), y = p[1] + p[2] * s * (ROAD_W + 1.5);
		Kt.box(m, m.view(x, y), [0, 0, 0], Math.atan2(p[3], p[2]), 3.4, 2, 0, 1.6, MAT.STONE, MAT.STONE2);
	}
	// the plank bridge out to the isle
	const planks = [[352, 246], [348, 214], [344, 180]];
	{
		const v = m.view(348, 213);
		const P = (x, y, z) => [...v.dir(x - 348, y - 213), z];
		m.face(v, [P(346, 250, 2), P(358, 250, 2), P(350, 178, 2), P(338, 178, 2)], MAT.WOOD, {tone: 0, hatch: false, inside: [0, 0, -10]});
		for (let y = 248; y > 180; y -= 2.4) { const t = (250 - y) / 72; m.line3(v, P(346 - 8 * t, y, 2), P(358 - 8 * t, y, 2), 0.2); }
	}
	for (const p of Kt.along(planks, 11)) for (const s of [-1, 1]) {
		const x = p[0] + s * 6, y = p[1];
		m.line2([x, y + 2, m.gdep(y) + 1], [x, y - 4, m.gdep(y) + 5]);
	}

	// ---- the places
	camp(m, r, smoke, flags);
	fenwick(m, r, smoke);
	greywatch(m, r, flags);
	saltbridge(m, r, smoke);
	hagstone(m, r, smoke, flags);
	mudhold(m, r, smoke, flags, isle);

	// ---- reeds in the fens and along the waters
	for (let k = 0; k < 2600; k++) {
		const x = r.range(4, W - 4), y = r.range(4, H - 4);
		const i = Math.round(y) * W + Math.round(x);
		const wet = m.mat[i] === MAT.MARSH;
		const shore = m.mat[i] !== MAT.WATER && (m.mat[i + 3] === MAT.WATER || m.mat[i - 3] === MAT.WATER || m.mat[i + 3 * W] === MAT.WATER);
		if (!(wet || shore) || roadD(x, y) < 10 || inPlot(x, y) || m.dep[i] > m.gdep(Math.round(y)) + 0.01) continue;
		if (wet && !shore && r() < 0.55) continue;
		Kt.reeds(m, x, y, r, r.int(3, 6));
	}
	// ---- hills at the edges, farmsteads, hedgerows
	for (const [x, y, a, b] of [[40, 640, 70, 34], [640, 860, 60, 30], [30, 1000, 60, 26], [660, 480, 70, 36], [36, 420, 60, 30],
		[650, 1210, 50, 22], [80, 1610, 50, 0], [660, 330, 50, 26]]) if (b > 0) Kt.hill(m, x, y, a, b, r, r() < 0.5 ? MAT.GRASS : MAT.MEADOW);
	farm(m, r, 500, 1010, smoke, false);
	farm(m, r, 170, 600, smoke, false);
	farm(m, r, 612, 742, smoke, false);
	farm(m, r, 468, 1192, smoke, true);
	farm(m, r, 214, 772, smoke, true);
	for (let k = 0; k < 34; k++) {
		const x0 = r.range(20, W - 20), y0 = r.range(540, 1220), a = r.range(-0.4, 0.4) + (r() < 0.4 ? Math.PI / 2 : 0), len = r.range(50, 120);
		for (let s = 0; s < len; s += 5) {
			const x = x0 + Math.cos(a) * s, y = y0 + Math.sin(a) * s * 0.7;
			if (r() < 0.15) continue;
			treeAt(m, r, x, y, roadD, r.range(3, 4.5));
		}
	}
	// ---- woods and copses
	const woods = [[110, 880, 110, 170], [590, 1080, 90, 120], [110, 470, 100, 160], [600, 560, 80, 110], [570, 980, 60, 50],
		[160, 1420, 60, 40], [560, 1400, 50, 40], [80, 1720, 70, 60], [610, 1720, 70, 60], [600, 200, 70, 70]];
	for (const [cx, cy, rx, ry] of woods) {
		for (let k = 0; k < rx * ry / 45; k++) {
			const a = r() * Math.PI * 2, rr = Math.sqrt(r());
			const x = cx + Math.cos(a) * rx * rr, y = cy + Math.sin(a) * ry * rr;
			treeAt(m, r, x, y, roadD, r.range(6, 12));
		}
	}
	for (let k = 0; k < 420; k++) treeAt(m, r, r.range(0, W), r.range(330, 1240), roadD, r.range(5, 10), 0.75);
	for (let k = 0; k < 120; k++) treeAt(m, r, r.range(0, W), r.range(1540, H), roadD, r.range(6, 11), 0.5);
	return {m, smoke, flags};
}

// A tree where there is room: not on the road, water, a place or anything standing.
function treeAt(m, r, x, y, roadD, rad, skip = 0) {
	if (r() < skip) return;
	x = Math.round(x); y = Math.round(y);
	if (x < 6 || y < 20 || x >= W - 6 || y >= H - 2 || roadD(x, y) < 14 || inPlot(x, y, 6)) return;
	for (let dy = -4; dy <= 2; dy += 2) for (let dx = -6; dx <= 6; dx += 3) {
		const i = (y + dy) * W + x + dx;
		const mt = m.mat[i];
		if (mt === MAT.WATER || mt === MAT.SHALLOW || mt === MAT.MARSH || mt === MAT.STREET || m.dep[i] > m.gdep(y + dy) + 0.01) return;
	}
	Kt.tree(m, x, y, rad, {leaf: r.pick([MAT.LEAF, MAT.LEAF2, MAT.LEAF3]), r});
}

function hash01(x, y) { let h = (x * 374761393 + y * 668265263) | 0; h = (h ^ (h >>> 13)) * 1274126177 | 0; return ((h ^ (h >>> 16)) >>> 0) / 4294967296; }

// ---------------------------------------------------------------- the places

// The Grey Company's camp south of the ford: rows of tents either side of the road, the captain's pavilion,
// the horse lines, wagons and cook fires.
function camp(m, r, smoke, flags) {
	m.ground(Kt.blob(r, 336, 1728, 170, 60, 4), MAT.DIRT, {only: (i) => m.mat[i] === MAT.MEADOW || m.mat[i] === MAT.GRASS});
	for (const row of [[1690, -1], [1728, 1], [1768, -1]]) {
		for (let k = 0; k < 5; k++) {
			for (const side of [-1, 1]) {
				const x = 330 + side * (36 + k * 28 + (row[1] > 0 ? 10 : 0)), y = row[0] + r.range(-2, 2);
				if (x < 196 || x > 470) continue;
				if (side > 0 && x > 380 && y > 1700 && y < 1750) continue; // the pavilion
				Kt.tent(m, x, y, {w: r.range(17, 20), d: r.range(12, 14), h: r.range(9, 11), rot: (row[1] > 0 ? Math.PI / 2 : 0) + r.range(-0.08, 0.08),
					flags, flag: k === 0 && row[1] < 0 && r() < 0.6 ? 'RED' : null});
			}
		}
	}
	Kt.tower(m, {X: 424, Y: 1728, rad: 15, h: 9, cone: 17, roof: 'red', mat: MAT.CANVAS, plain: true, slits: [], r, flags, flag: 'RED'});
	for (const [x, y] of [[300, 1706], [372, 1742], [258, 1740]]) { // cook fires
		for (let k = 0; k < 6; k++) { const a = k / 6 * Math.PI * 2; m.gdot(x + Math.cos(a) * 3, y + Math.sin(a) * 1.8); }
		smoke.push([x, y - 2]);
	}
	Kt.fence(m, [[476, 1680], [476, 1772]], {h: 4});
	for (let k = 0; k < 6; k++) horse(m, 486 + (k % 2) * 6, 1688 + k * 14);
	Kt.cart(m, 214, 1704, 1.4); Kt.cart(m, 226, 1772, 1.6);
	for (let k = 0; k < 4; k++) Kt.barrel(m, 246 + k * 5, 1784);
}

// A farmstead: the house, a barn, a haystack and a fence, or what the Warband left of them.
function farm(m, r, X, Y, smoke, burned) {
	const rot = r.range(-0.3, 0.3);
	if (burned) {
		Kt.ruin(m, {X, Y, w: 26, d: 16, h: 11, rot, wall: MAT.PLASTER, r, smoke, smokeChance: 1});
		Kt.ruin(m, {X: X + 30, Y: Y + 6, w: 28, d: 18, h: 9, rot: rot + 0.2, wall: MAT.WOOD, r, smoke, smokeChance: 0.3});
	} else {
		Kt.house(m, {X, Y, w: 26, d: 16, h: 10, rh: 11, rot, roof: 'thatch', wall: MAT.PLASTER, timber: true, chimney: 0.3, smoke, r});
		Kt.house(m, {X: X + 30, Y: Y + 6, w: 30, d: 18, h: 9, rh: 12, rot: rot + 0.2, roof: 'thatch', wall: MAT.WOOD, door: true, r});
		Kt.tower(m, {X: X - 20, Y: Y + 14, rad: 5, h: 4, cone: 7, roof: 'thatch', mat: MAT.HAY, plain: true, slits: [], r});
	}
	Kt.fence(m, [[X - 30, Y + 22], [X + 52, Y + 26], [X + 52, Y - 4]]);
}

function horse(m, X, Y) {
	const v = m.view(X, Y);
	Kt.box(m, v, [0, 0, 3], 0, 7, 2.6, 3, 6, MAT.WOOD, MAT.WOOD, {hatch: false});
	m.line3(v, [3.5, 0, 6], [5, 0, 8.5], 0.6); m.line3(v, [5, 0, 8.5], [6.5, 0, 8], 0.6);
	for (const s of [-2.8, 2.8]) m.line3(v, [s, 0.5, 0], [s, 0.5, 3.2], 0.6);
}

// Fenwick, burned by the Warband: roofless houses along the road, some still smoking, and its little church.
function fenwick(m, r, smoke) {
	const spots = [[262, 1090, 0.2], [262, 1132, 0.3], [276, 1172, 0.5], [352, 1102, -0.2], [356, 1150, -0.3], [368, 1060, -0.1],
		[246, 1052, 0.1], [228, 1110, 0.25], [394, 1124, -0.2], [318, 1210, 0.6], [372, 1190, -0.5], [220, 1160, 0.4]];
	for (const [x, y, rot] of spots) {
		Kt.ruin(m, {X: x, Y: y, w: r.range(26, 32), d: r.range(17, 21), h: r.range(11, 14), rot,
			wall: r() < 0.4 ? MAT.STONE : MAT.PLASTER, r, smoke, smokeChance: 0.55});
	}
	// the church, roofless, its tower standing
	Kt.ruin(m, {X: 236, Y: 1196, w: 40, d: 20, h: 16, rot: 0.15, wall: MAT.STONE, r, smoke, smokeChance: 0});
	Kt.tower(m, {X: 206, Y: 1200, rad: 7, h: 26, r, slits: [14]});
	for (let k = 0; k < 8; k++) { // the graves
		const x = 248 + (k % 4) * 10, y = 1222 + Math.floor(k / 4) * 10, d = m.gdep(y) + 2;
		m.line2([x, y, d], [x, y - 5, d]); m.line2([x - 2, y - 3.5, d], [x + 2, y - 3.5, d]);
	}
	Kt.cart(m, 330, 1066, 2.4);
}

// The Greywatch, an old watchtower on its knoll, and the bell frame beside it.
function greywatch(m, r, flags) {
	m.ground(Kt.blob(r, 540, 850, 46, 30, 3), MAT.GRASS);
	Kt.tower(m, {X: 548, Y: 846, rad: 12, h: 46, r, slits: [14, 28]});
	Kt.house(m, {X: 512, Y: 826, w: 26, d: 16, h: 9, rh: 9, roof: 'slate', wall: MAT.STONE, r, door: true});
	const v = m.view(570, 880); // the bell under its little roof
	for (const s of [-1, 1]) m.line3(v, [s * 4, 0, 0], [s * 4, 0, 12]);
	m.line3(v, [-5, 0, 12], [5, 0, 12]);
	const bell = [];
	for (let k = 0; k <= 8; k++) { const a = Math.PI * k / 8; bell.push([Math.cos(a) * 2.6, 0, 8 + Math.sin(a) * 2.6]); }
	m.face(v, [[2.6, 0, 6], ...bell.slice(0, 9), [-2.6, 0, 6]], MAT.GOLD, {tone: 0, both: true, hatch: false});
	const p = m.view(548, 846).proj([0, 0, 49]);
	m.line2([p[0], p[1], p[2] + 2], [p[0], p[1] - 12, p[2] + 2]);
	flags.push([Math.round(p[0]), Math.round(p[1]) - 12, 'GOLD']);
}

// Saltbridge: the road's bridge over the Salt Beck, a mill and a few houses.
function saltbridge(m, r, smoke) {
	Kt.bridge(m, [400, 684], [406, 724], {turn: -0.55, w: 14, h: 7});
	const houses = [[352, 668, 0.1], [440, 666, -0.15], [356, 736, 0.05], [446, 744, -0.1], [318, 732, 0.15]];
	for (const [x, y, rot] of houses) Kt.house(m, {X: x, Y: y, w: r.range(20, 26), d: r.range(14, 18), h: r.range(9, 11), rh: r.range(10, 12), rot,
		roof: r() < 0.5 ? 'thatch' : 'tile', wall: r() < 0.5 ? MAT.PLASTER : MAT.OCHRE, timber: r() < 0.5, chimney: 0.3, smoke: r() < 0.5 ? smoke : null, r});
}

// The Hagstone: a ring of standing stones on the heath, where the Free Company has pitched its blue tents.
function hagstone(m, r, smoke, flags) {
	m.ground(Kt.blob(r, 520, 380, 64, 40, 3), MAT.GRASS);
	for (let k = 0; k < 9; k++) {
		const a = k / 9 * Math.PI * 2;
		Kt.stone(m, 528 + Math.cos(a) * 40, 386 + Math.sin(a) * 24, r, r.range(11, 15), 1.7);
	}
	Kt.stone(m, 528, 386, r, 22, 2.2);
	const tents = [[400, 350], [404, 384], [412, 418], [494, 452], [530, 456], [568, 446], [586, 352], [596, 392]];
	tents.forEach(([x, y], k) => Kt.tent(m, x, y, {w: 17, d: 12, h: 10, rot: r.range(-0.3, 0.3) + (k % 2 ? Math.PI / 2 : 0), mat: k % 3 === 0 ? MAT.BLUE : MAT.CANVAS,
		flags, flag: k % 3 === 0 ? 'BLUE' : null}));
	smoke.push([548, 430]);
	for (let k = 0; k < 6; k++) { const a = k / 6 * Math.PI * 2; m.gdot(548 + Math.cos(a) * 3, 432 + Math.sin(a) * 1.8); }
}

// Mudhold: Gorran Mudjaw's stockade on its isle in the mere: a palisade with a gate to the planks, the long
// hall, round huts, smoke.
function mudhold(m, r, smoke, flags, isle) {
	const ring = Kt.blob(rng(5), ISLE[0], ISLE[1] - 4, ISLE[2] * 0.74, ISLE[3] * 0.72, 3).filter((_, k) => k % 4 === 0);
	const centre = [ISLE[0], ISLE[1] - 4];
	let gate = 0, best = -1e9;
	ring.forEach((p, k) => { if (p[1] - Math.abs(p[0] - centre[0]) > best) { best = p[1] - Math.abs(p[0] - centre[0]); gate = k; } });
	for (let k = 0; k < ring.length; k++) {
		const a = ring[k], b = ring[(k + 1) % ring.length];
		Kt.wallRun(m, a, b, {h: 12, t: 3, inside: centre, palisade: true, mat: MAT.WOOD, gates: k === gate ? [[0.5, 10]] : [], r});
	}
	Kt.house(m, {X: 338, Y: 100, w: 70, d: 26, h: 12, rh: 18, roof: 'thatch', wall: MAT.WOOD, r, door: true, chimney: 0.5, smoke});
	const huts = [[286, 118], [390, 120], [300, 84], [378, 82], [262, 96], [412, 98]];
	for (const [x, y] of huts) Kt.tower(m, {X: x, Y: y, rad: r.range(8, 10), h: 7, cone: 11, roof: 'thatch', mat: MAT.WOOD, plain: true, slits: [], r});
	smoke.push([300, 70], [390, 108]);
	for (const [x, y] of [[300, 150], [380, 150]]) {
		const p = m.view(x, y).proj([0, 0, 0]);
		m.line2([p[0], p[1], p[2] + 3], [p[0], p[1] - 30, p[2] + 3]);
		flags.push([Math.round(p[0]), Math.round(p[1]) - 30, 'GOLD']);
	}
}

function render() {
	const {m, smoke, flags} = paint();
	return {rgb: compose(m, 11), smoke, flags};
}

module.exports = {NAME, W, H, NODES, EDGES, PLACES, start, render};
