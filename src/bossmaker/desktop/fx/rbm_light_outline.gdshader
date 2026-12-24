shader_type canvas_item;
render_mode unshaded;
// 組み上がる前のカセットの、光の線だけの姿（承認された動画「1_挑戦を押した時」）: ふち・明るさの段差は水色の線、残りは1段おきのうすい縞。
uniform vec2 dots = vec2(570.0, 208.0); // 絵全体の大きさ（ドット）
uniform vec2 cell = vec2(114.0, 104.0); // カセット1本の大きさ（ドット）

vec2 at(vec2 p) {
	return (floor(p) + 0.5) / dots;
}

float lum(vec3 c) {
	return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

void fragment() {
	vec2 p = floor(UV * dots);
	vec2 q = mod(p, cell);
	vec4 a = textureLod(TEXTURE, at(p), 0.0);
	vec4 right = textureLod(TEXTURE, at(p + vec2(1, 0)), 0.0);
	vec4 below = textureLod(TEXTURE, at(p + vec2(0, 1)), 0.0);
	vec4 o = vec4(0.0);
	if (a.a >= 0.5) {
		bool edge = q.x < 1.0 || q.y < 1.0 || q.x >= cell.x - 1.0 || q.y >= cell.y - 1.0;
		if (!edge) {
			edge = min(min(right.a, textureLod(TEXTURE, at(p + vec2(-1, 0)), 0.0).a), min(below.a, textureLod(TEXTURE, at(p + vec2(0, -1)), 0.0).a)) < 0.5;
		}
		if (!edge) {
			float l = lum(a.rgb);
			edge = abs(l - lum(right.rgb)) + abs(l - lum(below.rgb)) > 0.30;
		}
		if (edge) {
			o = vec4(143.0 / 255.0, 216.0 / 255.0, 1.0, 1.0);
		} else if (mod(q.y, 2.0) < 1.0) {
			o = vec4(0.35, 0.65, 0.95, 0.16);
		}
	}
	COLOR = o;
}
