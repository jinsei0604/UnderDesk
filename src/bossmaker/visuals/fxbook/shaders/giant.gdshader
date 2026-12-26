shader_type canvas_item;
render_mode blend_premul_alpha;
#include "res://src/bossmaker/visuals/hero_boss/shaders/hfx.gdshaderinc"
// 巨大隕石（立体で焼いた1つの岩がゆっくり回る32コマ）。r=割れ目と先頭の熱 g=光 b=形と先頭向きの面
uniform sampler2D book : filter_nearest, repeat_disable;
uniform vec3 rock[7];
uniform vec3 fire[9];
uniform float frame = 0.;
uniform float heat = 1.;
uniform float light = 1.;
uniform float fade = 1.;
uniform float grid_px = 2.;
void fragment(){
	vec2 uv = hfx_grid(UV, FRAGCOORD.xy, grid_px);
	float n = clamp(floor(frame), 0., 31.);
	vec3 v = texture(book, (vec2(mod(n, 8.), floor(n / 8.)) + clamp(uv, .003, .997)) / vec2(8., 4.)).rgb;
	vec4 col = vec4(0.);
	float by = hfx_bayer(FRAGCOORD.xy, grid_px);
	if (v.b > .5 && by < fade) {
		float g = v.g * light + (by - .5) * .06;
		float front = clamp((v.b - .55) / .45, 0., 1.);
		vec3 c = rock[int(clamp(g * 1.15, 0., .999) * 7.)];
		// 先頭の熱が岩肌に照り返す
		c = mix(c, fire[2], clamp((front - .35) * 1.1, 0., .55) * heat);
		float he = v.r * heat + (by - .5) * .07;
		if (he > .15) { c = fire[clamp(int(he * 7.4 + .8), 0, 8)]; }
		col = vec4(c, 1.);
	}
	COLOR = col;
}
