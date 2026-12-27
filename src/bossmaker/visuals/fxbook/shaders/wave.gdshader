shader_type canvas_item;
render_mode blend_premul_alpha;
#include "res://src/bossmaker/visuals/hero_boss/shaders/hfx.gdshaderinc"
// 床や空気を走る衝撃の波（2026-12-26）。きれいな楕円の線にしない: 先頭は場所によって太さも明るさも変わってとぎれ、
// 形も少しゆがむ。後ろは進む向きに流れた、ちりのようなやわらかい筋。手前ほど厚い。
uniform vec2 size = vec2(400., 200.);
uniform vec2 center = vec2(200., 100.);
uniform float radius = 60.;
uniform float lead = 3.;
uniform float trail = 26.;
uniform float squash = .32;
uniform float seed = 0.;
uniform float power = 1.;
uniform float gaps = .5;
uniform vec3 pal[5];
// 出す向き（rad）と幅。幅が 7 より小さい時だけ、その向きの扇だけに出す
uniform float dir = 0.;
uniform float arc = 7.;
// 1 = 線の端とちりを、網点でなく透明度で薄くする（登場・撃破）
uniform float smooth_a = 0.;
void fragment(){
	vec2 uv = hfx_grid(UV, FRAGCOORD.xy, 2.);
	vec2 p = (uv * size - center) / vec2(1., squash);
	float r = length(p);
	COLOR = vec4(0.);
	float d = radius - r;
	if (d > -lead * 2. - 10. - radius * .08 && d < trail * 2.2 + radius * .08) {
		float ang = atan(p.y, p.x);
		vec2 cs = vec2(cos(ang), sin(ang));
		float bay = hfx_bayer(FRAGCOORD.xy, 2.);
		float near = squash < .95 ? .70 + .45 * smoothstep(-1., 1., cs.y) : 1.;
		float n = hfx_fbm(cs * 2.3 + vec2(seed, seed * .7), 3);
		float n2 = hfx_fbm(cs * (5. + radius * .02) + vec2(seed * 3., 2.), 2);
		float dd = d + (n - .5) * (8. + radius * .15) + (n2 - .5) * (5. + radius * .03);
		// 向きによる濃さ。強い所と、とぎれる所
		float seg = smoothstep(.36, .64, n * .62 + n2 * .38);
		float pw = power * mix(.55 + .45 * seg, seg, gaps);
		if (arc < 6.9) {
			float da = abs(mod(ang - dir + PI, TAU) - PI);
			pw *= smoothstep(arc * .5, arc * .14, da);
		}
		float l = lead * near * (.35 + 1.35 * seg);
		vec3 c = vec3(0.);
		float a = 0.;
		bool soft = smooth_a > .5;
		if (dd >= -l && dd < l) {
			float k = 1. - abs(dd) / l;
			float v = pw * (.35 + .75 * k);
			if (soft) {
				float s = floor(smoothstep(.22, .62, v) * 6. + .5) / 6.;
				c = pal[clamp(int(.6 + v * 3.6 + bay * .5), 0, 4)];
				COLOR = vec4(c * s, s);
			} else if (v > .24 + bay * .5) {
				c = pal[clamp(int(.6 + v * 3.6 + bay * .5), 0, 4)];
				a = 1.;
			}
		} else if (dd >= l) {
			// 巻き上げられたちり: 筋にせず、むらのあるやわらかい帯。先頭に近いほど濃い
			float u = (dd - l) / max(trail * near * (.45 + 1.1 * n), 1.);
			if (u < 1.) {
				vec2 fp = (uv * size - center) * vec2(1., mix(1., 1.9, step(squash, .6)));
				float k = hfx_fbm(fp * .060 - cs * radius * .034 + vec2(seed * 3.1, seed), 3);
				k = smoothstep(.34, .70, k);
				float dens = pw * k * pow(1. - u, 1.1) * 1.15;
				if (soft) {
					float s = floor(smoothstep(.06, .66, dens) * 7. + .5) / 7. * .80;
					float g = (1. - u) * (1. - u) * pw * .10;
					c = pal[clamp(int(dens * 2.7 + .2), 0, 3)];
					COLOR = vec4(c * s + pal[2] * g * (1. - s), s);
				} else if (dens > .10 + bay * .72) {
					c = pal[clamp(int(dens * 2.7 + bay * .4), 0, 3)];
					a = 1.;
				} else {
					// 押し出された空気のごく薄い明るさ
					float g = floor((1. - u) * (1. - u) * pw * 5. + bay) / 5.;
					COLOR = vec4(pal[2] * g * .12, 0.);
				}
			}
		}
		if (a > .5) { COLOR = vec4(c, 1.); }
	}
}
