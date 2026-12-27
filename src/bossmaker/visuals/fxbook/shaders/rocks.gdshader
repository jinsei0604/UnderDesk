shader_type canvas_item;
render_mode blend_premul_alpha;
#include "res://src/bossmaker/visuals/hero_boss/shaders/hfx.gdshaderinc"
// 回る岩（立体で焼いた6種類×24の向き）。頂点の色: r=割れ目の熱 g=全体の赤熱 b=明るさ a=残り具合
uniform sampler2D book : filter_nearest, repeat_disable;
uniform vec3 rock[7];
uniform vec3 fire[9];
uniform float grid_px = 2.;
// 1 = 消える時に網点で欠けず、透けて消える（登場・撃破）
uniform float smooth_a = 0.;
varying vec4 vc;
void vertex(){ vc = COLOR; }
void fragment(){
	vec2 uv = hfx_grid(UV, FRAGCOORD.xy, grid_px);
	vec3 v = texture(book, uv).rgb;
	vec4 col = vec4(0.);
	if (v.b > .5 && (smooth_a > .5 ? vc.a > .02 : hfx_bayer(FRAGCOORD.xy, grid_px) < vc.a)) {
		vec3 c = rock[int(clamp(v.g * vc.b * 2., 0., .999) * 7.)];
		float he = max(v.r * vc.r, vc.g * (1.05 - .55 * v.g));
		if (he > .14) { c = fire[clamp(int(he * 8.6), 0, 8)]; }
		col = vec4(c, 1.) * (smooth_a > .5 ? vc.a : 1.);
	}
	COLOR = col;
}
