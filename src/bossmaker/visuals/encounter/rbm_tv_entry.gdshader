shader_type canvas_item;
// 挑戦の戦闘への入り（rbm_tv_entry.gd。表示専用）: 暗い部屋とテレビの画面（mode 0）→ 題の画面の看板が開いて戦闘が見える（mode 1）。
// 戦闘の画面は GPU の中の画面のテクスチャとして読むだけ（CPU へ読み出さない）。キャンバス 1280×720 の座標で計算する。
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform sampler2D title_tex : filter_nearest, repeat_disable;   // 題の画面（320×180）
uniform sampler2D room_tex : filter_nearest, repeat_disable;    // テレビの無い部屋（640×360）
uniform int mode = 0;
uniform float time = 0.0;
uniform vec2 room_at = vec2(0.0);   // 部屋の左上（画面の px）
uniform float zoom = 1.0;           // 部屋の拡大（テレビへ寄る）
uniform float light = 0.0;          // 部屋の明るさ
uniform vec4 hole = vec4(0.0);      // テレビの画面の場所（画面の px）
uniform float on = 0.0;             // 0=電源が切れている 1=ついた
uniform float noise = 0.0;          // 砂嵐の混ざり
uniform float glass = 1.0;          // 走査線の濃さ
uniform bool show_battle = false;
uniform vec4 win = vec4(0.0, 0.0, 1280.0, 720.0);  // 開いた所（画面の px）
uniform float cover = 0.0;          // 開き始めの、看板の色
uniform vec3 cover_top = vec3(0.3);
uniform vec3 cover_bottom = vec3(0.1);
uniform float back = 1.0;           // 開いた所の外（題の画面）の明るさ
const vec2 C = vec2(1280.0, 720.0);

float h2(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x * 7.13 + p.y * 3.7);
}

vec3 title_at(vec2 p) {
	return texture(title_tex, clamp(p / C, 0.001, 0.999)).rgb;
}

vec3 snow(vec2 p) {
	float seed = floor(time * 30.0);
	float v = h2(vec2(floor(p.x / 4.0), floor(p.y / 2.0)) + vec2(seed * 17.0, seed * 31.0));
	v = 0.05 + pow(v, 1.7) * 0.62 * (0.82 + 0.18 * sin(p.y * 0.012 - time * 9.0));
	return vec3(v * 0.94, v * 0.98, v * 1.05);
}

void fragment() {
	vec2 p = UV * C;
	vec3 col = vec3(0.0);
	if (mode == 0) {
		col = texture(room_tex, clamp((p - room_at) / (C * zoom), 0.001, 0.999)).rgb * light;
		if (on > 0.0 && p.x >= hole.x && p.y >= hole.y && p.x < hole.x + hole.z && p.y < hole.y + hole.w) {
			vec2 r = (p - hole.xy) / hole.zw;
			// 電源が入る: 横の線が伸び、上下に開く
			float w = clamp(on / 0.35, 0.0, 1.0);
			float h = on < 0.35 ? 0.014 : mix(0.014, 1.0, floor((on - 0.35) / 0.65 * 6.0 + 0.5) / 6.0);
			col = vec3(0.024, 0.024, 0.036);
			if (abs(r.x - 0.5) < w * 0.5 && abs(r.y - 0.5) < h * 0.5) {
				vec2 x = vec2(r.x, (r.y - 0.5) / h + 0.5) * C;
				float tick = floor(time * 30.0);
				x.x += (h2(vec2(floor(p.y / 8.0), tick)) - 0.5) * 90.0 * min(noise, 0.5);
				col = title_at(x);
				if (h2(floor(p / vec2(4.0, 2.0)) + tick * 13.0) < noise) {
					col = snow(p);
				}
				col *= 1.0 - 0.24 * glass * step(2.0, mod(p.y, 4.0));
				col = mix(col, vec3(0.86, 0.92, 1.0), clamp(1.0 - (on - 0.35) / 0.5, 0.0, 1.0) * 0.8);
			}
		}
	} else {
		col = title_at(p) * back;
		if (show_battle && p.x >= win.x && p.y >= win.y && p.x < win.x + win.z && p.y < win.y + win.w) {
			col = texture(screen_tex, SCREEN_UV).rgb;
			float band = floor((p.y - win.y) / win.w * 12.0) / 11.0;
			col = mix(col, mix(cover_top, cover_bottom, band), cover);
		}
	}
	COLOR = vec4(col, 1.0);
}
