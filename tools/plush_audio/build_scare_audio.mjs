// ぬいぐるみの覚醒「驚かす場面」（2026-12-07 採用、案I＝B＋Cの驚かし方＋D・止まってから）の音を作り直す道具。
// ゲームの素材は書き換えない。指定した出力先へ WAV を書き、assets_bossmaker/battle/plush/v13/audio/ の物と
// 同じか（sha256）を表示する。採用した音はそのまま使い続け、作り直すのは新しい編集を頼まれた時だけ。
//
// 叫び声だけは CC0 の録音（tools/plush_audio/female_scream_1.ogg、"Female Scream 1" by AuraVoice）の加工。
// 弦の不協和音（stab）は FluidSynth＋GeneralUser GS（v2.0.x、商用の利用に制限なし・表示の義務なし）で鳴らす。
// それ以外（心臓・耳鳴り・きしみ・裂ける音・低い衝撃）は全部ここで計算して作る。
//
// 必要な物: Node.js、Rubber Band のフィルター入りの FFmpeg、FluidSynth、GeneralUser GS の .sf2
// 実行:
//   node tools/plush_audio/build_scare_audio.mjs --ffmpeg=<ffmpeg.exe> --fluidsynth=<fluidsynth.exe> --soundfont=<GeneralUser-GS.sf2> --out=<新しい出力先>
// 乱数は決まった種から順に使う。音を足す・順番を変えると、きしみ・裂ける音が変わるので注意。
import { execFileSync } from "node:child_process";
import crypto from "node:crypto";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";

const args = Object.fromEntries(process.argv.slice(2).filter((a) => a.startsWith("--")).map((a) => { const i = a.indexOf("="); return i < 0 ? [a.slice(2), "1"] : [a.slice(2, i), a.slice(i + 1)]; }));
for (const key of ["ffmpeg", "fluidsynth", "soundfont", "out"]) {
	if (!args[key]) { console.error(`--${key}=... が要ります（先頭のコメントを見てください）`); process.exit(2); }
}
const FF = args.ffmpeg;
const FS_EXE = args.fluidsynth;
const SF2 = args.soundfont;
const HERE = path.dirname(new URL(import.meta.url).pathname).replace(/^\/([A-Za-z]:)/, "$1");
const OUT = path.resolve(args.out);
const GAME = path.resolve(HERE, "../../assets_bossmaker/battle/plush/v13/audio");
const SCREAM = path.join(HERE, "female_scream_1.ogg");
const WORK = fs.mkdtempSync(path.join(os.tmpdir(), "plush-scare-"));
const SR = 48000;
if (fs.existsSync(OUT) && path.resolve(OUT) === GAME) { console.error("ゲームの素材の場所へは書きません。新しい出力先を指定してください"); process.exit(2); }
fs.mkdirSync(OUT, { recursive: true });

// ---------- 道具 ----------
let seed = 20261206;
const rnd = () => ((seed = (seed * 1664525 + 1013904223) >>> 0) / 4294967296);
const noise = () => rnd() * 2 - 1;
const zeros = (sec) => new Float32Array(Math.round(sec * SR));

function decode(file, filters = "anull") {
	const buf = execFileSync(FF, ["-v", "error", "-i", file, "-af", filters, "-ar", String(SR), "-ac", "1", "-f", "f32le", "-"], { maxBuffer: 1 << 28 });
	return new Float32Array(buf.buffer, buf.byteOffset, buf.byteLength / 4).slice();
}
function peak(a) { let m = 0; for (const v of a) m = Math.max(m, Math.abs(v)); return m; }
function rms(a) { let s = 0; for (const v of a) s += v * v; return Math.sqrt(s / Math.max(1, a.length)); }
function mixInto(dst, src, at = 0, gain = 1) {
	const o = Math.round(at * SR);
	for (let i = 0; i < src.length && o + i < dst.length; i++) if (o + i >= 0) dst[o + i] += src[i] * gain;
	return dst;
}
// 1次の高域・低域フィルター
function lowpass(a, hz) { const k = 1 - Math.exp(-2 * Math.PI * hz / SR); let y = 0; const o = new Float32Array(a.length); for (let i = 0; i < a.length; i++) { y += k * (a[i] - y); o[i] = y; } return o; }
function highpass(a, hz) { const l = lowpass(a, hz); const o = new Float32Array(a.length); for (let i = 0; i < a.length; i++) o[i] = a[i] - l[i]; return o; }
// 2次の共振（バンドパス）
function resonator(a, hz, q) {
	const w = 2 * Math.PI * hz / SR, alpha = Math.sin(w) / (2 * q), cos = Math.cos(w);
	const b0 = alpha, b2 = -alpha, a0 = 1 + alpha, a1 = -2 * cos, a2 = 1 - alpha;
	const o = new Float32Array(a.length); let x1 = 0, x2 = 0, y1 = 0, y2 = 0;
	for (let i = 0; i < a.length; i++) { const x = a[i]; const y = (b0 * x + b2 * x2 - a1 * y1 - a2 * y2) / a0; x2 = x1; x1 = x; y2 = y1; y1 = y; o[i] = y; }
	return o;
}
function env(a, points) { // points: [[秒, 倍率], ...] を直線でつなぐ
	for (let i = 0; i < a.length; i++) {
		const t = i / SR; let g = points[points.length - 1][1];
		for (let k = 0; k < points.length - 1; k++) if (t >= points[k][0] && t < points[k + 1][0]) { const u = (t - points[k][0]) / (points[k + 1][0] - points[k][0]); g = points[k][1] + (points[k + 1][1] - points[k][1]) * u; break; }
		a[i] *= g;
	}
	return a;
}
function stereo(mono, width = 0.012, reflections = [[0.031, 0.12], [0.067, 0.08], [0.109, 0.05], [0.163, 0.03]]) {
	const L = Float32Array.from(mono), R = Float32Array.from(mono);
	for (const [d, g] of reflections) { mixInto(L, mono, d, g); mixInto(R, mono, d + width * 0.7, g); }
	return [L, R];
}
const results = [];
function save(name, chans, peakDb = -1) {
	const [L, R] = Array.isArray(chans) ? chans : [chans, chans];
	const g = Math.pow(10, peakDb / 20) / Math.max(peak(L), peak(R), 1e-9);
	const n = L.length, raw = new Float32Array(n * 2);
	for (let i = 0; i < n; i++) { raw[2 * i] = L[i] * g; raw[2 * i + 1] = R[i] * g; }
	const tmp = path.join(WORK, name + ".f32"); fs.writeFileSync(tmp, Buffer.from(raw.buffer));
	const file = path.join(OUT, name + ".wav");
	execFileSync(FF, ["-v", "error", "-y", "-f", "f32le", "-ar", String(SR), "-ac", "2", "-i", tmp, "-c:a", "pcm_s16le", file]);
	fs.unlinkSync(tmp);
	const sha = crypto.createHash("sha256").update(fs.readFileSync(file)).digest("hex");
	const game = path.join(GAME, name + ".wav");
	const same = fs.existsSync(game) ? crypto.createHash("sha256").update(fs.readFileSync(game)).digest("hex") === sha : null;
	results.push({ name, same });
	console.log(`${name}.wav  ${(n / SR).toFixed(2)}s  rms ${(20 * Math.log10(rms(L) * g)).toFixed(1)} dBFS  sha256 ${sha}  ${same === null ? "（ゲームの素材なし）" : same ? "ゲームの素材と同じ" : "ゲームの素材と違う"}`);
}

// ---------- MIDI（形式0・1トラック）と FluidSynth ----------
function vlq(n) { const b = [n & 0x7f]; while ((n >>= 7)) b.unshift((n & 0x7f) | 0x80); return b; }
function smf(events, tpq = 480, bpm = 90) { // events: [tick, bytes...]
	events.sort((a, b) => a[0] - b[0]);
	const tr = []; let last = 0;
	const tempo = Math.round(60000000 / bpm);
	tr.push(0, 0xff, 0x51, 3, (tempo >> 16) & 255, (tempo >> 8) & 255, tempo & 255);
	for (const [t, ...bytes] of events) { tr.push(...vlq(t - last), ...bytes); last = t; }
	tr.push(0, 0xff, 0x2f, 0);
	const head = [0x4d, 0x54, 0x68, 0x64, 0, 0, 0, 6, 0, 0, 0, 1, (tpq >> 8) & 255, tpq & 255];
	const len = tr.length;
	return Buffer.from([...head, 0x4d, 0x54, 0x72, 0x6b, (len >>> 24) & 255, (len >> 16) & 255, (len >> 8) & 255, len & 255, ...tr]);
}
function fluid(name, events, bpm) {
	const mid = path.join(WORK, name + ".mid"), wav = path.join(WORK, name + ".wav");
	fs.writeFileSync(mid, smf(events, 480, bpm));
	execFileSync(FS_EXE, ["-ni", "-q", "-o", "synth.midi-bank-select=mma", "-r", String(SR), "-g", "0.6", "-T", "wav", "-O", "float", "-F", wav, SF2, mid], { stdio: ["ignore", "pipe", "pipe"] });
	return decode(wav);
}
const note = (ch, t, len, key, vel) => [[t, 0x90 | ch, key, vel], [t + len, 0x80 | ch, key, 0]];
const prog = (ch, p) => [0, 0xc0 | ch, p];

// ---------- 1. 高く・長く・ざらついた叫び（飛びかかる瞬間） ----------
// 元の録音の強い部分（0.618〜1.405秒）。rubberband で声を上げ（formant も上げて人形・子どもの声に寄せる）、0.62倍の速さで伸ばす。
// 叫び声の怖さの元になる「ざらつき」（30〜150Hz の振幅の揺れ、Arnal 2015）を 71Hz で足す。
function screamLayer(pitch, tempo, extra) {
	return decode(SCREAM, `atrim=start=0.618:end=1.405,asetpts=PTS-STARTPTS,rubberband=pitch=${pitch}:tempo=${tempo}:transients=crisp:formant=shifted,${extra}`);
}
function screamHigh() {
	const lead = screamLayer(1.32, 0.62, "highpass=f=220,lowpass=f=9500");
	const shriek = screamLayer(1.86, 0.62, "highpass=f=1100,lowpass=f=11000");
	const throat = screamLayer(0.66, 0.62, "highpass=f=90,lowpass=f=1900");
	const n = Math.max(lead.length, shriek.length, throat.length) + Math.round(0.05 * SR);
	const dry = new Float32Array(n);
	const r = rms(lead);
	mixInto(dry, lead, 0, 1.0); mixInto(dry, shriek, 0, 0.55 * r / Math.max(rms(shriek), 1e-9)); mixInto(dry, throat, 0, 0.42 * r / Math.max(rms(throat), 1e-9));
	for (let i = 0; i < n; i++) { const t = i / SR; dry[i] *= 1 - 0.42 * (0.5 + 0.5 * Math.sin(2 * Math.PI * 71 * t)); }
	// 出だしを鋭く（短い雑音）
	const crack = zeros(0.02); for (let i = 0; i < crack.length; i++) crack[i] = noise() * Math.exp(-i / (0.004 * SR));
	mixInto(dry, highpass(crack, 1500), 0, 0.9 * peak(dry));
	env(dry, [[0, 0], [0.004, 1], [0.95, 1], [n / SR - 0.02, 0], [n / SR, 0]]);
	return dry;
}
save("scream_high", stereo(screamHigh()));

// ---------- 2. 低い衝撃（飛びかかる瞬間） ----------
function boom() {
	const a = zeros(1.3); let ph = 0;
	for (let i = 0; i < a.length; i++) { const t = i / SR; const f = 32 + 48 * Math.exp(-t / 0.09); ph += 2 * Math.PI * f / SR; a[i] = Math.sin(ph) * Math.exp(-t / 0.42); }
	const click = zeros(0.03); for (let i = 0; i < click.length; i++) click[i] = noise() * Math.exp(-i / (0.003 * SR));
	mixInto(a, lowpass(click, 2500), 0, 0.6);
	const rumble = zeros(1.3); for (let i = 0; i < rumble.length; i++) rumble[i] = noise();
	mixInto(a, env(lowpass(lowpass(rumble, 140), 140), [[0, 0], [0.01, 1], [1.3, 0]]), 0, 2.2);
	return a;
}
save("boom", stereo(boom(), 0.004, [[0.05, 0.1]]));

// ---------- 3. （使わない）迫ってくる風 ----------
// 試作の他の案の音。ゲームには入れないが、乱数の順番を試作と同じに保つために同じだけ乱数を使う。
function whoosh(sec) {
	const a = zeros(sec); let lp1 = 0, lp2 = 0;
	for (let i = 0; i < a.length; i++) {
		const u = i / a.length; const hz = 250 * Math.pow(18, u * u); const k = 1 - Math.exp(-2 * Math.PI * hz / SR);
		const x = noise(); lp1 += k * (x - lp1); lp2 += k * 0.5 * (lp1 - lp2); a[i] = (lp1 - lp2) * Math.pow(u, 2.2);
	}
	return a;
}
whoosh(0.34);

// ---------- 4. 心臓の音（暗闇の奥の赤い目と一緒に2回） ----------
function heartbeat() {
	const a = zeros(0.75);
	const thump = (at, f, g) => { const n = Math.round(0.22 * SR); let ph = 0; for (let i = 0; i < n; i++) { const t = i / SR; ph += 2 * Math.PI * (f + 25 * Math.exp(-t / 0.02)) / SR; const k = Math.round(at * SR) + i; if (k < a.length) a[k] += Math.sin(ph) * Math.exp(-t / 0.06) * g; } };
	thump(0, 52, 1); thump(0.24, 47, 0.7);
	return lowpass(a, 300);
}
save("heartbeat", stereo(heartbeat(), 0.003, []));

// ---------- 5. 弦と金管の不協和音の一撃（左下のすぐ近くに顔が出る瞬間） ----------
function stab() {
	const ev = [prog(0, 48), prog(1, 61), prog(2, 55), prog(3, 43)];
	const L = 360;
	for (const k of [59, 60, 65, 66, 71, 72]) ev.push(...note(0, 0, L * 2, k, 127)); // 弦: 短2度と三全音の重なり
	for (const k of [47, 48, 54]) ev.push(...note(1, 0, L, k, 120));                // 金管
	ev.push(...note(2, 0, L, 48, 127));                                             // オーケストラの一撃
	ev.push(...note(3, 0, L * 3, 36, 120));                                         // コントラバス
	return fluid("stab", ev, 100);
}
const st = stab();
save("stab", stereo(env(st, [[0, 1], [1.4, 1], [st.length / SR, 0]]), 0.012));

// ---------- 6. 耳鳴りと低いうなり（じっと見つめる間） ----------
function ring(sec) {
	const a = zeros(sec);
	for (let i = 0; i < a.length; i++) { const t = i / SR; a[i] = 0.25 * Math.sin(2 * Math.PI * 7200 * t) + 0.2 * Math.sin(2 * Math.PI * 7247 * t) + 0.9 * Math.sin(2 * Math.PI * 38 * t) * (0.6 + 0.4 * Math.sin(2 * Math.PI * 0.7 * t)); }
	return env(a, [[0, 0], [0.8, 1], [sec - 0.05, 1], [sec, 0]]);
}
save("ring", stereo(ring(2.4), 0.0, []), -8);

// ---------- 7. 布と縫い目のきしみ（首がカクッと傾くたび） ----------
function creak(base, len) {
	const a = zeros(len); let next = 0;
	for (let i = 0; i < a.length; i++) { if (i >= next) { a[i] = 1; next = i + Math.round(SR / (base * (0.7 + 0.6 * rnd()))); } }
	let o = resonator(a, 520 + 200 * rnd(), 9); mixInto(o, resonator(a, 1350 + 300 * rnd(), 12), 0, 0.6); mixInto(o, resonator(a, 230, 6), 0, 0.5);
	return env(o, [[0, 0], [0.01, 1], [len * 0.7, 0.8], [len, 0]]);
}
for (let i = 0; i < 3; i++) save(`creak_${i}`, stereo(creak(48 + i * 14, 0.22), 0.004, [[0.03, 0.15]]));

// ---------- 8. 口の縫い目が裂ける音 ----------
function rip() {
	const len = 0.55, a = zeros(len);
	let t = 0; while (t < len - 0.03) { // 糸が切れる「プツッ」がだんだん速く
		const n = Math.round(0.006 * SR), at = Math.round(t * SR);
		for (let i = 0; i < n && at + i < a.length; i++) a[at + i] += noise() * Math.exp(-i / (0.0012 * SR)) * (0.5 + 0.5 * rnd());
		t += 0.07 * Math.pow(1 - t / len, 1.6) + 0.006;
	}
	const fabric = zeros(len); for (let i = 0; i < fabric.length; i++) fabric[i] = noise();
	mixInto(a, env(resonator(fabric, 2600, 1.2), [[0, 0], [0.3, 0.6], [0.5, 1], [len, 0]]), 0, 0.5);
	return highpass(a, 700);
}
save("rip", stereo(rip(), 0.006));

fs.rmSync(WORK, { recursive: true, force: true });
const differ = results.filter((r) => r.same === false).map((r) => r.name);
console.log(differ.length ? `ゲームの素材と違う: ${differ.join(", ")}` : "完了 →", OUT);
