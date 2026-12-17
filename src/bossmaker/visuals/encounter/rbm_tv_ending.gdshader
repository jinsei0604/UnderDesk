shader_type canvas_item;
// 挑戦の戦闘の終わり（rbm_tv_ending.gd。表示専用）: 戦闘の画面がテレビの中へ引いていき、網の目で終わりの絵に替わる。
// 戦闘の画面は GPU の中の画面のテクスチャとして読むだけ（CPU へ読み出さない）。キャンバス 1280×720 の座標で計算する。
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform sampler2D picture_tex : filter_linear, repeat_disable;   // 終わりの絵（640×360）
uniform sampler2D room_tex : filter_nearest, repeat_disable;     // 部屋（640×360）
uniform vec2 room_at = vec2(0.0);
uniform float zoom = 2.5;
uniform vec4 hole = vec4(0.0, 0.0, 1280.0, 720.0);   // テレビの画面の場所
uniform float glass = 0.0;                            // 走査線の濃さ
uniform float swap = 0.0;                             // 0=戦闘の画面 1=終わりの絵
const vec2 C = vec2(1280.0, 720.0);
const vec2 P = vec2(640.0, 360.0);

float bayer(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[y * 4 + x]) + 0.5) / 16.0;
}

void fragment() {
	vec2 p = UV * C;
	vec3 col = texture(room_tex, clamp((p - room_at) / (C * zoom), 0.001, 0.999)).rgb;
	vec2 r = (p - hole.xy) / hole.zw;
	// ドットの境目だけをなめらかに（どの拡大でもドットの太さがそろって見える）
	vec2 q = clamp(r, 0.0, 1.0) * P;
	vec2 f = max(fwidth(q), vec2(0.0001));
	vec2 s = floor(q + 0.5);
	vec3 picture = texture(picture_tex, (s + clamp((q - s) / f, -0.5, 0.5)) / P).rgb;
	if (r.x >= 0.0 && r.y >= 0.0 && r.x < 1.0 && r.y < 1.0) {
		vec3 battle = texture(screen_tex, r).rgb;
		col = bayer(floor(r * vec2(320.0, 180.0))) < swap ? picture : battle;
		col *= 1.0 - 0.10 * glass * step(2.0, mod(p.y, 4.0));
	}
	COLOR = vec4(col, 1.0);
}
