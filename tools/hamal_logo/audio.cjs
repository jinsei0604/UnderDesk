// ロゴの出だし・ドット絵版の音（試作 2026-11-30 第2版）: 48kHz ステレオ 16bit の WAV。時刻は timeline.json（render_px.cjs が書く）。
//  node audio_px.cjs bell … 前の版と同じ「鈴」の音（円が開く音は無くし、線を描く間に合わせ直した）
//  node audio_px.cjs chip … ファミコン風（矩形波・三角波）の音
//   星が灯る: 短い音（星ごとに上がる）／線を描く間: かすかなきらめき／描き終わり: 和音／光の帯: 上がる細かい音／暗転で消える
const fs = require('fs');
const MODE = process.argv[2] || 'chip';
const TL = JSON.parse(fs.readFileSync(__dirname + '/work/timeline.json', 'utf8'));
const T = TL.T, DOT_T = TL.dots, MAIN = TL.main; // MAIN = 一番大きい星
const SR = 48000, DUR = TL.DUR;
const N = Math.round(SR * DUR);
const L = new Float32Array(N), R = new Float32Array(N);
const clamp = (x, a = 0, b = 1) => Math.max(a, Math.min(b, x));
let seed = 12345;
const rnd = () => { seed = (seed * 1103515245 + 12345) & 0x7fffffff; return seed / 0x7fffffff; };
const midi = (m) => 440 * Math.pow(2, (m - 69) / 12);
function add(i, v, pan) { if (i < 0 || i >= N) return; L[i] += v * (1 - Math.max(0, pan)); R[i] += v * (1 + Math.min(0, pan)); }

// ---- 鈴（前の版と同じ作り）
function bell(t0, freq, amp, decay, pan = 0) {
  const parts = [[1, 1, 1], [2.0, 0.35, 1.6], [3.0, 0.18, 2.4], [4.2, 0.1, 3.4]];
  const start = Math.round(t0 * SR), len = Math.round(SR * Math.min(DUR - t0, decay * 6));
  for (let i = 0; i < len; i++) {
    const t = i / SR;
    let v = 0;
    for (const [mul, a, dk] of parts) v += a * Math.sin(2 * Math.PI * freq * mul * t) * Math.exp(-t * dk / decay);
    add(start + i, v * amp * clamp(t / 0.004), pan);
  }
}
function pad(t0, t1, notes, amp, attack, release) {
  const start = Math.round(t0 * SR), end = Math.min(N, Math.round((t1 + release) * SR));
  for (let i = start; i < end; i++) {
    const t = i / SR - t0;
    const e = clamp(t / attack) * (i / SR > t1 ? Math.exp(-(i / SR - t1) * 3.0 / release) : 1);
    let l = 0, r = 0;
    notes.forEach((m, k) => {
      const f = midi(m), det = 1 + 0.0015 * (k % 2 ? 1 : -1);
      const v = Math.sin(2 * Math.PI * f * t) * 0.6 + Math.sin(2 * Math.PI * f * det * t + 1.3) * 0.4 + 0.12 * Math.sin(2 * Math.PI * f * 2 * t);
      l += v * (k % 2 ? 0.8 : 1.0); r += v * (k % 2 ? 1.0 : 0.8);
    });
    L[i] += l * amp * e / notes.length; R[i] += r * amp * e / notes.length;
  }
}
function whoosh(t0, t1, amp, peakAt) {
  const start = Math.round(t0 * SR), end = Math.min(N, Math.round(t1 * SR));
  let a = 0, b = 0, c = 0, d = 0;
  for (let i = start; i < end; i++) {
    const t = i / SR;
    const e = t < peakAt ? Math.pow(clamp((t - t0) / (peakAt - t0)), 2) : Math.exp(-(t - peakAt) * 4.0);
    const cut = 0.02 + 0.05 * e;
    a += (rnd() * 2 - 1 - a) * cut; b += (a - b) * cut; c += (rnd() * 2 - 1 - c) * cut; d += (c - d) * cut;
    L[i] += b * amp * e * 3.0; R[i] += d * amp * e * 3.0;
  }
}
function shimmerBell(t0, t1, amp, n) {
  for (let k = 0; k < n; k++) {
    const t = t0 + (t1 - t0) * (k + rnd() * 0.6) / n;
    bell(t, midi(96 + [0, 2, 4, 7, 9][k % 5]), amp * (0.6 + 0.4 * rnd()), 0.12, rnd() * 1.2 - 0.6);
  }
}

// ---- ファミコン風: 矩形波（デューティ比）・三角波・音量の段（16段）
const pulse = (ph, duty) => ((ph % 1) < duty ? 1 : -1);
const tri = (ph) => { const p = ph % 1; return p < 0.5 ? 4 * p - 1 : 3 - 4 * p; };
const q16 = (x) => Math.round(x * 15) / 15; // 音量を16段に
function chipNote(t0, m, len, amp, opt = {}) {
  const duty = opt.duty ?? 0.25, wave = opt.wave || 'pulse', decay = opt.decay ?? 6, pan = opt.pan ?? 0, vib = opt.vib ?? 0, slide = opt.slide ?? 0;
  const start = Math.round(t0 * SR), n = Math.round(len * SR);
  let ph = 0;
  for (let i = 0; i < n; i++) {
    const t = i / SR;
    const f = midi(m + slide * clamp(t / 0.03) - slide) * (1 + vib * Math.sin(2 * Math.PI * 6 * t) * clamp((t - 0.12) / 0.2));
    ph += f / SR;
    const env = q16(Math.exp(-t * decay)) * clamp((n - i) / (SR * 0.01));
    const v = wave === 'tri' ? tri(ph) : pulse(ph, duty);
    add(start + i, v * env * amp, pan);
  }
}
function chipArp(t0, notes, step, amp, opt) { notes.forEach((m, k) => chipNote(t0 + k * step, m, opt.len ?? 0.12, amp, { ...opt, pan: opt.pan ?? (k % 2 ? 0.2 : -0.2) })); }

if (MODE === 'bell') {
  const DOT_NOTE = [88, 91, 93, 96];
  DOT_T.forEach((t, d) => bell(t, midi(DOT_NOTE[d]), d === MAIN ? 0.2 : 0.15, d === MAIN ? 0.55 : 0.4, [-0.4, 0.0, 0.2, 0.25][d]));
  shimmerBell(T.line0 + 0.02, T.line1 - 0.01, 0.025, 6);
  whoosh(T.drop0 - 0.1, T.loop1 + 0.05, 0.035, (T.drop0 + T.loop1) / 2);
  pad(T.drop0, 3.6, [48, 55, 64, 71], 0.1, 0.6, 1.0);
  shimmerBell(T.drop0, T.loop1, 0.018, 12);
  [[72, 0.10], [76, 0.08], [79, 0.07], [84, 0.06]].forEach(([m, a], k) => bell(T.done + k * 0.012, midi(m), a, 0.9, [-0.3, 0.3, -0.1, 0.1][k]));
  (function low() { const st = Math.round(T.done * SR); for (let i = 0; i < N - st; i++) { const t = i / SR; const v = Math.sin(2 * Math.PI * 65.4 * t) * Math.exp(-t * 2.2) * clamp(t / 0.01) * 0.12; L[st + i] += v; R[st + i] += v; } })();
  pad(T.done, 3.7, [60, 67, 74, 76], 0.06, 0.3, 1.0);
  [96, 100, 103, 108].forEach((m, k) => bell(T.shine0 + 0.08 + k * 0.09, midi(m), 0.035, 0.2, -0.4 + k * 0.27));
  bell(T.twinkle + 0.06, midi(103), 0.04, 0.35, 0.2);
  if (T.text0 !== undefined) [84, 86, 88, 91, 96].forEach((m, k) => bell(T.text0 + k * T.textStep, midi(m), 0.05, 0.3, -0.3 + k * 0.15));
} else {
  // 星: 短い「ピッ」（12.5% の細い音）を星ごとに上げる
  const DOT_NOTE = [76, 79, 81, 84];
  DOT_T.forEach((t, d) => { chipNote(t, DOT_NOTE[d], 0.16, d === MAIN ? 0.11 : 0.085, { duty: 0.125, decay: 14, pan: [-0.4, 0, 0.2, 0.25][d] }); chipNote(t + 0.05, DOT_NOTE[d] + 12, 0.1, 0.035, { duty: 0.125, decay: 18 }); });
  // 星座の線: 小さな「ピロピロ」
  for (let k = 0; k < 6; k++) chipNote(T.line0 + 0.04 + k * 0.08, [88, 91, 93, 95, 96, 98][k], 0.05, 0.022, { duty: 0.125, decay: 30, pan: k % 2 ? 0.3 : -0.3 });
  // 描く間: 三角波の低い音の歩み＋上の細かい分散和音（1/16 の刻み）
  const bassStep = 0.175;
  [48, 55, 52, 57].forEach((m, k) => chipNote(T.drop0 + k * bassStep * 2, m, bassStep * 2, 0.13, { wave: 'tri', decay: 1.5 }));
  const arp = [72, 76, 79, 83, 84, 83, 79, 76];
  for (let k = 0; T.drop0 + k * 0.0875 < T.loop1; k++) chipNote(T.drop0 + k * 0.0875, arp[k % arp.length], 0.08, 0.03 + 0.02 * (k / 14), { duty: 0.25, decay: 22, pan: k % 2 ? 0.25 : -0.25 });
  // 描き終わり: 速い上りの和音 → 伸ばす和音（ビブラート）＋三角波の低音
  chipArp(T.done, [72, 76, 79, 84], 0.035, 0.07, { duty: 0.5, len: 0.14, decay: 10 });
  chipNote(T.done + 0.14, 84, 1.3, 0.07, { duty: 0.25, decay: 1.8, vib: 0.006, pan: -0.15 });
  chipNote(T.done + 0.14, 79, 1.3, 0.055, { duty: 0.5, decay: 1.8, vib: 0.006, pan: 0.15 });
  chipNote(T.done, 36, 1.4, 0.16, { wave: 'tri', decay: 1.6 });
  // 光の帯: 細かく上がる音
  for (let k = 0; k < 6; k++) chipNote(T.shine0 + 0.05 + k * 0.06, [96, 98, 100, 103, 105, 108][k], 0.06, 0.03, { duty: 0.125, decay: 26, pan: -0.5 + k * 0.2 });
  chipNote(T.twinkle + 0.06, 103, 0.12, 0.035, { duty: 0.125, decay: 16, pan: 0.2 });
  // HAMAL: 1字ごとに短い音（上がっていく）、最後の字は少し長く
  if (T.text0 !== undefined) [84, 86, 88, 91, 96].forEach((m, k) => {
    const t = T.text0 + k * T.textStep;
    chipNote(t, m, k === 4 ? 0.3 : 0.1, k === 4 ? 0.075 : 0.06, { duty: 0.25, decay: k === 4 ? 7 : 18, pan: -0.3 + k * 0.15 });
    chipNote(t + 0.03, m + 12, 0.06, 0.02, { duty: 0.125, decay: 24, pan: 0.3 - k * 0.15 });
  });
}

// 響き（鈴は前の版と同じ、ファミコン風は短い山びこ程度）
function reverb(buf, delays, fb) {
  const out = Float32Array.from(buf);
  for (const [dl, g] of delays) { const D = Math.round(dl * SR); for (let i = D; i < N; i++) out[i] += out[i - D] * g * fb; }
  return out;
}
const delaysL = MODE === 'bell' ? [[0.037, 0.5], [0.083, 0.35], [0.131, 0.25]] : [[0.12, 0.35]];
const delaysR = MODE === 'bell' ? [[0.043, 0.5], [0.091, 0.35], [0.127, 0.25]] : [[0.135, 0.35]];
let L2 = reverb(L, delaysL, 0.6), R2 = reverb(R, delaysR, 0.6);
// ファミコン風は角を少し丸める（耳に痛い高い成分を軽く落とす）
if (MODE === 'chip') {
  const lp = (b) => { let y = 0; for (let i = 0; i < N; i++) { y += (b[i] - y) * 0.55; b[i] = y; } return b; };
  L2 = lp(L2); R2 = lp(R2);
}
// 暗転に合わせて消える（映像と同じ時刻から）
for (let i = 0; i < N; i++) { const t = i / SR; const f = t < T.fade[0] ? 1 : Math.max(0, 1 - (t - T.fade[0]) / 0.7); L2[i] *= f * f; R2[i] *= f * f; }
let peak = 0;
for (let i = 0; i < N; i++) peak = Math.max(peak, Math.abs(L2[i]), Math.abs(R2[i]));
const g = 0.5 / Math.max(peak, 1e-6);
const data = Buffer.alloc(N * 4);
for (let i = 0; i < N; i++) { data.writeInt16LE(Math.round(clamp(L2[i] * g, -1, 1) * 32767), i * 4); data.writeInt16LE(Math.round(clamp(R2[i] * g, -1, 1) * 32767), i * 4 + 2); }
const hdr = Buffer.alloc(44);
hdr.write('RIFF', 0); hdr.writeUInt32LE(36 + data.length, 4); hdr.write('WAVE', 8); hdr.write('fmt ', 12); hdr.writeUInt32LE(16, 16); hdr.writeUInt16LE(1, 20); hdr.writeUInt16LE(2, 22);
hdr.writeUInt32LE(SR, 24); hdr.writeUInt32LE(SR * 4, 28); hdr.writeUInt16LE(4, 32); hdr.writeUInt16LE(16, 34); hdr.write('data', 36); hdr.writeUInt32LE(data.length, 40);
const OUT = MODE === 'chip' ? __dirname + '/../../assets_bossmaker/logo_intro/hamal_logo_intro.wav' : __dirname + `/work/logo_${MODE}.wav`;
fs.mkdirSync(require('path').dirname(OUT), { recursive: true });
fs.writeFileSync(OUT, Buffer.concat([hdr, data]));
console.log(MODE, 'peak before gain', peak.toFixed(3));
