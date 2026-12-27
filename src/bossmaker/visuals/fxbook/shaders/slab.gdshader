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
// 全体を薄くする（1 = そのまま）。fade は粒で欠けるので、静かに消す時はこちら
uniform float soft = 1.;
// 1 = 光の境目を網点にしない（登場・撃破）
uniform float smooth_a = 0.;
uniform float dim = 0.;
uniform vec3 dim_col = vec3(0.);
uniform vec3 lit = vec3(0.);
// まわりの床（stage_light）と同じ明かりと、床を走る光の輪。lamp_n・ring_n が 0 なら今までと同じ
uniform vec4 lamps[6];
uniform vec4 lamp_cols[6];
uniform int lamp_n = 0;
uniform vec4 rings[3];
uniform int ring_n = 0;
uniform vec3 wave_col = vec3(1., .6, .25);
uniform float wave_w = 26.;
vec3 floor_light(vec2 p){
	vec3 sum = vec3(0.);
	for (int i = 0; i < lamp_n; i++) {
		vec4 l = lamps[i];
		float r2 = l.w * l.w;
		vec2 df = vec2(p.x - l.x, (p.y - l.y) / .32);
		float hh = l.z + 14.;
		float d2 = dot(df, df) + hh * hh;
		float k = r2 / (d2 + r2 * .35) * (.35 + .65 * hh / sqrt(d2)) * 1.25;
		sum += lamp_cols[i].rgb * max(k - .015, 0.);
	}
	for (int i = 0; i < ring_n; i++) {
		vec4 a = rings[i];
		vec2 df = vec2(p.x - a.x, (p.y - a.y) / .32);
		float e = (length(df) - a.z) / wave_w;
		sum += wave_col * exp(-e * e) * a.w;
	}
	return sum;
}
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
	if (v.a > .15 && (smooth_a > .5 ? fade > .02 : bay < fade)) {
		vec3 c;
		bool on = lamp_n + ring_n > 0;
		vec3 sum = on ? floor_light(floor(origin + p * unit) + .5) : vec3(0.);
		vec3 raw = vec3(0.);
		if (v.a > .8) {
			vec2 off = (v.rg * 255. / 255. * 128. - 64.);
			if (flip > .5) { off.x = -off.x; }
			vec2 d = floor(origin + (p + off) * unit) + .5;
			float sh = clamp(v.b * 2., .25, 1.9);
			// 強い明かりの中では、板もまわりの床と同じ明るさにそろえる（板だけが白く飛ばないように）
			if (on) { sh = mix(sh, min(sh, 1.06), clamp(max(sum.r, max(sum.g, sum.b)) * 1.4, 0., 1.)); }
			c = texture(bg, d / vec2(640., 360.)).rgb * sh;
			raw = c;
			c += c * (on ? vec3(0.) : lit);
		} else if (v.a > .45) {
			c = rock[int(clamp(v.b, 0., .999) * 7.)] * .9;
			raw = c * .6;
			c += c * (on ? vec3(0.) : lit) * .6;
		} else {
			// 割れ目の底: 冷えたら、暗くなった床として見せる（黒い線が髪の毛のように残らないように）
			vec2 d2 = floor(origin + p * unit) + .5;
			c = mix(rock[0] * .5, texture(bg, d2 / vec2(640., 360.)).rgb * .55, 1. - heat * .8);
			raw = c;
		}
		c = mix(c, dim_col, dim);
		c += raw * sum + sum * sum * .012;
		float hq = h + (bay - .5) * .05;
		if (smooth_a > .5) {
			float x = clamp((h - .12) / .88 * 8.6, 0., 7.999);
			c = mix(c, mix(fire[int(x)], fire[int(x) + 1], smoothstep(.55, 1., fract(x))), smoothstep(.07, .17, h));
		}
		else if (hq > .12) { c = fire[clamp(int((hq - .12) / .88 * 8.6), 0, 8)]; }
		col = vec4(c, 1.) * (smooth_a > .5 ? clamp(fade, 0., 1.) : 1.);
	}
	COLOR = col * soft;
}
