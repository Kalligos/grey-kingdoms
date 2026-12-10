'use strict';
// Rook, the captain (the player), after Urs Graf's Landsknechte (c. 1515-25): a hard young captain turned three
// quarters to the right, eyes narrowed under low brows at whoever he is talking to, a red bandana knotted at
// the back of the head with its ends hanging, dark curls under it, a square jaw with a short beard and a
// moustache, a small scar on the cheek, a half smile; a steel gorget at the throat, a leather jerkin with a
// strap across it, a slashed and puffed sleeve on the near shoulder. Lit from the upper right.
const L = require('./lib');
const {C} = L;

// shape ids, in painting order (a later shape is inked where it meets an earlier one)
const BG = 1, TAILS = 2, JERKIN = 3, PUFF = 4, STRAP = 5, NECK = 6, GORGET = 7, HAIR = 8, EAR = 9, HEAD = 10,
	NOSE = 11, BEARD = 12, LIP = 13, MOUST = 14, BANDANA = 15, KNOT = 16;

const LIGHT = [0.55, -0.6, 0.6];
const EYES = [[132, 118], [169, 117]]; // the near eye, the far eye (between the nose and the far cheek)
const MOUTH = [160, 164];

function base() {
	const cv = new L.Canvas();
	L.fillPoly(cv, [[0, 0], [L.W, 0], [L.W, L.H], [0, L.H]], C.PAPER, BG);
	// the bandana's ends behind, the jerkin, the near shoulder's puffed sleeve, the strap across
	L.shape(cv, [[58, 96], [44, 108], [30, 134], [20, 166], [26, 172], [40, 150], [54, 126], [66, 108]], C.RED, TAILS);
	L.shape(cv, [[54, 104], [50, 128], [50, 160], [56, 186], [66, 184], [64, 156], [66, 126], [70, 106]], C.RED, TAILS);
	L.shape(cv, [[-6, 300], [-6, 246], [24, 222], [66, 208], [104, 202], [150, 206], [196, 214], [234, 228], [262, 248],
		[262, 300]], C.LEATHER, JERKIN);
	L.shape(cv, [[-8, 300], [-8, 236], [8, 214], [34, 204], [62, 210], [84, 226], [92, 252], [88, 280], [80, 300]], C.OCHRE, PUFF);
	L.shape(cv, [[64, 300], [78, 270], [150, 234], [194, 224], [202, 234], [170, 248], [94, 290], [86, 300]], C.STRAP, STRAP);
	// a thick neck, the gorget round its foot
	L.shape(cv, [[104, 150], [150, 170], [166, 180], [170, 206], [150, 216], [114, 214], [102, 196]], C.SKIN, NECK);
	L.shape(cv, [[98, 214], [104, 204], [118, 198], [146, 202], [170, 199], [184, 205], [186, 216], [174, 226], [146, 230],
		[116, 227]], C.STEEL, GORGET);
	// the curls at the back, the ear, the head with a square jaw, the nose
	L.shape(cv, [[66, 84], [92, 70], [104, 104], [108, 134], [104, 156], [92, 164], [76, 158], [64, 136], [60, 106]], C.HAIR, HAIR);
	L.shape(cv, [[98, 118], [104, 114], [110, 120], [111, 134], [107, 146], [100, 148], [96, 138], [95, 126]], C.SKIN, EAR);
	L.shape(cv, [[90, 78], [118, 58], [152, 58], [174, 70], [184, 88], [185, 101], [184, 108], [180, 116], [183, 127],
		[182, 140], [179, 153], [177, 166], [173, 178], [166, 188], [154, 194], [136, 193], [120, 186], [108, 172], [102, 160],
		[98, 148], [92, 126], [88, 100]], C.SKIN, HEAD);
	L.shape(cv, [[156, 110], [162, 122], [169, 133], [176, 141], [175, 148], [167, 151], [159, 148], [155, 138], [154, 122]], C.SKIN, NOSE);
	// the short beard along the jaw, the lower lip clear of it, the moustache over the upper lip
	L.shape(cv, [[106, 126], [112, 126], [115, 140], [123, 154], [135, 161], [148, 163], [152, 170], [160, 173], [168, 169],
		[172, 161], [178, 156], [181, 164], [178, 178], [170, 190], [156, 198], [136, 197], [118, 190], [106, 176], [100, 160],
		[101, 140]], C.HAIR, BEARD);
	L.ellipse(cv, 159, 167.5, 6, 1.6, C.SKIN, LIP);
	L.shape(cv, [[149, 163], [151, 156], [158, 152], [164, 152], [170, 155], [174, 162], [171, 164], [166, 160], [160, 159],
		[154, 161]], C.HAIR, MOUST);
	// the bandana over the crown, knotted at the back
	L.shape(cv, [[76, 104], [70, 80], [80, 56], [102, 40], [130, 32], [156, 36], [176, 50], [186, 70], [186, 86], [178, 92],
		[160, 88], [138, 86], [116, 90], [98, 98], [84, 108]], C.RED, BANDANA);
	L.shape(cv, [[52, 92], [58, 82], [70, 82], [76, 92], [72, 104], [60, 106]], C.RED, KNOT);
	L.misregister(cv);
	L.outline(cv, [NOSE, LIP, MOUST]);

	const lit = {light: LIGHT};
	// the face: its near side in shade, the sockets dark under the brows, the hollows under the cheekbone
	const face = L.ovoid([154, 146], [56, 80], {...lit, dir: [0.25, 1, -0.55], gain: 1.3, from: 0.5, t0: 0.15, cross: 0.8,
		dents: [[110, 146, 12, 24, 0.35], [134, 113, 13, 5, 0.45], [172, 112, 7, 4, 0.35], [148, 120, 8, 9, 0.6],
			[126, 148, 14, 9, 0.4], [164, 154, 8, 3, 0.5], [142, 136, 10, 8, -0.3], [146, 84, 26, 10, -0.3]]});
	L.cut(cv, [HEAD], [face], {avoid: [[EYES[0][0] - 11, EYES[0][1] - 4, 23, 9], [EYES[1][0] - 7, EYES[1][1] - 4, 15, 9]]});
	L.cut(cv, [NOSE], [L.ovoid([166, 132], [10, 20], {...lit, dir: [0.6, 1, -0.6], s: 3.2, gain: 1, from: 0.4, cross: 0.95,
		dents: [[158, 132, 4, 14, 0.2], [166, 150, 8, 3, 0.3]]})]);
	L.cut(cv, [EAR], [L.ovoid([104, 130], [8, 18], {...lit, dir: [1, 0, -0.5], s: 2.8, gain: 1.2, from: 0.5})]);
	L.cut(cv, [NECK], [L.ovoid([136, 196], [32, 26], {...lit, dir: [1, 0.15, -0.4], gain: 1.1, from: 0.7,
		dents: [[140, 184, 30, 12, 0.5]]})]);
	L.stroke(cv, [[106, 122], [103, 130], [104, 140], [107, 144]], [0.5, 1.6, 0.5]);
	L.stroke(cv, [[101, 120], [99, 132], [101, 142]], [0.4, 1, 0.4]);
	// the nose: its near side, its far edge against the far cheek, wing, nostril, tip
	L.stroke(cv, [[150, 112], [153, 124], [157, 136], [159, 141]], [0.3, 1.1, 0.6]);
	L.stroke(cv, [[161, 113], [166, 124], [172, 134], [176, 141]], [0.3, 1, 1.3]);
	L.stroke(cv, [[159, 140], [157, 145], [160, 149], [165, 150]], [0.5, 1.2, 0.8]);
	L.stroke(cv, [[166, 148], [169, 148]], 1.6);
	L.stroke(cv, [[169, 150], [173, 149], [176, 145]], [1, 1.2, 0.5]);
	// the brows, low and drawn together, the crease between them, the lids' folds tight under them
	L.stroke(cv, [[115, 106], [126, 103], [138, 105], [147, 110]], [1, 2.8, 2.2]);
	for (let k = 0; k < 6; k++) L.stroke(cv, [[116 + k * 5.4, 107 - k * 0.2 + (k > 3 ? (k - 3) * 1.6 : 0)],
		[121 + k * 5.4, 103.5 + (k > 3 ? (k - 3) * 1.8 : 0)]], [1.4, 0.5]);
	L.stroke(cv, [[160, 111], [167, 106], [175, 104], [182, 106]], [2, 2.2, 0.6]);
	for (let k = 0; k < 3; k++) L.stroke(cv, [[162 + k * 6, 110 - k * 2], [167 + k * 6, 106 - k * 1.2]], [1.3, 0.5]);
	L.stroke(cv, [[151, 103], [152, 108], [151, 112]], [0.4, 1.3, 0.4]);
	L.stroke(cv, [[124, 112], [133, 110.5], [142, 113]], [0.3, 1, 0.3]);
	L.stroke(cv, [[163, 112], [169, 111], [175, 112]], [0.3, 0.9, 0.3]);
	// a scar across the near cheekbone
	L.stroke(cv, [[118, 125], [122, 132], [127, 140]], [1, 2.8, 1]);
	L.stroke(cv, [[118, 125], [122, 132], [127, 140]], [0.4, 1, 0.4], C.PAPER);
	// the beard: cut dark along the jaw, short curls over it; the moustache's strands; under the lip
	const beardTone = L.form([150, 176], [46, 30], 1.2, 0.5, [[112, 160, 12, 20, 0.3]], L.norm(LIGHT));
	L.cut(cv, [BEARD], [L.ovoid([150, 176], [46, 30], {dir: [1, -0.2, -0.4], s: 2.4, tone: (x, y) => 0.22 + beardTone(x, y) * 0.55})]);
	L.locks(cv, [BEARD], {tone: (x, y) => beardTone(x, y) * 0.7, len: 12, wid: 7, mid: 156, splay: 0.3, top: 124, step: 0.5, seed: 5, fill: C.HAIR});
	const inM = (x, y) => cv.reg(x, y) === MOUST;
	L.lock(cv, [[158, 154], [153, 157], [150, 162]], 3, 2.2, [0.4, 1.2, 0.6], inM);
	L.lock(cv, [[163, 154], [168, 156], [172, 161]], 3, 2, [0.4, 1.2, 0.6], inM);
	L.stroke(cv, [[152, 160], [158, 158], [164, 158], [171, 161]], [1, 1.6, 1], C.INK, false, inM);
	L.cut(cv, [LIP], [L.ovoid([159, 168], [6, 2], {...lit, dir: [1, 0, -0.5], s: 2.4, tone: () => 0.45})]);
	// the curls at the back and over the ear
	L.cut(cv, [HAIR], [L.ovoid([84, 124], [26, 46], {...lit, dir: [1, 0.2, -0.4], s: 2.6, gain: 1, from: 0.2})]);
	const inHair = (x, y) => cv.reg(x, y) === HAIR;
	let seed = 9;
	const rnd = () => { seed = (seed * 16807) % 2147483647; return seed / 2147483647; };
	const hairCurls = [];
	for (let y = 96; y < 170; y += 8) for (let x = 56 + ((y / 8) % 2) * 4; x < 112; x += 9) {
		const cx = x + (rnd() - 0.5) * 3, cy = y + (rnd() - 0.5) * 3;
		if (cv.reg(Math.round(cx), Math.round(cy)) === HAIR) hairCurls.push([cx, cy]);
	}
	for (const [x, y] of hairCurls) {
		const r = 3.8 + rnd() * 1.4, d = rnd() < 0.5 ? 1 : -1;
		L.disc(cv, x, y, r + 0.6, C.HAIR);
		L.spiral(cv, x, y, r, 1.2, d, rnd() * 6.28, 1, inHair);
		L.stroke(cv, [[x - r, y + 1], [x - r * 0.3, y + r + 0.5], [x + r * 0.7, y + r * 0.6]], [0.4, 1.8, 0.4], C.INK, false, inHair);
	}
	// the bandana: folds running from the knot round the crown, the hem over the brow
	L.cut(cv, [BANDANA], [L.ovoid([130, 76], [62, 50], {...lit, dir: [1, 0.15, -0.5], s: 3.2, gain: 1.2, from: 0.6, t0: 0.1,
		dents: [[94, 70, 18, 30, 0.3], [150, 52, 20, 8, 0.2]]})]);
	for (const g of [[[74, 92], [96, 62], [130, 44], [168, 50]], [[76, 98], [104, 74], [140, 66], [178, 72]],
		[[80, 102], [110, 86], [150, 80], [182, 84]]])
		L.stroke(cv, g, [1.6, 1.2, 0.3], C.INK, false, (x, y) => cv.reg(x, y) === BANDANA);
	L.stroke(cv, [[84, 106], [100, 96], [120, 90], [140, 88], [162, 90], [180, 92]], [1.4, 1.8, 1.2]);
	L.cut(cv, [KNOT], [L.ovoid([64, 94], [12, 12], {...lit, s: 2.6, gain: 1.4, from: 0.2})]);
	L.cut(cv, [TAILS], [L.ovoid([46, 140], [30, 50], {...lit, dir: [1, -0.4, -0.4], s: 3, gain: 1.2, from: 0.2})]);
	L.stroke(cv, [[64, 106], [52, 124], [38, 150], [28, 166]], [1, 1.4, 0.4]);
	L.stroke(cv, [[62, 108], [58, 140], [60, 180]], [1, 1.4, 0.4]);
	// the gorget: two lames, rolled and riveted, the top one's edge gilt
	L.cut(cv, [GORGET], [L.ovoid([150, 212], [44, 20], {...lit, dir: [0.1, 1, -0.5], s: 2.8, gain: 1.4, from: 0.7, t0: 0.1,
		dents: [[146, 210, 24, 4, -0.3]]})]);
	const inG = (x, y) => cv.reg(x, y) === GORGET;
	L.stroke(cv, [[100, 212], [120, 206], [146, 209], [170, 206], [186, 211]], [0.8, 1.8, 1.2], C.INK, false, inG);
	L.stroke(cv, [[104, 221], [124, 216], [146, 219], [170, 216], [184, 220]], [0.8, 1.6, 1.2], C.INK, false, inG);
	L.stroke(cv, [[104, 204], [120, 200], [146, 204], [170, 201], [183, 206]], 1, C.GOLD, false, inG);
	for (const [x, y] of [[114, 209], [146, 212], [176, 209]]) {
		L.disc(cv, x, y, 1.2, C.INK);
		cv.px(x, y - 1, C.PAPER);
	}
	// the puffed sleeve: slashes showing red beneath, each puff rounded
	const slash = [[[-14, 236], [-16, 268], [-14, 300]], [[14, 214], [8, 256], [8, 300]], [[38, 206], [34, 252], [34, 300]],
		[[62, 212], [62, 254], [62, 300]], [[84, 228], [90, 262], [88, 300]]];
	const puffs = [];
	for (let k = 0; k + 1 < slash.length; k++) {
		const a = slash[k], b = slash[k + 1];
		const cx = (a[1][0] + b[1][0]) / 2, hw = (b[1][0] - a[1][0]) / 2;
		puffs.push(L.ovoid([cx + 2, 256], [hw + 4, 50], {...lit, dir: [1, 0.25, -0.5], s: 3, gain: 1.4, from: 0.45, t0: 0.12,
			mask: L.inside([...a, ...b.slice().reverse()])}));
	}
	L.cut(cv, [PUFF], puffs);
	for (let k = 1; k < slash.length; k++) {
		const [p0, p1, p2] = slash[k];
		L.shape(cv, [p0, [p1[0] + 3.5, p1[1]], p2, [p1[0] - 3.5, p1[1]]], C.RED, 0);
		L.stroke(cv, [p0, [p1[0] - 3.5, p1[1]], p2], [0.6, 1.8, 0.8]);
		L.stroke(cv, [p0, [p1[0] + 3.5, p1[1]], p2], [0.6, 1.2, 0.6]);
		L.stroke(cv, [[p0[0], p0[1] + 12], [p1[0] - 1.5, p1[1]], [p2[0], p2[1] - 8]], [0.3, 1.4, 0.3]);
	}
	// the jerkin: lines over the chest, a seam; the strap and its buckle
	L.cut(cv, [JERKIN], [L.ovoid([170, 270], [90, 70], {...lit, dir: [-0.3, 1, -0.6], gain: 1.2, from: 0.7, t0: 0.12,
		dents: [[120, 236, 30, 14, 0.3]]})]);
	L.stroke(cv, [[182, 232], [186, 264], [188, 300]], [0.6, 1.4, 1]);
	L.cut(cv, [STRAP], [L.ovoid([130, 264], [60, 40], {...lit, dir: [0.6, 1, 0], s: 2.6, gain: 1, from: 0.3})]);
	L.ellipse(cv, 158, 236, 4, 5, C.GOLD, 0, -0.4);
	L.stroke(cv, [[155, 232], [158, 236], [161, 240]], 1);
	return cv;
}

// The eyes, narrowed and looking to the right: open (the upper lid heavy over the iris, a glint), half, shut.
function eye(cv, state) {
	for (let k = 0; k < 2; k++) {
		const [x, y] = EYES[k];
		const s = k === 0 ? 1 : 0.62; // the far eye is narrower
		const ir = k === 0 ? 1 : 0.75;
		if (state === 0) {
			L.ellipse(cv, x, y, 8.5 * s, 2.7, C.PAPER, 0, -0.06);
			L.ellipse(cv, x + 2.6 * s, y, 3 * ir, 3, C.INK, 0);
			cv.px(x + 3.4 * s, y - 1, C.PAPER);
			L.stroke(cv, [[x - 9 * s, y + 0.5], [x - 4 * s, y - 2.6], [x + 4 * s, y - 2.8], [x + 9 * s, y - 0.4]], [1.2, 2.6, 1.6]);
			L.stroke(cv, [[x - 7 * s, y + 2.6], [x, y + 3.2], [x + 7 * s, y + 2.2]], [0.4, 1, 0.4]);
		} else if (state === 1) {
			L.ellipse(cv, x, y + 1, 7.5 * s, 1.3, C.PAPER, 0, -0.06);
			L.ellipse(cv, x + 2.6 * s, y + 1, 2.4 * ir, 1.3, C.INK, 0);
			L.stroke(cv, [[x - 9 * s, y + 1.2], [x - 4 * s, y - 0.8], [x + 4 * s, y - 1], [x + 9 * s, y + 0.4]], [1.2, 2.8, 1.6]);
			L.stroke(cv, [[x - 7 * s, y + 2.8], [x, y + 3.4], [x + 7 * s, y + 2.4]], [0.4, 1, 0.4]);
		} else {
			L.stroke(cv, [[x - 9 * s, y + 1], [x - 3 * s, y + 2], [x + 3 * s, y + 2], [x + 9 * s, y + 0.5]], [1, 2.2, 1.2]);
			L.stroke(cv, [[x - 7 * s, y - 1.5], [x, y - 2], [x + 7 * s, y - 1.5]], [0.4, 1, 0.4]);
		}
	}
}

// The mouth under the moustache: shut (a firm line, the near corner drawn up in a half smile), half open, open
// (the upper teeth showing).
function mouth(cv, state) {
	const [x, y] = MOUTH;
	if (state === 0) {
		L.stroke(cv, [[x - 10, y + 0.5], [x - 5, y + 0.5], [x + 2, y + 1], [x + 8, y + 0.5]], [1, 1.8, 1]);
		L.stroke(cv, [[x - 10, y + 0.5], [x - 12, y - 1.5]], [1.2, 0.5]);
	} else if (state === 1) {
		L.ellipse(cv, x - 1.5, y + 1, 8.5, 1.8, C.INK, 0);
		L.stroke(cv, [[x - 6, y + 0.4], [x + 4, y + 0.4]], 1, C.PAPER);
		L.stroke(cv, [[x - 10, y + 0.5], [x - 12, y - 1.5]], [1.2, 0.5]);
	} else {
		L.ellipse(cv, x - 1.5, y + 1.2, 9, 2.6, C.INK, 0);
		L.stroke(cv, [[x - 7, y + 0.2], [x + 5, y + 0.2]], 1.2, C.PAPER);
	}
}

module.exports = {base, eye, mouth, EYES, MOUTH};
