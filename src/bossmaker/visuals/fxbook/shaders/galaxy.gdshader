shader_type canvas_item;
render_mode blend_premul_alpha;
#include "res://src/bossmaker/visuals/hero_boss/shaders/hfx.gdshaderinc"
// 斜めから見た渦巻銀河。腕と一緒に回る座標で雲を読むので、筋が腕に沿って流れる。
uniform vec3 pal[9];
uniform vec3 gas[3];
uniform vec2 size = vec2(400., 160.);
uniform float radius = 180.;
uniform float squash = .30;
uniform float tilt = 0.;
uniform float phase = 0.;
uniform float power = 1.;
uniform float wind = 4.4;
uniform float part = 0.;
uniform float reach = 9.;
uniform float core = 1.;
uniform float seed = 0.;
uniform float grid_px = 2.;
// 1 = 縁を網点にしない（登場・撃破）
uniform float smooth_a = 0.;

void fragment(){
	vec2 uv = hfx_grid(UV, FRAGCOORD.xy, grid_px);
	float bay = hfx_bayer(FRAGCOORD.xy, grid_px);
	vec2 s = (uv - .5) * size / max(radius, 1.);
	float ct = cos(tilt);
	float st = sin(tilt);
	s = vec2(ct * s.x + st * s.y, -st * s.x + ct * s.y);
	vec2 p = vec2(s.x, s.y / squash);
	float r = length(p);
	vec4 col = vec4(0.);
	bool here = !(part < -.5 && p.y > 0.) && !(part > .5 && p.y <= 0.);
	if (r < 1.2 && here) {
		float w = -phase + log(r + .07) * wind * .5;
		vec2 q = vec2(cos(w) * p.x - sin(w) * p.y, sin(w) * p.x + cos(w) * p.y);
		float n = hfx_fbm(q * vec2(4.2, 7.0) + seed, 4);
		float n2 = hfx_fbm(q * vec2(9., 14.) - seed + 7.3, 3);
		float aq = atan(q.y, q.x) + (n - .5) * 1.5;
		float arm = pow(.5 + .5 * cos(2. * aq), 1.8);
		float lane = smoothstep(.55, .98, .5 + .5 * cos(2. * aq + 1.25)) * smoothstep(.10, .30, r);
		float fall = exp(-r * 1.55) * smoothstep(1.10, .50, r);
		float d = fall * (.16 + 1.75 * arm) * (.18 + 1.65 * n) * (1. - .75 * lane * (.4 + n2));
		d += exp(-r * r * 30.) * core;
		d *= power * smoothstep(reach, reach * .72, r);
		float e = d + (smooth_a > .5 ? 0. : (bay - .5) * .11);
		vec3 c = pal[int(clamp(e * 8.8, 0., 8.))];
		if (smooth_a > .5) {
			float x = clamp(d * 8.8, 0., 7.999);
			c = mix(pal[int(x)], pal[int(x) + 1], smoothstep(.5, 1., fract(x)));
		}
		if (n2 > .58 && arm > .35 && r > .16 && e > .13 && e < .85) {
			c = gas[clamp(int((n2 - .58) * 15.), 0, 2)];
		}
		if (smooth_a > .5) {
			float k = smoothstep(.055, .20, d);
			col = vec4(c, 1.) * k + vec4(pal[2] * clamp(d * 1.6, 0., .5), 0.) * (1. - k);
		}
		else if (bay < smoothstep(.055, .20, d)) { col = vec4(c, 1.); }
		else { col = vec4(pal[2] * clamp(d * 1.6, 0., .5), 0.); }
	}
	COLOR = col;
}
