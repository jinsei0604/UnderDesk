// アプリのアイコン（タスクバー・exe）を作る（2026-11-30）
//  入力: hamal_icon_source.png（ユーザーのアイコン、1024x1024）
//  出力: assets_bossmaker/app_icon/app_icon.ico（16〜256 の 10 サイズ。256 だけ PNG、他は BMP）・app_icon.png（512）・work/preview_sizes_x4.png（確認用）
//  縮小は「明るさを光の量に直して」面積で平均（細いクリーム色の線が細く・暗くならないように）。透明は乗算済みで扱う。
const fs = require('fs');
const zlib = require('zlib');
const SRC_W = 1024;
const src = require('./png.cjs').readPng(__dirname + '/hamal_icon_source.png').px;
const OUT = __dirname + '/../../assets_bossmaker/app_icon/';
fs.mkdirSync(__dirname + '/work', { recursive: true });

const toLin = new Float32Array(256);
for (let i = 0; i < 256; i++) { const c = i / 255; toLin[i] = c <= 0.04045 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4); }
const toSrgb = (l) => { l = Math.max(0, Math.min(1, l)); const c = l <= 0.0031308 ? l * 12.92 : 1.055 * Math.pow(l, 1 / 2.4) - 0.055; return Math.round(c * 255); };

// 乗算済み・光の量の4チャンネル（r,g,b,a）
const lin = new Float32Array(SRC_W * SRC_W * 4);
for (let i = 0; i < SRC_W * SRC_W; i++) {
  const a = src[i * 4 + 3] / 255;
  lin[i * 4] = toLin[src[i * 4]] * a; lin[i * 4 + 1] = toLin[src[i * 4 + 1]] * a; lin[i * 4 + 2] = toLin[src[i * 4 + 2]] * a; lin[i * 4 + 3] = a;
}
// 面積での縮小（1方向ずつ）
function resample1d(buf, w, h, nw, horizontal) {
  const n = horizontal ? nw : w, m = horizontal ? h : nw;
  const out = new Float32Array(n * m * 4);
  const len = horizontal ? w : h, s = len / nw;
  for (let o = 0; o < nw; o++) {
    const x0 = o * s, x1 = (o + 1) * s;
    const taps = [];
    for (let k = Math.floor(x0); k < Math.ceil(x1); k++) { const wgt = Math.min(x1, k + 1) - Math.max(x0, k); if (wgt > 0) taps.push([k, wgt / s]); }
    const other = horizontal ? h : w;
    for (let q = 0; q < other; q++) {
      let r = 0, g = 0, b = 0, a = 0;
      for (const [k, wgt] of taps) {
        const i = horizontal ? (q * w + k) * 4 : (k * w + q) * 4;
        r += buf[i] * wgt; g += buf[i + 1] * wgt; b += buf[i + 2] * wgt; a += buf[i + 3] * wgt;
      }
      const oi = horizontal ? (q * n + o) * 4 : (o * n + q) * 4;
      out[oi] = r; out[oi + 1] = g; out[oi + 2] = b; out[oi + 3] = a;
    }
  }
  return out;
}
function scaled(size) {
  const hz = resample1d(lin, SRC_W, SRC_W, size, true);
  const v = resample1d(hz, size, SRC_W, size, false);
  const out = Buffer.alloc(size * size * 4);
  for (let i = 0; i < size * size; i++) {
    const a = v[i * 4 + 3];
    if (a < 1 / 512) continue;
    out[i * 4] = toSrgb(v[i * 4] / a); out[i * 4 + 1] = toSrgb(v[i * 4 + 1] / a); out[i * 4 + 2] = toSrgb(v[i * 4 + 2] / a);
    out[i * 4 + 3] = Math.round(Math.min(1, a) * 255);
  }
  return out;
}

const crcTable = new Uint32Array(256);
for (let n = 0; n < 256; n++) { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; crcTable[n] = c >>> 0; }
const crc32 = (buf) => { let c = 0xffffffff; for (const b of buf) c = crcTable[(c ^ b) & 255] ^ (c >>> 8); return (c ^ 0xffffffff) >>> 0; };
function chunk(type, data) {
  const len = Buffer.alloc(4); len.writeUInt32BE(data.length);
  const td = Buffer.concat([Buffer.from(type), data]);
  const crc = Buffer.alloc(4); crc.writeUInt32BE(crc32(td));
  return Buffer.concat([len, td, crc]);
}
function png(rgba, w, h) {
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(w, 0); ihdr.writeUInt32BE(h, 4); ihdr[8] = 8; ihdr[9] = 6; ihdr[10] = 0; ihdr[11] = 0; ihdr[12] = 0;
  const raw = Buffer.alloc((w * 4 + 1) * h);
  for (let y = 0; y < h; y++) { raw[y * (w * 4 + 1)] = 0; rgba.copy(raw, y * (w * 4 + 1) + 1, y * w * 4, (y + 1) * w * 4); }
  return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', ihdr), chunk('IDAT', zlib.deflateSync(raw, { level: 9 })), chunk('IEND', Buffer.alloc(0))]);
}
// ICO の中の BMP（32bit BGRA・下から上・AND マスクつき）
function dib(rgba, s) {
  const hdr = Buffer.alloc(40);
  hdr.writeUInt32LE(40, 0); hdr.writeInt32LE(s, 4); hdr.writeInt32LE(s * 2, 8); hdr.writeUInt16LE(1, 12); hdr.writeUInt16LE(32, 14);
  hdr.writeUInt32LE(0, 16); hdr.writeUInt32LE(s * s * 4, 20);
  const px = Buffer.alloc(s * s * 4);
  for (let y = 0; y < s; y++) for (let x = 0; x < s; x++) {
    const si = (y * s + x) * 4, di = ((s - 1 - y) * s + x) * 4;
    px[di] = rgba[si + 2]; px[di + 1] = rgba[si + 1]; px[di + 2] = rgba[si]; px[di + 3] = rgba[si + 3];
  }
  const rowBytes = Math.ceil(s / 32) * 4;
  const mask = Buffer.alloc(rowBytes * s);
  for (let y = 0; y < s; y++) for (let x = 0; x < s; x++) {
    if (rgba[(y * s + x) * 4 + 3] === 0) mask[(s - 1 - y) * rowBytes + (x >> 3)] |= 0x80 >> (x & 7);
  }
  return Buffer.concat([hdr, px, mask]);
}

const SIZES = [16, 20, 24, 32, 40, 48, 64, 96, 128, 256];
const images = SIZES.map((s) => { const rgba = scaled(s); return { s, rgba, data: s >= 256 ? png(rgba, s, s) : dib(rgba, s) }; });
const dir = Buffer.alloc(6 + 16 * images.length);
dir.writeUInt16LE(0, 0); dir.writeUInt16LE(1, 2); dir.writeUInt16LE(images.length, 4);
let off = dir.length;
images.forEach((im, k) => {
  const e = 6 + k * 16;
  dir[e] = im.s >= 256 ? 0 : im.s; dir[e + 1] = im.s >= 256 ? 0 : im.s; dir[e + 2] = 0; dir[e + 3] = 0;
  dir.writeUInt16LE(1, e + 4); dir.writeUInt16LE(32, e + 6); dir.writeUInt32LE(im.data.length, e + 8); dir.writeUInt32LE(off, e + 12);
  off += im.data.length;
});
fs.writeFileSync(OUT + 'app_icon.ico', Buffer.concat([dir, ...images.map((im) => im.data)]));
fs.writeFileSync(OUT + 'app_icon.png', png(scaled(512), 512, 512));

// 確認用: 各サイズを等倍で、暗い帯と明るい帯（タスクバーの濃色・淡色）の上に並べ、さらに 4 倍に拡大した一覧
const show = [16, 24, 32, 48, 64];
const pad = 8, W = show.reduce((a, s) => a + s + pad, pad), H = 2 * (64 + pad) + pad;
const sheet = Buffer.alloc(W * H * 4);
for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
  const dark = y < H / 2; const i = (y * W + x) * 4;
  const bg = dark ? [32, 32, 36] : [238, 238, 242];
  sheet[i] = bg[0]; sheet[i + 1] = bg[1]; sheet[i + 2] = bg[2]; sheet[i + 3] = 255;
}
let cx = pad;
for (const s of show) {
  const im = images.find((q) => q.s === s).rgba;
  for (const oy of [pad, 64 + 2 * pad]) {
    for (let y = 0; y < s; y++) for (let x = 0; x < s; x++) {
      const si = (y * s + x) * 4, a = im[si + 3] / 255, di = ((oy + y) * W + cx + x) * 4;
      for (let c = 0; c < 3; c++) sheet[di + c] = Math.round(im[si + c] * a + sheet[di + c] * (1 - a));
    }
  }
  cx += s + pad;
}
const Z = 4, big = Buffer.alloc(W * Z * H * Z * 4);
for (let y = 0; y < H * Z; y++) for (let x = 0; x < W * Z; x++) sheet.copy(big, (y * W * Z + x) * 4, ((y / Z | 0) * W + (x / Z | 0)) * 4, ((y / Z | 0) * W + (x / Z | 0)) * 4 + 4);
fs.writeFileSync(__dirname + '/work/preview_sizes_x4.png', png(big, W * Z, H * Z));
console.log('ico bytes', off, 'sizes', SIZES.join(','));
