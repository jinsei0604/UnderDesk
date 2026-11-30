// アイコンを部品に分ける（1024px。元: hamal_icon_source.png、出力: work/）:
//  circle.rgba … 線を取り除いた青い円（線の下は周りの色で埋める）
//  stroke.rgba … クリーム色の線（不透明度 = 線の濃さ）
//  pathmap.rgba … 線の画素ごとに、どの線か（R）と線のどこか（G,B = 0..65535）
//  paths.json … 線の道筋（描く時の筆先に使う）
const fs = require('fs');
const W = 1024, H = 1024;
const { readPng } = require('./png.cjs');
const WORK = __dirname + '/work/';
fs.mkdirSync(WORK, { recursive: true });
const icon = readPng(__dirname + '/hamal_icon_source.png');
if (icon.w !== W || icon.h !== H) throw new Error('元のアイコンは 1024x1024');
const src = icon.px;
const CREAM = [246, 241, 228];
const N = W * H;

// 1) 線のある所（赤が背景より明るい）と、確かな背景
const hasStroke = new Uint8Array(N);
for (let i = 0; i < N; i++) {
  const px_ = i % W, py_ = (i / W) | 0;
  if (src[i * 4 + 3] > 0 && src[i * 4] > 104 && Math.hypot(px_ - 511.5, py_ - 511.5) < 470) hasStroke[i] = 1;
}
const unknown = new Uint8Array(N);
for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
  let s = 0;
  for (let dy = -2; dy <= 2 && !s; dy++) for (let dx = -2; dx <= 2; dx++) {
    const xx = x + dx, yy = y + dy;
    if (xx >= 0 && yy >= 0 && xx < W && yy < H && hasStroke[yy * W + xx]) { s = 1; break; }
  }
  unknown[y * W + x] = s;
}
// 2) 線の下の背景を周りから埋める（拡散）
const bg = new Float32Array(N * 3);
for (let i = 0; i < N; i++) for (let c = 0; c < 3; c++) bg[i * 3 + c] = src[i * 4 + c];
// 初期値: 円の平均の青
for (let i = 0; i < N; i++) if (unknown[i]) { bg[i * 3] = 60; bg[i * 3 + 1] = 95; bg[i * 3 + 2] = 145; }
const idx = [];
for (let i = 0; i < N; i++) if (unknown[i]) idx.push(i);
for (let it = 0; it < 600; it++) {
  for (const i of idx) {
    const x = i % W, y = (i / W) | 0;
    let r = 0, g = 0, b = 0, n = 0;
    for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
      const xx = x + dx, yy = y + dy;
      if (xx < 0 || yy < 0 || xx >= W || yy >= H) continue;
      const j = yy * W + xx;
      if (src[j * 4 + 3] < 250) continue;
      r += bg[j * 3]; g += bg[j * 3 + 1]; b += bg[j * 3 + 2]; n++;
    }
    if (n) { bg[i * 3] = r / n; bg[i * 3 + 1] = g / n; bg[i * 3 + 2] = b / n; }
  }
}
// 3) 線の濃さ
const circle = Buffer.alloc(N * 4);
const stroke = Buffer.alloc(N * 4);
const salpha = new Float32Array(N);
for (let i = 0; i < N; i++) {
  const a0 = src[i * 4 + 3];
  let a = 0;
  if (unknown[i] && a0 > 0) {
    let num = 0, den = 0;
    for (let c = 0; c < 3; c++) {
      const d = CREAM[c] - bg[i * 3 + c];
      num += (src[i * 4 + c] - bg[i * 3 + c]) * d; den += d * d;
    }
    a = Math.max(0, Math.min(1, num / Math.max(den, 1)));
  }
  salpha[i] = a;
  for (let c = 0; c < 3; c++) circle[i * 4 + c] = Math.round(Math.max(0, Math.min(255, bg[i * 3 + c])));
  circle[i * 4 + 3] = a0;
  stroke[i * 4] = CREAM[0]; stroke[i * 4 + 1] = CREAM[1]; stroke[i * 4 + 2] = CREAM[2];
  stroke[i * 4 + 3] = Math.round(a * a0);
}
// 4) 線の道筋（中心線のおおよそ）。描く向きの順に並べる
const DOTS = [[273, 240, 20], [491, 433, 15], [525, 426, 16], [559, 481, 25]];
const paths = {
  line: [[273, 240], [491, 433], [525, 426], [559, 481]],
  drop_l: [[512, 508], [480, 510], [452, 521], [430, 547], [419, 588], [419, 632], [429, 680], [460, 724], [512, 760]],
  drop_r: [[512, 508], [544, 510], [572, 521], [594, 547], [605, 588], [605, 632], [595, 680], [564, 724], [512, 760]],
  loop_l: [[440, 520], [400, 511], [352, 492], [316, 456], [302, 412], [303, 368], [318, 330], [347, 302], [386, 291], [421, 300], [440, 320], [446, 340]],
  loop_r: [[583, 520], [624, 511], [672, 492], [708, 456], [722, 412], [721, 368], [706, 330], [677, 302], [638, 291], [603, 300], [584, 320], [578, 340]],
};
const order = ['line', 'drop_l', 'drop_r', 'loop_l', 'loop_r'];
// 線分の表（長さ方向の位置つき）
const segs = [];
const lens = {};
for (let pi = 0; pi < order.length; pi++) {
  const pts = paths[order[pi]];
  let total = 0;
  for (let k = 0; k < pts.length - 1; k++) total += Math.hypot(pts[k + 1][0] - pts[k][0], pts[k + 1][1] - pts[k][1]);
  lens[order[pi]] = total;
  let run = 0;
  for (let k = 0; k < pts.length - 1; k++) {
    const [ax, ay] = pts[k], [bx, by] = pts[k + 1];
    const l = Math.hypot(bx - ax, by - ay);
    segs.push({ pi, ax, ay, bx, by, l, u0: run / total, u1: (run + l) / total });
    run += l;
  }
}
const pathmap = Buffer.alloc(N * 4);
let counts = {};
for (let i = 0; i < N; i++) {
  pathmap[i * 4] = 255; pathmap[i * 4 + 3] = 255;
  if (salpha[i] <= 0.01) continue;
  const x = i % W, y = (i / W) | 0;
  // 点（星）か
  let dot = -1;
  for (let d = 0; d < DOTS.length; d++) if (Math.hypot(x - DOTS[d][0], y - DOTS[d][1]) <= DOTS[d][2]) dot = d;
  let id, u;
  if (dot >= 0) { id = 10 + dot; u = 0; }
  else {
    // 星座の線は細い（中心から 4.5px 以内だけ）。太い線（しずく・角）と交わる所で、太い線のかけらが先に出ないように
    let best = 1e9, bu = 0, bp = 0, lineD = 1e9, lineU = 0;
    for (const s of segs) {
      const dx = s.bx - s.ax, dy = s.by - s.ay;
      let q = ((x - s.ax) * dx + (y - s.ay) * dy) / (s.l * s.l);
      q = Math.max(0, Math.min(1, q));
      const d = Math.hypot(x - (s.ax + dx * q), y - (s.ay + dy * q));
      if (s.pi === 0) { if (d < lineD) { lineD = d; lineU = s.u0 + (s.u1 - s.u0) * q; } continue; }
      if (d < best) { best = d; bu = s.u0 + (s.u1 - s.u0) * q; bp = s.pi; }
    }
    if (lineD <= 4.5 || lineD < best - 6) { id = 0; u = lineU; } else { id = bp; u = bu; }
  }
  counts[id] = (counts[id] || 0) + 1;
  const v = Math.round(u * 65535);
  pathmap[i * 4] = id; pathmap[i * 4 + 1] = v >> 8; pathmap[i * 4 + 2] = v & 255;
}
fs.writeFileSync(WORK + 'circle.rgba', circle);
fs.writeFileSync(WORK + 'stroke.rgba', stroke);
fs.writeFileSync(WORK + 'pathmap.rgba', pathmap);
fs.writeFileSync(WORK + 'paths.json', JSON.stringify({ order, paths, lens, dots: DOTS }, null, 1));
console.log('pixels per path', counts, 'lens', lens);
