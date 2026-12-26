shader_type canvas_item;
render_mode blend_premul_alpha;
#include "res://src/bossmaker/visuals/hero_boss/shaders/hfx.gdshaderinc"
// 落ちてくる星を包む、押しつぶされた空気の光。下のふちがいちばん明るく、両わきから上へ流れてちぎれる。
uniform vec3 fire[9];
uniform vec2 size = vec2(300., 460.);
uniform float radius = 100.;
uniform float cy = .7;
uniform float t = 0.;
uniform float power = 1.;
uniform float grid_px = 2.;

void fragment(){
	vec2 uv = hfx_grid(UV, FRAGCOORD.xy, grid_px);
	float bay = hfx_bayer(FRAGCOORD.xy, grid_px);
	vec2 p = (uv - vec2(.5, cy)) * size / max(radius, 1.);
	float up = clamp(-p.y / 1.9, 0., 1.);
	float dd = length(vec2(p.x, p.y + clamp(-p.y, 0., 1.9)));
	float n = hfx_fbm(vec2(p.x * 3.4, p.y * 1.25 + t * 4.6), 4);
	float n2 = hfx_fbm(vec2(p.x * 7.5 + 4., p.y * 2.6 + t * 8.2), 3);
	float rad = mix(1.13, .90, up);
	float e = (rad - dd) * mix(5.0, 1.9, up) + (n - .5) * mix(.35, 2.3, up) + (n2 - .5) * .7 - up * 1.05;
	float hot = clamp(.40 + e * .34, 0., 1.) * mix(1.05, .52, up);
	vec4 col = vec4(0.);
	if (e * power > .10) {
		float q = hot * power + (bay - .5) * .11;
		col = vec4(fire[int(clamp(q * 9., 0., 8.))], 1.);
		if (bay > smoothstep(.10, .40, e * power) + .02) { col = vec4(0.); }
	} else {
		float edge_ = smoothstep(0., .16, min(min(uv.x, 1. - uv.x), min(uv.y * 2., 1. - uv.y)));
		float g = exp(-max(dd - rad, 0.) * 4.2) * .5 * power * (1. - up * .7) * edge_;
		col = vec4(fire[3] * (floor(clamp(g, 0., 1.) * 7. + bay) / 7.), 0.);
	}
	COLOR = col;
}
