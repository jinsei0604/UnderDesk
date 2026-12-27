shader_type canvas_item;
render_mode blend_premul_alpha;
#include "res://src/bossmaker/visuals/hero_boss/shaders/hfx.gdshaderinc"
// 爪・刃の斬撃（2026-12-26）。外側の縁は鋭く白熱し、内側は刃の通った向きの筋になってちぎれる。両端は細く消える。
// arcs: x,y=弧の中心 z=半径 w=太さ / angs: x=始まりの角 y=終わりの角
uniform vec2 size = vec2(160.);
uniform vec4 arcs[6];
uniform vec2 angs[6];
uniform int count = 3;
uniform float grow = 1.;
uniform float decay = 0.;
uniform float seed = 0.;
uniform vec3 pal[6];
// 白い縁の細さ（1=ふつう。小さいほど縁だけが白く、内側は暗い） / 光のにじみが刃の幅のどこから始まるか
uniform float curve = 1.;
uniform float halo_in = .5;
uniform float glow = .5;
uniform vec3 glow_col = vec3(1., .7, .3);
// 1 = 光のにじみを網点にしない（登場・撃破）
uniform float smooth_a = 0.;
void fragment(){
	vec2 uv = hfx_grid(UV, FRAGCOORD.xy, 2.);
	vec2 p = uv * size;
	float bay = hfx_bayer(FRAGCOORD.xy, 2.);
	float best = 0.;
	float gl = 0.;
	for (int i = 0; i < count; i++) {
		vec4 a = arcs[i];
		vec2 q = p - a.xy;
		float r = length(q);
		if (abs(r - a.z) > a.w * 2.5 + 14.) { continue; }
		float mid = (angs[i].x + angs[i].y) * .5;
		float half_a = abs(angs[i].y - angs[i].x) * .5;
		float da = mod(atan(q.y, q.x) - mid + PI, TAU) - PI;
		float u = clamp(.5 + .5 * da / half_a * sign(angs[i].y - angs[i].x), -.2, 1.2);
		float body = sin(clamp(u, 0., 1.) * PI);
		float w = a.w * pow(body, .62) * (1. - decay * .55);
		if (w <= .4 || u > grow) {
			float g0 = exp(-abs(r - a.z) / 7.) * smoothstep(-.2, .25, u) * smoothstep(1.2, .75, u);
			gl = max(gl, g0 * (1. - decay) * step(u, grow));
			continue;
		}
		float inn = a.z - r;
		// 筋: 弧に沿って長く、刃の幅の向きに細かい
		float st = hfx_fbm(vec2(inn * .42 + float(i) * 7. + seed, u * 3.2 - decay * 1.5), 3);
		float t = 0.;
		if (inn >= -.8 && inn < w * 1.45) {
			float x = inn / w;
			if (curve < .999) { x = pow(max(x, 0.), curve); }
			t = 1.12 - x;
			t += (st - .5) * (.55 + 1.1 * decay) * smoothstep(0., w * .5, inn + .6);
			t -= decay * (1.05 - .5 * u) * (.45 + 1.1 * st);
		}
		best = max(best, t);
		gl = max(gl, exp(-max(abs(inn) - w * halo_in, 0.) / 7.) * body * (1. - decay));
	}
	COLOR = vec4(0.);
	if (best > .12 + bay * .12) {
		COLOR = vec4(pal[int(floor(clamp(best * .98, 0., .999) * 6.))], 1.);
	} else if (glow > 0.) {
		float g = clamp(gl * glow, 0., 1.);
		g = smooth_a > .5 ? max(g - .03, 0.) : floor(g * 7. + bay) / 7.;
		COLOR = vec4(glow_col * g * .6, 0.);
	}
}
