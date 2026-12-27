shader_type canvas_item;
render_mode blend_premul_alpha;
#include "res://src/bossmaker/visuals/hero_boss/shaders/hfx.gdshaderinc"
// 燃える光の輪（2026-12-26）。輪の上を光の濃い所が回り、外側へ細い炎が立つ。front>0.5 は手前の半分だけ、<-0.5 は奥の半分だけ描く。
uniform vec2 size = vec2(160., 80.);
uniform vec2 center = vec2(80., 40.);
uniform float radius = 30.;
uniform float thick = 3.;
uniform float flare = 9.;
uniform float squash = .32;
uniform float spin = 0.;
uniform float power = 1.;
uniform float seed = 0.;
uniform float front = 0.;
uniform vec3 pal[6];
uniform float glow = .6;
uniform vec3 glow_col = vec3(1., .75, .3);
// 1 = 光のにじみを網点にしない（登場・撃破）
uniform float smooth_a = 0.;
void fragment(){
	vec2 uv = hfx_grid(UV, FRAGCOORD.xy, 2.);
	vec2 o = uv * size - center;
	COLOR = vec4(0.);
	if (front * o.y >= 0.) {
		vec2 p = o / vec2(1., squash);
		float r = length(p);
		float ang = atan(p.y, p.x);
		vec2 cs = vec2(cos(ang - spin), sin(ang - spin));
		float bay = hfx_bayer(FRAGCOORD.xy, 2.);
		float n = hfx_fbm(cs * 2.6 + vec2(seed, spin * .9), 3);
		float run = .6 + .4 * sin(ang * 3. - spin * 5. + n * 4.);
		float d = r - radius;
		float w = thick * (.7 + .5 * run);
		float t = 1. - abs(d) / max(w, .5);
		if (d > 0.) {
			float fl = hfx_fbm(vec2(ang * 9. + seed, d * .10 - spin * 6.), 3);
			t = max(t, 1. - d / max(flare * (.25 + 1.5 * fl) * run, .5) - .18);
		}
		t *= power;
		if (t > .10 + bay * .14) {
			COLOR = vec4(pal[int(floor(clamp(t * 1.12, 0., .999) * 6.))], 1.);
		} else {
			float g = clamp(exp(-max(abs(d) - w, 0.) / (flare * 1.1 + 4.)) * glow * power, 0., 1.);
			g = smooth_a > .5 ? max(g - .03, 0.) : floor(g * 7. + bay) / 7.;
			COLOR = vec4(glow_col * g * .55, 0.);
		}
	}
}
