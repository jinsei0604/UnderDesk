shader_type canvas_item;
render_mode unshaded;
// 挑戦の戦闘の終わり（rbm_tv_ending.gd。表示専用）: 戦闘の画面が木のテレビの中へ引いていき、網の目で終わりの絵に替わる。
// 部屋とテレビは、差し込む場面（rbm_cassette_insert_room.gdshader）と同じ立体のコマ画像・同じ色の数。戦闘の画面は GPU の中の
// 画面のテクスチャとして読むだけ（CPU へ読み出さない）。キャンバス 1280×720 の座標で計算する。
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform sampler2D picture_tex : filter_linear, repeat_disable;   // 終わりの絵（640×432。まん中の 640×360 が前からの絵）
uniform sampler2D plate_tex : hint_default_black, filter_nearest, repeat_disable;   // 部屋のコマ（640×360。A=255-127×テレビのガラス）
uniform sampler2D lit_tex : hint_default_black, filter_nearest, repeat_disable;     // 止まった所の部屋（終わりの絵の光が枠に当たる）
uniform float scale = 122.137;                        // 部屋の1単位のドット数（640×360）。122.137=テレビの画面が横いっぱい
uniform float glass = 0.0;                            // 0=画面いっぱい 1=テレビの前（走査線・ガラスの縁の陰り・映り込み）
uniform float swap = 0.0;                             // 0=戦闘の画面 1=終わりの絵
const vec2 C = vec2(1280.0, 720.0);
const vec2 P = vec2(640.0, 432.0);
const vec2 SCR = vec2(2.62, 1.74);                    // テレビの画面の半分の大きさ（部屋の単位）

float bayer(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[y * 4 + x]) + 0.5) / 16.0;
}

void fragment() {
	vec2 p = UV * C;
	vec2 cell = floor(p * 0.5);
	vec2 at = (cell + 0.5) / (C * 0.5);
	vec4 plate = mix(textureLod(plate_tex, at, 0.0), textureLod(lit_tex, at, 0.0), swap);
	vec3 room = clamp(floor(plate.rgb * 28.0 + (bayer(cell) - 0.5) * 0.9 + 0.5) / 28.0, 0.0, 1.0);
	float tube = clamp((1.0 - plate.a) * 255.0 / 127.0, 0.0, 1.0);
	// テレビの画面の上の場所（部屋の単位。まん中が 0）
	vec2 u = (p - C * 0.5) / (2.0 * scale);
	vec2 edge = abs(u) / SCR;
	if (glass <= 0.0) tube = 1.0;
	// 戦闘の画面: 横いっぱい → 離れるにつれてテレビの高さいっぱい（差し込む場面で中へ入る時の逆）
	float h = mix(SCR.x / 1.7778, SCR.y * 1.02, glass);
	vec2 r = vec2(u.x / (h * 1.7778), u.y / h) * 0.5 + 0.5;
	vec3 battle = r.y < 0.0 || r.y > 1.0 ? vec3(0.0) : textureLod(screen_tex, clamp(r, 0.0, 1.0), 0.0).rgb;
	// 終わりの絵: ドットの境目だけをなめらかに（どの拡大でもドットの太さがそろって見える）
	vec2 q = (vec2(u.x / SCR.x, u.y / (SCR.x * P.y / P.x)) * 0.5 + 0.5) * P;
	vec2 f = max(fwidth(q), vec2(0.0001));
	vec2 s = floor(q + 0.5);
	vec3 picture = texture(picture_tex, (s + clamp((q - s) / f, -0.5, 0.5)) / P).rgb;
	vec3 c = bayer(floor(q * 0.5)) < swap ? picture : battle;
	c *= 1.0 - 0.10 * glass * step(2.0, mod(p.y, 4.0));
	c *= mix(1.0, smoothstep(1.0, 0.965, max(edge.x, edge.y)), glass);
	// ガラスへの部屋の映り込み（明るい絵の上ではほとんど見えない）
	c += room * (1.0 - c) * 0.8 * glass;
	COLOR = vec4(mix(room, c, tube), 1.0);
}
