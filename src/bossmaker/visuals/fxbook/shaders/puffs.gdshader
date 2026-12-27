shader_type canvas_item;
render_mode blend_premul_alpha;
#include "res://src/bossmaker/visuals/hero_boss/shaders/hfx.gdshaderinc"
// 小さな火と煙の粒をまとめて描く（焼いたコマの1つずつを頂点の UV で選ぶ）。頂点の色: r=熱 g=消え具合 b=煙の明るさ a=濃さの下限のずれ
uniform sampler2D book : filter_linear, repeat_disable;
uniform vec3 fire[9];
uniform vec3 smoke[7];
uniform float heat_cut = .16;
uniform float grid_px = 2.;
// 近くの炎に照らされる色（床の土煙で使う）
uniform vec3 lit = vec3(0.);
uniform float lit_k = 0.;
// 陰影をやわらかくする（土ぼこり。0=そのまま）
uniform float soft = 0.;
// 1 = 濃さを網点でなく透明度で表す（登場・撃破の湯気と土ぼこり）
uniform float smooth_a = 0.;
varying vec4 vc;
void vertex(){ vc = COLOR; }
void fragment(){
	vec2 uv = hfx_grid(UV, FRAGCOORD.xy, grid_px);
	vec3 v = texture(book, uv).rgb;
	if (smooth_a > .5) {
		// 小さく描いた時に、絵の細かい所を飛ばし読みしてざらつかないように、1ドットの範囲を平均する
		vec2 ex = dFdx(UV) * grid_px * .30;
		vec2 ey = dFdy(UV) * grid_px * .30;
		v = (v + texture(book, uv + ex + ey).rgb + texture(book, uv + ex - ey).rgb + texture(book, uv - ex + ey).rgb + texture(book, uv - ex - ey).rgb) * .2;
	}
	v.g = mix(v.g, .88, soft);
	float bay = hfx_bayer(FRAGCOORD.xy, grid_px);
	float he = v.r * vc.r * 2.;
	float cov = max(v.b, v.r * 1.4);
	vec4 col = vec4(0.);
	if (cov > .40 + vc.g * .62 && (smooth_a > .5 ? vc.a > .02 : bay < vc.a)) {
		vec3 c = smoke[int(clamp(v.g * vc.b * 2., 0., .999) * 7.)];
		if (he > heat_cut) { c = fire[clamp(int((he - heat_cut) / (1. - heat_cut) * 9.), 0, 8)]; }
		else {
			c = mix(c, fire[0], smoothstep(heat_cut * .62, heat_cut, he) * .8);
			float lk = clamp(clamp(v.g * vc.b * 2., 0., 1.) * 1.25 - .25, 0., 1.);
			c = mix(c, lit * (.10 + .95 * floor(lk * 6. + .5) / 6.), lit_k);
		}
		col = vec4(c, 1.) * (smooth_a > .5 ? vc.a : 1.);
	}
	COLOR = col;
}
