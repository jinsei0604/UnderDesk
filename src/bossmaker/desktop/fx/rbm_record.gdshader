shader_type canvas_item;
render_mode unshaded;
// 回るレコード（rbm_record_view.gd。表示専用）。溝は動かず、光の筋と真ん中のラベルだけが回る。1ドット = 絵の 1/(radius*2+2)。
uniform float ang = 0.0;
uniform float radius = 52.0;
uniform float hole = 19.0;
uniform sampler2D label : filter_nearest;
void fragment() {
	float n = radius * 2.0 + 2.0;
	vec2 d = floor(UV * n) + 0.5 - n * 0.5;
	float r = length(d);
	if (r > radius) discard;
	vec3 c;
	if (r < 1.8) c = vec3(0.82, 0.80, 0.76);
	else if (r < hole) {
		vec2 q = mat2(vec2(cos(ang), -sin(ang)), vec2(sin(ang), cos(ang))) * d;
		c = textureLod(label, q / (hole * 2.0) + 0.5, 0.0).rgb;
		if (r > hole - 1.6) c *= 0.72;
	} else {
		float g = mod(floor(r), 3.0) < 1.0 ? 0.045 : 0.085;
		if (r > radius - 1.5) g = 0.20;
		if (abs(r - hole - 3.0) < 1.0 || abs(r - 38.0) < 0.6 || abs(r - 49.0) < 0.6) g = 0.02;
		float a = atan(d.y, d.x);
		float w = pow(abs(cos(a - 0.70)), 26.0) + 0.55 * pow(abs(cos(a - 0.70 + 0.42)), 60.0); // 光の当たる所（動かない）
		float wob = 0.85 + 0.15 * sin(a * 3.0 + ang * 3.0);
		g += w * wob * (mod(floor(r), 2.0) < 1.0 ? 0.42 : 0.26);
		c = vec3(g, g, g * 1.08);
	}
	COLOR = vec4(c, 1.0);
}
