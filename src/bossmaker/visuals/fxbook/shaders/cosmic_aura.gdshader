shader_type canvas_item;
render_mode blend_premul_alpha;
#include "res://src/bossmaker/visuals/hero_boss/shaders/hfx.gdshaderinc"
// 体の輪郭から立ち上る宇宙のガス。足元から頭の上まで全身を包み、筋は体のまわりをゆっくり回りながら昇る。
// TEXTURE（RBMHeroDarkAura.compute_field）: r=上へ伸びやすい距離、g=全方向で同じ距離（64ドットで1）、b・a=一番近い体の点。
uniform vec3 pal[9];
uniform vec3 gas[3];
uniform float flow = 0.;
uniform float power = 1.;
// 体のどの高さまで届いたか（0=足元、1=頭の上まで全部）
uniform float rise = 1.;
uniform float seed = 0.;
uniform vec2 foot = vec2(70., 124.);
uniform float body_h = 58.;

void fragment(){
	vec2 ts = vec2(textureSize(TEXTURE, 0));
	vec2 px = floor(UV * ts) + .5;
	vec4 f = texture(TEXTURE, px / ts);
	float d = f.r * 64.;
	float iso = f.g * 64.;
	COLOR = vec4(0.);
	if (power > .001 && d < 63.) {
		float bay = hfx_bayer(px * 2., 2.);
		vec2 src = f.ba * (ts - 1.) + .5;
		float h = foot.y - px.y;
		float hs = foot.y - src.y;
		float sx = px.x - foot.x;
		// 体を芯にした円柱へ巻いた座標。昇りながら少しずつ横へ流れるので、体のまわりを回って見える
		float ang = asin(clamp(sx / 48., -1., 1.));
		float turn = ang * 1.5 - flow * .32 + h * .009;
		float n1 = hfx_fbm(vec2(turn * 3.4 + seed, h * .036 - flow * 1.25), 4);
		float n2 = hfx_fbm(vec2(turn * 8.0 - seed + n1 * 1.2, h * .075 - flow * 2.3), 3);
		// 体のきわ 0 → ガスの端 1。頭の上でいちばん長く、足元で短い
		float head = smoothstep(26., 56., hs);
		float up_to = smoothstep(-.10, .10, rise * 1.2 - .1 - hs / body_h + (n1 - .5) * .3);
		float env = power * (10.5 + 9.5 * head) * (.80 + .20 * smoothstep(0., 20., hs)) * up_to;
		// 頭の真上へ向けて細くなる
		float u = (d + abs(px.x - src.x) * .30 * smoothstep(4., 20., d) + abs(sx) * .10 * smoothstep(8., 20., d)) / max(env, .01);
		// 肩から上は、しずくの形に細くまとまる（左右の先が四角く残らないように）
		u += max(0., abs(sx) - mix(25., 1., smoothstep(36., 96., h)) + (n1 - .5) * 14.) * .060;
		float v = (1. - u) + (n1 - .5) * 1.75 * smoothstep(0., .30, u) + (n2 - .5) * .75 * smoothstep(.06, .5, u);
		v *= smoothstep(2.1, 1.3, u) * step(.05, up_to);
		if (v > .03) {
			float e = v * v * .50 + v * .20;
			// 体のきわは白く光り、体の形がはっきり浮かぶ
			e += .50 * exp(-iso * .75) * min(power, 1.3);
			float q = e + (bay - .5) * .09;
			vec3 c = pal[int(clamp(q * 8.6, 0., 8.))];
			float fil = abs(n2 - .52);
			if (fil < .040 && e > .15 && e < .60 && iso > 2.) { c = gas[fil < .012 ? 2 : (fil < .026 ? 1 : 0)]; }
			// ガスの中の星（ゆっくり昇り、またたく）
			float s = hfx_h(vec2(px.x, px.y + floor(flow * 11.)) + 3.7);
			if (s > .978 && e < .62) {
				float tw = .5 + .5 * sin(flow * (4. + 9. * fract(s * 531.)) + s * 900.);
				c = mix(c, vec3(.93, .95, 1.), tw);
			}
			if (bay < smoothstep(.02, .15, e)) { COLOR = vec4(c, 1.); }
			else { COLOR = vec4(pal[3] * clamp(e * 1.5, 0., .3), 0.); }
		} else {
			float g = exp(-max(u - .8, 0.) * 1.7) * .20 * min(power, 1.4) * up_to;
			COLOR = vec4(pal[3] * floor(g * 36. + bay) / 36., 0.);
		}
	}
}
