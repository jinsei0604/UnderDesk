shader_type canvas_item;
render_mode unshaded;
// 黒と金の会員証の上を、斜めの光が左から右へ走る（rbm_black_card.gd。表示専用）。下の絵の明るい所ほど強く光る。
uniform sampler2D screen : hint_screen_texture, filter_nearest, repeat_disable;
// 会員証の形（角が落ちている所は光らせない）
uniform sampler2D card : filter_nearest, repeat_disable;
uniform vec2 dots = vec2(553.0, 182.0);
uniform float pos = -999.0;
uniform float wide = 16.0;

float bay(vec2 p) {
	ivec2 q = ivec2(p) & ivec2(3);
	int m[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[q.y * 4 + q.x]) + 0.5) / 16.0;
}
void fragment() {
	vec2 p = floor(UV * dots);
	float x = p.x + p.y * 0.6 - pos;
	float b = exp(-pow(x / wide, 2.0)) + 0.45 * exp(-pow((x + wide * 2.6) / (wide * 0.4), 2.0));
	b = floor(b * 4.0 + bay(p) * 0.9) / 4.0;
	vec3 under = textureLod(screen, SCREEN_UV, 0.0).rgb;
	float l = dot(under, vec3(0.30, 0.55, 0.15));
	COLOR = vec4(under + b * (0.16 + 0.75 * l) * vec3(1.0, 0.95, 0.78) * 0.9, step(0.5, texture(card, UV).a) * step(0.01, b) * COLOR.a);
}
