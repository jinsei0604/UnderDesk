shader_type canvas_item;
render_mode blend_premul_alpha;
#include "res://src/bossmaker/visuals/hero_boss/shaders/hfx.gdshaderinc"
// ブラックホール: 影（黒い円）・影のふちの細い光・傾いて回る円盤・円盤の奥側が重力で上へ曲がって見える弧。
// 色は fire（暗→明の9色）だけ。境目は網点で溶かす。
uniform vec3 fire[9];
uniform vec2 size = vec2(300., 200.);
uniform float r0 = 30.;
uniform float t = 0.;
uniform float power = 1.;
uniform float tilt = -.16;
uniform float squash = .17;
uniform float outer = 3.3;
uniform float seed = 0.;
uniform float grid_px = 2.;

// 円盤の筋（角度の継ぎ目が出ないよう、円の上で乱れを読む。内側ほど速く回る）
float orbit(float a, float dr){
	float w = a + t * 7.0 / pow(dr, 1.5);
	vec2 c = vec2(cos(w), sin(w));
	float n = hfx_fbm(c * 1.5 + vec2(dr * 4.6 + seed, dr * 2.7 - seed), 4);
	float f = hfx_fbm(c * 2.7 + vec2(-dr * 11. + seed, dr * 8.), 3);
	return n * .6 + f * .4;
}

void fragment(){
	vec2 uv = hfx_grid(UV, FRAGCOORD.xy, grid_px);
	float bay = hfx_bayer(FRAGCOORD.xy, grid_px);
	vec2 p = (uv - .5) * size / max(r0, .5);
	float ct = cos(tilt);
	float st = sin(tilt);
	p = vec2(ct * p.x + st * p.y, -st * p.x + ct * p.y);
	float r = length(p);
	vec2 d = vec2(p.x, p.y / squash);
	float dr = length(d);
	float da = atan(d.y, d.x);
	float doppler = 1. - .42 * clamp(p.x / max(dr, 1.), -1., 1.);
	float disc = smoothstep(1.28, 1.62, dr) * smoothstep(outer, outer * .55, dr);
	disc *= clamp((orbit(da, dr) - .24) * 2.4, 0., 1.4) * doppler * mix(1.15, .62, smoothstep(1.4, outer, dr));
	float e = 0.;
	float a = 0.;
	vec3 c = vec3(0.);
	if (r < 1.) {
		a = 1.;
		// 影の中: 手前を通る円盤だけ見える
		e = p.y > 0. ? disc : 0.;
		e = max(e, smoothstep(.90, 1., r) * .30);
	} else {
		float ang = atan(p.y, p.x);
		float up = .5 - .5 * sin(ang);
		float w = mix(.20, .74, pow(up, 1.4));
		float u = (r - 1.05) / w;
		float arc = smoothstep(-.10, .12, u) * smoothstep(1., .35, u);
		arc *= clamp((orbit(-ang, 1.5 + max(u, 0.) * 1.4) - .20) * 2.2, 0., 1.3) * mix(.55, 1.05, up) * (1. - .35 * clamp(p.x / r, -1., 1.));
		float ring = exp(-pow((r - 1.045) * r0 / 1.15, 2.)) * (1.05 - .25 * p.x / r);
		e = max(disc, arc) + ring * .8;
	}
	e *= power;
	float q = e + (bay - .5) * .12;
	if (q > .13) {
		c = fire[int(clamp(q * 8.6, 0., 8.))];
		a = 1.;
	} else if (a < .5) {
		// まわりの光（足し算、網点）
		float g = exp(-max(r - 1., 0.) * 1.15) * .55 * power;
		g = floor(clamp(g, 0., 1.) * 7. + bay) / 7.;
		c = fire[2] * g;
	}
	COLOR = vec4(c, a);
}
