shader_type canvas_item;
render_mode world_vertex_coords;
// 機械武者（覚醒後）の耐久勝利「墨に還る」（rbm_survival_musha_awakened.gd、2026-12-05 採用）: 死んだ後、体が墨のように溶けて消える。表示専用。
// 絵は伸縮・回転しない。上から墨が染みて黒くなり（stain）、その少し後ろから、墨が垂れ落ちるように消えていく（melt）。
// 染みの先は 4px の列ごとに長さの違う縦の筋（垂れる墨）、消える縁はなだらかな波と 2px の格子の市松（ドットの柔らかい縁）。座標はステージの座標（world_vertex_coords）。
uniform float top_y = 0.0;
uniform float foot_y = 200.0;
uniform float stain = 0.0; // 0〜1: 墨が染みた深さ（上から）
uniform float melt = 0.0;  // 0〜1: 消えた深さ（上から）
uniform float desat = 0.0; // 0〜1: 色を抜く
uniform vec4 ink_col : source_color = vec4(0.055, 0.048, 0.062, 1.0);
uniform vec4 wet_col : source_color = vec4(0.32, 0.05, 0.07, 1.0);

varying vec2 wpos;
varying vec4 vcol;

void vertex() {
	wpos = VERTEX;
	vcol = COLOR;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec4 c = texture(TEXTURE, UV) * vcol;
	vec2 px = floor(wpos / 2.0);
	float h = (wpos.y - top_y) / max(1.0, foot_y - top_y);
	float col_r = hash(vec2(floor(wpos.x / 4.0), 7.0));
	float pn = hash(px);
	// 消える: 縁はなだらかな波（12px ごとの値をつなぐ）。細い列の筋にすると上向きのトゲ（黒い炎・草）に見えるため
	if (melt > 0.0) {
		float xn = wpos.x / 12.0;
		float wave = mix(hash(vec2(floor(xn), 3.0)), hash(vec2(floor(xn) + 1.0, 3.0)), smoothstep(0.0, 1.0, fract(xn)));
		float mf = melt * 1.3 - 0.15 + (wave - 0.5) * 0.14 * min(1.0, melt * 4.0);
		float mh = h + (pn - 0.5) * 0.03;
		if (mh < mf) {
			discard;
		}
		if (mh < mf + 0.035 && mod(px.x + px.y, 2.0) < 1.0) {
			discard;
		}
	}
	float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	c.rgb = mix(c.rgb, vec3(l) * vec3(0.95, 0.95, 1.0), desat);
	// 染みる: 消える所より先に、墨が下へ染みていく。染みの先だけ深紅の濡れた色
	if (stain > 0.0) {
		float sf = stain * 1.3 - 0.1 + (col_r - 0.5) * 0.3 * min(1.0, stain * 3.0);
		float sh = h + (pn - 0.5) * 0.1;
		if (sh < sf) {
			c.rgb = mix(ink_col.rgb, wet_col.rgb, step(sf - 0.03, sh));
		}
	}
	COLOR = c;
}
