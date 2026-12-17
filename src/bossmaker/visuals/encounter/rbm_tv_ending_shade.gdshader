shader_type canvas_item;
// 挑戦で全滅した時（rbm_tv_ending.gd。表示専用）: 5段で色が抜けて赤黒く沈み、ボスのまわりだけ網の目の明かりが残る。
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float k = 0.0;                        // 0=ふだん 1=沈みきった
uniform vec2 spot = vec2(800.0, 400.0);       // ボスの体の真ん中（1280×720 の座標）

float bayer(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[y * 4 + x]) + 0.5) / 16.0;
}

void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	vec2 p = floor(UV * vec2(640.0, 360.0));
	float l = dot(c, vec3(0.30, 0.55, 0.15));
	vec3 dark = mix(vec3(0.035, 0.012, 0.045), vec3(0.50, 0.17, 0.20), pow(l, 0.9));
	float v = (1.25 - length((p * 2.0 - spot) / vec2(250.0, 215.0))) * 3.0;
	float lit = clamp((floor(v) + step(bayer(p), fract(v))) / 3.0, 0.0, 1.0);
	vec3 boss = c * vec3(0.98, 0.84, 0.86);
	COLOR = vec4(mix(c, mix(dark, boss, lit), k), 1.0);
}
