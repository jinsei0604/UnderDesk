shader_type canvas_item;
render_mode blend_premul_alpha;
#include "res://src/bossmaker/visuals/hero_boss/shaders/hfx.gdshaderinc"
// 床を這う霧・靄（2026-12-27）。流れる雲のような濃い所と薄い所があり、上の面だけ明るい。縁は透けて消える。色は pal（暗→明の7色）だけ。
// hole: 風で吹き払われた所 (中心x, 中心y, 半径, 縦のつぶれ)。縁に押された霧が盛り上がる。
uniform vec2 size = vec2(640., 120.);
uniform vec2 origin = vec2(0., 0.);
uniform vec3 pal[7];
uniform float t = 0.;
uniform float power = 1.;
uniform float flow = .10;
uniform vec2 grain = vec2(84., 26.);
uniform float cover = .85;
uniform vec4 hole = vec4(0., 0., 0., .34);
uniform vec3 lit = vec3(0.);
uniform vec3 lit_at = vec3(0., 0., 90.);
uniform vec3 lit2 = vec3(0.);
uniform vec3 lit2_at = vec3(0., 0., 90.);
uniform float seed = 0.;
uniform vec4 edge = vec4(.16, .16, .45, .46); // 左・右・上・下の端の薄くなる割合
uniform float grid_px = 2.;
void fragment(){
	vec2 uv = hfx_grid(UV, FRAGCOORD.xy, grid_px);
	vec2 p = uv * size + origin;
	vec2 q = p / grain + vec2(seed * 7.3 - t * flow, seed * 3.1);
	vec2 w = vec2(hfx_fbm(q * .9 + vec2(t * .11, 3.1), 2), hfx_fbm(q * .9 + vec2(5.2, -t * .09), 2)) - .5;
	float n = hfx_fbm(q + w * 1.6, 4);
	float up = hfx_fbm(q + w * 1.6 + vec2(.05, -.26), 3);
	float ex = smoothstep(0., edge.x + .001, uv.x) * smoothstep(0., edge.y + .001, 1. - uv.x);
	float ey = smoothstep(0., edge.z + .001, uv.y) * smoothstep(0., edge.w + .001, 1. - uv.y);
	float d = (n - .30 + .22 * (ey - .5)) * 2.4 * ex * ey;
	if (hole.z > 0.) {
		float r = length((p - hole.xy) / vec2(1., hole.w));
		d *= smoothstep(hole.z * .72, hole.z * 1.06 + 4., r + (n - .5) * 22.);
		d += .55 * exp(-pow((r - hole.z * 1.12 - 6.) / (12. + hole.z * .10), 2.)) * ex * ey;
	}
	d = clamp(d * power, 0., 1.);
	float a = smoothstep(.04, .86, d) * cover;
	float sh = clamp(.46 + (n - up) * 2.6 + (d - .5) * .25, 0., 1.);
	float si = clamp(sh * 6.6 - .5, 0., 6.);
	vec3 c = mix(pal[int(si)], pal[min(int(si) + 1, 6)], smoothstep(.25, .75, fract(si)));
	float l1 = clamp(1. - length((p - lit_at.xy) / vec2(1., .55)) / max(lit_at.z, 1.), 0., 1.);
	float l2 = clamp(1. - length((p - lit2_at.xy) / vec2(1., .55)) / max(lit2_at.z, 1.), 0., 1.);
	c += (lit * l1 * l1 + lit2 * l2 * l2) * (.35 + .9 * sh);
	COLOR = vec4(c * a, a);
}
