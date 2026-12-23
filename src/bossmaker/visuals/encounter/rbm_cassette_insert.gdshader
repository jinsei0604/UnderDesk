shader_type canvas_item;
render_mode unshaded;
// カセットを差し込む場面の、カセットだけ（rbm_cassette_insert.gd の pose() の値で描く。表示専用）。
// 形・材質・光は、ユーザーが承認した動画のシェーダー（カセットの案1）と同じ。部屋・テレビ・ゲーム機はコマ画像なので、
// ここではゲーム機は「カセットを隠す物」としてだけ計算する（透明を返す）。1280×720 の画面の中の rect の部分だけを描く。
uniform vec4 rect = vec4(0.0, 0.0, 1280.0, 720.0);
uniform vec3 cam = vec3(0.0, 3.6, 13.0);
uniform vec3 tar = vec3(0.0, 2.0, 0.0);
uniform float lens = 5.0;
uniform vec3 cpos = vec3(0.0);
uniform vec3 crot = vec3(0.0);
uniform vec3 ccol : source_color = vec3(0.44, 0.435, 0.45);
uniform sampler2D label_tex : source_color, filter_linear, repeat_disable;
uniform bool in_room = false;       // false=画面から浮き上がった所（部屋はまだ見えない）
uniform bool with_console = false;  // ゲーム機に近い間だけ true
uniform float press_sink = 0.0;
uniform float room = 1.0;
uniform float day = 0.0;
uniform float expo = 1.25;
uniform float lab_k = 1.0;
uniform float spot = 0.0;
uniform float power = 0.0;
uniform float tube_y = 1.0;
uniform vec3 glow = vec3(0.0);      // 題の画面の絵の平均の色
const vec3 SPOT_DIR = vec3(-0.35, 0.75, 1.0);
const vec3 H = vec3(1.14, 1.02, 0.165);
const vec2 LC = vec2(0.0, 0.03);

float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float noise2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { float a = 0.5, s = 0.0; for (int i = 0; i < 4; i++) { s += a * noise2(p); p = p * 2.03 + 17.1; a *= 0.5; } return s; }
float box(vec3 p, vec3 b, float r) { vec3 q = abs(p) - b + r; return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0) - r; }
float box2(vec2 p, vec2 b, float r) { vec2 q = abs(p) - b + r; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r; }
mat3 rot3(vec3 a) { float cx = cos(a.x), sx = sin(a.x), cy = cos(a.y), sy = sin(a.y), cz = cos(a.z), sz = sin(a.z);
	return mat3(vec3(1, 0, 0), vec3(0, cx, sx), vec3(0, -sx, cx)) * mat3(vec3(cy, 0, -sy), vec3(0, 1, 0), vec3(sy, 0, cy)) * mat3(vec3(cz, sz, 0), vec3(-sz, cz, 0), vec3(0, 0, 1)); }
float smax(float a, float b, float k) { float h = max(k - abs(a - b), 0.0) / k; return max(a, b) + h * h * k * 0.25; }
float rrect(vec2 p, vec2 b, float r) { vec2 d = abs(p) - b + r; return min(max(d.x, d.y), 0.0) + length(max(d, 0.0)) - r; }
float extr(float d2, float z, float hz, float r) { vec2 w = vec2(d2 + r, abs(z) - hz + r); return min(max(w.x, w.y), 0.0) + length(max(w, 0.0)) - r; }
vec3 env(vec3 rd) {
	vec3 c = mix(vec3(0.012, 0.013, 0.026), vec3(0.05, 0.055, 0.1), clamp(rd.y * 0.5 + 0.5, 0.0, 1.0));
	// 手前の左上にある窓
	if (rd.z > 0.05) {
		vec2 w = rd.xy / rd.z - vec2(-0.75, 0.62);
		float f = smoothstep(0.02, 0.0, box2(w, vec2(0.36, 0.3), 0.01));
		f *= smoothstep(0.012, 0.022, abs(w.x)) * smoothstep(0.012, 0.022, abs(w.y));
		c += f * mix(vec3(0.34, 0.46, 0.85), vec3(1.6, 1.4, 1.1), day) * 0.9;
	}
	return c * room;
}
vec3 inv_aces(vec3 y) { y = clamp(y, 0.0, 0.97); vec3 a = 2.43 * y - 2.51, b = 0.59 * y - 0.03, c = 0.14 * y; return (-b - sqrt(max(b * b - 4.0 * a * c, 0.0))) / (2.0 * a); }
vec3 aces(vec3 x) { return clamp((x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14), 0.0, 1.0); }

vec2 cart(vec3 q) {
	float b0 = box(q, H + 0.03, 0.0);
	if (b0 > 0.4) return vec2(b0, 10.0);
	float d2 = max(rrect(q.xy, H.xy, 0.05), (abs(q.x) + q.y - 1.98) * 0.7071);
	float s = extr(d2, q.z, H.z, 0.075);
	s = max(s, -max(abs(q.z) - 0.005, -d2 - 0.012));
	float lb = rrect(q.xy - LC, vec2(0.85, 0.73), 0.06);
	s = smax(s, -max(lb, H.z - 0.022 - q.z), 0.012);
	float g = max(abs(abs(q.x) - 0.99) - 0.09, abs(fract(q.y / 0.125 + 0.5) - 0.5) * 0.125 - 0.024);
	g = max(g, abs(q.y - 0.12) - 0.56);
	s = smax(s, -max(g, H.z - 0.03 - q.z), 0.008);
	s = smax(s, -max(max(abs(q.y - 0.885) - 0.014, abs(q.x) - 0.84), H.z - 0.012 - q.z), 0.006);
	float ar = max(q.y - 0.84, (0.775 + abs(q.x) * 1.1 - q.y) * 0.67);
	s = min(s, max(ar, abs(q.z - H.z) - 0.006)) * 0.95;
	float l = max(rrect(q.xy - LC, vec2(0.82, 0.70), 0.05), abs(q.z - (H.z - 0.018)) - 0.004);
	return l < s ? vec2(l, 11.0) : vec2(s, 10.0);
}
// ゲーム機（差し込み口のまわりだけ）
float console(vec3 p) {
	vec3 q = p - vec3(-0.55, 0.0, 2.35); q.y += press_sink;
	float slope = (q.y - 0.74 + 0.16 * clamp(q.z - 0.25, 0.0, 2.0)) * 0.98;
	float hi = max(box(q - vec3(0.0, 0.5, -0.02), vec3(1.66, 0.26, 1.1), 0.09), slope);
	float slot = box2(q.xz - vec2(0.0, -0.42), vec2(1.2, 0.2), 0.03);
	float d = min(max(hi, -max(slot, -(q.y - 0.2))), box(q - vec3(0.0, 0.2, 0.0), vec3(1.72, 0.17, 1.16), 0.06));
	return min(d, max(max(abs(slot - 0.035) - 0.045, abs(q.y - 0.75) - 0.06), -slot));
}
vec2 map(vec3 p, mat3 m) {
	vec2 r = cart((p - cpos) * m);
	if (with_console) { float c = console(p); if (c < r.x) r = vec2(c, 8.0); }
	return r;
}
float shadow(vec3 ro, vec3 rd, float k, mat3 m) {
	// 光をさえぎるのは自分の凹凸だけ。離れたら終わり
	float r = 1.0, t = 0.04;
	for (int i = 0; i < 24; i++) { float h = cart((ro + rd * t - cpos) * m).x; r = min(r, k * h / t); t += clamp(h * 0.8, 0.03, 0.35); if (r < 0.005 || h > 0.4) break; }
	r = clamp(r, 0.0, 1.0); return r * r * (3.0 - 2.0 * r);
}
float ao(vec3 p, vec3 n, mat3 m) { float o = 0.0, s = 1.0; for (int i = 0; i < 5; i++) { float h = 0.03 + 0.16 * float(i); o += (h - map(p + n * h, m).x) * s; s *= 0.72; } return clamp(1.0 - 0.95 * o, 0.0, 1.0); }

void fragment() {
	vec2 s = ((rect.xy + UV * rect.zw) / vec2(1280.0, 720.0) - 0.5) * 2.0; s.x *= 1.77778; s.y = -s.y;
	vec3 f = normalize(tar - cam), r0 = normalize(cross(f, vec3(0.0, 1.0, 0.0))), u0 = cross(r0, f);
	vec3 rd = normalize(f * lens + r0 * s.x + u0 * s.y);
	COLOR = vec4(0.0);
	// カセットを包む箱に当たらない光線は計算しない
	mat3 m = rot3(crot);
	vec3 lo = (cam - cpos) * m, ld0 = rd * m;
	vec3 inv = 1.0 / ld0, a0 = (-H - 0.02 - lo) * inv, a1 = (H + 0.02 - lo) * inv;
	vec3 mi = min(a0, a1), ma = max(a0, a1);
	float t = max(max(mi.x, mi.y), mi.z), tmax = min(min(ma.x, ma.y), ma.z);
	if (t < tmax) {
		float hit = -1.0;
		if (with_console) t = max(t - 1.7, 0.02); // 手前のゲーム機の上の面が、差し込んだ所を隠す
		for (int i = 0; i < 60; i++) {
			vec2 h = map(cam + rd * t, m);
			if (h.x < 0.0011) { hit = h.y; break; }
			t += h.x; if (t > tmax) break;
		}
		if (hit > 9.0) {
			vec3 p = cam + rd * t;
			vec2 k = vec2(1.0, -1.0); float e = 0.0015;
			vec3 q = (p - cpos) * m;
			vec3 nl = normalize(k.xyy * cart(q + k.xyy * e).x + k.yyx * cart(q + k.yyx * e).x + k.yxy * cart(q + k.yxy * e).x + k.xxx * cart(q + k.xxx * e).x);
			vec3 n = m * nl;
			vec3 al; float sp, gl, refl;
			bool dk = dot(ccol, vec3(0.333)) < 0.2;
			if (hit < 10.5) {
				// 樹脂: 細かいざらつき・色のむら・角のすれ・指のあと
				al = ccol * (0.93 + 0.10 * noise2(q.xy * 9.0 + q.z * 3.0)) * (0.96 + 0.08 * noise2(q.xy * 150.0 + 7.0));
				vec3 a3 = H - abs(q); float e2 = a3.x + a3.y + a3.z - min(a3.x, min(a3.y, a3.z)) - max(a3.x, max(a3.y, a3.z));
				float wear = (1.0 - smoothstep(0.0, 0.06, e2)) * smoothstep(0.3, 0.7, noise2(q.xy * 16.0 + q.z * 9.0));
				al = mix(al, dk ? vec3(0.17, 0.165, 0.18) : al * 1.16, wear * 0.6);
				float smudge = fbm(q.xy * 3.0 + 4.0);
				sp = (dk ? 0.8 : 0.5) * (0.6 + 0.8 * smudge) * (1.0 - 0.5 * wear); gl = dk ? 24.0 : 18.0; refl = dk ? 0.045 : 0.02;
			} else {
				vec2 uv = vec2((q.x - LC.x + 0.82) / 1.64, 1.0 - (q.y - LC.y + 0.7) / 1.4);
				al = textureLod(label_tex, uv, 0.0).rgb * 0.92;
				al = inv_aces(pow(al, vec3(2.2))) * lab_k * (0.97 + 0.05 * noise2(q.xy * 90.0));
				refl = 0.07; sp = 0.75; gl = 85.0;
			}
			// 光: 窓（左上・手前）、右からの電灯、テレビの画面、カセットだけに当たる光
			vec3 lk = normalize(vec3(-0.62, 0.78, 0.62)); vec3 kc = mix(vec3(0.42, 0.55, 1.0) * 0.50, vec3(1.0, 0.90, 0.74) * 2.6, day) * room;
			vec3 lp = vec3(7.5, 8.5, 6.5) - p; float ld = dot(lp, lp); vec3 lw = normalize(lp); vec3 wc = mix(vec3(1.0, 0.62, 0.32) * 62.0, vec3(1.0, 0.86, 0.7) * 22.0, day) / ld * room;
			float o = ao(p, n, m);
			float s1 = shadow(p + n * 0.01, lk, 7.0, m), s2 = shadow(p + n * 0.01, lw, 6.0, m);
			vec3 amb = mix(vec3(0.030, 0.034, 0.062), vec3(0.24, 0.25, 0.28), day) * (0.6 + 0.4 * n.y) * room;
			vec3 sl = vec3(0.0);
			if (power > 0.01) {
				for (int i = 0; i < 4; i++) {
					vec3 l = vec3(vec2(-0.55, 3.90) + vec2(i % 2 == 0 ? -1.2 : 1.2, i < 2 ? -0.75 : 0.75), -0.1) - p; float d2 = dot(l, l); l /= sqrt(d2);
					sl += max(dot(n, l), 0.0) * (0.15 + 0.85 * max(-l.z, 0.0)) / (1.0 + d2 * 0.16) * glow;
				}
				sl *= 0.85 * max(tube_y, 0.25);
			}
			vec3 c = al * (amb * o + kc * max(dot(n, lk), 0.0) * s1 * 0.62 + wc * max(dot(n, lw), 0.0) * s2 + sl * (0.35 + 0.65 * o));
			c += sp * 0.16 * (kc * pow(max(dot(n, normalize(lk - rd)), 0.0), gl) * s1 + wc * pow(max(dot(n, normalize(lw - rd)), 0.0), gl) * s2 * 1.3);
			vec3 l3 = normalize(SPOT_DIR);
			c += spot * (al * max(dot(n, l3), 0.0) * vec3(1.0, 0.97, 0.9) * 0.62 + sp * 0.22 * pow(max(dot(n, normalize(l3 - rd)), 0.0), gl));
			refl *= 0.35 + 0.65 * pow(1.0 - max(dot(-rd, n), 0.0), 3.0);
			if (refl > 0.004) { vec3 rr = reflect(rd, n); c += (in_room ? env(rr) : vec3(0.30) * (0.5 + 0.5 * rr.y)) * refl * 2.2; }
			COLOR = vec4(pow(aces(c * expo), vec3(1.0 / 2.2)), 1.0);
		}
	}
}
