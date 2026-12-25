// ロゴの出だし・ドット絵版（試作 2026-11-30 第2版）
//  画面全体を 320x180 のドットで描き、6 倍（最近傍）で 1920x1080 にする。円の背景は無し。
//  台本:
//   0.00〜0.20 背景の星が3段で灯る
//   0.25       最初の星が瞬いて灯る → 0.38〜0.95 星座の線が1ドットずつ伸び、届いた星が順に灯る
//   1.05〜1.75 しずく（頭）を上から左右へ描く／1.40〜2.25 角を付け根から先へ描く（筆先は白く光り、少しずつ冷める）
//   2.28       描き終わり: 線が白く光る→戻る、青い光の輪（ドットの段階）、きらめき
//   2.60〜3.15 光の帯が斜めに通る（30コマ/秒の段で動く）
//   3.95〜4.55 5段で暗転（ドット絵のゲームのような段階のフェード）／全体 4.8 秒
//  使い方: node render_px.cjs [--still=t1,t2,...] [--flat]   （still は確認用の一覧 PNG）
const fs = require('fs');
const { build } = require('./pix.cjs');
const { png } = require('./png.cjs');
const ARGS = Object.fromEntries(process.argv.slice(2).map((a) => { const [k, v] = a.replace(/^--/, '').split('='); return [k, v ?? '1']; }));
const F = Number(ARGS.f || 8);
const TEXT = !ARGS.notext; // 描き終わった後に「HAMAL」を出す（第3版）
const SCALE = 6, CW = 320, CH = 180, FPS = 60, DUR = TEXT ? 5.3 : 4.8;
// おひつじ座の本物の並び（2026-12-25 ユーザーの決定。前は元のアイコンの星の位置で、一番大きい星が端にあった）。
//  左上から おひつじ座41番星・ハマル（一番明るい星。曲がり角）・シェラタン・メサルティム。赤経・赤緯から、北を上・東を左にして、
//  元のアイコンの線の向きに合わせて約8度回した位置。大きさは明るさの順。
const STARS = [[-29, -8, 4], [-1, 8, 6], [6.5, 16.5, 5], [7.5, 22.5, 3]];
const B = build(F, F === 8 ? { stars: STARS } : {});
const T = {
  bg: [0.04, 0.11, 0.18], starA: 0.25, line0: 0.38, line1: 0.95,
  drop0: 1.05, drop1: 1.75, loop0: 1.4, loop1: 2.25, done: 2.28,
  shine0: 2.6, shine1: 3.15, twinkle: 3.45, fade: [3.95, 4.07, 4.19, 4.31, 4.43],
};
if (TEXT) Object.assign(T, { text0: 2.62, textStep: 0.075, textWipe: 4 / 60, shine0: 3.15, shine1: 3.75, twinkle: 3.95, fade: [4.45, 4.57, 4.69, 4.81, 4.93] });
// ドットの文字（# = ドット）。a: 高さ9・線2ドット／b: 高さ7・線1ドット
const FONTS = {
  a: { gap: 3, H: ['##....##', '##....##', '##....##', '##....##', '########', '########', '##....##', '##....##', '##....##'],
    A: ['..####..', '.######.', '###..###', '##....##', '##....##', '########', '########', '##....##', '##....##'],
    M: ['##......##', '###....###', '####..####', '##.####.##', '##..##..##', '##......##', '##......##', '##......##', '##......##'],
    L: ['##.....', '##.....', '##.....', '##.....', '##.....', '##.....', '##.....', '#######', '#######'] },
  b: { gap: 4, H: ['#...#', '#...#', '#...#', '#####', '#...#', '#...#', '#...#'],
    A: ['.###.', '#...#', '#...#', '#####', '#...#', '#...#', '#...#'],
    M: ['#...#', '##.##', '#.#.#', '#.#.#', '#...#', '#...#', '#...#'],
    L: ['#....', '#....', '#....', '#....', '#....', '#....', '#####'] },
};
const FONT = FONTS[ARGS.font || 'a'];
const WORD = 'HAMAL', TEXT_GAP = Number(ARGS.textgap || 10);
const hex = (h) => [parseInt(h.slice(1, 3), 16), parseInt(h.slice(3, 5), 16), parseInt(h.slice(5, 7), 16)];
const C = {
  bg: hex('#05070f'), dim: hex('#18203a'), mid: hex('#34446c'), bright: hex('#8ea6dc'),
  cream: hex('#f6f1e4'), shade: hex('#d6c8aa'), hi: hex('#fffbef'), white: hex('#ffffff'), warm: hex('#fff1c4'),
  dot: hex('#fffaf0'), arm: hex('#bcd4ff'), armDim: hex('#5f7bb8'),
  glow1: hex('#2d4a7c'), glow2: hex('#1a2a48'), glow3: hex('#1d3157'), glow4: hex('#121c33'), glow5: hex('#142240'),
};
const smooth = (x) => { x = Math.max(0, Math.min(1, x)); return x * x * (3 - 2 * x); };
const clamp01 = (x) => Math.max(0, Math.min(1, x));

// 図の置き場所。縦はドットの範囲の中心を画面の中心へ。横は左右対称の本体（しずくと角＝太い線）の中心線を画面の中心へ
//  （左上へ飛び出す星座を範囲に入れると、本体と HAMAL の文字が右へ 3 ドットずれて見える。2026-12-07 に直した）
//  範囲は太い線から決める（左と上は、左上の星の分だけ広い）。星の位置を変えても、本体・文字・背景の星は動かない
let maxI = -1, maxJ = -1, bodyMinI = 1e9, bodyMinJ = 1e9;
for (let j = 0; j < B.H; j++) for (let i = 0; i < B.W; i++) if (B.kind[j * B.W + i] === 1) {
  bodyMinI = Math.min(bodyMinI, i); maxI = Math.max(maxI, i); bodyMinJ = Math.min(bodyMinJ, j); maxJ = Math.max(maxJ, j);
}
const bodyMaxI = maxI, minI = bodyMinI - 5, minJ = bodyMinJ - 8;
const textH = TEXT ? FONT.H.length : 0;
const groupH = (maxJ - minJ + 1) + (TEXT ? TEXT_GAP + textH : 0);
const OX = Math.round(CW / 2 - (bodyMinI + bodyMaxI + 1) / 2), OY = Math.round((CH - groupH) / 2) - minJ;
// 文字のドット（字ごとに、上からの段 row を持つ）
const textCells = [];
let textX0 = 0, textW = 0;
if (TEXT) {
  const glyphs = [...WORD].map((ch) => FONT[ch]);
  textW = glyphs.reduce((a, g) => a + g[0].length, 0) + FONT.gap * (glyphs.length - 1);
  textX0 = Math.round(CW / 2 - textW / 2);
  let gx = textX0;
  const ty = OY + maxJ + 1 + TEXT_GAP;
  glyphs.forEach((g, li) => {
    g.forEach((row, r) => [...row].forEach((ch, c) => { if (ch === '#') textCells.push({ x: gx + c, y: ty + r, li, row: r }); }));
    gx += g[0].length + FONT.gap;
  });
}
const textTop = OY + maxJ + 1 + TEXT_GAP;
const cells = [];
for (let j = 0; j < B.H; j++) for (let i = 0; i < B.W; i++) {
  const k = j * B.W + i;
  if (!B.kind[k]) continue;
  const below = j + 1 < B.H ? B.kind[(j + 1) * B.W + i] : 0;
  cells.push({ x: OX + i, y: OY + j, kind: B.kind[k], id: B.id[k], u: B.u[k], edgeBottom: !below });
}
const strokeSet = new Set(cells.map((c) => c.y * CW + c.x));
// 光の輪のドット（線から1〜2ドット離れた所）
const halo1 = [], halo2 = [];
for (let y = 0; y < CH; y++) for (let x = 0; x < CW; x++) {
  if (strokeSet.has(y * CW + x)) continue;
  let d = 9;
  for (let dy = -2; dy <= 2; dy++) for (let dx = -2; dx <= 2; dx++) if (strokeSet.has((y + dy) * CW + x + dx)) d = Math.min(d, Math.max(Math.abs(dx), Math.abs(dy)));
  if (d === 1) halo1.push([x, y]); else if (d === 2) halo2.push([x, y]);
}
// 星（星座の点）
const dots = B.dots.map((d) => ({ ...d, cx: OX + d.gx, cy: OY + d.gy, t: d.d === 0 ? T.starA : T.line0 + d.u * (T.line1 - T.line0) }));
const MAIN = dots.reduce((a, d) => (d.dia > a.dia ? d : a)); // 一番大きい星
fs.mkdirSync(__dirname + '/work', { recursive: true });
fs.writeFileSync(__dirname + '/work/timeline.json', JSON.stringify({ T, dots: dots.map((d) => d.t), main: MAIN.d, DUR }, null, 1));
// 背景の星（図の周りは空ける）
let seed = 7;
const rnd = () => { seed = (seed * 1103515245 + 12345) & 0x7fffffff; return seed / 0x7fffffff; };
const bgStars = [];
while (bgStars.length < 70) {
  const x = Math.floor(rnd() * CW), y = Math.floor(rnd() * CH);
  if (x > OX + minI - 8 && x < OX + maxI + 8 && y > OY + minJ - 8 && y < OY + maxJ + 8) continue;
  if (TEXT && x > textX0 - 8 && x < textX0 + textW + 8 && y > textTop - 6 && y < textTop + textH + 6) continue;
  const r = rnd();
  bgStars.push({ x, y, lv: r < 0.68 ? 0 : r < 0.94 ? 1 : 2, ph: rnd() * 6.28, sp: 1.5 + rnd() * 2.5, step: Math.floor(rnd() * 3) });
}
// 描き終わりのきらめきの場所（角の先・しずくの先・最初の星・一番大きい星）
function farthest(id, which) {
  let best = null;
  for (const c of cells) if (c.id === id && (!best || (which === 'max' ? c.u > best.u : c.u < best.u))) best = c;
  return best;
}
const tipL = farthest(3, 'max'), tipR = farthest(4, 'max'), bottom = farthest(1, 'max');
const burst = [
  { x: tipL.x, y: tipL.y, t: T.done + 0.02 }, { x: tipR.x, y: tipR.y, t: T.done + 0.06 },
  { x: bottom.x, y: bottom.y + 1, t: T.done + 0.1 }, { x: Math.floor(dots[0].cx), y: Math.floor(dots[0].cy), t: T.done + 0.04, inner: Math.ceil(dots[0].dia / 2), even: dots[0].dia % 2 === 0 },
  { x: Math.floor(MAIN.cx), y: Math.floor(MAIN.cy), t: T.done + 0.08, inner: Math.ceil(MAIN.dia / 2), even: MAIN.dia % 2 === 0 },
];

function frame(t) {
  const img = new Uint8Array(CW * CH * 3);
  for (let i = 0; i < CW * CH; i++) { img[i * 3] = C.bg[0]; img[i * 3 + 1] = C.bg[1]; img[i * 3 + 2] = C.bg[2]; }
  const put = (x, y, col) => { if (x < 0 || y < 0 || x >= CW || y >= CH) return; const o = (y * CW + x) * 3; img[o] = col[0]; img[o + 1] = col[1]; img[o + 2] = col[2]; };
  const t30 = Math.floor(t * 30) / 30; // 30コマ/秒の段
  // 背景の星（3段で灯る・ゆっくり瞬く）
  for (const s of bgStars) {
    if (t < T.bg[s.step]) continue;
    const tw = Math.sin(t30 * s.sp + s.ph);
    let lv = s.lv;
    if (lv === 2 && tw < -0.6) lv = 1;
    if (lv === 1 && tw > 0.85) lv = 2;
    if (lv === 0 && tw < -0.8) continue;
    put(s.x, s.y, [C.dim, C.mid, C.bright][lv]);
    if (lv === 2 && tw > 0.5) { for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) put(s.x + dx, s.y + dy, C.dim); }
  }
  // 描き終わりの光の輪（段階で薄れる・外側は市松の網）
  const ad = t - T.done;
  if (ad >= 0 && ad < 0.62) {
    let c1 = null, c2 = null;
    if (ad < 0.15) { c1 = C.glow1; c2 = C.glow2; } else if (ad < 0.35) { c1 = C.glow3; c2 = C.glow4; } else { c1 = C.glow5; c2 = null; }
    for (const [x, y] of halo1) if (ad < 0.35 || (x + y) % 2 === 0) put(x, y, c1);
    if (c2) for (const [x, y] of halo2) if ((x + y) % 2 === 0) put(x, y, c2);
  }
  // 線
  const prog = (t0, t1, tt) => smooth((tt - t0) / (t1 - t0));
  const lineP = clamp01((t - T.line0) / (T.line1 - T.line0));
  const fronts = {};
  for (const c of cells) {
    if (c.kind === 3) continue;
    let p, pOld1, pOld2;
    if (c.kind === 2) { p = lineP; pOld1 = clamp01((t - 0.04 - T.line0) / (T.line1 - T.line0)); pOld2 = clamp01((t - 0.1 - T.line0) / (T.line1 - T.line0)); }
    else if (c.id <= 2) { p = prog(T.drop0, T.drop1, t); pOld1 = prog(T.drop0, T.drop1, t - 0.05); pOld2 = prog(T.drop0, T.drop1, t - 0.14); }
    else { p = prog(T.loop0, T.loop1, t); pOld1 = prog(T.loop0, T.loop1, t - 0.05); pOld2 = prog(T.loop0, T.loop1, t - 0.14); }
    if (c.u > p || p <= 0) continue;
    let col = !ARGS.shade || !c.edgeBottom || c.kind === 2 ? C.cream : C.shade;
    if (c.u > pOld1) col = C.white; else if (c.u > pOld2) col = C.warm;
    if (p < 1 && (!fronts[c.id] || c.u > fronts[c.id].u)) fronts[c.id] = c;
    put(c.x, c.y, col);
  }
  // 星（瞬いて灯る）
  for (const d of dots) {
    const a = t - d.t;
    if (a < 0) continue;
    const R = d.dia / 2;
    const xs = [], ys = [];
    const ci = Math.floor(d.cx), cj = Math.floor(d.cy);
    const inDot = [];
    for (const c of cells) if (c.kind === 3 && c.id === 10 + d.d) inDot.push(c);
    let body = C.dot;
    if (a < 2 / 60) { put(ci, cj, C.white); continue; }
    if (a < 4 / 60) { put(ci, cj, C.white); for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) put(ci + dx, cj + dy, C.white); continue; }
    if (a < 10 / 60) body = C.white; else if (a < 18 / 60) body = C.warm;
    for (const c of inDot) put(c.x, c.y, body);
    // 腕（十字の光）: 伸びて縮む
    const armLen = a < 8 / 60 ? Math.ceil(R) + 3 : a < 14 / 60 ? Math.ceil(R) + 2 : a < 20 / 60 ? Math.ceil(R) + 1 : 0;
    const x0 = d.dia % 2 ? ci : ci, y0 = d.dia % 2 ? cj : cj;
    for (let k = Math.ceil(R); k <= armLen; k++) {
      const col = k >= armLen - 1 ? C.armDim : C.arm;
      put(x0 + k, y0, col); put(x0 - k - (d.dia % 2 ? 0 : 1), y0, col); put(x0, y0 + k, col); put(x0, y0 - k - (d.dia % 2 ? 0 : 1), col);
    }
    if (a >= 6 / 60 && a < 16 / 60) { const q = Math.ceil(R); for (const [dx, dy] of [[q, q], [-q - 1, q], [q, -q - 1], [-q - 1, -q - 1]]) put(x0 + dx, y0 + dy, C.armDim); }
  }
  // 筆先のきらめき（描いている間、先頭の周りに小さな十字。15コマ/秒で明滅）
  const blink = Math.floor(t * 15) % 2;
  for (const id in fronts) {
    const c = fronts[id];
    put(c.x, c.y, C.white);
    const arm = blink ? C.arm : C.armDim;
    put(c.x + 1, c.y, arm); put(c.x - 1, c.y, arm); put(c.x, c.y + 1, arm); put(c.x, c.y - 1, arm);
    if (blink) { put(c.x + 2, c.y, C.armDim); put(c.x - 2, c.y, C.armDim); put(c.x, c.y + 2, C.armDim); put(c.x, c.y - 2, C.armDim); }
  }
  // 描き終わり: 線が白→明るい→元へ（段で）
  if (ad >= 0 && ad < 9 / 60) {
    const col = ad < 3 / 60 ? C.white : C.hi;
    for (const c of cells) put(c.x, c.y, col);
  }
  // きらめき（十字が 1→3→5→3→1 と伸び縮み）
  // inner: 星の上なら、星の外から腕を出す（星そのものは白く光らせるだけ）。even: 直径が偶数の星（中心がドットの角）
  const sparkle = (x, y, a, inner = 0, even = false) => {
    if (a < 0 || a > 0.34) return;
    const L = [0, 1, 2, 3, 2, 1, 0][Math.min(6, Math.floor(a / 0.05))];
    if (!inner) put(x, y, C.white);
    const lo = even ? 1 : 0;
    for (let k = 1; k <= L; k++) {
      const col = k === L ? C.armDim : C.arm, r = inner + k;
      put(x + r - lo, y, col); put(x - r, y, col); put(x, y + r - lo, col); put(x, y - r, col);
    }
    if (L >= 2 && !inner) for (const [dx, dy] of [[1, 1], [-1, 1], [1, -1], [-1, -1]]) put(x + dx, y + dy, C.armDim);
  };
  for (const b of burst) sparkle(b.x, b.y, t - b.t, b.inner || 0, b.even || false);
  // 文字: 1字ずつ、上から下へ現れる（新しい段は白→あたたかい色→クリーム色）
  if (TEXT) {
    for (const c of textCells) {
      const t0 = T.text0 + c.li * T.textStep;
      const revealAt = t0 + T.textWipe * (c.row / textH);
      if (t < revealAt) continue;
      const age = t - revealAt;
      put(c.x, c.y, age < 0.05 ? C.white : age < 0.14 ? C.warm : C.cream);
    }
  }
  // 光の帯（斜め・30コマ/秒の段）
  if (t >= T.shine0 && t < T.shine1) {
    const p = (t30 - T.shine0) / (T.shine1 - T.shine0);
    const lo = OX + minI + OY + minJ - 6, hi = TEXT ? Math.max(OX + maxI + OY + maxJ, textX0 + textW + textTop + textH) + 6 : OX + maxI + OY + maxJ + 6;
    const s = lo + (hi - lo) * p;
    for (const c of TEXT ? cells.concat(textCells) : cells) {
      const d = Math.abs(c.x + c.y - s);
      if (d < 1.5) put(c.x, c.y, C.white); else if (d < 3.5) put(c.x, c.y, C.hi);
    }
  }
  // 一番大きい星の瞬き
  { const at = (t - T.twinkle) * 0.8; sparkle(Math.floor(MAIN.cx), Math.floor(MAIN.cy), at, Math.ceil(MAIN.dia / 2), MAIN.dia % 2 === 0);
    if (at >= 0.05 && at < 0.25) for (const c of cells) if (c.kind === 3 && c.id === 10 + MAIN.d) put(c.x, c.y, C.white); }
  // 段階の暗転
  let lv = 0;
  for (const f of T.fade) if (t >= f) lv++;
  if (lv) {
    const m = Math.max(0, 1 - lv * 0.2);
    for (let i = 0; i < img.length; i++) img[i] = Math.round(img[i] * m);
  }
  return img;
}
function upscale(img) {
  const W = CW * SCALE, out = Buffer.alloc(W * CH * SCALE * 3);
  const row = Buffer.alloc(W * 3);
  for (let y = 0; y < CH; y++) {
    for (let x = 0; x < CW; x++) for (let s = 0; s < SCALE; s++) { const o = (x * SCALE + s) * 3, i = (y * CW + x) * 3; row[o] = img[i]; row[o + 1] = img[i + 1]; row[o + 2] = img[i + 2]; }
    for (let s = 0; s < SCALE; s++) row.copy(out, (y * SCALE + s) * W * 3);
  }
  return out;
}

// 光の帯が通る範囲（x+y の値、frame() と同じ）
const SHINE_LO = OX + minI + OY + minJ - 6;
const SHINE_HI = TEXT ? Math.max(OX + maxI + OY + maxJ, textX0 + textW + textTop + textH) + 6 : OX + maxI + OY + maxJ + 6;

if (ARGS.export) {
  // ゲームが読むデータ（src/bossmaker/logo_intro/rbm_logo_intro.gd）。reference_md5 は暗転前の何コマかの画素（RGB）の md5 で、
  // ゲーム側の描画がこの台本と同じ絵になることをテストで確かめるのに使う
  const out = ARGS.export === '1' ? __dirname + '/../../assets_bossmaker/logo_intro/hamal_logo_intro.json' : ARGS.export;
  const crypto = require('crypto');
  const hexOf = (c) => '#' + c.map((v) => v.toString(16).padStart(2, '0')).join('');
  const REF_T = [0.3, 0.9, 1.4, 2.0, 2.3, 2.45, 2.7, 2.95, 3.4, 4.0];
  const data = {
    version: 1, size: [CW, CH], duration: DUR, T,
    colors: Object.fromEntries(Object.entries(C).map(([k, v]) => [k, hexOf(v)])),
    cells: cells.flatMap((c) => [c.x, c.y, c.kind, c.id]),
    cell_u: cells.map((c) => c.u),
    halo1: halo1.flat(), halo2: halo2.flat(),
    dots: dots.map((d) => ({ ci: Math.floor(d.cx), cj: Math.floor(d.cy), dia: d.dia, t: d.t, cells: cells.filter((c) => c.kind === 3 && c.id === 10 + d.d).flatMap((c) => [c.x, c.y]) })),
    main_dot: MAIN.d,
    bg_stars: bgStars.map((s) => [s.x, s.y, s.lv, s.ph, s.sp, s.step]),
    burst: burst.map((b) => [b.x, b.y, b.t, b.inner || 0, b.even ? 1 : 0]),
    text: { cells: textCells.flatMap((c) => [c.x, c.y, c.li, c.row]), height: textH },
    shine: [SHINE_LO, SHINE_HI],
    reference_md5: Object.fromEntries(REF_T.map((t) => [String(t), crypto.createHash('md5').update(frame(t)).digest('hex')])),
  };
  fs.mkdirSync(require('path').dirname(out), { recursive: true });
  fs.writeFileSync(out, JSON.stringify(data));
  console.error('export', out, 'cells', cells.length, 'text', textCells.length, 'halo', halo1.length + halo2.length, 'stars', bgStars.length);
} else if (ARGS.raw) {
  // 照合用: 時刻ごとの 320x180 の画素（RGB、暗転も掛けたもの）を work/raw_<t>.rgb へ
  for (const tt of ARGS.raw.split(',').map(Number)) fs.writeFileSync(__dirname + `/work/raw_${tt.toFixed(4)}.rgb`, frame(tt));
} else if (ARGS.zoom) {
  // 確認用: 図の周りだけを 8 倍で（時刻を並べる）
  const ts = ARGS.zoom.split(',').map(Number), S = 8, M = 6;
  const x0 = OX + minI - M, y0 = OY + minJ - M, w = maxI - minI + 1 + 2 * M, h = maxJ - minJ + 1 + 2 * M + (TEXT ? TEXT_GAP + textH : 0);
  const W = w * S * ts.length + (ts.length - 1) * 8, H = h * S;
  const out = Buffer.alloc(W * H * 4);
  ts.forEach((tt, n) => {
    const img = frame(tt), bx = n * (w * S + 8);
    for (let y = 0; y < h * S; y++) for (let x = 0; x < w * S; x++) {
      const i = ((y0 + (y / S | 0)) * CW + x0 + (x / S | 0)) * 3, o = (y * W + bx + x) * 4;
      out[o] = img[i]; out[o + 1] = img[i + 1]; out[o + 2] = img[i + 2]; out[o + 3] = 255;
    }
  });
  fs.writeFileSync(__dirname + '/work/' + (ARGS.out || 'zoom.png'), png(out, W, H));
  console.error('zoom', ts.join(','), w + 'x' + h);
} else if (ARGS.still) {
  // 確認用: 指定の時刻を 3 倍（960x540）で並べた一覧
  const ts = ARGS.still.split(',').map(Number);
  const S = 3, cols = Math.min(3, ts.length), rows = Math.ceil(ts.length / cols);
  const W = CW * S * cols, H = CH * S * rows;
  const out = Buffer.alloc(W * H * 4);
  ts.forEach((tt, n) => {
    const img = frame(tt), bx = (n % cols) * CW * S, by = Math.floor(n / cols) * CH * S;
    for (let y = 0; y < CH * S; y++) for (let x = 0; x < CW * S; x++) {
      const i = ((y / S | 0) * CW + (x / S | 0)) * 3, o = ((by + y) * W + bx + x) * 4;
      out[o] = img[i]; out[o + 1] = img[i + 1]; out[o + 2] = img[i + 2]; out[o + 3] = 255;
      if (x === 0 || y === 0) { out[o] = 80; out[o + 1] = 80; out[o + 2] = 80; }
    }
  });
  const name = ARGS.out || 'stills.png';
  fs.writeFileSync(__dirname + '/work/' + name, png(out, W, H));
  console.error('stills', ts.join(','), '->', name, 'dots at', dots.map((d) => d.t.toFixed(3)).join('/'), 'origin', OX, OY);
} else {
  const N = Math.round(DUR * FPS);
  for (let n = 0; n < N; n++) process.stdout.write(upscale(frame(n / FPS)));
  console.error('frames', N, 'dots at', dots.map((d) => d.t.toFixed(3)).join('/'));
}
