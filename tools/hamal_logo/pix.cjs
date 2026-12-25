// アイコンの線画（円なし）をドット絵の格子へ（2026-11-30）
//  build(f): 元の 1024px の f 画素 = ドット 1 つ。
//   太い線（しずく・角）: 面積の平均の濃さを、左右を鏡にした大きい方で取り、しきい値で 0/1（左右対称になる）
//   星座の線: 星の中心どうしを 1 ドットの線で結ぶ（Bresenham）
//   星: 半径に合わせたドットの円。opt.stars で置き直せる: [横（左右対称の軸から）, 縦（太い線の一番上から）, 直径]（ドット）
//  返す: { W, H, kind[]（0 なし・1 太い線・2 星座の線・3 星）, id[]（描く順の道筋 0..4・星 10..13）, u[]（道筋の上の位置 0..1）, dots[] }
const fs = require('fs');
const L = __dirname + '/work/';
const SRC = 1024;
const stroke = fs.readFileSync(L + 'stroke.rgba');
const pmap = fs.readFileSync(L + 'pathmap.rgba');
const P = JSON.parse(fs.readFileSync(L + 'paths.json', 'utf8'));
const CX = 511.5;

function build(f, opt = {}) {
  const thr = opt.thr ?? 0.5;
  // 図の範囲（1024 の座標）。左右対称の軸 x=511.5 がドットの境目に来るように、横の始まりを決める
  const x0 = 240, x1 = 784, y0 = 205, y1 = 790;
  const half = Math.ceil((CX - x0) / f);
  const W = half * 2, ox = CX - half * f;
  const H = Math.ceil((y1 - y0) / f), oy = y0;
  const N = W * H;
  // 太い線の濃さ（道筋 1..4 の画素だけ）と、道筋ごとの位置
  const cov = new Float32Array(N), uSum = new Float32Array(N), idVote = Array.from({ length: N }, () => new Float32Array(5));
  for (let j = 0; j < H; j++) for (let i = 0; i < W; i++) {
    const ax = ox + i * f, bx = ax + f, ay = oy + j * f, by = ay + f;
    let c = 0, us = 0, ws = 0;
    for (let y = Math.floor(ay); y < Math.ceil(by); y++) {
      const wy = Math.min(by, y + 1) - Math.max(ay, y);
      if (wy <= 0 || y < 0 || y >= SRC) continue;
      for (let x = Math.floor(ax); x < Math.ceil(bx); x++) {
        const wx = Math.min(bx, x + 1) - Math.max(ax, x);
        if (wx <= 0 || x < 0 || x >= SRC) continue;
        const k = y * SRC + x, id = pmap[k * 4];
        const a = stroke[k * 4 + 3] / 255;
        if (id >= 1 && id <= 4 && a > 0) {
          const w = wx * wy * a;
          c += w;
          idVote[j * W + i][id] += w;
          us += w * ((pmap[k * 4 + 1] << 8) | pmap[k * 4 + 2]) / 65535; ws += w;
        }
      }
    }
    cov[j * W + i] = c / (f * f);
    uSum[j * W + i] = ws > 0 ? us / ws : 0;
  }
  const kind = new Uint8Array(N), id = new Uint8Array(N).fill(255), u = new Float32Array(N);
  const mirrorId = [0, 2, 1, 4, 3];
  for (let j = 0; j < H; j++) for (let i = 0; i < W; i++) {
    const k = j * W + i, m = j * W + (W - 1 - i);
    const c = Math.max(cov[k], cov[m]);
    if (c < thr) continue;
    kind[k] = 1;
    // 道筋: 自分の票が無ければ（線の交わりで欠けた所）、鏡の側の票を左右入れ替えて使う
    let best = -1, bw = 0;
    for (let q = 1; q <= 4; q++) if (idVote[k][q] > bw) { bw = idVote[k][q]; best = q; }
    if (best < 0) {
      for (let q = 1; q <= 4; q++) if (idVote[m][q] > bw) { bw = idVote[m][q]; best = mirrorId[q]; }
      u[k] = uSum[m];
    } else u[k] = uSum[k];
    id[k] = best;
  }
  // 片付け: 太い線の、つながりの無い1ドットを消し、四方を囲まれた穴を埋める
  const at = (i, j) => (i >= 0 && j >= 0 && i < W && j < H ? kind[j * W + i] === 1 : false);
  for (let pass = 0; pass < 2; pass++) {
    for (let j = 0; j < H; j++) for (let i = 0; i < W; i++) {
      const k = j * W + i;
      let n8 = 0;
      for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) if ((dx || dy) && at(i + dx, j + dy)) n8++;
      if (kind[k] === 1 && n8 <= 1) { kind[k] = 0; id[k] = 255; }
      if (kind[k] === 0 && at(i - 1, j) && at(i + 1, j) && at(i, j - 1) && at(i, j + 1)) {
        kind[k] = 1; id[k] = id[(j - 1) * W + i]; u[k] = u[(j - 1) * W + i];
      }
    }
  }
  // 星: 直径 d（元の半径から）。奇数なら中心をドットの真ん中、偶数ならドットの角に
  const toG = (x, y) => [(x - ox) / f, (y - oy) / f];
  const top = Math.floor(kind.indexOf(1) / W);
  const dots = opt.stars ? opt.stars.map(([x, y, dia], d) => ({ gx: W / 2 + x, gy: top + y, dia, d })) : P.dots.map(([x, y, r], d) => {
    const dia = (opt.dia && opt.dia[d]) || Math.max(2, Math.round((2 * r) / f));
    let [gx, gy] = toG(x, y);
    if (dia % 2) { gx = Math.floor(gx) + 0.5; gy = Math.floor(gy) + 0.5; } else { gx = Math.round(gx); gy = Math.round(gy); }
    return { gx, gy, dia, d };
  });
  const dotCells = [];
  // 星が太い線に触れる時は、1 ドットの隙間ができるまで上へずらす（元の絵では星としずくの間に小さな隙間がある）
  const discOf = (dt) => {
    const R = dt.dia / 2, tol = dt.dia <= 3 ? 0.25 : 0.12, out = [];
    for (let j = Math.floor(dt.gy - R - 1); j <= dt.gy + R + 1; j++) for (let i = Math.floor(dt.gx - R - 1); i <= dt.gx + R + 1; i++)
      if (i >= 0 && j >= 0 && i < W && j < H && Math.hypot(i + 0.5 - dt.gx, j + 0.5 - dt.gy) <= R + tol) out.push([i, j]);
    return out;
  };
  const touches = (dt) => discOf(dt).some(([i, j]) => { for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) { const x = i + dx, y = j + dy; if (x >= 0 && y >= 0 && x < W && y < H && kind[y * W + x] === 1) return true; } return false; });
  for (const dt of dots) { const sh = opt.dotShift && opt.dotShift[dt.d]; if (sh) { dt.gx += sh[0]; dt.gy += sh[1]; } }
  for (const dt of dots) for (let n = 0; n < 2 && touches(dt); n++) dt.gy -= 1;
  for (const dt of dots) {
    const R = dt.dia / 2, tol = dt.dia <= 3 ? 0.25 : 0.12;
    for (let j = Math.floor(dt.gy - R - 1); j <= dt.gy + R + 1; j++) for (let i = Math.floor(dt.gx - R - 1); i <= dt.gx + R + 1; i++) {
      if (i < 0 || j < 0 || i >= W || j >= H) continue;
      // 角を削った丸: ドットの中心からの距離
      const dx = i + 0.5 - dt.gx, dy = j + 0.5 - dt.gy;
      if (Math.hypot(dx, dy) <= R + tol) { const k = j * W + i; kind[k] = 3; id[k] = 10 + dt.d; u[k] = 0; dotCells.push(k); }
    }
  }
  // 星座の線（星の中心どうし、1ドット）
  const lineCells = [];
  let run = 0;
  const segLen = [];
  for (let s = 0; s < 3; s++) segLen.push(Math.hypot(dots[s + 1].gx - dots[s].gx, dots[s + 1].gy - dots[s].gy));
  const total = segLen.reduce((a, b) => a + b, 0);
  for (let s = 0; s < 3; s++) {
    let xA = Math.floor(dots[s].gx), yA = Math.floor(dots[s].gy);
    const xB = Math.floor(dots[s + 1].gx), yB = Math.floor(dots[s + 1].gy);
    const dx = Math.abs(xB - xA), sx = xA < xB ? 1 : -1, dy = -Math.abs(yB - yA), sy = yA < yB ? 1 : -1;
    let err = dx + dy;
    for (;;) {
      const k = yA * W + xA;
      if (kind[k] !== 3) {
        const q = Math.hypot(xA + 0.5 - dots[s].gx, yA + 0.5 - dots[s].gy);
        kind[k] = 2; id[k] = 0; u[k] = Math.min(1, (run + q) / total); lineCells.push(k);
      }
      if (xA === xB && yA === yB) break;
      const e2 = 2 * err;
      if (e2 >= dy) { err += dy; xA += sx; }
      if (e2 <= dx) { err += dx; yA += sy; }
    }
    run += segLen[s];
  }
  // 星の u = 線が届く時刻（線の上の位置）
  let acc = 0;
  const dotU = [0];
  for (let s = 0; s < 3; s++) { acc += segLen[s]; dotU.push(acc / total); }
  dots.forEach((dt, d) => (dt.u = dotU[d]));
  return { W, H, f, ox, oy, kind, id, u, dots };
}
exports.build = build;

// 単独で動かした時: 何通りかのドットの大きさを並べた一覧（同じ表示の大きさにそろえる）
if (require.main === module) {
  const { png } = require('./png.cjs');
  const fs2 = require('fs');
  const FS = (process.argv[2] || '6.667,8,10,12').split(',').map(Number);
  const TARGET_H = 460, GAP = 40;
  const builds = FS.map((f) => build(f, f === 8 ? { dotShift: { 3: [1, 0] } } : {}));
  const scales = builds.map((b) => Math.max(1, Math.round(TARGET_H / b.H)));
  const OW = builds.reduce((a, b, k) => a + b.W * scales[k] + GAP, GAP), OH = Math.max(...builds.map((b, k) => b.H * scales[k])) + 2 * GAP;
  const out = Buffer.alloc(OW * OH * 4);
  for (let i = 0; i < OW * OH; i++) { out[i * 4] = 10; out[i * 4 + 1] = 12; out[i * 4 + 2] = 20; out[i * 4 + 3] = 255; }
  let cx = GAP;
  builds.forEach((b, k) => {
    const s = scales[k];
    for (let j = 0; j < b.H; j++) for (let i = 0; i < b.W; i++) {
      const kd = b.kind[j * b.W + i];
      if (!kd) continue;
      const col = kd === 3 ? [255, 252, 240] : [246, 241, 228];
      for (let y = 0; y < s; y++) for (let x = 0; x < s; x++) {
        const o = ((GAP + j * s + y) * OW + cx + i * s + x) * 4;
        out[o] = col[0]; out[o + 1] = col[1]; out[o + 2] = col[2];
      }
    }
    console.log('f', b.f, 'grid', b.W + 'x' + b.H, 'scale', s, 'dots', b.dots.map((d) => d.dia).join('/'));
    cx += b.W * s + GAP;
  });
  fs2.writeFileSync(__dirname + '/work/compare_sizes.png', png(out, OW, OH));
}
