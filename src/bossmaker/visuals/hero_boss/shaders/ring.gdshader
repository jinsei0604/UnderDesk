shader_type canvas_item;
render_mode blend_premul_alpha;
#include "res://src/bossmaker/visuals/hero_boss/shaders/hfx.gdshaderinc"
// 地面を走る衝撃波。楕円で、ノイズで千切れた帯。
uniform vec2 size = vec2(800., 520.);
uniform vec2 center = vec2(400., 260.);
uniform float radius = 40.;
uniform float thick = 8.;
uniform float squash = .32;
uniform float breakup = .5;
uniform float seed = 0.;
uniform vec3 pal[4];
uniform float glow = .5;
uniform vec3 glow_col = vec3(.3, .7, 1.);
uniform float fade = 1.;
// 格子（2px）。半分の解像度の描画先で描く時（rbm_hero_fx_half_res.gd）は 1（計算する位置は 2 の時と同じ）。
uniform float grid_px = 2.;

void fragment(){
	vec2 uv = hfx_grid(UV, FRAGCOORD.xy, grid_px);
	vec2 p = (uv * size - center) / vec2(1., squash);
	float r = length(p);
	// 輪と光が届かない所はノイズを計算しない（2026-12-02 性能。画面より大きい矩形の全画素で計算していた）。輪の太さは最大で
	// thick*(1+1.3*breakup)。光は exp(-(d-w)/(w*2.2+4)) で弱まり、ここより外は 1/255 の 100分の1 より暗いので、出す色は前と同じ 0。
	float w_max = thick * (1. + 1.3 * breakup);
	COLOR = vec4(0.);
	if (abs(r - radius) - w_max <= 10. * (w_max * 2.2 + 4.)) {
		float ang = atan(p.y, p.x);
		float n = hfx_fbm(vec2(cos(ang), sin(ang)) * 2.4 + vec2(seed), 3);
		float w = thick * (1. + (n - .5) * 2.6 * breakup);
		float t = 1. - abs(r - radius) / max(w, .1);
		t -= breakup * smoothstep(.56, .78, hfx_fbm(vec2(ang * 3.5 + seed * 3., radius * .012), 2)) * .9;
		COLOR = vec4(0.);
		if (t > 0.) {
			int idx = int(floor(clamp(t * 1.25, 0., .999) * 4.));
			float a = fade;
			COLOR = vec4(pal[idx] * a, a);
		} else if (glow > 0.) {
			float g = exp(-max(abs(r - radius) - w, 0.) / (w * 2.2 + 4.)) * glow * fade;
			COLOR = vec4(glow_col * g * .7, 0.);
		}
	}
}
