shader_type canvas_item;
render_mode blend_premul_alpha;
#include "res://src/bossmaker/visuals/hero_boss/shaders/hfx.gdshaderinc"
// 空から落ちる光（2026-12-26）。白い芯の周りを、速く流れる細い筋の束が包む。輪郭はまっすぐ（うねらせない）。下の端は床に当たって広がる。
uniform vec2 size = vec2(120., 360.);
uniform float width = 14.;
uniform float flow = 0.;
uniform float seed = 0.;
uniform float power = 1.;
uniform float foot = 1.;
uniform float base = 0.; // 足元の丸み（床に立つ円柱の下の端＝楕円の高さの半分）
uniform vec3 pal[6];
uniform float glow = .7;
uniform vec3 glow_col = vec3(1., .5, .2);
// 1 = 光のにじみを網点にしない（登場・撃破）
uniform float smooth_a = 0.;
void fragment(){
	vec2 uv = hfx_grid(UV, FRAGCOORD.xy, 2.);
	vec2 p = uv * size;
	float x = p.x - size.x * .5;
	float up = size.y - base - p.y;
	float side = abs(x) / (size.x * .5);
	float bay = hfx_bayer(FRAGCOORD.xy, 2.);
	float w = width * (1. + foot * 1.1 * exp(-max(up, 0.) / 7.));
	float edge = base > 0. ? -base * sqrt(max(0., 1. - pow(x / max(w, .5), 2.))) : -1.;
	float th = hfx_n(vec2(x * .55 + seed * 9., up * .012 + flow * 2.6));
	float th2 = hfx_n(vec2(x * .23 + seed * 5., up * .03 + flow * 4.2));
	float t = 1. - abs(x) / max(w, .5);
	float k = t > 0. ? t * .95 + (th - .5) * .55 + (th2 - .5) * .30 : 0.;
	k *= power;
	COLOR = vec4(0.);
	if (k > .16 + bay * .16 && up > edge) {
		COLOR = vec4(pal[int(floor(clamp(k * 1.25, 0., .999) * 6.))], 1.);
	} else {
		float g = exp(-max(abs(x) - w * .8, 0.) / (width * .9 + 5.)) * glow * power;
		g *= 1. - smoothstep(.45, .98, side); // 横の端を見せない
		g *= smoothstep(-base, 34., up); // 足元は床の光にゆずる
		g = clamp(g, 0., 1.);
		COLOR = vec4(glow_col * (smooth_a > .5 ? g : floor(g * 7. + bay) / 7.) * .5, 0.);
	}
}
