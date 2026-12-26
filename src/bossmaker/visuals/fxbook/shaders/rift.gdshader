shader_type canvas_item;
render_mode blend_premul_alpha;
#include "res://src/bossmaker/visuals/hero_boss/shaders/hfx.gdshaderinc"
// 空間の裂け目: まっすぐ縦に細く裂けた口。中に深い宇宙（星）が見え、ふちが光る。
uniform vec3 fire[9];
uniform vec2 size = vec2(120., 200.);
uniform float h = 60.;
uniform float wid = 6.;
uniform float glow = 1.;
uniform float t = 0.;
uniform float grid_px = 2.;

void fragment(){
	vec2 uv = hfx_grid(UV, FRAGCOORD.xy, grid_px);
	float bay = hfx_bayer(FRAGCOORD.xy, grid_px);
	vec2 p = (uv - .5) * size;
	float y = abs(p.y) / max(h, .5);
	float body = max(0., 1. - y);
	float jag = (hfx_fbm(vec2(p.y * .13 + 3., 1.7), 3) - .5) * 7. * body * min(1., wid * .25);
	float w = wid * pow(body, .62) + (hfx_fbm(vec2(p.y * .35, t * 1.4), 2) - .5) * 1.6 * body;
	float d = abs(p.x - jag) - w;
	vec4 col = vec4(0.);
	if (body > 0. && d < 0.) {
		vec2 cell = floor(p + vec2(floor(t * 2.) , 0.));
		float s = hfx_h(cell * 1.7 + 11.);
		vec3 c = vec3(.012, .008, .035) + fire[1] * .35 * smoothstep(-4., 0., d);
		if (s > .955) { c = fire[s > .985 ? 7 : 4]; }
		col = vec4(c, 1.);
	}
	float along = smoothstep(1.22, .75, y);
	float br = .55 + .9 * hfx_fbm(vec2(p.y * .10 - t * 2.2, sign(p.x - jag) * 3.), 3);
	float e = exp(-max(d, 0.) * .85) * br * along * step(0., d + .8) * glow;
	float q = e + (bay - .5) * .14;
	if (q > .34) { col = vec4(fire[int(clamp(q * 8.2, 0., 8.))], 1.); }
	else if (col.a < .5) {
		float g = exp(-max(d, 0.) * .085) * .62 * along * glow;
		col = vec4(fire[2] * (floor(clamp(g, 0., 1.) * 7. + bay) / 7.), 0.);
	}
	COLOR = col;
}
