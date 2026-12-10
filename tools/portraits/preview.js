'use strict';
// Previews while drawing: node preview.js <who> <out dir>. Writes <who>_frames.png (every eye and mouth
// frame, 2x), <who>_big.png (open eyes, open mouth, 3x, coloured and uncoloured side by side).
const fs = require('fs');
const path = require('path');
const L = require('./lib');
const who = process.argv[2];
const out = process.argv[3];
const P = require('./' + who);
const t0 = Date.now();
const base = P.base();
const t1 = Date.now();
function frame(e, m) { const cv = base.clone(); P.eye(cv, e); P.mouth(cv, m); return cv; }
// the frames sheet
const sc = 2, pad = 4, fw = L.W * sc, fh = L.H * sc;
const sw = (fw + pad) * 3 + pad, sh = (fh + pad) * 3 + pad;
const sheet = Buffer.alloc(sw * sh * 4, 0xb0);
for (let e = 0; e < 3; e++) for (let m = 0; m < 3; m++) {
	const img = L.rgba(frame(e, m));
	for (let y = 0; y < fh; y++) for (let x = 0; x < fw; x++) {
		const si = ((Math.floor(y / sc) * L.W) + Math.floor(x / sc)) * 4;
		const di = ((pad + e * (fh + pad) + y) * sw + pad + m * (fw + pad) + x) * 4;
		img.copy(sheet, di, si, si + 4);
	}
}
fs.writeFileSync(path.join(out, who + '_frames.png'), L.png(sheet, sw, sh, 1));
// the big one, coloured and not
const f = frame(0, 2);
const a = L.rgba(f, true), b = L.rgba(f, false);
const both = Buffer.alloc(L.W * 2 * L.H * 4);
for (let y = 0; y < L.H; y++) { a.copy(both, y * L.W * 8, y * L.W * 4, (y + 1) * L.W * 4); b.copy(both, y * L.W * 8 + L.W * 4, y * L.W * 4, (y + 1) * L.W * 4); }
fs.writeFileSync(path.join(out, who + '_big.png'), L.png(both, L.W * 2, L.H, 3));
fs.writeFileSync(path.join(out, who + '_1x.png'), L.png(a, L.W, L.H, 1));
// a crop: node preview.js <who> <out> x y w h scale
if (process.argv[4]) {
	const [cx, cy, cw, ch, cs] = process.argv.slice(4, 9).map(Number);
	const c = Buffer.alloc(cw * ch * 4);
	for (let y = 0; y < ch; y++) a.copy(c, y * cw * 4, ((cy + y) * L.W + cx) * 4, ((cy + y) * L.W + cx + cw) * 4);
	fs.writeFileSync(path.join(out, who + '_crop.png'), L.png(c, cw, ch, cs || 4));
}
console.log(who, 'base', t1 - t0, 'ms, total', Date.now() - t0, 'ms');
