'use strict';
// Hadrik, the lieutenant, after Urs Graf's Bust of a Bearded Old Man (1521): an old soldier turned three
// quarters to the left and looking down, bald with curls left at the back, a heavy scowl, a patch over the
// near eye on a strap, a scar through brow and cheek, a broken nose, a curling moustache and a beard of
// layered curls with rosettes at the cheek; a cloak over mail, pinned with a brooch.
const L = require('./lib');
const {C} = L;

// shape ids, in painting order (a later shape is inked where it meets an earlier one)
const BG = 1, CLOAK_L = 2, CLOAK_R = 3, MAIL = 4, NECK = 5, HAIR = 6, HEAD = 7, NOSE = 8, EAR = 9,
	BEARD = 10, LIP = 11, MOUST = 12, BROOCH = 13;

const EYE = [88, 125]; // the good (far) eye
const MOUTH = [104, 187];

function base() {
	const cv = new L.Canvas();
	L.fillPoly(cv, [[0, 0], [L.W, 0], [L.W, L.H], [0, L.H]], C.PAPER, BG);
	// the cloak over the shoulders, the mail between
	L.shape(cv, [[-6, 300], [-4, 238], [18, 222], [52, 212], [84, 220], [96, 252], [102, 300]], C.GREEN, CLOAK_L);
	L.shape(cv, [[262, 300], [262, 222], [242, 204], [214, 194], [190, 198], [176, 232], [168, 264], [164, 300]], C.GREEN, CLOAK_R);
	L.shape(cv, [[98, 300], [90, 240], [112, 246], [140, 252], [172, 238], [168, 300]], C.STEEL, MAIL);
	// the neck behind the beard, the curls left at the back of the head, the head, the nose, the ear
	L.shape(cv, [[150, 180], [194, 146], [208, 200], [196, 236], [170, 244], [150, 236]], C.SKIN, NECK);
	L.shape(cv, [[184, 92], [198, 82], [212, 94], [214, 120], [208, 146], [194, 152], [188, 128]], C.GREY, HAIR);
	L.shape(cv, [[130, 24], [154, 22], [176, 30], [194, 46], [204, 68], [207, 94], [204, 118], [198, 140], [190, 160],
		[176, 180], [154, 196], [126, 204], [102, 198], [88, 184], [82, 168], [79, 154], [75, 140], [80, 129], [75, 116],
		[79, 98], [85, 74], [97, 50], [112, 33]], C.SKIN, HEAD);
	L.shape(cv, [[104, 110], [99, 122], [96, 132], [90, 145], [77, 157], [74, 163], [79, 167], [88, 166], [96, 165],
		[106, 163], [110, 154], [108, 138], [107, 120]].map(([x, y]) => [x + (y > 140 ? (y - 140) * 0.12 : 0), y]), C.SKIN, NOSE);
	L.shape(cv, [[172, 116], [182, 112], [190, 120], [192, 136], [188, 150], [180, 156], [173, 150], [170, 132]], C.SKIN, EAR);
	// the beard, the lower lip clear of it, the moustache over the upper lip, the brooch
	L.shape(cv, [[82, 170], [78, 192], [84, 216], [96, 238], [114, 256], [138, 260], [160, 250], [178, 230], [190, 206],
		[194, 180], [188, 156], [178, 150], [164, 160], [148, 172], [130, 178], [112, 178], [96, 174]], C.GREY, BEARD);
	L.ellipse(cv, 105, 193, 13, 5, C.SKIN, LIP);
	L.shape(cv, [[62, 176], [70, 166], [84, 162], [104, 165], [124, 163], [142, 168], [156, 178], [160, 190], [150, 192],
		[134, 187], [118, 186], [104, 185], [88, 186], [74, 190], [60, 188]], C.GREY, MOUST);
	L.ellipse(cv, 100, 240, 7, 6, C.GOLD, BROOCH);
	L.misregister(cv);
	L.outline(cv, [NOSE, LIP, MOUST]);

	// the head: lines round the skull and down the face, crossed in the shade; the hollows dark
	// the skull: lines wrapping round the dome as seen from above (he looks down); the far side of the face:
	// the brow, the socket of the good eye and the cheek, each cut round its own swelling
	const skull = L.ovoid([142, 104], [74, 88], {dir: [0.18, 1, -0.5], gain: 1.2, from: 0.5, t0: 0.12, dents: [
		[176, 100, 18, 22, 0.25], [150, 150, 18, 14, 0.25], [112, 66, 34, 22, -0.3]]});
	const socket = L.ovoid([90, 124], [20, 16], {dir: [0.1, 1, -0.7], gain: 1.3, from: 0.55, t0: 0.12, mask: L.oval(90, 125, 17, 13),
		dents: [[EYE[0], EYE[1] - 4, 12, 6, 0.35]]});
	const cheek = L.ovoid([132, 152], [44, 36], {dir: [1, 0.2, -0.45], gain: 1.2, from: 0.5, t0: 0.12, mask: L.inside([[78, 134],
		[110, 136], [150, 134], [176, 150], [176, 196], [80, 196]]), dents: [[160, 158, 18, 16, 0.3], [86, 144, 9, 8, -0.3],
		[118, 160, 12, 10, 0.25], [140, 142, 10, 6, -0.25]]});
	L.cut(cv, [HEAD], [socket, cheek, skull], {avoid: [[EYE[0] - 9, EYE[1] - 5, 19, 10]]});
	L.cut(cv, [NOSE], [L.ovoid([98, 140], [14, 28], {dir: [0.5, 1, -0.6], gain: 1.3, from: 0.5, s: 3,
		dents: [[100, 162, 10, 5, 0.4], [92, 130, 5, 10, -0.3]]})]);
	L.cut(cv, [EAR], [L.ovoid([181, 134], [11, 22], {dir: [1, -0.2, -0.5], s: 2.8, gain: 1.2, from: 0.4})]);
	L.cut(cv, [NECK], [L.ovoid([170, 200], [30, 50], {dir: [0.3, 1, -0.6], dir2: [1, 1, 0], s: 2.6, s2: 2.4, tone: () => 1})]);
	// the nose: its bridge and the kink where it was broken, the nostril and wing; the fold to the moustache
	L.stroke(cv, [[104, 111], [100, 121], [97, 129], [94, 134], [91, 146], [81, 158]], [1, 1.6, 1.2]);
	L.stroke(cv, [[81, 166], [88, 168], [93, 166]], 1.2);
	L.stroke(cv, [[94, 163], [99, 161], [103, 163]], 1.8);
	L.stroke(cv, [[104, 146], [109, 152], [109, 159], [105, 164]], [1, 1.8, 1]);
	L.stroke(cv, [[112, 152], [118, 160], [122, 168]], [0.6, 1.4, 0.6]);
	// the scowl: brows drawn down to the nose, the furrows between them, the brow's lines
	L.stroke(cv, [[74, 112], [82, 110], [92, 112], [101, 117]], [1.6, 3, 2]);
	L.stroke(cv, [[110, 117], [124, 110], [142, 106], [156, 108]], [2, 3, 1.4]);
	L.stroke(cv, [[103, 100], [104, 108], [103, 114]], [0.6, 1.4, 0.6]);
	L.stroke(cv, [[108, 98], [109, 106], [108, 112]], [0.6, 1.4, 0.6]);
	for (const [y, x0, x1] of [[66, 96, 160], [77, 92, 166], [88, 92, 160]])
		L.stroke(cv, [[x0, y + 6], [(x0 + x1) / 2, y - 2], [x1, y + 4]], [0.4, 1.5, 0.4]);
	// the bags under the good eye, crow's feet
	L.stroke(cv, [[80, 133], [88, 136], [97, 133]], [0.5, 1.3, 0.5]);
	L.stroke(cv, [[82, 138], [89, 140], [95, 138]], [0.4, 1, 0.4]);
	L.stroke(cv, [[76, 122], [72, 120]], 1);
	L.stroke(cv, [[76, 126], [72, 127]], 1);
	// the patch on its strap, over the brow to the far temple and back over the ear
	L.stroke(cv, [[120, 113], [106, 100], [94, 88], [86, 78]], 4.5);
	L.stroke(cv, [[144, 126], [158, 120], [172, 116]], 4.5);
	L.stroke(cv, [[120, 113], [106, 100], [94, 88], [86, 78]], 1, C.STRAP);
	L.stroke(cv, [[144, 126], [158, 120], [172, 116]], 1, C.STRAP);
	L.ellipse(cv, 131, 125, 15, 11.5, C.INK, 0, -0.15);
	L.stroke(cv, [[122, 118], [127, 116], [133, 116]], 1, C.PAPER);
	L.stroke(cv, [[121, 129], [126, 133], [134, 134], [140, 132]], 1, C.STRAP);
	// the scar, through the brow above the patch and down the cheek below it
	L.stroke(cv, [[146, 86], [141, 98], [136, 110]], 3.2);
	L.stroke(cv, [[146, 86], [141, 98], [136, 110]], 1.2, C.PAPER);
	L.stroke(cv, [[138, 140], [142, 148], [146, 158]], 3);
	L.stroke(cv, [[138, 140], [142, 148], [146, 158]], 1, C.PAPER);
	// the ear's whorl
	L.stroke(cv, [[178, 122], [174, 130], [175, 142], [181, 148]], [0.6, 1.8, 0.6]);
	L.stroke(cv, [[183, 126], [185, 134], [182, 140]], [0.6, 1.4, 0.6]);
	// the curls left at the back: locks and spirals
	L.cut(cv, [HAIR], [L.ovoid([198, 118], [16, 34], {dir: [1, 0.4, -0.4], s: 2.8, gain: 1.2, from: 0.3})]);
	L.spiral(cv, 200, 98, 9, 1.3, -1, 3.6, 1.4);
	L.spiral(cv, 204, 124, 8, 1.2, 1, 0.6, 1.4);
	L.lock(cv, [[188, 104], [196, 120], [198, 140]], 3, 3, [0.4, 1.4, 0.4]);
	// the beard: layered curls, rosettes at the cheek
	const beardTone = L.form([136, 210], [60, 52], 1.3, 0.4);
	L.cut(cv, [BEARD], [L.ovoid([136, 210], [60, 52], {dir: [0.2, 1, -0.5], s: 2.6, tone: (x, y) => 0.45 + beardTone(x, y) * 0.6})]);
	L.locks(cv, [BEARD], {tone: beardTone, len: 28, wid: 13, mid: 122, splay: 0.14, top: 172, step: 0.55, seed: 11});
	for (const [x, y, r, d] of [[170, 158, 7, 1], [160, 168, 6, -1], [176, 172, 6, 1], [150, 178, 5, -1]]) {
		L.disc(cv, x, y, r + 0.5, C.GREY);
		L.spiral(cv, x, y, r, 1.6, d, 0.5, 1.2);
	}
	// the moustache: strands combed out from under the nose, curling at the ends
	const inM = (x, y) => cv.reg(x, y) === MOUST;
	L.lock(cv, [[100, 166], [86, 170], [72, 177], [62, 182]], 5, 3, [0.3, 1, 0.3], inM);
	L.lock(cv, [[108, 166], [126, 169], [144, 177], [158, 186]], 5, 3, [0.3, 1, 0.3], inM);
	L.stroke(cv, [[100, 187], [88, 188], [74, 191], [64, 188]], [1.6, 1.2, 0.6], C.INK, false, inM);
	L.stroke(cv, [[108, 187], [126, 188], [146, 192], [154, 190]], [1.6, 1.4, 0.6], C.INK, false, inM);
	L.spiral(cv, 65, 183, 4.5, 1.1, 1, 0.3, 1);
	L.spiral(cv, 154, 185, 4.5, 1.1, -1, 2.8, 1);
	// the mail and the cloak's folds
	L.mail(cv, [MAIL], L.form([136, 290], [40, 60], 1.2));
	L.cut(cv, [CLOAK_L], [L.ovoid([56, 262], [60, 50], {dir: [0.6, 1, -0.6], gain: 1.2, from: 0.75, t0: 0.1,
		dents: [[74, 270, 10, 40, 0.35], [40, 262, 8, 36, 0.25]]})]);
	L.cut(cv, [CLOAK_R], [L.ovoid([214, 250], [56, 58], {dir: [-0.5, 1, -0.6], gain: 1.3, from: 0.7, t0: 0.1,
		dents: [[196, 256, 10, 46, 0.3], [232, 262, 8, 40, 0.3]]})]);
	L.stroke(cv, [[96, 238], [104, 238]], 1);
	cv.px(98, 237, C.PAPER);
	return cv;
}

// The good eye: open (a heavy lid over it, the iris looking down and to the left, a glint), half, shut.
function eye(cv, state) {
	const [x, y] = EYE;
	if (state === 0) {
		L.ellipse(cv, x, y + 0.5, 7.5, 3.2, C.PAPER, 0, 0.12);
		L.ellipse(cv, x - 2.5, y + 1, 2.6, 2.6, C.INK, 0);
		cv.px(x - 3, y, C.PAPER);
		L.stroke(cv, [[x - 8, y + 1], [x - 4, y - 3], [x + 3, y - 3], [x + 8, y]], [1, 2.6, 1.6]);
		L.stroke(cv, [[x - 7, y + 3], [x - 1, y + 4.5], [x + 6, y + 3]], [0.4, 1.2, 0.4]);
	} else if (state === 1) {
		L.ellipse(cv, x, y + 1.5, 7, 1.8, C.PAPER, 0, 0.12);
		L.ellipse(cv, x - 2.5, y + 2, 2.4, 1.6, C.INK, 0);
		L.stroke(cv, [[x - 8, y + 2], [x - 4, y - 0.5], [x + 3, y - 0.5], [x + 8, y + 1.5]], [1, 2.8, 1.6]);
		L.stroke(cv, [[x - 7, y + 3.5], [x - 1, y + 4.5], [x + 6, y + 3.5]], [0.4, 1.2, 0.4]);
	} else {
		L.ellipse(cv, x, y + 1, 8, 3.5, C.SKIN, 0, 0.12);
		L.stroke(cv, [[x - 8, y + 1], [x - 3, y + 3], [x + 3, y + 3], [x + 8, y + 1]], [1, 2.4, 1.2]);
		L.stroke(cv, [[x - 6, y - 2], [x, y - 2.5], [x + 6, y - 1]], [0.4, 1, 0.4]);
	}
}

// The mouth under the moustache: shut, half open, open (teeth under the moustache).
function mouth(cv, state) {
	const [x, y] = MOUTH;
	if (state === 0) {
		L.stroke(cv, [[x - 13, y - 1], [x, y], [x + 13, y - 1]], [1, 2.2, 1]);
	} else if (state === 1) {
		L.ellipse(cv, x, y, 11, 2.8, C.INK, 0);
		L.stroke(cv, [[x - 7, y - 2], [x + 7, y - 2]], 1, C.PAPER);
	} else {
		L.ellipse(cv, x, y + 1, 12, 5, C.INK, 0);
		L.stroke(cv, [[x - 8, y - 2.5], [x + 8, y - 2.5]], 1.6, C.PAPER);
		for (let k = -6; k <= 6; k += 4) cv.px(x + k, y - 2, C.INK);
	}
	L.stroke(cv, [[x - 7, y + 6], [x, y + 7], [x + 7, y + 6]], [0.4, 1.2, 0.4]);
}

module.exports = {base, eye, mouth, EYE, MOUTH};
