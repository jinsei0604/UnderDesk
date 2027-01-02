shader_type canvas_item;
render_mode unshaded, blend_disabled;
// 鍵を開ける場面（立体）。640×360 のドットで描き、金と革の色（lock.png・lid_ja.png の色だけ）へ落とす。1 = 箱の絵の1ドット。
uniform sampler2D mark_tex : filter_linear, repeat_disable;
uniform vec2 res = vec2(640.0, 360.0);
uniform vec3 cam = vec3(-150.0, 60.0, 190.0);
uniform vec3 tar = vec3(4.0, -42.0, 6.0);
uniform float lens = 3.0;
uniform vec3 key_at = vec3(0.0, -49.0, 40.0); // 鍵の先
uniform mat3 key_m = mat3(1.0); // 鍵の向き（列 = 鍵の x・y・z 軸）
uniform float key_on = 1.0;
uniform float bolt = 0.0;  // 0 = かかっている、1 = 抜けた
uniform float hasp = 0.0;  // 留め金の角度
uniform float lid = 0.0;   // ふたの角度
uniform float glow = 0.0;  // すき間の光
uniform float sweep = 0.0; // 光が動く
uniform float day = 1.0;   // 明るさ
uniform float fade = 1.0;  // 0 = 何も無い（市松で消える）
uniform float shake = 0.0;
uniform float back = 0.0;  // 1 = 立体は消えて、光だけが箱の中へ引いていく
uniform float flood = 0.0; // 光が画面をおおう（0〜1）
uniform vec2 flood_at = vec2(330.0, 90.0);
uniform float shine = -1.0; // 持ち手の上を光が走る（0〜1）

const vec3 G0 = vec3(0.078, 0.039, 0.016);
const float HOLE = -49.0;

float sdb(vec3 p, vec3 b, float r) { vec3 q = abs(p) - b + r; return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0) - r; }
float cylx(vec3 p, float h, float r, float e) { vec2 d = vec2(length(p.yz) - r + e, abs(p.x) - h + e); return min(max(d.x, d.y), 0.0) + length(max(d, 0.0)) - e; }
float cylz(vec3 p, float h, float r, float e) { vec2 d = vec2(length(p.xy) - r + e, abs(p.z) - h + e); return min(max(d.x, d.y), 0.0) + length(max(d, 0.0)) - e; }
float ext(float d2, float z, float h, float r) { vec2 w = vec2(d2 + r, abs(z) - h + r); return min(max(w.x, w.y), 0.0) + length(max(w, 0.0)) - r; }
mat2 rot(float a) { float c = cos(a), s = sin(a); return mat2(vec2(c, s), vec2(-s, c)); }
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }

// 盾の形の板（上が平ら、下がとがる）
float shield(vec2 p) { p.y -= -23.0; float x = abs(p.x); return max(max(x - 23.0, p.y), dot(vec2(x, p.y) - vec2(23.0, -33.0), vec2(0.6247, -0.7809))); }
// 鍵穴（丸と、下へ広がる穴）
float hole2(vec2 p) { p.y -= HOLE; float c = length(p) - 3.7; float w = 1.5 + clamp(-p.y - 2.0, 0.0, 9.0) * 0.13; float s = max(abs(p.x) - w, max(p.y, -p.y - 10.5)); return min(c, s); }

vec2 uni(vec2 a, vec2 b) { return a.x < b.x ? a : b; }

// 鍵: 先が原点、z = 持ち手の方、y = 印の上
vec2 key_map(vec3 w) {
	vec3 p = (w - key_at) * key_m;
	float far = sdb(p - vec3(0.0, 0.0, 31.0), vec3(4.5, 15.5, 33.0), 1.0);
	if (far > 6.0) return vec2(far, 3.0);
	float d = cylz(p - vec3(0, 0, 18.5), 18.5, 2.3, 0.7);
	d = min(d, sdb(p - vec3(0.0, -5.2, 3.8), vec3(1.0, 4.2, 2.3), 0.35));
	d = min(d, sdb(p - vec3(0.0, -4.4, 9.4), vec3(1.0, 3.4, 1.7), 0.35));
	d = min(d, cylz(p - vec3(0, 0, 25.5), 0.9, 3.4, 0.8));
	d = min(d, cylz(p - vec3(0, 0, 33.2), 1.9, 4.3, 1.2));
	d = min(d, cylz(p - vec3(0, 0, 30.0), 0.8, 3.6, 0.7));
	vec3 m = p - vec3(0, 0, 49.0);
	float r = length(m.yz);
	d = min(d, cylx(m, 1.35, 13.2, 0.5));
	d = min(d, length(vec2(r - 12.9, m.x)) - 2.1);
	if (abs(m.x) < 5.0 && r < 12.5) {
		vec2 uv = vec2(m.x < 0.0 ? m.z : -m.z, -m.y) / 12.0 * 0.5 + 0.5;
		vec2 t = (texture(mark_tex, uv).rg - 0.5) * 2.0 * 64.0 * (12.0 / 400.0);
		d = min(d, ext(t.r, abs(m.x) - 1.3, 1.25, 0.4));
		d = min(d, ext(t.g, abs(m.x) - 1.3, 0.8, 0.3));
	}
	return vec2(d, 3.0);
}

vec2 lock_map(vec3 p) {
	if (p.z > 30.0 || abs(p.x) > 48.0) { }
	float s = shield(p.xy), k = hole2(p.xy);
	float d = ext(s, p.z - 2.0, 2.0, 0.6);
	d = min(d, length(vec2(s + 2.0, p.z - 3.8)) - 1.7);
	d = max(d, -max(s + 5.0, -max(s + 6.2, 3.3 - p.z))); // 内がわの細い溝
	d = min(d, max(length(vec2(k - 2.3, p.z - 4.0)) - 1.15, 0.0 - p.z));
	d = max(d, -ext(k, p.z + 4.0, 12.0, 0.2));
	// 鋲
	vec3 q = vec3(abs(p.x) - 17.6, p.y + 50.5, p.z - 3.4); d = min(d, length(q * vec3(1, 1, 1.3)) - 2.2);
	d = min(d, length((p - vec3(0, -66.0, 3.4)) * vec3(1, 1, 1.3)) - 2.0);
	// かんぬきの通る台2つ
	vec3 g = vec3(abs(p.x) - 12.2, p.y + 32.0, p.z - 7.6);
	float gd = sdb(g, vec3(3.0, 4.0, 4.4), 0.9); gd = max(gd, 2.1 - length(vec2(p.y + 32.0, p.z - 8.4))); d = min(d, gd);
	// 輪（留め金の穴から出て、かんぬきが通る）
	float ring = length(vec2(length(vec2(p.y + 32.0, p.z - 7.2)) - 4.7, p.x)) - 1.15; d = min(d, ring);
	// かんぬき
	vec3 b = p - vec3(bolt * 15.0, -32.0, 8.4);
	float bd = cylx(b, 12.5, 1.55, 0.5); bd = min(bd, cylx(b - vec3(18.0 - 4.0, 0, 0), 1.8, 2.9, 0.8)); d = min(d, bd);
	return vec2(d, 2.0);
}

vec3 to_lid(vec3 p) { vec3 h = vec3(0.0, -16.0, -322.0); vec3 q = p - h; q.yz = rot(lid) * q.yz; return q + h; }

vec2 lid_map(vec3 w) {
	vec3 p = to_lid(w);
	vec2 o = vec2(sdb(p - vec3(0.0, -8.0, -160.5), vec3(178.0, 8.0, 162.5), 2.6), 1.0);
	o = uni(o, vec2(sdb(p - vec3(0.0, -14.1, -160.0), vec3(179.0, 2.0, 163.6), 0.7), 2.0));
	// ちょうつがいの板（前と上）
	float c = sdb(p - vec3(0, -5.9, 2.7), vec3(9.0, 7.1, 1.0), 0.5);
	vec2 t = vec2(abs(p.x), p.z); float leaf = max(max(t.x - 9.0, t.y - 3.0), dot(t - vec2(9.0, -16.0), vec2(0.707, -0.707)));
	c = min(c, ext(leaf, p.y - 0.4, 0.9, 0.5));
	c = min(c, length((vec3(abs(p.x) - 5.0, p.y - 1.0, p.z + 9.0)) * vec3(1, 1.3, 1)) - 1.7);
	c = min(c, length((p - vec3(0.0, 1.0, -18.0)) * vec3(1, 1.3, 1)) - 1.6);
	vec3 h = p - vec3(0.0, -8.2, 5.4);
	float kn = cylx(h, 8.4, 2.5, 0.5); kn = max(kn, 0.45 - abs(abs(h.x) - 3.0)); c = min(c, kn);
	// 留め金（軸のまわりに回る）
	vec3 q = h; q.yz = rot(hasp) * q.yz;
	float st = max(max(abs(q.x) - 7.0, q.y), 0.0); float tongue = q.y > -25.0 ? max(abs(q.x) - 7.0, q.y) : length(vec2(q.x, q.y + 25.0)) - 7.0;
	float slot = length(vec2(q.x, max(abs(q.y + 23.8) - 4.6, 0.0))) - 2.1;
	float sd = ext(max(tongue, -slot), q.z - 0.2, 1.1, 0.5);
	sd = min(sd, max(length(vec2(tongue + 1.5, q.z - 1.2)) - 0.75, -0.5 - q.y - 30.0));
	c = min(c, sd);
	return uni(o, vec2(c, 2.0));
}

vec2 map(vec3 p) {
	// 箱の下の半分。上の面 = 中の光
	float body = sdb(p - vec3(0.0, -50.7, -161.0), vec3(176.0, 33.7, 161.0), 1.6);
	body = max(body, -ext(hole2(p.xy), p.z + 4.0, 12.0, 0.2));
	vec2 o = vec2(body, 1.0);
	o = uni(o, vec2(sdb(p - vec3(0.0, -18.9, -161.0), vec3(177.0, 1.9, 162.2), 0.6), 2.0));
	o = uni(o, vec2(p.y + 84.0, 4.0));
	o = uni(o, lid_map(p));
	o = uni(o, lock_map(p));
	if (key_on > 0.5) o = uni(o, key_map(p));
	return o;
}

vec3 normal(vec3 p) { vec2 e = vec2(0.06, -0.06); return normalize(e.xyy * map(p + e.xyy).x + e.yyx * map(p + e.yyx).x + e.yxy * map(p + e.yxy).x + e.xxx * map(p + e.xxx).x); }

float shadow(vec3 p, vec3 l) { float r = 1.0, t = 1.2; for (int i = 0; i < 26; i++) { float d = map(p + l * t).x; r = min(r, 9.0 * d / t); t += clamp(d, 0.7, 7.0); if (r < 0.02 || t > 110.0) break; } return clamp(r, 0.0, 1.0); }
float occ(vec3 p, vec3 n) { float a = 0.0, k = 1.0; for (int i = 1; i <= 4; i++) { float h = float(i) * 1.5; a += (h - map(p + n * h).x) * k; k *= 0.62; } return clamp(1.0 - a * 0.16, 0.0, 1.0); }

float env(vec3 r) {
	float v = 0.16 + 0.30 * smoothstep(-0.35, 0.95, r.y);
	vec3 a = normalize(vec3(-0.40, 0.88, 0.22));
	v += 0.85 * smoothstep(0.80, 0.95, dot(r, a));
	v += 0.55 * smoothstep(0.86, 0.97, dot(r, normalize(vec3(0.80, 0.25, 0.55))));
	v += 0.40 * smoothstep(0.90, 0.985, dot(r, normalize(vec3(-0.92, 0.05, 0.38))));
	v += 0.50 * smoothstep(0.30, 0.98, dot(r, normalize(vec3(0.58, -0.30, 0.76)))); // 正面の面を照らす大きな明かり
	float line = dot(r, normalize(vec3(0.74, 0.55, -0.38))) - (sweep * 1.5 - 0.62); v += 0.75 * smoothstep(0.10, 0.02, abs(line)) * step(0.001, sweep); // 横切る光
	v -= 0.10 * smoothstep(0.05, -0.75, r.y);
	return v;
}

vec3 hexc(int h) { return vec3(float((h >> 16) & 255), float((h >> 8) & 255), float(h & 255)) / 255.0; }
vec3 gold(int i) { const int C[8] = int[8](0x140a04, 0x24130a, 0x57330f, 0x8d5d18, 0xbf8a28, 0xe6b944, 0xf8df82, 0xfffbe2); return hexc(C[clamp(i, 0, 7)]); }
vec3 skin(int i) { const int C[7] = int[7](0x0c0807, 0x17100d, 0x221914, 0x2e231c, 0x3d3026, 0x57463a, 0x8a7360); return hexc(C[clamp(i, 0, 6)]); }
// 明るさ → 色の番号（境目だけ市松）
int level(float v, int n, vec2 px) { float l = clamp(v, 0.0, 0.9999) * float(n - 1); float b = floor(l), f = l - b; float ch = mod(px.x + px.y, 2.0); return int(b + (f < 0.38 ? 0.0 : (f > 0.62 ? 1.0 : ch))); }

void fragment() {
	vec2 px = floor(UV * res);
	// 市松（4×4）で現れる・消える
	vec2 m4 = mod(px, 4.0); float by = 0.0; { vec2 a = mod(m4, 2.0), b = floor(m4 / 2.0); float q1 = mod(a.x * 2.0 + a.y * 3.0, 4.0), q2 = mod(b.x * 2.0 + b.y * 3.0, 4.0); by = (q1 * 4.0 + q2 + 0.5) / 16.0; }
	vec2 uv = (px + 0.5 - res * 0.5 + vec2(0.0, shake)) / res.y * vec2(1.0, -1.0);
	vec3 f = normalize(tar - cam), r = normalize(cross(f, vec3(0, 1, 0))), u = cross(r, f);
	vec3 rd = normalize(f * lens + r * uv.x + u * uv.y);
	float t = 60.0, near = 1e9, tn = 0.0; vec2 h = vec2(0.0); bool got = false;
	for (int i = 0; i < 110; i++) {
		vec3 p = cam + rd * t; h = map(p);
		if (h.y > 2.5 && h.y < 3.5 && h.x < near) { near = h.x; tn = t; }
		if (h.x < 0.02 + t * 0.00012) { got = true; break; }
		t += h.x * 0.86; if (t > 900.0) break;
	}
	float texel = t / (lens * res.y);
	vec3 col = vec3(0.016, 0.010, 0.012);
	if (got) {
		vec3 p = cam + rd * t, n = normal(p); int mat = int(h.y + 0.5);
		vec3 L = normalize(vec3(-0.50, 0.78, 0.60));
		float sh = shadow(p + n * 0.25, L), ao = occ(p, n), dif = max(dot(n, L), 0.0);
		vec3 rf = reflect(rd, n);
		// すき間からの光: 継ぎ目の近くほど強い
		float seam = glow * (1.0 / (1.0 + pow(max(0.0, abs(p.y + 16.5) - 1.5) / 9.0, 2.0))) * smoothstep(-6.0, 3.0, p.z) * (0.45 + 0.55 * max(0.0, n.z * 0.4 + abs(n.y)));
		bool inside = mat != 3 && p.y > -17.6 && p.y < -12.0 && p.z < -0.5 && n.y > 0.5 && lid > 0.001;
		vec2 away = vec2(max(abs(p.x) - 30.0, 0.0) / 90.0, max(-p.z - 10.0, 0.0) / 80.0); float pool = exp(-dot(away, away)) ; // 明かりは錠前のまわりだけ
		if (mat == 2 || mat == 3) {
			float e = env(rf); float fr = pow(1.0 - max(dot(-rd, n), 0.0), 4.0);
			float v = (0.07 + 0.25 * dif * (0.35 + 0.65 * sh) + 0.68 * e * (0.50 + 0.50 * sh) + 0.18 * fr) * mix(0.30, 1.0, ao); if (mat == 3) v *= 1.10;
			if (mat == 3 && shine >= 0.0) { vec3 k = (p - key_at) * key_m; float q = (k.z - 49.0) * 0.86 - k.y * 0.5 - mix(-22.0, 24.0, shine); v += 0.62 * smoothstep(3.6, 1.2, abs(q)) + 0.40 * smoothstep(1.6, 0.6, abs(q - 6.0)); }
			v *= day * mix(0.35, 1.0, mat == 3 ? 1.0 : pool); v += seam * (mat == 3 ? 0.35 : 0.9);
			col = gold(level(v, 8, px));
		} else if (mat == 1) {
			vec3 lp = to_lid(p); bool top = n.y > 0.7 && p.y > -14.0; vec2 g = top ? lp.xz : p.xy;
			float grain = noise(g * 1.3) * 0.55 + noise(g * 2.9) * 0.45;
			float v = 0.10 + 0.42 * dif * (0.25 + 0.75 * sh) + 0.16 * pow(max(dot(rf, L), 0.0), 8.0) * sh; v *= 0.62 + 0.62 * grain; v *= mix(0.25, 1.0, ao) * day * mix(0.25, 1.0, pool);
			bool line = top && (abs(lp.z + 26.0) < 0.9 || abs(lp.z + 31.0) < 0.45); bool st = !top && n.z > 0.7 && (abs(p.y + 25.5) < 0.55 || abs(p.y + 78.5) < 0.55) && fract(p.x / 5.0) < 0.62 && p.y < -20.0;
			if (line) col = gold(level(0.24 + v * 0.9, 8, px)); else { if (st) v += 0.24 * day * pool; if (n.z > 0.7 && !top && abs(shield(p.xy) - 0.9) < 0.9) v *= 0.4; col = skin(level(v, 7, px)); if (seam > 0.02) col = mix(col, gold(level(seam * 0.95, 8, px)), step(0.12, seam)); }
			if (!top && p.z < -1.4) col = vec3(0.03, 0.014, 0.008); // 鍵穴の中
		} else { float v = (0.05 + 0.10 * dif * sh) * day * mix(0.2, 1.0, exp(-pow(max(0.0, p.z - 10.0) / 60.0, 2.0))) + glow * 0.16 * exp(-pow((p.z - 30.0) / 50.0, 2.0)); v *= 0.8 + 0.3 * noise(vec2(p.x * 0.05, p.z * 0.6)); col = skin(level(v * 1.6, 7, px)); }
		if (inside) { float deep = clamp(-p.z / 190.0, 0.0, 1.0); float v = 0.60 + 0.34 * glow - 0.50 * deep; col = gold(level(v, 8, px)); }
		if (key_on > 0.5 && mat != 3 && near < texel * 1.1 && tn < t) col = G0; // 鍵のふちの暗い線
	} else if (key_on > 0.5 && near < texel * 1.1) col = G0;
	if (flood > 0.0) { float d = abs(px.y - flood_at.y + (px.x - flood_at.x) * 0.17) / 290.0 + abs(px.x - flood_at.x) / 1500.0; float v = flood * 2.0 - d; if (v > by * 0.55) col = gold(v < 0.36 + by * 0.12 ? 5 : (v < 0.62 + by * 0.16 ? 6 : 7)); }
	if (back > 0.5) {
		vec2 q = abs(px - vec2(188.0, 262.0)) - vec2(150.0, 20.0); float d = length(max(q, 0.0)) / 330.0 + min(max(q.x, q.y), 0.0) / 420.0; float v = flood * 1.55 - d - 0.02;
		COLOR = vec4(gold(v < 0.16 + by * 0.14 ? 5 : (v < 0.34 + by * 0.16 ? 6 : 7)), v > by * 0.30 ? 1.0 : 0.0);
	} else COLOR = vec4(col, fade > by ? 1.0 : 0.0);
}
