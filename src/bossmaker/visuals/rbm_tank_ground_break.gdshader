shader_type canvas_item;
render_mode unshaded;
// ハンマー使いの「渾身の一撃」で割れた床（rbm_tank_hammer_impact_frame.gd）。
// 新しい絵は使わず、今の戦闘の背景の床を、当たった所から放射状の板に分けて、外側を持ち上げて描く。どの背景でも同じ床に見え、
// 明るさも変わらない。高さは背景の1ドット（2px）単位。手前の高い所から順に調べて、最初に当たった所の色を出す。
uniform sampler2D ground_picture : filter_nearest, repeat_disable;
// 当たった所の、背景の絵の中の位置（ドット）と、この四角の半分の大きさ（ドット）
uniform vec2 contact = vec2(390.0, 237.0);
uniform vec2 half_size = vec2(104.0, 52.0);
uniform vec4 tint : source_color = vec4(1.0);
// 板の持ち上がり（0〜1.3）と、くぼみ・すき間の濃さ（0〜1）
uniform float rise = 0.0;
uniform float depth = 0.0;
const float SQUASH = 0.36;
const float PLATES = 11.0;
const int HIGHEST = 17;
const vec3 SOIL = vec3(0.40, 0.29, 0.20);

float pick(float n) {
	return fract(sin(n * 91.7 + 4.1) * 4375.85);
}

// 床の点（当たった所からのドット）→ x: 高さ、y: 0 = 元のまま / 1 = 板 / 2 = すき間 / 3 = くぼみ
vec2 height_at(vec2 g) {
	vec2 flat_g = vec2(g.x, g.y / SQUASH);
	float r = length(flat_g);
	if (r > 96.0) { return vec2(0.0); }
	float turn = atan(flat_g.y, flat_g.x) / TAU + 0.5;
	float along = turn * PLATES + 0.24 * sin(turn * TAU * 3.0 + 1.3) + 0.06 * sin(r * 0.37);
	float id = mod(floor(along), PLATES);
	float side = fract(along);
	float inner = 20.0 + 9.0 * pick(id + 1.0) + 2.5 * sin(side * 9.0 + id);
	float outer = 52.0 + 32.0 * pick(id + 2.0) + 4.0 * sin(side * 7.0 + id * 2.3);
	if (r < inner) { return vec2(0.0, 3.0); }
	float gap = (1.1 + 0.022 * r) / (TAU * r / PLATES);
	if (side < gap || side > 1.0 - gap) { return vec2(0.0, r < outer * 1.12 ? 2.0 : 0.0); }
	if (r > outer) { return vec2(0.0); }
	return vec2((4.0 + 7.0 * pick(id + 3.0)) * rise * pow((r - inner) / (outer - inner), 1.15), 1.0);
}

vec3 floor_at(vec2 g) {
	return texture(ground_picture, (contact + g + 0.5) / vec2(textureSize(ground_picture, 0))).rgb * tint.rgb;
}

void fragment() {
	vec2 p = floor((UV - 0.5) * 2.0 * half_size);
	COLOR = vec4(0.0);
	for (int k = HIGHEST; k >= 0; k--) {
		vec2 g = p + vec2(0.0, float(k));
		vec2 h = height_at(g);
		float top = floor(h.x + 0.5);
		if (top < float(k)) { continue; }
		vec3 stone = floor_at(g);
		vec2 nearer = height_at(g + vec2(0.0, 1.0));
		// 板の中の1ドットずつの坂は上の面として塗り、板の終わりの段差だけを切り口にする（坂を切り口にすると、しま模様になる）
		bool edge = h.y > 0.5 && h.y < 1.5 && top > 1.5 && (nearer.y < 0.5 || nearer.y > 1.5);
		if (top > float(k) && edge) {
			// 持ち上がった板の手前の切り口（床の色に、下の土の色をまぜる。草の床でも土が見えるように）
			COLOR = vec4(mix(stone, SOIL * tint.rgb, 0.5) * mix(0.34, 0.66, float(k) / top), 1.0);
		} else if (h.y > 2.5) {
			float r = length(vec2(g.x, g.y / SQUASH));
			COLOR = vec4(stone * mix(1.0, mix(0.42, 0.74, smoothstep(4.0, 24.0, r)), depth), 1.0);
		} else if (h.y > 1.5) {
			COLOR = vec4(stone * mix(1.0, 0.26, depth), 1.0);
		} else if (h.y > 0.5) {
			// 板の上の面。手前のふちに1ドットの光
			COLOR = vec4(stone * (edge ? 1.30 : 1.07), 1.0);
		}
		break;
	}
}
