'use strict';
// The Dark Knight, who leads the Bannerless, after Urs Graf's armoured knights and standard-bearers (c. 1515-25):
// a knight in blackened plate turned three quarters to the left, the visor of his close helm raised over a
// gaunt, pale face with deep-set eyes, hollow cheeks and a thin mouth; the bevor up to his chin, a comb along
// the skull, a plume of black feathers sweeping back, great pauldrons edged in gold. Lit from the upper left.
const L = require('./lib');
const {C} = L;

// shape ids, in painting order (a later shape is inked where it meets an earlier one)
const BG = 1, PLUME = 2, PAULD_FAR = 3, BREAST = 4, PAULD_NEAR = 5, SKULL = 6, FACE = 7, NOSE = 8, BEVOR = 9,
	VISOR = 10, COMB = 11, BOSS = 12;

const EYES = [[95, 127], [126, 128]]; // the far eye (beside the nose), the near eye
const MOUTH = [108, 170];

function base() {
	const cv = new L.Canvas();
	L.fillPoly(cv, [[0, 0], [L.W, 0], [L.W, L.H], [0, L.H]], C.PAPER, BG);
	// the plume, sweeping back from the crest
	L.shape(cv, [[150, 34], [176, 18], [210, 12], [240, 22], [256, 46], [256, 110], [246, 150], [236, 130], [230, 96],
		[214, 66], [190, 50], [166, 48]], C.BLACK, PLUME);
	// the far pauldron, the breastplate, the near pauldron
	L.shape(cv, [[-8, 300], [-8, 238], [14, 214], [44, 204], [72, 210], [86, 232], [84, 270], [74, 300]], C.BLACK, PAULD_FAR);
	L.shape(cv, [[62, 300], [70, 236], [100, 216], [150, 212], [190, 222], [204, 262], [200, 300]], C.BLACK, BREAST);
	L.shape(cv, [[150, 300], [152, 250], [166, 222], [196, 204], [232, 202], [258, 214], [262, 300]], C.BLACK, PAULD_NEAR);
	// the helm's skull, the face in its opening, the nose
	L.shape(cv, [[90, 58], [110, 36], [142, 26], [176, 32], [200, 52], [212, 82], [214, 114], [208, 146], [196, 172],
		[180, 190], [156, 196], [150, 150], [150, 104], [120, 98], [86, 100], [80, 82]], C.BLACK, SKULL);
	L.shape(cv, [[84, 104], [118, 100], [148, 104], [154, 130], [152, 160], [146, 182], [128, 192], [104, 192], [88, 184],
		[82, 168], [80, 150], [76, 138], [80, 124]], C.PALE, FACE);
	L.shape(cv, [[100, 112], [96, 124], [92, 134], [86, 144], [78, 152], [76, 157], [80, 160], [88, 160], [96, 159],
		[104, 157], [107, 148], [106, 134], [104, 120]], C.PALE, NOSE);
	// the bevor, up over the chin to the cheek
	L.shape(cv, [[78, 190], [90, 182], [106, 186], [124, 186], [144, 178], [160, 160], [178, 168], [196, 190], [198, 214],
		[180, 234], [140, 242], [108, 244], [86, 232], [74, 210]], C.BLACK, BEVOR);
	// the visor, raised over the brow, pointed at the front; the comb; the boss of the visor's pivot
	L.shape(cv, [[48, 56], [70, 52], [100, 54], [130, 60], [156, 68], [176, 82], [176, 96], [160, 100], [132, 98], [106, 98],
		[84, 92], [62, 74]], C.BLACK, VISOR);
	L.shape(cv, [[96, 46], [116, 26], [146, 16], [176, 22], [196, 38], [190, 44], [168, 34], [144, 30], [118, 38], [102, 52]],
		C.BLACK, COMB);
	L.ellipse(cv, 172, 90, 6, 6, C.GOLD, BOSS);
	L.misregister(cv);
	L.outline(cv, [NOSE]);

	// the face: pale, in the visor's shadow; the sockets deep, the cheeks hollow under the bones
	const face = L.ovoid([118, 146], [42, 52], {dir: [0.2, 1, -0.55], gain: 1.3, from: 0.45, t0: 0.12, cross: 0.78,
		dents: [[118, 106, 44, 14, 0.8], [EYES[0][0], EYES[0][1] - 2, 9, 7, 0.45], [EYES[1][0], EYES[1][1] - 2, 12, 8, 0.45],
			[130, 156, 12, 14, 0.55], [92, 156, 7, 9, 0.35], [118, 182, 22, 8, 0.3], [140, 140, 6, 10, -0.2]]});
	const shadow = L.ovoid([118, 104], [40, 14], {dir: [0, 1, -0.2], s: 2.4, tone: (x, y) => 0.95 - Math.max(0, y - 104) * 0.04,
		mask: (x, y) => y < 116 + (x - 118) * 0.1});
	L.cut(cv, [FACE], [shadow, face], {avoid: [[EYES[0][0] - 7, EYES[0][1] - 4, 14, 8], [EYES[1][0] - 9, EYES[1][1] - 4, 19, 9]]});
	L.cut(cv, [NOSE], [L.ovoid([96, 140], [12, 24], {dir: [0.5, 1, -0.6], gain: 1.2, from: 0.5, s: 3,
		dents: [[98, 158, 8, 4, 0.4], [100, 118, 6, 6, 0.3]]})]);
	// the nose's bridge, the wing and nostril; the folds from the nose to the mouth
	L.stroke(cv, [[101, 124], [97, 132], [90, 144], [80, 154]], [0.4, 1.2, 1]);
	L.stroke(cv, [[95, 157], [99, 156], [102, 157]], 1);
	L.stroke(cv, [[105, 142], [108, 150], [107, 156]], [0.6, 1.6, 0.8]);
	L.stroke(cv, [[110, 156], [118, 164], [124, 176]], [0.4, 1.4, 0.6]);
	L.stroke(cv, [[86, 162], [88, 168], [92, 174]], [0.4, 1, 0.4]);
	// brows: straight and heavy, a deep line between them; the cheekbone's ridge
	L.stroke(cv, [[82, 118], [91, 119], [101, 123]], [1.4, 2.8, 2.2]);
	L.stroke(cv, [[109, 125], [120, 120], [134, 118], [146, 119]], [2.4, 3, 1]);
	L.stroke(cv, [[104, 108], [105, 116], [104, 122]], [0.6, 1.6, 0.6]);
	L.stroke(cv, [[116, 142], [128, 140], [142, 144]], [0.4, 1.4, 0.4]);
	L.stroke(cv, [[84, 140], [90, 142]], [0.4, 1, 0.4]);
	// an old cut across the chin, above the bevor
	L.stroke(cv, [[124, 176], [130, 180], [137, 182]], [1, 2.4, 1]);
	L.stroke(cv, [[124, 176], [130, 180], [137, 182]], [0.3, 0.8, 0.3], C.PAPER);

	// blackened steel: cut in lines that wrap the plates, glints left bare along the edges where the light falls
	const lit = (c, r, o) => L.ovoid(c, r, Object.assign({gain: 1.1, from: 0.25, t0: 0.05, s: 2.8, cross: 0.6}, o));
	L.cut(cv, [SKULL], [lit([150, 100], [66, 76], {dir: [0.3, 1, -0.5], dents: [[118, 60, 30, 16, -0.4], [190, 140, 22, 40, 0.3]]})]);
	L.cut(cv, [VISOR], [lit([114, 76], [64, 26], {dir: [0.25, 1, -0.4], s: 2.4, dents: [[90, 62, 26, 8, -0.4]]})]);
	L.cut(cv, [COMB], [lit([146, 30], [50, 14], {dir: [1, 0.3, -0.3], s: 2.4})]);
	L.cut(cv, [BEVOR], [lit([134, 206], [64, 32], {dir: [0.1, 1, -0.5], s: 2.6, dents: [[112, 196, 28, 8, -0.35]]})]);
	L.cut(cv, [BREAST], [lit([136, 262], [70, 56], {dir: [-0.4, 1, -0.5], dents: [[110, 240, 18, 30, -0.35]]})]);
	L.cut(cv, [PAULD_NEAR], [lit([210, 252], [56, 52], {dir: [-0.5, 1, -0.5], from: 0.3, dents: [[190, 226, 22, 14, -0.4]]})]);
	L.cut(cv, [PAULD_FAR], [lit([38, 252], [50, 50], {dir: [0.6, 1, -0.5], from: 0.35})]);
	// the visor's sights, its lower edge rolled, gilt; rivets on the skull
	const inV = (x, y) => cv.reg(x, y) === VISOR;
	L.stroke(cv, [[60, 66], [90, 66], [122, 72], [156, 80]], [0.6, 2.4, 1], C.INK, false, inV);
	L.stroke(cv, [[66, 72], [96, 74], [126, 80], [160, 88]], [0.6, 2.2, 1], C.INK, false, inV);
	L.stroke(cv, [[64, 78], [86, 92], [106, 96], [132, 95], [160, 98]], 1, C.GOLD, false, inV);
	L.stroke(cv, [[56, 58], [84, 57], [114, 61], [142, 66]], 1, C.PAPER, false, inV);
	const inS = (x, y) => cv.reg(x, y) === SKULL;
	L.stroke(cv, [[100, 52], [118, 40], [142, 36], [168, 42], [190, 58]], 1, C.PAPER, false, inS);
	for (const [x, y] of [[158, 120], [160, 146], [164, 172]]) { L.disc(cv, x, y, 1.6, C.GOLD); cv.px(x, y, C.INK); }
	// the comb's crest line and its plume socket
	L.stroke(cv, [[100, 46], [120, 30], [146, 22], [174, 26], [192, 38]], 1, C.PAPER, false, (x, y) => cv.reg(x, y) === COMB);
	L.ellipse(cv, 178, 30, 5, 4, C.GOLD, 0, -0.4);
	L.stroke(cv, [[173, 28], [178, 30], [183, 32]], 1);
	// the boss: a rosette
	L.disc(cv, 172, 90, 2, C.INK);
	cv.px(171, 89, C.PAPER);
	// the bevor's lames and gilt edge; the breastplate's ridge and its gilt neck; the pauldrons' lames
	const inB = (x, y) => cv.reg(x, y) === BEVOR;
	L.stroke(cv, [[78, 190], [104, 188], [128, 188], [150, 178], [164, 166]], 1, C.GOLD, false, inB);
	L.stroke(cv, [[76, 206], [96, 210], [104, 212], [140, 206], [170, 198], [196, 202]], [0.8, 2, 1.2], C.INK, false, inB);
	L.stroke(cv, [[80, 222], [98, 228], [106, 230], [144, 224], [178, 216], [198, 216]], [0.8, 2, 1.2], C.INK, false, inB);
	L.stroke(cv, [[100, 188], [102, 214], [106, 242]], [1.2, 2, 1.4], C.INK, false, inB);
	L.stroke(cv, [[97, 190], [99, 214], [102, 240]], 1, C.PAPER, false, inB);
	const inBr = (x, y) => cv.reg(x, y) === BREAST;
	L.stroke(cv, [[118, 238], [114, 270], [112, 300]], [1, 2.2, 1.6], C.INK, false, inBr);
	L.stroke(cv, [[121, 240], [118, 270], [116, 300]], 1, C.PAPER, false, inBr);
	L.stroke(cv, [[80, 236], [110, 230], [150, 230], [186, 238]], 1, C.GOLD, false, inBr);
	for (const [reg, rows] of [[PAULD_NEAR, [[[156, 240], [180, 222], [214, 214], [252, 220]], [[152, 262], [180, 244], [216, 236], [256, 240]],
		[[150, 284], [180, 266], [218, 258], [258, 262]]]], [PAULD_FAR, [[[-6, 236], [18, 220], [46, 214], [74, 220]],
		[[-6, 258], [18, 242], [48, 236], [80, 242]], [[-6, 280], [20, 264], [50, 258], [82, 264]]]]]) {
		const inP = (x, y) => cv.reg(x, y) === reg;
		for (const row of rows) {
			L.stroke(cv, row, [1, 2.4, 1.4], C.INK, false, inP);
			L.stroke(cv, row.map(([x, y]) => [x, y - 2]), 1, C.GOLD, false, inP);
		}
		for (const row of rows) for (const [x, y] of row.slice(1, 3)) { L.disc(cv, x, y + 3, 1.3, C.GOLD); cv.px(x, y + 3, C.INK); }
	}
	// the plume: long feathers combed back, their quills dark
	const inPl = (x, y) => cv.reg(x, y) === PLUME;
	L.cut(cv, [PLUME], [lit([210, 70], [50, 60], {dir: [1, -0.4, -0.3], s: 2.4, from: 0.1, gain: 1.4})]);
	for (const [g, n] of [[[[168, 40], [200, 24], [232, 26], [252, 48]], 4], [[[176, 46], [212, 40], [238, 60], [250, 100]], 4],
		[[[190, 54], [216, 64], [234, 96], [240, 140]], 3]]) {
		L.lock(cv, g, n, 3.2, [0.3, 1.2, 0.4], inPl);
		L.stroke(cv, g, [0.4, 1.4, 0.6], C.PAPER, false, inPl);
	}
	return cv;
}

// The eyes, deep in their sockets, looking down and to the left: open (pale, the iris small and dark), half, shut.
function eye(cv, state) {
	for (let k = 0; k < 2; k++) {
		const [x, y] = EYES[k];
		const s = k === 0 ? 0.65 : 1;
		if (state === 0) {
			L.ellipse(cv, x, y + 0.5, 7 * s, 2, C.PAPER, 0, 0.08);
			L.ellipse(cv, x - 2.5 * s, y + 0.8, 2, 2, C.INK, 0);
			L.stroke(cv, [[x - 8 * s, y + 0.5], [x - 3 * s, y - 1.6], [x + 4 * s, y - 1.6], [x + 8 * s, y + 0.4]], [1.4, 3, 1.8]);
			L.stroke(cv, [[x - 6 * s, y + 2.6], [x, y + 3.2], [x + 6 * s, y + 2.4]], [0.4, 1, 0.4]);
		} else if (state === 1) {
			L.ellipse(cv, x, y + 1, 7 * s, 1.3, C.PAPER, 0, 0.08);
			L.ellipse(cv, x - 2.5 * s, y + 1, 2, 1.3, C.INK, 0);
			L.stroke(cv, [[x - 8 * s, y + 1.2], [x - 3 * s, y - 0.6], [x + 4 * s, y - 0.6], [x + 8 * s, y + 0.8]], [1.4, 2.8, 1.6]);
			L.stroke(cv, [[x - 6 * s, y + 2.8], [x, y + 3.4], [x + 6 * s, y + 2.6]], [0.4, 1, 0.4]);
		} else {
			L.ellipse(cv, x, y, 8 * s, 3, C.PALE, 0, 0.08);
			L.stroke(cv, [[x - 8 * s, y + 1], [x - 3 * s, y + 2], [x + 3 * s, y + 2], [x + 8 * s, y + 0.6]], [1, 2.2, 1.2]);
		}
	}
}

// The mouth: shut (a thin, straight line, the corners drawn down), half open, open.
function mouth(cv, state) {
	const [x, y] = MOUTH;
	if (state === 0) {
		L.stroke(cv, [[x - 11, y + 1.5], [x - 4, y], [x + 4, y], [x + 11, y + 1.5]], [1, 1.8, 1]);
	} else if (state === 1) {
		L.ellipse(cv, x, y + 0.5, 10, 1.8, C.INK, 0);
		L.stroke(cv, [[x - 11, y + 1.5], [x - 9, y + 1]], 1);
	} else {
		L.ellipse(cv, x, y + 1, 10, 2.8, C.INK, 0);
		L.stroke(cv, [[x - 6, y - 0.6], [x + 6, y - 0.6]], 1, C.PAPER);
	}
	L.stroke(cv, [[x - 5, y + 5], [x, y + 6], [x + 5, y + 5]], [0.3, 1, 0.3]);
}

module.exports = {base, eye, mouth, EYES, MOUTH};
