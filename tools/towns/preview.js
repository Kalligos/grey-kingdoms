'use strict';
// Previews while drawing: node preview.js <town> <out.png> [zoom] [debug] [x y w h]. "debug" marks the
// streets Rook walks (red), the doors (gold) and the places' tap rects (blue). A crop rect zooms on a part.
const fs = require('fs');
const {quantize, pngIndexed} = require('./wc');
const T = require('./' + process.argv[2]);
const sc = Number(process.argv[4] || 1);
const t0 = Date.now();
const {rgb} = T.render();
const set = (x, y, c) => { x = Math.round(x); y = Math.round(y); if (x >= 0 && y >= 0 && x < T.W && y < T.H) rgb.set(c, (y * T.W + x) * 3); };
const line = (a, b, c) => { const n = Math.ceil(Math.hypot(b[0] - a[0], b[1] - a[1])); for (let k = 0; k <= n; k++) set(a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n, c); };
if (process.argv[5] === 'debug') {
	for (const [a, b] of T.EDGES) line(T.NODES[a], T.NODES[b], [220, 30, 30]);
	for (const p of Object.values(T.PLACES)) {
		const [x, y, w, h] = p.rect;
		line([x, y], [x + w, y], [40, 80, 220]); line([x + w, y], [x + w, y + h], [40, 80, 220]);
		line([x + w, y + h], [x, y + h], [40, 80, 220]); line([x, y + h], [x, y], [40, 80, 220]);
		const d = T.NODES[p.door];
		for (let k = -3; k <= 3; k++) { set(d[0] + k, d[1], [230, 180, 20]); set(d[0], d[1] + k, [230, 180, 20]); }
	}
}
let W = T.W, H = T.H, buf = rgb;
const crop = process.argv.slice(6).map(Number);
if (crop.length === 4) {
	const [cx, cy, cw, ch] = crop;
	buf = Buffer.alloc(cw * ch * 3);
	for (let y = 0; y < ch; y++) rgb.copy(buf, y * cw * 3, ((cy + y) * T.W + cx) * 3, ((cy + y) * T.W + cx + cw) * 3);
	W = cw; H = ch;
}
fs.writeFileSync(process.argv[3], pngIndexed(quantize(buf, 256), W, H, sc));
console.log('wrote', process.argv[3], (Date.now() - t0) + ' ms');
