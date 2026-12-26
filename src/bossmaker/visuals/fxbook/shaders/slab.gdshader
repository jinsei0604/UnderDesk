shader_type canvas_item;
render_mode blend_premul_alpha;
#include "res://src/bossmaker/visuals/hero_boss/shaders/hfx.gdshaderinc"
// 割れて跳ね上がる床。板の上の面には、背景の床の絵そのものを貼る（map の R,G = 元の床からのずれ、B = 光、A = 1:板の上 .6:板の横 .3:穴の底）。
uniform sampler2D map : filter_nearest, repeat_disable;
uniform sampler2D hot : filter_nearest, repeat_disable;
uniform sampler2D bg : filter_nearest, repeat_disable;
uniform vec2 cell = vec2(288., 144.);
uniform float cols = 6.;
uniform float frame = 0.;
// この矩形の左上の、背景の絵の中の位置（ドット）と、絵1画素が何ドットか
uniform vec2 origin = vec2(0.);
uniform float unit = 1.;
uniform float flip = 0.;
uniform vec3 fire[9];
uniform vec3 rock[7];
uniform float heat = 1.;
uniform float fade = 1.;
uniform float dim = 0.;
uniform vec3 dim_col = vec3(0.);
uniform vec3 lit = vec3(0.);
void fragment(){
	vec2 uv = hfx_grid(UV, FRAGCOORD.xy, 2.);
	vec2 p = floor(uv * cell) + .5;
	vec2 m = p;
	if (flip > .5) { m.x = cell.x - m.x; }
	vec2 o = vec2(mod(frame, cols), floor(frame / cols)) * cell;
	vec2 at = (o + m) / vec2(textureSize(map, 0));
	vec4 v = textureLod(map, at, 0.);
	float h = textureLod(hot, at, 0.).r * heat;
	float bay = hfx_bayer(FRAGCOORD.xy, 2.);
	vec4 col = vec4(0.);
	if (v.a > .15 && bay < fade) {
		vec3 c;
		if (v.a > .8) {
			vec2 off = (v.rg * 255. / 255. * 128. - 64.);
			if (flip > .5) { off.x = -off.x; }
			vec2 d = floor(origin + (p + off) * unit) + .5;
			c = texture(bg, d / vec2(640., 360.)).rgb * clamp(v.b * 2., .25, 1.9);
			c += c * lit;
		} else if (v.a > .45) {
			c = rock[int(clamp(v.b, 0., .999) * 7.)] * .9;
			c += c * lit * .6;
		} else {
			// 割れ目の底: 冷えたら、暗くなった床として見せる（黒い線が髪の毛のように残らないように）
			vec2 d2 = floor(origin + p * unit) + .5;
			c = mix(rock[0] * .5, texture(bg, d2 / vec2(640., 360.)).rgb * .55, 1. - heat * .8);
		}
		c = mix(c, dim_col, dim);
		float hq = h + (bay - .5) * .05;
		if (hq > .12) { c = fire[clamp(int((hq - .12) / .88 * 8.6), 0, 8)]; }
		col = vec4(c, 1.);
	}
	COLOR = col;
}
