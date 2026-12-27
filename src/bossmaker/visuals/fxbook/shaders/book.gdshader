shader_type canvas_item;
render_mode blend_premul_alpha;
#include "res://src/bossmaker/visuals/hero_boss/shaders/hfx.gdshaderinc"
// 立体の流体計算で焼いたコマ（R=熱 G=煙に当たる光 B=濃さ）を、ボスごとの炎と煙の色で、キャラと同じ大きさのドットで描く（2026-12-26）。
// 隣り合う2コマを混ぜてから色の段に分けるので、コマ数より滑らかに動く。
uniform sampler2D book : filter_linear_mipmap, repeat_disable;
uniform vec2 cell = vec2(208., 176.);
uniform float cols = 8.;
uniform float count = 48.;
uniform float frame = 0.;
uniform vec3 fire[9];
uniform vec3 smoke[7];
uniform float heat = 1.;
uniform float heat_cut = .16;
uniform float cover = .42;
uniform float erode = 0.;
uniform float fade = 1.;
uniform float light = 1.;
uniform float light_add = 0.;
uniform float grain = .07;
uniform float warp = 1.2;
uniform float flip = 0.;
uniform float seed = 0.;
uniform float halo = .5;
uniform vec3 halo_col = vec3(1., .5, .15);
// 下（床の火）からの照り返し
uniform vec3 under = vec3(0.);
// 近くの炎に照らされる色（煙の色に掛けて足す）
uniform vec3 lit = vec3(0.);
uniform float lit_k = 0.;
uniform float grid_px = 2.;
// 冷めかけの炎にも煙と同じ陰影を付ける強さ（色の段の数）。のっぺりした一色の面を作らない
uniform float shade = 3.4;
// 上の端へ向けて薄く消える（引いた炎の尾）。0で使わない
uniform float tail = 0.;
uniform float loop_n = 0.;
// 根元（下の端）の熱を下げ、床との境目をちぎれた形にする（体を包む炎）。0で使わない
uniform float foot = 0.;
// 1 = 光のにじみ・薄れ・欠けを網点にせず、なめらかにする（登場・撃破）
uniform float smooth_a = 0.;

vec3 pick(vec2 p, float f, float lod){
	float n = clamp(f, 0., count - 1.);
	vec2 o = vec2(mod(n, cols), floor(n / cols)) * cell;
	float m = .5 * exp2(lod);
	return textureLod(book, (o + clamp(p, vec2(m), cell - m)) / vec2(textureSize(book, 0)), lod).rgb;
}

void fragment(){
	vec2 uv = hfx_grid(UV, FRAGCOORD.xy, grid_px);
	if (flip > .5) { uv.x = 1. - uv.x; }
	float bay = hfx_bayer(FRAGCOORD.xy, grid_px);
	vec2 p = uv * cell;
	vec2 q = p;
	q += (vec2(hfx_n(p * .13 + vec2(seed, frame * .11)), hfx_n(p * .13 + vec2(seed + 31., 7. - frame * .11))) - .5) * 2. * warp;
	float f0 = floor(frame);
	float f1 = loop_n > .5 ? mod(f0 + 1., loop_n) : f0 + 1.;
	vec3 v = mix(pick(q, f0, 0.), pick(q, f1, 0.), frame - f0);
	float g = hfx_fbm(p * .21 + vec2(seed * 7.3, frame * .09), 2) - .5;
	float he = v.r * heat + g * grain * smoothstep(.05, .4, v.r);
	float cov = max(v.b, v.r * 1.4);
	if (foot > 0.) {
		float fy = smoothstep(.70, .91, uv.y);
		he *= 1. - .42 * foot * fy;
		cov -= foot * smoothstep(.862, .905, uv.y + g * .05) * (.35 + .9 * hfx_fbm(vec2(p.x * .10 + seed, frame * .12), 2));
	}
	float keep = 1.;
	if (erode > 0.) {
		float d = clamp((hfx_fbm(p * .055 + vec2(seed * 3.1, -frame * .02), 3) - .26) / .48, 0., 1.);
		float kv = d * .62 + clamp(cov, 0., 1.) * .30;
		keep = smooth_a > .5 ? smoothstep(erode * 1.04 - .06, erode * 1.04 + .06, kv + .04) : step(erode * 1.04, kv + bay * .08);
	}
	vec4 col = vec4(0.);
	float cut = cover + tail * (1. - uv.y) * (1. - uv.y) * 1.6 + (tail > 0. ? g * .7 * tail : 0.);
	if (cov > cut && (smooth_a > .5 ? keep * fade > .02 : keep > .5 && bay < fade)) {
		vec3 c;
		if (he > heat_cut) {
			float hk = (he - heat_cut) / (1. - heat_cut) * 9.;
			hk += ((v.g - .5) * 1.5 + g * .5) * shade * smoothstep(6.5, 1.5, hk);
			c = fire[clamp(int(hk), 0, 8)];
		} else {
			float li = clamp(v.g * light + light_add + g * .10, 0., .999);
			c = smoke[int(li * 7.)];
			// 炎のすぐ外側は、灰色の縁ではなく焦げた赤にする
			c = mix(c, fire[clamp(int(li * 3.), 0, 2)], smoothstep(heat_cut * .62, heat_cut, he) * .8);
			float lk = clamp(li * 1.25 - .25 + g * .5, 0., 1.);
			c = mix(c, lit * (.10 + .95 * floor(lk * 6. + .5) / 6.), lit_k) + under * (1. - li) * smoothstep(.2, 1., uv.y);
		}
		col = vec4(c, 1.) * (smooth_a > .5 ? keep * fade : 1.);
	} else if (halo > 0.) {
		float hb = pick(p, f0, 4.).r * .6 + pick(p, f0, 5.).r * .4;
		float gl = clamp(hb * heat * halo, 0., 1.);
		gl = smooth_a > .5 ? max(gl - .02, 0.) : floor(gl * 7. + bay) / 7.;
		col = vec4(halo_col * gl * .55 * fade, 0.);
	}
	COLOR = col;
}
