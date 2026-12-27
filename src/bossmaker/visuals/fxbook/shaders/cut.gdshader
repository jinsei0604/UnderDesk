shader_type canvas_item;
render_mode blend_premul_alpha;
#include "res://src/bossmaker/visuals/hero_boss/shaders/hfx.gdshaderinc"
// まっすぐな一太刀（2026-12-26）。最初は白く光る刃の線、すぐに左右へ裂けて、内側は墨の黒、裂け目の縁だけが白く残る。
// 刃の向きに流れる筋で欠けていくので、板や柱に見えない。床に残る傷（persp=1、open=1 のまま）にも使う。
uniform vec2 size = vec2(80., 400.);
uniform vec2 a = vec2(40., 0.);
uniform vec2 b = vec2(40., 400.);
uniform float width = 10.;
uniform float grow = 1.;
uniform float open = 0.;
uniform float decay = 0.;
uniform float t0 = .35;
uniform float t1 = .35;
uniform float persp = 0.;
uniform float jag = 0.;
uniform float flow = 0.;
uniform float seed = 0.;
uniform vec3 pal[6];
uniform vec3 ink[3];
uniform float ink_k = 1.;
uniform float glow = .6;
uniform vec3 glow_col = vec3(.8, .88, 1.);
// 1 = 光のにじみを網点にしない（登場・撃破）
uniform float smooth_a = 0.;
void fragment(){
	vec2 uv = hfx_grid(UV, FRAGCOORD.xy, 2.);
	vec2 p = uv * size;
	float bay = hfx_bayer(FRAGCOORD.xy, 2.);
	vec2 d = b - a;
	float len = max(length(d), 1.);
	d /= len;
	vec2 q = p - a;
	float u = dot(q, d) / len;
	float v = dot(q, vec2(-d.y, d.x));
	COLOR = vec4(0.);
	if (u > -.05 && u < 1.05) {
		float along = u * len;
		v += jag * (hfx_fbm(vec2(along * .06 + seed * 5., seed), 3) - .5) * 14.;
		float body = smoothstep(0., t0, u) * smoothstep(0., t1, 1. - u) * smoothstep(grow + .01, grow - .07, u);
		float w = width * pow(body, .7) * mix(1., mix(.22, 1., u), persp);
		float s1 = hfx_fbm(vec2(v * .55 + seed * 7., along * .020 - flow), 3);
		float s2 = hfx_fbm(vec2(v * 1.4 + seed * 13., along * .055 - flow * 1.8), 2);
		float side = hfx_fbm(vec2(along * .035 + (v > 0. ? 40. : 0.) + seed, flow * .4), 2);
		float av = abs(v);
		float gap = open * w * (.62 + .7 * side);
		float edge = max(w * (1. - .45 * open) * (1. - .5 * decay), 1.2);
		float t = 0.;
		float inside = 0.;
		if (w > .35) {
			float x = av - gap;
			if (x >= -.6 || open < .02) {
				x = open < .02 ? av : max(x, 0.);
				t = 1.18 - x / edge + (s1 - .5) * (.45 + 1.3 * decay + .5 * open) * smoothstep(0., edge * .45, x);
				t -= decay * (.95 + .9 * (s2 - .5));
			} else {
				inside = 1.;
			}
		}
		float g = exp(-max(av - w * .7, 0.) / 9.) * body * (1. - decay) * glow;
		if (inside > .5) {
			float k = ink_k * (1.12 - decay * 1.25 + (s1 - .5) * (1.1 * decay + .2));
			if (k > .42 + bay * .10) {
				float li = clamp((s2 - .42) * 2.2 + (1. - smoothstep(0., 3., gap - av)) * .5, 0., .999);
				COLOR = vec4(ink[int(li * 3.)], 1.);
			}
		} else if (t > .13 + bay * .10) {
			COLOR = vec4(pal[int(clamp(t * .96, 0., .999) * 6.)], 1.);
		} else if (g > 0.) {
			g = clamp(g, 0., 1.);
			COLOR = vec4(glow_col * (smooth_a > .5 ? g : floor(g * 7. + bay) / 7.) * .55, 0.);
		}
	}
}
