shader_type canvas_item;
render_mode unshaded;
// 挑戦状が封蝋の所から燃えていく（表示専用。2026-12-25 ユーザーが動画で決めた「燃える挑戦状」。試作 vc2.gd の BURN と同じ式）:
// 燃えた所は透明（下が見える）、ふちは炎と焦げ、まだの所は紙の絵。1ドットごとに色を決める。
// テレビの挑戦状（rbm_author_tv.gd）と、勝った後の手紙（rbm_letter_page_burn.gd）で使う。
uniform sampler2D paper : filter_nearest, repeat_disable;
uniform vec4 part = vec4(0.0, 0.0, 1.0, 1.0);   // 紙の絵の中で使う所（0〜1 の 左・上・幅・高さ）
uniform vec2 dots = vec2(640.0, 360.0);          // 紙の大きさ（ドット）
uniform vec2 from = vec2(504.0, 278.0);          // 燃え始める所（ドット）
uniform float r = -400.0;                        // 燃え広がった半径（ドット）
uniform float time = 0.0;

float hs(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float ns(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(hs(i), hs(i + vec2(1.0, 0.0)), f.x), mix(hs(i + vec2(0.0, 1.0)), hs(i + vec2(1.0, 1.0)), f.x), f.y); }
float fb(vec2 p) { float a = 0.5, s = 0.0; for (int i = 0; i < 4; i++) { s += a * ns(p); p = p * 2.03 + 17.1; a *= 0.5; } return s; }
float bay(vec2 p) { ivec2 q = ivec2(p) & ivec2(3); int m[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5}; return (float(m[q.y * 4 + q.x]) + 0.5) / 16.0 - 0.5; }
float far(vec2 p) { return length((p - from) * vec2(1.0, 1.12)) - r; }
float dd(vec2 p) { return far(p) + (fb(p * 0.016) - 0.5) * 170.0 + (fb(p * 0.075 + 9.0) - 0.5) * 46.0; }

void fragment() {
	vec2 p = floor(UV * dots);
	vec4 col = texture(paper, part.xy + UV * part.zw);
	float rough_d = far(p);
	if (rough_d > 200.0) {          // まだ火が届かない（ゆらぎは最大 ±108、焦げは 83 まで）
		COLOR = vec4(col.rgb, 1.0);
	} else if (rough_d < -190.0) {  // 燃えきった
		COLOR = vec4(0.0);
	} else {
		float d = dd(p);
		float jit = bay(p) * 3.0;
		if (d < 0.0) {
			float up = dd(p + vec2(0.0, 16.0));
			float near = smoothstep(-46.0, 0.0, max(d, min(up, 0.0) * 0.75));
			float fl = fb(vec2(p.x * 0.050, p.y * 0.030 + time * 3.2)) * near * 1.75 + bay(p) * 0.05;
			COLOR = fl > 0.80 ? vec4(1.0, 0.95, 0.62, 1.0) : fl > 0.66 ? vec4(1.0, 0.70, 0.20, 1.0) : fl > 0.55 ? vec4(0.92, 0.36, 0.08, 1.0) : fl > 0.48 ? vec4(0.50, 0.12, 0.05, 1.0) : vec4(0.0);
		} else if (d + jit < 3.5) COLOR = vec4(1.0, 0.90, 0.52, 1.0);
		else if (d + jit < 7.5) COLOR = vec4(0.96, 0.44, 0.10, 1.0);
		else if (d + jit < 12.0) COLOR = vec4(0.46, 0.12, 0.05, 1.0);
		else if (d + jit < 21.0) COLOR = vec4(0.10, 0.045, 0.030, 1.0);
		else {
			float k = floor(clamp(1.0 - (d - 21.0) / 62.0, 0.0, 1.0) * 5.0 + 0.5 + bay(p) * 0.9) / 5.0;
			COLOR = vec4(mix(col.rgb, col.rgb * vec3(0.36, 0.21, 0.11), k), 1.0);
		}
	}
}
