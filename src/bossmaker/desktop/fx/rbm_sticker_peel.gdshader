shader_type canvas_item;
render_mode unshaded;
// ラベルのシールをはがす（承認された動画「2_ボス作成を押した時」）: 折れ線（法線 n・位置 d）より手前は台紙からはがれ、白い裏が折り返して見える。
uniform sampler2D art : filter_nearest;
uniform vec2 area = vec2(300.0, 230.0); // この四角の大きさ（ドット）
uniform vec2 at = vec2(40.0, 130.0);    // シールの左上
uniform vec2 size = vec2(88.0, 60.0);
uniform vec2 n = vec2(0.8601, -0.5101);
uniform float d = -999.0;

float a_at(vec2 q) {
	vec2 u = (floor(q - at) + 0.5) / size;
	if (u.x < 0.0 || u.y < 0.0 || u.x > 1.0 || u.y > 1.0) {
		return 0.0;
	}
	return textureLod(art, u, 0.0).a;
}

// 裏側に見える形（絵の透明な所を少し太らせて、型抜きのシールに見せる）
float back(vec2 q) {
	float m = 0.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			m = max(m, a_at(q + vec2(float(i), float(j))));
		}
	}
	return m;
}

void fragment() {
	vec2 q = floor(UV * area) + 0.5;
	float s = dot(q, n) - d;
	vec4 c = vec4(0.0);
	if (s >= 0.0) {
		vec2 u = (floor(q - at) + 0.5) / size;
		if (u.x >= 0.0 && u.y >= 0.0 && u.x <= 1.0 && u.y <= 1.0) {
			c = textureLod(art, u, 0.0);
		}
		// めくれた分の影
		vec2 sh = q + vec2(-2.0, -4.0);
		float s2 = dot(sh, n) - d;
		if (s2 >= -3.0 && back(sh - 2.0 * s2 * n) > 0.5) {
			c.rgb = mix(vec3(0.12, 0.09, 0.07), c.rgb, c.a * 0.62);
			c.a = max(c.a, 0.24);
		}
		vec2 pq = q - 2.0 * s * n;
		if (back(pq) > 0.5) {
			float k = clamp(s / 22.0, 0.0, 1.0);
			float shade = s < 2.0 ? 0.80 : (k < 0.35 ? 0.90 : (k < 0.7 ? 0.97 : 1.0));
			c = vec4(vec3(0.985, 0.975, 0.95) * shade, 1.0);
			if (back(pq + vec2(0.0, 2.0)) < 0.5 || back(pq + vec2(2.0, 0.0)) < 0.5) {
				c.rgb *= 0.86;
			}
		}
	}
	COLOR = c;
}
