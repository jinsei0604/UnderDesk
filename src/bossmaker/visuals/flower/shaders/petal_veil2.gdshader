shader_type canvas_item;
#include "res://src/bossmaker/visuals/hero_boss/shaders/hfx.gdshaderinc"
// 白磁のカラーの登場の花びらの幕（2026-12-26 作り直し。流れ・枚数の少なさ・大きさは前の petal_veil のまま）。
// 花びら1枚ずつに、反った縁・折れ目・筋・左上からの光で5段の陰影を付け、下の花びらへ影を落とす。
// 晴れる時は cover が下がり、画面全体の花びらが1枚ずつ減る（前の petal_veil と同じ）。thin=1 で、もやを網点で細かく薄くする。
uniform vec2 size = vec2(720., 440.);
uniform float cover = 0.;
uniform float travel = 0.;
uniform float time = 0.;
uniform float thin = 0.;
uniform float fade = 1.;

const vec3 IVORY[5] = {vec3(.640, .668, .605), vec3(.805, .815, .750), vec3(.915, .912, .852), vec3(.962, .952, .902), vec3(1., .992, .965)};
const vec3 BLUSH[5] = {vec3(.700, .575, .590), vec3(.852, .742, .750), vec3(.932, .848, .848), vec3(.972, .912, .906), vec3(1., .972, .958)};

float h1(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
vec2 h2(vec2 p){ return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453); }

// 花びらの幅の形（0〜1 の長さの位置 → 0〜1 の半幅）。先は丸い。
float prof(float x){
	return x < .60 ? pow(sin(clamp(x, 0., 1.) / .60 * 1.5708), .82) : sqrt(max(0., 1. - pow((x - .60) / .40, 2.)));
}

// res: 掛け算済みの色。1層ぶんを重ねる（奥から手前へ呼ぶ）。big: 陰影の細かさ、dark: 奥の層は少し暗く
void layer(vec2 p, float cell, float speed, float salt, float prob, float sz, float big, float dark, vec2 drop, float bay, inout vec4 res){
	if (prob <= 0.) { return; }
	vec2 q = p + vec2(travel * speed, 0.);
	vec2 id0 = floor(q / cell);
	float best = -1.;
	vec4 col = vec4(0.);
	float shadow = 0.;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 id = id0 + vec2(float(i), float(j));
			float r = h1(id + salt);
			vec2 o = h2(id + salt * 1.7);
			vec2 c = (id + .2 + .6 * o) * cell + vec2(0., sin(time * (1.2 + o.x) + id.x * 1.3) * cell * .22);
			float a = clamp((prob - r) / .08, 0., 1.);
			if (a <= 0.) { continue; }
			float ang = o.y * 6.2832 + time * (1.4 + 2.4 * o.x) * (o.x > .5 ? 1. : -1.);
			float turn = cos(time * (1.6 + 2.6 * o.y) + id.y * 2.1);
			float flip = abs(turn);
			vec2 u = vec2(cos(ang), sin(ang));
			vec2 n = vec2(-u.y, u.x);
			float L = cell * sz * (.8 + .4 * o.x) * (.55 + .45 * a);
			float W = L * .60 * (.26 + .74 * flip);
			float bend = (r * 7.31 - floor(r * 7.31) - .5) * .34;
			vec2 d = q - c;
			// 影（下の花びらに落ちる）
			vec2 ds = d - drop;
			float xs = dot(ds, u) / L + .5;
			if (xs > 0. && xs < 1. && abs(dot(ds, n) - bend * L * (4. * xs * (1. - xs) - .5)) < prof(xs) * W * .5) { shadow = max(shadow, a); }
			float x = dot(d, u) / L + .5;
			if (x < 0. || x > 1.) { continue; }
			float y = dot(d, n) - bend * L * (4. * x * (1. - x) - .5);
			float w = prof(x) * W * .5;
			if (abs(y) > w) { continue; }
			float z = r + float(j + 1) * .001;
			if (z < best) { continue; }
			best = z;
			float s = y / max(w, .001);
			// 浅い器の形の向き（反った縁は外を向く）
			float lip = smoothstep(.58, .86, s) * smoothstep(.08, .3, x);
			float nx = mix(s * .95, -1.1, lip) * sign(turn);
			float ny = (x - .5) * .85;
			vec3 N = normalize(vec3(n * nx + u * ny, .85));
			float li = dot(N, normalize(vec3(-.50, -.66, .56)));
			float tone = .40 + .58 * li;
			tone -= .20 * smoothstep(.40, .58, s) * (1. - lip);                     // 反った縁の内側の影
			float rib = abs(s + .10 * sin(x * 3.1));
			tone -= big * .13 * (1. - smoothstep(.0, .07, rib)) * smoothstep(.0, .12, x) * (1. - smoothstep(.62, .86, x));   // 折れ目
			tone += big * .07 * smoothstep(.10, .20, rib) * (1. - smoothstep(.20, .34, rib));                               // 折れ目の脇の照り
			float vein = abs(fract(s * 3.5 + .5) - .5);
			tone -= big * .025 * (1. - smoothstep(.02, .10, vein)) * smoothstep(.12, .3, x) * (1. - smoothstep(.55, .85, x));
			tone -= .16 * (1. - smoothstep(.0, .34, x));                             // 根元は緑がかった影
			tone -= turn < 0. ? .12 : 0.;                                            // 裏側
			tone -= dark;
			float edge = (w - abs(y));
			float ow = big > .5 ? 1.4 : 1.;
			if (edge < ow && li < .62) { tone -= .34; }                              // 影の側だけ濃い縁
			tone = clamp(tone + (bay - .5) * .11 * big, 0., .999);
			int k = int(floor(tone * 5.));
			vec3 cc = fract(r * 37.) < .16 ? BLUSH[k] : IVORY[k];
			col = vec4(cc, a);
		}
	}
	res.rgb *= 1. - .12 * shadow * (1. - (best >= 0. ? col.a : 0.));
	if (best >= 0.) {
		res = vec4(col.rgb * col.a, col.a) + res * (1. - col.a);
	}
}

void fragment(){
	vec2 uv = hfx_grid(UV, FRAGCOORD.xy, 2.);
	vec2 p = uv * size;
	float k = clamp(cover, 0., 1.);
	float bay = hfx_bayer(FRAGCOORD.xy, 2.);
	vec4 res = vec4(0.);
	// 奥: 小さめの花びら（最初の数枚はここから）
	layer(p, 46., .7, 3.1, min(.42, .03 + .9 * k * k), .52 + .1 * k, 0., .13, vec2(3., 5.), bay, res);
	// 覆う直前から、奥を淡い花びらのもやで埋める（大きなまだら・網点で少しずつ。平らな幕にしない）
	float k2 = smoothstep(.62, .97, k);
	if (k2 > 0.) {
		float m0 = hfx_fbm(p * .013 + vec2(travel * .004, 4.1), 5);
		float m0n = clamp((m0 - .3) / .4, 0., 1.);
		float th = mix(.20 * bay + .80 * m0n, .6 * bay + .4 * m0n, thin);
		float fill = step(th, k2 * 1.1 - .05) * .98;
		float m1 = hfx_fbm(p * vec2(.009, .015) + vec2(travel * .006, time * .05), 4);
		float m2 = hfx_fbm(p * vec2(.022, .034) + vec2(travel * .012, 1.7), 3);
		float tone = clamp(.58 + .80 * (m1 - .40) + .24 * (m2 - .5) + (bay - .5) * .10, 0., .999);
		int hk = clamp(int(floor(tone * 5.)), 2, 4);
		vec3 hz = mix(IVORY[hk], IVORY[3], .45);
		res = vec4(hz * fill, fill) + res * (1. - fill);
	}
	// 中: 大きめの花びら
	layer(p, 86., 1., 7.3, clamp(1.1 * k - .25, 0., .5), .64 + .1 * k, .7, .05, vec2(5., 9.), bay, res);
	// 手前: カメラのすぐ前を横切る大きな花びら（覆う時の主役）
	layer(p, 170., 1.5, 11.9, clamp(1.9 * k - .95, 0., .9), .82 + .1 * k, 1., 0., vec2(9., 16.), bay, res);
	COLOR = vec4(res.rgb / max(res.a, .001), res.a * fade);
}
